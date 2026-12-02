-- lib/grid.luau
-- Reads the gcdeath addon's pixel grid in the game's bottom-left corner
-- (addon/gcdeath/README.md is its spec): squares of 4 game pixels a side,
-- square 0 the magenta anchor, each colour channel of a bit square fully on
-- or off. The game may draw at a lower resolution than the screen and
-- stretch its picture, which blends every square's edges, so the scale is
-- measured from two magenta anchors and each square is read at its middle.
-- Full-on and full-off read true under any gamma, brightness or contrast
-- setting, so a tolerance of 0.5 is used throughout: only a clearly white or
-- clearly black channel counts.
--
-- Every screen read costs about 4 ms whatever its size and holds Rebind's
-- engine lock while it runs, and every key the player presses waits for that
-- lock, keys this script never binds included. So each call here makes as few
-- reads as it can, and inside a coroutine every read first yields (breathe),
-- so no key waits behind more than one read. Squares read a few milliseconds
-- apart can come from two updates of the addon, which the next read puts right.

-- The largest margin the addon may be set to keep from the screen's edges
-- (/gcdeath margin N), in game pixels: the Grid margin option's limit.
local grid = { MAX_MARGIN = 40 }

-- game pixels a side of a square, and the square that holds the second anchor
local BLOCK, FAR_ANCHOR = 4, 160
-- The largest stretch read: 2.25 screen pixels a game pixel, such as 1080
-- lines on a 2160 screen. The second anchor is searched for past where
-- square 63 can end at this stretch and short of where it can start at 1.
local MAX_SCALE = 2.25
-- The anchor is searched for, not assumed at the window's corner: Rebind
-- gives a window's outer rectangle, and in windowed mode the border comes
-- between it and the game's own pixels (8 across), and the grid may stand
-- up to MAX_MARGIN game pixels in from the left and bottom edges, more on a
-- stretched picture.
local ANCHOR_REACH = {
  x = 16 + math.ceil((grid.MAX_MARGIN + BLOCK) * MAX_SCALE),
  y = 16 + math.ceil((grid.MAX_MARGIN + BLOCK) * MAX_SCALE),
}
-- A scaler blends each edge of a square with its neighbour, so the first
-- pixel that reads pure magenta sits about this many game pixels inside the
-- anchor.
local EDGE_BLEND = 0.6
local TYPING, GROUP_AND_TARGET, TARGET_KIND, TARGET_KNOWN, HEALTH_BAND = 6, 10, 11, 13, 14
-- your class ID's two squares, and the class token each ID stands for: the
-- game's numbering, which skips 6 and 10 (neither class exists on WoW Forever)
local CLASS_ID = 8
local CLASS_BY_ID = {
  [1] = "WARRIOR", [2] = "PALADIN", [3] = "HUNTER", [4] = "ROGUE", [5] = "PRIEST",
  [7] = "SHAMAN", [8] = "MAGE", [9] = "WARLOCK", [11] = "DRUID",
}
-- the focus's first of two squares (README "The bit grid"), and the square
-- that says you are dead (red), gate 1's spell is known (green) and gate 2's
-- is (blue), gates in lib/classes.luau's order
local FOCUS, PLAYER_DEAD, GATE_BITS = 38, 42, { 2, 1 }
-- where "is a player" sits for a unit: the square and the bit's weight
-- (square 12 red for the target, square 40 green for the mouseover, square 38
-- green for the focus)
local PLAYER_BITS = { target = { 12, 4 }, mouseover = { 40, 2 }, focus = { 38, 2 } }
-- your finished tracked casts, mod 8, and which spell the last one was
local PLAYER_CASTS, PLAYER_CAST_KIND = 43, 44
-- red: the mouseover is a living enemy, green: the target is
local LIVING_ENEMY = 45
-- per unit, a number that changes each time the unit does
local SERIALS = { target = 46, mouseover = 47, focus = 61 }
-- per unit, the first of three squares holding its 9-bit fingerprint
local FINGERPRINTS = { target = 15, mouseover = 18 }
-- "not enough mana" for main action bar buttons 1-12, three to a square
local NO_MANA, MAIN_BAR_BUTTONS = 48, 12
-- the square that says the health thermometer is drawn, and its 7 squares
local THERMOMETER, THERMOMETER_LAST = 30, 37
-- per unit, its cast square and its interruptible square; then your mana's 3
local CASTS = { target = { 52, 55 }, focus = { 53, 56 }, mouseover = { 54, 57 } }
local MANA = 58
-- red: you are casting one of your class's protected spells
local PROTECTED_CAST = 62
-- per unit, its bit in the square that says the game knows the first known
-- gate's spell cannot reach it
local GATE_RANGE, GATE_RANGE_BITS = 63, { target = 4, focus = 2, mouseover = 1 }

local VERSION, GRID_VERSION = 7, 6
-- The text panel (README "The text panel"): one row per unit, in this order,
-- of three cells (class, creature type, name) whose left edges sit at these x
-- offsets, then one row with the name your last tracked cast landed on, then
-- one row per unit, in the same order, with the name of what it is casting.
-- Its text's top-left pixel is `above` game pixels above square 0's top edge
-- and `left` right of its left edge; every length here is in game pixels.
local PANEL = { above = 89, left = 5, width = 266, row = 12, columns = { 2, 61, 144 } }
local PANEL_UNITS = { "target", "mouseover", "focus" }
-- the OCR reads the 10 pixel text enlarged this many times
local PANEL_SCALE = 3
-- The words the panel's fixed cells can hold on WoW Forever, a classic-era
-- client with the nine original classes (CLASS_BY_ID); a read is snapped to
-- one of them. Fewer words leave fewer near neighbours for a misread to land
-- between.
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

-- where grid.chat() last found the grid: { x, y } the screen position of
-- square 0's top-left corner, `scale` screen pixels per game pixel and `row`
-- the screen row through the squares' middles; and whether
-- the grid there is a version with the squares and panel read below; the
-- version only changes on a /reload, so it is read once per find, not per read
local anchor = nil
local current = false

-- Lets the player's key presses through before a screen read: a sleep ends
-- this pass and so frees the engine lock. Outside a coroutine there is no
-- yielding, and the read goes at once.
local function breathe()
  if coroutine.isyieldable() then
    rb.sleep(1)
  end
end

-- The screen column through the middle of `square`.
local function spot(at, square: number): number
  return math.floor(at.x + (square + 0.5) * BLOCK * at.scale)
end

-- Every reader below takes the anchor once, on entry, and passes it down as
-- `at`: a read yields first, and while it sleeps another coroutine can lose
-- the grid (grid.lose() on focus, or chat() dropping an anchor whose typing
-- square reads neither black nor white). A read that looked the module-level
-- anchor up again after such a yield found nil and took the whole loop with
-- it, so the captured anchor is the only one used, and one read at a stale
-- spot is harmless where indexing nil is not.
local function shows(at, square, color)
  breathe()
  local x = spot(at, square)
  return rb.screen.search_color({ x, at.row, x + 1, at.row + 1 }, color, 0.5) ~= nil
end

-- A bit square's value, 0 to 7: red is 4, green 2, blue 1.
local function value(at, square)
  breathe()
  local hex = rb.screen.pixel_hex(spot(at, square), at.row)
  local function bit(from)
    return if tonumber(hex:sub(from, from + 1), 16) > 127 then 1 else 0
  end
  return bit(1) * 4 + bit(3) * 2 + bit(5)
end

-- The typing square at `at`: true or false, or nil when it is neither
-- black nor white, so the anchor no longer marks the grid. Black is tried
-- first, as chat is closed far more often than open.
local function typing_square(at): boolean?
  if shows(at, TYPING, "000000") then
    return false
  end
  if shows(at, TYPING, "ffffff") then
    return true
  end
  return nil
end

-- Reads whether a text box has keyboard focus: true or false, or nil when the
-- grid cannot be read (addon off or older than its 4-pixel squares, corner
-- covered). The grid is searched for only when the last place it was found no
-- longer shows it, or after grid.lose(): the two anchor searches and the
-- version read cost three more screen reads. While the version found is not
-- this reader's, it is read again on every look, so a /reload into an
-- updated addon is picked up.
function grid.chat()
  local at = anchor
  if at then
    local typing = typing_square(at)
    if typing ~= nil then
      if not current then
        current = value(at, VERSION) == GRID_VERSION
      end
      return typing
    end
  end
  anchor = nil
  local w = rb.system.window()
  if not w or w.width <= 0 then
    return nil
  end
  breathe()
  local near = rb.screen.search_color(
    { w.x, w.y + w.height - ANCHOR_REACH.y, w.x + ANCHOR_REACH.x, w.y + w.height },
    "ff00ff",
    0.1
  )
  if not near then
    return nil
  end
  breathe()
  local far = rb.screen.search_color({
    near.x + math.ceil(64 * BLOCK * MAX_SCALE),
    near.y,
    math.min(near.x + math.ceil((FAR_ANCHOR + 1) * BLOCK * MAX_SCALE), w.x + w.width),
    near.y + 1,
  }, "ff00ff", 0.1)
  if not far then
    return nil
  end
  local scale = (far.x - near.x) / (FAR_ANCHOR * BLOCK)
  local top = near.y - EDGE_BLEND * scale
  local found = {
    x = near.x - EDGE_BLEND * scale,
    y = top,
    scale = scale,
    row = math.floor(top + BLOCK / 2 * scale),
    bottom = w.y + w.height,
  }
  anchor = found
  current = value(found, VERSION) == GRID_VERSION
  local typing = typing_square(found)
  if typing == nil then
    anchor = nil
  end
  return typing
end

-- Forgets where the grid was, so the next grid.chat() searches again: for
-- when the window may have moved, such as on returning to the game.
function grid.lose()
  anchor = nil
end

-- How far the text panel's top stands above the bottom of the game's
-- window, in screen pixels, where grid.chat() last found the grid; nil when
-- it found none. The text sits as far in from the panel's top as from its
-- left (README "The text panel").
function grid.panel_top(): number?
  local at = anchor
  if not at then
    return nil
  end
  return math.ceil(at.bottom - at.y + (PANEL.above + PANEL.left) * at.scale)
end

-- Whether a text box has focus right now, in one read at the place
-- grid.chat() last found the grid; false when it found none.
function grid.typing()
  local at = anchor
  return at ~= nil and shows(at, TYPING, "ffffff")
end

-- The target's health band, 0 (under an eighth) to 7 (seven eighths or
-- more), or nil when the game gives it neither to the addon nor to the
-- thermometer. The thermometer's white squares come first, so the first
-- black square from its flag on says everything in one read: the flag itself
-- when the thermometer is off, else the band's own position. On a stretched
-- picture the first pixel that reads black can be the blend at the edge
-- between the last white square and the first black one, so the band is
-- counted in squares from the flag's middle to that edge.
local function health_band(at)
  local first = spot(at, THERMOMETER)
  breathe()
  local black = rb.screen.search_color(
    { first, at.row, spot(at, THERMOMETER_LAST) + 1, at.row + 1 },
    "000000",
    0.5
  )
  if not black then
    return 7
  end
  if black.x > first then
    return math.round((black.x - first) / (BLOCK * at.scale) + 0.5) - 1
  end
  return if value(at, TARGET_KNOWN) // 2 % 2 == 1 then value(at, HEALTH_BAND) else nil
end

-- What the grid says about the group and the target, at the place
-- grid.chat() last found it: { in_group, target }, where target is nil with
-- none, else { hostile, dead, casting, band }, the band read for a living
-- enemy only, as nothing uses it for any other. nil when the grid was not
-- found.
function grid.game()
  local at = anchor
  if not at or not current then
    return nil
  end
  local group_and_target = value(at, GROUP_AND_TARGET)
  local game = { in_group = group_and_target >= 4 }
  if group_and_target % 2 == 1 then
    local kind = value(at, TARGET_KIND)
    local hostile, dead = kind // 2 % 2 == 1, kind >= 4
    game.target = {
      hostile = hostile,
      dead = dead,
      casting = kind % 2 == 1,
      band = if hostile and not dead then health_band(at) else nil,
    }
  end
  return game
end

-- Whether your focus is dead, or you are: true only with a focus to clear.
-- Three reads at most, so it is asked only when something acts on it.
function grid.focus_or_you_dead(): boolean
  local at = anchor
  if not at or not current or value(at, FOCUS) < 4 then
    return false
  end
  return value(at, FOCUS + 1) >= 4 or value(at, PLAYER_DEAD) >= 4
end

-- The unit a mouseover-first spell would land on, in one read: "mouseover"
-- while a living enemy is under the mouse, else "target" while your target
-- is one, else nil; nil too when the grid was not found.
function grid.living_enemy(): string?
  local at = anchor
  if not at or not current then
    return nil
  end
  local living = value(at, LIVING_ENEMY)
  return if living >= 4 then "mouseover" elseif living // 2 % 2 == 1 then "target" else nil
end

-- "focus" while your focus is a living enemy, else nil, in two reads; nil
-- too when the grid was not found. Square 38 holds exists (4) and can be
-- attacked (1), square 39 dead (4).
function grid.living_focus(): string?
  local at = anchor
  if not at or not current then
    return nil
  end
  local bits = value(at, FOCUS)
  return if bits >= 4 and bits % 2 == 1 and value(at, FOCUS + 1) < 4 then "focus" else nil
end

-- Your class token, such as "WARLOCK", in two reads: nil for an ID no class
-- has, and when the grid was not found.
function grid.player_class(): string?
  local at = anchor
  if not at or not current then
    return nil
  end
  return CLASS_BY_ID[value(at, CLASS_ID) * 8 + value(at, CLASS_ID + 1)]
end

-- Whether gate `i` (1 or 2) of your class has its spell known now, as when a
-- Warlock's Felhunter is out for Spell Lock, in one read: false when the grid
-- was not found.
function grid.gate_known(i: number): boolean
  local at = anchor
  if not at or not current then
    return false
  end
  return value(at, PLAYER_DEAD) // GATE_BITS[i] % 2 == 1
end

-- Whether you are casting one of your class's protected spells (a Warlock's
-- summons), in one read: false when the grid was not found.
function grid.protected_cast(): boolean
  local at = anchor
  if not at or not current then
    return false
  end
  return value(at, PROTECTED_CAST) >= 4
end

-- Whether the game says the first known gate's spell cannot reach "target",
-- "focus" or "mouseover", measured from the pet for a pet spell, in one read:
-- false when it can, when the game gives no answer, and when the grid was not
-- found.
function grid.gate_out_of_range(token: string): boolean
  local at = anchor
  local weight = GATE_RANGE_BITS[token]
  if not at or not current or not weight then
    return false
  end
  return value(at, GATE_RANGE) // weight % 2 == 1
end

-- A number, 0 to 7, that changes each time "target", "mouseover" or "focus"
-- names another unit: what the panel says of the unit holds while it holds still.
-- nil when the grid was not found.
-- The unit ID fingerprint of "target" or "mouseover" (1-511), in three reads:
-- nil for no unit, a withheld ID, or the grid not found.
function grid.fingerprint(token: string): number?
  local at = anchor
  if not at or not current then
    return nil
  end
  local first = FINGERPRINTS[token]
  local id = value(at, first) * 64 + value(at, first + 1) * 8 + value(at, first + 2)
  return if id > 0 then id else nil
end

function grid.serial(token: string): number?
  local at = anchor
  if not at or not current then
    return nil
  end
  return value(at, SERIALS[token])
end

-- Whether "target", "mouseover" or "focus" is a player, in one read: nil when the
-- grid was not found. Pets and NPCs have a class too; this tells them apart.
function grid.is_player(token: string): boolean?
  local at = anchor
  local bit = PLAYER_BITS[token]
  if not at or not current or not bit then
    return nil
  end
  return value(at, bit[1]) // bit[2] % 2 == 1
end

-- Which main action bar buttons, 1 to 12, lack the mana for their spell:
-- button -> true, in four reads. nil when the grid was not found.
function grid.no_mana(): { [number]: boolean }?
  local at = anchor
  if not at or not current then
    return nil
  end
  local short = {}
  for square = 0, MAIN_BAR_BUTTONS // 3 - 1 do
    local bits = value(at, NO_MANA + square)
    for i, weight in { 4, 2, 1 } do
      short[square * 3 + i] = bits // weight % 2 == 1
    end
  end
  return short
end

-- What "target", "focus" or "mouseover" is casting, in two reads: nil with no
-- cast or channel, else { interruptible }. Known for enemies too, whose casts
-- the game hides from addons. nil when the grid was not found.
function grid.cast(token: string)
  local at = anchor
  local squares = CASTS[token]
  if not at or not current or not squares then
    return nil
  end
  local kind = value(at, squares[1])
  if kind < 2 then
    return nil
  end
  return { interruptible = value(at, squares[2]) == 7 }
end

-- Your mana percent, 0 to 100, in three reads; nil when the grid was not
-- found. Exact although the game hides your mana from addons.
function grid.mana(): number?
  local at = anchor
  if not at or not current then
    return nil
  end
  return value(at, MANA) * 64 + value(at, MANA + 1) * 8 + value(at, MANA + 2)
end

-- The count square of your tracked casts alone, one read: it changes with
-- every one, so a reader looks at the rest only when it has moved.
function grid.cast_count(): number?
  local at = anchor
  if not at or not current then
    return nil
  end
  return value(at, PLAYER_CASTS)
end

-- Your last tracked cast, at the place grid.chat() last found the grid:
-- { count, kind }, count a number that changes with every cast and kind the
-- spell's position in your class's list (lib/classes.luau spells), 0 before
-- the first. nil when the grid
-- was not found or the read caught the addon mid-update.
function grid.player_cast()
  local at = anchor
  if not at or not current then
    return nil
  end
  local count = value(at, PLAYER_CASTS)
  local kind = value(at, PLAYER_CAST_KIND)
  if value(at, PLAYER_CASTS) ~= count then
    return nil
  end
  return { count = count, kind = kind }
end

-- OCR confuses these shapes in the panel's narrow font (Khlidhum read as
-- Khiidhum) and drops the gap in two-word names, so both are folded away
-- before names are compared. Lowercasing first folds I into i and O into o.
-- Letters outside ASCII are dropped: the OCR reads accents inconsistently
-- (Doña as Dořña in one row and Doña in the other), and their bytes are never
-- the same twice.
local function fold(name: string): string
  return (name:lower():gsub("[\128-\255]", ""):gsub("rn", "m"):gsub("[l1|]", "i"):gsub("0", "o"):gsub("%s+", ""))
end
grid.fold = fold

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

-- A name as the panel shows it, without the ellipsis the panel puts on one
-- too long for its column; nil when empty or refused.
local function panel_name(cell)
  local name = cell:gsub("%.%.%.$", ""):gsub("…$", "")
  return if name == "" or name == "NONE" or name == "?" then nil else name
end

-- One panel row's cells as a unit: nil with no such unit, else { class,
-- creature_type, name }. class and creature_type are snapped to their known
-- words, nil when the read matches none. A totem's name is snapped to the
-- known totems; any other name is the raw read, best effort: snap it against
-- the names you expect with grid.snap.
local function unit(cells)
  if cells[1] == "NONE" then
    return nil
  end
  local creature_type = grid.snap(cells[2], CREATURE_TYPES)
  local name = panel_name(cells[3])
  return {
    class = grid.snap(cells[1], CLASS_BY_ID),
    creature_type = creature_type,
    name = if creature_type == "Totem" then grid.snap(name, TOTEMS) or name else name,
  }
end

-- Panel rows first to last (1-based) in one OCR pass, as the page and the
-- region's left and top edges on screen. The OCR's time grows with the area
-- read: about 15 ms a row at one screen pixel a game pixel.
local function read_panel(at, first: number, last: number)
  local left = math.floor(at.x + PANEL.left * at.scale)
  local top = math.floor(at.y + (-PANEL.above + (first - 1) * PANEL.row) * at.scale)
  breathe()
  local page = rb.screen.read({
    region = {
      x = left,
      y = top,
      w = math.ceil(PANEL.width * at.scale),
      h = math.ceil(PANEL.row * (last - first + 1) * at.scale),
    },
    scale = PANEL_SCALE,
  })
  return page, left, top
end

-- Panel unit rows first to last (1-based) in one OCR pass, each as its cells.
local function read_rows(at, first: number, last: number)
  local page, left, top = read_panel(at, first, last)
  local rows = {}
  for i = first, last do
    rows[i] = table.create(#PANEL.columns, "")
  end
  for _, word in page.words do
    local cells = rows[first + math.clamp((word.cy - top) // (PANEL.row * at.scale), 0, last - first)]
    local column = 1
    for i, x in PANEL.columns do
      if word.cx - left >= x * at.scale then
        column = i
      end
    end
    cells[column] = if cells[column] == "" then word.text else cells[column] .. " " .. word.text
  end
  return rows
end

-- "target", "mouseover" or "focus" from the text panel, reading its
-- row alone (about 15 ms of OCR): as unit() returns it, or nil when the grid
-- was not found or has no panel. rb.run only.
function grid.unit(token: string)
  local at = anchor
  local row = table.find(PANEL_UNITS, token)
  if not at or not row or not current then
    return nil
  end
  return unit(read_rows(at, row, row)[row])
end

-- One full-width panel row (1-based) in one OCR pass, as panel_name() gives
-- its words joined.
local function row_text(at, row: number): string?
  local page = read_panel(at, row, row)
  local words = {}
  for _, word in page.words do
    table.insert(words, word.text)
  end
  return panel_name(table.concat(words, " "))
end

-- The name your last tracked cast landed on (grid.player_cast()), read from
-- the panel's row under the units: nil when unread, NONE or the grid not
-- found. Best effort, as any name is. Waits for the OCR (about 15 ms): rb.run
-- only.
function grid.cast_target(): string?
  local at = anchor
  if not at or not current then
    return nil
  end
  return row_text(at, #PANEL_UNITS + 1)
end

-- The name of the spell "target", "mouseover" or "focus" is casting or
-- channelling, read from its cast row (about 15 ms of OCR): nil with none,
-- unread or the grid not found. Raw OCR: snap it to the names you expect
-- with grid.snap. rb.run only.
function grid.cast_name(token: string): string?
  local at = anchor
  local index = table.find(PANEL_UNITS, token)
  if not at or not index or not current then
    return nil
  end
  return row_text(at, #PANEL_UNITS + 1 + index)
end

return grid
