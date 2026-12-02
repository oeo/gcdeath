# gcdeath

A WoW Forever addon that shows your character's and your target's state as a
row of small colored squares in the bottom-left corner of the screen. A
program that reads those pixel colors can decode the state without touching
the game. gcdeath is that program.

## Install

It ships with gcdeath: pick **gcdeath addon** in its menu with the
game focused, then `/reload`. By hand, copy this folder into the game's AddOns
folder, such as:

```
C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\gcdeath
```

Enable gcdeath on the character select AddOns screen.

## Layout

Lengths here are in game pixels: the pixels the game draws, which are
screen pixels unless the game draws at a lower resolution than the screen
and stretches its picture to fill it.

The squares sit in a row in the bottom-left corner of the screen, with the
text panel standing on them, flush with square 0's left edge. They sit right
in the corner unless a margin is set: `/gcdeath margin N` moves both N pixels
in from the left and bottom edges, and the addon saves it (`gcdeathMargin`).
gcdeath sends that command when its **Grid margin** option changes. The
top-left corner is left free because other addons draw there: WoW AI's
message strip would cover the grid. Each square is 4 pixels a side
(`BLOCK_SIZE` in `gcdeath.lua`). With a margin of M, square N's top-left
pixel, counted from the game's top-left, 0-based:

```
x = M + 4 * N
y = game height - M - 4
```

Square 0 is always magenta, 255 0 255: it is the anchor a reader finds the
rest from. A second magenta square, square 160 (`FAR_ANCHOR`), sits on the
same row 640 pixels to the right, past the end of the squares, and nothing is
drawn between square 63 and it. If the reader doesn't see this color at both,
the grid is covered, off screen, or the colors are being altered: ignore the
rest until it shows up.

### Reading on a stretched picture

When the game draws fewer pixels than the screen has, such as 1920 x 1080 on
a 2560 x 1440 screen, the screen stretches each game pixel over 1.333 screen
pixels and blends every edge with its neighbour. A square's edges then read
as mixed colours, but its middle keeps its own. So a reader:

1. Finds the first pixel that reads pure magenta (each channel within 10%)
   near the bottom-left corner: square 0.
2. Finds the next pure magenta pixel on that screen row, at least 576 screen
   pixels to its right: square 160. 576 is past where square 63 can end at
   a stretch of 2.25.
3. Takes the stretch as the distance between the two divided by 640, and
   square 0's top-left corner as about 0.6 game pixels before the first
   magenta pixel, across and up.
4. Reads square N at the middle of its square:
   `x = corner x + (4 * N + 2) * stretch`, `y = corner y + 2 * stretch`.

With no stretch, the stretch reads 1 and every square is read at its own
middle pixel.

Every other square is only ever black or white per channel, so each channel
stores one yes or no, and full-on and full-off read true under any gamma,
brightness or contrast setting. A channel is 1 when it is above 127, 0
otherwise, and a square's value is a number from 0 to 7:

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

Squares that carry nothing (1 to 5, 15 to 29 and 41) are not drawn, so the
game shows through them. Every other square keeps its number, and a channel
not listed below reads 0.

| Square | Holds |
|---|---|
| 0 | Anchor, 255 0 255 |
| 6 | White while a text box has keyboard focus (`GetCurrentKeyBoardFocus`): you are typing in chat or another edit box. Black otherwise |
| 7 | Version, currently 6 |
| 8-9 | Your class ID, 6 bits |
| 10 | Red: in a party or raid. Blue: you have a target |
| 11 | Red: target is dead. Green: target can be attacked. Blue: target is casting or channelling |
| 12 | Red: target is a player |
| 13 | Green: target health is known |
| 14 | Target health band, 0 to 7 |
| 15-17 | Target fingerprint, 9 bits: its unit ID (GUID) hashed to 1-511, so enemies sharing a name tell apart. 0 with no target or a withheld ID |
| 18-20 | Mouseover fingerprint, likewise |
| 30 | White while squares 31 to 37 hold the health thermometer, black otherwise |
| 31-37 | Target health thermometer, when the game withholds the health |
| 38 | Focus. Red: you have a focus. Green: it is a player. Blue: it can be attacked |
| 39 | Red: the focus is dead |
| 40 | Green: the unit under the mouse (`mouseover`) is a player |
| 42 | Red: you are dead or a ghost. Green: your class's first [gate](#gates) is known. Blue: its second is |
| 43 | How many of your tracked casts have finished, mod 8. A change means one more went off |
| 44 | Which [tracked spell](#tracked-spells) that last cast was, by its position in your class's list from 1; 0 before the first |
| 45 | Red: the mouseover is a living enemy. Green: the target is a living enemy |
| 46 | Target serial, 0 to 7: changes each time your target does |
| 47 | Mouseover serial, 0 to 7: changes each time the unit under the mouse does |
| 48-51 | Not enough mana, one bit per main action bar button 1 to 12 (the keys 1 to 9, 0, - and =) on the bar page shown now: button 1 is square 48 red, button 12 square 51 blue. From `IsUsableAction`, which WoW Forever does not withhold |
| 52-54 | Casts of the target, the focus and the mouseover, in turn. Red: casting. Green: channelling |
| 55-57 | White while that unit's cast or channel can be interrupted, black otherwise |
| 58-60 | Your mana percent, 0 to 100, as one 9-bit number, rounded as the personal resource display shows it |
| 61 | Focus serial, 0 to 7: changes each time your focus does |
| 62 | Red: you are casting one of your class's protected spells, from `UnitCastingInfo`, which never hides your own cast |
| 63 | The game says your first known gate's spell cannot reach the unit. Red: the target. Green: the focus. Blue: the mouseover |

Squares 42, 44, 62 and 63 are class-generic: what they mean for your class
comes from `CLASS_SPELLS` at the top of `gcdeath.lua`, picked for your
class at login. A class missing from it reads 0 in 42 green and blue, 44,
62 and 63.

Squares 52 to 60 carry what WoW Forever hides from addons but still lets
them draw, so a reader gets it as bits instead of text. Another unit's cast is
secret, but a secret may still be tested for being there, so whether a unit
casts or channels is known; whether it can be interrupted is painted by the
client from the secret answer (`SetAlphaFromBoolean`). Your own mana is secret
even out of combat; each of its squares is painted from a colour curve
(`UnitPowerPercent`), as the health thermometer is. Square 11 blue, the target
casting, uses the same test, so it holds for enemies too.

Squares 45 to 47 and 61 are painted in the same pass as the [text panel](#the-text-panel).
While a unit's serial holds still, its panel row still names the same unit, so
a reader can keep what it read from the row instead of reading it again;
class, creature type and name never change for a unit.

Everything about the target reads 0 with no target. A yes or no the game
withholds from addons reads no. Square 13 green tells a withheld health band
from a real 0.

### Square 7: version

The version of this layout, now 6. It is never 0, so an all-black screen is
not a valid grid: treat the grid as absent unless the version is the one you
know. The version is one 3-bit square, so it counts 1 to 7 and then starts
again at 1: never bump it to 8, which reads as 0. An older addon leaves newer
squares to the game, whose own pixels there can be any colour, so read the
grid only at the version you were written for.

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
(Monk): neither class exists on WoW Forever.

### Tracked spells

Square 43 counts your finished casts of the spells in your class's `tracked`
list, and square 44 says which one the last was, by its position in that list
from 1. Read 43, then 44, then 43 again, and keep the pair only when 43 held
still. Your own casts are never withheld, so these work in combat; any rank
counts, as spells are matched by name.

| Class | Tracked, in order |
|---|---|
| Warlock | 1 Curse of Tongues, 2 Curse of the Elements, 3 Curse of Weakness, 4 Corruption, 5 Bane of Agony |
| Priest | 1 Shadow Word: Pain, 2 Vampiric Embrace |

The `tracked` list must equal the `spells` list for the same class in
gcdeath's `lib/classes.luau`, in the same order. Square 44 names a cast by
position only, so if the two drift apart the wrong spell is credited and
nothing reports an error. A square holds 3 bits, so a class tracks at most 7.

### Gates

A gate is a spell a reader may refuse a key press for, such as an interrupt.
Square 42 green says your class's first gate is known, blue its second, and
square 63 answers for the first known one (the first gate before the second):
the game says its spell cannot reach the target, the focus or the mouseover.

| Class | Gate 1 | Gate 2 |
|---|---|---|
| Warlock | Spell Lock (19244, 19647), known while a Felhunter is out | Seduction (6358), known while a Succubus is out |
| Priest | Silence (15487), known when talented | |

"Known" is `IsSpellKnown(id, pet)` over the gate's spell IDs, with `pet` true
for a pet's spell: the pet's spellbook holds it only while that pet is out. On
WoW Forever `C_SpellBook.IsSpellKnown` has no pet spell bank and answers no
for every pet spell, so the old global is the one that works.

Square 63 asks `C_Spell.IsSpellInRange` with the rank that is known, which
measures a pet's spell from the pet and your own from you. Only a plain no
sets a bit: a withheld or missing answer, and no gate known, read black, so a
reader never refuses a press on what the game does not say.

### Protected casts

Square 62 is red while you cast a spell in your class's `protected` list,
matched by name so every rank counts. For a Warlock it is the four Summon
demon spells, so a reader can keep a second press of a summon macro from
running its `/stopcasting`. The Priest has none.

### Adding a class

Add an entry to `CLASS_SPELLS`, keyed by the class token (the second return of
`UnitClass("player")`, such as `MAGE`): `tracked` (at most 7 names), `gates`
(up to two, each `{ ids = { ... }, pet = true }` or without `pet`) and
`protected` (names to `true`). Add the same spells, in the same order, to
gcdeath's `lib/classes.luau`, then copy the addon into AddOns and
`/reload`.

### Squares 13 and 14: target health

The band is `floor(health / max_health * 8)`, with full health in band 7. Band
N means the target has from N / 8 up to (N + 1) / 8 of its health: band 0 is
under 12.5%, band 7 is 87.5% or more.

Use the band only while the green bit of square 13 is set. With no target, or
when the game withholds the target's health from addons, that bit is clear
and the band reads 0.

### Squares 30 to 37: health thermometer

WoW Forever usually withholds the target's health from addons, so "health
known" stays clear and square 14 reads 0. It does let the health drive what is
drawn, and the thermometer uses that: square 30 + N is white while the target
has at least N / 8 of its health and black below that. The health band is the
number of white squares among 31 to 37, and it means the same as the band in
square 14.

Read it only while square 30 is white, which is while there is a target whose
health is withheld; otherwise squares 31 to 37 are not drawn and the game
shows through. The game client paints these squares, not the addon, and the
white squares always come first: throw away a sample with a white square after
a black one.

## The text panel

WoW Forever withholds some values from addons: another player's class, name
and creature type in a battleground, among others. An addon cannot compare,
count or encode a withheld value, so it cannot become bits. A text box can
still display it, so the panel draws these values as white text on a flat
near-black for a reader to recognize (OCR).

The panel is one flat near-black block (#101214) standing on the squares,
flush with square 0's left edge, 276 x 94 pixels, with no border. Inside it
is the text, 266 x 84 pixels, 5 pixels in from each edge: its top-left pixel is 89 pixels above square 0's top edge and 5 to the
right of its left edge. On a stretched picture each of these lengths is
multiplied by the stretch.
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

`/gcdeath show` draws fixed text in the panel instead of the live units:
thirteen values separated by `;`, the target's class, type and name, the
mouseover's, the focus's, then the last-cast name, then the target's,
mouseover's and focus's cast names, as in
`/gcdeath show WARRIOR;Beast;Morvek;MAGE;Undead;Zul'jin;PRIEST;Humanoid;Anna;Xy;Frostbolt;NONE;Holy Fire`.
`/gcdeath live` goes back. Measured this way with gcdeath's reader (one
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

## Keeping the anchor exact

The bit squares read true under any color setting, but a reader finds the
grid by the anchors' exact magenta. If squares 0 and 160 don't read 255 0 255
at their middles:

- Leave the in-game gamma, brightness and contrast at their defaults.
- Turn off Windows HDR and night light for the game's monitor.
- Turn off GPU color filters and any overlay that tints the screen.
- Keep the bottom-left corner of the game window uncovered.
