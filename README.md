# gcdeath

```

                         ▄▄▄                         ▄▄▄▄
    ▄▄ ▄▄▄    ▄▄▄     ▄▄ ███░   ▄▄▄      ▄▄▄    ███░ ████▄▄▄
   ███▀███░ ▄██▀███░ ███▀███░ ███▀██▄  ███▀██▄ ▀███▀░███████▄
   ███░███░ ███░▀▀▀░ ███░███░ ███▄███░ ▀▀█▄███░ ███░ ████░███░
   ███░███░ ███░▄▄▄  ███░███░ ███▀███░ ▄██▀███░ ███░ ████░███░
   ▀██████░ ███▄███░ ███▄███░ ███▄███░ ███▄███░ ███░ ████░███░
   ▄██▄███░  ▀▀▀▀▀░░ ▀▀▀▀▀▀▀░  ▀▀▀▀▀░░ ▀▀▀▀▀▀▀░ ▀▀▀▀░▀▀▀▀░▀▀▀░
    ▀▀▀▀▀░░

        ░▒▓█  global cooldown  //  local doom  █▓▒░

   ┌─[ release ]──────────────────────────────────────────────────┐
   │ name ........... gcdeath v2.0.0                              │
   │ platform ....... rebind  //  windows input automation        │
   │ target ......... world of warcraft: forever                  │
   │ format ......... luau script + in-game addon (grid v5)       │
   │ class .......... warlock (tested) // shadow priest (untested)│
   │ date ........... 2026.12.01                                  │
   │ status ......... private build // not for the marketplace    │
   └──────────────────────────────────────────────────────────────┘

   ┌─[ what you get ]─────────────────────────────────────────────┐
   │ turbo .......... hold a key and every gcd fires on time      │
   │ rotation ....... play it once, replay it on alt+1            │
   │ priority key ... the right curse or dot, per enemy           │
   │ interrupt ...... spell lock + seduction, only when worth it  │
   │ guards ......... mana, cast and windows key guards           │
   │ totem attack ... pet onto a tremor totem first               │
   │ chat ........... leave group + one-key chat lines            │
   │ anti-afk ....... stands you up, turns you around             │
   │ hud ............ target health, EXECUTE, CASTING, F10 menu   │
   └──────────────────────────────────────────────────────────────┘

   ┌─[ release notes ]────────────────────────────────────────────┐
   │ + castkeeper / gcd goblin / pixelstate are one               │
   │   package now: gcdeath                                       │
   │ + unit fingerprints: same-name mobs keep their               │
   │   own dots (addon squares 15-20, grid v5)                    │
   │ + agony first at rogues, druids and mages                    │
   │ + filler refreshes whatever runs out soonest                 │
   │ + block3d load banner, posted last in chat                   │
   └──────────────────────────────────────────────────────────────┘

```

A private World of Warcraft package for **[Rebind](https://rebind.gg)**, the Windows
input-automation app, built for WoW Forever. A Rebind script plays the keys;
a small in-game addon tells it what the game is doing. Everything runs from
one menu on **F10**, shown only while WoW is focused. Turbo, rotations and
Anti-AFK work without the addon; the rest needs it.

What it knows of your class comes from one table in `lib/classes.luau`: the
Warlock is the class it was built and tested on, and a Shadow Priest setup is
there to try.

## ▓▒░ features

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
- **Priority key**: one key casts the first spell of your priority list that
  your mouseover or target needs, such as a Warlock's right curse,
  Corruption and Bane of Agony. On `4`; clear the key to turn it off.
- **Interrupt**: your interrupt keys go to WoW only when the unit is worth
  interrupting. A Warlock's Spell Lock goes never at a Warrior, Hunter or
  Rogue player, or a bait cast; at a Paladin, Priest, Druid or Shaman player
  any time; at anyone else while casting something that can be interrupted;
  never while the Felhunter is out of range. With a Succubus out the same keys
  Seduce, and go only at a Humanoid in her range.
- **Mana guard**: a guarded key, such as Life Tap on **Left Shift+2**, goes
  to WoW only at or below its mana limit (70%), so you never tap health away
  for mana you do not need.
- **Cast guard**: while you are casting one of your class's protected spells
  (a Warlock's summons), the guarded keys (**Left Ctrl+1**, **2**, **3** and
  **E**) do nothing, so a second press cannot `/stopcasting` the cast already
  under way.
- **Totem attack**: your pet-attack key sends the pet at a Tremor Totem under
  the mouse, else at a totem you have targeted.
- **Leave group**: press **F7** twice to say goodbye in party chat and leave
  the group.
- **Quick commands**: your own keys that each send one chat line, such as
  `/readycheck`.
- **Anti-AFK**: after 3 idle minutes while WoW is in front, sends `/stand`
  and then turns the character model with a quick right-drag, so you are not
  logged out. Off until you turn it on.
- **Windows key guard**: the Windows keys do nothing while WoW is focused, so
  the Start menu never opens mid-fight. Off until you turn it on.
- **Pause while typing**: while a chat box is open, every key gcdeath
  handles types as it normally would: Turbo, the Priority key, the Interrupt
  and guard keys, the rotation key and quick commands all step aside.

## ▓▒░ getting started

1. Start the package in Rebind (it lives in the `gcdeath` folder of
   Rebind's scripts) and focus WoW. A welcome notice appears.
2. Press **F10**, select **gcdeath addon**, press **Enter**, then type
   `/reload` in WoW. The row reads **ready**, and the strip drops its
   `! gcdeath missing` warning, once the addon is working. The Options
   status line then names your class: **Class: Warlock**.
3. Hold an ability key to try Turbo. To record a rotation, select **Record
   rotation** in the menu, play as usual, and press **Enter** to save.

## ▓▒░ keys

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
any list (Turbo keys, Stop keys, Priority spells, the guards' keys, Quick
commands).

## ▓▒░ the menu

Each row shows its state: **Turbo**, **Record rotation**, **Next slot**
(stops a playing rotation), **Target health**, **Execute alert** (steps
through the thresholds), **Interrupt**, **Mana guard**, **Cast guard**,
**Totem attack**, **Pause while typing**, **Leave group**, **Anti-AFK**,
**Windows key guard**, **Quick commands** (lists your keys) and **gcdeath
addon** (installs it). Switching a row keeps the menu open on that row.
Number keys pick rows 1 to 9; use the arrows for the rest. **Leave group**
can be confirmed from the menu: select it once, and the row turns into
**Leave group: confirm** for 3 seconds. The heading shows the selected slot
and whether the addon is ready.

## ▓▒░ the status strip

One line in the corner **Strip position** picks:

- **Recording**: `● REC`, the time, the presses so far, and **Enter** saves,
  **Esc** cancels.
- **Playing**: `▶ SLOT 2`, how far it has got, the keys that stop or
  restart it, and **EXECUTE** and **CASTING** when they apply.
- **Leave countdown**: `Leave group?` with the seconds left to press **F7**
  again.
- **Interrupt refused**: an amber `NO <gate> <unit>: <why>`, such as a
  Warlock's **NO LOCK focus: ROGUE**, **NO LOCK target: Searing Pain**, **NO
  LOCK mouseover: not casting** or **NO LOCK focus: Pet out of range** (**NO
  SEDUCE target: Elemental** with a Succubus), on its own for 1.5 seconds
  after a press was refused, so it is never cut off.
- **Guard refused**: an amber **NO Shift+2 84%** (Mana guard: the key and
  your mana) or **NO Ctrl+1 casting** (Cast guard), likewise for 1.5
  seconds.
- **Otherwise**: `GCDEATH`, Turbo **ON**, **OFF** or **PAUSED** (while you
  type), the selected slot and its length, the Anti-AFK countdown, the
  target's health as an 8-step bar, a red **EXECUTE** in execute range, an
  amber **CASTING** while your enemy target casts or channels, and
  `! gcdeath missing` when the addon cannot be read.

With **Always show the strip** off, the gcdeath, Turbo and slot part goes,
and the strip shows only while it has something else to say; **Strip: typing
pause** makes a typing pause one of those things.

## ▓▒░ options

**General** shows whether the gcdeath addon is ready, the class it reads,
and what the selected slot holds, and has the menu key, **Pause while
typing**, **Windows key guard** and the strip's settings:

- **Strip position**: **Top left**, **Top left, lower** (clears boss and
  objective bars), **Top right**, **Bottom left** or **Bottom right**. The
  strip, notices and menu form one column in that corner of the game's
  monitor, a margin in from its edges; at the top a notice sits under the
  strip and the menu under the notice, at the bottom they stack upward. The
  gcdeath grid and panel sit in the bottom-left corner, and **Bottom
  left** starts the column above them, so nothing of gcdeath's covers
  them.
- **Colours**: **Clinical** (flat greys, matching the gcdeath panel; the
  default), **Rebind**, **Catppuccin**, **Tokyo Night** or **High contrast**,
  for the strip, notices and menu.
- **Strip: target health**, **Strip: anti-AFK countdown** and **Strip: typing
  pause** choose what the strip shows.

### ░ combat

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
  in eighths, which is as finely as the addon reports it.
- **Clear focus on death**: WoW has no setting that clears your focus, and
  addons are not allowed to, so gcdeath presses a key for you. In WoW, make
  a macro with the line `/clearfocus`, put it on your action bar and bind it
  to the **Clear focus key** (`F9` by default). When your focus dies, or you
  die, the key is pressed once; it is pressed again only after the next
  death.
- **Mana fallback**: add `key=fallback` entries to **Mana fallbacks**, such as
  `1=H` with Life Tap on H. While the spell on main action bar button 1 lacks
  the mana, pressing 1 presses H instead, held or tapped. The key must be on
  the main bar (1 to 9, 0, `Minus`, `Equal`), as the addon checks those
  buttons, on the bar page shown. It works for Turbo keys, the spell keys the
  Priority key presses, and any other key listed. Mana is read four times a
  second, so the switch can trail by up to a quarter of a second.
- **Priority key**: the **Priority key** (`4`) casts at a living enemy
  under the mouse, else your enemy target. Held with Turbo on, it repeats
  like a Turbo key and picks again on every press. Clear the key to turn
  it off; the key then reaches WoW as it is. **Priority spells** lists
  `WoW key=spell` entries, most important first, such as `9=Curse of
  Weakness`: the key your macro for that spell is on in WoW, and the spell as
  `lib/classes.luau` names it for your class. Of the spells that fit the
  enemy it casts the first that applies of:
  1. Nothing at a totem, which curses and DoTs do not touch.
  2. The first spell in your order that is not on it. Of your class's curses
     only the first that fits the enemy counts, as a new curse replaces the
     last. A spell with a `first_on` list in `lib/classes.luau` goes before
     your order at those units: a Warlock's Bane of Agony at Rogue, Druid and
     Mage players, as a DoT keeps the stealth classes out of stealth and the
     classes that remove curses cannot remove a bane.
  3. The first that is about to run out (each spell's `refresh` seconds in
     `lib/classes.luau`: 10 s for a Warlock's curses, 3 s for Corruption and
     Bane of Agony).
  4. With everything up, the one that runs out soonest, as the filler:
     usually a DoT, as a curse lasts far longer.

  Which spells fit an enemy is your class's: for a Warlock, **Curse of
  Weakness** on Warrior and Hunter players, **Curse of the Elements** on
  Rogues and on pets, NPCs and enemies whose class could not be read (it
  helps against anyone, as the old WeakAura's non-player rule did), **Curse
  of Tongues** on every other player, and Corruption and Bane of Agony on
  anyone. Tongues fits every player, so list it after Weakness and Elements,
  or it would win on Warriors too. An enemy whose panel row could not be read
  at all counts as an NPC. An entry that is not `key=spell` is skipped
  (Rebind's log names it); a spell your class does not have is left out.

  Your macros should cast at the mouseover first, then the target, such as
  `/cast [@mouseover,harm,nodead][] Corruption`. WoW Forever hides debuffs
  from addons in combat, so gcdeath counts a spell as on an enemy from the
  moment your cast of it goes off, for the spell's duration. It keeps that
  per enemy by the enemy's fingerprint (its unit ID, which the addon draws in
  squares 15-20), so several enemies sharing a name, such as a pack of Jungle
  Stalkers, keep apart; a cast it cannot tie to your target or mouseover is
  kept by the enemy's name instead. Every cast counts, from this key or your
  own keys and macros; a press the game refuses does not. Dispels and other
  players' spells are not seen.

  **Let the key through to WoW** (on): when there is no living enemy to cast
  at, the Priority key itself goes to WoW, so whatever WoW has on it still
  happens: on every repeat when the key is one of your **Turbo keys**, else
  once per press. Never alongside a priority spell, which it would race for
  the global cooldown, and never later in a hold that has met an enemy, so a
  target switch mid-hold cannot send it to the new target. Off, WoW never
  sees the key. **Debug log** writes each press (the enemy read, the spell
  chosen, the key pressed) and each recorded cast to Rebind's log. Restart
  the script after changing the key or the list.
- **Interrupt** (on): a gate on your own two interrupt keys, as the old
  WeakAuras helper was. **Interrupt at focus key** (`C`) is your macro that interrupts
  your focus; **Interrupt at mouseover or target key** (`D`) is your macro
  that interrupts the enemy under the mouse, else your target. The macros
  stay yours: on every press gcdeath reads the unit afresh and either
  sends the same key on to WoW or swallows it.

  **Hold the key to wait for the cast.** Held with Turbo on, the key repeats
  on Turbo's beat and is judged afresh every time: held before the enemy
  starts casting, it is refused until the cast begins and then interrupts at
  once; one lost to a pet's own global cooldown is simply tried again. Once
  the interrupt lands the cast is gone, the gate refuses, and nothing more is
  sent while you keep holding.

  Your class's gates in `lib/classes.luau` say which spell the keys cast and
  when it goes. Each gate is on while its spell is known, which for a
  Warlock means while the demon that has it is out; the first gate that is
  on is the one judged. For a Warlock's Spell Lock:

  | The unit is | Spell Lock goes |
  | - | - |
  | Out of the Felhunter's Spell Lock range, as the game says | Never |
  | A Warrior, Hunter or Rogue player | Never |
  | Casting a spell on **Never interrupt these casts** | Never |
  | A Paladin, Priest, Druid or Shaman player | Any time |
  | Anyone else, NPCs included | While casting or channelling something that can be interrupted |

  The class rules are for players only: NPCs report a class too, most of
  them Warrior, and would never be interrupted. Channels count as casts.
  **Never interrupt these casts** lists the spells cast to bait out your
  interrupt (Searing Pain, Holy Fire, Health Funnel and Chain Lightning to
  start); a name read one letter off still matches. A refused press shows
  **NO LOCK** and why on the strip.

  Spell Lock reaches 30 yards from the Felhunter, not from you. When the game
  says the unit is beyond that, the key does nothing (**Pet out of range**):
  the pet would run in first and interrupt too late. When the game gives no
  answer, the range never stops the key.

  With a Succubus out the same keys cast Seduction at the same unit, and the
  gate checks two things instead: the unit must be a Humanoid, as the panel
  reads its creature type (anything else shows **NO SEDUCE target:
  Elemental**, as the Succubus would run all the way there before WoW says
  "Invalid target"), and within Seduction's range from the Succubus, by the
  same rule as above. A creature type that cannot be read lets the key
  through.

  The gate applies only while a gate's spell is known: for a Warlock with
  any other demon, or none, both keys go to WoW untouched, so Consume
  Shadows, Sacrifice and Fire Shield on the same keys keep working. The key also goes through when
  the addon cannot be read, when there is no living enemy on its unit (WoW
  then says so), and when the spell name cannot be read. WoW Forever hides
  enemy casts and auras from addons: the addon draws the cast, whether it
  can be interrupted and its name for the script to read, but immunities and
  forms such as Divine Shield, Ice Block or Cyclone cannot be seen, nor can
  the interrupt's cooldown. There is no arena override, as WoW Forever has no
  arenas.

  A Warlock's macros:

  ```
  C: /cast [pet:Felhunter,@focus,harm,nodead] Spell Lock; [pet:Succubus,@focus,harm,nodead][pet:Succubus,harm,nodead] Seduction; [pet:Voidwalker] Consume Shadows
  D: /cast [pet:Felhunter,@mouseover,harm,nodead][pet:Felhunter] Spell Lock; [pet:Voidwalker] Sacrifice; [pet:Imp,@mouseover,help,nodead][pet:Imp] Fire Shield; [pet:Succubus,@mouseover,harm,nodead][pet:Succubus] Seduction
  ```

  Pressed with a modifier they do not name, such as Shift+C or Shift+D (a
  Warlock's Devour Magic at the focus or target), both keys reach WoW as they
  are, repeating if they are Turbo keys. Adding the modifier while already
  holding the key counts the same: the hold switches to that chord at once,
  so holding D and then pressing Shift purges, and no interrupt follows.

  Every press is written to Rebind's log as **LOCK sent target**, **NO LOCK
  target: not casting** and so on, one line each time the outcome changes;
  watch it live with `rebind logs` when an interrupt does not go where you
  expect. Restart the script after changing a key.
- **Mana guard** (on): add `key=highest mana %` entries to **Guarded keys**,
  such as `LShift+2=70` with Life Tap on Shift+2. On every press gcdeath
  reads your mana afresh. Above the limit the press is swallowed and the
  strip shows **NO** with the key and your mana; at or below it the key goes
  on to WoW. A key can be a chord on a Turbo key: plain `2` stays a Turbo
  key, and only Shift+2 is guarded. The key goes through untouched when the
  addon cannot be read, while you type, with the menu open and while
  recording. Restart the script after changing the list.
- **Cast guard** (on): macros such as a Warlock's summons

  ```
  #showtooltip Summon Felhunter
  /stopcasting
  /cast Fel Domination
  /cast Summon Felhunter
  ```

  cancel the cast under way when pressed again, as `/stopcasting` runs
  first. While the addon says you are casting one of your class's protected
  spells (a Warlock's Summon Imp, Voidwalker, Succubus or Felhunter), presses
  of the **Guarded keys** (`LCtrl+1`, `LCtrl+2`, `LCtrl+3`, `LCtrl+E`) are
  swallowed and the strip shows **NO** with the key and **casting**; at any
  other time they reach WoW untouched. Plain `1`, `2` and `3` stay Turbo
  keys. Restart the script after changing the list.
- **Totem attack** (on): the old wow.ahk's totem rules on your own pet-attack
  key (**Pet attack key**, the mouse wheel up by default). While a **Tremor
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

### ░ group & chat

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

### ░ anti-afk

**Anti-AFK** stands you up and turns the character once you have been idle for
**Idle time before a press**; any key, click or scroll restarts the wait; it
acts only while WoW is in front. **Stand up first** sends `/stand` in the chat
box every time: the game cannot report whether you are seated, and `/stand`
does nothing to a standing character. **Turn amount** sets how far the
right-drag turns you; the drag goes out and back, so you end up facing the
same way. The menu switches it on and off in WoW.

## ▓▒░ classes

gcdeath reads your class from its addon and looks it up in
`lib/classes.luau`. Your keys, priority order, mana limits and bait list are
Options; the game's facts for each class (spell durations, which spells fit
which enemy, the interrupt gates) are that file. A class it has no entry for
leaves the Priority key and Interrupt standing aside: their keys reach WoW as
they are. The Cast guard follows the addon's `protected` list for the class,
so a class without one leaves it standing aside too.

### ░ warlock

The class this was built on: every value above is its own, and these are
the defaults:

- **Priority spells**: `9=Curse of Weakness`, `4=Curse of the Elements`,
  `6=Curse of Tongues`, `2=Corruption`, `3=Bane of Agony`, with the
  **Priority key** on `4`. As 4 is also the Elements key and a Turbo key,
  with no enemy the key goes through to WoW and casts Elements as itself.
- **Interrupt**: `C` / `D` with the macros above.
- **Mana guard**: `LShift+2=70` (Life Tap). **Cast guard**: `LCtrl+1`,
  `LCtrl+2`, `LCtrl+3`, `LCtrl+E` (the summon macros).
- **Totem attack**: on, the wheel with `Kp8` / `Kp9`.

### ░ shadow priest

Untested in game; check it on a priest before relying on it:

- **Priority spells**: `Kp1=Shadow Word: Pain`, `Kp2=Vampiric Embrace`
  (drop Vampiric Embrace if you have not talented it). Mind Blast, Mind Flay
  and Devouring Plague stay on ordinary Turbo keys: a spell with a cooldown
  longer than it lasts would win the first pass every time and block the
  list.
- **Interrupt**: `C` / `D` for Silence, with
  `/cast [@focus,harm,nodead] Silence` and
  `/cast [@mouseover,harm,nodead][] Silence`. The gate is Spell Lock's
  player rules, without a pet: out of range reads **Out of range**.
- **Mana guard**: such as `LShift+2=60` on a mana potion key.
- **Cast guard** and **Totem attack**: off; a priest has no protected
  spells.
- To check in game: `/dump C_Spell.GetSpellName(15487)` says Silence and
  `IsSpellKnown(15487)` is true once talented; the spell names match
  WoW Forever's.

### ░ adding a class

1. In `lib/classes.luau`, add the class token (as `UnitClass` gives it, such
   as `MAGE`) with its `spells` and `gates`; the file's header says what each
   field means.
2. In the gcdeath addon, add the same class to `CLASS_SPELLS` at the top
   of `gcdeath.lua`: `tracked` lists the same spells **in the same order**
   (at most 7), `gates` the spell IDs of each gate in the same order (at
   most 2: square 42 has one bit for each), and
   `protected` the casts the Cast guard keeps a press from cancelling.
   Square 44 names a cast by its position in `tracked`, so the two lists out
   of step credit the wrong spell, and nothing says so.
3. Install the addon from the menu, `/reload`, and restart the script. The
   Options status line names the class.

### ░ other tools for the same keys

- **BindPad** (`_forever_\Interface\AddOns\BindPad\Profiles.lua`): the WoW
  key bindings and macros these keys expect; `/bp load` applies your class's
  set in game.
- **ForeverAuras** (`Desktop\warlock-reminders`): the reminder and buff
  auras; `python build.py warlock` or `python build.py priest` builds them.

## ▓▒░ troubleshooting

- **The strip says `! gcdeath missing`**: type `/reload`, tick gcdeath
  (and **Load out of date AddOns**) on the AddOns screen at character select,
  and keep the bottom-left corner of WoW uncovered.
- **A key also does something in WoW**: it is bound in your WoW key bindings;
  pick another key in **Options**.
- **An interrupt key did nothing**: the strip says why for 1.5 seconds; for
  the whole story run `rebind logs` and press the key again. Testing from a
  script will not work: gcdeath ignores keys that Rebind itself sends, so
  only a real key press reaches the gate.
- **Every gate suddenly lets everything through after an update**: the addon
  and the script disagree on the grid version. Install the addon from the
  menu, `/reload` in WoW and restart the script.
- **The Priority key credits the wrong spell**: `CLASS_SPELLS[class].tracked`
  in gcdeath.lua and `spells` in `lib/classes.luau` are out of step.
- **A quick command does nothing**: its entry is not `key=line` (Rebind's log
  names it), or the key name is misspelt (compare the menu's **Quick
  commands** list with Rebind's key names).

## ▓▒░ greetz

```
   the rebind crew ......... an engine that lets a script read pixels
   wow.ahk ................. the old helper whose rules live on in here
   foreverauras ............ the gate logic began as a "cs immune" aura
   every felhunter ......... that ran 30 yards to lock a heal too late

         ░▒▓█  gcdeath // 2026 // keep your dots up  █▓▒░
```
