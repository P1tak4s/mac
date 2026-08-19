#!/usr/bin/env python3
"""Turn a generated square icon-art PNG into a macOS AppIcon.iconset.

The Pixil art is a coloured squircle floating on a white background. We:
  1. detect the coloured squircle's bounding box (saturated pixels),
  2. crop to it, resize to Apple's ~82% canvas occupancy,
  3. mask it with a continuous rounded-rect so the corners/background go
     fully transparent (no white box, no baked shadow — the Dock adds its own),
  4. emit every size macOS expects, then hand off to `iconutil`.

Usage:  python3 tools/make-icon-from-art.py <art.png>
Then:   iconutil -c icns AppIcon.iconset -o AppIcon.icns
"""
import sys
from PIL import Image, ImageDraw

CANVAS = 1024            # master canvas
OCCUPANCY = 0.82         # squircle fills 82% of the canvas (Apple template)
RADIUS_FRAC = 0.2237     # corner radius as a fraction of the squircle side
SAT_THRESHOLD = 40       # min saturation (0-255) to count as "coloured squircle"

SIZES = [
    (16, "icon_16x16.png"), (32, "icon_16x16@2x.png"), (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"), (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"), (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]


def coloured_bbox(img):
    """Bounding box of strongly-coloured pixels (the squircle body)."""
    hsv = img.convert("RGB").convert("HSV")
    sat = hsv.getchannel("S").point(lambda s: 255 if s >= SAT_THRESHOLD else 0)
    bbox = sat.getbbox()
    if bbox is None:                      # fallback: whole image
        return (0, 0, img.width, img.height)
    return bbox


def squircle_mask(side, radius):
    mask = Image.new("L", (side, side), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, side - 1, side - 1], radius=radius, fill=255)
    return mask


def main(src):
    art = Image.open(src).convert("RGBA")

    # 1. crop to the squircle body, forced square (pad the short side).
    l, t, r, b = coloured_bbox(art)
    side = max(r - l, b - t)
    cx, cy = (l + r) // 2, (t + b) // 2
    half = side // 2
    box = (cx - half, cy - half, cx - half + side, cy - half + side)
    crop = art.crop(box)

    # 2. scale to target occupancy on a transparent master canvas.
    target = int(CANVAS * OCCUPANCY)
    crop = crop.resize((target, target), Image.LANCZOS)

    # 3. mask corners/background transparent (continuous-ish rounded rect).
    crop.putalpha(squircle_mask(target, int(target * RADIUS_FRAC)))

    master = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    off = (CANVAS - target) // 2
    master.alpha_composite(crop, (off, off))

    # 4. emit every iconset size.
    import os
    os.makedirs("AppIcon.iconset", exist_ok=True)
    for px, name in SIZES:
        master.resize((px, px), Image.LANCZOS).save(f"AppIcon.iconset/{name}")
        print(f"✓ {name} ({px}px)")
    master.save("AppIcon-master.png")
    print("\nNext: iconutil -c icns AppIcon.iconset -o AppIcon.icns")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "/tmp/pixil-icon.png")
