"""Draw the addon's load banner: the gcdeath logo as extruded ANSI block art.

The word is rendered in the listing's logo face on a coarse cell grid; every
cell it mostly covers becomes a solid block shaded by a chrome gradient (light
at the top, a dark band, a lit lower edge), over a dithered shadow block one
cell down and right. Writes addon/gcdeath/banner.png, which the addon shows
inline in chat.
Run: python .tools/banner.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

import art

OUTPUT = Path(__file__).resolve().parent.parent / "addon" / "gcdeath" / "banner.png"
WORD = "gcdeath"
COLUMNS, ROWS = 64, 16
CELL_W = 8
SHADOW = (40, 36, 60)
# share of a cell the letter must cover for the cell to become a block
SOLID = 0.45


def solid_cells(word: str = WORD, columns: int = COLUMNS, rows: int = ROWS) -> list[list[bool]]:
    """Which cells of a columns x rows grid the word fills, from the word drawn
    at 4x the grid and pooled."""
    sub = 4
    mask = Image.new("L", (columns * sub, rows * sub), 0)
    draw = ImageDraw.Draw(mask)
    gap = sub  # one cell between letters, so the blocks never merge

    def measure(face):
        widths = [draw.textbbox((0, 0), ch, font=face)[2] for ch in word]
        box = draw.textbbox((0, 0), word, font=face)
        return widths, sum(widths) + gap * (len(word) - 1), box

    # the largest size whose ink fits the grid with a cell of margin all round
    size = rows * sub
    while True:
        face = art.font(art.LOGO, size / art.SCALE)
        widths, width, box = measure(face)
        if width <= mask.width - 2 * sub and box[3] - box[1] <= mask.height - 2 * sub:
            break
        size -= 1
    x = (mask.width - width) // 2
    y = (mask.height - (box[3] - box[1])) // 2 - box[1]
    for ch, w in zip(word, widths):
        draw.text((x, y), ch, fill=255, font=face)
        x += w + gap
    pixels = mask.load()
    return [[sum(pixels[c * sub + dx, r * sub + dy] for dx in range(sub) for dy in range(sub)) / (255 * sub * sub) >= SOLID
             for c in range(columns)] for r in range(rows)]


def render(word: str = WORD, columns: int = COLUMNS, rows: int = ROWS, cell: int = CELL_W) -> Image.Image:
    """The word as block3d art: columns x rows cells of `cell` pixels. The
    defaults make the 512x128 load banner; the listing draws its logo and
    icon mark with the same letters."""
    cells = solid_cells(word, columns, rows)
    lit = [r for r, line in enumerate(cells) if any(line)]
    top, bottom = lit[0], lit[-1]
    width, height = columns * cell, rows * cell
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    pixels = image.load()

    def paint(col: int, row: int, color: tuple, stipple: bool, offset: int = 0) -> None:
        """One terminal cell: a solid block, or the medium shade block's stipple."""
        for dy in range(cell):
            for dx in range(cell):
                if not stipple or (dx + dy * 2) % 4 < 3:
                    x, y = col * cell + dx + offset, row * cell + dy + offset
                    if x < width and y < height:
                        pixels[x, y] = color + (255,)

    # the shadow first, a cell down and right, so the letters sit on top of it
    for row, line in enumerate(cells):
        for col, on in enumerate(line):
            if on:
                paint(col, row, SHADOW, True, cell)
    for row, line in enumerate(cells):
        color = art.chrome((row - top) / max(1, bottom - top))
        for col, on in enumerate(line):
            if on:
                paint(col, row, color, False)
    return image


if __name__ == "__main__":
    image = render()
    image.save(OUTPUT)
    print(f"Wrote {OUTPUT} ({image.width}x{image.height})")
