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
   │ for ............ world of warcraft: forever                  │
   │ runs on ........ rebind (windows)                            │
   │ class .......... warlock (tested) // priest (untested)       │
   │ status ......... private build                               │
   └──────────────────────────────────────────────────────────────┘

   ┌─[ what you get ]─────────────────────────────────────────────┐
   │ turbo .......... hold a key, it spams itself                 │
   │ rotation ....... record a combo, replay it on one key        │
   │ priority key ... one key casts the curse or dot it needs     │
   │ interrupt ...... spell lock only when it is worth it         │
   │ guards ......... no wasted life taps, no broken summons      │
   │ hud ............ target health, EXECUTE, CASTING             │
   │ chat ........... leave group and chat lines on one key       │
   │ anti-afk ....... keeps you from being logged out             │
   └──────────────────────────────────────────────────────────────┘

```

Your keys, but smarter. gcdeath is a **[Rebind](https://rebind.gg)** package
for WoW Forever: it presses keys for you, and a small in-game addon tells it
what is going on in the fight, so it presses the right ones.

## ▓▒░ getting started

1. Start **gcdeath** in Rebind and switch to WoW. A welcome notice appears.
2. Press **F10**, pick **gcdeath addon**, then type `/reload` in WoW.
3. Hold an ability key. That is Turbo.

Turbo, rotations, Anti-AFK and the Windows key guard work without the addon.
Everything else needs it.

## ▓▒░ keys

| Key | Does |
| - | - |
| `F10` | Menu: switch features on and off |
| `Left Alt+1` | Plays your recorded rotation |
| `4` | Priority key: casts what your enemy needs |
| `C` / `D` | Your interrupt at focus / at mouseover or target (Interrupt on) |
| `F7` twice | Says goodbye in party chat, then leaves the group |
| `Enter` / `Esc` | While recording: save / cancel |
| `Left Ctrl+Left Alt+K` | Rebind's own: stops every script |

Modifiers are left-side only: `Alt+1` on screen means Left Alt.

## ▓▒░ features

- **Turbo**: hold an ability key and it repeats until you let go. A tap is
  still one press.
- **Rotation**: pick **Record rotation** in the menu, play, press **Enter**.
  **Left Alt+1** plays it back once. Four slots. Moving stops it.
- **Priority key**: one key casts whatever your enemy is missing, such as the
  right curse, Corruption or Bane of Agony. Clear its key in Options to
  turn it off.
- **Interrupt**: your interrupt keys only fire when it is worth it: never at
  a Warrior, Hunter or Rogue player, never at a bait cast, never with the pet
  out of range. Works with Seduction too.
- **Mana guard**: Life Tap (`Left Shift+2`) only goes at 70% mana or less.
- **Cast guard**: while you summon a demon, your summon keys (`Left Ctrl+1`,
  `2`, `3`, `E`) do nothing, so a second press cannot cancel it.
- **Status strip**: target health, a red **EXECUTE**, **CASTING**, and why a
  key was refused.
- **More**: clear focus on death, mana fallback keys, pet onto a Tremor
  Totem, one-key chat lines, leave group, Anti-AFK, Windows key guard. Each
  is in the menu or Options.
- **Typing is safe**: while a chat box is open, gcdeath steps aside.
- **Chat lines** are typed and checked through the clipboard: copied text
  comes back afterwards, anything else you had copied (an image) does not.

## ▓▒░ settings

Everything lives in Rebind under **Options** (tabs **General**, **Combat**,
**Group & chat** and **Anti-AFK**), and every setting explains itself there.
Pick keys that do nothing else in WoW. **Restart the script after changing a
list or a key.**

The defaults are the author's Warlock setup: Priority key on `4`, spells
`9=Curse of Weakness`, `4=Curse of the Elements`, `6=Curse of Tongues`,
`2=Corruption`, `3=Bane of Agony`, Interrupt on `C` / `D`, Totem attack on.
The macros behind these keys live in BindPad (`/bp load`).

## ▓▒░ classes

Built and tested on a **Warlock**. A **Shadow Priest** setup is in
`lib/classes.luau`, untested.

To add a class, list its spells and interrupt gates in `lib/classes.luau`
and in the addon's `CLASS_SPELLS` (`addon/gcdeath/gcdeath.lua`, which also
lists the casts the Cast guard protects), the same spells in the same order
(at most 7 spells and 2 gates). Then install the addon from the
menu, `/reload` and restart the script.

## ▓▒░ troubleshooting

- **`! gcdeath missing`**: type `/reload`, tick gcdeath (and **Load out of
  date AddOns**) at character select, and keep WoW's bottom-left corner
  uncovered.
- **A key also does something in WoW**: it is bound there too; pick another.
- **Everything lets keys through after an update**: install the addon from
  the menu again, `/reload` and restart the script.
- **The Priority key picks the wrong spell**: the two spell lists under
  classes are out of step.
- **An interrupt key did nothing**: the strip says why for a moment;
  `rebind logs` says the rest.

## ▓▒░ greetz

```
   the rebind crew ......... an engine that lets a script read pixels
   wow.ahk ................. the old helper whose rules live on in here
   foreverauras ............ the gate logic began as a "cs immune" aura
   every felhunter ......... that ran 30 yards to lock a heal too late

         ░▒▓█  gcdeath // 2026 // keep your dots up  █▓▒░
```
