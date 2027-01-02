#!/usr/bin/env python3
"""Generate the menu hero and loading illustrations (original project art, CC0).

Usage:
    python tools/generate_menu_art.py
Outputs:
    assets/ui/menu_hero.png
    assets/ui/loading_art.png
"""
from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
UI_DIR = ROOT / "assets" / "ui"

WALL_TOP = (196, 183, 158, 255)
WALL_TOP_EDGE = (232, 222, 201, 255)
WALL_LEFT = (126, 119, 107, 255)
WALL_RIGHT = (79, 84, 92, 255)
FLOOR_A = (31, 44, 58, 255)
FLOOR_B = (26, 37, 49, 255)
FLOOR_LINE = (48, 68, 86, 255)


def lerp(a, b, t):
    return a + (b - a) * t


def background(w: int, h: int) -> Image.Image:
    top = np.array([5, 10, 18], dtype=np.float32)
    bottom = np.array([11, 24, 38], dtype=np.float32)
    y = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None, None]
    arr = top[None, None, :] * (1.0 - y) + bottom[None, None, :] * y
    arr = np.broadcast_to(arr, (h, w, 3)).copy()
    # Soft teal/amber atmosphere glow
    yy, xx = np.mgrid[0:h, 0:w]
    glow1 = np.exp(-(((xx - w * 0.22) / (w * 0.38)) ** 2 + ((yy - h * 0.70) / (h * 0.35)) ** 2))
    glow2 = np.exp(-(((xx - w * 0.80) / (w * 0.30)) ** 2 + ((yy - h * 0.30) / (h * 0.35)) ** 2))
    arr += glow1[..., None] * np.array([12, 42, 58], dtype=np.float32)
    arr += glow2[..., None] * np.array([52, 38, 18], dtype=np.float32)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    return img


def vignette(img: Image.Image, strength: float = 0.62) -> Image.Image:
    w, h = img.size
    yy, xx = np.mgrid[0:h, 0:w]
    dx = (xx - w / 2) / (w / 2)
    dy = (yy - h / 2) / (h / 2)
    r = np.sqrt(dx * dx + dy * dy)
    a = np.clip((r - 0.55) / 0.75, 0.0, 1.0) ** 1.5 * strength
    arr = np.array(img.convert("RGB"), dtype=np.float32)
    arr *= (1.0 - a[..., None])
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def add_glow(img: Image.Image, draw_fn, blur: float, alpha_scale: float = 1.0) -> Image.Image:
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    draw_fn(d)
    blurred = layer.filter(ImageFilter.GaussianBlur(blur))
    if alpha_scale != 1.0:
        r, g, b, a = blurred.split()
        a = a.point(lambda v: int(v * alpha_scale))
        blurred = Image.merge("RGBA", (r, g, b, a))
    out = Image.alpha_composite(img, blurred)
    return Image.alpha_composite(out, layer)


def draw_scene(img: Image.Image, wide: bool) -> Image.Image:
    w, h = img.size
    d = ImageDraw.Draw(img, "RGBA")
    scale = (w / 1280.0) if wide else (w / 760.0)
    a = 52 * scale
    b = 25 * scale
    c = 46 * scale
    cx = w * (0.48 if wide else 0.52)
    cy = h * (0.48 if wide else 0.46)

    def iso(x: float, z: float, y: float = 0.0) -> tuple[float, float]:
        return (cx + (x - z) * a, cy + (x + z) * b - y * c)

    def poly(points, fill, outline=None, width=1):
        d.polygon(points, fill=fill)
        if outline:
            d.line(points + [points[0]], fill=outline, width=width, joint="curve")

    # ---------- floor ----------
    x_max = 11 if wide else 9
    z_max = 8 if wide else 8
    for xi in range(x_max):
        for zi in range(z_max):
            p = [iso(xi, zi), iso(xi + 1, zi), iso(xi + 1, zi + 1), iso(xi, zi + 1)]
            col = FLOOR_A if (xi + zi) % 2 == 0 else FLOOR_B
            d.polygon(p, fill=col)
            d.line(p + [p[0]], fill=FLOOR_LINE, width=max(1, int(1.5 * scale)))

    # ---------- vision cone (floor) ----------
    # Guard at (7.1, 2.6), looks toward (4.8, 5.8)
    gx, gz = 7.1, 2.6
    px, pz = 4.6, 5.9
    ang = math.atan2(pz - gz, px - gx)
    half = math.radians(34)
    dist = 7.2
    cone = [iso(gx, gz)]
    for k in range(9):
        a2 = ang - half + (2 * half) * k / 8
        cone.append(iso(gx + math.cos(a2) * dist, gz + math.sin(a2) * dist))
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.polygon(cone, fill=(80, 205, 235, 46))
    for k in range(1, 8):
        a2 = ang - half + (2 * half) * k / 8
        end = iso(gx + math.cos(a2) * dist, gz + math.sin(a2) * dist)
        ld.line([iso(gx, gz), end], fill=(120, 225, 245, 70), width=max(1, int(1.2 * scale)))
    img = Image.alpha_composite(img, layer)
    d = ImageDraw.Draw(img, "RGBA")

    # ---------- back walls ----------
    wall_h = 2.4
    def wall_segment(x0, z0, x1, z1, hgt=wall_h, gap=None):
        # Left/back wall along x (z fixed), or along z (x fixed); draw box block.
        if abs(z1 - z0) < 1e-6:
            for xi in range(int(x0), int(x1)):
                if gap and gap[0] <= xi < gap[1]:
                    # low sill for doorway
                    hh = 0.35
                else:
                    hh = hgt
                top = [iso(xi, z0, hh), iso(xi + 1, z0, hh), iso(xi + 1, z0 + 0.42, hh), iso(xi, z0 + 0.42, hh)]
                side = [iso(xi, z0 + 0.42, hh), iso(xi + 1, z0 + 0.42, hh), iso(xi + 1, z0 + 0.42, 0), iso(xi, z0 + 0.42, 0)]
                poly(side, WALL_RIGHT, (48, 52, 60, 255), 1)
                poly(top, WALL_TOP, WALL_TOP_EDGE, max(1, int(2 * scale)))
                # block seams
                mid_x = xi + 0.5
                d.line([iso(mid_x, z0, hh), iso(mid_x, z0 + 0.42, hh)], fill=(160, 149, 128, 255), width=1)
        else:
            for zi in range(int(z0), int(z1)):
                if gap and gap[0] <= zi < gap[1]:
                    hh = 0.35
                else:
                    hh = hgt
                top = [iso(x0, zi, hh), iso(x0 + 0.42, zi, hh), iso(x0 + 0.42, zi + 1, hh), iso(x0, zi + 1, hh)]
                side = [iso(x0 + 0.42, zi, hh), iso(x0 + 0.42, zi + 1, hh), iso(x0 + 0.42, zi + 1, 0), iso(x0 + 0.42, zi, 0)]
                poly(side, WALL_LEFT, (68, 70, 74, 255), 1)
                poly(top, WALL_TOP, WALL_TOP_EDGE, max(1, int(2 * scale)))

    wall_segment(0, 0, x_max, 0, gap=(5, 6) if wide else None)
    wall_segment(x_max - 1, 0, x_max - 1, z_max, gap=(2, 3) if not wide else None)

    # ---------- floor markers ----------
    # extraction ring
    ex, ez = 1.6, 6.4
    ring = [iso(ex + math.cos(t * math.tau / 36) * 0.95, ez + math.sin(t * math.tau / 36) * 0.95) for t in range(37)]
    d.line(ring, fill=(94, 230, 205, 235), width=max(3, int(4 * scale)))
    for k in range(0, 36, 3):
        q0 = iso(ex + math.cos(k * math.tau / 36) * 0.52, ez + math.sin(k * math.tau / 36) * 0.52)
        q1 = iso(ex + math.cos(k * math.tau / 36) * 1.45, ez + math.sin(k * math.tau / 36) * 1.45)
        d.line([q0, q1], fill=(94, 230, 205, 70), width=max(1, int(1.5 * scale)))
    # target glow (gold)
    tx, tz = 8.4, 5.2

    def glow_target(dd):
        x, y = iso(tx, tz, 0.12)
        r = 90 * scale
        dd.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=(255, 161, 64, 110))
        dd.ellipse([x - r * 0.55, y - r * 0.4, x + r * 0.55, y + r * 0.4], fill=(255, 208, 128, 160))
    img = add_glow(img, glow_target, 20 * scale, 0.85)
    d = ImageDraw.Draw(img, "RGBA")
    gx2, gy2 = iso(tx, tz, 0.15)
    d.ellipse([gx2 - 34 * scale, gy2 - 20 * scale, gx2 + 34 * scale, gy2 + 20 * scale], outline=(255, 210, 120, 255), width=max(2, int(3 * scale)))
    # floating chip
    chip_y = 0.75
    cxp, cyp = iso(tx, tz, chip_y)
    s = 17 * scale
    poly([(cxp, cyp - s), (cxp + s, cyp), (cxp, cyp + s), (cxp - s, cyp)], (255, 218, 146, 255), (255, 245, 220, 255), max(1, int(2 * scale)))
    d.ellipse([cxp - 5 * scale, cyp - 5 * scale, cxp + 5 * scale, cyp + 5 * scale], fill=(255, 247, 224, 255))

    # ---------- lamps ----------
    lx, lz = (5.6, 1.1) if wide else (2.4, 1.2)
    bx, by = iso(lx, lz, 0)

    def glow_lamp(dd):
        px, py = iso(lx, lz, 1.9)
        r = 68 * scale
        dd.ellipse([px - r, py - r, px + r, py + r], fill=(255, 196, 110, 125))
        dd.ellipse([px - r * 0.4, py - r * 0.4, px + r * 0.4, py + r * 0.4], fill=(255, 233, 185, 220))
    img = add_glow(img, glow_lamp, 16 * scale, 0.9)
    d = ImageDraw.Draw(img, "RGBA")
    d.ellipse([bx - 12 * scale, by - 7 * scale, bx + 12 * scale, by + 7 * scale], fill=(58, 62, 68, 255))
    d.line([bx, by, iso(lx, lz, 1.72)[0], iso(lx, lz, 1.72)[1]], fill=(20, 26, 34, 255), width=max(3, int(4 * scale)))
    lpx, lpy = iso(lx, lz, 1.95)
    poly([(lpx, lpy - 18 * scale), (lpx + 12 * scale, lpy - 6 * scale), (lpx + 10 * scale, lpy + 10 * scale), (lpx, lpy + 15 * scale), (lpx - 10 * scale, lpy + 10 * scale), (lpx - 12 * scale, lpy - 6 * scale)], (255, 220, 160, 255), (255, 244, 214, 255), max(1, int(2 * scale)))
    d.line([(lpx, lpy - 26 * scale), (lpx, lpy - 16 * scale)], fill=(22, 28, 36, 255), width=max(2, int(3 * scale)))

    # ---------- crates / barrels ----------
    def crate(x, z, size=0.72):
        def box(sx, sz, sy):
            x0, x1 = x - sx / 2, x + sx / 2
            z0, z1 = z - sz / 2, z + sz / 2
            top = [iso(x0, z0, sy), iso(x1, z0, sy), iso(x1, z1, sy), iso(x0, z1, sy)]
            right = [iso(x1, z0, sy), iso(x1, z1, sy), iso(x1, z1, 0), iso(x1, z0, 0)]
            left = [iso(x0, z1, sy), iso(x1, z1, sy), iso(x1, z1, 0), iso(x0, z1, 0)]
            poly(left, (126, 82, 48, 255), (72, 45, 26, 255), 1)
            poly(right, (92, 58, 34, 255), (72, 45, 26, 255), 1)
            poly(top, (196, 139, 86, 255), (120, 78, 43, 255), max(1, int(2 * scale)))
        box(size, size, size)
        # cross straps on top
        top_c = iso(x, z, size)
        for dx in (-0.28, 0.28):
            p0 = iso(x + dx, z - 0.34, size)
            p1 = iso(x + dx, z + 0.34, size)
            d.line([p0, p1], fill=(116, 74, 40, 255), width=max(1, int(2 * scale)))

    crate(2.6, 3.3)
    crate(3.25, 4.05, 0.62)
    if wide:
        crate(9.2, 2.2, 0.78)
    else:
        crate(7.0, 4.2, 0.78)

    def barrel(x, z, height=0.9, radius=0.28):
        cxp, cyp = iso(x, z, 0)
        rx = 19 * scale
        ry = 10 * scale
        hh = height * c
        d.rectangle([cxp - rx, cyp - hh, cxp + rx, cyp], fill=(45, 61, 76, 255))
        d.rectangle([cxp - rx * 0.55, cyp - hh, cxp + rx * 0.1, cyp], fill=(62, 81, 98, 255))
        d.ellipse([cxp - rx, cyp - hh - ry, cxp + rx, cyp - hh + ry], fill=(86, 105, 120, 255), outline=(30, 40, 50, 255), width=max(1, int(1.5 * scale)))
        for k in (0.28, 0.68):
            yy = cyp - hh * k
            d.arc([cxp - rx, yy - ry, cxp + rx, yy + ry], 0, 180, fill=(28, 38, 48, 255), width=max(2, int(3 * scale)))

    barrel(1.05, 2.6)
    barrel(0.5, 3.2, 0.82)
    if wide:
        barrel(9.6, 3.2, 0.95)
    else:
        barrel(6.8, 2.1, 0.9)

    # hazard fire patch
    hx, hz = (4.0, 6.9) if wide else (7.5, 6.2)

    def glow_fire(dd):
        fx, fy = iso(hx, hz, 0.2)
        r = 58 * scale
        dd.ellipse([fx - r, fy - r * 0.55, fx + r, fy + r * 0.55], fill=(255, 104, 40, 90))
        dd.ellipse([fx - r * 0.5, fy - r * 0.3, fx + r * 0.5, fy + r * 0.3], fill=(255, 170, 70, 130))
    img = add_glow(img, glow_fire, 14 * scale, 0.85)
    d = ImageDraw.Draw(img, "RGBA")
    hpx, hpy = iso(hx, hz, 0.25)
    for k, (dx, dh, col) in enumerate([(-0.22, 0.65, (255, 118, 48, 255)), (0.0, 0.95, (255, 176, 76, 255)), (0.2, 0.6, (255, 98, 42, 255))]):
        fx = hpx + dx * a
        fb = iso(hx + dx * 0.5, hz, 0)[1]
        fh = dh * c
        poly([(fx, fb), (fx - 7 * scale, fb - fh * 0.55), (fx + 1 * scale, fb - fh), (fx + 7 * scale, fb - fh * 0.45)], col, (255, 224, 150, 160), 1)

    # ---------- guard ----------
    gpx, gpy = iso(gx, gz, 0)

    def shadow(dd, x, y, rx, ry, alpha=95):
        dd.ellipse([x - rx, y - ry, x + rx, y + ry], fill=(0, 0, 0, alpha))
    shadow(d, gpx, gpy + 2 * scale, 26 * scale, 11 * scale)
    # legs
    d.rectangle([gpx - 12 * scale, gpy - 46 * scale, gpx - 2 * scale, gpy], fill=(48, 58, 70, 255))
    d.rectangle([gpx + 2 * scale, gpy - 46 * scale, gpx + 12 * scale, gpy], fill=(48, 58, 70, 255))
    d.ellipse([gpx - 17 * scale, gpy - 8 * scale, gpx - 1 * scale, gpy + 2 * scale], fill=(30, 38, 48, 255))
    d.ellipse([gpx + 1 * scale, gpy - 8 * scale, gpx + 17 * scale, gpy + 2 * scale], fill=(30, 38, 48, 255))
    # torso
    poly([(gpx - 19 * scale, gpy - 76 * scale), (gpx + 19 * scale, gpy - 76 * scale), (gpx + 15 * scale, gpy - 42 * scale), (gpx - 15 * scale, gpy - 42 * scale)], (104, 122, 142, 255), (38, 48, 60, 255), max(1, int(2 * scale)))
    poly([(gpx - 15 * scale, gpy - 66 * scale), (gpx + 15 * scale, gpy - 66 * scale), (gpx + 13 * scale, gpy - 56 * scale), (gpx - 13 * scale, gpy - 56 * scale)], (175, 58, 52, 255))
    # arm + taser/pistol hint
    d.line([(gpx - 17 * scale, gpy - 68 * scale), (gpx - 30 * scale, gpy - 48 * scale)], fill=(120, 138, 156, 255), width=max(5, int(7 * scale)))
    # head / helmet
    d.ellipse([gpx - 18 * scale, gpy - 106 * scale, gpx + 18 * scale, gpy - 68 * scale], fill=(150, 164, 178, 255), outline=(42, 52, 64, 255), width=max(1, int(2 * scale)))
    d.arc([gpx - 15 * scale, gpy - 104 * scale, gpx + 15 * scale, gpy - 78 * scale], 200, 340, fill=(214, 222, 230, 255), width=max(2, int(3 * scale)))
    d.rectangle([gpx - 11 * scale, gpy - 92 * scale, gpx + 11 * scale, gpy - 86 * scale], fill=(30, 40, 52, 255))
    d.rectangle([gpx - 8 * scale, gpy - 91 * scale, gpx - 2 * scale, gpy - 88 * scale], fill=(255, 92, 74, 255))
    d.rectangle([gpx + 2 * scale, gpy - 91 * scale, gpx + 8 * scale, gpy - 88 * scale], fill=(255, 92, 74, 255))

    # ---------- player agent (hooded, back view) ----------
    ax, az = (3.6, 5.5) if wide else (4.2, 5.4)
    apx, apy = iso(ax, az, 0)

    def glow_agent(dd):
        dd.ellipse([apx - 42 * scale, apy - 82 * scale, apx + 42 * scale, apy + 12 * scale], fill=(30, 170, 120, 46))
    img = add_glow(img, glow_agent, 10 * scale, 0.8)
    d = ImageDraw.Draw(img, "RGBA")
    shadow(d, apx, apy + 3 * scale, 26 * scale, 11 * scale)
    # boots
    d.ellipse([apx - 17 * scale, apy - 8 * scale, apx - 1 * scale, apy + 3 * scale], fill=(52, 38, 28, 255))
    d.ellipse([apx + 1 * scale, apy - 8 * scale, apx + 17 * scale, apy + 3 * scale], fill=(52, 38, 28, 255))
    # cloak
    cloak = [
        (apx - 13 * scale, apy - 50 * scale),
        (apx + 13 * scale, apy - 50 * scale),
        (apx + 32 * scale, apy - 12 * scale),
        (apx + 16 * scale, apy - 4 * scale),
        (apx + 6 * scale, apy - 12 * scale),
        (apx, apy + 2 * scale),
        (apx - 8 * scale, apy - 10 * scale),
        (apx - 20 * scale, apy - 4 * scale),
        (apx - 32 * scale, apy - 14 * scale),
    ]
    poly(cloak, (42, 154, 108, 255), (18, 84, 60, 255), max(1, int(2 * scale)))
    # cloak folds
    d.line([(apx, apy - 46 * scale), (apx, apy + 0 * scale)], fill=(28, 122, 85, 255), width=max(2, int(3 * scale)))
    d.line([(apx - 16 * scale, apy - 40 * scale), (apx - 20 * scale, apy - 8 * scale)], fill=(28, 122, 85, 255), width=max(1, int(2 * scale)))
    d.line([(apx + 16 * scale, apy - 40 * scale), (apx + 21 * scale, apy - 8 * scale)], fill=(28, 122, 85, 255), width=max(1, int(2 * scale)))
    # belt & satchel
    d.line([(apx - 18 * scale, apy - 30 * scale), (apx + 18 * scale, apy - 30 * scale)], fill=(112, 78, 44, 255), width=max(3, int(4 * scale)))
    d.rectangle([apx - 26 * scale, apy - 34 * scale, apx - 11 * scale, apy - 16 * scale], fill=(86, 58, 36, 255), outline=(44, 29, 18, 255), width=1)
    # hood
    d.ellipse([apx - 24 * scale, apy - 92 * scale, apx + 24 * scale, apy - 42 * scale], fill=(52, 190, 130, 255), outline=(16, 78, 56, 255), width=max(1, int(2 * scale)))
    d.ellipse([apx - 15 * scale, apy - 78 * scale, apx + 15 * scale, apy - 50 * scale], fill=(15, 28, 26, 255))
    d.arc([apx - 21 * scale, apy - 88 * scale, apx + 21 * scale, apy - 52 * scale], 205, 335, fill=(108, 228, 168, 255), width=max(2, int(3 * scale)))
    # little shoulder highlight
    d.line([(apx - 12 * scale, apy - 49 * scale), (apx - 28 * scale, apy - 18 * scale)], fill=(75, 208, 148, 180), width=max(1, int(2 * scale)))

    # doorway shadow / veil at back wall gap
    if wide:
        p0 = iso(5, 0.42, 0)
        d.line([p0, iso(5, 0.42, wall_h)], fill=(12, 18, 26, 180), width=max(3, int(5 * scale)))

    # foreground floor vignette darkening
    arr = np.array(img.convert("RGB"), dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w]
    grad = np.clip((yy - h * 0.72) / (h * 0.4), 0.0, 1.0)[..., None]
    arr *= (1.0 - 0.45 * grad)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    return vignette(img, 0.68)


def draw_menu_hero(img: Image.Image) -> Image.Image:
    """Main-menu-only wide illustration (1600x720). The loading illustration is separate."""
    w, h = img.size
    d = ImageDraw.Draw(img, "RGBA")
    scale = w / 1600.0
    a = 50.0 * scale
    b = 24.0 * scale
    c = 50.0 * scale
    cx = w * 0.50
    cy = h * 0.452

    def iso(x: float, z: float, y: float = 0.0) -> tuple[float, float]:
        return (cx + (x - z) * a, cy + (x + z) * b - y * c)

    def poly(points, fill, outline=None, width=1):
        d.polygon(points, fill=fill)
        if outline:
            d.line(points + [points[0]], fill=outline, width=width, joint="curve")

    def shadow(x, z, rx, ry, alpha=95):
        px, py = iso(x, z, 0.0)
        d.ellipse([px - rx, py - ry, px + rx, py + ry], fill=(0, 0, 0, alpha))

    # ---------- floor ----------
    x_max, z_max = 14, 10
    for xi in range(x_max):
        for zi in range(z_max):
            p = [iso(xi, zi), iso(xi + 1, zi), iso(xi + 1, zi + 1), iso(xi, zi + 1)]
            col = FLOOR_A if (xi + zi) % 2 == 0 else FLOOR_B
            d.polygon(p, fill=col)
            d.line(p + [p[0]], fill=FLOOR_LINE, width=max(1, int(1.4 * scale)))

    # ---------- dark doorway portal (back wall) ----------
    door_x0, door_x1 = 5.0, 6.0
    wall_h = 2.65
    p_dark = [
        iso(door_x0, 0.0, 0.0), iso(door_x1, 0.0, 0.0),
        iso(door_x1, 0.0, wall_h), iso(door_x0, 0.0, wall_h),
    ]
    poly(p_dark, (5, 9, 15, 255), (48, 58, 70, 255), max(1, int(2 * scale)))
    for k in range(1, 4):
        f = k / 4.0
        px, py = iso(lerp(door_x0, door_x1, f), 0.0, 0.0)
        d.line([(px, py), iso(lerp(door_x0, door_x1, f), 0.0, wall_h)], fill=(20, 32, 46, 255), width=max(1, int(2 * scale)))
    hx, hz = 5.72, 0.24
    hpx, hpy = iso(hx, hz, 1.35)
    d.ellipse([hpx - 18 * scale, hpy - 18 * scale, hpx + 18 * scale, hpy + 18 * scale], fill=(255, 190, 105, 60))
    d.ellipse([hpx - 8 * scale, hpy - 8 * scale, hpx + 8 * scale, hpy + 8 * scale], fill=(255, 220, 160, 235))
    d.line([(hpx, hpy - 10 * scale), (hpx, hpy - 34 * scale)], fill=(24, 30, 38, 255), width=max(2, int(3 * scale)))

    # ---------- back / right walls ----------
    wall_top = WALL_TOP
    wall_edge = WALL_TOP_EDGE
    right_face = WALL_RIGHT
    left_face = WALL_LEFT

    def wall_along_x(x0, x1, z, hgt=wall_h, skip=None):
        for xi in range(int(x0), int(x1)):
            if skip and skip[0] <= xi < skip[1]:
                continue
            top = [iso(xi, z, hgt), iso(xi + 1, z, hgt), iso(xi + 1, z + 0.42, hgt), iso(xi, z + 0.42, hgt)]
            side = [iso(xi, z + 0.42, hgt), iso(xi + 1, z + 0.42, hgt), iso(xi + 1, z + 0.42, 0), iso(xi, z + 0.42, 0)]
            poly(side, right_face, (46, 50, 58, 255), 1)
            poly(top, wall_top, wall_edge, max(1, int(2 * scale)))
            mid = iso(xi + 0.5, z, hgt)
            d.line([mid, iso(xi + 0.5, z + 0.42, hgt)], fill=(162, 151, 130, 255), width=1)

    def wall_along_z(z0, z1, x, hgt=wall_h):
        for zi in range(int(z0), int(z1)):
            top = [iso(x, zi, hgt), iso(x + 0.42, zi, hgt), iso(x + 0.42, zi + 1, hgt), iso(x, zi + 1, hgt)]
            side = [iso(x + 0.42, zi, hgt), iso(x + 0.42, zi + 1, hgt), iso(x + 0.42, zi + 1, 0), iso(x + 0.42, zi, 0)]
            poly(side, left_face, (68, 70, 74, 255), 1)
            poly(top, wall_top, wall_edge, max(1, int(2 * scale)))

    wall_along_x(0, x_max, 0.0, skip=(int(door_x0), int(door_x1)))
    wall_along_z(0, 6, x_max - 1.0)

    # ---------- dashed stealth route on the floor ----------
    route = [(4.7, 5.25), (3.1, 3.62), (2.05, 6.35)]
    for (ax, az), (bx, bz) in zip(route, route[1:]):
        steps = 26
        for k in range(steps):
            if k % 2:
                continue
            t0 = k / steps
            t1 = (k + 0.55) / steps
            d.line(
                [iso(lerp(ax, bx, t0), lerp(az, bz, t0)), iso(lerp(ax, bx, t1), lerp(az, bz, t1))],
                fill=(102, 226, 204, 95), width=max(2, int(3 * scale)),
            )

    # ---------- extraction ring (left) ----------
    ex, ez = 2.05, 6.35
    ring = [iso(ex + math.cos(t * math.tau / 40) * 0.95, ez + math.sin(t * math.tau / 40) * 0.95) for t in range(41)]
    d.line(ring, fill=(92, 232, 200, 235), width=max(3, int(4 * scale)))
    for k in range(0, 40, 4):
        q0 = iso(ex + math.cos(k * math.tau / 40) * 0.5, ez + math.sin(k * math.tau / 40) * 0.5)
        q1 = iso(ex + math.cos(k * math.tau / 40) * 1.5, ez + math.sin(k * math.tau / 40) * 1.5)
        d.line([q0, q1], fill=(92, 232, 200, 70), width=max(1, int(1.6 * scale)))

    # ---------- guard vision cone (aimed to the right, away from the agent) ----------
    gx, gz = 9.8, 2.9
    aim_x, aim_z = 11.85, 4.75
    ang = math.atan2(aim_z - gz, aim_x - gx)
    half = math.radians(32)
    dist = 4.6
    cone = [iso(gx, gz)]
    for k in range(9):
        a2 = ang - half + (2 * half) * k / 8
        cone.append(iso(gx + math.cos(a2) * dist, gz + math.sin(a2) * dist))
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.polygon(cone, fill=(86, 202, 238, 48))
    for k in range(1, 8):
        a2 = ang - half + (2 * half) * k / 8
        ld.line([iso(gx, gz), iso(gx + math.cos(a2) * dist, gz + math.sin(a2) * dist)], fill=(130, 226, 246, 62), width=max(1, int(1.2 * scale)))
    img = Image.alpha_composite(img, layer)
    d = ImageDraw.Draw(img, "RGBA")

    # ---------- target chip on a pedestal crate ----------
    tx, tz = 3.1, 3.55

    def glow_target(dd):
        px, py = iso(tx, tz, 1.28)
        r = 96 * scale
        dd.ellipse([px - r, py - r * 0.62, px + r, py + r * 0.62], fill=(255, 164, 70, 100))
        dd.ellipse([px - r * 0.5, py - r * 0.34, px + r * 0.5, py + r * 0.34], fill=(255, 212, 130, 155))
    img = add_glow(img, glow_target, 22 * scale, 0.82)
    d = ImageDraw.Draw(img, "RGBA")

    def crate(x, z, size=0.75):
        x0, x1 = x - size / 2, x + size / 2
        z0, z1 = z - size / 2, z + size / 2
        top = [iso(x0, z0, size), iso(x1, z0, size), iso(x1, z1, size), iso(x0, z1, size)]
        right = [iso(x1, z0, size), iso(x1, z1, size), iso(x1, z1, 0), iso(x1, z0, 0)]
        left = [iso(x0, z1, size), iso(x1, z1, size), iso(x1, z1, 0), iso(x0, z1, 0)]
        poly(left, (126, 82, 48, 255), (72, 45, 26, 255), 1)
        poly(right, (92, 58, 34, 255), (72, 45, 26, 255), 1)
        poly(top, (198, 141, 88, 255), (120, 78, 43, 255), max(1, int(2 * scale)))
        for dx in (-0.28 * size, 0.28 * size):
            d.line([iso(x + dx, z - 0.34 * size, size), iso(x + dx, z + 0.34 * size, size)], fill=(116, 74, 40, 255), width=max(1, int(2 * scale)))

    crate(tx, tz, 0.72)
    crate(6.45, 4.75, 0.88)
    crate(7.35, 5.65, 0.66)
    cxp, cyp = iso(tx, tz, 1.42)
    s = 19 * scale
    poly([(cxp, cyp - s), (cxp + s, cyp), (cxp, cyp + s), (cxp - s, cyp)], (255, 220, 150, 255), (255, 246, 222, 255), max(1, int(2 * scale)))
    d.ellipse([cxp - 5 * scale, cyp - 5 * scale, cxp + 5 * scale, cyp + 5 * scale], fill=(255, 247, 224, 255))
    d.ellipse([cxp - 30 * scale, cyp - 17 * scale, cxp + 30 * scale, cyp + 17 * scale], outline=(255, 208, 128, 255), width=max(2, int(3 * scale)))

    # ---------- warm lamp (center) ----------
    lx, lz = 6.75, 1.15
    bx, by = iso(lx, lz, 0)

    def glow_lamp(dd):
        px, py = iso(lx, lz, 1.9)
        r = 82 * scale
        dd.ellipse([px - r, py - r, px + r, py + r], fill=(255, 196, 110, 120))
        dd.ellipse([px - r * 0.38, py - r * 0.38, px + r * 0.38, py + r * 0.38], fill=(255, 233, 185, 215))
    img = add_glow(img, glow_lamp, 18 * scale, 0.9)
    d = ImageDraw.Draw(img, "RGBA")
    d.ellipse([bx - 14 * scale, by - 8 * scale, bx + 14 * scale, by + 8 * scale], fill=(58, 62, 68, 255))
    d.line([bx, by, iso(lx, lz, 1.72)[0], iso(lx, lz, 1.72)[1]], fill=(20, 26, 34, 255), width=max(3, int(4 * scale)))
    lpx, lpy = iso(lx, lz, 1.95)
    poly([(lpx, lpy - 20 * scale), (lpx + 13 * scale, lpy - 7 * scale), (lpx + 11 * scale, lpy + 11 * scale), (lpx, lpy + 17 * scale), (lpx - 11 * scale, lpy + 11 * scale), (lpx - 13 * scale, lpy - 7 * scale)], (255, 222, 164, 255), (255, 244, 214, 255), max(1, int(2 * scale)))
    d.line([(lpx, lpy - 28 * scale), (lpx, lpy - 18 * scale)], fill=(22, 28, 36, 255), width=max(2, int(3 * scale)))

    # ---------- barrels ----------
    def barrel(x, z, height=0.95, radius=0.28):
        px, py = iso(x, z, 0)
        rx = 20 * scale
        ry = 10 * scale
        hh = height * c
        d.rectangle([px - rx, py - hh, px + rx, py], fill=(45, 61, 76, 255))
        d.rectangle([px - rx * 0.55, py - hh, px + rx * 0.1, py], fill=(62, 81, 98, 255))
        d.ellipse([px - rx, py - hh - ry, px + rx, py - hh + ry], fill=(86, 105, 120, 255), outline=(30, 40, 50, 255), width=max(1, int(1.5 * scale)))
        for k in (0.28, 0.68):
            yy = py - hh * k
            d.arc([px - rx, yy - ry, px + rx, yy + ry], 0, 180, fill=(28, 38, 48, 255), width=max(2, int(3 * scale)))

    barrel(12.15, 2.25)
    barrel(12.55, 2.95, 0.86)
    barrel(11.35, 6.15, 0.82)
    crate(11.0, 7.0, 0.8)

    # ---------- guard ----------
    gpx, gpy = iso(gx, gz, 0)
    shadow(gx, gz, 28 * scale, 12 * scale)
    d.rectangle([gpx - 12 * scale, gpy - 46 * scale, gpx - 2 * scale, gpy], fill=(48, 58, 70, 255))
    d.rectangle([gpx + 2 * scale, gpy - 46 * scale, gpx + 12 * scale, gpy], fill=(48, 58, 70, 255))
    d.ellipse([gpx - 17 * scale, gpy - 8 * scale, gpx - 1 * scale, gpy + 2 * scale], fill=(30, 38, 48, 255))
    d.ellipse([gpx + 1 * scale, gpy - 8 * scale, gpx + 17 * scale, gpy + 2 * scale], fill=(30, 38, 48, 255))
    poly([(gpx - 19 * scale, gpy - 76 * scale), (gpx + 19 * scale, gpy - 76 * scale), (gpx + 15 * scale, gpy - 42 * scale), (gpx - 15 * scale, gpy - 42 * scale)], (104, 122, 142, 255), (38, 48, 60, 255), max(1, int(2 * scale)))
    poly([(gpx - 15 * scale, gpy - 66 * scale), (gpx + 15 * scale, gpy - 66 * scale), (gpx + 13 * scale, gpy - 56 * scale), (gpx - 13 * scale, gpy - 56 * scale)], (175, 58, 52, 255))
    d.line([(gpx + 15 * scale, gpy - 68 * scale), (gpx + 28 * scale, gpy - 50 * scale)], fill=(120, 138, 156, 255), width=max(5, int(7 * scale)))
    d.ellipse([gpx - 18 * scale, gpy - 106 * scale, gpx + 18 * scale, gpy - 68 * scale], fill=(150, 164, 178, 255), outline=(42, 52, 64, 255), width=max(1, int(2 * scale)))
    d.arc([gpx - 15 * scale, gpy - 104 * scale, gpx + 15 * scale, gpy - 78 * scale], 200, 340, fill=(214, 222, 230, 255), width=max(2, int(3 * scale)))
    d.rectangle([gpx - 11 * scale, gpy - 92 * scale, gpx + 11 * scale, gpy - 86 * scale], fill=(30, 40, 52, 255))
    d.rectangle([gpx - 8 * scale, gpy - 91 * scale, gpx - 2 * scale, gpy - 88 * scale], fill=(255, 92, 74, 255))
    d.rectangle([gpx + 2 * scale, gpy - 91 * scale, gpx + 8 * scale, gpy - 88 * scale], fill=(255, 92, 74, 255))

    # ---------- player agent (crouched, hooded, sneaking toward the target) ----------
    ax, az = 4.6, 5.25
    apx, apy = iso(ax, az, 0)

    def glow_agent(dd):
        dd.ellipse([apx - 40 * scale, apy - 74 * scale, apx + 40 * scale, apy + 10 * scale], fill=(30, 170, 120, 44))
    img = add_glow(img, glow_agent, 11 * scale, 0.8)
    d = ImageDraw.Draw(img, "RGBA")
    shadow(ax, az, 25 * scale, 10 * scale)
    d.ellipse([apx - 16 * scale, apy - 8 * scale, apx - 1 * scale, apy + 3 * scale], fill=(52, 38, 28, 255))
    d.ellipse([apx + 1 * scale, apy - 8 * scale, apx + 16 * scale, apy + 3 * scale], fill=(52, 38, 28, 255))
    cloak = [
        (apx - 13 * scale, apy - 48 * scale), (apx + 13 * scale, apy - 48 * scale),
        (apx + 30 * scale, apy - 12 * scale), (apx + 15 * scale, apy - 4 * scale),
        (apx + 6 * scale, apy - 11 * scale), (apx, apy + 2 * scale),
        (apx - 8 * scale, apy - 9 * scale), (apx - 19 * scale, apy - 4 * scale),
        (apx - 30 * scale, apy - 14 * scale),
    ]
    poly(cloak, (42, 154, 108, 255), (18, 84, 60, 255), max(1, int(2 * scale)))
    d.line([(apx, apy - 44 * scale), (apx, apy)], fill=(28, 122, 85, 255), width=max(2, int(3 * scale)))
    d.line([(apx - 16 * scale, apy - 38 * scale), (apx - 19 * scale, apy - 8 * scale)], fill=(28, 122, 85, 255), width=max(1, int(2 * scale)))
    d.line([(apx + 16 * scale, apy - 38 * scale), (apx + 20 * scale, apy - 8 * scale)], fill=(28, 122, 85, 255), width=max(1, int(2 * scale)))
    d.line([(apx - 18 * scale, apy - 29 * scale), (apx + 18 * scale, apy - 29 * scale)], fill=(112, 78, 44, 255), width=max(3, int(4 * scale)))
    d.rectangle([apx - 26 * scale, apy - 33 * scale, apx - 11 * scale, apy - 15 * scale], fill=(86, 58, 36, 255), outline=(44, 29, 18, 255), width=1)
    d.ellipse([apx - 23 * scale, apy - 88 * scale, apx + 23 * scale, apy - 40 * scale], fill=(52, 190, 130, 255), outline=(16, 78, 56, 255), width=max(1, int(2 * scale)))
    d.ellipse([apx - 14 * scale, apy - 75 * scale, apx + 14 * scale, apy - 48 * scale], fill=(15, 28, 26, 255))
    d.arc([apx - 20 * scale, apy - 84 * scale, apx + 20 * scale, apy - 49 * scale], 205, 335, fill=(108, 228, 168, 255), width=max(2, int(3 * scale)))
    d.line([(apx - 12 * scale, apy - 47 * scale), (apx - 27 * scale, apy - 17 * scale)], fill=(75, 208, 148, 180), width=max(1, int(2 * scale)))

    # ---------- foreground floor darkening ----------
    arr = np.array(img.convert("RGB"), dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w]
    grad = np.clip((yy - h * 0.74) / (h * 0.42), 0.0, 1.0)[..., None]
    arr *= (1.0 - 0.42 * grad)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    return vignette(img, 0.62)


def main() -> int:
    UI_DIR.mkdir(parents=True, exist_ok=True)
    hero = draw_menu_hero(background(1600, 720))
    hero.save(UI_DIR / "menu_hero.png", optimize=True)
    loading = draw_scene(background(1600, 900), wide=True)
    loading.save(UI_DIR / "loading_art.png", optimize=True)
    print("saved assets/ui/menu_hero.png", hero.size)
    print("saved assets/ui/loading_art.png", loading.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
