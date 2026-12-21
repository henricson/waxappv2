#!/usr/bin/env python3
"""Frame raw screenshots into App Store marketing slides.

    tooling/scripts/frame-screenshots.py [iphone|ipad|duo-unfolded|duo-folded|duo ...]

Reads tooling/Marketing/raw/<device>/<locale>/<scene>.png (see
store-shots.py) and the copy in tooling/Marketing/captions/captions.json,
and writes App Store-sized slides to

    tooling/fastlane/screenshots/<locale>/<NN>_<device>_<scene>.png          (iphone, ipad)
    tooling/fastlane/screenshots-duo/<locale>/<NN>_<device>_<scene>.png      (duo)

ready for `fastlane ios screenshots` and `fastlane ios duo_screenshots`. Needs Pillow.
"""

import json
import pathlib
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
CAPTIONS = ROOT / "tooling/Marketing/captions/captions.json"
RAW = ROOT / "tooling/Marketing/raw"
OUT = ROOT / "tooling/fastlane/screenshots"
OUT_DUO = ROOT / "tooling/fastlane/screenshots-duo"
ICON = ROOT / "tooling/Marketing/header/app-icon.png"
DUO_CHROME_CACHE = pathlib.Path("/tmp/getgrip-duo-chrome")
FONT = "/System/Library/Fonts/SFNS.ttf"
JA_FONT_BOLD = "/System/Library/Fonts/ヒラギノ角ゴシック W7.ttc"
JA_FONT_REGULAR = "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc"

# App Store canvas per device class: 6.9" iPhone, 13" iPad, and iPhone Duo
# (folded 5.4" outer portrait + unfolded 7.6" inner landscape).
CANVAS = {
    "iphone": (1320, 2868),
    "ipad": (2064, 2752),
    "duo-folded": (1398, 2034),
    "duo-unfolded": (2853, 2007),
}

# Share of the canvas width the device occupies, and the screen's corner
# radius as a share of the screen width (used for synthetic iPhone/iPad frames).
DEVICE = {
    "iphone": {"width": 0.80, "radius": 0.135, "bezel": 0.020},
    "ipad": {"width": 0.84, "radius": 0.030, "bezel": 0.014},
}

# 5 unique scenes for iPhone Duo (3 unfolded + 2 folded, zero duplicate screens),
# alternating poses so the product page showcases both displays without repeats.
DUO_PLAN = [
    ("duo-unfolded", "01-grip"),
    ("duo-folded", "02-glide"),
    ("duo-unfolded", "03-klister"),
    ("duo-folded", "05-library"),
    ("duo-unfolded", "06-map"),
]

TOP = (14, 38, 78)
BOTTOM = (44, 104, 189)
CJK_NO_START = set("、。・！？：；）」』】ー〜…,.!?:;")

_DUO_ASSET_CACHE = {}


def ensure_duo_chrome_assets():
    """Render official Apple DeviceKit iPhone Duo vector PDFs into cached high-res PNGs."""
    expected = [
        "folded_frame.png", "folded_mask.png", "folded_vol.png", "folded_power.png",
        "unfolded_frame.png", "unfolded_mask.png", "unfolded_vol.png", "unfolded_power.png",
    ]
    if all((DUO_CHROME_CACHE / f).exists() for f in expected):
        return DUO_CHROME_CACHE

    DUO_CHROME_CACHE.mkdir(parents=True, exist_ok=True)
    swift_code = f"""
import Foundation
import CoreGraphics
import PDFKit
import ImageIO
import UniformTypeIdentifiers

func renderPDF(_ path: String, width: Int, height: Int, rotateCW90: Bool = false) -> CGImage? {{
    guard let doc = PDFDocument(url: URL(fileURLWithPath: path)), let page = doc.page(at: 0) else {{ return nil }}
    let media = page.bounds(for: .mediaBox)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {{ return nil }}
    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    if rotateCW90 {{
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.rotate(by: -.pi / 2.0)
        ctx.scaleBy(x: CGFloat(height) / media.width, y: CGFloat(width) / media.height)
    }} else {{
        ctx.scaleBy(x: CGFloat(width) / media.width, y: CGFloat(height) / media.height)
    }}
    page.draw(with: .mediaBox, to: ctx)
    return ctx.makeImage()
}}

func savePNG(_ img: CGImage, to path: String) {{
    let url = URL(fileURLWithPath: path)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {{ return }}
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}}

let outDir = "{DUO_CHROME_CACHE}"
let jobs: [(String, String, Int, Int, Bool)] = [
    ("/Library/Developer/DeviceKit/Chrome/phone15.devicechrome/Contents/Resources/PhoneComposite.pdf", "folded_frame.png", 1542, 2118, false),
    ("/Library/Developer/DeviceKit/FramebufferMasks/1C896A2B-F0D7-405C-8D0F-66E4B80AD044.pdf", "folded_mask.png", 1398, 2034, false),
    ("/Library/Developer/DeviceKit/Chrome/phone15.devicechrome/Contents/Resources/Vol BTN.pdf", "folded_vol.png", 198, 48, false),
    ("/Library/Developer/DeviceKit/Chrome/phone15.devicechrome/Contents/Resources/X_Power BTN.pdf", "folded_power.png", 48, 339, false),
    ("/Library/Developer/DeviceKit/Chrome/phone14.devicechrome/Contents/Resources/PhoneComposite.pdf", "unfolded_frame.png", 2962, 2116, true),
    ("/Library/Developer/DeviceKit/FramebufferMasks/BF0DC480-5EE2-4EC1-B02B-C75E94759832.pdf", "unfolded_mask.png", 2853, 2007, true),
    ("/Library/Developer/DeviceKit/Chrome/phone14.devicechrome/Contents/Resources/Vol BTN.pdf", "unfolded_vol.png", 202, 51, false),
    ("/Library/Developer/DeviceKit/Chrome/phone14.devicechrome/Contents/Resources/X Power BTN.pdf", "unfolded_power.png", 51, 343, false),
]
for (src, dst, w, h, rot) in jobs {{
    guard let img = renderPDF(src, width: w, height: h, rotateCW90: rot) else {{
        fputs("Failed to render \\(src)\\n", stderr)
        exit(1)
    }}
    savePNG(img, to: "\\(outDir)/\\(dst)")
}}
"""
    subprocess.run(["swift", "-e", swift_code], check=True)
    return DUO_CHROME_CACHE


def duo_asset(name):
    if name not in _DUO_ASSET_CACHE:
        cache = ensure_duo_chrome_assets()
        _DUO_ASSET_CACHE[name] = Image.open(cache / name).convert("RGBA")
    return _DUO_ASSET_CACHE[name]


def font(size, weight, locale="en-US"):
    if locale.startswith("ja"):
        path = JA_FONT_BOLD if weight == "Bold" else JA_FONT_REGULAR
        return ImageFont.truetype(path, size)
    f = ImageFont.truetype(FONT, size)
    f.set_variation_by_name(weight)
    return f


def gradient(size):
    w, h = size
    column = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / (h - 1)
        column.putpixel((0, y), tuple(int(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    return column.resize((w, h))


def ridges(size):
    """Two faint mountain ranges across the lower half, echoing the ridge
    printed on the Pro by Swix packs."""
    w, h = size
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for top, alpha, profile in (
        (0.56, 26, [0.30, 0.10, 0.42, 0.00, 0.30, 0.05, 0.36]),
        (0.66, 34, [0.62, 0.40, 0.55, 0.22, 0.00, 0.34, 0.46, 0.18, 0.50]),
    ):
        depth = 0.10
        points = [(0, h)]
        for i, v in enumerate(profile):
            points.append((w * i / (len(profile) - 1), h * (top + v * depth)))
        points.append((w, h))
        draw.polygon(points, fill=(255, 255, 255, alpha))
    return layer


def wrap_cjk(draw, text, face, max_width):
    plain = text.replace("\u200b", "")
    if draw.textlength(plain, font=face) <= max_width:
        return [plain]

    # Honor explicit phrase-break hints (\u200b) when wrapping across lines.
    if "\u200b" in text:
        chunks = [c for c in text.split("\u200b") if c]
        best = None
        for i in range(1, len(chunks)):
            first, second = "".join(chunks[:i]), "".join(chunks[i:])
            widest = max(draw.textlength(first, font=face), draw.textlength(second, font=face))
            if widest <= max_width and (best is None or widest < best[0]):
                best = (widest, [first, second])
        if best:
            return best[1]
    text = plain

    # Prefer balanced two-line split when it fits without starting line 2 on punctuation.
    best = None
    for i in range(1, len(text)):
        if text[i] in CJK_NO_START:
            continue
        first, second = text[:i].strip(), text[i:].strip()
        if not first or not second:
            continue
        widest = max(draw.textlength(first, font=face), draw.textlength(second, font=face))
        if widest <= max_width and (best is None or widest < best[0]):
            best = (widest, [first, second])
    if best:
        return best[1]

    lines, line = [], ""
    for ch in text:
        candidate = line + ch
        if draw.textlength(candidate, font=face) <= max_width or not line:
            line = candidate
        else:
            lines.append(line)
            line = ch
    if line:
        lines.append(line)
    return lines


def wrap(draw, text, face, max_width, locale="en-US"):
    if locale.startswith("ja"):
        return wrap_cjk(draw, text, face, max_width)

    words, lines, line = text.split(), [], ""
    for word in words:
        candidate = f"{line} {word}".strip()
        if draw.textlength(candidate, font=face) <= max_width or not line:
            line = candidate
        else:
            lines.append(line)
            line = word
    lines.append(line)
    if len(lines) != 2:
        return lines

    # Two lines: split where the longer line is shortest, so a title never
    # ends with one orphaned word.
    best = None
    for i in range(1, len(words)):
        first, second = " ".join(words[:i]), " ".join(words[i:])
        widest = max(draw.textlength(first, font=face), draw.textlength(second, font=face))
        if widest <= max_width and (best is None or widest < best[0]):
            best = (widest, [first, second])
    return best[1] if best else lines


def rounded_mask(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=radius, fill=255)
    return mask


def frame_duo(device, raw_path, copy, shows_logo, locale="en-US"):
    """Composite an iPhone Duo screenshot using Apple's real vector device frames."""
    w, h = CANVAS[device]
    canvas = gradient((w, h)).convert("RGBA")
    canvas.alpha_composite(ridges((w, h)))
    draw = ImageDraw.Draw(canvas)

    if device == "duo-folded":
        frame_img = duo_asset("folded_frame.png")
        mask_img = duo_asset("folded_mask.png")
        vol_img = duo_asset("folded_vol.png")
        pwr_img = duo_asset("folded_power.png")

        # Screen inside phone15 PhoneComposite (1542x2118): left=78, top=42, screen=1398x2034
        pad_t, pad_r = 10, 10
        body_full = Image.new("RGBA", (frame_img.width + pad_r, frame_img.height + pad_t), (0, 0, 0, 0))
        # Flush machined buttons: volume on top edge, Touch ID power button on right edge
        body_full.alpha_composite(vol_img, (708, 4))
        body_full.alpha_composite(vol_img, (948, 4))
        body_full.alpha_composite(pwr_img, (frame_img.width - 42, pad_t + 606))
        body_full.alpha_composite(frame_img, (0, pad_t))

        shot = Image.open(raw_path).convert("RGBA").resize((1398, 2034), Image.LANCZOS)
        shot.putalpha(mask_img.getchannel("A"))
        body_full.alpha_composite(shot, (78, pad_t + 42))

        y = int(h * (0.044 if shows_logo else 0.056))
        if shows_logo and ICON.exists():
            icon_size = int(w * 0.112)
            icon = Image.open(ICON).convert("RGBA").resize((icon_size, icon_size), Image.LANCZOS)
            icon.putalpha(rounded_mask(icon.size, int(icon_size * 0.2237)))
            word = font(int(w * 0.064), "Bold", locale="en-US")
            gap = int(w * 0.026)
            word_w = draw.textlength("GetGrip", font=word)
            x0 = int((w - icon_size - gap - word_w) / 2)
            canvas.alpha_composite(icon, (x0, y))
            draw.text(
                (x0 + icon_size + gap, y + icon_size / 2), "GetGrip", font=word,
                fill=(255, 255, 255), anchor="lm")
            y += icon_size + int(h * 0.028)

        hl_scale = 0.062 if locale.startswith("ja") else 0.070
        headline = font(int(w * hl_scale), "Bold", locale=locale)
        for line in wrap(draw, copy["headline"], headline, w * 0.86, locale=locale):
            draw.text((w / 2, y), line, font=headline, fill=(255, 255, 255), anchor="ma")
            y += int(headline.size * (1.22 if locale.startswith("ja") else 1.12))

        y += int(h * 0.011)
        sh_scale = 0.034 if locale.startswith("ja") else 0.038
        subhead = font(int(w * sh_scale), "Regular", locale=locale)
        for line in wrap(draw, copy["subhead"], subhead, w * 0.84, locale=locale):
            draw.text((w / 2, y), line, font=subhead, fill=(255, 255, 255, 214), anchor="ma")
            y += int(subhead.size * (1.30 if locale.startswith("ja") else 1.24))

        # Fit the entire folded iPhone Duo cleanly inside the canvas with balanced
        # margins so the left hinge spine and all 4 corners show cleanly.
        top_gap = int(h * 0.026)
        bottom_margin = int(h * 0.036)
        avail_h = h - (y + top_gap) - bottom_margin
        max_w = int(w * 0.77)
        scale = min(max_w / body_full.width, avail_h / body_full.height)
        body_scaled = body_full.resize((int(body_full.width * scale), int(body_full.height * scale)), Image.LANCZOS)
        top = y + top_gap + max(0, (avail_h - body_scaled.height) // 2)
        # Optically center the main device body (ignoring the subtle right power button overhang)
        left = int((w - frame_img.width * scale) / 2)
    else:
        frame_img = duo_asset("unfolded_frame.png")
        mask_img = duo_asset("unfolded_mask.png")
        vol_img = duo_asset("unfolded_vol.png")
        pwr_img = duo_asset("unfolded_power.png")

        # Screen inside landscape phone14 PhoneComposite (2962x2116): border = 55px, screen = 2853x2007
        pad_t, pad_r = 12, 12
        body_full = Image.new("RGBA", (frame_img.width + pad_r, frame_img.height + pad_t), (0, 0, 0, 0))
        body_full.alpha_composite(vol_img, (int(frame_img.width * 0.72), 4))
        body_full.alpha_composite(vol_img, (int(frame_img.width * 0.81), 4))
        body_full.alpha_composite(pwr_img, (frame_img.width - 44, pad_t + int(frame_img.height * 0.28)))
        body_full.alpha_composite(frame_img, (0, pad_t))

        shot = Image.open(raw_path).convert("RGBA").resize((2853, 2007), Image.LANCZOS)
        shot.putalpha(mask_img.getchannel("A"))
        body_full.alpha_composite(shot, (55, pad_t + 55))

        y = int(h * (0.040 if shows_logo else 0.050))
        if shows_logo and ICON.exists():
            icon_size = int(h * 0.068)
            icon = Image.open(ICON).convert("RGBA").resize((icon_size, icon_size), Image.LANCZOS)
            icon.putalpha(rounded_mask(icon.size, int(icon_size * 0.2237)))
            word = font(int(h * 0.042), "Bold", locale="en-US")
            gap = int(h * 0.016)
            word_w = draw.textlength("GetGrip", font=word)
            x0 = int((w - icon_size - gap - word_w) / 2)
            canvas.alpha_composite(icon, (x0, y))
            draw.text(
                (x0 + icon_size + gap, y + icon_size / 2), "GetGrip", font=word,
                fill=(255, 255, 255), anchor="lm")
            y += icon_size + int(h * 0.022)

        hl_scale = 0.036 if locale.startswith("ja") else 0.041
        headline = font(int(w * hl_scale), "Bold", locale=locale)
        for line in wrap(draw, copy["headline"], headline, w * 0.88, locale=locale):
            draw.text((w / 2, y), line, font=headline, fill=(255, 255, 255), anchor="ma")
            y += int(headline.size * (1.18 if locale.startswith("ja") else 1.10))

        y += int(h * 0.008)
        sh_scale = 0.019 if locale.startswith("ja") else 0.022
        subhead = font(int(w * sh_scale), "Regular", locale=locale)
        for line in wrap(draw, copy["subhead"], subhead, w * 0.84, locale=locale):
            draw.text((w / 2, y), line, font=subhead, fill=(255, 255, 255, 214), anchor="ma")
            y += int(subhead.size * (1.26 if locale.startswith("ja") else 1.20))

        # Fit the entire unfolded iPhone Duo cleanly inside the canvas with balanced
        # margins so both top & bottom hinge seams and all 4 rounded corners show.
        top_gap = int(h * 0.032)
        bottom_margin = int(h * 0.038)
        avail_h = h - (y + top_gap) - bottom_margin
        max_w = int(w * 0.72)
        scale = min(max_w / body_full.width, avail_h / body_full.height)
        body_scaled = body_full.resize((int(body_full.width * scale), int(body_full.height * scale)), Image.LANCZOS)
        # Center vertically inside the remaining band below the copy
        top = y + top_gap + max(0, (avail_h - body_scaled.height) // 2)
        left = int((w - frame_img.width * scale) / 2)

    shadow_alpha = body_scaled.getchannel("A")
    shadow_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    black_sil = Image.new("RGBA", body_scaled.size, (5, 14, 34, 150))
    black_sil.putalpha(shadow_alpha.point(lambda a: int(a * 0.52)))
    shadow_layer.alpha_composite(black_sil, (left, top + int(h * 0.016)))
    canvas.alpha_composite(shadow_layer.filter(ImageFilter.GaussianBlur(int(w * 0.022))))

    canvas.alpha_composite(body_scaled, (left, top))
    return canvas.convert("RGB")


def frame(device, raw_path, copy, shows_logo, locale="en-US"):
    if device.startswith("duo-"):
        return frame_duo(device, raw_path, copy, shows_logo, locale=locale)

    w, h = CANVAS[device]
    spec = DEVICE[device]
    canvas = gradient((w, h)).convert("RGBA")
    canvas.alpha_composite(ridges((w, h)))
    draw = ImageDraw.Draw(canvas)

    y = int(h * 0.055)

    if shows_logo and ICON.exists():
        icon_size = int(w * 0.115)
        icon = Image.open(ICON).convert("RGBA").resize((icon_size, icon_size), Image.LANCZOS)
        icon.putalpha(rounded_mask(icon.size, int(icon_size * 0.2237)))
        word = font(int(w * 0.050), "Bold", locale="en-US")
        word_width = draw.textlength("GetGrip", font=word)
        gap = int(w * 0.025)
        x = int((w - icon_size - gap - word_width) / 2)
        canvas.alpha_composite(icon, (x, y))
        draw.text(
            (x + icon_size + gap, y + icon_size / 2), "GetGrip", font=word,
            fill=(255, 255, 255), anchor="lm")
        y += icon_size + int(h * 0.028)

    headline_scale = (0.068 if locale.startswith("ja") else 0.074) if device == "iphone" else (0.052 if locale.startswith("ja") else 0.058)
    headline = font(int(w * headline_scale), "Bold", locale=locale)
    for line in wrap(draw, copy["headline"], headline, w * 0.86, locale=locale):
        draw.text((w / 2, y), line, font=headline, fill=(255, 255, 255), anchor="ma")
        y += int(headline.size * (1.22 if locale.startswith("ja") else 1.12))

    y += int(h * 0.010)
    subhead_scale = (0.036 if locale.startswith("ja") else 0.040) if device == "iphone" else (0.027 if locale.startswith("ja") else 0.030)
    subhead = font(int(w * subhead_scale), "Regular", locale=locale)
    for line in wrap(draw, copy["subhead"], subhead, w * 0.82, locale=locale):
        draw.text((w / 2, y), line, font=subhead, fill=(255, 255, 255, 214), anchor="ma")
        y += int(subhead.size * (1.32 if locale.startswith("ja") else 1.25))

    # Device: screen in a dark bezel, standing on a soft shadow, running off
    # the bottom of the slide.
    shot = Image.open(raw_path).convert("RGBA")
    screen_w = int(w * spec["width"])
    screen_h = int(shot.height * screen_w / shot.width)
    shot = shot.resize((screen_w, screen_h), Image.LANCZOS)
    radius = int(screen_w * spec["radius"])
    shot.putalpha(rounded_mask(shot.size, radius))

    bezel = int(w * spec["bezel"])
    body_size = (screen_w + 2 * bezel, screen_h + 2 * bezel)
    top = y + int(h * 0.035)
    left = (w - body_size[0]) // 2

    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (left, top + int(h * 0.012), left + body_size[0], top + body_size[1]),
        radius=radius + bezel, fill=(0, 0, 0, 110))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(int(w * 0.03))))

    body = Image.new("RGBA", body_size, (0, 0, 0, 0))
    ImageDraw.Draw(body).rounded_rectangle(
        (0, 0, body_size[0] - 1, body_size[1] - 1), radius=radius + bezel, fill=(16, 17, 21, 255))
    ImageDraw.Draw(body).rounded_rectangle(
        (1, 1, body_size[0] - 2, body_size[1] - 2), radius=radius + bezel,
        outline=(92, 96, 104, 255), width=max(2, bezel // 6))
    body.alpha_composite(shot, (bezel, bezel))
    canvas.alpha_composite(body, (left, top))

    return canvas.convert("RGB")


def frame_duo_all(devices, slides):
    slides_by_scene = {s["scene"]: s for s in slides}
    locales = set()
    for d in devices:
        if (RAW / d).exists():
            locales.update(p.name for p in (RAW / d).iterdir() if p.is_dir())

    for locale in sorted(locales):
        out_dir = OUT_DUO / locale
        out_dir.mkdir(parents=True, exist_ok=True)
        for stale in out_dir.glob("*.png"):
            stale.unlink()
        for slot, (device, scene) in enumerate(DUO_PLAN, start=1):
            if device not in devices:
                continue
            slide = slides_by_scene[scene]
            copy = slide.get(locale) or slide["en-US"]
            raw = RAW / device / locale / f"{scene}.png"
            if not raw.exists():
                continue
            image = frame(device, raw, copy, slide.get("showsLogo", False), locale=locale)
            target = out_dir / f"{slot:02d}_{device}_{scene}.png"
            image.save(target, optimize=True)
            print(f"{target.relative_to(ROOT)}  {image.size[0]}x{image.size[1]}", flush=True)


def main():
    raw_args = sys.argv[1:] or ["iphone", "ipad"]
    devices = []
    for a in raw_args:
        if a == "duo":
            devices += ["duo-unfolded", "duo-folded"]
        else:
            devices.append(a)
    slides = json.loads(CAPTIONS.read_text())["slides"]

    standard = [d for d in devices if not d.startswith("duo-")]
    duo = [d for d in devices if d.startswith("duo-")]

    for device in standard:
        for locale_dir in sorted((RAW / device).glob("*")):
            if not locale_dir.is_dir():
                continue
            locale = locale_dir.name
            out_dir = OUT / locale
            out_dir.mkdir(parents=True, exist_ok=True)
            for index, slide in enumerate(slides, start=1):
                raw = locale_dir / f"{slide['scene']}.png"
                copy = slide.get(locale) or slide["en-US"]
                if not raw.exists():
                    continue
                image = frame(device, raw, copy, slide.get("showsLogo", False), locale=locale)
                target = out_dir / f"{index:02d}_{device}_{slide['scene']}.png"
                image.save(target, optimize=True)
                print(f"{target.relative_to(ROOT)}  {image.size[0]}x{image.size[1]}", flush=True)

    if duo:
        frame_duo_all(duo, slides)


if __name__ == "__main__":
    main()
