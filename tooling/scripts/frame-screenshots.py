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
from concurrent.futures import ProcessPoolExecutor

from PIL import Image, ImageDraw, ImageFilter, ImageFont

from winter_scene import landscape

ROOT = pathlib.Path(__file__).resolve().parents[2]
CAPTIONS = ROOT / "tooling/Marketing/captions/captions.json"
RAW = ROOT / "tooling/Marketing/raw"
OUT = ROOT / "tooling/fastlane/screenshots"
OUT_DUO = ROOT / "tooling/fastlane/screenshots-duo"
ICON = ROOT / "tooling/Marketing/header/app-icon.png"
CHROME_CACHE = pathlib.Path("/tmp/getgrip-device-chrome-v2")
FONT = "/System/Library/Fonts/SFNS.ttf"
CAPTION_FONT = "/System/Library/Fonts/Avenir Next.ttc"  # the typeface of iLende's store page
CAPTION_FACE = {"title": "Bold", "text": "Medium"}
JA_FONT_BOLD = "/System/Library/Fonts/ヒラギノ角ゴシック W7.ttc"
JA_FONT_SEMIBOLD = "/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc"
JA_FONT_REGULAR = "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc"

# App Store canvas per device class: 6.9" iPhone, 13" iPad, and iPhone Duo
# (folded 5.4" outer portrait + unfolded 7.6" inner landscape).
CANVAS = {
    "iphone": (1320, 2868),
    "ipad": (2064, 2752),
    "duo-folded": (1398, 2034),
    "duo-unfolded": (2853, 2007),
}

# 5 unique scenes for iPhone Duo (3 unfolded + 2 folded, zero duplicate screens),
# alternating poses so the product page showcases both displays without repeats.
DUO_PLAN = [
    ("duo-unfolded", "01-grip"),
    ("duo-folded", "04-klister"),
    ("duo-unfolded", "05-glide"),
    ("duo-folded", "06-library"),
    ("duo-unfolded", "07-map"),
]

# iPhone and iPad slides lie on one long winter landscape seen from above (see
# winter_scene.py): a trail winds from slide to slide between the spruces, passing
# under the devices, with open snow behind the words.
SNOW_CACHE = RAW / "scene"
DEVICE_WIDTH = {"iphone": 0.74, "ipad": 0.735}
DEVICE_TOP = {"iphone": 0.2305, "ipad": 0.181}  # leaves the same margin below as at the sides
TITLE_SIZE = {"iphone": 0.072, "ipad": 0.047}
TEXT_SIZE = {"iphone": 0.039, "ipad": 0.0255}
TEXT_WIDTH = {"iphone": 0.80, "ipad": 0.90}
TEXT_LINES = {"iphone": 2, "ipad": 1}  # room set aside, so titles sit at the same height on every slide
SCENE_SCALE = {"iphone": 70, "ipad": 100}  # pixels per metre
SCENE_WORDS = {"iphone": (0.085, 0.045, 0.915, 0.235), "ipad": (0.060, 0.028, 0.940, 0.185)}  # kept open
# One trail, in slides across and shares of the height down. It meets each edge between slides once.
SCENE_TRAIL = [
    (-0.40, 0.830), (0.00, 0.895), (0.32, 0.945), (0.75, 0.950), (1.25, 0.946), (1.60, 0.905), (1.88, 0.800),
    (2.12, 0.690), (2.45, 0.615), (2.95, 0.590), (3.40, 0.605), (3.80, 0.670), (4.08, 0.780), (4.38, 0.900),
    (4.75, 0.946), (5.30, 0.950), (5.75, 0.940), (6.40, 0.900)]
# Skiers: near which point, in which track (1 heads right, -1 comes back) and in which outfit.
SCENE_SKIERS = [
    ((0.50, 0.95), 1, 0), ((0.76, 0.95), 1, 1), ((1.36, 0.94), 1, 3), ((1.93, 0.78), -1, 2),
    ((3.93, 0.71), 1, 2), ((4.80, 0.946), 1, 1), ((5.42, 0.95), 1, 3)]

INK = (16, 32, 62)
INK_SOFT = (66, 82, 110)
TOP = (14, 38, 78)
BOTTOM = (44, 104, 189)
CJK_NO_START = set("、。・！？：；）」』】ー〜…,.!?:;")

_ASSET_CACHE = {}


def ensure_chrome_assets():
    """Render official Apple DeviceKit vector PDFs for iPhone, iPad, and iPhone Duo into cached PNGs."""
    expected = [
        "iphone_frame.png", "iphone_mask.png", "iphone_action.png", "iphone_vol.png", "iphone_power.png",
        "ipad_frame.png", "ipad_mask.png", "ipad_vol.png", "ipad_power.png",
        "folded_frame.png", "folded_mask.png", "folded_vol.png", "folded_power.png",
        "unfolded_frame.png", "unfolded_mask.png", "unfolded_vol.png", "unfolded_power.png",
    ]
    if all((CHROME_CACHE / f).exists() for f in expected):
        return CHROME_CACHE

    CHROME_CACHE.mkdir(parents=True, exist_ok=True)
    swift_code = f"""
import Foundation
import CoreGraphics
import PDFKit
import ImageIO
import UniformTypeIdentifiers

func drawPDF(_ path: String, in ctx: CGContext, rect: CGRect, rotateCW90: Bool = false) {{
    guard let doc = PDFDocument(url: URL(fileURLWithPath: path)), let page = doc.page(at: 0) else {{
        fputs("Failed to load \\(path)\\n", stderr)
        exit(1)
    }}
    let media = page.bounds(for: .mediaBox)
    ctx.saveGState()
    if rotateCW90 {{
        ctx.translateBy(x: rect.origin.x, y: rect.origin.y + rect.height)
        ctx.rotate(by: -.pi / 2.0)
        ctx.scaleBy(x: rect.height / media.width, y: rect.width / media.height)
    }} else {{
        ctx.translateBy(x: rect.origin.x, y: rect.origin.y)
        ctx.scaleBy(x: rect.width / media.width, y: rect.height / media.height)
    }}
    page.draw(with: .mediaBox, to: ctx)
    ctx.restoreGState()
}}

func savePNG(_ img: CGImage, to path: String) {{
    let url = URL(fileURLWithPath: path)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {{ return }}
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}}

func makeContext(width: Int, height: Int) -> CGContext {{
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    return ctx
}}

func renderSingle(_ path: String, width: Int, height: Int, rotateCW90: Bool = false, to outPath: String) {{
    let ctx = makeContext(width: width, height: height)
    drawPDF(path, in: ctx, rect: CGRect(x: 0, y: 0, width: width, height: height), rotateCW90: rotateCW90)
    savePNG(ctx.makeImage()!, to: outPath)
}}

func render9Slice(dir: String, files: [String: String], screenW: CGFloat, screenH: CGFloat, bezel: CGFloat, corner: CGFloat, to outPath: String) {{
    let w = Int(screenW + 2 * bezel)
    let h = Int(screenH + 2 * bezel)
    let ctx = makeContext(width: w, height: h)
    let fw = CGFloat(w), fh = CGFloat(h)
    let midW = fw - 2 * corner
    let midH = fh - 2 * corner

    drawPDF(dir + "/" + files["bl"]!, in: ctx, rect: CGRect(x: 0, y: 0, width: corner, height: corner))
    drawPDF(dir + "/" + files["b"]!,  in: ctx, rect: CGRect(x: corner, y: 0, width: midW, height: corner))
    drawPDF(dir + "/" + files["br"]!, in: ctx, rect: CGRect(x: fw - corner, y: 0, width: corner, height: corner))

    drawPDF(dir + "/" + files["l"]!,  in: ctx, rect: CGRect(x: 0, y: corner, width: corner, height: midH))
    drawPDF(dir + "/" + files["r"]!,  in: ctx, rect: CGRect(x: fw - corner, y: corner, width: corner, height: midH))

    drawPDF(dir + "/" + files["tl"]!, in: ctx, rect: CGRect(x: 0, y: fh - corner, width: corner, height: corner))
    drawPDF(dir + "/" + files["t"]!,  in: ctx, rect: CGRect(x: corner, y: fh - corner, width: midW, height: corner))
    drawPDF(dir + "/" + files["tr"]!, in: ctx, rect: CGRect(x: fw - corner, y: fh - corner, width: corner, height: corner))

    savePNG(ctx.makeImage()!, to: outPath)
}}

let outDir = "{CHROME_CACHE}"

// 1. iPhone 6.9" Pro Max (phone12.devicechrome, @3x: screen 1320x2868, bezel=54, corner=330)
let p12 = "/Library/Developer/DeviceKit/Chrome/phone12.devicechrome/Contents/Resources"
render9Slice(
    dir: p12,
    files: ["tl":"Phone TL.pdf","t":"Phone Top.pdf","tr":"Phone TR.pdf","l":"Phone Left.pdf","r":"Phone Right.pdf","bl":"Phone BL.pdf","b":"Phone Base.pdf","br":"Phone BR.pdf"],
    screenW: 1320, screenH: 2868, bezel: 54, corner: 330,
    to: "\\(outDir)/iphone_frame.png"
)
renderSingle("/Library/Developer/DeviceKit/FramebufferMasks/EB31C0E2-52E0-430E-B4DA-4242D2881AFF.pdf", width: 1320, height: 2868, to: "\\(outDir)/iphone_mask.png")
renderSingle(p12 + "/Mute BTN.pdf", width: 48, height: 102, to: "\\(outDir)/iphone_action.png")
renderSingle(p12 + "/Vol BTN.pdf", width: 48, height: 192, to: "\\(outDir)/iphone_vol.png")
renderSingle(p12 + "/X_Power BTN.pdf", width: 48, height: 303, to: "\\(outDir)/iphone_power.png")

// 2. iPad Pro 13-inch (tablet5.devicechrome, @2x: screen 2064x2752, bezel=92, corner=192)
let t5 = "/Library/Developer/DeviceKit/Chrome/tablet5.devicechrome/Contents/Resources"
render9Slice(
    dir: t5,
    files: ["tl":"iPadTL.pdf","t":"iPadTop.pdf","tr":"iPadTR.pdf","l":"iPadLeft.pdf","r":"iPadRight.pdf","bl":"iPadBL.pdf","b":"iPadBase.pdf","br":"iPadBR.pdf"],
    screenW: 2064, screenH: 2752, bezel: 92, corner: 192,
    to: "\\(outDir)/ipad_frame.png"
)
renderSingle("/Library/Developer/DeviceKit/FramebufferMasks/75FF89F9-07DA-41E1-B66E-9AC4AF726865.pdf", width: 2064, height: 2752, to: "\\(outDir)/ipad_mask.png")
renderSingle(t5 + "/VolBTN.pdf", width: 32, height: 104, to: "\\(outDir)/ipad_vol.png")
renderSingle(t5 + "/iPadPowerBTN.pdf", width: 126, height: 32, to: "\\(outDir)/ipad_power.png")

// 3. iPhone Duo folded & unfolded (phone15 + phone14)
let duoJobs: [(String, String, Int, Int, Bool)] = [
    ("/Library/Developer/DeviceKit/Chrome/phone15.devicechrome/Contents/Resources/PhoneComposite.pdf", "folded_frame.png", 1542, 2118, false),
    ("/Library/Developer/DeviceKit/FramebufferMasks/1C896A2B-F0D7-405C-8D0F-66E4B80AD044.pdf", "folded_mask.png", 1398, 2034, false),
    ("/Library/Developer/DeviceKit/Chrome/phone15.devicechrome/Contents/Resources/Vol BTN.pdf", "folded_vol.png", 198, 48, false),
    ("/Library/Developer/DeviceKit/Chrome/phone15.devicechrome/Contents/Resources/X_Power BTN.pdf", "folded_power.png", 48, 339, false),
    ("/Library/Developer/DeviceKit/Chrome/phone14.devicechrome/Contents/Resources/PhoneComposite.pdf", "unfolded_frame.png", 2962, 2116, true),
    ("/Library/Developer/DeviceKit/FramebufferMasks/BF0DC480-5EE2-4EC1-B02B-C75E94759832.pdf", "unfolded_mask.png", 2853, 2007, true),
    ("/Library/Developer/DeviceKit/Chrome/phone14.devicechrome/Contents/Resources/Vol BTN.pdf", "unfolded_vol.png", 202, 51, false),
    ("/Library/Developer/DeviceKit/Chrome/phone14.devicechrome/Contents/Resources/X Power BTN.pdf", "unfolded_power.png", 51, 343, false),
]
for (src, dst, w, h, rot) in duoJobs {{
    renderSingle(src, width: w, height: h, rotateCW90: rot, to: "\\(outDir)/\\(dst)")
}}
"""
    subprocess.run(["swift", "-e", swift_code], check=True)
    return CHROME_CACHE


def chrome_asset(name):
    if name not in _ASSET_CACHE:
        cache = ensure_chrome_assets()
        _ASSET_CACHE[name] = Image.open(cache / name).convert("RGBA")
    return _ASSET_CACHE[name]


def font(size, weight, locale="en-US"):
    if locale.startswith("ja") and weight == "Semibold":
        return ImageFont.truetype(JA_FONT_SEMIBOLD, size)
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


def draw_dynamic_island(layer, screen_x, screen_y, screen_w=1320):
    """Draw the hardware Dynamic Island pill with recessed front camera lens."""
    draw = ImageDraw.Draw(layer)
    iw, ih = 372, 111
    x0 = screen_x + (screen_w - iw) // 2
    y0 = screen_y + 42
    draw.rounded_rectangle((x0, y0, x0 + iw, y0 + ih), radius=ih // 2, fill=(8, 9, 12, 255))
    # Subtle dark sapphire front camera lens on the right side of the pill
    cx = x0 + iw - 66
    cy = y0 + ih // 2
    draw.ellipse((cx - 22, cy - 22, cx + 22, cy + 22), fill=(18, 22, 32, 255))
    draw.ellipse((cx - 12, cy - 12, cx + 12, cy + 12), fill=(26, 36, 56, 255))
    draw.ellipse((cx - 5, cy - 7, cx + 1, cy - 1), fill=(72, 98, 146, 170))


def composite_shadow_and_device(canvas, body_scaled, left, top, blur_frac=0.022):
    w, h = canvas.size
    shadow_alpha = body_scaled.getchannel("A")
    shadow_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    black_sil = Image.new("RGBA", body_scaled.size, (5, 14, 34, 150))
    black_sil.putalpha(shadow_alpha.point(lambda a: int(a * 0.52)))
    shadow_layer.alpha_composite(black_sil, (left, top + int(h * 0.015)))
    canvas.alpha_composite(shadow_layer.filter(ImageFilter.GaussianBlur(int(w * blur_frac))))
    canvas.alpha_composite(body_scaled, (left, top))


def frame_duo(device, raw_path, copy, shows_logo, locale="en-US"):
    """Composite an iPhone Duo screenshot using Apple's real vector device frames."""
    w, h = CANVAS[device]
    canvas = gradient((w, h)).convert("RGBA")
    canvas.alpha_composite(ridges((w, h)))
    draw = ImageDraw.Draw(canvas)

    if device == "duo-folded":
        frame_img = chrome_asset("folded_frame.png")
        mask_img = chrome_asset("folded_mask.png")
        vol_img = chrome_asset("folded_vol.png")
        pwr_img = chrome_asset("folded_power.png")

        # Screen inside phone15 PhoneComposite (1542x2118): left=78, top=42, screen=1398x2034
        pad_t, pad_r = 10, 10
        body_full = Image.new("RGBA", (frame_img.width + pad_r, frame_img.height + pad_t), (0, 0, 0, 0))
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

        top_gap = int(h * 0.026)
        bottom_margin = int(h * 0.036)
        avail_h = h - (y + top_gap) - bottom_margin
        max_w = int(w * 0.77)
        scale = min(max_w / body_full.width, avail_h / body_full.height)
        body_scaled = body_full.resize((int(body_full.width * scale), int(body_full.height * scale)), Image.LANCZOS)
        top = y + top_gap + max(0, (avail_h - body_scaled.height) // 2)
        left = int((w - frame_img.width * scale) / 2)
    else:
        frame_img = chrome_asset("unfolded_frame.png")
        mask_img = chrome_asset("unfolded_mask.png")
        vol_img = chrome_asset("unfolded_vol.png")
        pwr_img = chrome_asset("unfolded_power.png")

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

        top_gap = int(h * 0.032)
        bottom_margin = int(h * 0.038)
        avail_h = h - (y + top_gap) - bottom_margin
        max_w = int(w * 0.72)
        scale = min(max_w / body_full.width, avail_h / body_full.height)
        body_scaled = body_full.resize((int(body_full.width * scale), int(body_full.height * scale)), Image.LANCZOS)
        top = y + top_gap + max(0, (avail_h - body_scaled.height) // 2)
        left = int((w - frame_img.width * scale) / 2)

    composite_shadow_and_device(canvas, body_scaled, left, top)
    return canvas.convert("RGB")


def scene_slide(device, slot):
    return SNOW_CACHE / f"winter-{device}-{slot}.png"


def render_scene(device, count, samples=128):
    """The landscape behind a device's slides, cut into one picture per slide."""
    w, h = CANVAS[device]
    size = (w * count, h)
    at = lambda points: [(x * w, y * h) for x, y in points]
    x0, y0, x1, y1 = SCENE_WORDS[device]
    # What the device covers needs no light; stay well inside its round corners and shadow.
    wide, top = w * DEVICE_WIDTH[device], h * DEVICE_TOP[device]
    inset = 0.09 * wide
    hidden = ((w - wide) / 2 + inset, top + inset, (w + wide) / 2 - inset, h - (w - wide) / 2 - inset)
    slides = landscape(
        SNOW_CACHE / "trace", size, SCENE_SCALE[device], [at(SCENE_TRAIL)],
        clear=[((i + x0) * w, y0 * h, (i + x1) * w, y1 * h) for i in range(count)],
        people=[((x * w, y * h), side, who) for (x, y), side, who in SCENE_SKIERS if x < count],
        hares=[],
        views={str(i + 1): (i * w, 0, w, h) for i in range(count)}, samples=samples, hidden=hidden)
    for slot, picture in slides.items():
        Image.fromarray(picture).save(scene_slide(device, slot), compress_level=3)


def caption_font(size, role, locale):
    """Avenir Next, bold for titles and medium for the small text; Hiragino for Japanese."""
    if locale.startswith("ja"):
        return ImageFont.truetype(JA_FONT_SEMIBOLD if role == "title" else JA_FONT_REGULAR, size)
    for index in range(12):
        face = ImageFont.truetype(CAPTION_FONT, size, index=index)
        if face.getname()[1] == CAPTION_FACE[role]:
            return face
    raise SystemExit(f"Avenir Next has no {CAPTION_FACE[role]} face")


def headline_size(device, headlines, locale):
    """The largest size, up to the standard one, at which all of a language's headlines fit."""
    w = CANVAS[device][0]
    draw = ImageDraw.Draw(Image.new("L", (1, 1)))
    lines = [line for headline in headlines for line in headline.split("\n")]
    size = int(w * TITLE_SIZE[device])
    while max(draw.textlength(t, font=caption_font(size, "title", locale)) for t in lines) > w * 0.86:
        size -= 1
    return size


def draw_caption(canvas, copy, size, device, bottom, locale):
    """A two-line title with a small line or two of plain facts under it, centred above `bottom`."""
    w, _ = canvas.size
    draw = ImageDraw.Draw(canvas)
    title, text = copy["headline"].split("\n"), copy["subhead"]
    title_font = caption_font(size, "title", locale)
    text_size = int(w * TEXT_SIZE[device])
    text_font = caption_font(text_size, "text", locale)
    # A line break in the copy is where two lines should split; one-line devices ignore it.
    lines = text.split("\n") if TEXT_LINES[device] == 2 else [text.replace("\n", "" if locale == "ja" else " ")]
    if len(lines) == 1:
        lines = wrap(draw, lines[0], text_font, w * TEXT_WIDTH[device], locale=locale)

    title_leading, text_leading = int(size * 1.20), int(text_size * 1.36)
    cap, gap = int(size * 0.71), int(size * 1.10)
    height = cap + title_leading * (len(title) - 1) + gap + text_leading * (TEXT_LINES[device] - 1)
    y = int((bottom - height) * 0.54) + cap
    for line in title:
        draw.text((w / 2, y), line, font=title_font, fill=INK, anchor="ms")
        y += title_leading
    y += gap - title_leading
    for line in lines:
        draw.text((w / 2, y), line, font=text_font, fill=INK_SOFT, anchor="ms")
        y += text_leading


def frame(device, raw_path, copy, slot, shows_logo, locale="en-US", size=None):
    """Composite an iPhone 6.9" or iPad Pro 13" screenshot using Apple's real DeviceKit chrome."""
    if device.startswith("duo-"):
        return frame_duo(device, raw_path, copy, shows_logo, locale=locale)

    w, h = CANVAS[device]
    canvas = Image.open(scene_slide(device, slot)).convert("RGBA")
    device_top = int(h * DEVICE_TOP[device])
    draw_caption(canvas, copy, size, device, device_top, locale)

    if device == "iphone":
        frame_img = chrome_asset("iphone_frame.png")
        mask_img = chrome_asset("iphone_mask.png")
        action_img = chrome_asset("iphone_action.png")
        vol_img = chrome_asset("iphone_vol.png")
        pwr_img = chrome_asset("iphone_power.png")

        # phone12 @3x: frame 1428x2976, bezel 54px, screen 1320x2868
        pad_l, pad_r = 12, 12
        body_full = Image.new("RGBA", (frame_img.width + pad_l + pad_r, frame_img.height), (0, 0, 0, 0))
        # Left edge: Action button, Volume Up, Volume Down (flush protruding ~10px past titanium frame)
        body_full.alpha_composite(action_img, (2, 540))
        body_full.alpha_composite(vol_img, (2, 804))
        body_full.alpha_composite(vol_img, (2, 1062))
        # Right edge: Side Power button
        body_full.alpha_composite(pwr_img, (pad_l + frame_img.width - 38, 879))
        body_full.alpha_composite(frame_img, (pad_l, 0))

        shot = Image.open(raw_path).convert("RGBA").resize((1320, 2868), Image.LANCZOS)
        shot.putalpha(mask_img.getchannel("A"))
        body_full.alpha_composite(shot, (pad_l + 54, 54))
        draw_dynamic_island(body_full, pad_l + 54, 54, screen_w=1320)
    else:
        frame_img = chrome_asset("ipad_frame.png")
        mask_img = chrome_asset("ipad_mask.png")
        vol_img = chrome_asset("ipad_vol.png")
        pwr_img = chrome_asset("ipad_power.png")

        # tablet5 @2x: frame 2248x2936, bezel 92px, screen 2064x2752
        pad_t, pad_r = 12, 12
        body_full = Image.new("RGBA", (frame_img.width + pad_r, frame_img.height + pad_t), (0, 0, 0, 0))
        # Top edge: Sleep/Wake button near top-right; Right edge: Volume Up & Down
        body_full.alpha_composite(pwr_img, (frame_img.width - 148 - pwr_img.width, 2))
        body_full.alpha_composite(vol_img, (frame_img.width - 22, pad_t + 200))
        body_full.alpha_composite(vol_img, (frame_img.width - 22, pad_t + 326))
        body_full.alpha_composite(frame_img, (0, pad_t))

        shot = Image.open(raw_path).convert("RGBA").resize((2064, 2752), Image.LANCZOS)
        shot.putalpha(mask_img.getchannel("A"))
        body_full.alpha_composite(shot, (92, pad_t + 92))

    scale = w * DEVICE_WIDTH[device] / frame_img.width
    body_scaled = body_full.resize((int(body_full.width * scale), int(body_full.height * scale)), Image.LANCZOS)
    # Centre the device itself; its buttons stick out on one side only on iPad.
    left = int((w - w * DEVICE_WIDTH[device]) / 2 - (pad_l * scale if device == "iphone" else 0))
    composite_shadow_and_device(canvas, body_scaled, left, device_top, blur_frac=0.024)
    return canvas.convert("RGB")


def save_framed(job):
    device, raw, copy, slot, shows_logo, locale, size, target = job
    image = frame(device, raw, copy, slot, shows_logo, locale=locale, size=size)
    image.save(target, compress_level=6)
    return f"{target.relative_to(ROOT)}  {image.size[0]}x{image.size[1]}"


def plan(devices, slides):
    """One job per slide to write, after clearing the slides it replaces."""
    by_scene = {s["scene"]: s for s in slides}
    standard = [
        (OUT, d, [(d, s["scene"]) for s in slides]) for d in devices if not d.startswith("duo-")]
    duo_devices = [d for d in devices if d.startswith("duo-")]
    duo = [(OUT_DUO, "duo-*", DUO_PLAN)] if duo_devices else []

    jobs = []
    for out, name, sequence in standard + duo:
        locales = {
            p.name for d in {d for d, _ in sequence} if (RAW / d).exists()
            for p in (RAW / d).iterdir() if p.is_dir()}
        for locale in sorted(locales):
            out_dir = out / locale
            sizes = {
                d: headline_size(d, [(s.get(locale) or s["en-US"])["headline"] for s in slides], locale)
                for d in {d for d, _ in sequence} if not d.startswith("duo-")}
            slot_jobs = []
            for slot, (device, scene) in enumerate(sequence, start=1):
                raw = RAW / device / locale / f"{scene}.png"
                if device not in devices or not raw.exists():
                    continue
                slide = by_scene[scene]
                slot_jobs.append((
                    device, raw, slide.get(locale) or slide["en-US"], slot, slide.get("showsLogo", False),
                    locale, sizes.get(device), out_dir / f"{slot:02d}_{device}_{scene}.png"))
            if not slot_jobs:
                continue
            out_dir.mkdir(parents=True, exist_ok=True)
            for stale in out_dir.glob(f"[0-9][0-9]_{name}_*.png"):
                stale.unlink()
            jobs += slot_jobs
    return jobs


def main():
    devices = []
    for a in sys.argv[1:] or ["iphone", "ipad"]:
        devices += ["duo-unfolded", "duo-folded"] if a == "duo" else [a]
    slides = json.loads(CAPTIONS.read_text())["slides"]

    ensure_chrome_assets()
    SNOW_CACHE.mkdir(parents=True, exist_ok=True)
    for device in devices:
        if not device.startswith("duo-"):
            render_scene(device, len(slides))
    with ProcessPoolExecutor(max_workers=8) as pool:
        for line in pool.map(save_framed, plan(devices, slides)):
            print(line, flush=True)


if __name__ == "__main__":
    main()
