# -*- coding: utf-8 -*-
"""生成 0.5 画面升级用的可平铺贴图（原创，CC0）。
用法：
  python tools/generate_textures.py assets/textures
需要 numpy 与 Pillow。所有贴图都是程序化生成，不含第三方素材。
风格参考：暖灰石砌墙面、浅色石质压顶、深色石板地面、木箱、铁质油桶与金属柜门。
"""

import os
import sys

import numpy as np
from PIL import Image


def _fft_blur(arr: np.ndarray, sx: float, sy: float) -> np.ndarray:
    """对正方形数组做周期（可平铺）高斯模糊。"""
    n = arr.shape[0]
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    kernel = np.exp(-2.0 * np.pi * np.pi * ((fx * sx) ** 2 + (fy * sy) ** 2))
    out = np.real(np.fft.ifft2(np.fft.fft2(arr) * kernel))
    return out


def _noise(n: int, sigma: float, seed: int, sx_scale: float = 1.0, sy_scale: float = 1.0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    white = rng.standard_normal((n, n))
    out = _fft_blur(white, sigma * sx_scale, sigma * sy_scale)
    std = float(np.std(out))
    if std < 1e-6:
        return np.zeros((n, n))
    return out / std


def _grid(n: int):
    y, x = np.mgrid[0:n, 0:n]
    return x.astype(np.float32), y.astype(np.float32)


def _wrap_dist(value: np.ndarray, center: float, n: float) -> np.ndarray:
    delta = np.abs(value - center)
    return np.minimum(delta, n - delta)


def _periodic_discs(n: int, centers, radius: float, softness: float = 1.0) -> np.ndarray:
    x, y = _grid(n)
    mask = np.zeros((n, n), dtype=np.float32)
    for cx, cy, r_scale in centers:
        dx = _wrap_dist(x, cx, n)
        dy = _wrap_dist(y, cy, n)
        d = np.sqrt(dx * dx + dy * dy)
        mask = np.maximum(mask, np.clip((radius * r_scale - d) / max(softness, 0.001), 0.0, 1.0))
    return mask


def _finish(rgb: np.ndarray, w: int, h: int, path: str):
    img = np.clip(rgb, 0.0, 1.0)
    img = (img * 255.0 + 0.5).astype(np.uint8)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(img, "RGB").save(path, optimize=True)
    print(f"saved {path} ({w}x{h}, {os.path.getsize(path)} bytes)")


def _ashlar_layout(x: np.ndarray, y: np.ndarray, n: int, rows: int, cols: int):
    """返回石块局部坐标（u,v）、石块行列号与边缘统计（支持错缝平铺）。"""
    bh = n // rows
    bw = n // cols
    row = (np.floor(y / bh).astype(np.int32)) % rows
    offset = (row % 2) * (bw * 0.5)
    if cols % 2 != 0:
        offset = np.zeros_like(offset)
    xs = np.mod(x + offset, n)
    col = (np.floor(xs / bw).astype(np.int32)) % cols
    u = np.mod(xs, bw)
    v = np.mod(y, bh)
    return u, v, col, row, bw, bh


def make_floor_tiles(n: int = 512) -> np.ndarray:
    x, y = _grid(n)
    low = _noise(n, 46, 1101)
    mid = _noise(n, 14, 1102)
    fine = _noise(n, 1.5, 1103)
    vein = _noise(n, 26, 1104, sx_scale=4.2, sy_scale=0.55)
    vein2 = _noise(n, 18, 1105, sx_scale=0.5, sy_scale=4.5)

    tile = n // 2.0
    u = np.mod(x, tile)
    v = np.mod(y, tile)
    tile_x = (np.floor(x / tile).astype(np.int32)) % 2
    tile_y = (np.floor(y / tile).astype(np.int32)) % 2

    base = 0.46 + 0.026 * low + 0.020 * mid + 0.010 * fine
    base += 0.020 * vein + 0.014 * vein2
    tones = [[0.020, -0.022], [-0.018, 0.012]]
    for ty in range(2):
        for tx in range(2):
            base[tile_y == ty & (tile_x == tx)] += tones[ty][tx]

    du = np.minimum(u, tile - u)
    dv = np.minimum(v, tile - v)
    d = np.minimum(du, dv)
    grout = np.clip(1.0 - d / 3.6, 0.0, 1.0)
    # 石板边缘的倒角：左/上受光，右/下压暗
    top_hi = np.exp(-((v - 5.0) / 3.2) ** 2)
    left_hi = np.exp(-((u - 5.0) / 3.2) ** 2)
    bottom_sh = np.exp(-((tile - v - 5.0) / 3.6) ** 2)
    right_sh = np.exp(-((tile - u - 5.0) / 3.6) ** 2)
    bevel = 0.055 * (top_hi + left_hi) - 0.070 * (bottom_sh + right_sh)
    base = base + bevel * (1.0 - grout)
    base = base * (1.0 - grout) + 0.115 * grout

    # 少量划痕与磨损
    scratch_rng = np.random.default_rng(1106)
    scratch = np.zeros((n, n), dtype=np.float32)
    for _ in range(18):
        x0 = int(scratch_rng.integers(0, n))
        y0 = int(scratch_rng.integers(0, n))
        length = int(scratch_rng.integers(16, 54))
        slope = int(scratch_rng.integers(-1, 2))
        for k in range(length):
            xx = (x0 + k) % n
            yy = (y0 + slope * k) % n
            scratch[yy, xx] += 1.0
    scratch = np.clip(_fft_blur(scratch, 0.5, 0.5), 0.0, 1.0)
    base += 0.028 * scratch

    rgb = np.stack([base * 0.93, base * 0.985, base * 1.065], axis=-1)
    return rgb


def make_wall_panel(n: int = 512) -> np.ndarray:
    x, y = _grid(n)
    low = _noise(n, 48, 1201)
    mid = _noise(n, 15, 1202)
    fine = _noise(n, 1.5, 1203)
    streaks = _noise(n, 24, 1204, sx_scale=0.22)
    pitting = _noise(n, 2.6, 1205)

    u, v, col, row, bw, bh = _ashlar_layout(x, y, n, rows=2, cols=2)
    base = 0.745 + 0.032 * low + 0.022 * mid + 0.012 * fine + 0.014 * streaks
    # 每块石料明暗与冷暖略有不同，避免整墙平铺感
    tones = [[0.030, -0.035], [-0.020, 0.015]]
    warm = [[0.020, -0.018], [-0.010, 0.024]]
    for r in range(2):
        for c in range(2):
            mask = (row == r) & (col == c)
            base[mask] += tones[r][c]
            base[mask] += 0.0  # 预留：若需额外整体明暗可在此调整

    du = np.minimum(u, bw - u)
    dv = np.minimum(v, bh - v)
    d = np.minimum(du, dv)
    joint = np.clip(1.0 - d / 4.2, 0.0, 1.0)
    # 石缝内暗、外缘受光，块面左上高光、右下压暗
    lip = np.exp(-((d - 6.5) / 2.2) ** 2)
    top_hi = np.exp(-((v - 5.0) / 3.0) ** 2)
    left_hi = np.exp(-((u - 5.0) / 3.0) ** 2)
    bottom_sh = np.exp(-((bh - v - 5.0) / 3.8) ** 2)
    right_sh = np.exp(-((bw - u - 5.0) / 3.8) ** 2)
    base = base + (0.030 * lip + 0.060 * top_hi + 0.055 * left_hi) * (1.0 - joint)
    base = base - (0.085 * bottom_sh + 0.085 * right_sh) * (1.0 - joint)
    # 石面轻微凹坑与斑驳
    base -= 0.030 * np.clip(pitting - 0.9, 0.0, 2.5)
    base = base * (1.0 - joint) + 0.275 * joint

    rgb = np.stack([
        base * 1.035 + warm[0][0] * 0.0,
        base * 0.985,
        base * 0.905,
    ], axis=-1)
    return rgb


def make_wall_top(n: int = 512) -> np.ndarray:
    x, y = _grid(n)
    low = _noise(n, 40, 1301)
    fine = _noise(n, 1.4, 1302)
    mid = _noise(n, 9, 1303)
    u, v, col, row, bw, bh = _ashlar_layout(x, y, n, rows=2, cols=2)
    base = 0.82 + 0.026 * low + 0.015 * mid + 0.008 * fine
    tones = [[0.018, -0.018], [-0.012, 0.014]]
    for r in range(2):
        for c in range(2):
            base[(row == r) & (col == c)] += tones[r][c]
    du = np.minimum(u, bw - u)
    dv = np.minimum(v, bh - v)
    d = np.minimum(du, dv)
    joint = np.clip(1.0 - d / 4.0, 0.0, 1.0)
    lip = np.exp(-((d - 6.0) / 2.0) ** 2)
    top_hi = np.exp(-((v - 5.0) / 3.0) ** 2)
    left_hi = np.exp(-((u - 5.0) / 3.0) ** 2)
    bottom_sh = np.exp(-((bh - v - 5.0) / 4.0) ** 2)
    right_sh = np.exp(-((bw - u - 5.0) / 4.0) ** 2)
    base = base + (0.028 * lip + 0.050 * top_hi + 0.050 * left_hi) * (1.0 - joint)
    base = base - (0.070 * bottom_sh + 0.070 * right_sh) * (1.0 - joint)
    base = base * (1.0 - joint) + 0.30 * joint
    rgb = np.stack([base * 1.030, base * 0.985, base * 0.910], axis=-1)
    return rgb


def make_crate_wood(n: int = 512) -> np.ndarray:
    x, y = _grid(n)
    low = _noise(n, 44, 1401)
    grain = _noise(n, 2.0, 1402, sx_scale=18.0, sy_scale=1.0)
    grain2 = _noise(n, 5.5, 1403, sx_scale=7.0, sy_scale=0.8)
    fine = _noise(n, 1.2, 1404)

    plank_h = n / 4.0
    v = np.mod(y, plank_h)
    plank_index = (np.floor(y / plank_h).astype(np.int32)) % 4
    tones = [-0.030, 0.020, -0.012, 0.028]
    base = 0.62 + 0.035 * low + 0.045 * grain + 0.028 * grain2 + 0.012 * fine
    for i in range(4):
        base[plank_index == i] += tones[i]

    gap = np.clip(1.0 - np.minimum(v, plank_h - v) / 2.8, 0.0, 1.0)
    lip = np.exp(-((np.minimum(v, plank_h - v) - 4.5) / 2.0) ** 2)
    top_hi = np.exp(-((v - 4.0) / 3.0) ** 2)
    bottom_sh = np.exp(-((plank_h - v - 4.0) / 3.4) ** 2)
    base = base + 0.045 * lip + 0.035 * top_hi - 0.055 * bottom_sh
    base = base * (1.0 - gap) + 0.14 * gap

    # 木节
    knots = _periodic_discs(n, [(150.0, 74.0, 1.0), (392.0, 332.0, 0.8), (286.0, 203.0, 0.55)], 7.0, 3.5)
    ring = _periodic_discs(n, [(150.0, 74.0, 1.0), (392.0, 332.0, 0.8), (286.0, 203.0, 0.55)], 3.2, 2.0)
    base -= 0.075 * knots
    base -= 0.030 * ring

    # 钉头（沿板两端）
    nail_centers = []
    for yy in (plank_h * 0.5, plank_h * 1.5, plank_h * 2.5, plank_h * 3.5):
        nail_centers.append((26.0, yy, 1.0))
        nail_centers.append((n - 26.0, yy, 1.0))
    nails = _periodic_discs(n, nail_centers, 3.0, 1.2)
    nail_hi = _periodic_discs(n, [(cx - 1.0, cy - 1.0, 1.0) for cx, cy, _ in nail_centers], 1.2, 1.0)
    base = base - 0.16 * nails + 0.055 * nail_hi

    base = np.clip(base, 0.05, 0.95)
    rgb = np.stack([
        base * 1.05 + 0.035,
        base * 0.80 + 0.010,
        base * 0.56 - 0.005,
    ], axis=-1)
    return rgb


def make_metal_drum(n: int = 512) -> np.ndarray:
    x, y = _grid(n)
    low = _noise(n, 36, 1501)
    streak = _noise(n, 20, 1502, sx_scale=0.10, sy_scale=1.0)
    fine = _noise(n, 1.2, 1503)
    base = 0.58 + 0.035 * low + 0.040 * streak + 0.012 * fine

    # 上下缘较暗、带磨损
    edge = np.minimum(y, n - y)
    edge_dark = np.clip(1.0 - edge / 26.0, 0.0, 1.0)
    base -= 0.085 * edge_dark

    # 锈斑/油污（不规则暖色斑块）
    rust_noise = _noise(n, 20, 1504, sx_scale=1.0, sy_scale=0.7)
    rust = np.clip(rust_noise * 0.7 - 0.15, 0.0, 1.0)
    rust2 = np.clip(_noise(n, 9, 1505) * 0.5 - 0.3, 0.0, 1.0)
    rust = np.clip(rust + rust2 * 0.6, 0.0, 1.0)
    base = base - 0.12 * rust

    r = base * 0.98 + 0.20 * rust
    g = base * 0.99 + 0.075 * rust
    b = base * 1.02 - 0.055 * rust
    rgb = np.stack([r, g, b], axis=-1)
    return rgb


def make_metal_door(n: int = 512) -> np.ndarray:
    x, y = _grid(n)
    low = _noise(n, 34, 1601)
    streak = _noise(n, 18, 1602, sx_scale=0.12, sy_scale=1.0)
    fine = _noise(n, 1.2, 1603)
    base = 0.48 + 0.030 * low + 0.035 * streak + 0.012 * fine

    # 双开门中缝、四周门框凹槽
    middle = np.clip(1.0 - _wrap_dist(x, n * 0.5, n) / 2.8, 0.0, 1.0)
    border_x = np.minimum(x, n - x)
    border_y = np.minimum(y, n - y)
    border = np.minimum(border_x, border_y)
    frame = np.clip(1.0 - border / 3.6, 0.0, 1.0)
    frame_lip = np.exp(-((border - 7.0) / 2.2) ** 2)
    base = base - 0.16 * middle + 0.035 * np.exp(-((_wrap_dist(x, n * 0.5, n) - 4.0) / 2.0) ** 2)
    base = base - 0.14 * frame + 0.035 * frame_lip

    # 上下横档凹槽
    for yy in (n * 0.24, n * 0.76):
        d = _wrap_dist(y, yy, n)
        line = np.clip(1.0 - d / 2.4, 0.0, 1.0)
        lip = np.exp(-((d - 4.5) / 2.0) ** 2)
        base -= 0.105 * line
        base += 0.032 * lip

    # 铆钉与螺钉
    rivet_centers = []
    for cx in (30.0, n - 30.0, n * 0.5 - 22.0, n * 0.5 + 22.0):
        for cy in (30.0, n - 30.0, n * 0.24, n * 0.76, n * 0.5):
            rivet_centers.append((cx, cy, 1.0))
    riv = _periodic_discs(n, rivet_centers, 3.2, 1.5)
    riv_hi = _periodic_discs(n, [(cx - 1.0, cy - 1.0, 1.0) for cx, cy, _ in rivet_centers], 1.3, 1.0)
    base = base - 0.17 * riv + 0.055 * riv_hi

    # 轻微划痕
    scratch_rng = np.random.default_rng(1604)
    scratch = np.zeros((n, n), dtype=np.float32)
    for _ in range(14):
        x0 = int(scratch_rng.integers(0, n))
        y0 = int(scratch_rng.integers(0, n))
        length = int(scratch_rng.integers(20, 60))
        for k in range(length):
            scratch[(y0 + k) % n, x0 % n] += 1.0
    scratch = np.clip(_fft_blur(scratch, 0.5, 0.5), 0.0, 1.0)
    base += 0.025 * scratch

    rgb = np.stack([
        base * 0.93 + 0.012,
        base * 0.96 + 0.010,
        base * 1.02 + 0.010,
    ], axis=-1)
    return rgb


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "assets/textures"
    files = {
        "floor_tiles.png": make_floor_tiles(512),
        "wall_panel.png": make_wall_panel(512),
        "wall_top.png": make_wall_top(512),
        "crate_wood.png": make_crate_wood(512),
        "metal_drum.png": make_metal_drum(512),
        "metal_door.png": make_metal_door(512),
    }
    for name, rgb in files.items():
        _finish(rgb, rgb.shape[1], rgb.shape[0], os.path.join(out_dir, name))


if __name__ == "__main__":
    main()
