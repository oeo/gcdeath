-- Draws, on the primary monitor, every overlay widget the listing media shows:
-- gcdeath's own status strips, notices and F10 menus, in its Clinical theme
-- (lib/overlay.luau) with the text main.luau would show. capture_overlay.py
-- runs it with `rebind exec`, screenshots the widgets and cuts each one out by
-- its box, so the stills show Rebind's real rendering, not a drawing of it.
-- The positions here are the probes in capture_overlay.py; keep both in step.
-- Rebind shows one menu and one notice at a time, so the install menu and
-- its notice are a second pass: LISTING_PASS 2, set by capture_overlay.py.

local C = table.clone(rb.overlay.themes.rebind)
C.surface = "#101214"
C.text = "#FFFFFF"
C.dim = "#8B939C"
C.faint = "#4B525A"
C.accent = "#E6E8EB"
C.positive = "#30D158"
C.warning = "#FFB020"
C.danger = "#FF453A"
C.border = "#3A3F46"
C.border_width = 1
C.radius = 0
C.shadow = 0
C.select = "#FFFFFF1A"

local SEP = { " · ", "faint" }
local function at(x, y)
  return { theme = C, anchor = "top-left", offset_x = x, offset_y = y, display = "primary", capturable = true }
end
local function toast(spans, title, meta, y)
  local options = at(10, y)
  options.title, options.meta, options.max_width = title, meta, 520
  options.duration, options.expires = 60000, 60000
  return rb.overlay.toast(spans, options)
end
local function menu(items, subtitle, x, selected)
  for _, item in items do
    item.action = function() end
  end
  local options = at(x, 10)
  options.title, options.subtitle, options.width = "gcdeath", subtitle, 520
  local open = rb.overlay.menu(items, options)
  if selected then
    open.select(selected)
  end
  return open
end
local function rows(record_hint, commands_hint, addon_hint)
  return {
    { label = "Turbo", hint = "ON" },
    { label = "Record rotation", hint = record_hint },
    { label = "Next slot", hint = "slot 1 of 4" },
    { label = "Target health", hint = "ON" },
    { label = "Execute alert", hint = "below 25%" },
    { label = "Interrupt", hint = "ON" },
    { label = "Mana guard", hint = "ON" },
    { label = "Cast guard", hint = "ON" },
    { label = "Totem attack", hint = "ON" },
    { label = "Priority key", hint = "ON" },
    { label = "Pause while typing", hint = "ON" },
    { label = "Leave group", hint = "says goodbye · F7" },
    { label = "Anti-AFK", hint = "OFF" },
    { label = "Windows key guard", hint = "ON" },
    { label = "Quick commands", hint = commands_hint },
    { label = "gcdeath addon", hint = addon_hint },
  }
end

-- a fresh start: Rebind allows a script 16 overlay surfaces at once
rb.overlay.clear()
if LISTING_PASS == 2 then
  LISTING_WIDGETS = {
    toast({ { "✓ ", "positive", true }, { "Type /reload in WoW to load it", "text" } }, "gcdeath addon installed", nil, 10),
    menu(rows("into slot 1 · empty", "none set", "missing · install"), "v2.0.0 · Slot 1 of 4 · gcdeath missing", 620, 16),
  }
  return "shown " .. #LISTING_WIDGETS
end
LISTING_WIDGETS = {
  rb.overlay.status({ { "GCDEATH", "accent", true }, "  ", { "TURBO ", "dim" }, { "ON", "positive", true }, SEP,
    { "SLOT 1", "text" }, { " 6.2 s", "dim" }, SEP, { "TARGET  ", "dim" }, { "██████", "positive" }, { "░░", "faint" } }, at(10, 10)),
  rb.overlay.status({ { "GCDEATH", "accent", true }, "  ", { "TURBO ", "dim" }, { "ON", "positive", true }, SEP,
    { "SLOT 1", "text" }, { " 6.2 s", "dim" }, SEP, { "TARGET  ", "dim" }, { "█████", "positive" }, { "░░░", "faint" }, SEP,
    { "CASTING", "warning", true } }, at(10, 70)),
  rb.overlay.status({ { "● REC", "danger", true }, { " 0:07", "text" }, SEP, { " 14", "text", true }, { " presses", "dim" }, SEP,
    { "Enter", "accent" }, { " saves  ", "dim" }, { "Esc", "accent" }, { " cancels", "dim" } }, at(10, 130)),
  rb.overlay.status({ { "▶ SLOT 1", "accent", true }, " ", { "██████", "accent" }, { "░░░░", "faint" }, { "  60%", "text" }, SEP,
    { "Move", "accent" }, { " stops  ", "dim" }, { "Alt+1", "accent" }, { " restarts", "dim" }, SEP, { "EXECUTE", "danger", true } }, at(10, 190)),
  rb.overlay.status({ { "NO LOCK target: Searing Pain", "warning", true } }, at(10, 250)),
  toast({ { "✓ ", "positive", true }, { "Hold a Turbo key to repeat it", "text" } }, "Turbo ON", "F10", 310),
  menu(rows("into slot 1 · replaces 6.2 s", "2 keys", "ready"), "v2.0.0 · Slot 1 of 4 · gcdeath ready", 620),
}
return "shown " .. #LISTING_WIDGETS
