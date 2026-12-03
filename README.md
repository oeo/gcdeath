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

Your keys, but smarter: a **[Rebind](https://rebind.gg)** package for WoW Forever
that presses keys for you, told what the fight looks like by a tiny addon.

## ▓▒░ getting started

1. Start **gcdeath** in Rebind and switch to WoW.
2. Press **F10**, pick **gcdeath addon**, then type `/reload`.
3. Hold an ability key. That is Turbo.

Turbo, rotations and Anti-AFK work without the addon.

## ▓▒░ keys

| Key | Does |
| - | - |
| `F10` | Menu: every feature, on or off |
| `Left Alt+1` | Plays your recorded rotation |
| `4` | Priority key: the curse or dot your enemy is missing |
| `C` / `D` | Interrupt at focus / at mouseover or target, only when worth it |
| `F7` twice | Says goodbye in party chat and leaves |

## ▓▒░ how it reads the game

The addon paints 4-pixel squares in the bottom-left corner. Rebind finds the
two magenta anchors with `rb.screen.search_color`, takes the stretch from
their gap, and reads each square's middle with `rb.screen.pixel_hex`: one bit
per colour.

![The grid, read by rb.screen.pixel_hex](assets/readme/grid.png)

What the game hides from addons, such as an enemy's class or cast, the addon
writes as text above the squares. Rebind reads each row with `rb.screen.read`
(OCR at 3x) and snaps the words to known classes and creature types.

![The panel, read by rb.screen.read](assets/readme/panel.png)

*Live screenshots, magnified, marks drawn. Spec: [addon/gcdeath/README.md](addon/gcdeath/README.md).*

## ▓▒░ settings

Rebind **Options**; every setting explains itself. Restart after changing a
key or a list. Chat lines go through the clipboard: a copied image is lost.
Built on a **Warlock**; the Shadow Priest setup in `lib/classes.luau` is untested.

## ▓▒░ troubleshooting

- **`! gcdeath missing`**: `/reload`, tick gcdeath at character select, keep
  the bottom-left corner uncovered.
- **Keys pass through after an update**: install the addon from the menu
  again, `/reload`, restart the script.

## ▓▒░ greetz

```
   the rebind crew ......... an engine that lets a script read pixels
   wow.ahk ................. the old helper whose rules live on in here
   foreverauras ............ the gate logic began as a "cs immune" aura
   every felhunter ......... that ran 30 yards to lock a heal too late

         ░▒▓█  gcdeath // 2026 // keep your dots up  █▓▒░
```
