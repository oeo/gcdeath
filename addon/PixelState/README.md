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
screen, 6 pixels in from the left and bottom edges (`MARGIN`), so neither it
nor the panel on it touches an edge. The top-left corner is left free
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
shows the game: the top row, and below it one run of eight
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
| 7 | Version, currently 3 (it runs 1 to 7 and starts again; 2 followed 7) |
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
| 38 | Focus. Red: you have a focus. Green: it is a player. Blue: it can be attacked |
| 39 | Focus. Red: dead. Green: elite, rare elite or a boss. Blue: in range of `RANGE_SPELL` |
| 40-41 | The unit under the mouse (`mouseover`), as squares 38 and 39 |
| 42 | Red: you are dead or a ghost. Green: a Felhunter is out (Spell Lock is known as a pet spell). Blue: a Succubus is out (Seduction is known as a pet spell) |
| 43 | How many of your tracked casts have finished, mod 8. A change means one more went off |
| 44 | Which tracked spell that last cast was: 1 Curse of Tongues, 2 Curse of the Elements, 3 Curse of Weakness, 4 Corruption, 5 Bane of Agony; 0 before the first |
| 45 | Red: the mouseover is a living enemy. Green: the target is a living enemy |
| 46 | Target serial, 0 to 7: changes each time your target does |
| 47 | Mouseover serial, 0 to 7: changes each time the unit under the mouse does |
| 48-51 | Not enough mana, one bit per main action bar button 1 to 12 (the keys 1 to 9, 0, - and =) on the bar page shown now: button 1 is square 48 red, button 12 square 51 blue. From `IsUsableAction`, which WoW Forever does not withhold |
| 52-54 | Casts of the target, the focus and the mouseover, in turn. Red: casting. Green: channelling |
| 55-57 | White while that unit's cast or channel can be interrupted, black otherwise |
| 58-60 | Your mana percent, 0 to 100, as one 9-bit number, rounded as the personal resource display shows it |
| 61 | Focus serial, 0 to 7: changes each time your focus does |
| 62 | Red: you are casting a Summon demon spell (Summon Imp, Voidwalker, Succubus or Felhunter, any rank), from `UnitCastingInfo`, which never hides your own cast. Outside the checksum |
| 63 | The game says the pet cannot reach the unit with its Spell Lock, or a Succubus with its Seduction (measured from the pet). Red: the target. Green: the focus. Blue: the mouseover. Set only on a plain no from `C_Spell.IsSpellInRange` with the rank the pet knows; a withheld or missing answer, and neither pet, read black. Outside the checksum |
| 64-383 | 40 debuff slots of 8 squares each |

Squares 52 to 60 carry what clients with secret values hide from addons but
still let them draw, so a reader gets it as bits instead of text. Another
unit's cast is secret, but a secret may still be tested for being there, so
whether a unit casts or channels is known; whether it can be interrupted is
painted by the client from the secret answer (`SetAlphaFromBoolean`). Your own
mana is secret even out of combat; each of its squares is painted from a
colour curve (`UnitPowerPercent`), as the health thermometer is. Read 52 to 60
in any order: they are outside the checksums. Square 11 blue, the target
casting, uses the same test, so it holds for enemies too.

Squares 45 to 47 and 61 are painted in the same pass as the [text panel](#the-text-panel),
outside the checksum. While a unit's serial holds still, its panel row still
names the same unit, so a reader can keep what it read from the row instead of
reading it again; class, creature type and name never change for a unit.

Squares 43 and 44 are outside the checksum. Read 43, then 44, then 43 again,
and keep the pair only when 43 held still. Your own casts are never withheld,
so these work in combat; any rank counts, as spells are matched by name.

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

The version is one 3-bit square, so it counts 1 to 7 and then starts again
at 1: never bump it to 8, which reads as 0. A reader only ever needs to know
the current number. In order:

| Version | Added |
|---|---|
| 2 (first cycle) | A seated bit in square 38; it never changed on this client and was dropped |
| 3 (first cycle) | Squares 38 to 42 (focus, mouseover, dead) under the state checksum; squares 43 to 60 outside it (tracked casts, living-enemy flags, serials, mana bits, casts, mana); the [text panel](#the-text-panel) |
| 4 | The Felhunter bit in square 42, the focus serial in square 61, and the seven-row flat panel; the panel moved up with its height |
| 7 | Square 62: you casting a Summon demon spell, so a second press of a summon macro cannot `/stopcasting` it |
| 2 (second cycle) | Square 63: the Felhunter out of Spell Lock range, measured from the pet |
| 3 (second cycle, current) | Square 42 blue, a Succubus out; square 63 answers for Seduction while one is |

An older addon leaves newer squares to the game, whose own pixels there can
be any colour, so read a square only from the version that added it.

Which pet is out comes from the pet's spells: `IsSpellKnown(id, true)` with
Spell Lock's ranks (19244, 19647) for a Felhunter and Seduction's (6358) for a
Succubus. On WoW Forever `C_SpellBook.IsSpellKnown` has no pet spell bank and
answers no for every pet spell, so the old global is the one that works.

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
state_checksum  = sum of N * value[N] for N = 7 to 17 and 38 to 42
debuff_checksum = sum of N * value[N] for N = 16, 17 and 64 to 383
```

The state checksum is stored in squares 18 to 21 and the debuff checksum in
squares 22 to 29, as numbers like any other. Neither sum can exceed its field,
so there is no modulo. If a sum you compute doesn't match, throw that sample
away: the read caught the screen mid-redraw.

There are two so that a reader wanting only class or target state reads
squares 7 to 21 and 38 to 42 and skips the 320 debuff squares. The debuff count is under
both. Multiplying by the square's number makes the sum change when a value
moves to another square, such as debuffs shifting down a slot when one
expires, which a plain sum would miss.

## The text panel

Clients with secret values, such as WoW Forever, withhold some values from
addons: another player's class, name and creature type in a battleground,
among others. An addon cannot compare, count or encode a withheld value, so
it cannot become bits. A text box can still display it, so the panel draws
these values as white text on a flat near-black for a reader to recognize
(OCR).

The panel is a flat frame sitting on the grid's top row, flush with its
left edge, 276 x 94 pixels: a 1 pixel grey hairline round a near-black body
(#101214). Inside it is the text, 266 x 84 pixels, 5 pixels in from each
edge: its top-left pixel is 89 pixels above square 0 and 5 to its right.
Nothing but glyphs sits behind the text, so the OCR sees white on one flat
colour. It has seven rows of 12 pixels, in Roboto Condensed at 10 pixels, a
narrow face the addon carries (SIL OFL, its licence beside it), so the panel
reads the same whatever fonts a player installs over the game's own:

| Row | Holds |
|---|---|
| 1 | Your target: class, creature type, name |
| 2 | The unit under the mouse (`mouseover`): class, creature type, name |
| 3 | Your focus: class, creature type, name |
| 4 | Whoever your last tracked cast landed on |
| 5 | The name of what your target is casting or channelling |
| 6 | The same for the mouseover |
| 7 | The same for the focus |

Row 4 holds one name, at x 2: whoever your last tracked cast (squares 43 and
44) landed on, whichever key cast it, or `NONE` before the first. It changes
together with square 43, so read it once 43 has moved. Rows 5 to 7 hold one
spell name each, at x 2, drawn from the name the game keeps secret for other
units, or `NONE` with no cast; squares 52 to 57 say whether the cast can be
interrupted. Each unit row has three cells, starting at these x offsets from
the panel's left edge:

| x | Cell | Values |
|---|---|---|
| 2 | Class | The class token: `WARRIOR`, `PALADIN`, `HUNTER`, `ROGUE`, `PRIEST`, `SHAMAN`, `MAGE`, `WARLOCK`, `DRUID` |
| 61 | Creature type | `Humanoid`, `Beast`, `Totem`, `Undead` and so on, in the client's language |
| 144 | Name | The unit's name; last because NPC names hold spaces |

Each column is its longest value plus a 16 pixel gap, which the OCR reads as a
word break: `WARRIOR` is 43 pixels and `Non-combat Pet` 67. The name has 120,
room for a totem's (`Strength of Earth Totem`, 101); a longer one is cut with
`...`, and so is the last-cast name. A cell reads `NONE` when there is nothing
to show (no such unit) and `?` when the game refused the read itself. NPCs and
pets have a class too, so check square 12 red (target is a player), square
40 green (mouseover) or square 38 green (focus) before treating it as a
player's class.

### Measuring a reader

`/pixelstate show` draws fixed text in the panel instead of the live units:
thirteen values separated by `;`, the target's class, type and name, the
mouseover's, the focus's, then the last-cast name, then the target's,
mouseover's and focus's cast names, as in
`/pixelstate show WARRIOR;Beast;Morvek;MAGE;Undead;Zul'jin;PRIEST;Humanoid;Anna;Xy;Frostbolt;NONE;Holy Fire`.
`/pixelstate live` goes back. Measured this way with GCD Goblin's reader (one
OCR pass per row at 3 times size, words to cells by their centre), 12 sets
covering every class and creature type and ten names, five reads each: class
and creature type 120 of 120, names 120 of 180. The names misread are OCR
lookalikes, the same on every read: an apostrophe dropped (`Zuljin`), `ll`
read as `l`, `û` as `ü`, a short name's capital as lower case. A 9 pixel
monospace face with one-character gaps read class and type only 100 of 120,
its cells merging, and 4 times size did not help the names.

The panel is redrawn with the grid, every 0.05 seconds. Read a row in one
OCR pass and assign words to cells by their x position, not their order: a
cell can be empty of words when the OCR misses it. Snap class and creature
type to their known words and reject anything else, snap a cast name to the
spells you expect, and treat a unit's name as best effort: it is the one cell
with no fixed vocabulary to check against.

## Keeping colors exact

The decoding of squares 1 to 5 only works if the colors reach the screen
unchanged. Square 6 and the bit grid need none of this.

- Leave the in-game gamma, brightness and contrast at their defaults.
- Turn off Windows HDR and night light for the game's monitor.
- Turn off GPU color filters and any overlay that tints the screen.
- Keep the bottom-left corner of the game window uncovered.

If square 0 doesn't read exactly 255 0 255, one of these is the cause.
