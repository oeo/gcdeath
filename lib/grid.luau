-- lib/grid.luau
-- Reads the PixelState addon's pixel grid in the game's bottom-left corner
-- (addon/PixelState/README.md is its spec): one pixel per square, square 0
-- the magenta anchor, each colour channel of a bit square fully on or off.
-- Full-on and full-off read true under any gamma, brightness or contrast
-- setting, so a tolerance of 0.5 is used throughout: only a clearly white or
-- clearly black channel counts.
--
-- Every screen read costs about 2.5 ms whatever its size, and the script's
-- timers share one thread with its key presses, so each call here makes as
-- few reads as it can and the grid's checksums are not verified: squares read
-- a few milliseconds apart can come from two updates of the addon, which the
-- next read 250 ms later puts right.

local grid = {}

-- The anchor is searched for, not assumed near the window's corner: Rebind
-- gives a window's outer rectangle, and in windowed mode the border comes
-- between it and the game's own pixels (8 across), and the grid's six rows
-- stand above the bottom edge.
local ANCHOR_REACH = { x = 16, y = 48 }
local TYPING, GROUP_AND_TARGET, TARGET_KIND, TARGET_KNOWN, HEALTH_BAND = 6, 10, 11, 13, 14
-- the square that says the health thermometer is drawn, and its 7 squares
local THERMOMETER, THERMOMETER_LAST = 30, 37

local VERSION, GRID_VERSION = 7, 3
-- The text panel (README "The text panel"): one row per unit, in this order,
-- of four cells whose left edges sit at these x offsets; its top-left pixel
-- is 38 pixels above square 0.
local PANEL = { above = 38, width = 330, row = 12, columns = { 2, 92, 180, 233 } }
local PANEL_UNITS = { "target", "focus", "mouseover" }
-- the OCR reads the 10 pixel text enlarged this many times
local PANEL_SCALE = 3
-- The words the panel's fixed cells can hold on WoW Forever, a classic-era
-- client with the nine original classes; a read is snapped to one of them.
-- Fewer words leave fewer near neighbours for a misread to land between.
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local CREATURE_TYPES = {
  "Beast", "Critter", "Demon", "Dragonkin", "Elemental", "Giant", "Humanoid", "Mechanical",
  "Undead", "Totem", "Not specified", "Non-combat Pet",
}
-- a totem's name is fixed by the game, so it can be snapped like a class
local TOTEMS = {
  "Earthbind Totem", "Stoneclaw Totem", "Stoneskin Totem", "Strength of Earth Totem",
  "Tremor Totem", "Earth Elemental Totem", "Searing Totem", "Fire Nova Totem", "Magma Totem",
  "Flametongue Totem", "Frost Resistance Totem", "Fire Elemental Totem", "Totem of Wrath",
  "Healing Stream Totem", "Mana Spring Totem", "Poison Cleansing Totem", "Disease Cleansing Totem",
  "Fire Resistance Totem", "Mana Tide Totem", "Grounding Totem", "Nature Resistance Totem",
  "Windfury Totem", "Windwall Totem", "Grace of Air Totem", "Tranquil Air Totem",
  "Wrath of Air Totem", "Sentry Totem",
}

-- where grid.chat() last found the anchor, as { x, y } on screen
local anchor = nil

local function shows(square, color)
  local x = anchor.x + square
  return rb.screen.search_color({ x, anchor.y, x + 1, anchor.y + 1 }, color, 0.5) ~= nil
end

-- A bit square's value, 0 to 7: red is 4, green 2, blue 1.
local function value(square)
  local hex = rb.screen.pixel_hex(anchor.x + square, anchor.y)
  local function bit(from)
    return if tonumber(hex:sub(from, from + 1), 16) > 127 then 1 else 0
  end
  return bit(1) * 4 + bit(3) * 2 + bit(5)
end

-- Finds the grid and reads whether a text box has keyboard focus: true or
-- false, or nil when the grid cannot be read (addon off or older than its
-- one-pixel squares, corner covered). Black is tried first, as chat is
-- closed far more often than open.
function grid.chat()
  local w = rb.system.window()
  anchor = w
    and w.width > 0
    and rb.screen.search_color({ w.x, w.y + w.height - ANCHOR_REACH.y, w.x + ANCHOR_REACH.x, w.y + w.height }, "ff00ff", 0.1)
    or nil
  if not anchor then
    return nil
  end
  if shows(TYPING, "000000") then
    return false
  end
  if shows(TYPING, "ffffff") then
    return true
  end
  anchor = nil
  return nil
end

-- Whether a text box has focus right now, in one read at the place
-- grid.chat() last found the grid; false when it found none.
function grid.typing()
  return anchor ~= nil and shows(TYPING, "ffffff")
end

-- The target's health band, 0 (under an eighth) to 7 (seven eighths or
-- more), or nil when the game gives it neither to the addon nor to the
-- thermometer. The thermometer's white squares come first, so the first
-- black square from its flag on says everything in one read: the flag itself
-- when the thermometer is off, else the band's own position.
local function health_band()
  local first = anchor.x + THERMOMETER
  local black = rb.screen.search_color({ first, anchor.y, anchor.x + THERMOMETER_LAST + 1, anchor.y + 1 }, "000000", 0.5)
  if not black then
    return 7
  end
  if black.x > first then
    return black.x - first - 1
  end
  return if value(TARGET_KNOWN) // 2 % 2 == 1 then value(HEALTH_BAND) else nil
end

-- What the grid says about the group and the target, at the place
-- grid.chat() last found it: { in_group, target }, where target is nil with
-- none, else { hostile, dead, casting, band }, the band read for a living
-- enemy only, as nothing uses it for any other. nil when the grid was not
-- found.
function grid.game()
  if not anchor then
    return nil
  end
  local group_and_target = value(GROUP_AND_TARGET)
  local game = { in_group = group_and_target >= 4 }
  if group_and_target % 2 == 1 then
    local kind = value(TARGET_KIND)
    local hostile, dead = kind // 2 % 2 == 1, kind >= 4
    game.target = {
      hostile = hostile,
      dead = dead,
      casting = kind % 2 == 1,
      band = if hostile and not dead then health_band() else nil,
    }
  end
  return game
end

-- OCR confuses these shapes in the panel's narrow font (Khlidhum read as
-- Khiidhum) and drops the gap in two-word names, so both are folded away
-- before names are compared. Lowercasing first folds I into i and O into o.
local function fold(name)
  return (name:lower():gsub("rn", "m"):gsub("[l1|]", "i"):gsub("0", "o"):gsub("%s+", ""))
end

-- Levenshtein distance, with one row kept at a time
local function distance(a, b)
  local row = {}
  for j = 0, #b do
    row[j] = j
  end
  for i = 1, #a do
    local diagonal, left = row[0], i
    row[0] = i
    for j = 1, #b do
      local above = row[j]
      local cost = if a:byte(i) == b:byte(j) then 0 else 1
      left = math.min(above + 1, left + 1, diagonal + cost)
      diagonal, row[j] = above, left
    end
  end
  return row[#b]
end

-- The one word in `words` that an OCR read stands for: equal once lookalike
-- letters and spaces are folded, or one edit apart for words of 5 or more
-- letters (short words must match exactly, or they would match each other).
-- nil when no word matches, or more than one does: a guess between two
-- would be a silent misread. The OCR repeats its mistakes, so the true
-- spelling has to come from a list like this, never from counting reads.
function grid.snap(read: string?, words: { string }): string?
  if not read then
    return nil
  end
  local a, found = fold(read), nil
  for _, word in words do
    if read == word then
      return word
    end
    local b = fold(word)
    if a == b or (#b >= 5 and distance(a, b) <= 1) then
      if found then
        return nil
      end
      found = word
    end
  end
  return found
end

-- One panel row's cells as a unit: nil with no such unit, else { class,
-- creature_type, cast, name }. class and creature_type are snapped to their
-- known words, nil when the read matches none. cast is the spell ID, 0 when
-- not casting, nil when unread. A totem's name is snapped to the known
-- totems; any other name is the raw read, best effort: snap it against the
-- names you expect with grid.snap.
local function unit(cells)
  if cells[1] == "NONE" then
    return nil
  end
  local creature_type = grid.snap(cells[2], CREATURE_TYPES)
  local name = if cells[4] == "" or cells[4] == "?" then nil else cells[4]
  return {
    class = grid.snap(cells[1], CLASSES),
    creature_type = creature_type,
    cast = if cells[3] == "NONE" then 0 else tonumber(cells[3]:match("^%d+$")),
    name = if creature_type == "Totem" then grid.snap(name, TOTEMS) or name else name,
  }
end

-- Your target, focus and mouseover from the text panel, in one OCR pass at
-- the place grid.chat() last found the grid: { target, focus, mouseover },
-- each as unit() returns it. nil when the grid was not found or is not a
-- version with the panel. The read waits for the OCR (about 40 ms), so call
-- it inside rb.run.
function grid.units()
  if not anchor or value(VERSION) ~= GRID_VERSION then
    return nil
  end
  local top = anchor.y - PANEL.above
  local page = rb.screen.read({
    region = { x = anchor.x, y = top, w = PANEL.width, h = PANEL.row * #PANEL_UNITS },
    scale = PANEL_SCALE,
  })
  local rows = {}
  for i = 1, #PANEL_UNITS do
    rows[i] = { "", "", "", "" }
  end
  for _, word in page.words do
    local cells = rows[math.clamp((word.cy - top) // PANEL.row, 0, #PANEL_UNITS - 1) + 1]
    local column = 1
    for i, x in PANEL.columns do
      if word.cx - anchor.x >= x then
        column = i
      end
    end
    cells[column] = if cells[column] == "" then word.text else cells[column] .. " " .. word.text
  end
  local units = {}
  for i, name in PANEL_UNITS do
    units[name] = unit(rows[i])
  end
  return units
end

return grid
