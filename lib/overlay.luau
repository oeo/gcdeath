-- lib/overlay.luau
-- What GCD Goblin shows over the game, all of it Rebind's own overlay
-- widgets: one status strip, one notice at a time and a keyboard menu. A new
-- feature needs no art, only its text.
--
-- They form one column on the game's monitor in the corner Options picks: the
-- strip, the notice under it, the menu under that, inset from the edges it
-- hugs by PAD. Because offset_y counts inward from the anchored edge, a
-- bottom-anchored column grows upward from the bottom edge instead of down
-- from the top, which is what puts the strip lowest and the menu above it.
--
-- The PixelState grid lives in the game's bottom-left corner: 64 by 6 pixels
-- with its bottom row on the bottom edge (addon/PixelState/README.md; measured
-- at y 1402..1407 on a 1440-tall display whose work area ends at 1408). A
-- bottom-anchored strip at PAD 10 therefore ends at y 1397, which clears that
-- grid by 5 pixels, and the notice and menu stack above it. Nothing here may
-- cover the grid: the script reads it.

local overlay = {}

-- WoW's own colours on the Rebind theme, whose background, border and shadow
-- it keeps: only the documented colour roles are set.
local GOLD = table.clone(rb.overlay.themes.rebind)
GOLD.text = "#F2E8CF"
GOLD.dim = "#B8A67E"
GOLD.faint = "#6F6450"
GOLD.accent = "#FFD100" -- WoW gold
GOLD.positive = "#1EFF00" -- WoW uncommon quality
GOLD.warning = "#FF8000" -- WoW legendary quality
GOLD.danger = "#FF2020" -- WoW error text

-- the Colours choices in Options
local THEMES = {
  ["Goblin gold"] = GOLD,
  Rebind = "rebind",
  Catppuccin = "catppuccin",
  ["Tokyo Night"] = "tokyo-night",
  ["High contrast"] = "contrast",
}

-- Screen units, laying the column out: a margin, the strip's one line, then a
-- band for the notice tall enough for the longest one (Quick commands lists
-- six lines, about 157 units with its heading), so the menu holds still as
-- notices come and go and never overlaps one.
local PAD = 10
local STRIP_H = 32
local NOTICE_H = 180
local GAP = 8

-- The Strip position choices in Options: a corner of the game's monitor, the
-- column inset from the edges it hugs by PAD. offset_y is measured *inward
-- from the anchored edge*, so the same sign means opposite directions: on a
-- top anchor a larger value moves the column down, on a bottom anchor it
-- moves it UP. The bottom places therefore take 0 to sit on the bottom edge;
-- there the notice and the menu stack upward above the strip, since nothing
-- fits below it. (Measured: offset_y 0 on a bottom anchor puts a widget's
-- bottom flush with the work area, 200 puts it 200px up.)
--
-- The bare names map the choice saved before the corners existed, so an old
-- profile keeps its place; main.luau rewrites such a value once.
local PLACES = {
  ["Top left"] = { anchor = "top-left", offset_y = 0 },
  ["Top left, lower"] = { anchor = "top-left", offset_y = 96 },
  ["Top right"] = { anchor = "top-right", offset_y = 0 },
  ["Bottom left"] = { anchor = "bottom-left", offset_y = 0 },
  ["Bottom right"] = { anchor = "bottom-right", offset_y = 0 },
  Top = { anchor = "top-left", offset_y = 0 },
  ["Top, lower"] = { anchor = "top-left", offset_y = 96 },
  Bottom = { anchor = "bottom-left", offset_y = 0 },
}
-- None of the overlays is capturable: programs that read the game's pixels,
-- such as WoW AI's strip reader in the top-left corner, see the game under
-- them. They are left out of screenshots and recordings too.

-- what overlay.style() last chose
local theme_name, place_name = nil, nil
local theme, place = nil, nil

-- The status strip: one line, a string or a list of spans ({ text, colour
-- role, bold }), that stays until the next one.
local strip = nil

local function remove_strip()
  if strip then
    strip.remove()
    strip = nil
  end
end

-- Sets the colours and the place of everything shown from now on, by their
-- names in Options. status.set takes text only, so a change removes the
-- strip and the next overlay.status() builds it anew; a notice or menu
-- already open keeps its old look.
function overlay.style(new_theme, new_place)
  if new_theme == theme_name and new_place == place_name then
    return
  end
  theme_name, place_name = new_theme, new_place
  theme, place = THEMES[new_theme], PLACES[new_place]
  remove_strip()
end

-- Shows the strip's line; nil removes it.
function overlay.status(text)
  if not text then
    remove_strip()
  elseif strip then
    strip.set(text)
  else
    strip = rb.overlay.status(text, {
      theme = theme,
      anchor = place.anchor,
      offset_x = PAD,
      offset_y = place.offset_y + PAD,
      display = "active",
    })
  end
end

-- kind -> { lead glyph, its colour role, how long it shows in ms }
local KINDS = {
  done = { "✓", "positive", 2500 },
  problem = { "!", "warning", 4000 },
  welcome = { "◆", "accent", 8000 },
}

-- the notice on screen, closed when the next one comes so only one shows
local toast = nil

-- A notice of a kind above: a title, a detail line (or lines) if given, and
-- a key on the heading's right if given.
function overlay.notice(kind, title, detail, meta)
  local glyph, role, duration = table.unpack(KINDS[kind])
  if toast then
    toast.close()
  end
  toast = rb.overlay.toast({ { glyph .. " ", role, true }, { detail or title, "text" } }, {
    title = if detail then title else nil,
    meta = meta,
    duration = duration,
    expires = 5000, -- a notice that waited for hidden overlays is stale by then
    max_width = 520,
    theme = theme,
    anchor = place.anchor,
    offset_x = PAD,
    offset_y = place.offset_y + PAD + STRIP_H + GAP,
    display = "active",
  })
end

-- The menu, while it is open. Rebind takes Up, Down, Enter and Escape for it,
-- closes it on a pick or when the game loses focus, then runs the picked
-- item's action and on_select.
local menu = nil

-- Opens the menu from build(), which returns its items ({ label, hint,
-- action, keep }) and a subtitle, with the highlight on row `index` if given.
-- Rebind cannot update an open menu's rows, so an item with keep reopens the
-- menu after its action, built anew to show the new state, on the same row.
-- The reopen waits for the timer, as the closed menu still counts as open
-- while on_select runs.
local function open_menu(build, index)
  local items, subtitle = build()
  menu = rb.overlay.menu(items, {
    title = "GCD Goblin",
    subtitle = subtitle,
    theme = theme,
    anchor = place.anchor, -- in the column, under the notice's band
    offset_x = PAD,
    offset_y = place.offset_y + PAD + STRIP_H + GAP + NOTICE_H + GAP,
    -- wide enough that the longest row's hint does not run into its label
    width = 520,
    display = "active",
    on_close = function()
      menu = nil
    end,
    on_select = function(picked)
      if items[picked].keep then
        rb.timer.after(0, function()
          open_menu(build, picked)
        end)
      end
    end,
  })
  if menu and index then
    menu.select(index)
  end
end

function overlay.menu_open()
  return menu ~= nil
end

-- Opens the menu, or closes the open one. Rebind refuses a menu while another
-- script has one open; the key then does nothing.
function overlay.toggle_menu(build)
  if menu then
    menu.close()
  else
    open_menu(build, nil)
  end
end

return overlay
