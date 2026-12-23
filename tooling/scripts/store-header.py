#!/usr/bin/env python3
"""Product page header: a grip wax, a klister and a glide wax in the winter
landscape of the screenshots (winter_scene.py). 3840x1646, no transparency.

    tooling/scripts/store-header.py [file to write]

Packs come from the app's own artwork: run StoreArtTests/renderHeaderPacks()
with TEST_RUNNER_PREVIEW_RENDER_DIR set and copy the images to
tooling/Marketing/raw/scene. Everything that matters stays inside Apple's
centre area, x 1097-2743 and y 493-1154.
"""

import pathlib
import sys

from PIL import Image, ImageFilter

from winter_scene import landscape

ROOT = pathlib.Path(__file__).resolve().parents[2]
PACKS = ROOT / "tooling/Marketing/raw/scene"
OUT = ROOT / "tooling/Marketing/store-art/appstore-header-3840x1646.png"
SIZE = (3840, 1646)
TRAIL = [
    (-300, 1010), (180, 1120), (560, 1290), (980, 1400), (1700, 1425), (2300, 1400), (2760, 1290), (3020, 1060),
    (3120, 800), (3330, 560), (3640, 430), (4100, 330)]
SKIERS = [((620, 1310), 1, 0), ((1360, 1420), 1, 1), ((3075, 930), -1, 2), ((3500, 480), 1, 0)]
# Pack, height, centre and turn in degrees.
LAYOUT = [("swix.V40", 610, (1530, 822), 4), ("swix.KX65", 620, (1915, 822), -3), ("swix.PS7", 610, (2300, 822), 3)]


def lay(canvas, name, height, center, angle):
    art = Image.open(PACKS / f"pack-{name}.png").convert("RGBA")
    # Turned at full size and then scaled down, which keeps the edges smooth.
    size = (round(art.width * height / art.height * 3), height * 3)
    art = art.resize(size, Image.LANCZOS).rotate(angle, expand=True, resample=Image.BICUBIC)
    art = art.resize((art.width // 3, art.height // 3), Image.LANCZOS)
    x, y = center[0] - art.width // 2, center[1] - art.height // 2
    # The sun sits low at the upper left, as on the snow.
    for dx, dy, blur, strength in ((8, 6, 7, 0.55), (46, 34, 26, 0.45)):
        shadow = Image.new("RGBA", canvas.size, (46, 70, 118, 0))
        shape = Image.new("L", canvas.size, 0)
        shape.paste(art.getchannel("A").point(lambda a: int(a * strength)), (x + dx, y + dy))
        shadow.putalpha(shape.filter(ImageFilter.GaussianBlur(blur)))
        canvas.alpha_composite(shadow)
    canvas.alpha_composite(art, (x, y))


def main():
    out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else OUT
    picture = landscape(
        PACKS / "trace", SIZE, 74, [TRAIL], clear=[(1180, 440, 2680, 1210)], people=SKIERS, hares=[],
        views={"header": (0, 0, *SIZE)}, samples=160, seed=12, haze=0.04)["header"]
    canvas = Image.fromarray(picture).convert("RGBA")
    for item in LAYOUT:
        lay(canvas, *item)
    canvas.convert("RGB").save(out, optimize=True)
    print(out)


if __name__ == "__main__":
    main()
