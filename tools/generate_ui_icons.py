#!/usr/bin/env python3
"""Generate the HUD heart icons (full / half / empty).

Project-generated CC0 artwork; shapes are drawn procedurally so no external
license applies. Run with a Python that has Pillow installed.
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def _heart_polygon(cx, cy, scale, count=360):
    points = []
    for i in range(count):
        t = math.tau * i / count
        x = 16.0 * (math.sin(t) ** 3)
        y = 13.0 * math.cos(t) - 5.0 * math.cos(2 * t) - 2.0 * math.cos(3 * t) - math.cos(4 * t)
        points.append((cx + x * scale, cy - y * scale))
    return points


def render_heart(size, fill, outline, outline_width, highlight=None):
    supersample = 4
    canvas_size = size * supersample
    image = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    cx = canvas_size * 0.5
    cy = canvas_size * 0.47
    base = canvas_size * 0.024
    draw.polygon(_heart_polygon(cx, cy, base * (1.0 + outline_width)), fill=outline)
    draw.polygon(_heart_polygon(cx, cy, base), fill=fill)
    if highlight is not None:
        hx = cx - canvas_size * 0.17
        hy = cy - canvas_size * 0.14
        radius = canvas_size * 0.065
        draw.ellipse((hx - radius, hy - radius * 0.7, hx + radius, hy + radius * 0.7), fill=highlight)
    return image.resize((size, size), Image.LANCZOS)


def main():
    out_dir = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/ui")
    out_dir.mkdir(parents=True, exist_ok=True)
    size = 128
    full = render_heart(
        size,
        fill=(214, 38, 58, 255),
        outline=(255, 228, 230, 245),
        outline_width=0.11,
        highlight=(255, 150, 160, 150),
    )
    empty = render_heart(
        size,
        fill=(34, 42, 54, 205),
        outline=(170, 190, 208, 230),
        outline_width=0.09,
    )
    half = empty.copy()
    half.paste(full.crop((0, 0, size // 2, size)), (0, 0))
    for name, image in (("heart_full.png", full), ("heart_half.png", half), ("heart_empty.png", empty)):
        path = out_dir / name
        image.save(path)
        print("saved", path)


if __name__ == "__main__":
    main()
