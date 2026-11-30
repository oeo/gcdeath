# PixelState

A World of Warcraft addon (Classic Anniversary and WoW Forever) that shows your character's
and your target's state as a grid of small colored squares in the bottom-left
corner of the screen. A program that reads those pixel colors can decode the
state without touching the game.

## Install

It ships with GCD Goblin: pick **install addon** in its menu with the
game focused, then `/reload`. By hand, copy this folder into the game's
AddOns folder, such as:

```
C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\PixelState
```

Enable PixelState on the character select AddOns screen.

## Layout

The squares form a grid 64 wide and 6 tall in the bottom-left corner of the
screen, its bottom row on the bottom edge. The top-left corner is left free
because other addons draw there: WoW AI's message strip would cover the grid.
Each square is a single screen pixel (`BLOCK_SIZE` in `PixelState.lua`), so
the whole grid is 64 x 6 pixels. Squares are numbered along the rows from the
grid's top-left pixel, and square N is the pixel at:

```
x = N % 64
y = screen height - 6 + floor(N / 64)
```

Square 0, the grid's top-left pixel, is always on: it is the anchor a reader finds
the rest from. Only squares that carry data are drawn, so most of the grid
shows the game: the top row up to square 38, and below it one run of eight
pixels for each debuff the addon can read on your target.

There are two kinds of square:

- **Squares 0 to 6** are the original strip, described first. Every pixel has
  a red, green and blue value from 0 to 255, and each of those values stores
  one number.
- **Squares 7 to 383** are the [bit grid](#the-bit-grid). They are only ever
  black or white per channel, so each channel stores one yes or no.

Squares 1 to 5 depend on exact colors, and they were seen to read wrong on
some displays: a level 18 character read as level 12. Square 6 and the bit
grid do not depend on exact colors and read correctly there. Prefer the bit
grid for anything it carries.

| Square | Red | Green | Blue |
|---|---|---|---|
| 0 | 255 | 0 | 255 |
| 1 | X position, high byte | X position, low byte | Facing |
| 2 | Y position, high byte | Y position, low byte | Flags |
| 3 | Map ID, high byte | Map ID, low byte | Player health |
| 4 | Player power | Target health | Checksum |
| 5 | Player level | Target level | Flags 2 |
| 6 | Typing | Typing | Typing |
| 7-383 | [Bit grid](#the-bit-grid) | | |

## What each value means

### Square 0: anchor

Always magenta, 255 0 255. If the reader doesn't see this color at square 0,
the strip is covered, off screen, or the colors are being altered. Ignore the
other squares until it shows up.

### Square 1 and 2: position

X and Y are your position on the current zone map, the same numbers map
addons show as coordinates. They are stored as 16-bit values split across two
channels:

```
x = (red1 * 256 + green1) / 65535      0.0 = left edge,  1.0 = right edge
y = (red2 * 256 + green2) / 65535      0.0 = top edge,   1.0 = bottom edge
```

Multiply by 100 to get the familiar map coordinates, such as 45.2, 61.8.
These coordinates are only meaningful together with the map ID in square 3.
Both read 0 where the game hides your position, such as inside dungeons.

### Square 1 blue: facing

The direction your character faces, as a fraction of a full turn:

```
facing_radians = blue1 / 255 * 2 * pi
```

0 is north, and the angle increases counterclockwise, so pi / 2 is west.
Each step is about 1.4 degrees.

### Square 2 blue: flags

Yes or no states, added together:

| Value | Meaning |
|---|---|
| 1 | You are in combat |
| 2 | You have a target |
| 4 | Your target is dead |
| 8 | You are dead or a ghost |
| 16 | Your target is in range of Shadow Bolt |
| 32 | The game said you are facing the wrong way, in the last second |
| 64 | You are auto-attacking, melee or wand |
| 128 | You are casting or channelling |

The range spell is `RANGE_SPELL` at the top of `PixelState.lua`. Change it to
a spell your class has, by its exact in-game name.

Test each one with a bitwise AND. A value of 3 means in combat with a target.
A value of 6 means you have a dead target selected, such as a mob to loot.

### Square 3: map ID

The zone map you're on, as a 16-bit value:

```
map_id = red3 * 256 + green3
```

It changes when you cross into a new zone or subzone map. A value of 0 means
the game reports no map.

### Square 3 blue and square 4 red and green: percentages

Health and power are scaled so 255 means full:

```
percent = value / 255 * 100
```

- **Square 3 blue** is your health.
- **Square 4 red** is your primary power, which is mana, rage or energy
  depending on your class and form.
- **Square 4 green** is your target's health. It reads 0 with no target.

### Square 4 blue: checksum

The sum of the other fourteen values in squares 1 to 5, modulo 256:

```
checksum = (red1 + green1 + blue1 + red2 + green2 + blue2
          + red3 + green3 + blue3 + red4 + green4 + red5 + green5 + blue5) % 256
```

If your computed sum doesn't match blue4, throw that sample away. A mismatch
means the read caught the screen mid-redraw, or something shifted the colors.

### Square 5: levels

- **Red** is your character level, 1 to 70.
- **Green** is your target's level. It reads 0 with no target and 255 for a
  target shown as a skull (??), which is far above you.
- **Blue** is a second set of flags: 1 means your target is within about 10 yards (melee reach), from `CheckInteractDistance`, which reads no in combat on clients that block the call there; 2 means your target can be attacked, from `UnitCanAttack`; 4 means you are moving, from `GetUnitSpeed`.

### Square 6: typing

White, 255 255 255, while a text box has keyboard focus (`GetCurrentKeyBoardFocus`):
you are typing in chat or another edit box. Black, 0 0 0, otherwise. Full-on
and full-off survive any gamma, brightness or contrast setting, so read it as
typing when red is above 127. It is outside the checksum.

## The bit grid

Squares 7 to 383. Each channel is one bit: 1 when the channel is above 127,
0 otherwise. A square's value is a number from 0 to 7:

```
value = red_bit * 4 + green_bit * 2 + blue_bit
```

A number that needs more than 3 bits spans consecutive squares, highest bits
first:

```
number = 0
for each square of the field, in order:
    number = number * 8 + value
```

| Square | Holds |
|---|---|
| 7 | Version, currently 3 |
| 8-9 | Your class ID, 6 bits |
| 10 | Red: in a party or raid. Green: in a raid. Blue: you have a target |
| 11 | Red: target is dead. Green: target can be attacked. Blue: target is casting or channelling |
| 12 | Red: target is a player. Green: target is elite, rare elite or a boss. Blue: target is targeting you |
| 13 | Red: target is tapped by someone else. Green: target health is known. Blue: debuffs are known |
| 14 | Target health band, 0 to 7 |
| 15 | Target distance. Red: within about 10 yards. Green: within about 28 yards. Blue: in range of `RANGE_SPELL` |
| 16-17 | Debuff count, 6 bits, 0 to 40. Valid only while square 13 blue is set |
| 18-21 | State checksum, 12 bits |
| 22-29 | Debuff checksum, 24 bits |
| 30 | White while squares 31 to 37 hold the health thermometer, black otherwise |
| 31-37 | Target health thermometer, when the game withholds the health |
| 38 | Red: you have a focus. Green: focus is a player |
| 39-63 | Unused, not drawn |
| 64-383 | 40 debuff slots of 8 squares each |

Everything about the target reads 0 with no target. A yes or no the game
withholds from addons reads no. The two "known" bits in square 13 tell a
withheld number from a real 0: green for the health band, blue for the debuff
count and slots.

### Square 7: version

The version of this layout, now 3. It is never 0, so an all-black screen is not
a valid grid. An addon older than the bit grid draws nothing here, so the game
shows through: treat the grid as absent unless the version is one you know
and both checksums match. The "debuffs known" bit in square 13 was added
without a version change: it was always 0 before, so a reader that ignores it
still decodes everything else, but cannot tell unknown debuffs from none.

Version 3 added square 38, whether you have a focus and whether it is a
player, under the state checksum, and the [text panel](#the-text-panel). An
older addon leaves square 38 to the game, so read it only from version 3: the
game's own pixels there can be any colour. Version 2 had a seated bit in
square 38, which never changed on this client and was dropped.

### Squares 8 and 9: class

Your class ID, `value8 * 8 + value9`. Your target's and focus's classes are in
the [text panel](#the-text-panel), since the game can withhold them.

| ID | Class | ID | Class |
|---|---|---|---|
| 1 | Warrior | 7 | Shaman |
| 2 | Paladin | 8 | Mage |
| 3 | Hunter | 9 | Warlock |
| 4 | Rogue | 11 | Druid |
| 5 | Priest | | |

The IDs follow the game's numbering, which skips 6 (Death Knight) and 10
(Monk): neither class exists on these clients.

### Squares 13 and 14: target health

The band is `floor(health / max_health * 8)`, with full health in band 7. Band
N means the target has from N / 8 up to (N + 1) / 8 of its health: band 0 is
under 12.5%, band 7 is 87.5% or more.

Use the band only while the green bit of square 13 is set. With no target, or
when the game withholds the target's health from addons, that bit is clear
and the band reads 0.

### Squares 30 to 37: health thermometer

Clients with secret values, such as WoW Forever, never tell an addon the
target's health, so "health known" stays clear and square 14 reads 0. They do
let the health drive what is drawn, and the thermometer uses that: square
30 + N is white while the target has at least N / 8 of its health and black
below that. The health band is the number of white squares among 31 to 37,
and it means the same as the band in square 14.

Read it only while square 30 is white, which is while there is a target whose
health is withheld; otherwise squares 31 to 37 are not drawn and the game
shows through. The game client paints these squares, not the addon, so they
are in no checksum. The white squares always come first: throw away a sample
with a white square after a black one.

### Square 15: target distance

Three separate checks, since the game gives addons no distance number:

- **Red** and **green** are `CheckInteractDistance`, the duel range of about
  10 yards and the follow range of about 28 yards. Clients with secret
  values, such as WoW Forever, block that call in combat, so both read no
  there while you are in combat: only a set bit says anything.
- **Blue** is the same check as flag 16 in square 2: the target is in range of
  `RANGE_SPELL`.

Read them nearest first: red means within about 10 yards, otherwise green
means 10 to 28, otherwise blue means beyond 28 but within the spell's range,
and none means out of range.

### Squares 64 to 383: debuffs on the target

Slot S, from 0 to 39, is the eight squares starting at 64 + S * 8, so each row
below the top one holds eight slots. A slot holds the debuff's spell ID as a
24-bit number, 0 to 16777215:

```
spell_id = 0
for i = 0 to 7:
    spell_id = spell_id * 8 + value[64 + S * 8 + i]
```

Slots fill from slot 0 in the game's own debuff order, and the count in
squares 16 and 17 (`value16 * 8 + value17`) says how many are filled. A slot
at or past the count is not drawn, so the game shows through there: do not
sample it, and count its squares as 0 in the debuff checksum. A slot below the
count that reads 0 is a debuff whose spell ID the game withholds from addons.

Use the count and the slots only while the blue bit of square 13, "debuffs
known", is set. WoW Forever withholds a target's auras from addons in combat:
the addon cannot read them at all then, so it clears that bit, the count
reads 0 and no slot is drawn. The bit is also clear with no target. While it
is clear a count of 0 means unknown, not a target without debuffs: keep that
apart from a count of 0 with the bit set, which is a target that has none.
Both checksums still match while it is clear. Classic Anniversary withholds
nothing, so there the bit is set whenever you have a target.

### Checksums

Both are the sum of `N * value` over the squares they cover, where N is the
square's number:

```
state_checksum  = sum of N * value[N] for N = 7 to 17 and 38
debuff_checksum = sum of N * value[N] for N = 16, 17 and 64 to 383
```

The state checksum is stored in squares 18 to 21 and the debuff checksum in
squares 22 to 29, as numbers like any other. Neither sum can exceed its field,
so there is no modulo. If a sum you compute doesn't match, throw that sample
away: the read caught the screen mid-redraw.

There are two so that a reader wanting only class or target state reads
squares 7 to 21 and 38 and skips the 320 debuff squares. The debuff count is under
both. Multiplying by the square's number makes the sum change when a value
moves to another square, such as debuffs shifting down a slot when one
expires, which a plain sum would miss.

## The text panel

Clients with secret values, such as WoW Forever, withhold some values from
addons: another player's class, name and creature type in a battleground,
among others. An addon cannot compare, count or encode a withheld value, so
it cannot become bits. A text box can still display it, so the panel draws
these values as white text on black for a reader to recognize (OCR).

The panel is 330 x 36 pixels, its bottom edge 2 pixels above the grid's top
row, so its top-left pixel is 38 pixels above square 0. It has three rows of
12 pixels, from the top your target, your focus and the unit under the mouse
(`mouseover`), in the client's narrow number font at 10 pixels: smaller sizes
misread in testing. Each row has four
cells, starting at these x offsets from the panel's left edge:

| x | Cell | Values |
|---|---|---|
| 2 | Class | The class token: `WARRIOR`, `PALADIN`, `HUNTER`, `ROGUE`, `PRIEST`, `SHAMAN`, `MAGE`, `WARLOCK`, `DRUID` |
| 92 | Creature type | `Humanoid`, `Beast`, `Totem`, `Undead` and so on, in the client's language |
| 180 | Cast | The spell ID being cast or channelled |
| 233 | Name | The unit's name; last because NPC names hold spaces |

A cell reads `NONE` when there is nothing to show (no such unit, not casting)
and `?` when the game refused the read itself. NPCs and pets have a class too,
so check square 12 red (target is a player) or square 38 green (focus is a
player) before treating it as a player's class.

The panel is redrawn with the grid, every 0.05 seconds. Read a row in one
OCR pass and assign words to cells by their x position, not their order: a
cell can be empty of words when the OCR misses it. Snap class and creature
type to their known words and reject anything else, accept only digits for the
cast, and treat the name as best effort: it is the one cell with no fixed
vocabulary to check against.

## Keeping colors exact

The decoding of squares 1 to 5 only works if the colors reach the screen
unchanged. Square 6 and the bit grid need none of this.

- Leave the in-game gamma, brightness and contrast at their defaults.
- Turn off Windows HDR and night light for the game's monitor.
- Turn off GPU color filters and any overlay that tints the screen.
- Keep the bottom-left corner of the game window uncovered.

If square 0 doesn't read exactly 255 0 255, one of these is the cause.
