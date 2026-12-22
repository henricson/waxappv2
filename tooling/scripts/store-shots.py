#!/usr/bin/env python3
"""Capture raw App Store screenshots from a booted simulator.

    tooling/scripts/store-shots.py <simulator-udid> <iphone|ipad|duo-unfolded|duo-folded>
        [--app=path/to/waxappv2.app] [--scenes=s1,s2] [locale ...]

For every slide in tooling/Marketing/captions/captions.json and every store
locale, launches GetGrip in demo mode with the slide's launch arguments and
the locale's language, then saves the screen to

    tooling/Marketing/raw/<device>/<locale>/<scene>.png

On iPhone and iPad the simulator restarts in each language, and the
`02-widgets` slide shows GetGrip's widgets on the Home Screen, filled with
the same sample morning as the app. This rewrites the simulator's first Home
Screen page and its language, so use a simulator kept for screenshots.
`--app` is needed for that slide: reinstalling makes the widgets reload.

For iPhone Duo, set the simulator hinge pose first (180° for `duo-unfolded`,
0° for `duo-folded`). Build the app and install it on the simulator first
(a stale install silently ignores newer demo switches). Frame the results
with tooling/scripts/frame-screenshots.py.
"""

import datetime
import json
import os
import pathlib
import plistlib
import subprocess
import sys
import time
import uuid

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
# Each scene is assigned to one pose so there are zero duplicate screens (3 unfolded + 3 folded).
DUO_SCENES_BY_DEVICE = {
    "duo-unfolded": {"01-grip", "05-glide", "07-map"},
    "duo-folded": {"03-prep", "04-klister", "06-library"},
}
DISPLAY_FOR_DEVICE = {
    "duo-folded": "primary",
    "duo-unfolded": "primary-1",
}

WIDGET_SCENE = "02-widgets"
# The hour the status bar claims; the app and its widgets must agree with it.
CLOCK = "9:41"
CLOCK_HOUR = 9

SETTLE_SECONDS = 5.5
# Screens that open over the main one, or load something once they have.
SLOW_SCENES = {"03-prep": 9.0, "06-library": 9.0, "07-map": 9.0}
# One widget reporting back doesn't mean its neighbours have redrawn.
WIDGET_SETTLE_SECONDS = 20.0


def simctl(*args, check=True):
    # Run the app in the time zone where it is nine o'clock right now, so
    # "Now" and the coming hours fit the 9:41 in the status bar.
    offset = (CLOCK_HOUR - datetime.datetime.now(datetime.timezone.utc).hour + 12) % 24 - 12
    env = {**os.environ, "SIMCTL_CHILD_TZ": f"Etc/GMT{-offset:+d}"}
    return subprocess.run(
        ["xcrun", "simctl", *args], check=check, capture_output=True, text=True, env=env)


def set_status_bar(udid):
    simctl(
        "status_bar", udid, "override", "--time", CLOCK, "--batteryState", "charged",
        "--batteryLevel", "100", "--wifiBars", "3", "--cellularBars", "4", check=False)


def launch_arguments(slide, locale, data):
    language, region_locale = LOCALES[locale]
    args = ["-GGDemoMode", "YES"]
    launch = dict(slide.get("launch", {}))
    launch["GGDemoPlace"] = data["places"].get(locale, launch.get("GGDemoPlace", "Holmenkollen, Oslo"))
    for key, value in launch.items():
        # A value starting with "-" would be read as the next flag;
        # the app trims the leading space back off.
        args += [f"-{key}", f" {value}" if value.startswith("-") else value]
    # Typed, since the app only takes coordinates that arrive as numbers.
    for key, value in zip(("GGDemoLatitude", "GGDemoLongitude"), data["coordinates"].get(locale, [])):
        args += [f"-{key}", f"<real>{value}</real>"]
    return args + ["-AppleLanguages", f"({language})", "-AppleLocale", region_locale]


# MARK: Widgets

def device_data(udid):
    return pathlib.Path.home() / f"Library/Developer/CoreSimulator/Devices/{udid}/data"


def rewrite_plist(path, change):
    plist = plistlib.loads(path.read_bytes())
    change(plist)
    path.write_bytes(plistlib.dumps(plist, fmt=plistlib.FMT_BINARY))


def widget(kind, size):
    return {
        "allowsExternalSuggestions": False, "allowsSuggestions": False,
        "bundleIdentifier": f"{BUNDLE_ID}.widget", "containerBundleIdentifier": BUNDLE_ID,
        "displayIdentifier": str(uuid.uuid4()).upper(), "elementType": "widget",
        "gridSize": size, "iconType": "custom",
        "uniqueIdentifier": str(uuid.uuid4()).upper(), "widgetIdentifier": kind,
    }


def home_page(device):
    if device == "iphone":
        return [widget("WaxWidget", "large"), widget("WaxHoursWidget", "medium")]
    return [
        widget("WaxWidget", "extraLarge"), widget("WaxHoursWidget", "medium"),
        widget("WaxWidget", "medium"),
        "com.apple.Maps", "com.apple.mobilecal", "com.apple.mobileslideshow", "com.apple.Health",
    ]


def shared_state_file(udid):
    group = "Containers/Shared/AppGroup/*/Library/Preferences/group.com.squarewave.waxappv2.plist"
    return next(device_data(udid).glob(group), None)


def restart_with_widgets(udid, device, app, locale, slide, data):
    """Restart in the locale's language with the sample morning in the widgets."""
    key = "shared.appState.v1"
    simctl("boot", udid, check=False)
    simctl("bootstatus", udid)

    # The app hands its widgets the sample weather, place and wax lines.
    arguments = launch_arguments(slide, locale, data)
    place = arguments[arguments.index("-GGDemoPlace") + 1]
    temperature = int(slide["launch"]["GGDemoTemperature"])
    simctl("terminate", udid, BUNDLE_ID, check=False)
    # Only what this launch shares counts; the last one may have been in
    # another language, with other wax lines.
    apple_epoch = 978307200
    launched = time.time() - apple_epoch
    simctl("launch", udid, BUNDLE_ID, *arguments)
    for _ in range(30):
        time.sleep(1)
        path = shared_state_file(udid)
        state = json.loads(plistlib.loads(path.read_bytes()).get(key, b"{}")) if path else {}
        last = state.get("lastConditions") or {}
        if last.get("date", 0) > launched and last["place"]["name"] == place \
                and last["temperatureC"] == temperature and state.get("lastOutlook"):
            break
    else:
        sys.exit(f"{device} {locale}: the app never shared its sample weather")
    simctl("terminate", udid, BUNDLE_ID, check=False)
    time.sleep(1)
    simctl("shutdown", udid)

    # A place that cannot exist has no live weather, so the widgets fall back
    # to what the app shared, starting at the hour in the status bar.
    start = time.time() // 3600 * 3600 - apple_epoch
    for hour, entry in enumerate(state["lastOutlook"]):
        entry["date"] = start + 3600 * hour
    last["date"] = time.time() - apple_epoch
    for spot in [state["lastPlace"], last["place"], *(e["place"] for e in state["lastOutlook"])]:
        spot["latitude"] = spot["longitude"] = 999.0
    rewrite_plist(shared_state_file(udid), lambda p: p.update({key: json.dumps(state).encode()}))

    def lay_out(icons):
        icons["iconLists"][0] = home_page(device)
        icons.get("listMetadata", {}).pop(icons["listUniqueIdentifiers"][0], None)
        # A GetGrip widget on another page may be set to a place of its own.
        icons["iconLists"][1:] = [
            [i for i in page if not (isinstance(i, dict) and i.get("containerBundleIdentifier") == BUNDLE_ID)]
            for page in icons["iconLists"][1:]
        ]

    region = LOCALES[locale][1]
    rewrite_plist(device_data(udid) / "Library/SpringBoard/IconState.plist", lay_out)
    rewrite_plist(
        device_data(udid) / "Library/Preferences/.GlobalPreferences.plist",
        lambda p: p.update({"AppleLanguages": [region.replace("_", "-")], "AppleLocale": region}))
    # The prep guide's "Say …" line is written in Siri's language.
    siri = device_data(udid) / "Library/Preferences/com.apple.assistant.backedup.plist"
    if not siri.exists():
        siri.write_bytes(plistlib.dumps({}))
    rewrite_plist(siri, lambda p: p.update({"Session Language": region.replace("_", "-")}))

    simctl("boot", udid)
    simctl("bootstatus", udid)
    set_status_bar(udid)
    for _ in range(4):
        installed = time.time() - apple_epoch
        simctl("install", udid, app)
        for _ in range(20):
            time.sleep(1)
            report = plistlib.loads(shared_state_file(udid).read_bytes()).get("shared.widgetDiagnostics.v1")
            report = json.loads(report) if report else {}
            if report.get("usedAppWeather") and report["date"] > installed and report["placeName"] == place:
                time.sleep(WIDGET_SETTLE_SECONDS)
                return
    sys.exit(f"{device} {locale}: the widgets never picked up the sample weather")


# MARK: Capture

def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    udid, device = sys.argv[1], sys.argv[2]
    scene_filter, app, locales = None, None, []
    for arg in sys.argv[3:]:
        if arg.startswith("--scenes="):
            scene_filter = set(arg.split("=", 1)[1].split(","))
        elif arg.startswith("--app="):
            app = arg.split("=", 1)[1]
        else:
            locales.append(arg)
    locales = locales or list(LOCALES)
    data = json.loads(CAPTIONS.read_text())
    slides = data["slides"]
    widget_slide = next(s for s in slides if s["scene"] == WIDGET_SCENE)
    if device in DUO_SCENES_BY_DEVICE:
        slides = [s for s in slides if s["scene"] in DUO_SCENES_BY_DEVICE[device]]
    if scene_filter is not None:
        slides = [s for s in slides if s["scene"] in scene_filter]
    display = DISPLAY_FOR_DEVICE.get(device)
    if any(s["scene"] == WIDGET_SCENE for s in slides):
        if not app:
            sys.exit("Pass --app=<built waxappv2.app> to capture the widgets.")
        # First, while the simulator is freshly restarted on its Home Screen.
        slides.sort(key=lambda s: s["scene"] != WIDGET_SCENE)

    set_status_bar(udid)

    for locale in locales:
        out_dir = RAW / device / locale
        out_dir.mkdir(parents=True, exist_ok=True)

        for slide in slides:
            if slide["scene"] == WIDGET_SCENE:
                restart_with_widgets(udid, device, app, locale, widget_slide, data)
            else:
                simctl("terminate", udid, BUNDLE_ID, check=False)
                simctl("launch", udid, BUNDLE_ID, *launch_arguments(slide, locale, data))
                time.sleep(SLOW_SCENES.get(slide["scene"], SETTLE_SECONDS))

            target = out_dir / f"{slide['scene']}.png"
            io_args = ["io", udid, "screenshot"]
            if display:
                io_args.append(f"--display={display}")
            simctl(*io_args, str(target))
            print(f"{device} {locale} {slide['scene']} → {target.relative_to(ROOT)}", flush=True)

    simctl("terminate", udid, BUNDLE_ID, check=False)


if __name__ == "__main__":
    main()
