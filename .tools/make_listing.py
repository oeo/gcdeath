"""Builds the marketplace media for gcdeath into assets/listing/:

    python .tools/make_listing.py

It writes the 128x128 icon, the cover and gallery stills (1280x800 PNG, the
marketplace's size), a trailer and a getting-started video (MP4, 1080p, with
original music from music.py).

Everything is composed from assets/source/:
  backdrop.jpg  one 2560x1440 frame of the game, the overlay's own corner of
                the screen clear (the frame is from a recording; anything
                else in it stays out of the views below)
  overlay/      gcdeath's strips, notices and menus as Rebind draws them,
                captured by capture_overlay.py; run that again after
                changing the overlay's look or any text the media shows
The cover, title cards and tags are drawn in the overlay's Clinical look
(art.py) with the block logo of the in-game banner (banner.py).

The marketplace shows images in a 16:9 frame, cropping 40 px off the top and
bottom of a 1280x800 image, so everything that matters sits in the middle
1280x720 (SAFE_H).

Needs Pillow and ffmpeg.
"""

import subprocess
import tempfile
from pathlib import Path

import art
import banner
import music
from PIL import Image, ImageDraw

TOOLS = Path(__file__).resolve().parent
SOURCE = TOOLS.parent / "assets" / "source"
OUT = TOOLS.parent / "assets" / "listing"
FRAME_W, FRAME_H = 1920, 1080
SLIDE_W, SLIDE_H = 1280, 800
SAFE_H = SLIDE_W * 9 // 16
HIDDEN = (SLIDE_H - SAFE_H) // 2
FADE_S = 0.25
MUSIC_STYLE = "lofi"

TAGLINE = "global cooldown // local doom"
FEATURES = ("turbo", "priority key", "interrupt gates", "rotations")
# the cover's list, as the README's "what you get" box
COVER_FEATURES = [
    ("turbo", "hold a key and every gcd fires on time"),
    ("priority key", "the right curse or dot, per enemy"),
    ("interrupt", "spell lock + seduction, only when worth it"),
    ("rotation", "play it once, replay it on one key"),
    ("guards", "mana, cast and windows key guards"),
    ("hud", "target health, EXECUTE, CASTING, F10 menu"),
]

# The part of backdrop.jpg a still shows: the player and target frames, the
# targeted mob and the character on the road, clear of the recording's
# keystroke overlay in the bottom-left corner.
VIEW = (160, 0)
# gcdeath's column, as its "Top left" Strip position lays it out
# (lib/overlay.luau): the strip, the band notices show in, then the menu.
PAD, STRIP_H, NOTICE_H, GAP = 10, 32, 180, 8
SLOTS = {
    "strip": (PAD, PAD),
    "notice": (PAD, PAD + STRIP_H + GAP),
    "menu": (PAD, PAD + STRIP_H + GAP + NOTICE_H + GAP),
}
# Each scene: its tag, and the captured widgets in their slots.
SCENES = {
    "menu": ("OVERLAY MENU", [("strip-idle", "strip"), ("toast-turbo", "notice"), ("menu", "menu")]),
    "turbo": ("TURBO KEYPRESS", [("strip-casting", "strip"), ("toast-turbo", "notice")]),
    "record": ("ROTATION RECORDING", [("strip-rec", "strip")]),
    "play": ("ROTATION PLAYBACK", [("strip-play", "strip")]),
    "interrupt": ("INTERRUPT GATE", [("strip-refused", "strip")]),
    "install": ("1  PRESS F10, INSTALL ADDON", [("strip-idle", "strip"), ("menu-install", "menu")]),
    "reload": ("2  TYPE /RELOAD IN GAME", [("strip-idle", "strip"), ("toast-installed", "notice")]),
    "hold": ("3  HOLD AN ABILITY KEY", [("strip-casting", "strip"), ("toast-turbo", "notice")]),
}
# Gallery stills: file name -> scene
STILLS = {"shot-menu": "menu", "shot-turbo": "turbo", "shot-record": "record", "shot-play": "play",
          "shot-interrupt": "interrupt"}
# Videos: (scene, seconds) between the intro and outro cards
TRAILER = [("menu", 3.5), ("turbo", 3.0), ("interrupt", 3.0), ("record", 3.0), ("play", 3.0)]
GUIDE = [("install", 3.5), ("reload", 3.0), ("hold", 3.0)]
CARD_S = {"intro": 2.5, "outro": 3.0}
OUTRO = [("a private build for rebind  //  rebind.gg", art.DIM, 34)]


def ffmpeg(*args: str) -> None:
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *args], check=True)


def small(image: Image.Image) -> Image.Image:
    """art.py draws at SCALE times the final size."""
    return image.resize((image.width // art.SCALE, image.height // art.SCALE), Image.LANCZOS)


def logo(width: float) -> Image.Image:
    """The block logo `width` final units wide, drawn at art.py's SCALE with
    its cells kept sharp."""
    image = banner.render()
    w = art.s(width)
    return image.resize((w, round(image.height * w / image.width)), Image.NEAREST)


def tag(width: int, height: int, words: str) -> Image.Image:
    """A clear layer the size given with a small tag in the top-right corner
    of its 16:9 view, like the overlay's own strip: "gcdeath //" dim, then the
    words, on the Clinical surface in a square one-pixel border. Top right,
    so gcdeath's own column in the top left stays in view."""
    scale = width / FRAME_W
    hidden = max(0.0, (height - width * 9 / 16) / 2)
    image = art.canvas(width, height)
    face = art.font(art.MONO_BOLD, 30 * scale)
    prefix = "gcdeath // "
    draw = ImageDraw.Draw(image)
    pad = art.s(14 * scale)
    prefix_w = draw.textlength(prefix, font=face)
    chip_w = pad + prefix_w + draw.textlength(words, font=face) + pad
    chip_h = art.s(54 * scale)
    x, y = art.s(width - 28 * scale) - chip_w, art.s(28 * scale + hidden)
    draw.rectangle((x, y, x + chip_w, y + chip_h), fill=art.SURFACE + (238,), outline=art.BORDER + (255,),
                   width=max(1, art.s(scale)))
    art.text(image, (x + pad, y + chip_h // 2), prefix, face, color=art.DIM, outline=0.6)
    art.text(image, (x + pad + prefix_w, y + chip_h // 2), words, face, color=art.WHITE, outline=0.6)
    return small(image)


def scene(name: str) -> Image.Image:
    """The scene as a 1280x800 still: the backdrop's view with gcdeath's
    widgets in their slots, at the screen's own pixel size, inside the 16:9
    view the marketplace shows, and the scene's tag."""
    words, widgets = SCENES[name]
    backdrop = Image.open(SOURCE / "backdrop.jpg").convert("RGBA")
    image = backdrop.crop((VIEW[0], VIEW[1], VIEW[0] + SLIDE_W, VIEW[1] + SLIDE_H))
    for widget, slot in widgets:
        x, y = SLOTS[slot]
        image.alpha_composite(Image.open(SOURCE / "overlay" / f"{widget}.png").convert("RGBA"), (x, HIDDEN + y))
    image.alpha_composite(tag(SLIDE_W, SLIDE_H, words))
    return image


def card(lines: list) -> Image.Image:
    """An opening or closing card: the block logo and lines of
    (words, colour, size) in the NFO frame."""
    # nfo_box draws at art.py's SCALE already
    image = art.nfo_box(FRAME_W - 2 * art.MARGIN, FRAME_H - 2 * art.MARGIN, "gcdeath")
    mark = logo(1280)
    image.alpha_composite(mark, (art.s(FRAME_W / 2) - mark.width // 2, art.s(250)))
    for i, (words, color, size) in enumerate(lines):
        art.text(image, (art.s(FRAME_W / 2), art.s(700 + i * 62)), words, art.font(art.MONO_BOLD, size),
                 color=color, anchor="mm", outline=0.8)
    return small(image)


def save_png(image: Image.Image, name: str) -> None:
    image.convert("RGB").save(OUT / f"{name}.png", optimize=True)


def icon() -> None:
    """128x128: the block g on a square Clinical tile in a one-pixel border,
    drawn at its final size so the cells stay sharp."""
    size = 128
    image = Image.new("RGBA", (size, size), art.SURFACE + (255,))
    ImageDraw.Draw(image).rectangle((0, 0, size - 1, size - 1), outline=art.BORDER + (255,))
    mark = banner.render("g", 12, 14, 8)
    mark = mark.resize((96, round(mark.height * 96 / mark.width)), Image.NEAREST)
    image.alpha_composite(mark, ((size - mark.width) // 2, (size - mark.height) // 2))
    image.save(OUT / "icon.png", optimize=True)


def cover() -> None:
    """The NFO: the block logo, the tagline and the feature list in the
    Clinical frame, everything inside the 16:9 view the marketplace shows."""
    image = Image.new("RGBA", (art.s(SLIDE_W), art.s(SLIDE_H)), art.BACKGROUND + (255,))
    box = art.nfo_box(SLIDE_W - 2 * art.MARGIN - 40, SAFE_H - 2 * art.MARGIN - 24, "release")
    image.alpha_composite(box, (art.s(20), art.s(HIDDEN + 12)))
    mark = logo(860)
    image.alpha_composite(mark, (art.s(SLIDE_W / 2) - mark.width // 2, art.s(HIDDEN + 70)))
    art.text(image, (art.s(SLIDE_W / 2), art.s(HIDDEN + 330)), TAGLINE, art.font(art.MONO_BOLD, 26),
             color=art.WHITE, anchor="mm", outline=0.6)
    face = art.font(art.MONO_BOLD, 19)
    for i, (name, what) in enumerate(COVER_FEATURES):
        y = art.s(HIDDEN + 400 + i * 38)
        art.text(image, (art.s(250), y), (name + " ").ljust(16, "."), face, color=art.DIM, outline=0.5)
        art.text(image, (art.s(250 + 190), y), what, face, color=art.WHITE, outline=0.5)
    save_png(small(image), "cover")


def video(intro: list, scenes: list, name: str) -> None:
    """The intro card, each scene's 16:9 view at 1080p and the outro card,
    each faded in and out, joined into one MP4 with the music under it."""
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        parts = []

        def clip(image: Image.Image, seconds: float, part: str) -> None:
            png, mp4 = tmp / f"{part}.png", tmp / f"{part}.mp4"
            image.convert("RGB").resize((FRAME_W, FRAME_H), Image.LANCZOS).save(png)
            ffmpeg("-loop", "1", "-t", str(seconds), "-i", str(png), "-vf",
                   f"fade=in:st=0:d={FADE_S},fade=out:st={seconds - FADE_S}:d={FADE_S},fps=30,format=yuv420p",
                   "-c:v", "libx264", "-crf", "16", "-preset", "fast", str(mp4))
            parts.append(mp4)

        clip(card(intro), CARD_S["intro"], "intro")
        for i, (scene_name, seconds) in enumerate(scenes):
            clip(scene(scene_name).crop((0, HIDDEN, SLIDE_W, HIDDEN + SAFE_H)), seconds, f"scene{i}")
        clip(card(OUTRO), CARD_S["outro"], "outro")

        seconds = CARD_S["intro"] + sum(s for _, s in scenes) + CARD_S["outro"]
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
    OUT.mkdir(parents=True, exist_ok=True)
    icon()
    cover()
    for file, scene_name in STILLS.items():
        save_png(scene(scene_name), file)
    video([(TAGLINE, art.WHITE, 40), ("  ·  ".join(FEATURES), art.DIM, 30)], TRAILER, "trailer")
    video([("getting started", art.WHITE, 40)], GUIDE, "guide")


if __name__ == "__main__":
    main()
