"""Draws the Thumbprint app icon: white fingerprint ridges on a deep blue-to-violet background.

Run: python tools/make_icon.py  (writes App/Assets.xcassets/AppIcon.appiconset/icon-1024.png)
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
SS = 4                      # draw 4x larger, then shrink, for smooth edges
S = SIZE * SS
OUT = Path(__file__).resolve().parent.parent / "App/Assets.xcassets/AppIcon.appiconset/icon-1024.png"


def background():
    top, bottom = (37, 56, 168), (112, 48, 190)          # deep blue to violet, top-left to bottom-right
    img = Image.new("RGB", (S, S))
    px = img.load()
    for y in range(S):
        for x in range(0, S, 1):
            t = (x + y) / (2 * S)
            px[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(top, bottom))
    return img


def ridge_points(cx, cy, rx, ry, a0, a1, tilt, wobble, phase):
    """Points along one ridge: an ellipse arc with a gentle wave so it looks organic, not mechanical."""
    pts = []
    steps = max(8, int(abs(a1 - a0) * rx / (6 * SS)))
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        w = 1 + wobble * math.sin(3 * a + phase)
        x, y = rx * w * math.cos(a), ry * w * math.sin(a)
        xr = x * math.cos(tilt) - y * math.sin(tilt)
        yr = x * math.sin(tilt) + y * math.cos(tilt)
        pts.append((cx + xr, cy + yr))
    return pts


def stroke(draw, pts, width):
    draw.line(pts, fill="white", width=width, joint="curve")
    r = width / 2
    for x, y in (pts[0], pts[-1]):                       # round the ends
        draw.ellipse((x - r, y - r, x + r, y + r), fill="white")


def main():
    random.seed(7)
    img = background()
    # Ridges are drawn on their own layer and used as a stencil for white.
    ridges = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(ridges)
    cx, cy = S * 0.5, S * 0.5
    tilt = math.radians(-12)
    width = int(24 * SS)
    gap = 47 * SS
    for k in range(1, 9):
        rx, ry = k * gap * 0.80, k * gap * 1.02
        phase = random.uniform(0, math.tau)
        # Each ridge is a loop with one or two breaks in it, like a real print.
        start = random.uniform(0, math.tau)
        breaks = 1 if k < 4 else random.choice([1, 2, 2])
        span = math.tau / breaks
        for b in range(breaks):
            a0 = start + b * span + random.uniform(0.25, 0.45)
            a1 = start + (b + 1) * span - random.uniform(0.05, 0.25)
            if k == 1:
                a0, a1 = start + 0.9, start + math.tau - 0.9   # the core is a short hook, not a closed ring
            pts = ridge_points(cx, cy, rx, ry, a0, a1, tilt, 0.025, 0.6)
            d.line(pts, fill=255, width=width, joint="curve")
            r = width / 2
            for x, y in (pts[0], pts[-1]):
                d.ellipse((x - r, y - r, x + r, y + r), fill=255)

    alpha = ridges
    img.paste((255, 255, 255), (0, 0), alpha)
    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    img.save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
