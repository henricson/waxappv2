#!/usr/bin/env python3
"""Product page header: a grip wax, a klister and a glide wax laid out on
groomed snow beside a ski track. 3840x1646, no transparency.

Packs come from the app's own artwork: run StoreArtTests/renderHeaderPacks()
with TEST_RUNNER_PREVIEW_RENDER_DIR set and copy the images to
tooling/Marketing/raw/scene. Everything that matters stays inside Apple's
centre area, x 1097-2743 and y 493-1154.
"""

import pathlib

from PIL import Image, ImageFilter

from snow import from_above

ROOT = pathlib.Path(__file__).resolve().parents[2]
PACKS = ROOT / "tooling/Marketing/raw/scene"
OUT = ROOT / "tooling/Marketing/store-art/appstore-header-3840x1646.png"
SIZE = (3840, 1646)
ROUTE = [(-500, 2500), (420, 1700), (1060, 900), (1420, 100), (1600, -900)]
# Pack, height, centre and turn in degrees.
LAYOUT = [("swix.V40", 600, (1800, 830), 5), ("swix.KX65", 610, (2150, 826), -4), ("swix.PS7", 600, (2500, 830), 3)]


def lay(canvas, name, height, center, angle):
    art = Image.open(PACKS / f"pack-{name}.png").convert("RGBA")
    # Turned at full size and then scaled down, which keeps the edges smooth.
    size = (round(art.width * height / art.height * 3), height * 3)
    art = art.resize(size, Image.LANCZOS).rotate(angle, expand=True, resample=Image.BICUBIC)
    art = art.resize((art.width // 3, art.height // 3), Image.LANCZOS)
    x, y = center[0] - art.width // 2, center[1] - art.height // 2
    # The sun sits low at the upper left, as on the snow.
    for dx, dy, blur, strength in ((6, 5, 6, 0.50), (34, 25, 24, 0.40)):
        shadow = Image.new("RGBA", canvas.size, (52, 78, 128, 0))
        shape = Image.new("L", canvas.size, 0)
        shape.paste(art.getchannel("A").point(lambda a: int(a * strength)), (x + dx, y + dy))
        shadow.putalpha(shape.filter(ImageFilter.GaussianBlur(blur)))
        canvas.alpha_composite(shadow)
    canvas.alpha_composite(art, (x, y))


def main():
    canvas = Image.fromarray(from_above(SIZE, ROUTE, 6.2, seed=11)).convert("RGBA")
    for item in LAYOUT:
        lay(canvas, *item)
    canvas.convert("RGB").save(OUT, optimize=True)
    print(OUT.relative_to(ROOT))


if __name__ == "__main__":
    main()
