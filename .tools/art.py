"""Drawing helpers for GCD Goblin's marketplace media (make_listing.py): the
gold-on-black look, its lettering, the framed box and the goblin mascot. All
original: no game files, no product logos.

Everything is drawn at SCALE times the final size and scaled down by the
caller. Needs Pillow.
"""

import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

FONTS = Path("C:/Windows/Fonts")
SCALE = 3
# room around each box for its glow
MARGIN = 12
GOLD_LIGHT = (255, 236, 170)
GOLD = (222, 174, 74)
GOLD_DARK = (122, 84, 26)
INK = (6, 4, 10)
CREAM = (236, 228, 210)
BACKGROUND = (10, 8, 16)
# copper bars, top to bottom, repeated down the logo
COPPER = [(255, 240, 170), (240, 180, 60), (220, 90, 50), (170, 40, 110), (220, 90, 50), (240, 180, 60)]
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


def copper(width: int, height: int, band: float) -> Image.Image:
    """Copper bars: COPPER colours as horizontal bands `band` final units
    tall, blended into each other, repeating down the image."""
    fill = Image.new("RGBA", (1, height))
    for y in range(height):
        t = (y / s(band)) % len(COPPER)
        i = int(t)
        fill.putpixel((0, y), blend(COPPER[i], COPPER[(i + 1) % len(COPPER)], t - i) + (255,))
    return fill.resize((width, height))


def text(image: Image.Image, xy: tuple, value: str, face: ImageFont.FreeTypeFont,
         color=None, anchor="lm", glow=None, bars=None, outline=1.0) -> None:
    """Draws text with a dark outline: in a colour, in copper bars `bars`
    units tall, or (color None) in gold. glow, a colour, haloes it."""
    clear = Image.new("RGBA", image.size, (0, 0, 0, 0))
    mask = Image.new("L", image.size, 0)
    ImageDraw.Draw(mask).text(xy, value, font=face, fill=255, anchor=anchor)
    edge = Image.new("L", image.size, 0)
    ImageDraw.Draw(edge).text(xy, value, font=face, fill=255, anchor=anchor, stroke_width=s(outline))
    if glow:
        halo = edge.filter(ImageFilter.GaussianBlur(s(5)))
        image.alpha_composite(Image.composite(Image.new("RGBA", image.size, glow + (170,)), clear, halo))
    image.alpha_composite(Image.composite(Image.new("RGBA", image.size, INK + (240,)), clear, edge))
    if bars:
        _, top, _, bottom = mask.getbbox()
        fill = Image.new("RGBA", image.size, COPPER[0] + (255,))
        fill.paste(copper(image.width, bottom - top, bars), (0, top))
    else:
        fill = Image.new("RGBA", image.size, (color or GOLD) + (255,))
    image.alpha_composite(Image.composite(fill, clear, mask))


def nfo_box(width: float, height: float, title: str) -> Image.Image:
    """A near-black box with scanlines, a gold double-rule frame with the
    title cut into its top border as "[ title ]", and a faint gold glow
    MARGIN wide."""
    full_w, full_h = width + 2 * MARGIN, height + 2 * MARGIN
    image = canvas(full_w, full_h)
    box = (s(MARGIN), s(MARGIN), s(MARGIN + width), s(MARGIN + height))

    glow = canvas(full_w, full_h)
    ImageDraw.Draw(glow).rectangle(box, outline=GOLD + (120,), width=s(3))
    image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(s(5))))

    # scanlines and specks go on their own layer and are blended over the
    # body: drawing them straight onto it would replace its pixels with their
    # faint alpha and leave see-through stripes
    body = Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), BACKGROUND + (255,))
    texture = Image.new("RGBA", body.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(texture)
    rng = random.Random(5)
    for y in range(0, body.height, s(3)):
        draw.line((0, y, body.width, y), fill=(255, 255, 255, 7), width=s(1))
    for _ in range(body.width * body.height // 400):
        x, y = rng.randrange(body.width), rng.randrange(body.height)
        draw.point((x, y), fill=(255, 255, 255, rng.randint(8, 22)))
    body.alpha_composite(texture)
    image.alpha_composite(body, box[:2])

    title_face = font(MONO_BOLD, 13)
    label = f"[ {title} ]"
    title_w = ImageDraw.Draw(image).textlength(label, font=title_face) / SCALE
    gap = (MARGIN + 18, MARGIN + 18 + title_w + 8)
    draw = ImageDraw.Draw(image)
    for inset, color in ((1.5, GOLD), (4.5, GOLD_DARK)):
        x0, y0, x1, y1 = MARGIN + inset, MARGIN + inset, MARGIN + width - inset, MARGIN + height - inset
        w = s(1.1)
        draw.line((s(x0), s(y0), s(gap[0]), s(y0)), fill=color + (255,), width=w)
        draw.line((s(gap[1]), s(y0), s(x1), s(y0)), fill=color + (255,), width=w)
        draw.line((s(x1), s(y0), s(x1), s(y1), s(x0), s(y1), s(x0), s(y0)), fill=color + (255,), width=w)
    text(image, (s(gap[0] + 4), s(MARGIN + 3)), label, title_face, color=GOLD_LIGHT, glow=GOLD, outline=0.9)
    return image


# The mascot: a goblin tinker in pixel art, drawn with shapes on a small
# pixel canvas: three-tone skin, brass goggles up on a leather strap, a
# gold tooth and earring, a wrench in his fist, and an ink outline. `frame`
# picks a pose: a glint sweeps the lenses (0-3), sparks fly off the wrench
# (2-4), and he blinks (6).
SPRITE_W, SPRITE_H = 40, 36
SKIN, SKIN_DARK, SKIN_LIGHT = (96, 170, 60), (52, 112, 42), (156, 220, 100)
LEATHER, LEATHER_DARK = (110, 70, 30), (70, 42, 18)
GLASS, GLASS_DARK = (80, 190, 220), (36, 100, 130)
MOUTH, TOOTH = (80, 18, 22), (246, 240, 220)
STEEL, STEEL_DARK, STEEL_LIGHT = (170, 176, 190), (96, 100, 116), (220, 226, 236)
SPARKS = [(255, 250, 200), (255, 214, 60), (255, 140, 40)]
OUTLINE = (20, 12, 4)


def pixel_mask(draw_fn) -> Image.Image:
    mask = Image.new("1", (SPRITE_W, SPRITE_H), 0)
    draw_fn(ImageDraw.Draw(mask))
    return mask


def pixel_paint(image: Image.Image, mask: Image.Image, color: tuple) -> None:
    image.paste(Image.new("RGBA", image.size, color + (255,)), (0, 0), mask.convert("L"))


def pixel_shade(image: Image.Image, mask: Image.Image) -> None:
    """Skin: the base, a shadow along the bottom-right edge, a highlight
    along the top-left one."""
    pixel_paint(image, mask, SKIN)
    pixel_paint(image, ImageChops.logical_and(mask, ImageChops.invert(ImageChops.offset(mask, -2, -2))), SKIN_DARK)
    pixel_paint(image, ImageChops.logical_and(mask, ImageChops.invert(ImageChops.offset(mask, 1, 1))), SKIN_LIGHT)


def goblin_pixels(frame: int) -> Image.Image:
    """One frame of the goblin, one image pixel per sprite pixel."""
    image = Image.new("RGBA", (SPRITE_W, SPRITE_H), (0, 0, 0, 0))
    head = pixel_mask(lambda d: d.ellipse((8, 5, 31, 33), fill=1))
    pixel_shade(image, pixel_mask(lambda d: (d.polygon([(10, 19), (0, 7), (2, 6), (12, 14)], fill=1),
                                             d.polygon([(29, 19), (39, 7), (37, 6), (27, 14)], fill=1))))
    pixel_shade(image, head)
    d = ImageDraw.Draw(image)
    d.line((3, 8, 9, 15), fill=SKIN_DARK)
    d.line((36, 8, 30, 15), fill=SKIN_DARK)
    d.rectangle((4, 13, 5, 14), fill=GOLD)
    d.point((4, 13), fill=GOLD_LIGHT)

    def band(y0: int, y1: int) -> Image.Image:
        return ImageChops.logical_and(head, pixel_mask(lambda dd: dd.rectangle((0, y0, SPRITE_W, y1), fill=1)))

    pixel_paint(image, band(9, 12), LEATHER)
    pixel_paint(image, band(12, 12), LEATHER_DARK)
    pixel_paint(image, band(13, 13), SKIN_DARK)
    for cx in (14, 25):
        d.ellipse((cx - 4, 6, cx + 4, 14), fill=GOLD_DARK)
        d.ellipse((cx - 3, 7, cx + 3, 13), fill=GOLD)
        d.ellipse((cx - 2, 8, cx + 2, 12), fill=GLASS)
        d.point((cx + 1, 11), fill=GLASS_DARK)
        d.point((cx + 2, 10), fill=GLASS_DARK)
        d.arc((cx - 3, 7, cx + 3, 13), 200, 290, fill=GOLD_LIGHT)
        if frame < 4:
            d.point((cx - 2 + frame, 9), fill=(255, 255, 255))
            d.point((cx - 3 + frame, 10), fill=(255, 255, 255))

    d.line((10, 15, 16, 17), fill=SKIN_DARK)
    d.line((29, 15, 23, 17), fill=SKIN_DARK)
    for x0 in (11, 23):
        if frame == 6:
            d.line((x0, 19, x0 + 5, 19), fill=OUTLINE)
        else:
            d.ellipse((x0, 17, x0 + 5, 21), fill=(255, 214, 60))
            d.rectangle((x0 + 2, 18, x0 + 3, 20), fill=OUTLINE)
            d.point((x0 + 1, 18), fill=(255, 250, 200))
    d.line((11, 23, 15, 24), fill=SKIN_DARK)
    d.line((28, 23, 24, 24), fill=SKIN_DARK)
    d.polygon([(19, 17), (22, 25), (17, 25)], fill=SKIN)
    d.line((19, 17, 17, 25), fill=SKIN_LIGHT)
    d.line((20, 18, 22, 25), fill=SKIN_DARK)
    d.line((17, 25, 22, 25), fill=SKIN_DARK)
    d.rectangle((12, 27, 27, 30), fill=MOUTH)
    d.point((12, 27), fill=SKIN)
    d.point((27, 27), fill=SKIN)
    d.point((11, 26), fill=MOUTH)
    d.point((28, 26), fill=MOUTH)
    d.point((11, 25), fill=SKIN_DARK)
    d.point((28, 25), fill=SKIN_DARK)
    for x in range(13, 27, 2):
        d.rectangle((x, 27, x, 28), fill=GOLD if x == 21 else TOOTH)
    d.line((13, 30, 26, 30), fill=SKIN_DARK)

    d.line((33, 33, 37, 17), fill=STEEL_DARK, width=2)
    d.line((33, 32, 36, 17), fill=STEEL)
    d.polygon([(35, 12), (39, 14), (38, 17), (36, 16), (37, 15), (35, 14)], fill=STEEL)
    d.line((35, 12, 39, 14), fill=STEEL_LIGHT)
    pixel_shade(image, pixel_mask(lambda dd: dd.ellipse((31, 24, 37, 30), fill=1)))
    if frame in (2, 3, 4):
        k = frame - 2
        for i, (sx, sy) in enumerate([(38, 10), (36, 9), (39, 8)]):
            px, py = sx + k * (1 if i != 1 else 0), sy - k * (1 + i % 2)
            if 0 <= px < SPRITE_W and 0 <= py < SPRITE_H:
                d.point((px, py), fill=SPARKS[(i + k) % 3])

    alpha = image.getchannel("A").point(lambda a: 255 if a else 0)
    grown = alpha
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        grown = ImageChops.lighter(grown, ImageChops.offset(alpha, dx, dy))
    outlined = Image.new("RGBA", image.size, (0, 0, 0, 0))
    outlined.paste(Image.new("RGBA", image.size, OUTLINE + (255,)), (0, 0), ImageChops.subtract(grown, alpha))
    outlined.alpha_composite(image)
    return outlined


def goblin(cell: float, frame: int = 0, flip: bool = False) -> Image.Image:
    """The goblin with each sprite pixel `cell` final units square, kept
    sharp; flip turns him to face the other way."""
    pixels = goblin_pixels(frame)
    if flip:
        pixels = pixels.transpose(Image.FLIP_LEFT_RIGHT)
    return pixels.resize((s(cell * SPRITE_W), s(cell * SPRITE_H)), Image.NEAREST)
