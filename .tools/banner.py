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
WIDTH, HEIGHT = 512, 128
COLUMNS, ROWS = 64, 16
CELL_W, CELL_H = WIDTH // COLUMNS, HEIGHT // ROWS
CHROME = [(250, 250, 255), (205, 208, 220), (150, 152, 170), (70, 70, 92), (120, 122, 140), (190, 192, 205)]
SHADOW = (40, 36, 60)
# share of a cell the letter must cover for the cell to become a block
SOLID = 0.45


def gradient(t: float) -> tuple:
    """The chrome colour at height t, 0 top to 1 bottom."""
    span = t * (len(CHROME) - 1)
    i = min(int(span), len(CHROME) - 2)
    return art.blend(CHROME[i], CHROME[i + 1], span - i)


def solid_cells() -> list[list[bool]]:
    """Which cells the word fills, from the word drawn at 4x the grid and pooled."""
    sub = 4
    mask = Image.new("L", (COLUMNS * sub, ROWS * sub), 0)
    draw = ImageDraw.Draw(mask)
    gap = sub  # one cell between letters, so the blocks never merge

    def measure(face):
        widths = [draw.textbbox((0, 0), ch, font=face)[2] for ch in WORD]
        box = draw.textbbox((0, 0), WORD, font=face)
        return widths, sum(widths) + gap * (len(WORD) - 1), box

    # the largest size whose ink fits the grid with a cell of margin all round
    size = ROWS * sub
    while True:
        face = art.font(art.LOGO, size / art.SCALE)
        widths, width, box = measure(face)
        if width <= mask.width - 2 * sub and box[3] - box[1] <= mask.height - 2 * sub:
            break
        size -= 1
    x = (mask.width - width) // 2
    y = (mask.height - (box[3] - box[1])) // 2 - box[1]
    for ch, w in zip(WORD, widths):
        draw.text((x, y), ch, fill=255, font=face)
        x += w + gap
    pixels = mask.load()
    return [[sum(pixels[c * sub + dx, r * sub + dy] for dx in range(sub) for dy in range(sub)) / (255 * sub * sub) >= SOLID
             for c in range(COLUMNS)] for r in range(ROWS)]


def paint_cell(pixels, col: int, row: int, color: tuple, stipple: bool, offset: int = 0) -> None:
    """One terminal cell: a solid block, or the medium shade block's stipple."""
    for dy in range(CELL_H):
        for dx in range(CELL_W):
            if not stipple or (dx + dy * 2) % 4 < 3:
                x, y = col * CELL_W + dx + offset, row * CELL_H + dy + offset
                if x < WIDTH and y < HEIGHT:
                    pixels[x, y] = color + (255,)


def render() -> Image.Image:
    cells = solid_cells()
    lit = [r for r, line in enumerate(cells) if any(line)]
    top, bottom = lit[0], lit[-1]
    image = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    pixels = image.load()
    # the shadow first, a cell down and right, so the letters sit on top of it
    for row, line in enumerate(cells):
        for col, on in enumerate(line):
            if on:
                paint_cell(pixels, col, row, SHADOW, True, CELL_W)
    for row, line in enumerate(cells):
        color = gradient((row - top) / max(1, bottom - top))
        for col, on in enumerate(line):
            if on:
                paint_cell(pixels, col, row, color, False)
    return image


if __name__ == "__main__":
    image = render()
    image.save(OUTPUT)
    print(f"Wrote {OUTPUT} ({image.width}x{image.height})")
