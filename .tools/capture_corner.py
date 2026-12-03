"""Captures the gcdeath corner as Rebind reads it, for the README's figures
(make_readme.py):

    python .tools/capture_corner.py

With WoW in front and the gcdeath addon loaded, it shows a red "REBIND IS
CONTROLLING THE COMPUTER" box in the middle of the screen, finds the grid
the way lib/grid.luau does, reads each square's middle with
rb.screen.pixel_hex and the panel's seven rows with rb.screen.read, then
screenshots only the panel and the squares. It sends no keys and no mouse
input, and the box goes whatever happens. Writes assets/source/corner.png
and corner.json.

`rebind exec` cannot wait at a chunk's top level, so the OCR runs in an
rb.run that leaves its result in a global, which later chunks poll.

Needs Pillow and the rebind CLI. The panel shows whatever is live, such as
your target's name: look at corner.png before committing it.
"""

import json
import math
import time
from pathlib import Path

from PIL import ImageGrab

from capture_overlay import rebind_exec

OUT = Path(__file__).resolve().parent.parent / "assets" / "source"

BANNER = """
CC_BANNER = rb.overlay.surface({
  anchor = "center", width = 760, height = 120, capturable = false,
  ops = {
    { kind = "rect", w = 760, h = 120, fill = "#FF0000" },
    { kind = "text", x = 40, y = 40, size = 32,
      spans = { { text = "REBIND IS CONTROLLING THE COMPUTER", color = "#FFFFFF", bold = true } } },
  },
})
return rb.json.stringify(rb.system.window())
"""

# grid.chat's search and spot(), from lib/grid.luau: keep the numbers in step
# (BLOCK 4, FAR_ANCHOR 160, MAX_SCALE 2.25, MAX_MARGIN 40, EDGE_BLEND 0.6)
SQUARES = """
local w = rb.system.window()
local reach = 16 + math.ceil((40 + 4) * 2.25)
local near = rb.screen.search_color({ w.x, w.y + w.height - reach, w.x + reach, w.y + w.height }, "ff00ff", 0.1)
if not near then return rb.json.stringify({ error = "no anchor in the corner" }) end
local far = rb.screen.search_color({ near.x + math.ceil(64 * 4 * 2.25), near.y,
  math.min(near.x + math.ceil(161 * 4 * 2.25), w.x + w.width), near.y + 1 }, "ff00ff", 0.1)
if not far then return rb.json.stringify({ error = "no far anchor" }) end
local scale = (far.x - near.x) / 640
local x, y = near.x - 0.6 * scale, near.y - 0.6 * scale
local row = math.floor(y + 2 * scale)
local squares = {}
for _, n in { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 160 } do
  squares[tostring(n)] = rb.screen.pixel_hex(math.floor(x + (n + 0.5) * 4 * scale), row)
end
return rb.json.stringify({ near = near, far = far, scale = scale, x = x, y = y, row = row,
  window = { w.x, w.y, w.x + w.width, w.y + w.height }, squares = squares })
"""

# read_panel() from lib/grid.luau: text 5 game pixels right of square 0 and
# 89 above its top, 266 wide, 12 a row, read at 3 times size
OCR = """
CC_OCR = nil
rb.run(function()
  local ok, result = pcall(function()
    local rows = {}
    for r = 1, 7 do
      local left = math.floor(%(x)s + 5 * %(scale)s)
      local top = math.floor(%(y)s + (-89 + (r - 1) * 12) * %(scale)s)
      local page = rb.screen.read({ region = { x = left, y = top,
        w = math.ceil(266 * %(scale)s), h = math.ceil(12 * %(scale)s) }, scale = 3 })
      local words = {}
      for _, word in page.words do
        table.insert(words, { text = word.text, cx = word.cx, cy = word.cy })
      end
      rows[r] = { left = left, top = top, words = words }
    end
    return rows
  end)
  CC_OCR = rb.json.stringify(if ok then { rows = result } else { error = tostring(result) })
end)
return "started"
"""


def main() -> None:
    try:
        window = json.loads(rebind_exec(BANNER))
        if "World of Warcraft" not in (window.get("title") or ""):
            raise SystemExit(f"WoW is not in front: {window.get('title')!r}")
        grid = json.loads(rebind_exec(SQUARES))
        if "error" in grid:
            raise SystemExit(grid["error"])
        rebind_exec(OCR % grid)
        for _ in range(50):
            ocr = rebind_exec("return CC_OCR or ''").strip()
            if ocr:
                break
            time.sleep(0.2)
        else:
            raise SystemExit("the OCR did not finish")
        ocr = json.loads(ocr)
        if "error" in ocr:
            raise SystemExit(ocr["error"])
        # the panel stands 94 game pixels tall on the 4-pixel squares, kept
        # inside the window: at its edge the edge blend puts x a fraction out
        left, top, right, bottom = grid["window"]
        box = (max(math.floor(grid["x"]), left), max(math.floor(grid["y"] - 94 * grid["scale"]), top),
               min(math.ceil(grid["x"] + 276 * grid["scale"]), right),
               min(math.ceil(grid["y"] + 4 * grid["scale"]), bottom))
        shot = ImageGrab.grab(bbox=box, all_screens=True)
    finally:
        rebind_exec("if CC_BANNER then CC_BANNER:remove() end CC_BANNER = nil return 'cleared'")
    OUT.mkdir(parents=True, exist_ok=True)
    shot.save(OUT / "corner.png", optimize=True)
    (OUT / "corner.json").write_text(json.dumps({"box": box, **grid, **ocr}, indent=1), encoding="utf-8")
    print(f"corner {shot.width}x{shot.height}, stretch {grid['scale']:.3f}")


if __name__ == "__main__":
    main()
