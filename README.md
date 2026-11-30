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
- **Leave group**: press **F7** twice to say goodbye in party chat and leave
  the group.
- **Quick commands**: your own keys that each send one chat line, such as
  `/readycheck`.
- **Anti-AFK**: after 3 idle minutes while WoW is in front, stands you up with
  `/stand` if you are seated and then turns the character model with a quick
  right-drag, so you are not logged out. Off until you turn it on.
- **Windows key guard**: the Windows keys do nothing while WoW is focused, so
  the Start menu never opens mid-fight. Off until you turn it on.
- **Pause while typing**: Turbo pauses while you type in a chat box.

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
through the thresholds), **Pause while typing**, **Leave group**,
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
- **Playing**: `▶ Slot 2`, how far it has got, the keys that stop or
  restart it, and **EXECUTE** and **CASTING** when they apply.
- **Leave countdown**: `Leave group?` with the seconds left to press **F7**
  again.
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
- **Colours**: **Goblin gold** (WoW's gold and quality colours), **Rebind**,
  **Catppuccin**, **Tokyo Night** or **High contrast**, for the strip, notices
  and menu.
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
- **A quick command does nothing**: its entry is not `key=line` (Rebind's log
  names it), or the key name is misspelt (compare the menu's **Quick
  commands** list with Rebind's key names).
