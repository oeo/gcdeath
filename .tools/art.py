"""Drawing helpers for gcdeath's media (banner.py, make_listing.py): the
look of the overlay's Clinical theme (flat greys, square, shadowless, one
saturated colour per state), lettering with the chrome gradient of the block
logo, and the framed NFO box. All original: no game files, no product logos.

Everything is drawn at SCALE times the final size and scaled down by the
caller. Needs Pillow.
"""

import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

FONTS = Path("C:/Windows/Fonts")
SCALE = 3
# room around each box
MARGIN = 12
# the overlay's Clinical theme (lib/overlay.luau)
SURFACE = (16, 18, 20)
WHITE = (255, 255, 255)
DIM = (139, 147, 156)
FAINT = (75, 82, 90)
BORDER = (58, 63, 70)
POSITIVE = (48, 209, 88)
WARNING = (255, 176, 32)
DANGER = (255, 69, 58)
BACKGROUND = (10, 11, 13)
INK = (4, 5, 6)
# the block logo's gradient, top to bottom: bright steel, a dark band, a lit
# lower edge
CHROME = [(250, 250, 255), (205, 208, 220), (150, 152, 170), (70, 70, 92), (120, 122, 140), (190, 192, 205)]
MONO_BOLD = "consolab.ttf"
LOGO = "impact.ttf"


def s(value: float) -> int:
    return round(value * SCALE)


def font(name: str, size: float) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONTS / name), s(size))


def canvas(width: float, height: float) -> Image.Image:
    return Image.new("RGBA", (s(width), s(height)), (0, 0, 0, 0))


def blend(a: tuple, b: tuple, t: float) -> tuple:
    return tuple(round(p + (q - p) * t) for p, q in zip(a, b))


def chrome(t: float) -> tuple:
    """The chrome colour at height t, 0 top to 1 bottom."""
    span = t * (len(CHROME) - 1)
    i = min(int(span), len(CHROME) - 2)
    return blend(CHROME[i], CHROME[i + 1], span - i)


def text(image: Image.Image, xy: tuple, value: str, face: ImageFont.FreeTypeFont,
         color=WHITE, anchor="lm", gradient=False, outline=1.0) -> None:
    """Draws text with a thin dark outline, in a colour or, with gradient, in
    the chrome gradient running down its height."""
    clear = Image.new("RGBA", image.size, (0, 0, 0, 0))
    mask = Image.new("L", image.size, 0)
    ImageDraw.Draw(mask).text(xy, value, font=face, fill=255, anchor=anchor)
    edge = Image.new("L", image.size, 0)
    ImageDraw.Draw(edge).text(xy, value, font=face, fill=255, anchor=anchor, stroke_width=s(outline))
    image.alpha_composite(Image.composite(Image.new("RGBA", image.size, INK + (230,)), clear, edge))
    if gradient:
        _, top, _, bottom = mask.getbbox()
        column = Image.new("RGBA", (1, bottom - top))
        for y in range(bottom - top):
            column.putpixel((0, y), chrome(y / max(1, bottom - top - 1)) + (255,))
        fill = Image.new("RGBA", image.size, CHROME[0] + (255,))
        fill.paste(column.resize((image.width, bottom - top)), (0, top))
    else:
        fill = Image.new("RGBA", image.size, color + (255,))
    image.alpha_composite(Image.composite(fill, clear, mask))


def shade_bar(width: int, height: int) -> Image.Image:
    """A strip of the halfblock shades, light to dark and back, as an NFO's
    border bars: ░▒▓█▓▒░ stretched across `width` final pixels."""
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    pixels = image.load()
    for x in range(width):
        t = abs(x / max(1, width - 1) * 2 - 1)  # 1 at the ends, 0 in the middle
        density = 1.0 - 0.75 * t
        for y in range(height):
            if density >= 1.0 or ((x + y * 2) % 4) / 4 < density:
                pixels[x, y] = FAINT + (255,)
    return image


def nfo_box(width: float, height: float, title: str) -> Image.Image:
    """A Clinical surface with faint scanlines, a square one-pixel border with
    the title cut into its top edge as "[ title ]", and halfblock shade bars
    along the top and bottom edges inside it."""
    full_w, full_h = width + 2 * MARGIN, height + 2 * MARGIN
    image = canvas(full_w, full_h)
    box = (s(MARGIN), s(MARGIN), s(MARGIN + width), s(MARGIN + height))

    # scanlines and specks go on their own layer and are blended over the
    # body: drawing them straight onto it would replace its pixels with their
    # faint alpha and leave see-through stripes
    body = Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), SURFACE + (255,))
    texture = Image.new("RGBA", body.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(texture)
    rng = random.Random(5)
    for y in range(0, body.height, s(3)):
        draw.line((0, y, body.width, y), fill=(255, 255, 255, 5), width=s(1))
    for _ in range(body.width * body.height // 400):
        x, y = rng.randrange(body.width), rng.randrange(body.height)
        draw.point((x, y), fill=(255, 255, 255, rng.randint(6, 16)))
    body.alpha_composite(texture)
    bar = shade_bar(body.width - s(24), s(6))
    body.alpha_composite(bar, (s(12), s(10)))
    body.alpha_composite(bar, (s(12), body.height - s(16)))
    image.alpha_composite(body, box[:2])

    title_face = font(MONO_BOLD, 13)
    label = f"[ {title} ]"
    title_w = ImageDraw.Draw(image).textlength(label, font=title_face) / SCALE
    gap = (MARGIN + 18, MARGIN + 18 + title_w + 8)
    draw = ImageDraw.Draw(image)
    x0, y0, x1, y1 = MARGIN, MARGIN, MARGIN + width, MARGIN + height
    w = s(1)
    draw.line((s(x0), s(y0), s(gap[0]), s(y0)), fill=BORDER + (255,), width=w)
    draw.line((s(gap[1]), s(y0), s(x1), s(y0)), fill=BORDER + (255,), width=w)
    draw.line((s(x1), s(y0), s(x1), s(y1), s(x0), s(y1), s(x0), s(y0)), fill=BORDER + (255,), width=w)
    text(image, (s(gap[0] + 4), s(MARGIN)), label, title_face, color=DIM, outline=0.6)
    return image
