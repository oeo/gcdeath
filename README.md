# GCD Goblin for WoW Forever

A free World of Warcraft package for **Rebind**, the Windows input-automation
app (Rebind must be installed and running). Works with WoW Forever and WoW
Classic.

- **Turbo**: hold an ability key and it auto spams it for you, like the turbo
  button on a gamepad, so every global cooldown fires the moment it is ready,
  with far less strain on your wrists and arms. Tap it for a single press.
- **Rotation**: record a sequence of abilities by playing it, then tap
  **Left Alt+1** to replay it once, like a one-key macro. Four slots hold four
  rotations, the playback speed can be trimmed, and a rotation only plays at a
  living enemy. Moving or a stop key stops it.
- **Target health and Execute alert**: the status strip shows your enemy
  target's health, a red **EXECUTE** when it drops into execute range, and
  **CASTING** while it casts, so you know when to interrupt.
- **Clear focus on death**: when your focus dies, or you die, presses your
  `/clearfocus` macro's key once. Off until you turn it on.
- **Mana fallback**: a key you list presses another instead while its spell
  lacks the mana, such as 1 casting Life Tap when Shadow Bolt cannot go.
- **Smart curse** (Warlock): one key casts the right curse, Corruption, Bane of
  Agony at your mouseover or target. Off until you turn it on.
- **Spell Lock** (Warlock): your Spell Lock keys go to WoW only when the unit
  is worth locking: never a Warrior, Hunter or Rogue player, or a bait cast; a
  Paladin, Priest, Druid or Shaman player any time; anyone else while casting
  something that can be interrupted; never while the Felhunter is out of
  range. With a Succubus out the same keys Seduce, and go only at a Humanoid
  in her range. Off until you turn it on.
- **Life Tap guard** (Warlock): your Life Tap key (**Left Shift+2**) goes to
  WoW only at or below 70% mana, so you never tap health away for mana you
  do not need.
- **Fel Domination guard** (Warlock): while you are casting a summon, your
  summon keys (**Left Ctrl+1**, **2**, **3** and **E**) do nothing, so a
  second press cannot `/stopcasting` the summon already under way.
- **Totem attack** (Warlock): your pet-attack key sends the pet at a Tremor
  Totem under the mouse, else at a totem you have targeted. Off until you
  turn it on.
- **Leave group**: press **F7** twice to say goodbye in party chat and leave
  the group.
- **Quick commands**: your own keys that each send one chat line, such as
  `/readycheck`.
- **Anti-AFK**: after 3 idle minutes while WoW is in front, stands you up with
  `/stand` if you are seated and then turns the character model with a quick
  right-drag, so you are not logged out. Off until you turn it on.
- **Windows key guard**: the Windows keys do nothing while WoW is focused, so
  the Start menu never opens mid-fight. Off until you turn it on.
- **Pause while typing**: while a chat box is open, every key GCD Goblin
  handles types as it normally would: Turbo, Smart curse, the Spell Lock and
  guard keys, the rotation key and quick commands all step aside.

Everything runs from one in-game menu on **F10**, shown only while WoW is
focused. The small PixelState addon that comes with it tells GCD Goblin what
the game is doing; Turbo, rotations and Anti-AFK work without it, and the rest
needs it.

## Play fair

Blizzard allows one action per key press. Turbo and rotations send more than
one, Anti-AFK presses keys while you are away, and Leave group and Quick
commands type into chat for you, so all of them can put your account at risk.
On WoW Forever the target's health is something the game deliberately keeps
from addons in combat, and PixelState puts it on screen for GCD Goblin to
read. Use all of it at your own risk.

## Getting started

1. Install GCD Goblin from the Rebind marketplace and focus WoW. A welcome
   notice and the status strip appear at the top of the screen.
2. Press **F10**, select **PixelState addon**, press **Enter**, then type
   `/reload` in WoW. The row reads **ready**, and the strip drops its
   `! PixelState missing` warning, once the addon is working.
3. Hold an ability key to try Turbo. To record a rotation, select **Record
   rotation** in the menu, play as usual, and press **Enter** to save.

## Keys

| Key | Does |
| - | - |
| `F10` | Opens and closes the menu |
| `Left Alt+1` | Plays the selected rotation; pressed again, starts it over |
| `F7` | Pressed twice within 3 seconds, leaves the group |
| `Enter` / `Esc` | While recording: saves / cancels the recording |
| `Up` / `Down` / `Enter` / `Esc` | In the menu: move / select / close |
| Your quick command keys | Each sends its chat line |
| `Left Ctrl+Left Alt+K` | Stops every Rebind script and releases all held keys |

Modifier keys are side-specific: the strip and the menu show `Alt+1` for
short, but it is Left Alt, and Right Alt+1 does nothing.

Every key and setting can be changed in the package's **Options** in Rebind
(tabs **General**, **Combat**, **Group & chat** and **Anti-AFK**). Pick keys
with no action in your WoW key bindings. Restart the script after changing
Turbo keys, Stop keys or Quick commands.

## The menu

Each row shows its state: **Turbo**, **Record rotation**, **Next slot**
(stops a playing rotation), **Target health**, **Execute alert** (steps
through the thresholds), **Spell Lock**, **Life Tap guard**, **Fel Domination
guard**, **Totem attack**, **Pause while typing**, **Leave group**,
**Anti-AFK**, **Windows key guard**, **Quick commands** (lists your keys) and
**PixelState addon** (installs it). Switching a row keeps the menu open on
that row. Number keys pick rows 1 to 9; use the arrows for the rest.
**Leave group** can be confirmed from the menu: select it once, and the row
turns into **Leave group: confirm** for 3 seconds. The heading shows
the selected slot and whether the addon is ready.

## The status strip

One line at the top of WoW's monitor, or lower down or at the bottom with
**Strip position**:

- **Recording**: `● REC`, the time, the presses so far, and **Enter** saves,
  **Esc** cancels.
- **Playing**: `▶ SLOT 2`, how far it has got, the keys that stop or
  restart it, and **EXECUTE** and **CASTING** when they apply.
- **Leave countdown**: `Leave group?` with the seconds left to press **F7**
  again.
- **Spell Lock refused**: an amber **NO LOCK focus: ROGUE**, **NO LOCK
  target: Searing Pain**, **NO LOCK mouseover: not casting** or **NO LOCK
  focus: Pet out of range** (**NO SEDUCE target: Elemental** with a
  Succubus), on its own
  for 1.5 seconds after Spell Lock refused a press, so it is never cut off.
- **Guard refused**: an amber **NO TAP 84%** (Life Tap guard) or **NO
  SUMMON already casting** (Fel Domination guard), likewise for 1.5 seconds.
- **Otherwise**: `GCD`, Turbo **ON**, **OFF** or **PAUSED** (while you
  type), the selected slot and its length, the Anti-AFK countdown, the
  target's health as an 8-step bar, a red **EXECUTE** in execute range, an
  amber **CASTING** while your enemy target casts or channels, and
  `! PixelState missing` when the addon cannot be read.

With **Always show the strip** off, the GCD, Turbo and slot part goes, and the
strip shows only while it has something else to say; **Strip: typing pause**
makes a typing pause one of those things.

## Options

**General** shows whether the PixelState addon is ready and what the selected
slot holds, and has the menu key, **Pause while typing**, **Windows key
guard** and the strip's settings:

- **Strip position**: **Top**, **Top, lower** (clears boss and objective
  bars) or **Bottom** (above the default action bars). The strip, notices and
  menu form one column at the left edge of the game's monitor, a margin in
  from it; a notice sits under the strip and the menu under the notice. The
  PixelState grid sits in the bottom-left corner, below the column at every
  setting, so nothing of GCD Goblin's covers it.
- **Colours**: **Clinical** (flat greys, matching the PixelState panel; the
  default), **Rebind**, **Catppuccin**, **Tokyo Night** or **High contrast**,
  for the strip, notices and menu.
- **Strip: target health**, **Strip: anti-AFK countdown** and **Strip: typing
  pause** choose what the strip shows.

### Combat

- **Turbo**: any key can be a Turbo key: add it to **Turbo keys**. That
  includes the usual movement keys, such as `A`, `S` and `D` if you move with
  `Q`, `W` and `E`. A Turbo key never stops a rotation, even when it is also
  listed under **Stop keys**. `3:250` gives the 3 key its own gap of 250 ms
  between presses.
- **Rotation**: there are four slots. The menu's **Next slot** selects the
  next one; recording saves into the selected slot and the play key plays it.
  Moving or a stop key stops it. **Playback speed** above 100% plays a
  rotation faster than you recorded it, for when your haste has gone up
  since. **Require a living enemy target** is on by default: a rotation will
  not start without one and stops when it dies.
- **Execute alert**: **Execute alert below** picks where the strip shows the
  red **EXECUTE**, even with **Strip: target health** off; `off` turns it
  off. The menu's **Execute alert** row steps through the choices, so it can
  change with your spec in WoW. The alert is on the strip only. Health comes
  in eighths, which is as finely as PixelState reports it.
- **Clear focus on death**: WoW has no setting that clears your focus, and
  addons are not allowed to, so GCD Goblin presses a key for you. In WoW, make
  a macro with the line `/clearfocus`, put it on your action bar and bind it
  to the **Clear focus key** (`F9` by default). When your focus dies, or you
  die, the key is pressed once; it is pressed again only after the next
  death.
- **Mana fallback**: add `key=fallback` entries to **Mana fallbacks**, such as
  `1=H` with Life Tap on H. While the spell on main action bar button 1 lacks
  the mana, pressing 1 presses H instead, held or tapped. The key must be on
  the main bar (1 to 9, 0, `Minus`, `Equal`), as the addon checks those
  buttons, on the bar page shown. It works for Turbo keys, the spell keys
  Smart curse presses, and any other key listed. Mana is read four times a
  second, so the switch can trail by up to a quarter of a second.
- **Smart curse**: the **Smart curse key** (`F8`) casts at a living enemy
  under the mouse, else your enemy target. Held with Turbo on, it repeats
  like a Turbo key and picks again on every press. It casts the first that
  applies of:
  1. Nothing at a totem, which curses and DoTs do not touch.
  2. Its curse, if not on it: **Curse of Weakness** on Warriors and Hunters,
     **Curse of the Elements** on Rogues, **Curse of Tongues** on every other
     class.
  3. **Corruption**, then **Bane of Agony**, if not on it.
  4. Whichever of those is about to run out (the curse with 10 s left, the
     others with 3 s).
  5. Its curse again, refreshed early, as the filler.

  Pets and NPCs, an enemy whose class could not be read, and one whose panel
  row could not be read at all get **Curse of the Elements**, which helps
  against anyone, as the old WeakAura's non-player rule did.

  Set each **WoW key** under it to the key that casts that spell in WoW. Your
  macros should cast at the mouseover first, then the target, such as
  `/cast [@mouseover,harm,nodead][] Corruption`. WoW Forever hides debuffs
  from addons in combat, so GCD Goblin counts a spell as on an enemy from the
  moment your cast of it goes off, for the spell's duration, by the enemy's
  name. Every cast counts, from this key or your own keys and macros; a press
  the game refuses does not. Dispels and other warlocks' curses are not seen.

  **Let the key through to WoW** (on): when there is no living enemy to cast
  at, the Smart curse key itself goes to WoW, so whatever WoW has on it still
  happens: on every repeat when the key is one of your **Turbo keys**, else
  once per press. Never alongside a smart spell, which it would race for the
  global cooldown, and never later in a hold that has met an enemy, so a
  target switch mid-hold cannot send it to the new target. Off, WoW never sees the key. **Debug log** writes each press (the enemy read, the spell
  chosen, the key pressed) and each recorded cast to Rebind's log. Restart
  the script after changing the key.
- **Spell Lock**: a gate on your own two Spell Lock keys, as the old WeakAuras
  helper was. **Spell Lock at focus key** (`C`) is your macro that locks your
  focus; **Spell Lock at mouseover or target key** (`D`) is your macro that
  locks the enemy under the mouse, else your target. The macros stay yours:
  on every press GCD Goblin reads the unit afresh and either sends the same
  key on to WoW or swallows it.

  **Hold the key to wait for the cast.** Held with Turbo on, the key repeats
  on Turbo's beat and is judged afresh every time: held before the enemy
  starts casting, it is refused until the cast begins and then locks at once;
  a lock lost to the Felhunter's own global cooldown is simply tried again.
  Once the lock lands the cast is gone, the gate refuses, and nothing more is
  sent while you keep holding.

  | The unit is | Spell Lock goes |
  | - | - |
  | Out of the Felhunter's Spell Lock range, as the game says | Never |
  | A Warrior, Hunter or Rogue player | Never |
  | Casting a spell on **Never lock these casts** | Never |
  | A Paladin, Priest, Druid or Shaman player | Any time |
  | Anyone else, NPCs included | While casting or channelling something that can be interrupted |

  The class rules are for players only: NPCs report a class too, most of
  them Warrior, and would never be locked. Channels count as casts. **Never
  lock these casts** lists the spells cast to bait out your lock (Searing
  Pain, Holy Fire, Health Funnel and Chain Lightning to start); a name read
  one letter off still matches. A refused press shows **NO LOCK** and why on
  the strip.

  Spell Lock reaches 30 yards from the Felhunter, not from you. When the game
  says the unit is beyond that, the key does nothing (**Pet out of range**):
  the pet would run in first and lock too late. When the game gives no
  answer, the range never stops the key.

  With a Succubus out the same keys cast Seduction at the same unit, and the
  gate checks two things instead: the unit must be a Humanoid, as the panel
  reads its creature type (anything else shows **NO SEDUCE target:
  Elemental**, as the Succubus would run all the way there before WoW says
  "Invalid target"), and within Seduction's range from the Succubus, by the
  same rule as above. A creature type that cannot be read lets the key
  through.

  The gate applies only while a Felhunter or Succubus is out: with any other
  demon, or none, both keys go to WoW untouched, so Torment and Fire Shield
  on the same keys keep working. The key also goes through when the addon
  cannot be read, when there is no living enemy on its unit (WoW then says
  so), and when the spell name cannot be read. WoW Forever hides enemy casts
  and auras from addons: PixelState draws the cast, whether it can be
  interrupted and its name for GCD Goblin to read, but immunities and forms
  such as Divine Shield, Ice Block or Cyclone cannot be seen, nor can Spell
  Lock's cooldown. There is no arena override, as WoW Forever has no arenas.

  Use macros like these:

  ```
  C: /cast [pet:Felhunter,@focus,harm,nodead] Spell Lock; [pet:Succubus,@focus,harm,nodead] Seduction
  D: /cast [pet:Felhunter,@mouseover,harm,nodead][pet:Felhunter] Spell Lock; [pet:Voidwalker] Torment; [pet:Imp,@mouseover,help,nodead][pet:Imp] Fire Shield; [pet:Succubus,@mouseover,harm,nodead][pet:Succubus] Seduction
  ```

  Pressed with a modifier they do not name, such as Shift+C or Shift+D (your
  Devour Magic at the focus or target), both keys reach WoW as they are,
  repeating if they are Turbo keys. Adding the modifier while already holding
  the key counts the same: the hold switches to that chord at once, so
  holding D and then pressing Shift purges, and no Spell Lock follows.

  Every press is written to Rebind's log as **LOCK sent target**, **NO LOCK
  target: not casting** and so on, one line each time the outcome changes;
  watch it live with `rebind logs` when a lock does not go where you expect.
  Restart the script after changing a key.
- **Life Tap guard** (on): on every press of the **Life Tap key** (`LShift+2`)
  GCD Goblin reads your mana afresh. Above **Highest mana to tap** (70%) the
  press is swallowed and the strip shows **NO TAP** with your mana; at or
  below it the key goes on to WoW. The key is a chord on a Turbo key: plain
  `2` stays a Turbo key, and only Shift+2 is guarded. The key goes through
  untouched when the addon cannot be read, while you type, with the menu open
  and while recording. Restart the script after changing the key.
- **Fel Domination guard** (on): your summon macros, such as

  ```
  #showtooltip Summon Felhunter
  /stopcasting
  /cast Fel Domination
  /cast Summon Felhunter
  ```

  cancel the summon you are casting when pressed again, as `/stopcasting`
  runs first. While PixelState says you are casting Summon Imp, Voidwalker,
  Succubus or Felhunter, presses of the **Summon keys** (`LCtrl+1`, `LCtrl+2`,
  `LCtrl+3`, `LCtrl+E`) are swallowed and the strip shows **NO SUMMON**; at
  any other time they reach WoW untouched. Plain `1`, `2` and `3` stay Turbo
  keys. Restart the script after changing the list.
- **Totem attack**: the old wow.ahk's totem rules on your own pet-attack key
  (**Pet attack key**, the mouse wheel up by default). While a **Tremor
  Totem** is under the mouse, the key presses **WoW key: pet attack at
  mouseover** instead; else, while your target is any totem, **WoW key: pet
  attack at target**. Tremor comes first because it breaks your Fear. At any
  other time the key reaches WoW untouched, so your usual pet-attack macro
  runs. The panel names the target and the mouseover four times a second, so
  a totem counts a quarter of a second after you hover or target it. Use
  macros like these:

  ```
  Kp8: /petattack [@mouseover,harm,nodead]
  Kp9: /petattack [@target,harm,nodead]
  ```

### Group & chat

The leave key and quick commands open WoW's chat box, type one line, read it
back to make sure nothing else got into it, and send it. That takes about a
quarter of a second a line. If a text box is already open, or a key is
pressed while the line is being typed, nothing is sent and a notice says why;
press the key again. Reading the line back uses the clipboard: text you had
copied is put back, anything else you had copied is lost.

- **Leave group**: the second press of **F7** says your **Goodbye line** in
  party chat, if **Say goodbye first** is on, then leaves. A notice says
  whether you are out of the group.
- **Quick commands**: add `key=chat line` entries, such as `F6=/readycheck`
  or `F5=/reload`. The menu's **Quick commands** row lists them.

### Anti-AFK

**Anti-AFK** stands you up and turns the character once you have been idle for
**Idle time before a press**; any key, click or scroll restarts the wait; it
acts only while WoW is in front. **Stand up first** sends `/stand` in the chat
box, but only when the addon reports you as seated, so a standing character
gets no chat traffic. **Turn amount** sets how far the right-drag turns you;
the drag goes out and back, so you end up facing the same way. The menu
switches it on and off in WoW.

## Troubleshooting

- **The strip says `! PixelState missing`**: type `/reload`, tick PixelState
  (and **Load out of date AddOns**) on the AddOns screen at character select,
  and keep the bottom-left corner of WoW uncovered.
- **A key also does something in WoW**: it is bound in your WoW key bindings;
  pick another key in **Options**.
- **Spell Lock or Seduction did nothing**: the strip says why for 1.5
  seconds; for the whole story run `rebind logs` and press the key again.
  Testing from a script will not work: GCD Goblin ignores keys that Rebind
  itself sends, so only a real key press reaches the gate.
- **Every gate suddenly lets everything through after an update**: the addon
  and the script disagree on the grid version. `/reload` in WoW and restart
  the script.
- **A quick command does nothing**: its entry is not `key=line` (Rebind's log
  names it), or the key name is misspelt (compare the menu's **Quick
  commands** list with Rebind's key names).
