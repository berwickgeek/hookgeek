#!/usr/bin/env python3
"""
Renders the Hookgeek artwork into the asset catalog.

Three source SVGs live beside this script and are the artwork of record:

    icon.svg            app icon; a white fishhook on a dark rounded tile
    menubar.svg         menu bar icon, idle (open eye)
    menubar-active.svg  menu bar icon, active (filled eye)

Everything is original vector artwork, not an SF Symbol: Apple's licence
forbids shipping SF Symbols as an app icon.

The app icon follows the macOS Big Sur+ grid, an 824x824 tile centred in a
1024x1024 canvas, so it sits at the same visual size as every other icon in
the Dock. The menu bar pair is drawn at 14x18pt, inside the 18pt status-bar
height, and is installed with template rendering intent so AppKit tints it
for the current menu bar appearance.

Usage:
    python3 make_icon.py [assets_dir]

assets_dir defaults to ../Hookgeek/Assets.xcassets
Requires rsvg-convert (apt install librsvg2-bin).
"""

import json
import subprocess
import sys
from pathlib import Path

APPICON_SIZES = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

APPICON_CONTENTS = {
    "images": [
        {
            "idiom": "mac",
            "scale": s,
            "size": f"{n}x{n}",
            "filename": f"icon_{n}x{n}{'@2x' if s == '2x' else ''}.png",
        }
        for n in (16, 32, 128, 256, 512)
        for s in ("1x", "2x")
    ],
    "info": {"author": "xcode", "version": 1},
}

# name in the catalog -> source svg beside this script
MENUBAR = {
    "MenuBarIcon": "menubar.svg",
    "MenuBarIconActive": "menubar-active.svg",
}
MENUBAR_PT = (14, 18)  # points; the status bar is 18pt tall


def render(svg: Path, dest: Path, w: int, h: int) -> None:
    subprocess.run(
        ["rsvg-convert", "-w", str(w), "-h", str(h), "-o", str(dest), str(svg)],
        check=True,
    )
    print(f"  {dest.name} ({w}x{h})")


def build_appicon(here: Path, assets: Path) -> None:
    outdir = assets / "AppIcon.appiconset"
    outdir.mkdir(parents=True, exist_ok=True)
    for name, px in APPICON_SIZES:
        render(here / "icon.svg", outdir / name, px, px)
    (outdir / "Contents.json").write_text(json.dumps(APPICON_CONTENTS, indent=2) + "\n")
    print(f"wrote {outdir / 'Contents.json'}")


def build_menubar(here: Path, assets: Path) -> None:
    w, h = MENUBAR_PT
    for name, svg in MENUBAR.items():
        outdir = assets / f"{name}.imageset"
        outdir.mkdir(parents=True, exist_ok=True)
        images = []
        for scale in (1, 2):
            suffix = "" if scale == 1 else f"@{scale}x"
            filename = f"{name.lower()}{suffix}.png"
            render(here / svg, outdir / filename, w * scale, h * scale)
            images.append({"idiom": "universal", "scale": f"{scale}x", "filename": filename})
        contents = {
            "images": images,
            "info": {"author": "xcode", "version": 1},
            "properties": {"template-rendering-intent": "template"},
        }
        (outdir / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
        print(f"wrote {outdir / 'Contents.json'}")


def main() -> None:
    here = Path(__file__).resolve().parent
    assets = Path(sys.argv[1]) if len(sys.argv) > 1 else here.parent / "Hookgeek/Assets.xcassets"
    build_appicon(here, assets)
    build_menubar(here, assets)


if __name__ == "__main__":
    main()
