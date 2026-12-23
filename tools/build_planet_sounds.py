#!/usr/bin/env python3
"""Mixes the recorded sound beds of Ochre, Tidewell, Rime and Anvil (audio/planets/<planet>/)
from their CC0 source recordings.

  python3 tools/build_planet_sounds.py --src DIR [--only=rime] [--demo=OUT.wav]

The mixed files are in the repo, so this is only needed to change one. DIR holds the recordings
listed in docs/ASSET_SOURCES.md ("Planet sound beds") as fs/<freesound id>.ogg. Needs ffmpeg,
numpy and scipy. Where each file plays is data/sound.json planets.<id>.ambience.

Three kinds of recipe, per planet:
  LOOPS   name -> layers (tools/build_sounds.py's L(): source, from s, length s, db, lo, hi ...).
          The mix is evened out (a slow gain rides the gusts down), its end is faded into its
          start, and it is set to -20 dBFS RMS, the level the game's built-in loops have.
  TREADS  name -> (source, [from, to] spans, lo, hi[, blur s]): the ground under Lumi's hover ring. Short
          grains of real footfalls on that ground are laid over each other into a steady brush.
  SHOTS   name -> (peak dBFS, far Hz, takes): calls and creaks; each take is a list of layers.
          far Hz low-passes the take, as from a distance. Files: name.ogg, name_2.ogg ...
--demo writes a listening sampler: per planet its ruined bed, then its restored bed with wildlife.
"""
import argparse, os, subprocess, sys
import numpy as np
from scipy.ndimage import uniform_filter1d
from scipy.signal import butter, sosfiltfilt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_sounds as bs
from build_sounds import L, SR, fs

ROOT = bs.ROOT
LOOP_S, CROSS_S = 24.0, 4.0

LOOPS = {
    "ochre": {
        # A steady hot wind off the sea of dunes; sand hissing over junk; a few crickets at the cool end of a breeze.
        "wind": [L(fs(718973), 44.0, 30.0, lo=90, hi=5000)],
        "sand": [L(fs(825860), 84.0, 30.0, lo=350)],
        "dusk": [L(fs(651241), 55.0, 30.0, lo=700, hi=9000)],
    },
    "tidewell": {
        # Open surf; an old dock working against its piles; small waves on a clean shore.
        "sea": [L(fs(824106), 32.0, 30.0, lo=70)],
        "dock": [L(fs(91912), 149.0, 30.0, lo=120, hi=3500)],
        "lap": [L(fs(518467), 26.0, 30.0, lo=140, hi=4500)],
    },
    "rime": {
        # A cold polar wind; thin wind over the ice; meltwater running and dripping.
        "wind": [L(fs(117136), 28.0, 30.0, lo=120)],
        "drift": [L(fs(521820), 6.0, 30.0, lo=300)],
        "melt": [L(fs(446019), 25.0, 30.0, lo=200, hi=4500), L(fs(514967), 0.5, 30.0, lo=600, hi=5000, db=-7)],
    },
    "anvil": {
        # A plant still humming somewhere; wind in the overhead lines; a far gate scraping; a brook with crickets.
        "hum": [L(fs(642446), 25.0, 30.0, lo=70, hi=3500)],
        "wires": [L(fs(829000), 76.0, 30.0, lo=90)],
        "yard": [L(fs(758863), 1.0, 30.0, lo=240)],
        "brook": [L(fs(567730), 206.0, 30.0, lo=150, hi=4500), L(fs(440574), 69.0, 30.0, lo=900, db=-9)],
    },
}

# Loops whose ticks are blurred (diffuse(), seconds): the dock's creaks stay, without their snap.
SOFT = {("tidewell", "dock"): 0.012}

TREADS = {
    "ochre": {"tread": (fs(560950), [(1.4, 4.4), (5.2, 6.2), (7.8, 8.8)], 250, 4500)},
    "tidewell": {"tread": (fs(244247), [(8.7, 9.2), (13.5, 18.1)], 200, 4500),
                 "tread_water": (fs(861369), [(0.2, 7.1)], 180, 4000)},
    "rime": {"tread": (fs(842553), [(0.3, 1.1), (1.4, 3.6), (3.9, 4.3), (4.8, 6.1), (7.5, 9.0)], 200, 4500, 0.1)},  # a longer blur: snow squeaks at about 16 a second
    "anvil": {"tread": (fs(401345), [(0.0, 2.5), (3.8, 7.3), (8.3, 11.0)], 220, 4500)},
}

SHOTS = {
    "ochre": {
        "sign": (-14, 3500, [[L(fs(820118), 0.3, 2.9)], [L(fs(820118), 4.2, 2.6)], [L(fs(820118), 11.3, 2.6)]]),
        "wren": (-12, 6000, [[L(fs(351649), 1.05, 3.7)]]),
        "hawk": (-14, 5000, [[L(fs(770032), 0.1, 2.2)], [L(fs(319619), 0.4, 3.5)]]),
    },
    "tidewell": {
        "bell": (-14, 2800, [[L(fs(353233), 0.05, 3.8)]]),
        "gull": (-12, 5500, [[L(fs(73497), 0.05, 3.5)], [L(fs(637813), 6.5, 5.2)], [L(fs(538016), 8.3, 4.4)]]),
        "tern": (-14, 7000, [[L(fs(438260), 0.2, 0.8)], [L(fs(438260), 5.9, 1.0)], [L(fs(438260), 9.7, 0.9)]]),
        "frog": (-14, 4500, [[L(fs(546159), 15.7, 2.5)], [L(fs(546159), 20.0, 2.4)]]),
    },
    "rime": {
        "ice": (-12, 4500, [[L(fs(342546), 0.9, 2.0)], [L(fs(329744), 5.6, 2.4)], [L(fs(497048), 2.5, 4.0)],
                            [L(fs(426852), 14.6, 1.4)], [L(fs(342546), 3.8, 1.4)]]),
        "chickadee": (-13, 8000, [[L(fs(458512), 17.3, 1.2)], [L(fs(458512), 19.1, 2.6)], [L(fs(703254), 0.0, 1.3)]]),
        "raven": (-14, 4500, [[L(fs(519591), 3.8, 1.7)], [L(fs(519591), 6.5, 2.3)], [L(fs(849152), 3.4, 1.2)]]),
    },
    "anvil": {
        "groan": (-13, 3500, [[L(fs(172411), 28.6, 4.8)], [L(fs(172411), 1.0, 5.0)], [L(fs(172411), 8.0, 5.0)]]),
        "fall": (-13, 4000, [[L(fs(333988), 6.3, 1.9)], [L(fs(333988), 11.7, 2.2)], [L(fs(333988), 22.3, 2.0)]]),
        "blackbird": (-13, 7000, [[L(fs(188370), 0.4, 1.6)], [L(fs(188370), 5.1, 2.9)], [L(fs(188370), 24.8, 1.9)]]),
        "songbird": (-14, 8000, [[L(fs(855953), 8.6, 2.1)], [L(fs(855953), 16.0, 2.6)], [L(fs(855953), 26.3, 3.5)]]),
    },
}


def rms_db(x):
    return 10 * np.log10((x ** 2).mean() + 1e-12)


def even(x, seconds=2.0, amount=0.6):
    """Rides gusts and swells down: gain = (slow level / its mean) ** -amount."""
    env = np.sqrt(uniform_filter1d((x ** 2).mean(1), int(seconds * SR)) + 1e-12)
    return x * ((env / np.exp(np.log(env).mean())) ** -amount)[:, None]


def diffuse(x, seconds):
    """Blurs every tick into a short breath (a loop: it wraps): the sound is laid over a burst of
    fading noise, so grit becomes a brush and a knock loses its snap. The tone stays."""
    rng = np.random.default_rng(5)
    n = int(seconds * SR)
    burst = rng.standard_normal(n) * np.exp(-np.arange(n) / (n / 4.0))
    spec = np.fft.rfft(burst, len(x))[:, None]
    return np.fft.irfft(np.fft.rfft(x, axis=0) * spec, len(x), axis=0)


def make_loop(layers, soft=0.0):
    x = even(bs.mix(layers))
    x = bs.loop(x, LOOP_S, CROSS_S)
    if soft > 0.0:
        x = diffuse(x, soft)
    x = sosfiltfilt(butter(2, 60, "hp", fs=SR, output="sos"), np.concatenate([x, x, x]), axis=0)[len(x):2 * len(x)]
    x = x * 10 ** ((-20.0 - rms_db(x)) / 20)
    return bs.limit(x, 0.7)


def make_tread(src, spans, lo, hi, blur=0.035, seconds=10.0):
    """A steady brush of the ground from grains of footfalls (hover ring, not feet)."""
    rng = np.random.default_rng(11)
    raw = bs.load(src)
    raw = sosfiltfilt(butter(2, [lo, hi], "bp", fs=SR, output="sos"), raw, axis=0)
    n = int(seconds * SR)
    out = np.zeros((n, 2))
    for _ in range(int(seconds * 22)):
        a, b = spans[rng.integers(len(spans))]
        g = int(rng.uniform(0.25, 0.5) * SR)
        s = int(rng.uniform(a, max(a + 0.01, b - g / SR)) * SR)
        grain = raw[s:s + g]
        grain = grain / (np.sqrt((grain ** 2).mean()) + 1e-9) * np.hanning(len(grain))[:, None]
        if rng.random() < 0.5:
            grain = grain[:, ::-1]
        at = int(rng.integers(n))
        idx = (at + np.arange(len(grain))) % n  # wraps: the loop is seamless by construction
        out[idx] += grain
    out = even(np.concatenate([out, out, out]), 0.5, 0.5)[n:2 * n]
    out = sosfiltfilt(butter(2, hi, "lp", fs=SR, output="sos"), np.concatenate([out, out, out]), axis=0)[n:2 * n]
    out = diffuse(out, blur)
    out = out * 10 ** ((-20.0 - rms_db(out)) / 20)
    return bs.limit(out, 0.7)


def make_shot(peak_db, far_hz, layers):
    x = bs.mix(layers)
    pad = np.vstack([x, np.zeros((SR // 5, 2))])
    pad = sosfiltfilt(butter(2, [150, far_hz], "bp", fs=SR, output="sos"), pad, axis=0)
    x = pad * (10 ** (peak_db / 20) / (np.abs(pad).max() + 1e-9))
    for n, ramp in ((int(0.02 * SR), np.linspace(0, 1, int(0.02 * SR))), (int(0.25 * SR), None)):
        if ramp is not None:
            x[:n] *= ramp[:, None]
        else:
            x[-n:] *= np.linspace(1, 0, n)[:, None]
    return x


def write(planet, name, x, quality="5"):
    d = os.path.join(ROOT, "audio/planets", planet)
    os.makedirs(d, exist_ok=True)
    path = os.path.join(d, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", quality, path], input=x.astype("<f4").tobytes(), check=True)
    return os.path.relpath(path, ROOT)


def low_share(x, hz=80):
    w = np.abs(np.fft.rfft(x.mean(1))) ** 2
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return 100 * w[f < hz].sum() / w.sum()


def seam(x):
    """How much the loop's level jumps where it wraps (dB between the last and first half second)."""
    n = SR // 2
    return abs(rms_db(x[-n:]) - rms_db(x[:n]))


def main():
    only = [s for s in ARGS.only.split(",") if s]
    made = {}
    for planet in LOOPS:
        if only and planet not in only:
            continue
        made[planet] = {}
        for name, layers in LOOPS[planet].items():
            x = make_loop(layers, SOFT.get((planet, name), 0.0))
            made[planet][name] = x
            print("%-34s loop %.0f s  rms %.1f  peak %.2f  under 80 Hz %.0f%%  seam %.1f dB" % (
                write(planet, name, x), len(x) / SR, rms_db(x), np.abs(x).max(), low_share(x), seam(x)))
        for name, recipe in TREADS[planet].items():
            x = make_tread(*recipe)
            made[planet][name] = x
            print("%-34s tread %.0f s  rms %.1f  peak %.2f  under 80 Hz %.0f%%" % (
                write(planet, name, x), len(x) / SR, rms_db(x), np.abs(x).max(), low_share(x)))
        for name, (peak, far, takes) in SHOTS[planet].items():
            for k, layers in enumerate(takes):
                x = make_shot(peak, far, layers)
                made[planet][name if k == 0 else "%s_%d" % (name, k + 1)] = x
                print("%-34s shot %.1f s  peak %.1f dB  rms %.1f" % (
                    write(planet, name if k == 0 else "%s_%d" % (name, k + 1), x), len(x) / SR, 20 * np.log10(np.abs(x).max()), rms_db(x)))
    if ARGS.demo:
        import planet_sound_demo
        planet_sound_demo.render(made, ARGS.demo)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--only", default="")
    ap.add_argument("--demo", default="")
    ARGS = ap.parse_args()
    bs.ARGS = ARGS
    main()
