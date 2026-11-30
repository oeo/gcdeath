-- GCD Goblin: turbo keypress, rotations and one-key chat commands for World
-- of Warcraft.
-- Turbo: a held key taps once at once, then repeats until released.
-- Rotation: record ability presses from the menu into one of four slots, then
--   tap a key to play the selected one once.
-- Target health: the enemy target's health on the status strip, and a red
--   EXECUTE there when it drops into execute range.
-- Leave group: one key, pressed twice, says a line in party chat and leaves.
-- Quick commands: keys that each send one chat line.
-- Anti-AFK: presses an unbound key when idle; any key, click or scroll
--   restarts the wait.
-- Windows key guard: the Windows keys do nothing while the game is focused.
-- Menu: an overlay menu (F10) that lists every feature with its state.
--
-- What the script knows of the game comes from the bundled PixelState addon's
-- pixels (lib/grid.luau). Without the addon, turbo, rotations and anti-AFK
-- still work; what needs the game's state says so.

local chat = require("lib.chat")
local grid = require("lib.grid")
local overlay = require("lib.overlay")
local rotation = require("lib.rotation")

-- shown in the menu; keep it as rebind.toml has it
local VERSION = "1.4.0"

-- "Execute alert below" choices; a choice's position minus one is the first
-- health band out of range
local EXECUTE_CHOICES = { "off", "12%", "25%", "37%", "50%" }

-- The Options tab. Fields show in the order they are built here, so this is
-- the panel's layout: per group the master switch, its key, then its
-- settings. The ids are the keys the player's saved values are stored by.
local cfg = rb.ui.schema({
  addon_status = rb.ui.button("PixelState addon: not checked yet", {
    tab = "General",
    group = "Status",
    label = "PixelState addon",
    tooltip = "Whether GCD Goblin can read the PixelState addon in WoW. Pause while typing, Target health, Execute alert, the rotation's enemy check, Leave group and Quick commands need it. Turbo, rotations and Anti-AFK work without it. Install it from the in-game menu, then type /reload.",
  }),
  slot_status = rb.ui.button("Rotation: not loaded yet", {
    tab = "General",
    group = "Status",
    label = "Selected rotation",
    tooltip = "What the selected slot holds. Record into it from the in-game menu.",
  }),
  menu_key = rb.ui.keybind("F10", {
    tab = "General",
    group = "Menu",
    label = "Menu key",
    tooltip = "Opens and closes the GCD Goblin menu in WoW. Every feature can be switched there. Not while recording. While it is open, Rebind takes Up, Down, Enter and Esc. Pick a key with no WoW binding.",
  }),
  chat_detect = rb.ui.toggle(true, {
    tab = "General",
    group = "Safety",
    label = "Pause while typing",
    tooltip = "While a WoW chat or text box has focus, Turbo pauses and a playing rotation stops, so nothing is typed into it. Needs the PixelState addon; without it Turbo keeps working.",
  }),
  win_guard = rb.ui.toggle(false, {
    tab = "General",
    group = "Safety",
    label = "Windows key guard",
    tooltip = "The Windows keys do nothing while the game is focused, so the Start menu never opens over it.",
  }),
  strip_always = rb.ui.toggle(true, {
    tab = "General",
    group = "Status strip",
    label = "Always show the strip",
    tooltip = "Keeps the strip on screen with Turbo and the selected slot, so you can see GCD Goblin is running. Off: it shows only while recording, playing, confirming a leave, or when Target health, Execute, Anti-AFK or a missing addon has something to show.",
  }),
  hud_position = rb.ui.select("Top left", { "Top left", "Top left, lower", "Top right", "Bottom left", "Bottom right" }, {
    tab = "General",
    group = "Status strip",
    label = "Strip position",
    tooltip = "Which corner of WoW's monitor the strip, notices and menu sit in, as one column inset from the edges it hugs. Top left, lower clears boss and objective bars. The Bottom places sit on the bottom edge, but above the PixelState grid in the bottom-left corner.",
  }),
  hud_theme = rb.ui.select("Goblin gold", { "Goblin gold", "Rebind", "Catppuccin", "Tokyo Night", "High contrast" }, {
    tab = "General",
    group = "Status strip",
    label = "Colours",
    tooltip = "Colours of the strip, notices and menu.",
  }),
  target_overlay = rb.ui.toggle(true, {
    tab = "General",
    group = "Status strip",
    label = "Strip: target health",
    tooltip = "An 8-step health bar for your enemy target; each step is 12.5%, and CASTING while it casts. Needs the PixelState addon.",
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
    tooltip = "A rotation will not start without a living enemy targeted, and stops when it dies. Needs the PixelState addon; without it, rotations always play.",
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
    tooltip = "When your enemy target drops below this, the strip shows a red EXECUTE, even with Strip: target health off. The addon reads health in eighths, so 12% means 12.5% and 37% means 37.5%. off: no alert. Needs the PixelState addon.",
  }),

  leave_key = rb.ui.keybind("F7", {
    tab = "Group & chat",
    group = "Leave group",
    label = "Leave group key",
    tooltip = "Press twice within 3 seconds to leave your party or raid; the strip counts down while it waits. Needs the PixelState addon and a group.",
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
    tooltip = "One key=chat line per entry, such as F6=/readycheck. The key sends that line. Use keys with no WoW binding. An entry that is not key=line is skipped (see Logs). A misspelt key never fires; check the menu's list. The in-game menu lists them. Restart the script after changing this list. Needs the PixelState addon.",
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

-- The corner a profile saved before the corner names still holds. overlay
-- maps these too, so the strip sits right either way; this rewrites the
-- setting once so Options shows the corner it is really using, not a blank
-- box that would snap back to Top left on the next click.
local OLD_PLACES = {
  Top = "Top left",
  ["Top, lower"] = "Top left, lower",
  Bottom = "Bottom left",
}
cfg.hud_position = OLD_PLACES[cfg.hud_position] or cfg.hud_position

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

-- What the timer last read from the grid: whether a text box has keyboard
-- focus, and the group and target (lib/grid.luau). Both are nil while the
-- grid cannot be read. grid_checked turns true at the first read, from when
-- a nil chat_open means the addon is missing.
local chat_open, game = nil, nil
local grid_checked = false

-- Turbo runs unless the player is typing, or a chat line of the script's own
-- is on its way. An unreadable grid counts as not typing, so turbo keeps
-- working; the strip says the addon is missing.
local function turbo_active()
  return cfg.enabled and not chat.sending() and not (cfg.chat_detect and grid.typing())
end

-- Turbo keys from Options: lower-case name -> { key, gap }, key the name as
-- typed and gap nil for "Gap between presses". "3:250" gives key 3 its own
-- 250 ms. They are also the keys a rotation records. Looked up in lower case,
-- as handlers and the recorder report a name as the key reference spells it
-- ("R", not "r"); bound and pressed by the name as typed, as only that is
-- known to reach the game.
local ability_keys = {}
for _, entry in cfg.keys do
  local key, gap = entry:match("^([^:]+):(%d+)$")
  key = key or entry
  ability_keys[key:lower()] = { key = key, gap = tonumber(gap) }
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
-- leave countdown or the pass playing, each with the keys that end it, else
-- the idle segments switched on in Options. The leave countdown comes before
-- the pass, as the leave key works while one plays, and a pass carries the
-- execute and casting cues, as it plays in the fight that needs them. nil when there is
-- nothing to show, which removes the strip.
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
  if playing then
    local progress = rotation.progress()
    local filled = math.floor(progress * 10)
    local spans = {
      { "▶ Slot " .. cfg.rotation_slot, "accent", true },
      " ",
      { string.rep("█", filled), "accent" },
      { string.rep("░", 10 - filled), "faint" },
      { ("%4d%%"):format(math.floor(progress * 100)), "text" },
      SEP,
      { "Move", "accent" },
      { " stops  ", "dim" },
      { keys.play, "accent" },
      { " restarts", "dim" },
    }
    local target = enemy()
    if target and in_execute_range(target) then
      table.insert(spans, SEP)
      table.insert(spans, { "EXECUTE", "danger", true })
    end
    if target and target.casting and not target.dead then
      table.insert(spans, SEP)
      table.insert(spans, { "CASTING", "warning", true })
    end
    return spans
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
  local paused = cfg.enabled and cfg.chat_detect and chat_open == true
  if cfg.strip_always then
    local turbo = if not cfg.enabled
      then { "OFF", "dim" }
      elseif paused then { "PAUSED", "warning", true }
      else { "ON", "positive", true }
    add({ "GCD", "accent", true }, "  ", { "Turbo ", "dim" }, turbo)
    local length = if rotation.ready() then pad(" " .. (pass_length():gsub(" ", "")), 6) else " empty"
    add({ "Slot " .. cfg.rotation_slot, "text" }, { length, "dim" })
  elseif paused and cfg.chat_overlay then
    -- with the strip shown only when it has something to say, a pause is that
    add({ "Turbo ", "dim" }, { "PAUSED", "warning", true })
  end
  if cfg.afk_enabled and cfg.afk_overlay then
    local left_ms = math.max(0, cfg.afk_interval_s * 1000 - (rb.system.time() - last_activity_at))
    add({ "AFK ", "dim" }, { clock(math.ceil(left_ms / 1000)), "text" })
  end
  local target = enemy()
  if target and in_execute_range(target) then
    add({ "EXECUTE ", "danger", true }, { string.rep("█", target.band + 1) .. string.rep("░", 7 - target.band), "danger", true })
  elseif target and cfg.target_overlay then
    if target.dead then
      add({ "Target  ", "dim" }, { "dead    ", "dim" })
    elseif target.band then
      add(
        { "Target  ", "dim" },
        { string.rep("█", target.band + 1), if target.band >= 4 then "positive" else "warning" },
        { string.rep("░", 7 - target.band), "faint" }
      )
    end
  end
  if target and target.casting and not target.dead then
    add({ "CASTING", "warning", true })
  end
  if grid_checked and chat_open == nil then
    add({ "! PixelState missing", "warning" })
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
      then { text = "PixelState addon: ready", active = true }
      else { text = "PixelState addon: missing (install from the menu)", active = false }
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

local function turbo(key, gap)
  rb.bind(key, function()
    if chat.sending() then
      return
    end
    rb.hid.combo(key) -- the first tap is never late
    local running = tasks[key]
    if running and running:is_running() then
      return
    end
    local task
    task = rb.run(function()
      rb.sleep(cfg.start_delay)
      while turbo_active() and rb.input.is_down(key) do
        rb.hid.down(key)
        rb.sleep(cfg.hold)
        rb.hid.up(key)
        rb.sleep(gap or cfg.gap)
      end
      if tasks[key] == task then
        tasks[key] = nil
      end
    end)
    tasks[key] = task
  end, {
    when = function()
      return not overlay.menu_open() and (chat.sending() or turbo_active())
    end,
  })
end

for _, ability in ability_keys do
  turbo(ability.key, ability.gap)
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
      return playing == pass and not (cfg.chat_detect and grid.typing()) and may_attack()
    end, cfg.rotation_speed / 100)
    if playing == pass then
      playing = nil
      show_status()
    end
  end)
end, {
  when = function()
    return not rotation.recording()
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
  overlay.notice("problem", "PixelState addon missing", "Install it from the menu", keys.menu)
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
-- flag so this could skip the chat line, but not every client can report it
-- (the 1.12 client this was probed on has no working signal; see PixelState
-- block 38), and waiting for a "yes" that never came left anti-AFK doing
-- nothing but the turn. Sending /stand while already standing is a no-op in
-- the game, so it is cheaper to always ask.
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
    end)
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
      overlay.notice("problem", "PixelState addon not installed", result.stderr:match("[^\r\n]+") or "exit " .. result.exit)
      return
    end
    rb.log.info("addon installed to " .. result.stdout)
    overlay.notice("done", "PixelState addon installed", "Type /reload in WoW to load it")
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
    { label = "PixelState addon", hint = if ready then "ready" else "missing · install", action = install_addon },
  }
  return items, "v" .. VERSION .. " · Slot " .. cfg.rotation_slot .. " of " .. rotation.SLOTS .. " · PixelState " .. (if ready then "ready" else "missing")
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

-- The timer. Its two halves take turns every 125 ms, so each runs four times
-- a second and neither holds the script's thread for more than a few screen
-- reads: one runs anti-AFK, finds the grid, reads the chat state, applies
-- Options and redraws, the other reads the group and the target.
local chat_turn = false

local function tick()
  if cfg.afk_enabled and not (afk_task and afk_task:is_running())
    and rb.system.time() - last_activity_at >= cfg.afk_interval_s * 1000 then
    anti_afk()
  end

  -- read even with Pause while typing off: the strip and menu show whether
  -- the addon is in
  chat_open = grid.chat()
  grid_checked = true
  -- the slot, colours and strip position may have been changed in Options
  if not (rotation.recording() or playing) then
    rotation.select(cfg.rotation_slot)
  end
  overlay.style(cfg.hud_theme, cfg.hud_position)
  show_options_status()
  show_status()
end

-- The first time the game is focused, also say what to do first.
local welcomed = false

-- Coming back to WoW counts as activity, as time spent elsewhere is not idle
-- time the game saw, and applies what Options changed meanwhile before any
-- key is pressed.
rb.on("focus", function()
  mark_activity()
  tick()
  if not welcomed then
    welcomed = true
    local last = if chat_open == nil
      then keys.menu .. " > PixelState addon installs the addon"
      else keys.menu .. " opens the menu"
    overlay.notice(
      "welcome",
      "GCD Goblin ready",
      "Hold a Turbo key to repeat it\n" .. keys.play .. " plays a recorded rotation\n" .. last,
      keys.menu
    )
  end
  if pending_cancel then
    overlay.notice("done", "Recording cancelled", "You left WoW · slot " .. pending_cancel .. " is unchanged")
    pending_cancel = nil
  end
end)

rb.timer.every(125, function()
  chat_turn = not chat_turn
  if chat_turn then
    tick()
  else
    game = grid.game()
  end
end)
