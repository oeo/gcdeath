"""Builds the marketplace media for GCD Goblin into assets/listing/ from a
screen recording of the game with the overlay in use:

    python .tools/make_listing.py <recording.mp4>

It writes the 128x128 icon, a cover and gallery stills (1280x800 PNG, the
marketplace's size), a trailer and a getting-started video (MP4, with
original music from music.py).

The marketplace shows images in a 16:9 frame, cropping 40 px off the top and
bottom of a 1280x800 image, so everything that matters sits in the middle
1280x720 (SAFE_H).

The recording is footage of the game played with GCD Goblin, at any size
from 1920x1080 up (the videos are 1080p); record it with the game's names and
chat hidden. The moments used are listed below as times and places in that
recording, so a new recording needs new numbers.

Needs Pillow and ffmpeg. The logo, goblin and type come from art.py.
"""

import subprocess
import sys
import tempfile
from pathlib import Path

import art
import music
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "listing"
FRAME_W, FRAME_H = 1920, 1080
SLIDE_W, SLIDE_H = 1280, 800
SAFE_H = SLIDE_W * 9 // 16
# the footage is dusk-dark; lift the mid-tones so the game reads on a store page
GRADE = "eq=brightness=0.04:contrast=1.05:saturation=1.15:gamma=1.3"
FADE_S = 0.25
MUSIC_STYLE = "lofi"

TAGLINE = "for wow forever and wow classic"
FEATURES = ("turbo keypress", "rotation recording and playback", "anti-afk")

# Times are seconds of the recording; places are its own pixels (2560x1440).

# A cut is (start, length, label, zoom). A zoom shows only its crop of the
# frame (16:9), enlarged, with gold rings round the places it lists. A start
# that is a pair (before, after) makes the side-by-side COMPARE instead.

# Ctrl+C held with turbo on: the keyboard overlay shows both keys held, and
# the wand's button flickers with every tap
HELD_KEY = {
    "crop": (90, 735, 1242, 1383),
    "rings": [(96, 1134, 175, 1203), (311, 1066, 386, 1135), (1134, 1288, 1195, 1344)],
}
# a rotation with turbo on: 3, then 2, then 1 held, each slot on the main bar
# flickering; the rings group the number keys and their slots
ROTATION_KEYS = {
    "crop": (0, 730, 1262, 1440),
    "rings": [(166, 860, 388, 932), (478, 1378, 658, 1438)],
}
# the menu, its Install addon row ringed
MENU = {"crop": (768, 430, 1792, 1006), "rings": [(1000, 815, 1575, 853)]}
# the notice the install shows, saying to /reload
NOTICE = {"crop": (880, 0, 1680, 450), "rings": [(1012, 118, 1548, 232)]}

TRAILER = [
    (17.0, 7.0, "OVERLAY MENU", None),
    (32.0, 4.5, "TURBO KEYPRESS", HELD_KEY),
    # the same hold with turbo off, then on: the button stays lit, then
    # flickers (the steady hold with turbo off lasts only ~3 s)
    ((10.5, 32.0), 3.2, "TURBO KEYPRESS", None),
    (27.6, 4.0, "TURBO KEYPRESS", ROTATION_KEYS),
    # the start of a recording, then its end and the save
    (62.8, 4.2, "ROTATION RECORDING", None),
    (78.5, 8.5, "ROTATION RECORDING", None),
    (103.5, 9.0, "ROTATION PLAYBACK", None),
]
GUIDE = [
    # the menu opens, the selection moves to Install addon, Enter
    (119.6, 3.7, "1  PRESS F10, INSTALL ADDON", MENU),
    # cut before the /reload loading screen
    (123.6, 3.2, "2  TYPE /RELOAD IN GAME", NOTICE),
    (32.0, 4.5, "3  HOLD AN ABILITY KEY", HELD_KEY),
]
# The comparison: what each side shows of the recording (the held key's
# button and its neighbours, enlarged so the one change is easy to see), the
# button to ring, each side's caption, and its speed (slowed, as the hold is
# short; the 60 fps recording keeps every frame).
COMPARE = {
    "crop": (1040, 1240, 1290, 1390),
    "ring": (1134, 1288, 1195, 1344),
    "captions": ("turbo off  ·  one press", "turbo on  ·  repeats while held"),
    "note": "half speed",
    "speed": 0.5,
}
COMPARE_W, COMPARE_TOP, COMPARE_GAP = 930, 330, 20
CARD_S = {"intro": 2.5, "outro": 3.0}

# Gallery stills: (file, time, label, left, top) of the 1280x720 view the
# marketplace shows, at full size so the overlay shows as it does in the game.
STILLS = [
    ("shot-menu", 23.5, "OVERLAY MENU", 756, 356),
    ("shot-turbo", 34.0, "TURBO KEYPRESS", 0, 720),
    ("shot-record", 82.0, "ROTATION RECORDING", 640, 120),
    ("shot-play", 108.0, "ROTATION PLAYBACK", 640, 120),
]
# The pointer is over the menu in every take: at 23.5 s it sits on the
# Install addon row, so that spot is taken from 121.6 s, when it was elsewhere.
POINTER = {"at": 23.5, "box": (1330, 795, 1410, 865), "from": 23.5 + 98.1}
# The cover: the whole game with the menu open, turbo on
COVER_AT = 23.5


def ffmpeg(*args: str) -> None:
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *args], check=True)


def frame(recording: Path, at: float) -> Image.Image:
    """One graded frame of the recording, the pointer covered at POINTER's
    time."""
    with tempfile.TemporaryDirectory() as tmp:
        png = Path(tmp) / "frame.png"
        ffmpeg("-ss", str(at), "-i", str(recording), "-frames:v", "1", "-vf", GRADE, str(png))
        image = Image.open(png).convert("RGBA")
    if at == POINTER["at"]:
        image.paste(frame(recording, POINTER["from"]).crop(POINTER["box"]), POINTER["box"][:2])
    return image


def small(image: Image.Image) -> Image.Image:
    """art.py draws at SCALE times the final size."""
    return image.resize((image.width // art.SCALE, image.height // art.SCALE), Image.LANCZOS)


def hero_goblin(cell: float) -> Image.Image:
    """The goblin, eyes open, with a gold glow round him."""
    sprite = art.goblin(cell, 0)
    pad = art.s(12)
    image = Image.new("RGBA", (sprite.width + 2 * pad, sprite.height + 2 * pad), (0, 0, 0, 0))
    halo = Image.new("RGBA", image.size, (0, 0, 0, 0))
    halo.paste(Image.new("RGBA", sprite.size, art.GOLD + (120,)), (pad, pad), sprite)
    image.alpha_composite(halo.filter(ImageFilter.GaussianBlur(art.s(8))))
    image.alpha_composite(sprite, (pad, pad))
    return image


def logo(image: Image.Image, x: float, y: float, size: float, anchor: str = "mm") -> None:
    art.text(image, (art.s(x), art.s(y)), "GCD GOBLIN", art.font(art.LOGO, size), anchor=anchor,
             glow=(200, 80, 60), bars=size / 14, outline=1.6)


def label(width: int, height: int, words: str) -> Image.Image:
    """A clear layer the frame's size with a small tag in the top-left corner
    of its 16:9 view, like the overlay's own chips: the goblin and the words
    on near-opaque black in a gold rule. Small and high, so the game's bars
    and the overlay's panels stay in view."""
    scale = width / FRAME_W
    hidden = max(0.0, (height - width * 9 / 16) / 2)
    image = art.canvas(width, height)
    face = art.font(art.LOGO, 40 * scale)
    goblin = hero_goblin(1.4 * scale)
    x, y = art.s(28 * scale), art.s(28 * scale + hidden)
    gap = art.s(4 * scale)
    words_w = face.getbbox(words)[2]
    box = (x, y, x + goblin.width + gap + words_w + art.s(26 * scale), y + goblin.height)
    draw = ImageDraw.Draw(image)
    draw.rectangle(box, fill=(8, 6, 12, 225), outline=art.GOLD + (220,), width=art.s(1.5 * scale))
    image.alpha_composite(goblin, (x, y))
    art.text(image, (x + goblin.width + gap, y + goblin.height // 2), words, face,
             glow=(200, 80, 60), bars=40 * scale / 14, outline=1.4)
    return small(image)


def card(lines: list) -> Image.Image:
    """An opening or closing card: the goblin, the logo, and lines of
    (words, colour, size), the first one glowing."""
    # nfo_box draws at art.py's SCALE already
    image = art.nfo_box(FRAME_W - 2 * art.MARGIN, FRAME_H - 2 * art.MARGIN, "gcd goblin")
    goblin = hero_goblin(9)
    image.alpha_composite(goblin, (art.s(FRAME_W / 2) - goblin.width // 2, art.s(140)))
    logo(image, FRAME_W / 2, 630, 150)
    for i, (words, color, size) in enumerate(lines):
        art.text(image, (art.s(FRAME_W / 2), art.s(760 + i * 62)), words, art.font(art.MONO_BOLD, size),
                 color=color, anchor="mm", glow=art.GOLD if i == 0 else None, outline=1)
    return small(image)


OUTRO = [("free on the rebind marketplace", art.GOLD_LIGHT, 40)]


def save_png(image: Image.Image, name: str) -> None:
    image.convert("RGB").save(OUT / f"{name}.png", optimize=True)


def icon() -> None:
    """128x128: the goblin on a black tile in a gold double rule."""
    size = 128
    image = art.canvas(size, size)
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((0, 0, art.s(size) - 1, art.s(size) - 1), art.s(14), fill=art.BACKGROUND + (255,))
    for inset, color in ((3, art.GOLD), (7, art.GOLD_DARK)):
        draw.rounded_rectangle((art.s(inset), art.s(inset), art.s(size - inset), art.s(size - inset)),
                               art.s(12 - inset / 2), outline=color + (255,), width=art.s(1.6))
    goblin = hero_goblin(2.6)
    image.alpha_composite(goblin, ((image.width - goblin.width) // 2, (image.height - goblin.height) // 2 + art.s(3)))
    small(image).save(OUT / "icon.png", optimize=True)


def cover(recording: Path) -> None:
    """The whole game with the menu open, filling the 16:9 view."""
    image = Image.new("RGBA", (SLIDE_W, SLIDE_H), art.BACKGROUND + (255,))
    image.alpha_composite(frame(recording, COVER_AT).resize((SLIDE_W, SAFE_H), Image.LANCZOS),
                          (0, (SLIDE_H - SAFE_H) // 2))
    save_png(image, "cover")


def stills(recording: Path) -> None:
    """Each still is its 16:9 view with the rest of the 1280x800 filled with
    the footage above and below it (black past the frame's edge)."""
    hidden = (SLIDE_H - SAFE_H) // 2
    for name, at, words, left, top in STILLS:
        still = frame(recording, at).crop((left, top - hidden, left + SLIDE_W, top - hidden + SLIDE_H))
        still.alpha_composite(label(SLIDE_W, SLIDE_H, words))
        save_png(still, name)


def zoom_filter(zoom: dict) -> str:
    """ffmpeg filter showing only the zoom's crop, enlarged to the frame,
    with a gold ring round each of its places."""
    left, top, right, bottom = zoom["crop"]
    k = FRAME_W / (right - left)
    gold = "0x{:02X}{:02X}{:02X}".format(*art.GOLD)
    rings = "".join(f",drawbox=x={round((x0 - left) * k) - 6}:y={round((y0 - top) * k) - 6}"
                    f":w={round((x1 - x0) * k) + 12}:h={round((y1 - y0) * k) + 12}:color={gold}@0.95:t=5"
                    for x0, y0, x1, y1 in zoom["rings"])
    return f"crop={right - left}:{bottom - top}:{left}:{top},scale={FRAME_W}:{FRAME_H}:flags=lanczos{rings}"


def compare_backdrop(words: str) -> Image.Image:
    """The comparison's frame: the label, each side's caption and the speed
    note, on black, for the two sides to be laid over."""
    image = Image.new("RGBA", (FRAME_W, FRAME_H), art.BACKGROUND + (255,))
    image.alpha_composite(label(FRAME_W, FRAME_H, words))
    captions = art.canvas(FRAME_W, FRAME_H)
    left = (FRAME_W - 2 * COMPARE_W - COMPARE_GAP) / 2
    for i, caption in enumerate(COMPARE["captions"]):
        x = left + i * (COMPARE_W + COMPARE_GAP) + COMPARE_W / 2
        art.text(captions, (art.s(x), art.s(COMPARE_TOP - 40)), caption, art.font(art.MONO_BOLD, 34),
                 color=art.GOLD_LIGHT, anchor="mm", outline=1)
    art.text(captions, (art.s(FRAME_W / 2), art.s(960)), COMPARE["note"], art.font(art.MONO_BOLD, 26),
             color=art.CREAM, anchor="mm", outline=1)
    image.alpha_composite(small(captions))
    return image


def compare_side() -> str:
    """ffmpeg filter for one side of the comparison: the crop, scaled to its
    width, graded and slowed, with a gold ring round the held key's button."""
    left, top, right, bottom = COMPARE["crop"]
    k = COMPARE_W / (right - left)
    x0, y0, x1, y1 = COMPARE["ring"]
    gold = "0x{:02X}{:02X}{:02X}".format(*art.GOLD)
    ring = (f"drawbox=x={round((x0 - left) * k) - 4}:y={round((y0 - top) * k) - 4}"
            f":w={round((x1 - x0) * k) + 8}:h={round((y1 - y0) * k) + 8}:color={gold}@0.95:t=4")
    return (f"crop={right - left}:{bottom - top}:{left}:{top},scale={COMPARE_W}:-2:flags=lanczos,"
            f"{GRADE},{ring},setpts=PTS/{COMPARE['speed']}")


def cut_seconds(cut: tuple) -> float:
    """How long a cut runs in its video."""
    start, length = cut[0], cut[1]
    return length / COMPARE["speed"] if isinstance(start, tuple) else length


def video(recording: Path, intro: list, cuts: list, name: str) -> None:
    """The intro card, the cuts and the outro card, each faded in and out,
    joined into one MP4 with the music under it."""
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        parts = []

        def still_clip(image: Image.Image, seconds: float, part: str) -> None:
            png, clip = tmp / f"{part}.png", tmp / f"{part}.mp4"
            image.convert("RGB").save(png)
            ffmpeg("-loop", "1", "-t", str(seconds), "-i", str(png), "-vf",
                   f"fade=in:st=0:d={FADE_S},fade=out:st={seconds - FADE_S}:d={FADE_S},fps=30,format=yuv420p",
                   "-c:v", "libx264", "-crf", "16", "-preset", "fast", str(clip))
            parts.append(clip)

        still_clip(card(intro), CARD_S["intro"], "intro")
        for i, cut in enumerate(cuts):
            start, length, words, zoom = cut
            seconds = cut_seconds(cut)
            band, clip = tmp / f"label{i}.png", tmp / f"cut{i}.mp4"
            fades = f"fade=in:st=0:d={FADE_S},fade=out:st={seconds - FADE_S}:d={FADE_S},fps=30,format=yuv420p"
            encode = ["-t", str(seconds), "-an", "-c:v", "libx264", "-crf", "16", "-preset", "fast", str(clip)]
            if isinstance(start, tuple):
                compare_backdrop(words).save(band)
                before, after = start
                x = (FRAME_W - 2 * COMPARE_W - COMPARE_GAP) // 2
                # the backdrop loops, so -t on the output ends the cut
                ffmpeg("-loop", "1", "-i", str(band),
                       "-ss", str(before), "-t", str(length), "-i", str(recording),
                       "-ss", str(after), "-t", str(length), "-i", str(recording),
                       "-filter_complex",
                       f"[1:v]{compare_side()}[a];[2:v]{compare_side()}[b];"
                       f"[0:v][a]overlay={x}:{COMPARE_TOP}[t];"
                       f"[t][b]overlay={x + COMPARE_W + COMPARE_GAP}:{COMPARE_TOP},{fades}", *encode)
            else:
                label(FRAME_W, FRAME_H, words).save(band)
                view = zoom_filter(zoom) if zoom else f"scale={FRAME_W}:{FRAME_H}:flags=lanczos"
                ffmpeg("-ss", str(start), "-t", str(length), "-i", str(recording), "-i", str(band),
                       "-filter_complex", f"[0:v]{GRADE},{view}[g];[g][1:v]overlay=0:0,{fades}", *encode)
            parts.append(clip)
        still_clip(card(OUTRO), CARD_S["outro"], "outro")

        seconds = CARD_S["intro"] + sum(cut_seconds(cut) for cut in cuts) + CARD_S["outro"]
        track = tmp / "music.wav"
        music.write(str(track), seconds, MUSIC_STYLE)
        # Joined with the concat filter, each part's timebase and pixel shape
        # made the same first: the concat demuxer copies parts as they are,
        # and froze on a part whose differed.
        inputs = [arg for part in parts for arg in ("-i", str(part))]
        same = "".join(f"[{i}:v]fps=30,settb=1/30,setsar=1,format=yuv420p[p{i}];" for i in range(len(parts)))
        joined = "".join(f"[p{i}]" for i in range(len(parts))) + f"concat=n={len(parts)}:v=1:a=0[v]"
        ffmpeg(*inputs, "-i", str(track), "-filter_complex", same + joined,
               "-map", "[v]", "-map", f"{len(parts)}:a",
               "-c:v", "libx264", "-crf", "27", "-preset", "slow", "-pix_fmt", "yuv420p",
               "-c:a", "aac", "-b:a", "128k", "-shortest", "-movflags", "+faststart",
               str(OUT / f"{name}.mp4"))


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit("usage: python .tools/make_listing.py <recording.mp4>")
    recording = Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    icon()
    cover(recording)
    stills(recording)
    video(recording, [(TAGLINE, art.GOLD_LIGHT, 40), ("  ·  ".join(FEATURES), art.CREAM, 30)],
          TRAILER, "trailer")
    video(recording, [("getting started", art.GOLD_LIGHT, 40)], GUIDE, "guide")


if __name__ == "__main__":
    main()
