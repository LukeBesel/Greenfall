#!/usr/bin/env python3
"""Lumi's voice while he presses a bale (player/lumi_squeeze.gd), made here from sine tones and
breath, in the pitch of his other beeps. No outside recordings.
  python3 tools/sounds/lumi_squeeze.py     writes audio/sfx/lumi_{push,heave,pop,phew}_N.wav"""
import pathlib
import wave

import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parents[2] / "audio" / "sfx"


def ease(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


def breath(n, low, high, rng):
    """Noise between two frequencies (Hz), peak 1."""
    f = np.fft.rfftfreq(n, 1 / RATE)
    s = np.fft.rfft(rng.standard_normal(n)) * ease(low * 0.6, low, f) * (1 - ease(high, high * 1.6, f))
    x = np.fft.irfft(s, n)
    return x / np.abs(x).max()


def tone(freq):
    ph = 2 * np.pi * np.cumsum(freq) / RATE
    return np.sin(ph) + 0.22 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph)


def save(name, x, peak_db):
    n = int(0.004 * RATE)
    x[:n] *= np.linspace(0, 1, n)
    x[-n:] *= np.linspace(1, 0, n)
    x = x / np.abs(x).max() * 10 ** (peak_db / 20)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def hum(length, f0, f1, shake, rng):
    """A held "mm" with his mouth shut that climbs and trembles as he pushes."""
    n = int(length * RATE)
    t = np.arange(n) / RATE
    u = t / length
    f = f0 * (f1 / f0) ** ease(0, 0.85, u) * (1 + shake * u * np.sin(2 * np.pi * 17 * t))
    env = ease(0, 0.2, u) * (1 - ease(0.78, 1, u)) * (0.7 + 0.3 * u)
    return (tone(f) + 0.1 * breath(n, 500, 1600, rng)) * env


def main():
    for i, k in enumerate([1.0, 1.06, 0.95], 1):
        rng = np.random.default_rng(100 + i)
        save(f"lumi_push_{i}", hum(0.24, 330 * k, 400 * k, 0.02, rng), -18)
        save(f"lumi_heave_{i}", hum(0.36, 370 * k, 560 * k, 0.035, rng), -16)
        # The bale lets go: a small round pop.
        n = int(0.09 * RATE)
        t = np.arange(n) / RATE
        save(f"lumi_pop_{i}", tone(420 * k + 520 * k * ease(0, 0.05, t)) * np.exp(-t * 45), -16)
        # "Phew": breath running out over a soft falling note.
        n = int(0.62 * RATE)
        u = np.arange(n) / n
        env = ease(0, 0.12, u) * (1 - ease(0.3, 1, u))
        save(f"lumi_phew_{i}", (0.8 * tone(620 * k * 0.6 ** ease(0.05, 0.9, u)) + 0.6 * breath(n, 700, 2600, rng)) * env, -18)


if __name__ == "__main__":
    main()
