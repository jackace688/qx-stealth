#!/usr/bin/env python3
"""程序合成 0.5 原创音效与背景音乐（CC0，项目专属，不依赖外部音频素材）。

用法（在项目根目录）：
    python tools/generate_audio.py

输出：
    assets/audio/sfx/*.wav   单声道 16-bit / 22050Hz 短音效
    assets/audio/music/*.wav 单声道 16-bit / 22050Hz 循环氛围乐（约 20 秒）

生成结果为程序合成，可作为项目原创素材以 CC0 发布；单独提交 PNG/WAV。
"""
from __future__ import annotations

import sys
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
MUSIC_DIR = ROOT / "assets" / "audio" / "music"
SR = 22050


def t_axis(duration: float) -> np.ndarray:
    return np.arange(int(round(duration * SR)), dtype=np.float64) / SR


def envelope(duration: float, attack: float = 0.004, release: float = 0.05) -> np.ndarray:
    n = int(round(duration * SR))
    env = np.ones(n, dtype=np.float64)
    a = max(1, min(n, int(round(attack * SR))))
    r = max(1, min(n, int(round(release * SR))))
    env[:a] *= np.linspace(0.0, 1.0, a)
    env[-r:] *= np.linspace(1.0, 0.0, r)
    return env


def sine(freq, duration: float, phase: float = 0.0) -> np.ndarray:
    return np.sin(2.0 * np.pi * freq * t_axis(duration) + phase)


def sweep(f0: float, f1: float, duration: float, logarithmic: bool = True) -> np.ndarray:
    t = t_axis(duration)
    if logarithmic:
        freq = f0 * (f1 / f0) ** (t / duration)
    else:
        freq = f0 + (f1 - f0) * (t / duration)
    return np.sin(2.0 * np.pi * np.cumsum(freq) / SR)


def noise(duration: float, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    return rng.uniform(-1.0, 1.0, int(round(duration * SR)))


def lowpass(samples: np.ndarray, cutoff: float) -> np.ndarray:
    """FFT 低通（频率响应平滑），足够做短音效/氛围素材。"""
    spectrum = np.fft.rfft(samples)
    freqs = np.fft.rfftfreq(samples.size, 1.0 / SR)
    response = 1.0 / (1.0 + (freqs / max(cutoff, 1.0)) ** 4)
    return np.fft.irfft(spectrum * response, n=samples.size)


def highpass(samples: np.ndarray, cutoff: float) -> np.ndarray:
    spectrum = np.fft.rfft(samples)
    freqs = np.fft.rfftfreq(samples.size, 1.0 / SR)
    response = 1.0 - 1.0 / (1.0 + (freqs / max(cutoff, 1.0)) ** 4)
    return np.fft.irfft(spectrum * response, n=samples.size)


def mix(parts: list[tuple[np.ndarray, float, float]]) -> np.ndarray:
    """parts: (samples, start_seconds, gain)。"""
    length = 0
    for samples, start, _gain in parts:
        length = max(length, int(round(start * SR)) + samples.size)
    out = np.zeros(length + 1, dtype=np.float64)
    for samples, start, gain in parts:
        offset = int(round(start * SR))
        out[offset:offset + samples.size] += samples * gain
    return out[:-1]


def pad_to(samples: np.ndarray, duration: float) -> np.ndarray:
    n = int(round(duration * SR))
    if samples.size >= n:
        return samples[:n]
    out = np.zeros(n, dtype=np.float64)
    out[:samples.size] = samples
    return out


def normalize(samples: np.ndarray, peak: float = 0.88) -> np.ndarray:
    maximum = float(np.max(np.abs(samples))) if samples.size else 0.0
    if maximum <= 1e-9:
        return samples
    return samples * (peak / maximum)


def save_wav(path: Path, samples: np.ndarray, peak: float = 0.88) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = np.clip(normalize(samples, peak), -1.0, 1.0)
    pcm = (data * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SR)
        handle.writeframes(pcm.tobytes())


def footstep(duration: float, thump_freq: float, noise_cutoff: float, seed: int, brightness: float) -> np.ndarray:
    n = int(round(duration * SR))
    t = np.arange(n, dtype=np.float64) / SR
    thump = np.sin(2.0 * np.pi * thump_freq * t * (1.0 - 0.35 * t / max(duration, 1e-6)))
    thump *= np.exp(-t * (18.0 if brightness > 0.5 else 12.0))
    grit = lowpass(noise(duration, seed), noise_cutoff)
    grit = highpass(grit, 60.0) * np.exp(-t * 26.0)
    return normalize((thump * 0.8 + grit * brightness) * envelope(duration, 0.002, 0.03), 0.8)


def make_sfx() -> dict[str, np.ndarray]:
    out: dict[str, np.ndarray] = {}

    out["footstep_walk"] = footstep(0.17, 82.0, 1300.0, 11, 0.55)
    out["footstep_sprint"] = footstep(0.15, 110.0, 2600.0, 12, 0.9)
    out["footstep_crouch"] = footstep(0.11, 68.0, 650.0, 13, 0.28)

    # 警觉：轻柔双音上行
    s = mix([
        (sine(620.0, 0.14) * envelope(0.14, 0.008, 0.06), 0.0, 0.55),
        (sine(840.0, 0.16) * envelope(0.16, 0.008, 0.08), 0.12, 0.5),
    ])
    out["suspicious"] = pad_to(s, 0.34)

    # 发现：尖锐报警双脉冲
    def alert_tone(freq: float, dur: float) -> np.ndarray:
        return (sine(freq, dur) * 0.6 + sine(freq * 2.0, dur) * 0.22) * envelope(dur, 0.003, 0.05)

    s = mix([
        (alert_tone(1180.0, 0.13), 0.0, 0.9),
        (alert_tone(1480.0, 0.2), 0.13, 0.9),
        (noise(0.14, 21) * envelope(0.14, 0.002, 0.08), 0.0, 0.25),
    ])
    out["discovered"] = pad_to(s, 0.42)

    # 追击：急促紧迫的脉冲
    pulse = mix([
        (sweep(520.0, 760.0, 0.16) * envelope(0.16, 0.004, 0.04), 0.0, 0.85),
        (sweep(760.0, 520.0, 0.16) * envelope(0.16, 0.004, 0.04), 0.16, 0.8),
        (sweep(520.0, 760.0, 0.16) * envelope(0.16, 0.004, 0.04), 0.32, 0.85),
        (sweep(880.0, 1320.0, 0.22) * envelope(0.22, 0.004, 0.08), 0.48, 0.8),
    ])
    out["chase"] = pulse

    # 搜索：低沉回响
    s = sweep(520.0, 310.0, 0.45) * envelope(0.45, 0.02, 0.2)
    echo = np.zeros(int(round(0.70 * SR)))
    echo[:s.size] += s * 0.8
    delay = int(round(0.11 * SR))
    echo[delay:delay + s.size] += s * 0.35
    delay2 = int(round(0.22 * SR))
    echo[delay2:delay2 + s.size] += s * 0.18
    out["search"] = echo

    # 升星：上行四音
    notes = [523.25, 659.25, 783.99, 1046.5]
    parts = []
    for index, freq in enumerate(notes):
        tone = (sine(freq, 0.18) * 0.75 + sine(freq * 2.0, 0.18) * 0.18) * envelope(0.18, 0.004, 0.12)
        parts.append((tone, index * 0.11, 0.8))
    out["wanted_up"] = pad_to(mix(parts), 0.62)

    # 消星：下行四音
    notes = [1046.5, 783.99, 659.25, 523.25]
    parts = []
    for index, freq in enumerate(notes):
        tone = sine(freq, 0.22) * envelope(0.22, 0.006, 0.15)
        parts.append((tone, index * 0.13, 0.72))
    out["wanted_clear"] = pad_to(mix(parts), 0.78)

    # 电击器：电流嗡鸣+噼啪
    dur = 0.42
    t = t_axis(dur)
    buzz = np.sign(np.sin(2.0 * np.pi * 118.0 * t)) * 0.35 + sine(236.0, dur) * 0.25
    crackle = highpass(noise(dur, 31), 1200.0)
    gate = (np.sin(2.0 * np.pi * 27.0 * t) > -0.2).astype(np.float64)
    gate = np.convolve(gate, np.ones(48) / 48.0, mode="same")
    s = (buzz + crackle * 0.55) * gate * envelope(dur, 0.004, 0.1)
    out["taser"] = s

    # 消音手枪：短促低频闷响+机械轻响
    t = t_axis(0.24)
    thump = np.sin(2.0 * np.pi * (160.0 * np.exp(-t * 8.0) + 55.0) * t) * np.exp(-t * 26.0)
    click = highpass(noise(0.24, 41), 1600.0) * np.exp(-t * 55.0)
    s = (thump * 0.95 + click * 0.4) * envelope(0.24, 0.001, 0.05)
    out["pistol"] = s

    # 地雷爆炸：低频轰鸣+碎裂
    dur = 0.72
    t = t_axis(dur)
    boom = (np.sin(2.0 * np.pi * (75.0 * np.exp(-t * 4.0) + 32.0) * t) * np.exp(-t * 5.5))
    blast = lowpass(noise(dur, 51), 900.0) * np.exp(-t * 7.5)
    crack = highpass(noise(dur, 52), 1800.0) * np.exp(-t * 18.0)
    s = (boom * 0.9 + blast * 0.8 + crack * 0.25) * envelope(dur, 0.002, 0.18)
    out["explosion"] = s

    # 扔石子：空气掠过
    dur = 0.24
    t = t_axis(dur)
    whoosh = lowpass(noise(dur, 61), 1800.0) * np.sin(np.pi * t / dur) ** 1.5
    s = whoosh * 0.8 + sweep(220.0, 520.0, dur) * np.sin(np.pi * t / dur) * 0.15
    out["stone_throw"] = s

    # 石子落地：两声短促敲击
    def clack(freq: float, dur2: float, seed: int) -> np.ndarray:
        tt = t_axis(dur2)
        body = np.sin(2.0 * np.pi * freq * tt) * np.exp(-tt * 55.0)
        rattle = highpass(noise(dur2, seed), 1200.0) * np.exp(-tt * 80.0)
        return body * 0.8 + rattle * 0.5

    out["stone_land"] = pad_to(mix([(clack(780.0, 0.11, 71), 0.0, 0.8), (clack(590.0, 0.12, 72), 0.075, 0.6)]), 0.26)

    # 石子/一般拾取
    parts = []
    for freq, start in [(880.0, 0.0), (1174.7, 0.06)]:
        tone = sine(freq, 0.16) * envelope(0.16, 0.004, 0.1)
        parts.append((tone, start, 0.7))
    out["pickup"] = pad_to(mix(parts), 0.28)

    # 装备拾取
    parts = []
    for freq, start in [(587.3, 0.0), (880.0, 0.08), (1174.7, 0.16)]:
        tone = (sine(freq, 0.2) * 0.75 + sine(freq * 2.0, 0.2) * 0.12) * envelope(0.2, 0.004, 0.12)
        parts.append((tone, start, 0.72))
    out["pickup_equipment"] = pad_to(mix(parts), 0.44)

    # 进柜/出柜
    dur = 0.3
    t = t_axis(dur)
    thud = np.sin(2.0 * np.pi * (95.0 * np.exp(-t * 5.0) + 45.0) * t) * np.exp(-t * 22.0)
    creak = sweep(340.0, 210.0, 0.22) * np.sin(np.pi * t[: int(round(0.22 * SR))] / 0.22) * 0.16
    out["hide"] = pad_to(mix([(thud, 0.0, 0.9), (creak, 0.03, 0.6), (lowpass(noise(0.18, 81), 600.0) * np.exp(-t_axis(0.18) * 25.0), 0.0, 0.25)]), 0.34)
    out["unhide"] = pad_to(mix([(sweep(180.0, 320.0, 0.16) * envelope(0.16, 0.005, 0.08), 0.0, 0.6), (lowpass(noise(0.2, 82), 900.0) * np.exp(-t_axis(0.2) * 20.0), 0.02, 0.4)]), 0.26)

    # 眩晕
    dur = 0.58
    t = t_axis(dur)
    wobble = np.sin(2.0 * np.pi * (620.0 - 190.0 * t) * t + 2.4 * np.sin(2.0 * np.pi * 9.0 * t))
    out["stun"] = wobble * envelope(dur, 0.005, 0.2) * 0.8

    # 取得目标
    parts = []
    for index, freq in enumerate([783.99, 987.77, 1174.66, 1567.98]):
        tone = (sine(freq, 0.24) * 0.8 + sine(freq * 2.0, 0.24) * 0.2) * envelope(0.24, 0.004, 0.16)
        parts.append((tone, index * 0.09, 0.8))
    out["target_collected"] = pad_to(mix(parts), 0.68)

    # 胜利/失败
    parts = []
    for index, freq in enumerate([523.25, 659.25, 783.99, 1046.5, 1318.5]):
        tone = (sine(freq, 0.55) * 0.65 + sine(freq * 2.0, 0.55) * 0.15) * envelope(0.55, 0.006, 0.4)
        parts.append((tone, index * 0.13, 0.75))
    chord = pad_to(mix(parts), 1.45)
    out["victory"] = chord
    parts = []
    for index, freq in enumerate([392.0, 349.23, 293.66, 220.0]):
        tone = (sine(freq, 0.6) * 0.8 + sine(freq * 0.5, 0.6) * 0.25) * envelope(0.6, 0.008, 0.3)
        parts.append((tone, index * 0.18, 0.7))
    out["defeat"] = pad_to(mix(parts), 1.4)

    # UI 点击
    dur = 0.07
    t = t_axis(dur)
    click = sine(1050.0, dur) * np.exp(-t * 70.0) + highpass(noise(dur, 91), 1800.0) * np.exp(-t * 110.0) * 0.25
    out["ui_click"] = click * envelope(dur, 0.001, 0.015)

    return out


def make_music() -> dict[str, np.ndarray]:
    rng = np.random.default_rng(20270102)
    dur = 20.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR

    def pad_tone(freq: float, detune: float, lfo_freq: float, lfo_depth: float) -> np.ndarray:
        base = np.sin(2.0 * np.pi * freq * t) + 0.5 * np.sin(2.0 * np.pi * (freq + detune) * t + 0.7)
        lfo = 1.0 + lfo_depth * np.sin(2.0 * np.pi * lfo_freq * t)
        return base * lfo

    # 菜单：缓慢流动的深色铺底+稀疏钟声，首尾淡入淡出使循环衔接自然
    menu = (
        pad_tone(55.0, 0.15, 0.05, 0.2) * 0.34
        + pad_tone(82.41, 0.11, 0.07, 0.25) * 0.20
        + pad_tone(110.0, 0.08, 0.04, 0.2) * 0.12
    )
    air = lowpass(noise(dur, 101), 520.0) * (0.18 + 0.08 * np.sin(2.0 * np.pi * 0.06 * t))
    menu += air
    for start, freq, gain in [(1.6, 440.0, 0.09), (4.3, 329.63, 0.07), (7.7, 523.25, 0.08), (11.2, 392.0, 0.07), (14.6, 587.33, 0.075), (17.8, 329.63, 0.06)]:
        bell_dur = 2.4
        bt = t_axis(bell_dur)
        bell = (np.sin(2.0 * np.pi * freq * bt) + 0.35 * np.sin(2.0 * np.pi * freq * 2.01 * bt)) * np.exp(-bt * 2.1) * envelope(bell_dur, 0.005, 0.5)
        offset = int(round(start * SR))
        if offset + bell.size <= n:
            menu[offset:offset + bell.size] += bell * gain
    fade = int(round(1.0 * SR))
    menu[:fade] *= np.linspace(0.0, 1.0, fade)
    menu[-fade:] *= np.linspace(1.0, 0.0, fade)
    menu = normalize(menu, 0.55)

    # 游戏：更克制的低频脉冲+微弱高光
    game = (
        pad_tone(41.2, 0.1, 0.04, 0.15) * 0.28
        + pad_tone(61.74, 0.08, 0.05, 0.2) * 0.18
    )
    pulse = np.zeros(n, dtype=np.float64)
    step = 1.25
    pos = 0.0
    while pos < dur - 0.5:
        bt = t_axis(0.35)
        beat = (np.sin(2.0 * np.pi * 55.0 * bt) + 0.3 * np.sin(2.0 * np.pi * 82.4 * bt)) * np.exp(-bt * 12.0)
        offset = int(round(pos * SR))
        pulse[offset:offset + beat.size] += beat * 0.18
        pos += step
    game += pulse
    game += lowpass(noise(dur, 202), 420.0) * 0.11
    shimmer = highpass(lowpass(noise(dur, 203), 2400.0), 900.0) * (0.04 + 0.025 * np.sin(2.0 * np.pi * 0.09 * t))
    game += shimmer
    game[:fade] *= np.linspace(0.0, 1.0, fade)
    game[-fade:] *= np.linspace(1.0, 0.0, fade)
    game = normalize(game, 0.45)
    return {"music_menu": menu, "music_game": game}


def main() -> int:
    for name, samples in make_sfx().items():
        path = SFX_DIR / f"{name}.wav"
        save_wav(path, samples)
        print(f"[audio] {path.relative_to(ROOT).as_posix()} ({int(round(samples.size / SR * 1000))} ms)")
    for name, samples in make_music().items():
        path = MUSIC_DIR / f"{name}.wav"
        save_wav(path, samples, 0.65)
        print(f"[audio] {path.relative_to(ROOT).as_posix()} ({samples.size / SR:.1f} s)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
