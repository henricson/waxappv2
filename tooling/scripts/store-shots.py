#!/usr/bin/env python3
"""Capture raw App Store screenshots from a booted simulator.

    tooling/scripts/store-shots.py <simulator-udid> <iphone|ipad|duo-unfolded|duo-folded> [--scenes=s1,s2] [locale ...]

For every slide in tooling/Marketing/captions/captions.json and every store
locale, launches GetGrip in demo mode with the slide's launch arguments and
the locale's language, then saves the screen to

    tooling/Marketing/raw/<device>/<locale>/<scene>.png

For iPhone Duo, set the simulator hinge pose first (180° for `duo-unfolded`,
0° for `duo-folded`). Build the app and install it on the simulator first
(a stale install silently ignores newer demo switches). Frame the results
with tooling/scripts/frame-screenshots.py.
"""

import json
import pathlib
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
CAPTIONS = ROOT / "tooling/Marketing/captions/captions.json"
RAW = ROOT / "tooling/Marketing/raw"
BUNDLE_ID = "com.squarewave.waxappv2"

# App Store locale → (app language, locale with region). The region also
# picks the default wax kit, so Norwegian and Italian shots include Rode.
LOCALES = {
    "en-US": ("en", "en_US"),
    "no": ("nb", "nb_NO"),
    "sv": ("sv", "sv_SE"),
    "fi": ("fi", "fi_FI"),
    "de-DE": ("de", "de_DE"),
    "fr-FR": ("fr", "fr_FR"),
    "fr-CA": ("fr", "fr_CA"),
    "it": ("it", "it_IT"),
    "cs": ("cs", "cs_CZ"),
    "pl": ("pl", "pl_PL"),
    "sk": ("sk", "sk_SK"),
    "ru": ("ru", "ru_RU"),
    "ja": ("ja", "ja_JP"),
}

# iPhone Duo shares a single App Store slot across unfolded and folded displays.
# Each scene is assigned to one pose so there are zero duplicate screens (3 unfolded + 2 folded).
DUO_SCENES_BY_DEVICE = {
    "duo-unfolded": {"01-grip", "03-klister", "06-map"},
    "duo-folded": {"02-glide", "05-library"},
}
DISPLAY_FOR_DEVICE = {
    "duo-folded": "primary",
    "duo-unfolded": "primary-1",
}

SETTLE_SECONDS = 5.5
MAP_SETTLE_SECONDS = 8.0


def simctl(*args, check=True):
    return subprocess.run(["xcrun", "simctl", *args], check=check, capture_output=True, text=True)


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    udid, device = sys.argv[1], sys.argv[2]
    rest = sys.argv[3:]
    scene_filter = None
    locales = []
    for arg in rest:
        if arg.startswith("--scenes="):
            scene_filter = set(arg.split("=", 1)[1].split(","))
        else:
            locales.append(arg)
    locales = locales or list(LOCALES)
    data = json.loads(CAPTIONS.read_text())
    slides = data["slides"]
    if device in DUO_SCENES_BY_DEVICE:
        allowed = DUO_SCENES_BY_DEVICE[device]
        slides = [s for s in slides if s["scene"] in allowed]
    if scene_filter is not None:
        slides = [s for s in slides if s["scene"] in scene_filter]
    places = data.get("places", {})
    display = DISPLAY_FOR_DEVICE.get(device)

    simctl(
        "status_bar", udid, "override", "--time", "9:41", "--batteryState", "charged",
        "--batteryLevel", "100", "--wifiBars", "3", "--cellularBars", "4", check=False)

    for locale in locales:
        language, region_locale = LOCALES[locale]
        out_dir = RAW / device / locale
        out_dir.mkdir(parents=True, exist_ok=True)

        for slide in slides:
            args = ["-GGDemoMode", "YES"]
            launch = dict(slide.get("launch", {}))
            if "GGDemoPlace" in launch and locale in places:
                launch["GGDemoPlace"] = places[locale]
            for key, value in launch.items():
                # A value starting with "-" would be read as the next flag;
                # the app trims the leading space back off.
                args += [f"-{key}", f" {value}" if value.startswith("-") else value]
            args += ["-AppleLanguages", f"({language})", "-AppleLocale", region_locale]

            simctl("terminate", udid, BUNDLE_ID, check=False)
            simctl("launch", udid, BUNDLE_ID, *args)
            wait_s = MAP_SETTLE_SECONDS if slide["scene"] == "06-map" else SETTLE_SECONDS
            time.sleep(wait_s)

            target = out_dir / f"{slide['scene']}.png"
            io_args = ["io", udid, "screenshot"]
            if display:
                io_args.append(f"--display={display}")
            io_args.append(str(target))
            simctl(*io_args)
            print(f"{device} {locale} {slide['scene']} → {target.relative_to(ROOT)}", flush=True)

    simctl("terminate", udid, BUNDLE_ID, check=False)


if __name__ == "__main__":
    main()
