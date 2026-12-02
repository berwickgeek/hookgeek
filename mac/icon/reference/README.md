# Icon reference

Kept so the artwork can be identified, compared or re-derived later without digging through
Downloads or git history.

## preview.png

Contact sheet of the current icon set: the app icon large, the same icon rendered at 16 / 32 / 64 /
128px to show where it stops being legible, and the menu bar pair at actual size and 4x. Regenerate
it by hand if the artwork changes; it is a snapshot, not build output.

Known limit: at 16px the hook's eye fills in and the mark reads as a blob-topped J. It is clean from
32px up. Widening the eye means raising the `circle` radius or dropping its `stroke-width` in
`../icon.svg`.

## originals/

The three SVGs exactly as delivered on 2026-09-09, byte for byte, including their C2PA provenance
metadata. The working copies in `../` are the same paths with that metadata stripped, because 8KB of
base64 in a source file makes diffs unreadable.

| original | working copy | used for |
|---|---|---|
| `hookgeek-appicon.svg` | `../icon.svg` | `AppIcon.appiconset` |
| `hookgeek-appicon.png` | (none) | raster export only, not a build input |
| `hookgeek-menubar-template.svg` | `../menubar.svg` | `MenuBarIcon`, shown when idle or paused |
| `hookgeek-menubar-template-active.svg` | `../menubar-active.svg` | `MenuBarIconActive`, shown while polling |

`hookgeek-appicon.png` is a 1024x1024 export of the same app icon, kept because it was
delivered alongside the SVGs. It is not used by the build. Compared against `rsvg-convert` output
from `../icon.svg` it differs by RMSE 0.0011, entirely single-pixel antialiasing on the tile corners
and the hook outline, so the two are the same drawing rendered by different rasterisers. Both have
transparent margins outside the tile.

Verify a working copy still matches its original by stripping the metadata:

```bash
python3 - <<'EOF'
import re
a = open('originals/hookgeek-appicon.svg').read()
a = re.sub(r'<metadata>.*?</metadata>', '', a, flags=re.S)
a = a.replace(' xmlns:c2pa="http://c2pa.org/manifest"', '').strip()
print(a == open('../icon.svg').read().strip())
EOF
```

## Rebuilding the catalog

`python3 ../make_icon.py` rasterises the three working SVGs into
`../../Hookgeek/Assets.xcassets`. It needs `rsvg-convert` (`apt install librsvg2-bin`) and runs
on Linux, so the icons can be iterated on Guppy without the Mac.
