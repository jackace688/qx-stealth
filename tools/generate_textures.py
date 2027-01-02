# -*- coding: utf-8 -*-
"""生成 0.5 画面升级用的可平铺贴图（原创，CC0）。
用法：
  python tools/generate_textures.py assets/textures
需要 numpy 与 Pillow。所有贴图都是程序化生成，不含第三方素材。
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


def _noise(n: int, sigma: float, seed: int, sx_scale: float = 1.0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    white = rng.standard_normal((n, n))
    out = _fft_blur(white, sigma, sigma * sx_scale)
    std = float(np.std(out))
    if std < 1e-6:
        return np.zeros((n, n))
    return out / std


def _grid(n: int):
    y, x = np.mgrid[0:n, 0:n]
    return x.astype(np.float32), y.astype(np.float32)


def _seam_darkness(n: int, period: float, width: float) -> np.ndarray:
    """沿 x/y 的周期面板接缝遮罩，值越大越暗。"""
    x, y = _grid(n)
    dx = np.minimum(x % period, period - (x % period))
    dy = np.minimum(y % period, period - (y % period))
    d = np.minimum(dx, dy)
    return np.clip(1.0 - d / max(width, 0.001), 0.0, 1.0)


def _seam_highlight(n: int, period: float, width: float, offset: float = 2.0) -> np.ndarray:
    x, y = _grid(n)
    dx = np.minimum(x % period, period - (x % period))
    dy = np.minimum(y % period, period - (y % period))
    d = np.minimum(dx, dy)
    band = np.abs(d - offset)
    return np.clip(1.0 - band / max(width, 0.001), 0.0, 1.0)


def _rivets(n: int, xs, ys, radius: float = 2.4) -> np.ndarray:
    x, y = _grid(n)
    mask = np.zeros((n, n), dtype=np.float32)
    for cx in xs:
        for cy in ys:
            ddx = np.minimum(np.abs(x - cx), n - np.abs(x - cx))
            ddy = np.minimum(np.abs(y - cy), n - np.abs(y - cy))
            d = np.sqrt(ddx * ddx + ddy * ddy)
            mask = np.maximum(mask, np.clip(1.0 - d / radius, 0.0, 1.0))
    return mask


def _finish(rgb: np.ndarray, w: int, h: int, path: str):
    img = np.clip(rgb, 0.0, 1.0)
    img = (img * 255.0 + 0.5).astype(np.uint8)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(img, "RGB").save(path, optimize=True)
    print(f"saved {path} ({w}x{h}, {os.path.getsize(path)} bytes)")


def make_floor_tiles(n: int = 512) -> np.ndarray:
    low = _noise(n, 28, 1101)
    mid = _noise(n, 9, 1102)
    fine = _noise(n, 1.4, 1103)
    streak = _noise(n, 18, 1104, sx_scale=0.18)
    base = 0.76 + 0.032 * low + 0.022 * mid + 0.012 * fine + 0.014 * streak
    # 细小板缝：每 256px 一条（贴图覆盖 3m，对应 1.5m 的网格）
    seam = _seam_darkness(n, n / 2.0, 3.2)
    edge_hi = _seam_highlight(n, n / 2.0, 2.0, 4.0)
    base = base - 0.18 * seam + 0.055 * edge_hi
    # 轻微大块污渍与擦痕
    blot = np.clip(_noise(n, 62, 1105) * 0.6 + 0.2, 0.0, 1.0)
    base -= 0.035 * blot
    scratch_rng = np.random.default_rng(1106)
    for _ in range(26):
        x0 = int(scratch_rng.integers(0, n))
        y0 = int(scratch_rng.integers(0, n))
        length = int(scratch_rng.integers(18, 70))
        slope = scratch_rng.integers(-1, 2)
        for k in range(length):
            xx = (x0 + k) % n
            yy = (y0 + slope * k) % n
            base[yy, xx] -= 0.035
            if yy + 1 < n:
                base[yy + 1, xx] -= 0.012
    rgb = np.stack([base * 0.98, base * 1.0, base * 1.035], axis=-1)
    return rgb


def make_wall_panel(n: int = 512) -> np.ndarray:
    low = _noise(n, 34, 1201)
    mid = _noise(n, 8, 1202)
    fine = _noise(n, 1.2, 1203)
    streaks = _noise(n, 24, 1204, sx_scale=0.12)
    base = 0.80 + 0.028 * low + 0.018 * mid + 0.010 * fine + 0.018 * streaks
    # 每 256px 一块金属板，横竖接缝
    seam = _seam_darkness(n, n / 2.0, 2.8)
    hi = _seam_highlight(n, n / 2.0, 1.8, 3.6)
    base = base - 0.17 * seam + 0.055 * hi
    # 每块板四角铆钉
    off = 16
    coords = [off, n / 2 - off, n / 2 + off, n - off]
    riv = _rivets(n, coords, coords, 2.1)
    base = base - 0.21 * riv + 0.03 * np.roll(riv, 1, axis=1)
    # 少量竖向水渍
    drip = _noise(n, 11, 1205, sx_scale=0.35)
    base -= 0.028 * np.clip(drip, 0.0, 3.0)
    rgb = np.stack([base * 0.98, base * 1.0, base * 1.03], axis=-1)
    return rgb


def make_wall_top(n: int = 512) -> np.ndarray:
    low = _noise(n, 30, 1301)
    fine = _noise(n, 1.3, 1302)
    base = 0.875 + 0.024 * low + 0.010 * fine
    seam = _seam_darkness(n, n / 2.0, 2.4)
    hi = _seam_highlight(n, n / 2.0, 1.6, 3.2)
    base = base - 0.13 * seam + 0.045 * hi
    # 低调的防滑菱形压纹
    x, y = _grid(n)
    pitch = 64.0
    u = ((x + y) % pitch) - pitch * 0.5
    v = ((x - y) % pitch) - pitch * 0.5
    diamond = np.exp(-((u / 9.0) ** 2 + (v / 3.0) ** 2))
    base += 0.025 * diamond - 0.012
    coords = [14, n - 14, n / 2 - 14, n / 2 + 14]
    riv = _rivets(n, coords, [n / 2 - 14, n / 2 + 14, 14, n - 14], 2.0)
    base -= 0.18 * riv
    rgb = np.stack([base * 0.99, base * 1.0, base * 1.02], axis=-1)
    return rgb


def make_crate_wood(n: int = 512) -> np.ndarray:
    # 中性偏暖的灰度木纹：实际颜色由材质 albedo_color 染色
    grain_a = _noise(n, 2.2, 1401, sx_scale=14.0)
    grain_b = _noise(n, 5.0, 1402, sx_scale=7.0)
    low = _noise(n, 40, 1403)
    base = 0.83 + 0.035 * low + 0.024 * grain_a + 0.020 * grain_b
    x, y = _grid(n)
    plank_h = n / 4.0
    in_plank = y % plank_h
    # 每块木板单独一点明暗
    plank_index = (y // plank_h).astype(int)
    rng = np.random.default_rng(1404)
    plank_tone = rng.uniform(-0.035, 0.035, size=4)
    for i in range(4):
        mask = plank_index == i
        base[mask] += plank_tone[i]
    gap = np.clip(1.0 - np.minimum(in_plank, plank_h - in_plank) / 2.6, 0.0, 1.0)
    base -= 0.22 * gap
    hi = np.clip(1.0 - np.abs(in_plank - 5.0) / 2.0, 0.0, 1.0)
    base += 0.04 * hi
    # 钉头
    xs = [24, n - 24, n / 2 - 20, n / 2 + 20]
    ys = [plank_h * 0.5, n - plank_h * 0.5, plank_h * 1.5, n - plank_h * 1.5]
    base -= 0.20 * _rivets(n, xs, ys, 2.4)
    rgb = np.stack([base * 1.02, base * 0.97, base * 0.88], axis=-1)
    return rgb


def make_metal_drum(n: int = 512) -> np.ndarray:
    low = _noise(n, 30, 1501)
    streak = _noise(n, 16, 1502, sx_scale=0.10)
    fine = _noise(n, 1.2, 1503)
    base = 0.82 + 0.03 * low + 0.028 * streak + 0.012 * fine
    # 横向加强箍位置的轻微色差
    x, y = _grid(n)
    band = np.abs(y % 128.0 - 64.0)
    base += 0.012 * np.cos(band / 64.0 * np.pi)
    # 铁锈/污渍（偏暖的斑块）
    rust = np.clip(_noise(n, 18, 1504) * 0.7 - 0.15, 0.0, 1.0)
    rgb = np.stack([
        base * 1.02 + 0.08 * rust,
        base * 0.99 + 0.02 * rust,
        base * 0.94 - 0.04 * rust,
    ], axis=-1)
    return rgb


def make_metal_door(n: int = 512) -> np.ndarray:
    low = _noise(n, 30, 1601)
    streak = _noise(n, 18, 1602, sx_scale=0.08)
    fine = _noise(n, 1.2, 1603)
    base = 0.81 + 0.028 * low + 0.024 * streak + 0.012 * fine
    # 双开门的中缝与上下横档
    x, y = _grid(n)
    vertical = np.clip(np.abs(x - n * 0.5), 0.0, None)
    middle_seam = np.clip(1.0 - vertical / 2.6, 0.0, 1.0)
    border = np.minimum(np.minimum(x, n - x), np.minimum(y, n - y))
    edge_seam = np.clip(1.0 - border / 3.0, 0.0, 1.0)
    base = base - 0.18 * middle_seam - 0.11 * edge_seam + 0.035 * edge_seam
    # 上下横档凹槽
    for yy in (n * 0.22, n * 0.78):
        d = np.abs(y - yy)
        base -= 0.10 * np.clip(1.0 - d / 2.2, 0.0, 1.0)
        base += 0.035 * np.clip(1.0 - np.abs(d - 4.0) / 2.0, 0.0, 1.0)
    riv = _rivets(n, [26, n - 26, n / 2 - 18, n / 2 + 18], [26, n - 26, n * 0.22, n * 0.78], 2.2)
    base -= 0.18 * riv
    rgb = np.stack([base * 0.98, base * 1.0, base * 1.035], axis=-1)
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
