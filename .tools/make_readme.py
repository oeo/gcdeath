"""Builds the README's two figures into assets/readme/ from the capture in
assets/source/corner.png and corner.json (capture_corner.py):

    python .tools/make_readme.py

grid.png    squares 0 to 14 magnified, a mark at the middle of each square
            the reader reads, and what rb.screen.pixel_hex returned there
panel.png   the text panel magnified, the region rb.screen.read OCRs, its
            12-pixel rows and the cell cuts, a mark at each word it found,
            and the words per cell as it returned them

The screenshot is pasted with NEAREST at its final size, so its pixels stay
sharp; the frame is art.py's NFO box. Needs Pillow.
"""

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

import art

TOOLS = Path(__file__).resolve().parent
SOURCE = TOOLS.parent / "assets" / "source"
OUT = TOOLS.parent / "assets" / "readme"
# final pixels a square is drawn across, and a game pixel of the panel
CELL, PANEL_ZOOM = 48, 2
# the panel's cell cuts and row height, in game pixels (lib/grid.luau PANEL)
COLUMNS, ROW = (2, 61, 144), 12
MARK = art.WARNING
# the squares labelled: they change rarely (6 only when a chat box opens),
# so the screenshot and the read taken a moment apart agree
LABELS = (0, 6, 7, 8, 9)
# class IDs as the game numbers them (lib/grid.luau CLASS_BY_ID)
CLASSES = {1: "WARRIOR", 2: "PALADIN", 3: "HUNTER", 4: "ROGUE", 5: "PRIEST", 7: "SHAMAN", 8: "MAGE",
           9: "WARLOCK", 11: "DRUID"}


def face(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(art.FONTS / art.MONO_BOLD), size)


def framed(width: int, height: int, title: str) -> Image.Image:
    """An NFO box with `width` x `height` final pixels of room inside."""
    box = art.nfo_box(width, height, title)
    return box.resize((box.width // art.SCALE, box.height // art.SCALE), Image.LANCZOS)


def bits(hex_: str) -> int:
    return sum(weight for weight, at in ((4, 0), (2, 2), (1, 4)) if int(hex_[at:at + 2], 16) > 127)


def label(n: int, squares: dict) -> str:
    """What square n says, from the hex read at its middle."""
    hex_ = squares[str(n)]
    value = bits(hex_)
    said = {
        0: f"anchor   {hex_}",
        6: f"typing   {hex_} -> {value}  {'chat open' if value else 'chat closed'}",
        7: f"version  {hex_} -> {value}",
        8: f"class    {hex_} -> {value}  x 8",
    }
    if n != 9:
        return said[n]
    class_id = bits(squares["8"]) * 8 + value
    return f"class    {hex_} -> {value}  = {class_id} {CLASSES.get(class_id, '?')}"


def grid(shot: Image.Image, read: dict) -> Image.Image:
    scale = read["scale"]
    left, top = read["near"]["x"] - read["box"][0], read["near"]["y"] - read["box"][1]
    strip = shot.crop((left, top, round(left + 15 * 4 * scale), round(top + 4 * scale)))
    strip = strip.resize((15 * CELL, CELL), Image.NEAREST)
    small = face(14)
    # room for the strip and for the label reaching furthest right
    width = max([15 * CELL] + [n * CELL + CELL // 2 + 8 + ImageDraw.Draw(strip).textlength(
        f"{n:>2}  {label(n, read['squares'])}", font=small) for n in LABELS])
    image = framed(round(width) + 60, 300, "grid // rb.screen.pixel_hex")
    x0, y0 = art.MARGIN + 30, art.MARGIN + 40
    image.paste(strip, (x0, y0))
    draw = ImageDraw.Draw(image)
    for line, n in enumerate(LABELS):
        mx = x0 + n * CELL + CELL // 2
        ly = y0 + CELL + 26 + line * 24
        draw.ellipse((mx - 4, y0 + CELL // 2 - 4, mx + 4, y0 + CELL // 2 + 4), outline=MARK, width=2)
        draw.line((mx, y0 + CELL, mx, ly), fill=MARK, width=1)
        draw.text((mx + 8, ly), f"{n:>2}  {label(n, read['squares'])}", font=small, fill=art.WHITE, anchor="lm")
    far = read["far"]["x"] - read["near"]["x"]
    draw.text((x0, y0 + CELL + 26 + len(LABELS) * 24 + 8),
              f"160  far anchor {read['squares']['160']}  {far} px on  ->  stretch {read['scale']:.3f}",
              font=small, fill=art.DIM, anchor="lm")
    return image


def panel(shot: Image.Image, read: dict) -> Image.Image:
    scale, (bx, by) = read["scale"], read["box"][:2]
    # the panel is the 94 game pixels above the squares
    bottom = read["near"]["y"] - by
    top = max(0, bottom - round(94 * scale))
    by += top
    zoom = PANEL_ZOOM / scale
    crop = shot.crop((0, top, shot.width, bottom))
    crop = crop.resize((round(crop.width * zoom), round(crop.height * zoom)), Image.NEAREST)
    lines = []
    for r, row in enumerate(read["rows"], 1):
        cells = ["", "", ""] if r <= 3 else [""]
        for word in row["words"]:
            column = 0
            for i, x in enumerate(COLUMNS[:len(cells)]):
                if word["cx"] - row["left"] >= x * scale:
                    column = i
            cells[column] = f"{cells[column]} {word['text']}".strip()
        lines.append(f"{r}  " + " | ".join(cells))
    small = face(14)
    text_w = max(ImageDraw.Draw(crop).textlength(line, font=small) for line in lines)
    image = framed(crop.width + 40 + round(text_w) + 60, crop.height + 70, "panel // rb.screen.read")
    x0, y0 = art.MARGIN + 30, art.MARGIN + 40
    image.paste(crop, (x0, y0))
    draw = ImageDraw.Draw(image)
    # the region where the capture read it, in game pixels from the crop
    g = PANEL_ZOOM
    rx = x0 + (read["rows"][0]["left"] - bx) * zoom
    ry = y0 + (read["rows"][0]["top"] - by) * zoom
    draw.rectangle((rx, ry, rx + 266 * g, ry + 7 * ROW * g), outline=MARK)
    for k in range(1, 7):
        draw.line((rx, ry + k * ROW * g, rx + 266 * g, ry + k * ROW * g), fill=art.FAINT)
    for x in COLUMNS[1:]:
        draw.line((rx + x * g, ry, rx + x * g, ry + 3 * ROW * g), fill=art.FAINT)
    for row in read["rows"]:
        for word in row["words"]:
            cx, cy = x0 + (word["cx"] - bx) * zoom, y0 + (word["cy"] - by) * zoom
            draw.ellipse((cx - 3, cy - 3, cx + 3, cy + 3), fill=MARK)
    tx = x0 + crop.width + 40
    for r, line in enumerate(lines):
        draw.text((tx, ry + (r * ROW + ROW / 2) * g), line, font=small, fill=art.WHITE, anchor="lm")
    return image


def main() -> None:
    read = json.loads((SOURCE / "corner.json").read_text(encoding="utf-8"))
    shot = Image.open(SOURCE / "corner.png").convert("RGB")
    OUT.mkdir(parents=True, exist_ok=True)
    grid(shot, read).convert("RGB").save(OUT / "grid.png", optimize=True)
    panel(shot, read).convert("RGB").save(OUT / "panel.png", optimize=True)


if __name__ == "__main__":
    main()
