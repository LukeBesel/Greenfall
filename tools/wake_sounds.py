#!/usr/bin/env python3
"""Makes the sounds of the landmarks' wake moments (planet/sites/wake_moments.gd) from plain maths:
audio/sfx/wake_*.wav, 22.05 kHz mono. No recordings. Run it after a change: python3 tools/wake_sounds.py
"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio", "sfx")
rng = np.random.default_rng(8)


def t_of(s: float) -> np.ndarray:
    return np.arange(int(s * SR)) / SR


def save(name: str, x: np.ndarray, peak: float) -> None:
    x = x / np.max(np.abs(x)) * peak
    n = int(0.02 * SR)
    x[-n:] *= np.linspace(1.0, 0.0, n)
    with wave.open(os.path.join(OUT, name + "_1.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def low(x: np.ndarray, hz: float, times: int = 2) -> np.ndarray:
    """A soft low pass in the frequency domain."""
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    return np.fft.irfft(np.fft.rfft(x) / (1.0 + (f / hz) ** (2 * times)), len(x))


def room(x: np.ndarray, taps: list) -> np.ndarray:
    y = x.copy()
    for at, amp in taps:
        n = int(at * SR)
        y[n:] += low(x, 1600.0)[: len(x) - n] * amp
    return y


def string(f: float, s: float, at: float = 0.0, amp: float = 1.0, total: float = 2.6) -> np.ndarray:
    """One old piano note: three strings that no longer agree, stiff partials, a felt knock."""
    t = t_of(total)
    u = np.maximum(t - at, 0.0)
    y = np.zeros_like(t)
    for cents in (-11.0, 2.0, 14.0):
        f0 = f * 2.0 ** (cents / 1200.0)
        for k in range(1, 9):
            fk = f0 * k * np.sqrt(1.0 + 0.0006 * k * k)
            if fk < SR * 0.45:
                y += np.sin(2 * np.pi * fk * u) * np.exp(-u * (0.9 + 0.55 * k) / s) / k ** 1.25
    knock = low(rng.standard_normal(len(t)), 700.0) * np.exp(-u * 60.0) * 5.0
    return (y + knock) * (t >= at) * np.minimum(u * 400.0, 1.0) * amp


def horn(freqs: list, s: float, tail: float, cut: float) -> np.ndarray:
    """A ship's horn: a few reedy pipes that speak slowly, heard over water."""
    t = t_of(s + tail)
    y = np.zeros_like(t)
    for i, f in enumerate(freqs):
        ph = 2 * np.pi * np.cumsum(f * (1.0 - 0.03 * np.exp(-t * 9.0) + 0.0015 * np.sin(2 * np.pi * (4.1 + i) * t))) / SR
        for k in range(1, 12):
            y += np.sin(k * ph) / k
    env = np.minimum(t / 0.16, 1.0) * np.where(t < s, 1.0, np.exp(-(t - s) * 7.0))
    return room(low(y * env, cut), [(0.31, 0.3), (0.62, 0.16), (0.97, 0.08)])


def hello() -> np.ndarray:
    """A street loudspeaker asking "hello?": two sung syllables through a small horn."""
    t = t_of(0.72)
    f0 = np.interp(t, [0.0, 0.17, 0.3, 0.6, 0.72], [205, 228, 215, 330, 345])
    ph = 2 * np.pi * np.cumsum(f0) / SR
    f1 = np.interp(t, [0.0, 0.18, 0.27, 0.38, 0.72], [560, 540, 370, 520, 460])
    f2 = np.interp(t, [0.0, 0.18, 0.27, 0.38, 0.72], [1780, 1750, 1150, 930, 820])
    y = np.zeros_like(t)
    for k in range(1, 26):
        fk = f0 * k
        a = np.exp(-((fk - f1) / 150.0) ** 2) + 0.65 * np.exp(-((fk - f2) / 220.0) ** 2) + 0.12 * np.exp(-((fk - 2700.0) / 400.0) ** 2)
        y += np.sin(k * ph) * a
    env = np.interp(t, [0.0, 0.05, 0.16, 0.25, 0.34, 0.56, 0.72], [0, 1, 0.9, 0.45, 1, 0.8, 0])
    breath = low(rng.standard_normal(len(t)), 2600.0) * np.exp(-t * 30.0) * 0.5
    return room(np.concatenate([np.tanh((y * env + breath) * 1.3), np.zeros(int(0.25 * SR))]), [(0.09, 0.22), (0.17, 0.1)])


def boot() -> np.ndarray:
    """What a pipe says when the boot comes out: a cork, then the air behind it."""
    t = t_of(0.5)
    f = 150.0 + 520.0 * np.minimum(t / 0.07, 1.0)
    pop = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 26.0) * np.minimum(t * 500.0, 1.0)
    return pop + low(rng.standard_normal(len(t)), 900.0) * np.exp(-np.maximum(t - 0.05, 0) * 11.0) * (t > 0.04) * 0.55


def water() -> np.ndarray:
    """Four seconds of a small stream finding its trough."""
    t = t_of(4.2)
    y = low(rng.standard_normal(len(t)), 1500.0) * 0.32
    for _ in range(190):
        at = rng.uniform(0.0, 3.9)
        u = np.maximum(t - at, 0.0)
        f = rng.uniform(420.0, 1500.0)
        y += np.sin(2 * np.pi * (f * u + f * 1.6 * u * u)) * np.exp(-u * rng.uniform(28.0, 60.0)) * (t >= at) * rng.uniform(0.05, 0.3)
    return y * np.interp(t, [0.0, 0.5, 3.0, 4.2], [0, 1, 0.8, 0])


os.makedirs(OUT, exist_ok=True)
save("wake_piano_down", sum(string(f, 1.6, i * 0.012, 0.5) for i, f in enumerate([65.4, 98.0, 146.8, 207.7, 277.2, 466.2])), 0.5)
save("wake_piano_note", string(311.1, 1.7) + 0.35 * string(329.6, 1.2, 0.02), 0.55)
save("wake_horn_far", horn([98.0, 123.5, 155.6], 1.7, 1.5, 620.0), 0.42)
save("wake_horn_small", horn([293.7, 370.0], 0.42, 0.6, 1900.0), 0.4)
save("wake_hello", hello(), 0.5)
save("wake_boot", boot(), 0.6)
save("wake_water", water(), 0.4)
