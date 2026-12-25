#!/usr/bin/env python3
"""Generate every MONMan brand asset from one geometric definition.

    python tool/generate_icons.py

Writes Android launcher icons (legacy, round, adaptive, themed), the splash
marks, the iOS app icon and launch mark, and the web/GitHub favicons. Nothing
here is hand-drawn — re-running the
script reproduces every asset byte-for-byte, so the icons can never drift out
of sync with each other.

The mark
--------
A white "M" on a near-black squircle — the same shape `BrandMark` paints in
`lib/core/branding/brand_mark.dart` (`BrandGeometry`). The M is one monoline
stroke through five points: up the left stem, down to the middle vertex, up
and down the right stem, with round caps and round joins, mirror-symmetric
about the vertical centre line. It is drawn as the union of one stadium per
segment, which is exactly that stroke. The numbers are duplicated, not shared
(Python here, Dart there): change one, change the other.

Anti-aliasing: PIL has none, so every shape is rasterised into a single-channel
mask at SS× scale and box-filtered down. Masks (not RGBA) because resizing an
RGBA image with transparent-black pixels drags the colour channels toward zero
and fringes the white edges.
"""

from __future__ import annotations

import json
import math
import shutil
from pathlib import Path

from PIL import Image, ImageDraw

# ── Brand ────────────────────────────────────────────────────────────────────
INK = (255, 255, 255)          # the M
TILE_TOP = (23, 23, 26)        # squircle gradient, top
TILE_BOTTOM = (0, 0, 0)        # squircle gradient, bottom — true black, AMOLED
RIM_ALPHA = 22                 # hairline light edge, keeps the tile off a dark wall

SS = 4                         # supersample factor
SQUIRCLE_N = 4.4               # superellipse exponent; 2 = ellipse, ∞ = square
TILE_INSET = 0.02              # breathing room so the shape edge can anti-alias

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android" / "app" / "src" / "main" / "res"
IOS_ASSETS = ROOT / "ios" / "Runner" / "Assets.xcassets"
BRANDING = ROOT / "branding"
WEB = ROOT / "web"


class Geometry:
    """Where the M sits inside its canvas, as fractions of the canvas size.

    `half_width` is the distance from the centre line to each stem's centre
    line; `top`, `bottom` and `vertex` are centre-line heights: where the
    stems start and end, and where the two diagonals meet."""

    def __init__(self, thickness: float, half_width: float,
                 top: float, bottom: float, vertex: float):
        self.thickness = thickness
        self.half_width = half_width
        self.top = top
        self.bottom = bottom
        self.vertex = vertex

    def scaled(self, k: float) -> "Geometry":
        """The same M scaled by k about the canvas centre."""
        def about_centre(v: float) -> float:
            return 0.5 + (v - 0.5) * k
        return Geometry(self.thickness * k, self.half_width * k,
                        about_centre(self.top), about_centre(self.bottom),
                        about_centre(self.vertex))

    def points(self):
        """The stroke's five centre-line points, in canvas fractions."""
        left, right = 0.5 - self.half_width, 0.5 + self.half_width
        return [(left, self.bottom), (left, self.top), (0.5, self.vertex),
                (right, self.top), (right, self.bottom)]


# The one hand-chosen framing, identical to BrandGeometry in brand_mark.dart:
# with its round caps the M spans 0.512 × 0.452 of the tile, centred.
LEGACY = Geometry(thickness=0.112, half_width=0.200,
                  top=0.330, bottom=0.670, vertex=0.555)

# An adaptive icon is a 108 dp canvas of which the launcher only ever shows the
# middle 72 dp. Shrinking the mark by exactly that ratio makes it come out the
# same optical size as the legacy icon — and well inside the 66 dp safe zone.
ADAPTIVE = LEGACY.scaled(72 / 108)

# The splash is just the mark, so it fills its bitmap rather than sitting in a tile.
SPLASH = LEGACY.scaled(1.5)

# The same numbers in the VectorDrawable's 108×108 viewport, for the themed icon.
VEC_POINTS = [(x * 108, y * 108) for x, y in ADAPTIVE.points()]
VEC_THICK = ADAPTIVE.thickness * 108


# ── Mask primitives ──────────────────────────────────────────────────────────
def _squircle_points(cx: float, cy: float, a: float, steps: int = 720):
    """Superellipse |x/a|^n + |y/a|^n = 1, walked as a polygon."""
    pts = []
    e = 2.0 / SQUIRCLE_N
    for i in range(steps):
        t = 2 * math.pi * i / steps
        ct, st = math.cos(t), math.sin(t)
        pts.append((
            cx + a * math.copysign(abs(ct) ** e, ct),
            cy + a * math.copysign(abs(st) ** e, st),
        ))
    return pts


def _capsule(draw: ImageDraw.ImageDraw, a, b, thick, value):
    """A stadium `thick` wide whose centre line runs from a to b."""
    (x0, y0), (x1, y1) = a, b
    r = thick / 2
    length = math.hypot(x1 - x0, y1 - y0)
    nx, ny = (y1 - y0) / length * r, -(x1 - x0) / length * r
    # The body as an exact-width polygon (draw.line rounds width to an int)...
    draw.polygon([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny),
                  (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)], fill=value)
    # ...and PIL has no round caps — add them.
    for x, y in (a, b):
        draw.ellipse([x - r, y - r, x + r, y + r], fill=value)


def _downsample(mask: Image.Image, size: int) -> Image.Image:
    return mask.resize((size, size), Image.LANCZOS)


def mark_mask(size: int, g: Geometry) -> Image.Image:
    """Alpha mask of the M, anti-aliased: one capsule per stroke segment, so
    the caps and the joins come out round."""
    s = size * SS
    m = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(m)

    pts = [(x * s, y * s) for x, y in g.points()]
    thick = g.thickness * s
    for a, b in zip(pts, pts[1:]):
        _capsule(d, a, b, thick, 255)
    return _downsample(m, size)


def tile_mask(size: int, circle: bool = False) -> Image.Image:
    s = size * SS
    m = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(m)
    inset = TILE_INSET * s
    if circle:
        d.ellipse([inset, inset, s - inset, s - inset], fill=255)
    else:
        d.polygon(_squircle_points(s / 2, s / 2, s / 2 - inset), fill=255)
    return _downsample(m, size)


def rim_mask(size: int, circle: bool = False) -> Image.Image:
    s = size * SS
    m = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(m)
    inset = TILE_INSET * s
    w = max(1, int(round(0.006 * s)))
    if circle:
        d.ellipse([inset, inset, s - inset, s - inset], outline=255, width=w)
    else:
        d.polygon(_squircle_points(s / 2, s / 2, s / 2 - inset),
                  outline=255, width=w)
    return _downsample(m, size)


def gradient(size: int) -> Image.Image:
    g = Image.new("RGB", (1, size))
    px = g.load()
    for y in range(size):
        t = y / max(1, size - 1)
        px[0, y] = tuple(
            round(TILE_TOP[i] + (TILE_BOTTOM[i] - TILE_TOP[i]) * t) for i in range(3)
        )
    return g.resize((size, size), Image.NEAREST)


# ── Composites ───────────────────────────────────────────────────────────────
def tile(size: int, circle: bool = False) -> Image.Image:
    """The shaped, gradient-filled, rim-lit background — transparent outside."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    img.paste(gradient(size), (0, 0))
    img.putalpha(tile_mask(size, circle))

    rim = Image.new("RGBA", (size, size), INK + (0,))
    rim.putalpha(rim_mask(size, circle).point(lambda v: v * RIM_ALPHA // 255))
    return Image.alpha_composite(img, rim)


def icon(size: int, circle: bool = False) -> Image.Image:
    """Full launcher / favicon artwork: M on tile."""
    base = tile(size, circle)
    ink = Image.new("RGBA", (size, size), INK + (0,))
    ink.putalpha(mark_mask(size, LEGACY))
    return Image.alpha_composite(base, ink)


def foreground(size: int) -> Image.Image:
    """Adaptive-icon foreground: the M alone, on transparency."""
    img = Image.new("RGBA", (size, size), INK + (0,))
    img.putalpha(mark_mask(size, ADAPTIVE))
    return img


def background(size: int) -> Image.Image:
    """Adaptive-icon background: full-bleed gradient, launcher applies the mask."""
    return gradient(size).convert("RGBA")


def splash_mark(size: int, colour) -> Image.Image:
    img = Image.new("RGBA", (size, size), tuple(colour) + (0,))
    img.putalpha(mark_mask(size, SPLASH))
    return img


def ios_icon(size: int) -> Image.Image:
    """iOS app icon: full-bleed and opaque — iOS cuts its own squircle and
    fills any transparency with black, so no tile shape here."""
    ink = Image.new("RGBA", (size, size), INK + (0,))
    ink.putalpha(mark_mask(size, LEGACY))
    return Image.alpha_composite(background(size), ink).convert("RGB")


# ── Android resources ────────────────────────────────────────────────────────
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by tool/generate_icons.py — do not hand-edit. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
"""


def _capsule_path(a, b, thick: float) -> str:
    """One stadium as SVG/VectorDrawable path data, centre line a → b."""
    (x0, y0), (x1, y1) = a, b
    r = thick / 2
    length = math.hypot(x1 - x0, y1 - y0)
    nx, ny = (y1 - y0) / length * r, -(x1 - x0) / length * r
    return (f"M{x0 + nx:.2f},{y0 + ny:.2f} L{x1 + nx:.2f},{y1 + ny:.2f} "
            f"A{r:.2f},{r:.2f} 0 0 1 {x1 - nx:.2f},{y1 - ny:.2f} "
            f"L{x0 - nx:.2f},{y0 - ny:.2f} "
            f"A{r:.2f},{r:.2f} 0 0 1 {x0 + nx:.2f},{y0 + ny:.2f} Z")


def monochrome_vector() -> str:
    """Themed-icon drawable (Android 13+): the M as one filled capsule per
    stroke segment. Separate paths, so overlaps can never cancel out."""
    groups = "\n".join(
        f'    <path android:fillColor="#FFFFFFFF" '
        f'android:pathData="{_capsule_path(a, b, VEC_THICK)}" />'
        for a, b in zip(VEC_POINTS, VEC_POINTS[1:])
    )
    return f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by tool/generate_icons.py — do not hand-edit. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
{groups}
</vector>
"""


def svg_master() -> str:
    """Scalable source of truth for the web / press kit."""
    pts = _squircle_points(512, 512, 512 * (1 - TILE_INSET), steps=180)
    poly = " ".join(f"{x:.1f},{y:.1f}" for x, y in pts)
    thick = LEGACY.thickness * 1024
    stroke = " ".join(f"{x * 1024:.1f},{y * 1024:.1f}" for x, y in LEGACY.points())
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">
  <title>MONMan</title>
  <defs>
    <linearGradient id="tile" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="rgb{TILE_TOP}"/>
      <stop offset="1" stop-color="rgb{TILE_BOTTOM}"/>
    </linearGradient>
    <clipPath id="squircle"><polygon points="{poly}"/></clipPath>
  </defs>
  <g clip-path="url(#squircle)">
    <rect width="1024" height="1024" fill="url(#tile)"/>
  </g>
  <polyline points="{stroke}" fill="none" stroke="#FFFFFF"
            stroke-width="{thick:.1f}" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
"""


def write(path: Path, img: Image.Image) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, "PNG", optimize=True)
    print(f"  {path.relative_to(ROOT)}  {img.width}×{img.height}")


def write_ios() -> None:
    print("\niOS app icon + launch mark")
    # Every size the template's AppIcon set asks for, at the name it expects.
    appicon = IOS_ASSETS / "AppIcon.appiconset"
    for entry in json.loads((appicon / "Contents.json").read_text())["images"]:
        points = float(entry["size"].split("x")[0])
        scale = int(entry["scale"].rstrip("x"))
        write(appicon / entry["filename"], ios_icon(round(points * scale)))

    # Same 160 pt mark as the Android splash, a light and a dark variant —
    # LaunchScreen.storyboard sits it on the system background colour.
    launch = IOS_ASSETS / "LaunchImage.imageset"
    images = []
    for scale in (1, 2, 3):
        suffix = "" if scale == 1 else f"@{scale}x"
        for dark in (False, True):
            name = f"LaunchImage{'Dark' if dark else ''}{suffix}.png"
            write(launch / name,
                  splash_mark(160 * scale, INK if dark else (10, 10, 11)))
            image = {"idiom": "universal", "filename": name, "scale": f"{scale}x"}
            if dark:
                image["appearances"] = [{"appearance": "luminosity", "value": "dark"}]
            images.append(image)
    (launch / "Contents.json").write_text(
        json.dumps({"images": images, "info": {"version": 1, "author": "xcode"}},
                   indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"  {(launch / 'Contents.json').relative_to(ROOT)}")


def write_web() -> None:
    """MONMan web's PWA icons (`web/icons`, named as Flutter's template and
    `web/manifest.json` expect) and favicon. Maskable icons are full-bleed,
    like iOS: the browser cuts its own shape, keeping the mark in the centre
    80% it promises never to crop."""
    print("\nMONMan web")
    for size in (192, 512):
        write(WEB / "icons" / f"Icon-{size}.png", icon(size))
        write(WEB / "icons" / f"Icon-maskable-{size}.png",
              ios_icon(size).convert("RGBA"))
    write(WEB / "favicon.png", icon(32))


def main() -> None:
    print("Android launcher icons")
    for name, scale in DENSITIES.items():
        legacy = round(48 * scale)
        adapt = round(108 * scale)
        splash = round(160 * scale)

        write(RES / f"mipmap-{name}" / "ic_launcher.png", icon(legacy))
        write(RES / f"mipmap-{name}" / "ic_launcher_round.png", icon(legacy, circle=True))
        write(RES / f"mipmap-{name}" / "ic_launcher_foreground.png", foreground(adapt))
        write(RES / f"mipmap-{name}" / "ic_launcher_background.png", background(adapt))
        write(RES / f"drawable-{name}" / "splash_mark_on_light.png",
              splash_mark(splash, (10, 10, 11)))
        write(RES / f"drawable-{name}" / "splash_mark_on_dark.png",
              splash_mark(splash, INK))

    for f in ("ic_launcher.xml", "ic_launcher_round.xml"):
        p = RES / "mipmap-anydpi-v26" / f
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(ADAPTIVE_XML, encoding="utf-8")
        print(f"  {p.relative_to(ROOT)}")

    p = RES / "drawable" / "ic_launcher_monochrome.xml"
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(monochrome_vector(), encoding="utf-8")
    print(f"  {p.relative_to(ROOT)}")

    # The stock template ships a -v21 variant that shadows drawable/ on every
    # device we support, so our themed splash would never be seen.
    stale = RES / "drawable-v21" / "launch_background.xml"
    if stale.exists():
        shutil.rmtree(stale.parent)
        print(f"  removed {stale.parent.relative_to(ROOT)} (shadowed drawable/)")

    write_ios()

    print("\nWeb / GitHub")
    write(BRANDING / "xpenc_icon_1024.png", icon(1024))
    write(BRANDING / "xpenc_icon_512.png", icon(512))
    write(BRANDING / "icon_192.png", icon(192))
    write(BRANDING / "apple_touch_icon_180.png", icon(180))
    write(BRANDING / "favicon_32.png", icon(32))
    write(BRANDING / "favicon_16.png", icon(16))

    ico = BRANDING / "favicon.ico"
    icon(256).save(ico, sizes=[(s, s) for s in (16, 32, 48, 64, 128, 256)])
    print(f"  {ico.relative_to(ROOT)}  multi-size")

    svg = BRANDING / "xpenc_icon.svg"
    svg.write_text(svg_master(), encoding="utf-8")
    print(f"  {svg.relative_to(ROOT)}")

    write_web()


if __name__ == "__main__":
    main()
