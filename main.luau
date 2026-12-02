-- gcdeath: turbo keypress, rotations and one-key chat commands for World
-- of Warcraft (WoW Forever).
-- Turbo: a held key taps once at once, then repeats until released.
-- Rotation: record ability presses from the menu into one of four slots, then
--   tap a key to play the selected one once.
-- Target health: the enemy target's health on the status strip, and a red
--   EXECUTE there when it drops into execute range.
-- Clear focus: presses your /clearfocus key once when your focus dies or you
--   die, as the game has no setting for it and addons may not clear it.
-- Priority key: one key casts the first of your priority spells the enemy
--   under the mouse, else your target, needs (lib/priority.luau).
-- Interrupt: your interrupt keys go to WoW only when the unit is worth it, by
--   your class's gates (lib/classes.luau). A Warlock's Spell Lock goes never
--   at a Warrior, Hunter or Rogue player, or a bait cast; at a Paladin,
--   Priest, Druid or Shaman player any time; at anyone else while casting
--   something that can be interrupted; never while the game says the
--   Felhunter is out of range. With a Succubus out the same keys Seduce, and
--   go only at a Humanoid in the Succubus's range.
-- Mana guard: keys that go to WoW only at or below their mana limit, such as
--   Life Tap.
-- Cast guard: keys that do nothing while you cast one of your class's
--   protected spells (a Warlock's summons), so a second press cannot
--   /stopcasting it.
-- Totem attack: the pet-attack wheel sends the pet at a Tremor Totem under
--   the mouse, else at a totem you have targeted.
-- Leave group: one key, pressed twice, says a line in party chat and leaves.
-- Quick commands: keys that each send one chat line.
-- Anti-AFK: presses an unbound key when idle; any key, click or scroll
--   restarts the wait.
-- Windows key guard: the Windows keys do nothing while the game is focused.
-- Chat keys: typing, Alt+A/C/X/V select all, copy, cut and paste.
-- Menu: an overlay menu (F10) that lists every feature with its state.
--
-- What the script knows of the game comes from the bundled gcdeath addon's
-- pixels (lib/grid.luau), and your class's game facts from lib/classes.luau.
-- Without the addon, turbo, rotations and anti-AFK still work; what needs the
-- game's state says so.

local chat = require("lib.chat")
local classes = require("lib.classes")
local grid = require("lib.grid")
local overlay = require("lib.overlay")
local priority = require("lib.priority")
local rotation = require("lib.rotation")

-- shown in the menu; keep it as rebind.toml has it
local VERSION = "2.0.0"

-- "Execute alert below" choices; a choice's position minus one is the first
-- health band out of range
local EXECUTE_CHOICES = { "off", "12%", "25%", "37%", "50%" }

-- The Options tab. Fields show in the order they are built here, so this is
-- the panel's layout: per group the master switch, its key, then its
-- settings. The ids are the keys the player's saved values are stored by.
local cfg = rb.ui.schema({
  addon_status = rb.ui.button("gcdeath addon: not checked yet", {
    tab = "General",
    group = "Status",
    label = "gcdeath addon",
    tooltip = "Whether gcdeath can read the gcdeath addon in WoW, and the class it reads there. Everything but Turbo, rotations and Anti-AFK needs it. Install it from the in-game menu, then type /reload.",
  }),
  slot_status = rb.ui.button("Rotation: not loaded yet", {
    tab = "General",
    group = "Status",
    label = "Selected rotation",
    tooltip = "What the selected slot holds. Record into it from the in-game menu.",
  }),
  grid_margin = rb.ui.slider(0, {
    tab = "General",
    group = "Status",
    label = "Grid margin",
    tooltip = "How far the gcdeath addon's grid and text panel sit in from the bottom-left corner of the screen, in the game's pixels. 0 puts them right in the corner. Raise it if something covers that corner or the edge of your monitor cuts it off. A change is sent to the addon as /gcdeath margin N in WoW chat, once, while WoW is in front, and the addon keeps it.",
    min = 0,
    max = grid.MAX_MARGIN,
    step = 1,
    suffix = "px",
  }),
  menu_key = rb.ui.keybind("F10", {
    tab = "General",
    group = "Menu",
    label = "Menu key",
    tooltip = "Opens and closes the gcdeath menu in WoW. Every feature can be switched there. Not while recording. While it is open, Rebind takes Up, Down, Enter and Esc. Pick a key with no WoW binding.",
  }),
  chat_detect = rb.ui.toggle(true, {
    tab = "General",
    group = "Safety",
    label = "Pause while typing",
    tooltip = "While a WoW chat or text box has focus, Turbo pauses and a playing rotation stops, so nothing is typed into it. Needs the gcdeath addon; without it Turbo keeps working.",
  }),
  win_guard = rb.ui.toggle(false, {
    tab = "General",
    group = "Safety",
    label = "Windows key guard",
    tooltip = "The Windows keys do nothing while the game is focused, so the Start menu never opens over it.",
  }),
  strip_always = rb.ui.toggle(false, {
    tab = "General",
    group = "Status strip",
    label = "Always show the strip",
    tooltip = "Keeps the strip on screen with Turbo and the selected slot, so you can see gcdeath is running. Off: it shows only while recording, playing, confirming a leave, or when Target health, Execute, Anti-AFK or a missing addon has something to show.",
  }),
  hud_position = rb.ui.select("Top left", { "Top left", "Top left, lower", "Top right", "Bottom left", "Bottom right" }, {
    tab = "General",
    group = "Status strip",
    label = "Strip position",
    tooltip = "Which corner of WoW's monitor the strip, notices and menu sit in, as one column inset from the edges it hugs. Top left, lower clears boss and objective bars. The Bottom places sit on the bottom edge; Bottom left sits just above the gcdeath panel in that corner.",
  }),
  hud_theme = rb.ui.select("Clinical", { "Clinical", "Rebind", "Catppuccin", "Tokyo Night", "High contrast" }, {
    tab = "General",
    group = "Status strip",
    label = "Colours",
    tooltip = "Colours of the strip, notices and menu.",
  }),
  target_overlay = rb.ui.toggle(true, {
    tab = "General",
    group = "Status strip",
    label = "Strip: target health",
    tooltip = "An 8-step health bar for your enemy target; each step is 12.5%, and CASTING while it casts. Needs the gcdeath addon.",
  }),
  afk_overlay = rb.ui.toggle(true, {
    tab = "General",
    group = "Status strip",
    label = "Strip: anti-AFK countdown",
    tooltip = "Time left until the next anti-AFK press.",
    show_if = "afk_enabled",
  }),
  chat_overlay = rb.ui.toggle(false, {
    tab = "General",
    group = "Status strip",
    label = "Strip: typing pause",
    tooltip = "With the strip shown only when needed, it also shows Turbo PAUSED while you type.",
    show_if = "chat_detect",
  }),

  enabled = rb.ui.toggle(true, {
    tab = "Combat",
    group = "Turbo",
    label = "Turbo",
    tooltip = "Hold a Turbo key and it is pressed again and again until you let go; a tap stays a single press. The menu switches it in WoW.",
  }),
  keys = rb.ui.list(
    { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "Equal",
      "R", "F", "G", "H", "T", "Z", "X", "C", "V", "Mouse5" },
    {
      tab = "Combat",
      group = "Turbo",
      label = "Turbo keys",
      tooltip = "The keys Turbo repeats. They are also the only keys a rotation records, and pressing one never stops a rotation. 3:250 gives key 3 its own 250 ms gap. Aliases such as Return do not bind; use the names in Rebind's key list. Restart the script (Rebind > Scripts) after changing this list.",
      placeholder = "key, or key:ms",
      max_length = 24,
    }
  ),
  start_delay = rb.ui.slider(90, {
    tab = "Combat",
    group = "Turbo",
    label = "Wait before repeating",
    tooltip = "The first press goes at once; repeating starts once the key has been held this long, so a quick tap stays one press.",
    min = 0,
    max = 500,
    step = 10,
    suffix = "ms",
    show_if = "enabled",
  }),
  hold = rb.ui.slider(40, {
    tab = "Combat",
    group = "Turbo",
    label = "Press length",
    tooltip = "How long each repeated press is held down.",
    min = 10,
    max = 150,
    step = 5,
    suffix = "ms",
    show_if = "enabled",
  }),
  gap = rb.ui.slider(40, {
    tab = "Combat",
    group = "Turbo",
    label = "Gap between presses",
    tooltip = "The pause between repeated presses, for every Turbo key without its own :ms.",
    min = 10,
    max = 400,
    step = 5,
    suffix = "ms",
    show_if = "enabled",
  }),
  rotation_play = rb.ui.keybind("LAlt+1", {
    tab = "Combat",
    group = "Rotation",
    label = "Play rotation key",
    tooltip = "Plays the selected slot once; press again to restart it. Moving, a stop key, opening chat or the target dying stops it. Not while recording.",
  }),
  rotation_slot = rb.ui.slider(1, {
    tab = "Combat",
    group = "Rotation",
    label = "Selected slot",
    tooltip = "The slot the Play rotation key plays and a new recording replaces. The menu's Next slot changes it in WoW.",
    min = 1,
    max = rotation.SLOTS,
    step = 1,
  }),
  rotation_speed = rb.ui.slider(100, {
    tab = "Combat",
    group = "Rotation",
    label = "Playback speed",
    tooltip = "Above 100% plays a rotation faster than it was recorded, for when your haste has gone up since.",
    min = 50,
    max = 150,
    step = 5,
    suffix = "%",
  }),
  rotation_guard = rb.ui.toggle(true, {
    tab = "Combat",
    group = "Rotation",
    label = "Require a living enemy target",
    tooltip = "A rotation will not start without a living enemy targeted, and stops when it dies. Needs the gcdeath addon; without it, rotations always play.",
  }),
  stop_keys = rb.ui.list({ "W", "A", "S", "D", "Q", "E", "Space" }, {
    tab = "Combat",
    group = "Rotation",
    label = "Stop keys",
    tooltip = "Pressing one stops a playing rotation, so moving stops it. A Turbo key never does. Opening chat, the target dying and leaving WoW stop it too. Restart the script after changing this list.",
    placeholder = "key name",
    max_length = 24,
  }),
  execute_below = rb.ui.select("25%", EXECUTE_CHOICES, {
    tab = "Combat",
    group = "Execute alert",
    label = "Execute alert below",
    tooltip = "When your enemy target drops below this, the strip shows a red EXECUTE, even with Strip: target health off. The addon reads health in eighths, so 12% means 12.5% and 37% means 37.5%. off: no alert. Needs the gcdeath addon.",
  }),
  mana_fallbacks = rb.ui.list({}, {
    tab = "Combat",
    group = "Mana fallback",
    label = "Mana fallbacks",
    tooltip = "One key=fallback per entry, such as 1=H: while the spell on main action bar button 1 lacks the mana, pressing 1 presses H instead (say, Life Tap). The key must be on the main bar: 1 to 9, 0, Minus or Equal. Works for Turbo keys, the Priority key's spell keys and any other key listed here. Mana is read four times a second, so the switch can trail by up to a quarter second. Restart the script after changing this list. Needs the gcdeath addon.",
    placeholder = "1=H",
    max_length = 40,
  }),
  focus_clear = rb.ui.toggle(false, {
    tab = "Combat",
    group = "Focus",
    label = "Clear focus on death",
    tooltip = "When your focus dies, or you die, presses your clear-focus key once. WoW has no setting for this and addons may not clear the focus, so make a macro with /clearfocus in WoW and bind it to the key below. Needs the gcdeath addon.",
  }),
  focus_clear_key = rb.ui.keybind("F9", {
    tab = "Combat",
    group = "Focus",
    label = "Clear focus key",
    tooltip = "The key your /clearfocus macro is bound to in WoW. Pick one with nothing else on it.",
    show_if = "focus_clear",
  }),
  priority_key = rb.ui.keybind("4", {
    tab = "Combat",
    group = "Priority key",
    label = "Priority key",
    tooltip = "One key casts at your mouseover, or your target, the first of Priority spells that fits it and is not on it; else the first about to run out; else, with everything up, the one that runs out soonest (usually a DoT, as a curse lasts far longer). Which spells fit an enemy is your class's (lib/classes.luau): for a Warlock, Weakness on Warrior and Hunter players, Elements on Rogues, pets and NPCs, Tongues on the other players, Corruption and Bane of Agony on anyone, with Bane of Agony first at Rogue, Druid and Mage players. Nothing at a totem. WoW Forever hides debuffs from addons in combat, so a spell counts as on an enemy from your cast of it, whichever key cast it, for its duration; dispels and other players' spells are not seen. Set Priority spells to your WoW key for each spell first. Held, the key repeats like a Turbo key. It can be one of your Turbo keys: it stops being one, or, set to one device only, stops being one on that device alone. Clear the key to turn the Priority key off. Restart the script after changing it. Needs the gcdeath addon.",
  }),
  priority_pass = rb.ui.toggle(true, {
    tab = "Combat",
    group = "Priority key",
    label = "Let the key through to WoW",
    tooltip = "When there is no living enemy to cast at, WoW gets the Priority key itself, so whatever WoW has on it still happens: on every repeat when the key is in your Turbo keys, else once per press. Never alongside a priority spell, which it would race for the global cooldown. Off: WoW never sees the key.",
  }),
  priority_debug = rb.ui.toggle(false, {
    tab = "Combat",
    group = "Priority key",
    label = "Debug log",
    tooltip = "Writes a line to Rebind's log for every press (the enemy read, the spell chosen, the key pressed) and for every cast of yours recorded on an enemy.",
  }),
  priority_spells = rb.ui.list(
    { "9=Curse of Weakness", "4=Curse of the Elements", "6=Curse of Tongues", "2=Corruption", "3=Bane of Agony" },
    {
      tab = "Combat",
      group = "Priority key",
      label = "Priority spells",
      tooltip = "One WoW key=spell per entry, most important first: the key your macro for the spell is on in WoW, and the spell as lib/classes.luau names it. Of your class's curses only the first that fits the enemy is cast, so list a curse for any player, such as Curse of Tongues, after the class-specific ones. An entry that is not key=spell is skipped (see Logs); a spell your class does not have is left out. Restart the script after changing this list.",
      placeholder = "9=Curse of Weakness",
      max_length = 60,
    }
  ),
  interrupt_enabled = rb.ui.toggle(true, {
    tab = "Combat",
    group = "Interrupt",
    label = "Interrupt",
    tooltip = "Your interrupt keys reach WoW only when the unit is worth it, by your class's gates (lib/classes.luau). A Warlock's Spell Lock, as the old WeakAuras helper did: never a Warrior, Hunter or Rogue player, or a cast on the bait list; a Paladin, Priest, Druid or Shaman player any time; anyone else, NPCs too, while casting or channelling something that can be interrupted. With a Succubus out the same keys Seduce, at Humanoids only. Never while the game says the spell cannot reach. A press it refuses is swallowed and the strip says why. With no enemy on the key's unit, or no gate's spell known (another demon out), the key goes through untouched. Enemy casts and auras are hidden from addons: the gcdeath addon draws the cast and its name for gcdeath to read, and immunities such as Divine Shield cannot be seen. Needs the gcdeath addon.",
  }),
  interrupt_focus_key = rb.ui.keybind("C", {
    tab = "Combat",
    group = "Interrupt",
    label = "Interrupt at focus key",
    tooltip = "Your WoW key for your interrupt at the focus; gcdeath sends it on when your focus is worth interrupting. It stops being a Turbo key; with a modifier it does not name (Shift+C) it reaches WoW as it is, repeating when it is a Turbo key. Restart the script after changing it.",
    show_if = "interrupt_enabled",
  }),
  interrupt_enemy_key = rb.ui.keybind("D", {
    tab = "Combat",
    group = "Interrupt",
    label = "Interrupt at mouseover or target key",
    tooltip = "Your WoW key for your interrupt at the enemy under the mouse, else your target, as the macro picks; gcdeath sends it on when that unit is worth interrupting. It stops being a Turbo key; with a modifier it does not name (Shift+D) it reaches WoW as it is, repeating when it is a Turbo key. Restart the script after changing it.",
    show_if = "interrupt_enabled",
  }),
  interrupt_bait = rb.ui.list({ "Searing Pain", "Holy Fire", "Health Funnel", "Chain Lightning" }, {
    tab = "Combat",
    group = "Interrupt",
    label = "Never interrupt these casts",
    tooltip = "Spells cast to bait out your interrupt. Names as WoW shows them; a read one letter off still matches.",
    placeholder = "spell name",
    max_length = 40,
    show_if = "interrupt_enabled",
  }),
  mana_guard_enabled = rb.ui.toggle(true, {
    tab = "Combat",
    group = "Mana guard",
    label = "Mana guard",
    tooltip = "Each guarded key reaches WoW only while your mana is at or below its limit, such as Life Tap; a press above it is swallowed and the strip says NO with the key and your mana. With the addon unreadable, while typing or with the menu open, the key goes through untouched. Needs the gcdeath addon.",
  }),
  mana_guards = rb.ui.list({ "LShift+2=70" }, {
    tab = "Combat",
    group = "Mana guard",
    label = "Guarded keys",
    tooltip = "One WoW key=highest mana % per entry, such as LShift+2=70 for Life Tap, so a press never trades health for mana you do not need. It can be a Turbo key with a modifier (Shift+2): the plain key stays a Turbo key. An entry that is not key=number is skipped (see Logs). Restart the script after changing this list.",
    placeholder = "LShift+2=70",
    max_length = 40,
    show_if = "mana_guard_enabled",
  }),
  cast_guard_enabled = rb.ui.toggle(true, {
    tab = "Combat",
    group = "Cast guard",
    label = "Cast guard",
    tooltip = "While you are casting one of your class's protected spells (a Warlock's Summon demon spells), presses of the guarded keys are swallowed, so pressing one again cannot /stopcasting the cast already under way. Otherwise they reach WoW untouched. Needs the gcdeath addon.",
  }),
  cast_guard_keys = rb.ui.list({ "LCtrl+1", "LCtrl+2", "LCtrl+3", "LCtrl+E" }, {
    tab = "Combat",
    group = "Cast guard",
    label = "Guarded keys",
    tooltip = "Your WoW keys whose macros would cancel the cast, such as a Warlock's summon macros (/stopcasting, /cast Fel Domination, /cast Summon). A Turbo key with a modifier (Ctrl+1) leaves the plain key a Turbo key. Restart the script after changing this list.",
    placeholder = "key name",
    max_length = 24,
    show_if = "cast_guard_enabled",
  }),
  totem_enabled = rb.ui.toggle(true, {
    tab = "Combat",
    group = "Totem attack",
    label = "Totem attack",
    tooltip = "Your pet-attack key sends the pet at a totem instead, as the old wow.ahk did: at a Tremor Totem under the mouse, else at any totem you have targeted. Otherwise the key reaches WoW as it is. The panel names the units four times a second, so a totem counts a quarter second after it is under the mouse or targeted. Needs the gcdeath addon.",
  }),
  totem_key = rb.ui.keybind("WheelUp", {
    tab = "Combat",
    group = "Totem attack",
    label = "Pet attack key",
    tooltip = "The key you press for your usual pet attack, such as your pet-attack-focus macro on the mouse wheel. Restart the script after changing it.",
    show_if = "totem_enabled",
  }),
  totem_mouseover_key = rb.ui.keybind("Kp8", {
    tab = "Combat",
    group = "Totem attack",
    label = "WoW key: pet attack at mouseover",
    tooltip = "A key whose macro sends the pet at the mouseover: /petattack [@mouseover,harm,nodead]",
    show_if = "totem_enabled",
  }),
  totem_target_key = rb.ui.keybind("Kp9", {
    tab = "Combat",
    group = "Totem attack",
    label = "WoW key: pet attack at target",
    tooltip = "A key whose macro sends the pet at your target: /petattack [@target,harm,nodead]",
    show_if = "totem_enabled",
  }),

  leave_key = rb.ui.keybind("F7", {
    tab = "Group & chat",
    group = "Leave group",
    label = "Leave group key",
    tooltip = "Press twice within 3 seconds to leave your party or raid; the strip counts down while it waits. Needs the gcdeath addon and a group.",
  }),
  leave_say = rb.ui.toggle(true, {
    tab = "Group & chat",
    group = "Leave group",
    label = "Say goodbye first",
    tooltip = "Says your goodbye line in party chat just before leaving.",
  }),
  leave_message = rb.ui.text("Thanks for the group!", {
    tab = "Group & chat",
    group = "Leave group",
    label = "Goodbye line",
    tooltip = "Sent with /p. Empty sends nothing.",
    placeholder = "Thanks for the group!",
    max_length = 200,
    show_if = "leave_say",
  }),
  commands = rb.ui.list({}, {
    tab = "Group & chat",
    group = "Quick commands",
    label = "Quick commands",
    tooltip = "One key=chat line per entry, such as F6=/readycheck. The key sends that line. Use keys with no WoW binding. An entry that is not key=line is skipped (see Logs). A misspelt key never fires; check the menu's list. The in-game menu lists them. Restart the script after changing this list. Needs the gcdeath addon.",
    placeholder = "F6=/readycheck",
    max_length = 200,
  }),

  afk_enabled = rb.ui.toggle(false, {
    tab = "Anti-AFK",
    group = "Anti-AFK",
    label = "Anti-AFK",
    tooltip = "After you have been idle for the set time it stands you up and turns the character once, so WoW does not flag you AFK or log you out. Any key, click or scroll restarts the wait. Only while WoW is the focused window.",
  }),
  afk_interval_s = rb.ui.slider(180, {
    tab = "Anti-AFK",
    group = "Anti-AFK",
    label = "Idle time before a press",
    tooltip = "WoW flags you AFK after 5 minutes idle and logs you out after about 30. Under 300 s keeps the AFK flag off.",
    min = 30,
    max = 600,
    step = 10,
    suffix = "s",
    show_if = "afk_enabled",
  }),
  afk_stand = rb.ui.toggle(true, {
    tab = "Anti-AFK",
    group = "Anti-AFK",
    label = "Stand up first",
    tooltip = "Sends /stand in the chat box before turning. Harmless when you are already standing; some clients cannot report whether you are seated, so it is always sent.",
    show_if = "afk_enabled",
  }),
  afk_turn = rb.ui.slider(60, {
    tab = "Anti-AFK",
    group = "Anti-AFK",
    label = "Turn amount",
    tooltip = "How far the right-drag turns the character, in mouse counts. The turn goes out and back, so you end up facing the same way.",
    min = 20,
    max = 300,
    step = 10,
    show_if = "afk_enabled",
  }),
})

-- A keybind setting can carry "@<device id>" once restricted to one device;
-- pressing a key, or asking whether it is down, needs the bare key name.
local function bare(keybind)
  return keybind:match("^[^@]+")
end

-- A key as the player reads it: bare, and with the side of a modifier
-- dropped, so LAlt+1 shows as Alt+1 and LCtrl+LShift+F as Ctrl+Shift+F.
local function pretty(keybind)
  return (bare(keybind):gsub("%f[%w][LR](%u%l+)%+", "%1+"))
end

-- The keys as the overlay shows them. A changed keybind reloads the script,
-- so they are read once.
local keys = {
  menu = pretty(cfg.menu_key),
  play = pretty(cfg.rotation_play),
  leave = pretty(cfg.leave_key),
}

rotation.select(cfg.rotation_slot)
overlay.style(cfg.hud_theme, cfg.hud_position)

-- What the background loop last read from the grid: whether a text box has
-- keyboard focus, the group and target, and your class token
-- (lib/grid.luau). All are nil while the grid cannot be read. grid_checked
-- turns true at the first read, from when a nil chat_open means the addon is
-- missing.
local chat_open, game, class = nil, nil, nil
local grid_checked = false

-- Whether the player is typing, as the background loop last read it (at most
-- 250 ms old). Key presses use this rather than a screen read of their own:
-- a read holds the engine lock, and every key waits for that lock.
local function typing()
  return cfg.chat_detect and chat_open == true
end

-- Turbo runs unless the player is typing, or a chat line of the script's own
-- is on its way. An unreadable grid counts as not typing, so turbo keeps
-- working; the strip says the addon is missing.
local function turbo_active()
  return cfg.enabled and not chat.sending() and not typing()
end

-- Whether a gated key's press (Interrupt, the guards, Totem attack) is the
-- script's to take. Typing, the key types; with the menu open, it picks a
-- row; while a chat line of the script's own is on its way or a recording
-- runs, it is left alone too.
local function may_take_key()
  return not (typing() or chat.sending() or overlay.menu_open() or rotation.recording())
end

-- Turbo keys from Options: lower-case name -> { key, gap }, key the name as
-- typed and gap nil for "Gap between presses". "3:250" gives key 3 its own
-- 250 ms. They are also the keys a rotation records. Looked up in lower case,
-- as handlers and the recorder report a name as the key reference spells it
-- ("R", not "r"); bound and pressed by the name as typed, as only that is
-- known to reach the game.
--
-- With a Priority key set, its key is the Priority key's alone: two binds on
-- one press would race. A Priority key on every device is left off the list;
-- one set to a single device ("4@<device id>") stays a Turbo key for every
-- other device, and turbo() leaves that device's presses to the Priority key.
-- priority_turbo says the key is on the list, so the Priority key sends it on
-- every tap when it lets the key through, as Turbo would have.
local priority_key = if cfg.priority_key ~= "" then bare(cfg.priority_key):lower() else nil
local priority_device = priority_key and cfg.priority_key:match("@(.+)$")

-- The modifiers a key setting itself holds, by rb.input.modifiers() name:
-- "lctrl+lshift+f" holds ctrl and shift.
local function modifiers_of(key)
  local mods = {}
  for token in (key or ""):gmatch("([^+]+)%+") do
    mods[(token:gsub("^[lr]", ""))] = true
  end
  return mods
end
local priority_mods = modifiers_of(priority_key)
-- The Interrupt keys are likewise their own, on every device: each one's key,
-- the unit its macro aims at (the focus, or the mouseover-then-target), and,
-- as for the Priority key, its modifiers and whether it is on the Turbo list.
-- interrupt_keys looks a key up among them.
local INTERRUPTS = if cfg.interrupt_enabled
  then {
    { setting = "interrupt_focus_key", unit = grid.living_focus },
    { setting = "interrupt_enemy_key", unit = grid.living_enemy },
  }
  else {}
local interrupt_keys = {}
for _, interrupt in INTERRUPTS do
  interrupt.key = bare(cfg[interrupt.setting]):lower()
  interrupt.mods = modifiers_of(interrupt.key)
  interrupt.turbo = false
  interrupt_keys[interrupt.key] = interrupt
end
-- A bind on a key also fires with modifiers its setting does not name. Such a
-- press is another WoW bind (a Warlock's Shift+4 Will of the Forsaken, Shift+C
-- Devour Magic at the focus, Shift+D the pet's second target spell), so the
-- Priority and Interrupt keys treat it as a Turbo key instead.
local function extra_modifier(mods)
  for name, held in rb.input.modifiers() do
    if held and not mods[name] then
      return true
    end
  end
  return false
end
local priority_turbo, priority_gap = false, nil
local ability_keys = {}
for _, entry in cfg.keys do
  local key, gap = entry:match("^([^:]+):(%d+)$")
  key = key or entry
  if key:lower() == priority_key then
    priority_turbo = true
    priority_gap = tonumber(gap)
  end
  local interrupt = interrupt_keys[key:lower()]
  if interrupt then
    interrupt.turbo = true
    interrupt.gap = tonumber(gap)
  end
  if (key:lower() ~= priority_key or priority_device) and not interrupt then
    ability_keys[key:lower()] = { key = key, gap = tonumber(gap) }
  end
end

-- The taps the game gets for an ability key held held_ms, as turbo sends
-- them: one at once, then after "Wait before repeating" one every press
-- length plus gap while the key stays down. With turbo off, the hold reaches
-- the game as it is.
local function turbo_taps(key, held_ms)
  if not cfg.enabled then
    return { { at = 0, length = held_ms } }
  end
  local taps = { { at = 0, length = 0 } }
  local at = cfg.start_delay
  while at < held_ms do
    table.insert(taps, { at = at, length = cfg.hold })
    at += cfg.hold + (ability_keys[key:lower()].gap or cfg.gap)
  end
  return taps
end

-- Any of these stops a rotation that is playing. A turbo key is never one:
-- with movement on Q, W and E, the usual movement keys A, S and D are free to
-- be abilities, and pressing an ability must not end the rotation.
local stop_keys = {}
for _, key in cfg.stop_keys do
  if not ability_keys[key:lower()] then
    stop_keys[key:lower()] = true
  end
end

-- Mana fallbacks from Options: "1=H" sends H instead of 1 while the spell on
-- main bar button 1 lacks the mana. Lower-case key -> { button, key, name },
-- key the fallback and name the key as typed, which is what binds. An entry
-- that is not key=fallback, or whose key is not on the main bar, is skipped
-- with a line in the log.
local MAIN_BAR_BUTTON = {}
for button, key in { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "minus", "equal" } do
  MAIN_BAR_BUTTON[key] = button
end
local mana_fallbacks = {}
for _, entry in cfg.mana_fallbacks do
  local key, fallback = entry:match("^([^=]+)=(.+)$")
  local button = key and MAIN_BAR_BUTTON[key:lower()]
  if button then
    mana_fallbacks[key:lower()] = { button = button, key = fallback, name = key }
  else
    rb.log.warn("mana fallback skipped: " .. entry)
  end
end
-- main bar buttons lacking mana, as the background loop last read them
local no_mana = {}

-- The key to send for `key`: its fallback while its button lacks the mana.
-- A cached read, so a press waits for no screen read.
local function mana_key(key: string): string
  local fallback = mana_fallbacks[key:lower()]
  return if fallback and no_mana[fallback.button] then fallback.key else key
end

-- Anti-AFK presses its key only after a full interval with no key, button or
-- scroll, then waits another interval. Mouse movement does not count, as the
-- game's idle timer ignores it. Returning to WoW counts (see focus), which
-- also covers switching it on in Options.
local last_activity_at = 0

local function mark_activity()
  last_activity_at = rb.system.time()
end

-- the pass playing now, a token compared by identity; nil when none
local playing = nil

-- The last press an Interrupt gate or a guard refused, { text, at }, shown on the
-- strip for REFUSED_MS so a swallowed key does not look like a dead one.
local REFUSED_MS = 1500
local refused = nil

-- The totem the pet-attack key would send the pet at now, as the background
-- loop last read it: "mouseover" or "target", or nil with none.
local totem_token = nil

-- What the strip says of the last refused press while it is fresh, else nil.
local function refusal_text(): string?
  return if refused and rb.system.time() - refused.at < REFUSED_MS then refused.text else nil
end

-- Leave group: a second press within LEAVE_CONFIRM_MS confirms, as a group
-- left by a slip is not got back.
local LEAVE_CONFIRM_MS = 3000
local leave_armed_at = nil

-- How long the leave key's confirm window has left, in ms, or nil when it is
-- not armed or has run out.
local function leave_wait()
  local left = leave_armed_at and LEAVE_CONFIRM_MS - (rb.system.time() - leave_armed_at)
  return if left and left > 0 then left else nil
end

-- The enemy the player has targeted, as { dead, casting, band }, or nil with
-- none, a friendly target or an unreadable grid.
local function enemy()
  local target = game and game.target
  return if target and target.hostile then target else nil
end

local function in_execute_range(target)
  return not target.dead and target.band ~= nil and target.band < table.find(EXECUTE_CHOICES, cfg.execute_below) - 1
end

-- Seconds as M:SS, for the recording, the anti-AFK countdown and its notice.
local function clock(seconds)
  return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

-- How long a pass of the selected rotation takes at the playback speed.
local function pass_length()
  return ("%.1f s"):format(rotation.length() / 10 / cfg.rotation_speed)
end

-- Pads s with spaces to n columns, so a segment that changes keeps the rest
-- of the strip still. utf8.len, as %-Ns counts the bytes of a glyph.
local function pad(s, n)
  return s .. string.rep(" ", n - utf8.len(s))
end

local SEP = { " · ", "faint" }

-- The status strip's line, as spans, first match wins: the recording, the
-- leave countdown, a press an Interrupt gate or a guard just refused, or the
-- pass playing, each with the keys that end it, else the idle segments
-- switched on in Options.
-- The leave countdown comes before the pass, as the leave key works while one
-- plays, and a pass carries the execute and casting cues, as it plays in the
-- fight that needs them. A refusal stands alone, as appended to a full strip
-- it would fall past the panel's edge. nil when there is nothing to show,
-- which removes the strip.
local function status_text()
  if rotation.recording() then
    return {
      { "● REC", "danger", true },
      { " " .. clock(rotation.elapsed() // 1000), "text" },
      SEP,
      { ("%3d"):format(rotation.seen()), "text", true },
      { " presses", "dim" },
      SEP,
      { "Enter", "accent" },
      { " saves  ", "dim" },
      { "Esc", "accent" },
      { " cancels", "dim" },
    }
  end
  local leave_left = leave_wait()
  if leave_left then
    return {
      { "Leave group?", "danger", true },
      SEP,
      { keys.leave, "accent" },
      { " again to leave", "dim" },
      SEP,
      { math.ceil(leave_left / 1000) .. " s", "text" },
    }
  end
  local held = refusal_text()
  if held then
    return { { held, "warning", true } }
  end
  local spans = {}
  local function add(...)
    if #spans > 0 then
      table.insert(spans, SEP)
    end
    for _, span in { ... } do
      table.insert(spans, span)
    end
  end
  local target = enemy()
  local execute = target ~= nil and in_execute_range(target)
  if playing then
    local progress = rotation.progress()
    local filled = math.floor(progress * 10)
    add(
      { "▶ SLOT " .. cfg.rotation_slot, "accent", true },
      " ",
      { string.rep("█", filled), "accent" },
      { string.rep("░", 10 - filled), "faint" },
      { ("%4d%%"):format(math.floor(progress * 100)), "text" }
    )
    add({ "Move", "accent" }, { " stops  ", "dim" }, { keys.play, "accent" }, { " restarts", "dim" })
    if execute then
      add({ "EXECUTE", "danger", true })
    end
  else
    local paused = cfg.enabled and typing()
    if cfg.strip_always then
      local turbo = if not cfg.enabled
        then { "OFF", "dim" }
        elseif paused then { "PAUSED", "warning", true }
        else { "ON", "positive", true }
      add({ "GCDEATH", "accent", true }, "  ", { "TURBO ", "dim" }, turbo)
      local length = if rotation.ready() then pad(" " .. (pass_length():gsub(" ", "")), 6) else " empty"
      add({ "SLOT " .. cfg.rotation_slot, "text" }, { length, "dim" })
    elseif paused and cfg.chat_overlay then
      -- with the strip shown only when it has something to say, a pause is that
      add({ "TURBO ", "dim" }, { "PAUSED", "warning", true })
    end
    if cfg.afk_enabled and cfg.afk_overlay then
      local left_ms = math.max(0, cfg.afk_interval_s * 1000 - (rb.system.time() - last_activity_at))
      add({ "AFK ", "dim" }, { clock(math.ceil(left_ms / 1000)), "text" })
    end
    if execute then
      add({ "EXECUTE ", "danger", true }, { string.rep("█", target.band + 1) .. string.rep("░", 7 - target.band), "danger", true })
    elseif target and cfg.target_overlay then
      if target.dead then
        add({ "TARGET  ", "dim" }, { "dead    ", "dim" })
      elseif target.band then
        add(
          { "TARGET  ", "dim" },
          { string.rep("█", target.band + 1), if target.band >= 4 then "positive" else "warning" },
          { string.rep("░", 7 - target.band), "faint" }
        )
      end
    end
  end
  if target and target.casting and not target.dead then
    add({ "CASTING", "warning", true })
  end
  if not playing and grid_checked and chat_open == nil then
    add({ "! gcdeath missing", "warning" })
  end
  return if #spans > 0 then spans else nil
end

local function show_status()
  overlay.status(status_text())
end

-- The read-only buttons at the top of Options, written only when their text
-- changes, as each write reaches the panel.
local addon_look, slot_look = nil, nil

local function show_options_status()
  if grid_checked then
    local look = if chat_open ~= nil
      then {
        text = "gcdeath addon: ready · Class: " .. (if class then class:sub(1, 1) .. class:sub(2):lower() else "not read"),
        active = true,
      }
      else { text = "gcdeath addon: missing (install from the menu)", active = false }
    if look.text ~= addon_look then
      addon_look = look.text
      cfg.addon_status = look
    end
  end
  local slot = "Slot " .. cfg.rotation_slot .. " of " .. rotation.SLOTS .. ": "
  local look = if rotation.ready()
    then { text = slot .. pass_length(), active = true }
    else { text = slot .. "empty", active = false }
  if look.text ~= slot_look then
    slot_look = look.text
    cfg.slot_status = look
  end
end

show_options_status()

-- Ends the pass playing now at once, from any code. Its coroutine is not left
-- to do it: that waits while the game is not focused, when the macro may play
-- on, and takes up to a slice to notice otherwise.
local function stop_playing()
  if not playing then
    return
  end
  playing = nil
  rotation.halt()
  show_status()
end

rb.on("input_down", function(key)
  mark_activity()
  if ability_keys[key:lower()] and rotation.saw() then
    show_status()
  end
  if playing and stop_keys[key:lower()] then
    stop_playing()
  end
end)
rb.on("input_scroll", mark_activity)

-- Turbo. One repeating loop per key. A loop only ever ends between taps, by
-- its own condition: stopping a coroutine parked in rb.sleep(hold) would skip
-- its rb.hid.up and leave the key down, since Rebind only force-releases what
-- a script holds when the script itself stops. Turning turbo off therefore
-- only flips cfg.enabled; every loop exits after its current tap.
--
-- While a chat line of the script's own is on its way, a turbo key is taken
-- and dropped: let through, it would be typed into that line. While the menu
-- is open, the bind stands aside, so 1 to 9 reach the menu and pick its rows.
local tasks = {}

-- One press of a Turbo key: a tap at once, then the repeating loop.
local function turbo_press(key, gap)
  if chat.sending() then
    return
  end
  rb.hid.combo(mana_key(key)) -- the first tap is never late
  local running = tasks[key]
  if running and running:is_running() then
    return
  end
  local task
  task = rb.run(function()
    rb.sleep(cfg.start_delay)
    while turbo_active() and rb.input.is_down(key) do
      -- the same key goes up as went down, should mana change mid-tap
      local tap = mana_key(key)
      rb.hid.down(tap)
      rb.sleep(cfg.hold)
      rb.hid.up(tap)
      rb.sleep(gap or cfg.gap)
    end
    if tasks[key] == task then
      tasks[key] = nil
    end
  end)
  tasks[key] = task
end

-- The chords the guards below own, by their bare key: "2" -> { shift }. A
-- Turbo bind also fires with modifiers, so it stands aside for exactly these,
-- or a held Shift+2 would repeat past the Life Tap guard's mana check.
local guarded_chords = {}

local function guard_owns(key)
  for _, mods in guarded_chords[key:lower()] or {} do
    local held = rb.input.modifiers()
    local all = true
    for name in mods do
      all = all and held[name]
    end
    if all and not extra_modifier(mods) then
      return true
    end
  end
  return false
end

local function turbo(key, gap)
  rb.bind(key, function()
    turbo_press(key, gap)
  end, {
    when = function(device)
      if priority_device and key:lower() == priority_key and device and device.id == priority_device then
        return false
      end
      if guard_owns(key) then
        return false
      end
      return not overlay.menu_open() and (chat.sending() or turbo_active())
    end,
  })
end

for _, ability in ability_keys do
  turbo(ability.key, ability.gap)
end

-- A mana fallback key that is neither a Turbo key nor the Priority key is
-- bound here, to send its fallback when short of mana. Typing or the menu
-- open, it reaches WoW as it is.
for key, fallback in mana_fallbacks do
  if not ability_keys[key] and key ~= priority_key then
    rb.bind(fallback.name, function()
      rb.hid.combo(mana_key(fallback.name))
    end, {
      when = function()
        return not typing() and not overlay.menu_open()
      end,
    })
  end
end

local function on_off(on)
  return if on then "ON" else "OFF"
end

-- A menu row's action: flips an on/off setting and says so, with the detail
-- for its new state.
local function menu_toggle(field, name, on_detail, off_detail)
  return function()
    cfg[field] = not cfg[field]
    overlay.notice("done", name .. " " .. on_off(cfg[field]), if cfg[field] then on_detail else off_detail)
  end
end

-- Windows key guard: taken and dropped, so a stray press mid-fight never
-- opens the Start menu over the game.
for _, key in { "LWin", "RWin" } do
  rb.bind(key, function() end, {
    when = function()
      return cfg.win_guard
    end,
  })
end

-- Typing, Alt+A/C/X/V select all, copy, cut and paste, as on the desktop,
-- whose script leaves WoW alone. Not typing, they reach WoW as its own binds
-- (a Warlock's Alt+A summons the Felhunter). Alt is let go first, or the box
-- would get Ctrl+Alt+key; its physical release later is a stray one WoW ignores.
for _, key in { "A", "C", "X", "V" } do
  rb.bind("LAlt+" .. key, function()
    rb.hid.up("LAlt")
    rb.hid.combo("LCtrl+" .. key)
  end, {
    when = function()
      return typing()
    end,
  })
end

-- Rotation. Recording starts from the menu and shows a live count on the
-- status strip; Enter saves it into the selected slot, kept to the turbo
-- keys, and Escape cancels. The play key plays the selected slot once;
-- pressing it again restarts it, and a stop key, opening chat, the target
-- dying, leaving the game, starting a recording or changing the slot ends it.
-- It never plays while recording.

-- With the guard on, a rotation needs a living enemy targeted. An unreadable
-- grid lets it through, as it does turbo.
local function may_attack()
  if not (cfg.rotation_guard and game) then
    return true
  end
  local target = enemy()
  return target ~= nil and not target.dead
end

local function start_recording()
  stop_playing()
  if not pcall(rotation.start) then
    overlay.notice("problem", "Cannot record", "Another recording is running in Rebind")
    return
  end
  show_status()
end

local function finish_recording(save)
  if not save then
    rotation.cancel()
    show_status()
    overlay.notice("done", "Recording cancelled", "Slot " .. cfg.rotation_slot .. " is unchanged")
    return
  end
  local presses = rotation.stop(ability_keys, turbo_taps)
  show_status()
  if presses == 0 then
    overlay.notice("problem", "Nothing recorded", "Press your Turbo keys while recording")
    return
  end
  show_options_status()
  overlay.notice(
    "done",
    "Rotation saved · slot " .. cfg.rotation_slot,
    presses .. " presses · " .. pass_length(),
    keys.play
  )
end

-- While recording, the play key stands aside, so its press reaches the turbo
-- bind and the game gets what the recording takes.
rb.bind(cfg.rotation_play, function()
  if not rotation.ready() then
    overlay.notice("problem", "Slot " .. cfg.rotation_slot .. " is empty", "Record one from the menu", keys.menu)
    return
  end
  if not may_attack() then
    local target = enemy()
    overlay.notice("problem", if target and target.dead then "Target is dead" else "No enemy target", "Target a living enemy first")
    return
  end
  stop_playing()
  local pass = {}
  playing = pass
  show_status()
  rb.run(function()
    rotation.play(function()
      return playing == pass and not typing() and may_attack()
    end, cfg.rotation_speed / 100)
    if playing == pass then
      playing = nil
      show_status()
    end
  end)
end, {
  when = function()
    return not (typing() or rotation.recording())
  end,
})

local function next_slot()
  stop_playing()
  cfg.rotation_slot = cfg.rotation_slot % rotation.SLOTS + 1
  rotation.select(cfg.rotation_slot)
  show_options_status()
  overlay.notice(
    "done",
    "Slot " .. cfg.rotation_slot .. " of " .. rotation.SLOTS,
    if rotation.ready() then pass_length() else "Empty · record one from the menu",
    keys.play
  )
end

-- Enter and Escape are taken only while recording; otherwise they reach the
-- game as usual (Enter still opens chat).
for _, key in { "Enter", "Escape" } do
  rb.bind(key, function()
    finish_recording(key == "Enter")
  end, { when = rotation.recording })
end

-- Chat lines. The leave key and the quick command keys type into the game's
-- chat box (lib/chat.luau), which needs the grid to see the box open and
-- close. Not while recording, when Enter and Escape are the recording's, and
-- one at a time.
local function may_send()
  return not rotation.recording() and not chat.sending()
end

local function addon_missing_notice()
  overlay.notice("problem", "gcdeath addon missing", "Install it from the menu", keys.menu)
end

-- Sends chat lines (lib/chat.luau), ending a playing rotation first so it
-- types nothing into them. Coroutine only, and only once the grid is found.
local function send_lines(lines)
  stop_playing()
  return chat.send(lines)
end

-- Anti-AFK: send /stand, then right-drag the mouse so the character model
-- turns. The turn goes out and back, so the game sees real input while the
-- player ends up facing the same way. One run at a time: a routine that types
-- into chat takes a quarter of a second, which is longer than the timer's
-- interval.
--
-- /stand goes unconditionally. The grid used to carry a "player is seated"
-- flag so this could skip the chat line, but the client it was probed on gave
-- no working signal, and waiting for a "yes" that never came left anti-AFK
-- doing nothing but the turn. Sending /stand while already standing is a
-- no-op in the game, so it is cheaper to always ask.
local afk_task = nil

local function anti_afk()
  afk_task = rb.run(function()
    -- an error here would stop the whole script, and this runs unattended
    local ok, did = pcall(function()
      -- a text box with focus would take the drag as typing, so leave it for
      -- the next tick rather than resetting the idle clock
      if grid.typing() then
        return false
      end
      if cfg.afk_stand then
        local why = send_lines({ "/stand" })
        if why then
          rb.log.warn("anti-AFK: " .. why)
        end
      end
      -- Two drags the same length, out and back, in a few small steps with a
      -- little vertical jitter so the path is not a straight line. The
      -- jitter is summed and undone at the end: over hours of idling,
      -- jitter that did not cancel would walk the camera off centre.
      local steps = 6
      local step = math.floor(cfg.afk_turn / steps)
      local drift_y = 0
      rb.hid.down("Mouse2")
      for i = 1, steps * 2 do
        local dx = if i <= steps then step else -step
        local dy = math.floor(rb.math.gaussian(0, 1.2))
        drift_y += dy
        rb.hid.move(dx, dy)
        rb.sleep(12)
      end
      if drift_y ~= 0 then
        rb.hid.move(0, -drift_y)
      end
      return true
    end)
    -- released whatever happened above, so a failed turn cannot leave the
    -- right button held in the game
    rb.hid.up("Mouse2")
    if ok and not did then
      -- a text box was open: nothing was sent, so try again on the next tick
      return
    end
    if not ok then
      rb.log.error("anti-AFK: " .. tostring(did))
    end
    mark_activity()
  end)
end

-- Leave group: no slash command leaves a party, so the game's own function
-- does, under whichever name the client has it. The first press arms it and
-- the strip counts down; a second within the window leaves.
local LEAVE_COMMAND = "/run (C_PartyInfo and C_PartyInfo.LeaveParty or LeaveParty)()"
-- how long the game gets to drop the player from the group
local LEFT_MS = 2000

local function leave_group()
  if not may_send() then
    return
  end
  if not game then
    addon_missing_notice()
    return
  end
  if not game.in_group then
    overlay.notice("problem", "Not in a group")
    return
  end
  if not leave_wait() then
    leave_armed_at = rb.system.time()
    show_status()
    return
  end
  leave_armed_at = nil
  rb.run(function()
    local lines = { LEAVE_COMMAND }
    local said = if cfg.leave_say and cfg.leave_message ~= "" then cfg.leave_message else nil
    if said then
      table.insert(lines, 1, "/p " .. said)
    end
    local problem = send_lines(lines)
    if problem then
      overlay.notice("problem", "Did not leave the group", problem)
      return
    end
    -- the grid, not the command having gone out, says whether it worked
    local waited = 0
    while game and game.in_group and waited < LEFT_MS do
      rb.sleep(100)
      waited += 100
    end
    if game and game.in_group then
      overlay.notice("problem", "Still in the group", "WoW did not act on the leave command")
    else
      overlay.notice("done", "Left the group", said and "Said: " .. said)
    end
  end)
end

rb.bind(cfg.leave_key, leave_group)

-- Quick commands from Options: "F6=/readycheck" sends that line on F6. An
-- entry that is not key=line is skipped with a line in the log. A key name
-- Rebind does not know binds but never fires; the menu lists every key so a
-- typo shows there.
local commands = {}
for _, entry in cfg.commands do
  local key, line = entry:match("^([^=]+)=(.+)$")
  if key then
    rb.bind(key, function()
      if not may_send() then
        return
      end
      if chat_open == nil then
        addon_missing_notice()
        return
      end
      rb.run(function()
        local problem = send_lines({ line })
        if problem then
          overlay.notice("problem", "Quick command not sent", problem, pretty(key))
        end
      end)
    end, {
      -- typing, the key types as any other would
      when = function()
        return not typing()
      end,
    })
    table.insert(commands, { key = key, line = line })
  else
    rb.log.warn("quick command skipped: " .. entry)
  end
end

-- The menu's quick command list: one line per command, cut to fit the notice.
local function list_commands()
  if #commands == 0 then
    overlay.notice("welcome", "Quick commands", "None set: Options > Group & chat")
    return
  end
  local lines = {}
  for i = 1, math.min(#commands, 6) do
    local line = commands[i].line
    if utf8.len(line) > 40 then
      line = line:sub(1, utf8.offset(line, 40) - 1) .. "…"
    end
    table.insert(lines, pretty(commands[i].key) .. "  " .. line)
  end
  overlay.notice("welcome", "Quick commands", table.concat(lines, "\n"))
end

-- Copies the bundled addon into the focused game's own AddOns folder, found
-- from its process, so the right WoW install gets it. rb.system.exec runs
-- through cmd.exe /C, which mangles quoted arguments, and the game's path has
-- spaces, so the copy lives in addon/install.ps1, started from its own folder
-- with nothing but a pid on the command line. script_dir() answers with the
-- \\?\ long-path prefix, which turns off path normalization, so the folder is
-- joined with a backslash: a forward slash there makes the path invalid.
local function install_addon()
  local handle = rb.window.get_foreground()
  if not handle then
    return
  end
  local pid = rb.window.get_pid(handle)
  rb.run(function()
    local result = rb.system.exec(
      "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"
        .. " -NoProfile -ExecutionPolicy Bypass -File install.ps1 " .. pid,
      { cwd = rb.file.script_dir() .. "\\addon", timeout = 15000 }
    )
    if result.exit ~= 0 then
      rb.log.error("addon install: " .. result.stderr)
      overlay.notice("problem", "gcdeath addon not installed", result.stderr:match("[^\r\n]+") or "exit " .. result.exit)
      return
    end
    rb.log.info("addon installed to " .. result.stdout)
    overlay.notice("done", "gcdeath addon installed", "Type /reload in WoW to load it")
  end)
end

-- The menu: one row per feature, combat first, then group, then utility,
-- each hint the state now. A row with keep reopens the menu on itself to show
-- its new state.
local function menu_build()
  local ready = chat_open ~= nil
  local slot = "slot " .. cfg.rotation_slot .. " of " .. rotation.SLOTS
  local leave_left = leave_wait()
  local items = {
    {
      label = "Turbo",
      hint = on_off(cfg.enabled),
      action = menu_toggle("enabled", "Turbo", "Hold a Turbo key to repeat it", "Keys press once, as normal"),
      keep = true,
    },
    {
      label = "Record rotation",
      hint = "into slot " .. cfg.rotation_slot .. " · " .. (if rotation.ready() then "replaces " .. pass_length() else "empty"),
      action = start_recording,
    },
    { label = "Next slot", hint = slot, action = next_slot, keep = true },
    {
      label = "Target health",
      hint = on_off(cfg.target_overlay),
      action = menu_toggle("target_overlay", "Target health", "Your enemy target's health shows on the strip", "Only the Execute alert shows"),
      keep = true,
    },
    {
      label = "Execute alert",
      hint = if cfg.execute_below == "off" then "off" else "below " .. cfg.execute_below,
      action = function()
        cfg.execute_below = EXECUTE_CHOICES[table.find(EXECUTE_CHOICES, cfg.execute_below) % #EXECUTE_CHOICES + 1]
        overlay.notice(
          "done",
          "Execute alert " .. (if cfg.execute_below == "off" then "OFF" else "below " .. cfg.execute_below),
          "Shows on the strip"
        )
      end,
      keep = true,
    },
    {
      label = "Interrupt",
      hint = on_off(cfg.interrupt_enabled),
      action = menu_toggle(
        "interrupt_enabled",
        "Interrupt",
        "Restart the script to bind " .. pretty(cfg.interrupt_focus_key) .. " and " .. pretty(cfg.interrupt_enemy_key),
        "Restart the script to give " .. pretty(cfg.interrupt_focus_key) .. " and " .. pretty(cfg.interrupt_enemy_key) .. " back"
      ),
      keep = true,
    },
    {
      label = "Mana guard",
      hint = on_off(cfg.mana_guard_enabled),
      action = menu_toggle(
        "mana_guard_enabled",
        "Mana guard",
        "Guarded keys go only at or below their mana limit",
        "Guarded keys go at any mana"
      ),
      keep = true,
    },
    {
      label = "Cast guard",
      hint = on_off(cfg.cast_guard_enabled),
      action = menu_toggle(
        "cast_guard_enabled",
        "Cast guard",
        "Guarded keys do nothing while a protected spell is cast",
        "Guarded keys always reach WoW"
      ),
      keep = true,
    },
    {
      label = "Totem attack",
      hint = on_off(cfg.totem_enabled),
      action = menu_toggle(
        "totem_enabled",
        "Totem attack",
        pretty(cfg.totem_key) .. " sends the pet at a Tremor under the mouse or a targeted totem",
        pretty(cfg.totem_key) .. " is your usual pet attack again"
      ),
      keep = true,
    },
    {
      label = "Pause while typing",
      hint = on_off(cfg.chat_detect),
      action = menu_toggle("chat_detect", "Pause while typing", "Turbo pauses while you type", "Turbo keeps going in chat boxes"),
      keep = true,
    },
    -- the arming pick reopens on the confirm row; the confirming one closes,
    -- as it types into chat
    if leave_left
      then {
        label = "Leave group: confirm",
        hint = "Enter leaves · " .. math.ceil(leave_left / 1000) .. " s",
        -- the hint's countdown is fixed while the menu is open, so a pick
        -- after it ran out must not arm the leave again
        action = function()
          if leave_wait() then
            leave_group()
          else
            overlay.notice("problem", "Leave group timed out", "Pick Leave group again")
          end
        end,
      }
      else {
        label = "Leave group",
        hint = (if cfg.leave_say and cfg.leave_message ~= "" then "says goodbye" else "silent") .. " · " .. keys.leave,
        action = leave_group,
        keep = true,
      },
    {
      label = "Anti-AFK",
      hint = on_off(cfg.afk_enabled),
      action = menu_toggle(
        "afk_enabled",
        "Anti-AFK",
        "Stands you up, then turns the character after " .. clock(cfg.afk_interval_s) .. " idle",
        "WoW will flag you AFK after 5 min idle"
      ),
      keep = true,
    },
    {
      label = "Windows key guard",
      hint = on_off(cfg.win_guard),
      action = menu_toggle("win_guard", "Windows key guard", "The Windows keys do nothing in WoW", "The Windows keys work again"),
      keep = true,
    },
    {
      label = "Quick commands",
      hint = if #commands == 0 then "none set" elseif #commands == 1 then "1 key" else #commands .. " keys",
      action = list_commands,
    },
    { label = "gcdeath addon", hint = if ready then "ready" else "missing · install", action = install_addon },
  }
  return items, "v" .. VERSION .. " · Slot " .. cfg.rotation_slot .. " of " .. rotation.SLOTS .. " · gcdeath " .. (if ready then "ready" else "missing")
end

rb.bind(cfg.menu_key, function()
  if not rotation.recording() then
    overlay.toggle_menu(menu_build)
  end
end)

-- A recording ended by leaving the game, by its slot, said on the next focus:
-- a notice at blur would show over the window the player switched to.
local pending_cancel = nil

-- Leaving the game pauses the loops, possibly mid-tap; release every turbo
-- key so nothing stays pressed in the window you switch to, and end a
-- rotation that is playing so it sends nothing there. A recording is
-- cancelled: its Enter and Escape only reach this script in the game, and
-- what is typed elsewhere is no part of a rotation. With that, no setting can
-- change mid-recording either, as Options is another window. The status
-- strip belongs over the game only, so it goes too, and comes back when the
-- game is in front again; Rebind closes the menu itself.
rb.on("blur", function()
  for _, ability in ability_keys do
    rb.hid.up(ability.key)
  end
  -- an anti-AFK turn in flight would otherwise keep dragging, or resume and
  -- drag, in the window the player switched to
  if afk_task and afk_task:is_running() then
    afk_task:stop()
  end
  rb.hid.up("Mouse2")
  stop_playing()
  if rotation.recording() then
    rotation.cancel()
    pending_cancel = cfg.rotation_slot
  end
  overlay.status(nil)
end)

-- Clear focus on death: one press per death. It is armed again once the
-- focus is gone or alive and you are alive, so a key with no macro behind it
-- is pressed once, not every tick. Not while a chat line is open or on its
-- way, where the press would be typed.
local focus_cleared = false

local function clear_focus_on_death()
  if not cfg.focus_clear then
    return
  end
  if not grid.focus_or_you_dead() then
    focus_cleared = false
  elseif not focus_cleared and not chat.sending() and not grid.typing() then
    rb.hid.combo(bare(cfg.focus_clear_key))
    focus_cleared = true
  end
end

-- Priority key. Priority spells from Options: "9=Curse of Weakness" is the
-- WoW key that casts that spell. priority_order holds the spell names, most
-- important first, and priority_keys the key for each. The player's macros on
-- them cast at the mouseover first, then the target, as the key's own choice
-- does. An entry that is not key=spell is skipped with a line in the log.
local priority_order, priority_keys = {}, {}
for _, entry in cfg.priority_spells do
  local key, spell = entry:match("^([^=]+)=(.+)$")
  if key then
    table.insert(priority_order, spell)
    priority_keys[spell] = key
  else
    rb.log.warn("priority spell skipped: " .. entry)
  end
end

-- The class's spell facts in priority order, leaving out a priority spell
-- the class does not have.
local function priority_facts(spells)
  local facts = {}
  for _, name in priority_order do
    for _, fact in spells do
      if fact.name == name then
        table.insert(facts, fact)
      end
    end
  end
  return facts
end

-- Every tracked cast of yours that goes off, from this key or any other, is
-- recorded on the enemy it hit: the addon's cast counter says one went off
-- and which spell, and the panel's last row says on whom. A press the game
-- refused (range, line of sight, the global cooldown) never moves the
-- counter, so it is not counted. seen_casts is the counter at the last look.
local seen_casts = nil
-- This key's last press: { spell, name, at }. A cast of that spell soon after
-- is credited to that enemy without reading the panel's last row, as OCR
-- holds the engine lock for tens of milliseconds; casts from other keys still
-- read it.
local last_press = nil
-- long enough for a spell's cast time and the addon's next redraw
local PRESS_CREDIT_MS = 3000

local function priority_log(message)
  if cfg.priority_debug then
    rb.log.info("priority key: " .. message)
  end
end

-- What the panel last said of each unit, kept while its serial holds still:
-- token -> { serial, unit }. A unit's class, creature type, name and whether
-- it is a player never change, so a tap reuses the read instead of paying for
-- OCR again.
local unit_cache = {}

-- The panel's unit for "target", "mouseover" or "focus", with `player` from the bit
-- grid, from the cache while its serial holds, else read afresh and cached
-- when it read cleanly: the class snapped to a known word and the serial
-- unchanged across the read, so the row read is the unit the serial names.
-- Second result: whether it was cached. Coroutine only.
local function panel_unit(token)
  local serial = grid.serial(token)
  local cached = unit_cache[token]
  if cached and serial ~= nil and cached.serial == serial then
    return cached.unit, true
  end
  local unit = grid.unit(token)
  if unit then
    unit.player = grid.is_player(token)
  end
  if unit and unit.class and serial ~= nil and grid.serial(token) == serial then
    unit_cache[token] = { serial = serial, unit = unit }
  end
  return unit, false
end

-- Records the cast when the counter has moved since the last look: one read
-- when it has not. Casts are at least a global cooldown apart, so the timer's
-- look every 250 ms sees each. Coroutine only (the name is an OCR read).
-- The fingerprint of your target or mouseover when it bears `name`, for a
-- cast another key sent: the cast names its target, not which of several
-- enemies sharing the name it was. Nil when neither bears it.
local function fingerprint_by_name(name: string?): number?
  if not name then
    return nil
  end
  for _, token in { "target", "mouseover" } do
    local unit = panel_unit(token)
    if unit and unit.name and grid.fold(unit.name) == grid.fold(name) then
      return grid.fingerprint(token)
    end
  end
  return nil
end

local function confirm_casts()
  local count = grid.cast_count()
  if count == nil or count == seen_casts then
    return
  end
  local cast = grid.player_cast()
  if not cast or cast.count == seen_casts then
    return
  end
  -- set before the read, so a look from the timer meanwhile records it once
  local first_look = seen_casts == nil
  seen_casts = cast.count
  local facts = class and classes[class]
  local fact = facts and facts.spells[cast.kind]
  if fact and not first_look then
    local press = last_press
    local credited = press ~= nil and press.spell == fact.name and rb.system.time() - press.at < PRESS_CREDIT_MS
    local name = if credited then press.name else grid.cast_target()
    local id = if credited then press.id else fingerprint_by_name(name)
    if credited then
      last_press = nil
    end
    priority.landed(name, id, fact, rb.system.time(), facts.spells)
    priority_log(("cast %s landed on %q #%s%s"):format(fact.name, name or "?", tostring(id), if credited then " (from this key)" else ""))
  end
end

-- An enemy dies and comes back clean, so what was on it is forgotten when the
-- timer sees your target turn dead. Its name is the cached read, as the
-- target serial has not moved since it was alive. Coroutine only.
local target_dead = false

local function forget_dead_target()
  local dead = game ~= nil and game.target ~= nil and game.target.dead
  if dead and not target_dead then
    local unit = panel_unit("target")
    priority.forget(unit and unit.name, grid.fingerprint("target"))
    priority_log(("target %q died: forgotten"):format(unit and unit.name or "?"))
  end
  target_dead = dead
end

-- One tap at a living enemy under the mouse, else a living enemy target:
-- presses the chosen spell's key and returns true. Returns false only with no
-- enemy (or the grid unread) or no spells for your class, the cases the key
-- itself may pass to WoW. Reasons go to the debug log.
-- Reads the fewest squares it can and the panel row only when the unit
-- changed, as the time they take is how late the spell key goes out.
-- Recording casts is left to the timer: it looks four times a second, well
-- inside the global cooldown that follows any cast. Coroutine only.
local function priority_tap(): boolean
  local started = rb.system.time()
  local token = grid.living_enemy()
  if not token then
    priority_log("no living enemy under the mouse or targeted")
    return false
  end
  local facts = class and classes[class]
  if not facts then
    priority_log(("class %s is not in lib/classes.luau"):format(tostring(class)))
    return false
  end
  -- An enemy the panel could not name is chosen for as an NPC (for a
  -- Warlock, Curse of the Elements, which helps against anyone) rather than
  -- given nothing; its cast is left to the panel's last row to credit.
  local read, cached = panel_unit(token)
  local unit = if read then table.clone(read) else {}
  unit.id = grid.fingerprint(token)
  local spell = priority.choose(priority_facts(facts.spells), unit, rb.system.time())
  local key = spell and priority_keys[spell]
  if key then
    -- short of mana, its fallback goes instead, and no cast of the spell is
    -- awaited
    local sent = mana_key(key)
    rb.hid.combo(sent)
    last_press = if sent == key and (read or unit.id) then { spell = spell, name = unit.name, id = unit.id, at = rb.system.time() } else nil
    key = sent
  end
  priority_log(("%s %s%s/%s %q #%s -> %s (%s%d ms%s)"):format(
    token, tostring(unit.class), if unit.player == false then " npc" else "", tostring(unit.creature_type),
    unit.name or "?", tostring(unit.id), spell or "nothing", if key then "key " .. key .. ", " else "",
    rb.system.time() - started, if cached then ", cached" else ""))
  return true
end

-- The key taps once at once and, held with Turbo on, again after Turbo's
-- wait and then every press length plus gap, choosing afresh each tap, as a
-- Turbo key repeats. One loop at a time. The bind takes the key, except with
-- a modifier its setting does not name (extra_modifier); with
-- "Let the key through to WoW" a tap with no enemy sends the key itself, on
-- the first tap, or on every tap when it is a Turbo key, as Turbo would have.
-- Only then: sent beside a priority spell, whatever WoW has on the key would
-- race it for the global cooldown. And only while the hold has met no enemy
-- yet: a target switch mid-hold leaves a tap or two with none, and the key
-- sent then lands on the new target.
local priority_task = nil
-- when the player let go of the key, from the bind's release: the hold ends
-- on that, not on polling the key, so not a tap goes out after release
local priority_released_at = nil

if priority_key then
  rb.bind(cfg.priority_key, function()
    if extra_modifier(priority_mods) then
      turbo_press(bare(cfg.priority_key), priority_gap)
      return
    end
    priority_released_at = nil
    if priority_task and priority_task:is_running() then
      return
    end
    local key = bare(cfg.priority_key)
    priority_task = rb.run(function()
      local started, taps = rb.system.time(), 0
      priority_log("key down")
      -- Taps keep Turbo's beat: each is due a fixed time after the last was
      -- due, so the reads and the held press come out of the wait rather than
      -- adding to it, and the key repeats as fast as a Turbo key.
      local due = started
      local first = true
      local met_enemy = false
      repeat
        if not (chat.sending() or typing()) then
          met_enemy = priority_tap() or met_enemy
          if not met_enemy and cfg.priority_pass and (first or priority_turbo) then
            -- held for Turbo's press length, as a Turbo tap is: WoW shows a
            -- button pressed only while its key is down, so an instant press
            -- works but never lights the button
            local tap = mana_key(key)
            rb.hid.down(tap)
            rb.sleep(cfg.hold)
            rb.hid.up(tap)
            priority_log("let through: " .. tap)
          end
        end
        taps += 1
        -- a tap that ran past its slot (an OCR read) does not leave the next
        -- ones bunched up to catch up: the beat restarts from now
        due = math.max(due, rb.system.time() - (cfg.hold + cfg.gap))
          + (if first then cfg.start_delay else cfg.hold + cfg.gap)
        first = false
        rb.sleep(math.max(1, due - rb.system.time()))
      -- the key's own state backs the release up, so a missed release cannot
      -- leave the loop running
      until priority_released_at or not cfg.enabled or not rb.input.is_down(key)
      priority_log(("key up after %d taps, %d ms; stopped %d ms after release"):format(
        taps, rb.system.time() - started, rb.system.time() - (priority_released_at or rb.system.time())))
    end)
  end, {
    -- With a modifier the setting does not name, the press is a Turbo key's
    -- when the key is on the Turbo list, and else goes to WoW untouched.
    when = function()
      if extra_modifier(priority_mods) then
        return priority_turbo and not overlay.menu_open() and (chat.sending() or turbo_active())
      end
      -- Typing, the key types; with the menu open, it picks a row, as for every
      -- other key that can be a letter or a digit. A chat line of the script's
      -- own on its way takes the key without a tap: the loop checks for it.
      return not (typing() or overlay.menu_open() or rotation.recording())
    end,
    release = function()
      priority_released_at = rb.system.time()
    end,
  })
end

-- The first of your class's gates (lib/classes.luau) whose spell is known
-- now, as a Warlock's Spell Lock is while the Felhunter is out, or nil: one
-- read per gate tried, and none for a class this script has no gates for.
local function known_gate()
  local facts = class and classes[class]
  if not facts then
    return nil
  end
  for i, gate in facts.gates do
    if grid.gate_known(i) then
      return gate
    end
  end
  return nil
end

-- Why `gate` should not go at `token` now, as the strip says it, or nil when
-- it should, from the old WeakAuras "cs immune" check. Range comes first, as
-- it costs one pixel read: a spell the game says cannot reach the unit would
-- have the pet run in and land too late, so nothing goes. A gate with types
-- lands on those creature types only (a Succubus sent at anything else runs
-- all the way there before the game says "Invalid target"). An interrupt
-- (casts) goes never at its `never` classes, at a bait cast never, at its
-- `always` classes any time, and at anyone else while casting something that
-- can be interrupted. Class rules are for players: NPCs report a class too,
-- mostly WARRIOR on this client, and would never be interrupted. Channels
-- count as casts (the old helper missed them, so Health Funnel never
-- matched). A cast name, class or type the OCR cannot read counts against
-- nothing, so an unreadable panel lets the key through. Coroutine only: the
-- class, type and cast name can be OCR reads.
local function gate_refusal(gate, token: string): string?
  if grid.gate_out_of_range(token) then
    return if gate.pet then "Pet out of range" else "Out of range"
  end
  local unit = if gate.types or grid.is_player(token) then panel_unit(token) else nil
  local kind = unit and unit.creature_type
  if gate.types and kind and not table.find(gate.types, kind) then
    return kind
  end
  if not gate.casts then
    return nil
  end
  local class_read = unit and unit.player and unit.class
  if class_read and table.find(gate.never, class_read) then
    return class_read
  end
  local cast = grid.cast(token)
  if cast and cast.interruptible then
    return grid.snap(grid.cast_name(token), cfg.interrupt_bait)
  end
  if class_read and table.find(gate.always, class_read) then
    return nil
  end
  return if cast then "can't interrupt" else "not casting"
end

-- As the old helper did, a press reads the pixels afresh, as a cast starts or
-- ends in less than the loop's quarter second, and either swallows the key or
-- sends the same key on; there is no fallback to another unit. The macros
-- cast the spell of whichever gate is known at the same unit (a Warlock's
-- Spell Lock, or Seduction with a Succubus out), so the keys gate that one.
-- With no gate's spell known, or no living enemy on the key's unit, it goes
-- on untouched.
-- Not while typing, recording or the menu is open, when the key reaches WoW
-- as it is. The press also reads the typing square itself, as the loop's
-- reading can be a quarter second old and a refusal would eat a letter.
-- Held, the key repeats on Turbo's beat as the guards below do, judging afresh
-- each time: a press refused, or sent while the pet is still on its global
-- cooldown, is tried again, and once the interrupt lands the cast is gone and
-- the refusals stop it. The log takes a line only when the outcome changes,
-- as a held key is many presses. One loop per key.
for _, interrupt in INTERRUPTS do
  local task = nil
  rb.bind(cfg[interrupt.setting], function()
    if extra_modifier(interrupt.mods) then
      turbo_press(bare(cfg[interrupt.setting]), interrupt.gap)
      return
    end
    if task and task:is_running() then
      return
    end
    task = rb.run(function()
      local wait, logged = cfg.start_delay, nil
      repeat
        -- A modifier added mid-hold changes the input to that chord (Shift+D is
        -- Devour Magic at the target), so it goes on exactly as a fresh press of
        -- the chord would: repeating through Turbo when the key is a Turbo key,
        -- else one tap of the bare key with the modifier still down (not a
        -- combo, which would let go of it). Either way the gated hold is over.
        if extra_modifier(interrupt.mods) then
          if interrupt.turbo then
            turbo_press(bare(cfg[interrupt.setting]), interrupt.gap)
          else
            rb.hid.down(interrupt.key)
            rb.sleep(cfg.hold)
            rb.hid.up(interrupt.key)
          end
          break
        end
        local gate = if grid.typing() then nil else known_gate()
        local token = if gate then interrupt.unit() else nil
        local reason = if token then gate_refusal(gate, token) else nil
        local outcome = if reason then "NO " .. gate.label .. " " .. token .. ": " .. reason
          else (if gate then gate.label .. " " else "") .. "sent " .. (token or "untouched")
        if outcome ~= logged then
          rb.log.info(outcome)
          logged = outcome
        end
        if reason then
          refused = { text = outcome, at = rb.system.time() }
          show_status()
        else
          rb.hid.combo(bare(cfg[interrupt.setting]))
        end
        rb.sleep(wait)
        wait = cfg.gap
      until not (turbo_active() and rb.input.is_down(interrupt.key))
    end)
  end, {
    when = function()
      if not cfg.interrupt_enabled then
        return false
      end
      if extra_modifier(interrupt.mods) then
        return interrupt.turbo and not overlay.menu_open() and (chat.sending() or turbo_active())
      end
      return may_take_key()
    end,
  })
end

-- Mana and cast guards: as the Interrupt keys do, a press reads the pixels
-- afresh, and the typing square too, then either swallows the key or sends
-- it on; each guard has its own reason to refuse. Their keys are chords on
-- Turbo keys (Shift+2, Ctrl+1): a bind naming the modifier takes the press
-- before the Turbo bind on the bare key, as the play key's does, so plain 2
-- stays a Turbo key, and a guard standing aside hands the press to Turbo.
-- What goes on is the bare key: the player's modifier is still down, so WoW
-- gets the chord, as from a Turbo key pressed with a modifier, and a combo
-- would let go of a Shift the player still holds.
local function mana_refusal(guard): string?
  local mana = grid.mana()
  return if mana and mana > guard.limit then "NO " .. pretty(guard.key) .. " " .. mana .. "%" else nil
end

-- One read: a second press of the macro would /stopcasting the protected
-- cast, which only the addon knows for your class (a Warlock's summons).
local function cast_refusal(guard): string?
  return if grid.protected_cast() then "NO " .. pretty(guard.key) .. " casting" else nil
end

-- Mana guards from Options: "LShift+2=70" lets LShift+2 through only at or
-- below 70% mana. An entry that is not key=number is skipped with a line in
-- the log.
local GUARDS = {}
for _, entry in cfg.mana_guards do
  local key, limit = entry:match("^(.+)=(%d+)$")
  if key then
    table.insert(GUARDS, { enabled = "mana_guard_enabled", key = key, limit = tonumber(limit), refusal = mana_refusal })
  else
    rb.log.warn("mana guard skipped: " .. entry)
  end
end
for _, key in cfg.cast_guard_keys do
  table.insert(GUARDS, { enabled = "cast_guard_enabled", key = key, refusal = cast_refusal })
end
-- Held, a guard key repeats on Turbo's beat (its wait, press length and gap),
-- as the Turbo key it is a chord of would, checking afresh before every tap:
-- held Life Tap taps until the mana limit, then stops tapping. A tap is held
-- for the press length so WoW lights the button. One loop per guard.
for _, guard in GUARDS do
  local mods = modifiers_of(bare(guard.key):lower())
  local sent = bare(guard.key):match("[^+]+$")
  guarded_chords[sent:lower()] = guarded_chords[sent:lower()] or {}
  table.insert(guarded_chords[sent:lower()], mods)
  local task = nil
  rb.bind(guard.key, function()
    if task and task:is_running() then
      return
    end
    task = rb.run(function()
      local wait = cfg.start_delay
      repeat
        local reason = if not grid.typing() then guard.refusal(guard) else nil
        if reason then
          refused = { text = reason, at = rb.system.time() }
          show_status()
        else
          rb.hid.down(sent)
          rb.sleep(cfg.hold)
          rb.hid.up(sent)
        end
        rb.sleep(wait)
        wait = cfg.gap
      until not (turbo_active() and rb.input.is_down(sent))
    end)
  end, {
    when = function()
      return cfg[guard.enabled] and not extra_modifier(mods) and may_take_key()
    end,
  })
end

-- Totem attack, the old wow.ahk's two rules: a Tremor Totem under the mouse
-- comes first, as it breaks your Fear, then any totem you have targeted.
local TOTEM_KEYS = { mouseover = "totem_mouseover_key", target = "totem_target_key" }

-- The totem to send the pet at now, or nil. The panel names each unit once
-- and the cache keeps it while the unit holds, so a look costs a few pixel
-- reads. Coroutine only.
local function totem_unit(): string?
  if grid.living_enemy() == "mouseover" then
    local unit = panel_unit("mouseover")
    if unit and unit.name == "Tremor Totem" then
      return "mouseover"
    end
  end
  local target = enemy()
  if target and not target.dead then
    local unit = panel_unit("target")
    if unit and unit.creature_type == "Totem" then
      return "target"
    end
  end
  return nil
end

-- The bind takes the key only while the loop has seen a totem; any other
-- press, a scroll included, reaches WoW untouched. The token is read once,
-- as the loop may clear it between the check and the press.
rb.bind(cfg.totem_key, function()
  local token = totem_token
  if token then
    rb.hid.combo(bare(cfg[TOTEM_KEYS[token]]))
  end
end, {
  when = function()
    return cfg.totem_enabled and totem_token ~= nil and may_take_key()
  end,
})

-- The background loop. Its two halves take turns every 125 ms, so each runs
-- four times a second: one runs anti-AFK, reads the chat state, applies
-- Options and redraws, the other reads the group and the target and looks
-- for a cast of yours to record. It is a coroutine, not a timer, so every
-- screen read in it yields first (lib/grid.luau) and no key the player
-- presses waits behind more than one read.
local chat_turn = false

-- The Grid margin the addon was last sent (/gcdeath margin N), kept across
-- restarts: the addon saves it too, and starts at 0.
local MARGIN_PATH = "@data/grid-margin.json"
local margin_sent = if rb.file.exists(MARGIN_PATH) then rb.file.read_json(MARGIN_PATH).margin else 0
-- a value whose line did not go out, tried again only after a restart, so a
-- chat box that will not open is not pressed for four times a second
local margin_failed = nil

local function tick()
  if cfg.afk_enabled and not (afk_task and afk_task:is_running())
    and rb.system.time() - last_activity_at >= cfg.afk_interval_s * 1000 then
    anti_afk()
  end

  -- read even with Pause while typing off: the strip and menu show whether
  -- the addon is in
  chat_open = grid.chat()
  grid_checked = true
  -- read every time, not once per find: a loading screen can keep the grid
  -- "found" from one character to the next
  class = grid.player_class()
  -- the slot, colours and strip position may have been changed in Options
  if not (rotation.recording() or playing) then
    rotation.select(cfg.rotation_slot)
  end
  overlay.style(cfg.hud_theme, cfg.hud_position, grid.panel_top())
  show_options_status()
  show_status()
  -- a changed Grid margin goes to the addon once the grid is read and the
  -- chat box is free; the grid then moves, so it is searched for again
  if cfg.grid_margin ~= margin_sent and cfg.grid_margin ~= margin_failed
    and game and chat_open == false and may_send() and not playing then
    local problem = send_lines({ "/gcdeath margin " .. cfg.grid_margin })
    if problem then
      margin_failed = cfg.grid_margin
      rb.log.warn("grid margin not sent: " .. problem)
    else
      margin_sent = cfg.grid_margin
      rb.file.write_json(MARGIN_PATH, { margin = margin_sent })
      grid.lose()
    end
  end
end

-- The first time the game is focused, also say what to do first.
local welcomed = false

-- Coming back to WoW counts as activity, as time spent elsewhere is not idle
-- time the game saw, and applies what Options changed meanwhile before any
-- key is pressed. The window may have moved meanwhile, so the grid is
-- searched for again.
rb.on("focus", function()
  mark_activity()
  grid.lose()
  rb.run(function()
    tick()
    if not welcomed then
      welcomed = true
      local last = if chat_open == nil
        then keys.menu .. " > gcdeath addon installs the addon"
        else keys.menu .. " opens the menu"
      overlay.notice(
        "welcome",
        "gcdeath ready",
        "Hold a Turbo key to repeat it\n" .. keys.play .. " plays a recorded rotation\n" .. last,
        keys.menu
      )
    end
    if pending_cancel then
      overlay.notice("done", "Recording cancelled", "You left WoW · slot " .. pending_cancel .. " is unchanged")
      pending_cancel = nil
    end
  end)
end)

rb.run(function()
  while true do
    chat_turn = not chat_turn
    if chat_turn then
      tick()
    else
      game = grid.game()
      clear_focus_on_death()
      if next(mana_fallbacks) then
        no_mana = grid.no_mana() or {}
      end
      if priority_key then
        confirm_casts()
        forget_dead_target()
      end
      totem_token = if cfg.totem_enabled then totem_unit() else nil
      -- the panel row an Interrupt key's gate would read, so a press pays for
      -- the cast name alone: a player's class, or the creature type of a gate
      -- with types (a Warlock's Seduction)
      if cfg.interrupt_enabled then
        local gate = known_gate()
        if gate then
          for _, interrupt in INTERRUPTS do
            local token = interrupt.unit()
            if token and (gate.types or grid.is_player(token)) then
              panel_unit(token)
            end
          end
        end
      end
    end
    rb.sleep(125)
  end
end)
