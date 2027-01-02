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


def render_medkit(size, body_color, handle_color, big=False):
    """Simple pixel-friendly medkit icon: rounded case + handle + white cross."""
    supersample = 4
    canvas = size * supersample
    image = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    margin = int(canvas * (0.13 if big else 0.18))
    top = int(canvas * (0.28 if big else 0.33))
    bottom = canvas - int(canvas * (0.11 if big else 0.15))
    radius = int(canvas * 0.09)
    outline = (44, 24, 26, 255)
    # handle
    hx0 = int(canvas * 0.34)
    hx1 = int(canvas * 0.66)
    hy0 = int(canvas * (0.16 if big else 0.20))
    hy1 = top + int(canvas * 0.04)
    draw.rounded_rectangle((hx0, hy0, hx1, hy1), radius=int(canvas * 0.055), fill=handle_color, outline=outline, width=int(canvas * 0.025))
    # body
    draw.rounded_rectangle((margin, top, canvas - margin, bottom), radius=radius, fill=body_color, outline=outline, width=int(canvas * 0.035))
    # top highlight band
    draw.rounded_rectangle(
        (margin + int(canvas * 0.05), top + int(canvas * 0.05), canvas - margin - int(canvas * 0.05), top + int(canvas * 0.16)),
        radius=int(canvas * 0.035),
        fill=(255, 255, 255, 38),
    )
    # white cross with dark border
    cross_w = int(canvas * (0.14 if big else 0.12))
    cross_l = int(canvas * (0.30 if big else 0.25))
    cx = canvas // 2
    cy = (top + bottom) // 2 + int(canvas * 0.02)
    border = int(canvas * 0.035)
    for width, color in ((cross_w + border * 2, outline), (cross_w, (250, 250, 250, 255))):
        half_w = width // 2
        draw.rounded_rectangle((cx - cross_l // 2 - border, cy - half_w - border, cx + cross_l // 2 + border, cy + half_w + border), radius=int(canvas * 0.025), fill=color)
        draw.rounded_rectangle((cx - half_w - border, cy - cross_l // 2 - border, cx + half_w + border, cy + cross_l // 2 + border), radius=int(canvas * 0.025), fill=color)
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
    small_medkit = render_medkit(size, body_color=(210, 52, 56, 255), handle_color=(48, 38, 42, 255), big=False)
    large_medkit = render_medkit(size, body_color=(226, 110, 36, 255), handle_color=(64, 40, 30, 255), big=True)
    icons = (
        ("heart_full.png", full),
        ("heart_half.png", half),
        ("heart_empty.png", empty),
        ("item_small_medkit.png", small_medkit),
        ("item_large_medkit.png", large_medkit),
    )
    for name, image in icons:
        path = out_dir / name
        image.save(path)
        print("saved", path)


if __name__ == "__main__":
    main()
