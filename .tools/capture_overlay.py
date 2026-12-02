"""Captures gcdeath's overlay widgets as Rebind really draws them, for the
listing media (make_listing.py):

    python .tools/capture_overlay.py

Runs overlay_widgets.lua with `rebind exec`, which shows every strip, notice
and menu the stills use on the primary monitor, screenshots it, cuts each
widget out by its Clinical surface and border, and clears them again. Writes
assets/source/overlay/<name>.png. Rebind must be running; leave the keyboard
and mouse alone for the few seconds it takes, as the menus take the arrow
keys while they are open.

Needs Pillow and the rebind CLI. Run it again after changing the overlay's
look or any text the media shows.
"""

import subprocess
import time
from pathlib import Path

from PIL import ImageGrab

TOOLS = Path(__file__).resolve().parent
OUT = TOOLS.parent / "assets" / "source" / "overlay"
# per pass, a point inside each widget, as overlay_widgets.lua places them
PASSES = {
    1: {
        "strip-idle": (12, 25),
        "strip-casting": (12, 85),
        "strip-rec": (12, 145),
        "strip-play": (12, 205),
        "strip-refused": (12, 265),
        "toast-turbo": (12, 360),
        "menu": (623, 440),
    },
    2: {"toast-installed": (12, 40), "menu-install": (623, 440)},
}
SURFACE, BORDER = (16, 18, 20), (58, 63, 70)


def rebind_exec(code: str) -> str:
    # UTF-8 both ways: the widgets' text has block characters the console's
    # default code page cannot carry
    return subprocess.run(["rebind", "exec", "-"], input=code, capture_output=True, text=True,
                          encoding="utf-8", check=True).stdout


def near(color: tuple, target: tuple, tolerance: int) -> bool:
    return sum(abs(a - b) for a, b in zip(color, target)) <= tolerance


def box_at(pixels, size: tuple, x: int, y: int) -> tuple:
    """The widget containing (x, y): from the probe, out along its row and the
    column just inside its left edge to where the surface and border end."""
    width, height = size

    def widget(px: int, py: int) -> bool:
        color = pixels[px, py]
        return near(color, SURFACE, 8) or near(color, BORDER, 10)

    x0 = x
    while x0 > 0 and widget(x0 - 1, y):
        x0 -= 1
    y0 = y1 = y
    while y0 > 0 and widget(x0 + 1, y0 - 1):
        y0 -= 1
    while y1 < height - 1 and widget(x0 + 1, y1 + 1):
        y1 += 1
    # the right edge: text inside the top row can break the run, so a gap of
    # a few columns is crossed
    x1, gap = x0, 0
    while x1 < width - 1 and gap <= 3:
        gap = 0 if widget(x1 + 1, y0 + 1) else gap + 1
        x1 += 1
    return x0, y0, x1 - gap, y1


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    widgets = (TOOLS / "overlay_widgets.lua").read_text(encoding="utf-8")
    for number, probes in PASSES.items():
        print(rebind_exec(f"LISTING_PASS = {number}\n" + widgets).strip())
        time.sleep(2)  # the overlay draws asynchronously
        try:
            screen = ImageGrab.grab(all_screens=True).convert("RGB")
        finally:
            rebind_exec("rb.overlay.clear() return 'cleared'")
        pixels = screen.load()
        for name, (x, y) in probes.items():
            left, top, right, bottom = box_at(pixels, screen.size, x, y)
            screen.crop((left, top, right + 1, bottom + 1)).save(OUT / f"{name}.png", optimize=True)
            print(f"{name:16} {right - left + 1}x{bottom - top + 1}")
        time.sleep(0.5)


if __name__ == "__main__":
    main()
