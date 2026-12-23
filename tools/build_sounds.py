#!/usr/bin/env python3
"""Mixes the recorded effects in audio/sfx/ from their CC0 source recordings.

  python3 tools/build_sounds.py --src DIR [--only=pod_crash,thud]

The mixed files are in the repo, so this is only needed to change one. DIR holds the sources
listed in docs/ASSET_SOURCES.md ("Recorded sound effects"): fs/<freesound id>.ogg and
packs/<pack>/<file>. Needs ffmpeg, numpy and scipy.

A recipe is a list of layers. Each layer: source, from (s), length (s), and options:
at (s, where it starts in the mix), db, speed (0.5 = an octave down and twice as long), lo / hi
(band kept, Hz), fin / fout (fade in / out, s), rev (play backwards), side (0 or 1: only that channel).
Every sound is then levelled: LEVEL is the loudest 100 ms, A-weighted, in dB. The levels are those
of the synthesized sounds they replace, so the mix in data/sound.json still holds.
"""
import argparse, json, os, subprocess
import numpy as np
from scipy.io import wavfile
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.signal import butter, resample, sosfilt, sosfiltfilt

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX, UI = "packs/100-CC0-SFX_0/", "packs/UI_SFX_Set/"
MONO = "mono"  # an OGG with one channel: small things close by
_cache = {}


def fs(i):
    return "fs/%d.ogg" % i


def L(src, start=0.0, length=None, **o):
    return dict(o, src=src, start=start, length=length)


def load(src):
    if src not in _cache:
        path = os.path.join(ARGS.src, src)
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"],
                             capture_output=True, check=True).stdout
        _cache[src] = np.frombuffer(raw, "f4").reshape(-1, 2).astype(float)
    return _cache[src]


def layer(o):
    x = load(o["src"])
    a = int(o["start"] * SR)
    n = len(x) - a if o["length"] is None else int(o["length"] * SR)
    x = x[a:a + n].copy()
    if "side" in o:
        x = np.repeat(x[:, o["side"]:o["side"] + 1], 2, 1)
    x /= np.abs(x).max() + 1e-9
    if o.get("rev"):
        x = x[::-1].copy()
    if o.get("speed", 1.0) != 1.0:
        x = resample(x, int(len(x) / o["speed"]))
    pad = np.vstack([x, np.zeros((SR // 10, 2))])
    if o.get("lo"):
        pad = sosfilt(butter(2, o["lo"], "hp", fs=SR, output="sos"), pad, axis=0)
    if o.get("hi"):
        pad = sosfilt(butter(2, o["hi"], "lp", fs=SR, output="sos"), pad, axis=0)
    x = pad[:len(x)]
    for key, d in (("fin", 0.002), ("fout", 0.03)):
        m = min(int(o.get(key, d) * SR), len(x))
        if m > 0:
            ramp = np.sin(np.linspace(0, np.pi / 2, m))[:, None]
            if key == "fin":
                x[:m] *= ramp
            else:
                x[-m:] *= ramp[::-1]
    return x * 10 ** (o.get("db", 0.0) / 20)


def mix(layers):
    parts = [(int(o.get("at", 0.0) * SR), layer(o)) for o in layers]
    out = np.zeros((max(a + len(x) for a, x in parts), 2))
    for a, x in parts:
        out[a:a + len(x)] += x
    return out


def a_weight(x):
    X = np.fft.rfft(x, axis=0)
    f = np.fft.rfftfreq(len(x), 1 / SR)[:, None] + 1e-9
    r = 12194 ** 2 * f ** 4 / ((f ** 2 + 20.6 ** 2) * np.sqrt((f ** 2 + 107.7 ** 2) * (f ** 2 + 737.9 ** 2)) * (f ** 2 + 12194 ** 2))
    return np.fft.irfft(X * r * 1.259, len(x), axis=0)


def loudness(x):
    y = (a_weight(np.pad(x, ((SR // 10, SR // 10), (0, 0)))) ** 2).mean(1)
    n = SR // 10
    c = np.cumsum(np.r_[0, y])
    return 10 * np.log10((c[n:] - c[:-n]).max() / n + 1e-12)


def limit(x, peak):
    """A look-ahead limiter: 3 ms, no clipped tops."""
    n = int(0.003 * SR) | 1
    g = np.minimum(1.0, peak / (np.abs(x).max(1) + 1e-9))
    return x * uniform_filter1d(minimum_filter1d(g, 2 * n + 1), n)[:, None]


def level(x, want, peak):
    x = sosfiltfilt(butter(2, 48, "hp", fs=SR, output="sos"), np.pad(x, ((0, SR // 20), (0, 0))), axis=0)
    for _ in range(4):
        x = limit(x * 10 ** ((want - loudness(x)) / 20), peak)
    n = int(0.002 * SR)
    x[:n] *= np.linspace(0, 1, n)[:, None]
    n = int(0.02 * SR)
    x[-n:] *= np.linspace(1, 0, n)[:, None]
    return x


def loop(x, seconds, cross):
    """A seamless loop: the end is faded into the start."""
    n, c = int(seconds * SR), int(cross * SR)
    t = np.linspace(0, np.pi / 2, c)[:, None]
    y = x[:n].copy()
    y[:c] = x[:c] * np.sin(t) + x[n:n + c] * np.cos(t)
    return y


# --- Notes from real instruments --------------------------------------------------------------
# source, its pitch (Hz), length kept
KALIMBA, MARIMBA, GLOCK = (fs(331047), 0, 2.2), (fs(373586), 0, 1.6), (fs(373368), 0, 2.4)
_pitch = {}


def pitch_of(src):
    """The strongest partial of a note, by a long FFT."""
    if src not in _pitch:
        x = load(src).mean(1)
        a = int(np.argmax(np.abs(x)))
        x = x[a:a + SR]
        X = np.abs(np.fft.rfft(x * np.hanning(len(x)), 8 * SR))
        _pitch[src] = X.argmax() / 8.0
    return _pitch[src]


def note(inst, hz, at=0.0, db=0.0, length=None, fout=0.4):
    src = inst[0]
    x = load(src).mean(1)
    onset = max(0.0, np.argmax(np.abs(x) > 0.1 * np.abs(x).max()) / SR - 0.002)
    k = hz / pitch_of(src)
    return L(src, onset, (length or inst[2]) * k, speed=k, at=at, db=db, fin=0.001, fout=fout)


C4, D4, E4, F4, G4, A4 = 261.63, 293.66, 329.63, 349.23, 392.0, 440.0
C5, D5, E5, F5, G5, A5, B5, C6 = 523.25, 587.33, 659.26, 698.46, 783.99, 880.0, 987.77, 1046.5


def chime(r):
    out = []
    for k, m in enumerate([1.0, 1.26, 1.498, 2.0]):
        out += [note(KALIMBA, r * m, 0.085 * k, -1.5 * k, 1.1), note(GLOCK, r * m * 2, 0.085 * k, -17, 1.2)]
    return out


def fanfare(p):
    out = [note(MARIMBA, f, t, d, 0.9) for f, t, d in zip(p, (0, .11, .22, .38), (-3, -3, -2, 0))]
    return out + [note(KALIMBA, p[3], 0.38, -5, 1.5), note(MARIMBA, C4, 0.38, -6, 1.2), note(GLOCK, p[3] * 2, 0.38, -16, 1.6)]


def sparkle(notes):
    return [note(GLOCK, f, 0.09 * k, -2.0 * k, 0.8) for k, f in enumerate(notes)]


# --- The recipes ------------------------------------------------------------------------------
# name: (level dB, stereo, [takes])
def recipes():
    creak, burn = fs(878048), fs(237974)
    slam = lambda n: SFX + "slam_%02d.ogg" % n
    met = lambda n: SFX + "metal_%02d.ogg" % n
    R = {}
    # The opening film ------------------------------------------------------------------------
    # A rock goes by outside: a rising rush, then it is past.
    R["meteor_pass"] = (-21, True, [
        [L(fs(329029), 3.6, 4.4, fin=0.9, fout=1.8, speed=1.25), L(fs(623015), 2.0, 4.0, db=-8, fin=1.0, fout=1.5, speed=1.2)],
        [L(fs(623015), 2.0, 4.6, fin=1.0, fout=1.8, speed=1.45), L(fs(329029), 4.2, 3.4, db=-5, fin=0.6, fout=1.4, speed=1.5)],
        [L(fs(329029), 4.0, 3.8, fin=0.7, fout=1.6, speed=1.6), L(fs(789075), 0.0, 1.8, db=-6, fin=0.3, fout=0.6)]])
    # The engine block is hit: a real pyrotechnic blast, the casing tearing, plate falling away and
    # the pressure wave rolling down the hull.
    R["engine_blast"] = (-14.5, True, [[
        L(fs(251759), 0.17, 2.8, db=0), L(fs(235968), 0.38, 5.0, db=-5, fout=2.2), L(fs(255111), 0.02, 4.2, db=-4, lo=65, fout=1.8),
        L(fs(329516), 0.05, 2.5, db=-5, speed=0.8, at=0.02), L(fs(703247), 0.12, 4.2, db=-9, at=0.16, fout=1.8),
        L(fs(182429), 0.03, 2.2, db=-7, at=0.62, speed=0.85, fout=1.0), L(fs(653294), 0.02, 4.5, db=-5, at=0.3, lo=80, fout=2.0)]])
    # Hull plates working under load: slowed metal over a low shift.
    R["hull_flex"] = (-20, True, [
        [L(creak, 1.6, 2.4, fin=0.25, fout=0.8), L(fs(653294), 0.02, 2.2, db=-6, speed=0.8, fout=1.0)],
        [L(creak, 5.0, 2.6, fin=0.3, fout=0.9, speed=0.9), L(fs(653294), 0.6, 2.0, db=-8, fin=0.2, fout=1.0)],
        [L(creak, 7.4, 2.2, fin=0.25, fout=0.8, speed=0.82), L(met(8), 0.02, 0.7, db=-9, at=0.5, speed=0.55)]])
    # A rock through the dome: the strike, plate glass going, panes and pieces after it.
    R["dome_break"] = (-14.5, True, [[
        L(fs(475221), 0.02, 0.6, db=-1, speed=0.7), L(fs(371094), 0.24, 1.5, db=0), L(fs(536763), 0.0, 3.0, db=1, at=0.05, fout=1.4),
        L(fs(453499), 1.03, 2.0, db=-4, at=0.18), L(fs(251759), 0.17, 1.6, db=-3, hi=2500, fout=0.9),
        L(fs(721363), 5.9, 1.2, db=-9, at=0.9, fout=0.6)]])
    # The dome's air going out of the hole.
    R["air_out"] = (-20, True, [
        [L(fs(402500), 0.45, 1.3, speed=0.42, fin=0.12, fout=1.6), L(fs(623015), 2.4, 3.0, db=-3, fin=0.3, fout=1.5, lo=150)],
        [L(fs(234782), 0.35, 0.9, speed=0.3, fin=0.5, fout=1.4, hi=6000), L(fs(329029), 5.0, 3.0, db=-2, fin=0.6, fout=1.5, lo=150)]])
    R["ship_alarm"] = (-27, True, [[L(fs(465890), 1.45, 3.2, fin=0.02, fout=0.7, hi=4500)]])
    # The clamp lets the pod go: latch, heavy door, a breath of gas.
    R["bay_release"] = (-15, True, [[
        L(fs(799198), 3.78, 1.6, db=0), L(fs(406197), 0.24, 2.4, db=-3, at=0.12, speed=0.85, fout=1.2),
        L(fs(581083), 0.05, 1.2, db=-10, at=0.3, speed=0.7, fout=0.6)]])
    R["pod_door"] = (-17, True, [[
        L(fs(406197), 0.24, 1.6, db=0, fout=0.8), L(slam(2), 0.03, 0.5, db=-3), L(fs(581083), 0.05, 1.0, db=-10, at=0.12)]])
    # Re-entry: the air catches fire round the pod and it builds.
    R["reentry"] = (-15, True, [[
        L(burn, 0.5, 6.2, fin=2.4, fout=1.1, lo=70), L(fs(182794), 1.2, 6.0, db=-3, fin=1.5, fout=1.2, lo=120),
        L(fs(623015), 0.6, 6.0, db=-3, fin=1.8, fout=1.6)]])
    # The pod falling past, over the town.
    R["pod_fall"] = (-14, True, [[
        L(fs(623015), 1.0, 6.2, speed=1.25, fin=0.9, fout=1.2), L(burn, 1.0, 4.8, db=-5, fin=0.8, fout=1.2, lo=70),
        L(fs(182794), 1.5, 4.8, db=-6, fin=0.7, fout=1.2, lo=150)]])
    # The last second before it hits: the rush climbs and is cut off by the crash.
    R["incoming"] = (-15, True, [[L(fs(623015), 2.2, 2.2, speed=2.0, fin=0.9, fout=0.05), L(burn, 1.0, 1.1, db=-4, fin=0.8, fout=0.05, lo=80)]])
    # Down: a rough landing heard from inside the hull, a car crash, earth, then what falls after.
    R["pod_crash"] = (-17.5, True, [[
        L(fs(653294), 0.0, 5.5, db=2, lo=90, fout=2.2), L(fs(237375), 0.42, 3.4, db=-2, speed=0.85, fout=1.4),
        L(fs(251759), 0.17, 2.2, db=-3, hi=3000, fout=1.0), L(fs(640204), 0.21, 0.4, db=-4, lo=70),
        L(fs(504626), 0.3, 1.2, db=-8, at=0.24, speed=0.7), L(fs(703247), 0.1, 4.4, db=-7, at=0.3, fout=2.2),
        L(fs(109358), 0.0, 1.8, db=-13, at=1.05), L(slam(1), 0.03, 0.5, db=-12, at=1.72, speed=0.8)]])
    R["pod_hatch"] = (-18, True, [[
        L(fs(799198), 0.05, 2.4, db=-3, fout=0.8), L(fs(581083), 0.03, 1.6, db=-2, speed=0.75, fout=0.8), L(met(9), 0.03, 0.7, db=-4)]])
    # Ships and engines -------------------------------------------------------------------------
    R["roar"] = (-20, True, [
        [L(burn, s, 3.2, fin=0.12, fout=1.6, lo=70), L(fs(182794), t, 3.2, db=-4, fin=0.05, fout=1.5, lo=140)]
        for s, t in ((0.3, 1.2), (2.4, 7.6), (4.3, 19.2))])
    R["lift_off"] = (-15, True, [[
        L(fs(182794), 7.35, 5.6, fin=0.02, fout=2.6, lo=70), L(burn, 0.2, 5.4, db=-2, fin=0.35, fout=2.8, lo=70), L(fs(235968), 0.38, 3.2, db=-8, fout=1.8)]])
    # The first rocket's engine fails 1.63 s after lift-off (hub_hop.gd FAN_FAIL): it chokes with a bang and runs down.
    R["lift_off_fails"] = (-13.5, True, [[
        L(fs(182794), 7.35, 1.62, db=-5, fin=0.02, fout=0.2, lo=70), L(burn, 0.2, 1.62, db=-7, fin=0.35, fout=0.2, lo=70), L(fs(235968), 0.38, 1.5, db=-13, fout=0.6),
        L(fs(105351), 0.0, 1.6, db=-1, at=1.62, lo=70, fout=1.0), L(fs(329516), 0.05, 1.4, db=-10, at=1.64, speed=0.8, fout=0.8),
        L(burn, 2.0, 1.5, db=-13, at=1.75, speed=0.7, fin=0.1, fout=1.6, lo=70)]])
    # It catches and dies again: a backfire and a short burst of flame.
    R["engine_cough"] = (-21, True, [
        [L(fs(385935), 0.19, 0.3, speed=s, fout=0.12), L(fs(105351), 0.0, 0.8, db=-5, speed=s, lo=80, fout=0.6), L(burn, b, 0.55, db=-3, at=0.03, fin=0.05, fout=0.4, lo=90)]
        for s, b in ((0.8, 0.6), (0.7, 2.6), (0.9, 4.5))])
    # The wreck slides 0.66 s on its bent wing (hub_hop.gd IMPACT_S), bouncing at 0.33 s: plate on concrete, then bits settling.
    R["hull_scrape"] = (-18, True, [[
        L(fs(641048), 0.12, 0.95, db=3, speed=0.85, fout=0.55, lo=200, hi=8000), L(fs(385939), 0.4, 0.95, db=-5, fin=0.01, fout=0.4, lo=90),
        L(fs(340608), 1.7, 0.85, db=-4, fout=0.45, hi=8000), L(fs(237375), 0.42, 0.9, db=-9, speed=0.8, fout=0.6),
        L(fs(640204), 0.21, 0.4, db=-5, at=0.32, lo=80), L(met(8), 0.02, 0.7, db=-11, at=0.62, speed=0.7, fout=0.3), L(fs(703248), 0.3, 2.0, db=-11, at=0.35, fout=1.4)]])
    # The Cradle comes down over the town: a big engine far off, near, then idling.
    R["ark_arrive"] = (-24, True, [[L(fs(455042), 2.0, 18.0, fin=6.0, fout=8.0, lo=70), L(fs(347576), 1.0, 18.0, db=-4, fin=7.0, fout=8.0, lo=60)]])
    R["siren"] = (-24, False, [[L(fs(536727), 2.6, 2.6, fin=0.3, fout=0.7)]])
    R["charge"] = (-24, True, [[L(fs(256268), 0.0, 4.4, speed=1.9, fin=0.5, fout=0.25, lo=90)]])
    R["impact"] = (-16.5, True, [
        [L(fs(475221), 0.02, 0.6), L(fs(251759), 0.17, 1.8, db=-2, hi=h, fout=1.0), L(slam(n), 0.02, 0.6, db=-5, speed=0.8), L(fs(703248), 0.1, 2.4, db=-12, at=0.1, fout=1.4)]
        for h, n in ((2600, 2), (3600, 3), (2000, 6))])
    # Air, hydraulics and machines --------------------------------------------------------------
    R["whoosh"] = (-23, False, [
        [L(fs(789075), 0.3, 1.0, fin=0.2, fout=0.35, speed=1.7, lo=120)], [L(fs(558827), 0.35, 1.0, fin=0.12, fout=0.5, speed=1.7, lo=120)],
        [L(fs(623015), 2.6, 1.6, fin=0.35, fout=0.7, speed=2.2, lo=150)], [L(fs(329029), 5.0, 1.8, fin=0.4, fout=0.8, speed=2.6, lo=150)]])
    R["steam"] = (-23, False, [
        [L(fs(581083), 0.03, 1.4, fout=0.7)], [L(fs(416080), 0.02, 1.6, fout=1.0, hi=9000)], [L(fs(234782), 0.5, 0.8, fin=0.03, fout=0.4, hi=8000)]])
    R["hydraulic"] = (-24, False, [
        [L(fs(875419), 0.05, 0.9, speed=s, fin=0.06, fout=0.2, hi=3500), L(fs(581083), 0.03, 0.9, db=-6, at=0.35, fout=0.5), L(SFX + "slam_04.ogg", 0.01, 0.3, db=-6, at=0.9 / s - 0.12, speed=0.8)]
        for s in (0.8, 0.72, 0.88)])
    R["groan"] = (-29, False, [[L(creak, a, 1.3, fin=0.2, fout=0.45, speed=s)] for a, s in ((2.0, 1.0), (4.6, 0.9), (7.6, 0.95))])
    R["clunk"] = (-21.5, False, [
        [L(met(9), 0.02, 0.6, speed=0.8), L(slam(4), 0.01, 0.3, db=-4)], [L(met(7), 0.02, 0.6, speed=0.75), L(slam(4), 0.01, 0.3, db=-5, speed=0.9)],
        [L(met(1), 0.05, 0.5, speed=0.75), L(slam(2), 0.03, 0.4, db=-4)], [L(met(3), 0.01, 0.3, speed=0.7), L(slam(2), 0.03, 0.4, db=-5, speed=1.1)]])
    R["thunk"] = (-27, False, [[L(slam(2), 0.03, 0.4, speed=s, lo=80), L(SFX + "hit_04.ogg", 0.05, 0.4, db=-5, speed=0.8 * s)] for s in (0.85, 0.75, 0.95)])
    R["thud"] = (-25, False, [
        [L(fs(640204), 0.21, 0.4, lo=90), L(slam(3), 0.02, 0.5, db=-7)], [L(slam(2), 0.03, 0.5, speed=0.7, lo=80)],
        [L(fs(640204), 0.21, 0.4, speed=0.85, lo=100), L(slam(6), 0.01, 0.4, db=-9)], [L(slam(3), 0.02, 0.5, speed=0.8)]])
    # The press: a can and a plate folding, with the ram's knock.
    R["crunch"] = (-24, False, [
        [L(fs(157300), a, 0.42, speed=0.75, hi=6000, fout=0.2), L(met(12), 0.35, 0.5, db=-2, speed=0.8, fout=0.25), L(slam(2), 0.03, 0.4, db=-4)]
        for a in (0.62, 1.02, 1.4)])
    R["servo"] = (-39, False, [
        [L(fs(875419), a, 0.34, speed=s, fin=0.04, fout=0.12)] for a, s in ((0.05, 1.0), (0.3, 1.1), (0.2, 0.9), (0.45, 1.05))])
    R["zap"] = (-22, False, [[L(fs(403252), a, n, fout=0.1, hi=9000)] for a, n in ((0.73, 0.2), (1.63, 0.2), (2.2, 0.3))])
    R["dig"] = (-21, False, [[L(fs(213005), 0.72, 0.6, speed=s, fout=0.25)] for s in (1.0, 0.9, 1.1)])
    # Buttons and refusals ----------------------------------------------------------------------
    R["click"] = (-32, False, [[L(UI + "click%d.wav" % n, 0, 0.12)] for n in (1, 2, 4, 5)])
    R["tick"] = (-41, False, [[L(UI + "rollover%d.wav" % n, 0, 0.08)] for n in (1, 2, 3)])
    R["focus"] = (-32, False, [[L(UI + "rollover%d.wav" % n, 0, 0.1)] for n in (4, 5, 6)])
    R["buzz"] = (-35, False, [[note(MARIMBA, f, 0, 0, 0.16, 0.08), note(MARIMBA, f * 0.89, 0.09, -2, 0.18, 0.1)] for f in (262.0, 247.0, 277.0)])
    # Rewards: the same tunes as before, on a real kalimba, marimba and glockenspiel ------------
    R["chime"] = (-19, False, [chime(r) for r in (C5, D5, B5 / 2)])
    R["ding"] = (-20, False, [[note(GLOCK, f, 0, -3, 0.9), note(KALIMBA, f, 0, 0, 0.7)] for f in (784.0, 830.6, 740.0)])
    R["confirm"] = (-21, False, [[note(MARIMBA, f, 0, -2, 0.4, 0.2), note(MARIMBA, f * 1.4983, 0.077, 0, 0.6)] for f in (659.25, 698.46, 622.25)])
    R["buy"] = (-24, False, [[note(MARIMBA, f, 0, 0, 0.35, 0.2), L(SFX + "wooden_02.ogg", 0, 0.2, db=-10)] for f in (392.0, 440.0, 349.23)])
    R["coin"] = (-23, False, [[note(GLOCK, f, 0, -1, 0.3, 0.2), note(GLOCK, f * 1.335, 0.055, 0, 0.45, 0.3)] for f in (1318.5, 1396.9, 1480.0)])
    R["sparkle"] = (-26, False, [sparkle(n) for n in ((2093, 2637, 3136, 2349), (2349, 3136, 2637, 3520), (2637, 2093, 3520, 3136))])
    R["fanfare"] = (-19, False, [fanfare(p) for p in ((C5, E5, G5, C6), (G4, C5, E5, C6))])
    # Finds in the world ------------------------------------------------------------------------
    R["rubber_duck"] = (-20, False, [[L(fs(685067), 0.3, 0.6, speed=s, fout=0.1)] for s in (1.0, 1.1, 0.92)])
    R["phone_ring"] = (-20, False, [[L(fs(332073), 0.0, 2.6, fout=1.4)]])
    R["tv_static"] = (-26, False, [[L(fs(524204), 1.0, 0.9, fin=0.04, fout=0.15)]])
    # Juno's line opening: a real handset's squelch.
    R["radio"] = (-25, False, [[L(fs(524204), a, 0.32, db=-4, fin=0.01, fout=0.05), L(fs(524205), 0.03, 0.22, at=0.26)] for a in (0.6, 2.2, 3.7)])
    # A planet's finish moment at 100% ------------------------------------------------------------
    # Rime, the ice opens (planet/planets/rime/rime_finish.gd). A lake's ice giving: real lake ice
    # singing, slowed to a groan, over slowed metal for the weight.
    R["ice_groan"] = (-19, True, [
        [L(fs(497048), 2.6, 1.9, speed=0.32, hi=1800, fin=0.3, fout=2.5), L(fs(172411), 28.6, 2.4, speed=0.45, db=-10, hi=900, fin=0.5, fout=2.0)],
        [L(fs(497048), 3.3, 1.6, speed=0.4, hi=2000, fin=0.25, fout=2.2), L(fs(172411), 1.2, 2.0, speed=0.5, db=-11, hi=900, fin=0.4, fout=1.8)]])
    # A dry crack running out across the ice for nine seconds: single cracks first, then it runs.
    R["ice_crack"] = (-17, True, [[
        L(fs(316603), 0.1, 2.0, lo=300, fout=0.4), L(fs(342546), 0.9, 1.2, at=1.6, db=-3, lo=300), L(fs(452645), 0.2, 1.3, at=2.8, db=-3, lo=300),
        L(fs(316603), 5.4, 3.7, at=3.6, lo=300, fin=0.2, fout=0.8), L(fs(329744), 5.6, 2.3, at=6.2, db=-2, lo=300, fout=0.8),
        L(fs(452645), 4.6, 1.7, at=7.2, db=-5, lo=300, fout=1.2)]])
    # Warm water meets cold air: one soft breath of steam.
    R["steam_breath"] = (-25, True, [[
        L(fs(542585), 0.5, 4.2, speed=0.8, hi=5000, fin=1.2, fout=2.4), L(fs(416080), 0.02, 2.4, speed=0.5, db=-8, hi=4000, fin=0.6, fout=1.8, at=0.4)]])
    # The northern lights: a wine glass singing and a struck bowl, both raised, under thin high air.
    R["aurora_shimmer"] = (-25, True, [[
        L(fs(396293), 6.0, 10.0, lo=500, fin=3.5, fout=4.5), L(fs(616335), 0.3, 6.5, speed=2.0, db=-9, at=2.0, lo=600, fin=1.5, fout=2.5),
        L(fs(396293), 8.0, 9.0, speed=1.5, db=-7, at=3.0, lo=700, fin=3.0, fout=3.0), L(fs(521820), 36.0, 10.0, lo=2500, db=-13, fin=4.0, fout=4.0)]])
    # Ochre, water comes back to the pit (story/finish/ochre_finish.gd, cues in
    # data/planets/ochre/finish_shots.json). One sound per shot, each fading in and out on its own.
    # Dry ground darkening and beading: a seep among stones, a few drips.
    R["ochre_seep"] = (-29, True, [[
        L(fs(454336), 24.0, 6.0, lo=300, hi=4500, fin=2.0, fout=1.5), L(fs(514967), 1.0, 4.3, lo=600, hi=4500, db=-6, at=1.5, fin=1.0, fout=1.5)]])
    # The spring wells up and fills its pool.
    R["ochre_well"] = (-24, True, [[
        L(fs(438841), 12.5, 6.5, hi=3500, fin=1.5, fout=1.5), L(fs(394304), 5.5, 6.0, hi=3500, db=-8, at=0.5, fin=2.5, fout=1.5)]])
    # Over the rim: a thin fall on rock.
    R["ochre_fall"] = (-23, True, [[L(fs(727804), 39.0, 6.0, lo=150, hi=5000, fin=0.8, fout=1.5)]])
    # A small stream down the stone benches.
    R["ochre_stream"] = (-24, True, [[
        L(fs(446019), 26.0, 5.5, hi=4000, fin=0.8, fout=1.5), L(fs(242184), 6.0, 5.5, hi=4000, db=-6, fin=0.8, fout=1.5)]])
    # The pond fills: calm lapping.
    R["ochre_pond"] = (-26, True, [[
        L(fs(464801), 8.0, 6.0, hi=3500, fin=1.2, fout=2.0), L(fs(518467), 27.0, 6.0, db=-10, hi=3000, fin=1.5, fout=2.0)]])
    # The wind pump starts to turn: a real windmill starting, on a soft wind.
    R["ochre_pump"] = (-24, True, [[
        L(fs(611148), 1.0, 6.0, hi=5000, fin=0.8, fout=2.0), L(fs(718973), 45.0, 6.5, db=-10, lo=150, fin=2.0, fout=2.5)]])
    # One soft glint as the mirrors flash: a struck bowl and a singing glass, raised.
    R["ochre_glint"] = (-27, True, [[
        L(fs(616335), 0.3, 6.2, speed=2.5, lo=900, fin=0.15, fout=1.6), L(fs(396293), 6.0, 4.0, speed=2.0, db=-10, lo=900, fin=0.5, fout=0.8)]])
    # From the air: one wide calm swell of wind over the green pit.
    R["ochre_swell"] = (-24, True, [[
        L(fs(718973), 20.0, 7.0, lo=180, hi=2500, fin=3.0, fout=3.0), L(fs(825860), 85.0, 7.0, db=-8, lo=400, fin=3.0, fout=3.0),
        L(fs(616335), 0.3, 3.4, speed=0.5, lo=160, db=-12, at=0.3, fin=2.5, fout=3.0)]])
    # Anvil, the last furnace goes out (planet/planets/anvil/finish_scene.gd, its CUES).
    # A real gas forge roaring with a fire's hiss, falling away from 6 s and gone by 12.
    R["anvil_furnace"] = (-23, True, [[
        L(fs(765947), 2.0, 12.0, speed=0.98, lo=60, hi=3500, fin=0.8, fout=6.2), L(fs(382616), 19.0, 11.0, db=-9, lo=200, hi=5000, fin=0.8, fout=5.5)]])
    # The tap opens: thick, slow metal running down the channel, spitting a little.
    R["anvil_pour"] = (-24, True, [[
        L(fs(438841), 20.0, 5.2, speed=0.65, hi=1800, fin=0.8, fout=2.5), L(fs(382616), 59.0, 7.6, db=-6, lo=500, hi=6000, fin=0.6, fout=2.5)]])
    # The pour reaches the pool: a soft quench, not a blast.
    R["anvil_quench"] = (-25, True, [[
        L(fs(395864), 2.0, 5.0, lo=200, hi=4500, fin=0.6, fout=3.2), L(fs(542585), 13.2, 4.0, db=-9, hi=3500, fin=0.8, fout=2.4)]])
    # The channel cools: slow ticks of cooling metal, a little deeper than an engine's.
    R["anvil_cooling"] = (-27, True, [[
        L(fs(539514), 26.0, 6.4, speed=0.72, lo=250, hi=5000, fin=0.3, fout=3.0)]])
    # The first shoots along the channel: one light rustle.
    R["anvil_shoots"] = (-31, True, [[
        L(fs(350699), 15.5, 4.5, lo=300, hi=3000, fin=1.2, fout=1.8)]])
    # The last smoke drifts off: open air over a high chimney.
    R["anvil_air"] = (-26, True, [[
        L(fs(718973), 44.0, 8.0, lo=150, hi=3000, fin=2.0, fout=3.5), L(fs(829000), 78.0, 8.0, db=-8, lo=150, fin=2.5, fout=3.0)]])
    # The haze thins to blue: the first birds, far off, two calls with room between them.
    R["anvil_birds"] = (-29, True, [[
        L(fs(188370), 0.4, 1.6, lo=500, hi=6000, fout=0.4), L(fs(855953), 11.1, 2.4, at=2.6, db=-5, lo=700, hi=6500, fout=0.5)]])
    # The foundry's last ring, cooling in its mould: one soft ring-out.
    R["anvil_ring"] = (-26, True, [[
        L(fs(424982), 0.98, 5.0, speed=0.8, lo=150, hi=4000, fin=0.03, fout=4.0)]])
    # Tidewell, the tide comes in clean (planet/planets/tidewell/finish_film.gd, finish.json).
    # Grey, still water: hardly a lap.
    R["tidewell_still"] = (-31, True, [[
        L(fs(464801), 26.0, 7.0, hi=1800, fin=1.5, fout=2.0), L(fs(824106), 33.0, 7.0, db=-10, lo=90, hi=900, fin=2.0, fout=2.0)]])
    # The tide line comes in: one long wave, slowed, that builds for seven seconds and runs past.
    R["tidewell_tide"] = (-21, True, [[
        L(fs(578524), 2.0, 6.4, speed=0.6, at=1.4, hi=5000, fin=2.0, fout=3.0), L(fs(824106), 34.0, 11.5, db=-10, lo=90, fin=6.0, fout=4.0)]])
    # The reef lights up: a glow under the surface, water close round the ears and a glass singing.
    R["tidewell_reef"] = (-26, True, [[
        L(fs(567347), 25.0, 7.5, db=-2, lo=160, hi=900, fin=1.8, fout=3.0), L(fs(396293), 6.0, 7.0, speed=1.0, db=-7, lo=500, hi=4000, fin=2.5, fout=3.0)]])
    # The fish come back: small bubbles going by.
    R["tidewell_fish"] = (-31, True, [[
        L(fs(464187), 4.0, 2.2, lo=250, hi=2800, fin=0.5, fout=1.0), L(fs(464187), 11.0, 2.4, at=2.4, db=-4, lo=250, hi=2800, fin=0.6, fout=1.2)]])
    # The bell buoy: a real one, one toll across the water.
    R["tidewell_bell"] = (-23, True, [[
        L(fs(675693), 7.40, 3.4, lo=120, hi=3500, fin=0.01, fout=2.6)]])
    # Lamps waking one after another along the horizon: soft single notes, far apart, going quiet.
    lamps = ((0.0, D5, 0), (0.9, A4, -3), (1.9, F5, -3), (3.0, D5, -6), (4.2, A5, -8))
    R["tidewell_lamps"] = (-29, True, [[note(KALIMBA, f, t, d, 1.8, 1.4) for t, f, d in lamps]])
    # Lumi watching over the lit water: calm lapping to the end.
    R["tidewell_watch"] = (-28, True, [[
        L(fs(464801), 8.0, 7.0, hi=3000, fin=1.5, fout=2.8), L(fs(824106), 40.0, 7.0, db=-9, lo=90, hi=1500, fin=2.0, fout=2.8)]])
    # Rime's story chapters: the shared ice ----------------------------------------------------
    # One clear ice note, every take on the same C6, so a puzzle can play a tune with pitch. The
    # strikes are ice (a cube, a stone on pond ice, a snapped icicle); a plucked wine glass with
    # nearly the same partials as the cube lets the note ring on.
    glass = lambda at: L(fs(209581), at, 1.5, speed=C6 / 1140.0, db=-4, lo=500, hi=6000, fin=0.001, fout=1.0)
    cube = lambda db: L(fs(206160), 0.374, 0.9, speed=C6 / 1124.5, db=db, lo=500, hi=6000, fin=0.001, fout=0.5)
    R["ice_ring"] = (-25, MONO, [
        [glass(25.2), cube(-1), L(fs(147894), 22.63, 0.32, speed=C6 / 1147.0, db=-8, lo=700, hi=6000, fout=0.2)],
        [glass(19.51), cube(-5), L(fs(837691), 0.02, 0.45, speed=C6 / 1006.0, db=-5, lo=500, hi=6000, fout=0.3)],
        [glass(13.92), cube(-4), L(fs(677717), 7.045, 0.4, speed=C6 / 2 / 543.0, db=-4, lo=300, hi=6000, fout=0.25)]])
    # The lake sings: the long falling note a crack sends through real lake ice, then its moan.
    # (613571 has a bird calling in places: these cuts keep clear of it. Its two sides are
    # out of phase and would cancel on one speaker, so only one is used.)
    R["ice_sing"] = (-23, True, [
        [L(fs(737896), 22.8, 4.4, speed=1.25, lo=90, hi=4000, fin=0.02, fout=2.4), L(fs(613571), 44.4, 2.1, side=0, speed=0.8, at=1.6, db=-6, lo=130, hi=1500, fin=0.4, fout=1.4)],
        [L(fs(613571), 35.4, 1.4, side=0, speed=0.55, lo=130, hi=2500, fin=0.02, fout=1.2), L(fs(613571), 139.3, 2.4, side=0, speed=0.85, at=1.5, db=-6, lo=130, hi=1500, fin=0.3, fout=1.2)],
        [L(fs(613571), 117.35, 2.65, side=0, speed=0.72, lo=130, hi=2000, fin=0.05, fout=1.4), L(fs(737896), 22.9, 3.2, speed=1.7, at=0.1, db=-7, lo=120, hi=3500, fin=0.03, fout=1.6)]])
    # One deep crack through the lake, answered from the far shore. (ice_crack is the long one the
    # finish film cuts to, so this has its own name.)
    R["lake_crack"] = (-20, True, [
        [L(fs(737896), 39.9, 2.0, lo=80, hi=5000, fout=1.4), L(fs(426852), 14.62, 2.08, db=-5, at=0.02, lo=150, hi=5000, fout=1.2)],
        [L(fs(737896), 52.33, 1.8, speed=0.9, lo=80, hi=5000, fout=1.3), L(fs(426852), 16.76, 1.7, db=-5, lo=150, hi=5000, fout=1.2)],
        [L(fs(737896), 43.84, 2.6, lo=80, hi=5000, fin=0.01, fout=2.2), L(fs(426852), 10.98, 1.9, db=-4, lo=150, hi=5000, fout=1.4)]])
    # A heavy lens turned one notch on its iron stand: a short rub of iron, then it drops in.
    R["ice_turn"] = (-28, MONO, [
        [L(fs(743262), a, 0.09, db=-13, lo=250, hi=3000, fin=0.02, fout=0.03), L(fs(386208), b, 0.07, speed=0.6, at=0.07, db=-7, lo=200, hi=4500, fout=0.05),
         L(fs(848517), 0.044, 0.074, speed=v, at=0.07, db=-3, lo=150, hi=4500, fout=0.05), L(fs(268055), c, 0.3, at=0.07, db=-1, lo=90, hi=3000, fout=0.18)]
        for a, b, v, c in ((0.02, 3.125, 0.6, 8.385), (0.10, 3.2, 0.52, 6.88), (0.18, 3.265, 0.68, 8.385))])
    # Ice gives way to water: drips off thawing icicles, quicker, and a thin stream starts under them.
    R["ice_thaw"] = (-27, True, [
        [L(fs(217410), a, 3.4, db=-4, lo=900, hi=6000, fin=0.05, fout=1.6), L(fs(446019), b, 3.1, db=0, at=0.7, lo=300, hi=4500, fin=2.2, fout=0.9)]
        for a, b in ((40.2, 23.0), (52.0, 26.0))])
    # A heavy block breaks loose and starts to slide.
    R["ice_push"] = (-25, MONO, [
        [L(fs(558254), 0.03, 0.8, lo=120, hi=4000, fin=0.01, fout=0.2), L(fs(379329), 2.0, 0.7, db=-10, at=0.08, lo=300, hi=5000, fin=0.12, fout=0.3)],
        [L(fs(466272), 0.04, 0.5, speed=0.8, lo=90, hi=4000, fin=0.01, fout=0.2), L(fs(844329), 5.55, 0.7, db=-3, at=0.05, lo=110, fin=0.1, fout=0.3)]])
    # It comes to rest against the next one: two heavy stone blocks, with a rock on lake ice.
    R["ice_stop"] = (-24, MONO, [
        [L(fs(268055), a, 0.5, lo=80, hi=5000, fout=0.3), L(fs(591152), 0.005, 0.45, speed=v, db=-9, lo=150, hi=4000, fout=0.4)]
        for a, v in ((5.395, 0.85), (1.63, 0.75), (2.93, 0.95))])
    # The camp's bell: an old dinner bell, struck by hand outdoors.
    R["camp_bell"] = (-24, True, [
        [L(fs(574664), a, 3.8, lo=200, hi=5000, fin=0.002, fout=2.6)] for a in (8.05, 27.45)])
    # A lamp comes on: the switch, then the gas catches softly.
    R["lamp_on"] = (-30, MONO, [
        [L(fs(631539), 0.65, 0.2, db=-2, lo=150, hi=4500, fout=0.12), L(fs(751151), 1.56, 0.5, db=-7, at=0.09, lo=110, hi=1100, fin=0.08, fout=0.3)],
        [L(fs(139961), 4.985, 0.25, db=-2, lo=150, hi=4500, fout=0.15), L(fs(751151), 1.96, 0.55, db=-9, at=0.09, lo=110, hi=1100, fin=0.12, fout=0.35)]])
    return R


# Loops recorded as OGG (Audio.loop plays them): name: (level dB, seconds, cross, layers). A block
# sliding over ice: a stone slab for the weight, a skate's hiss for the ice. Skate blades gliding.
def ogg_loops():
    return {
        "ice_slide": (-29, 3.2, 1.0, [L(fs(578491), 0.6, 4.4, hi=600, lo=100, fin=0, fout=0), L(fs(379329), 2.2, 4.4, db=-7, lo=300, hi=4500, fin=0, fout=0)]),
        "skate_glide": (-32, 5.0, 1.5, [L(fs(379329), 0.9, 6.6, lo=200, hi=5000, fin=0, fout=0)])}


def ogg_loop(want, seconds, cross, layers):
    """Even in level all the way round, and no fade at the ends: it must join itself."""
    x = mix(layers)
    x = np.repeat(x.mean(1, keepdims=True), 2, 1)
    x = loop(x, seconds, cross)
    n = len(x)
    slow = np.sqrt(uniform_filter1d((x ** 2).mean(1), int(0.35 * SR), mode="wrap"))
    x *= (slow.mean() / slow)[:, None]
    ring = lambda y: np.vstack([y[-SR // 2:], y, y[:SR // 2]])  # noqa: E731
    for _ in range(4):
        x = limit(ring(x * 10 ** ((want - loudness(ring(x))) / 20)), 0.4)[SR // 2:SR // 2 + n]
    return x


# Short hits start on the hit: nothing quiet before it.
AT_ONCE = {"click", "tick", "focus", "dig", "zap", "clunk", "thunk", "thud", "crunch", "rubber_duck", "ding", "coin", "buy", "ice_ring", "ice_stop", "camp_bell", "lamp_on"}


def from_onset(x):
    m = np.abs(x).max(1)
    return x[max(0, int(np.argmax(m > 0.12 * m.max())) - int(0.003 * SR)):]


def write(name, k, x, stereo):
    base = "%s_%d" % (name, k + 1)
    out = os.path.join(ROOT, "audio/sfx", base)
    two = stereo and stereo != MONO
    pcm = (np.clip(x if two else x.mean(1), -1, 1) * 32767).astype("<i2")
    if not stereo:
        wavfile.write(out + ".wav", SR, pcm)
        return base + ".wav"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "2" if two else "1", "-i", "-", "-c:a", "libvorbis",
                    "-q:a", "6", "-map_metadata", "-1", "-fflags", "+bitexact", out + ".ogg"], input=pcm.tobytes(), check=True)
    return base + ".ogg"


def main():
    table = os.path.join(ROOT, "data/sound_files.json")
    data = json.load(open(table)) if os.path.exists(table) else {"_doc": "", "sounds": {}}
    data["_doc"] = ("Recorded effects (audio/sfx/) by the name the game plays them under. autoload/Audio.gd puts them in "
                    "place of the synthesized sound of that name. Mixed by tools/build_sounds.py; sources and licences: "
                    "docs/ASSET_SOURCES.md. keep_for: a tag that still gets the synthesized sound (the scoop's layers).")
    only = [s for s in ARGS.only.split(",") if s]
    for name, (want, stereo, takes) in recipes().items():
        if only and name not in only:
            continue
        files = []
        for k, layers in enumerate(takes):
            x = mix(layers)
            if not stereo or stereo == MONO:
                x = np.repeat(x.mean(1, keepdims=True), 2, 1)
            if name in AT_ONCE:
                x = from_onset(x)
            x = level(x, want, 0.66)
            files.append(write(name, k, x, stereo))
            w = np.abs(np.fft.rfft(x.mean(1))) ** 2
            f = np.fft.rfftfreq(len(x), 1 / SR)
            print("%-18s %.2f s  loud %.1f (want %.1f)  peak %.2f  under 80 Hz %.0f%%" % (
                files[-1], len(x) / SR, loudness(x), want, np.abs(x).max(), 100 * w[f < 80].sum() / w.sum()))
        data["sounds"][name] = files
    if not only or "cradle_drive" in only:
        x = loop(mix([L(fs(455042), 3.0, 6.0, lo=70), L(fs(347576), 2.0, 6.0, db=-7)]), 4.0, 1.0)
        x = np.repeat(x.mean(1, keepdims=True), 2, 1)
        x *= 0.63 / np.abs(x).max()
        wavfile.write(os.path.join(ROOT, "audio/sfx/cradle_drive_1.wav"), SR, (x[:, 0] * 32767).astype("<i2"))
        data["loops"] = sorted(set(data.get("loops", [])) | {"cradle_drive"})
        data["keep_for"] = {"scoop": ["whoosh", "servo", "sparkle"]}
        # Names the game plays for a refusal and an upgrade that had no sound of their own.
        data["sounds"]["error"] = data["sounds"]["buzz"]
        data["sounds"]["upgrade"] = data["sounds"]["confirm"]
        data["sounds"]["cradle_drive"] = ["cradle_drive_1.wav"]
        print("cradle_drive loop: loud %.1f" % loudness(x))
    if not only or "lake_lap" in only:
        # Open water lapping in the lead Rime's ice leaves (rime_finish.gd plays it on from 12 s).
        x = loop(mix([L(fs(464801), 8.0, 16.0, lo=140, hi=2800)]), 12.0, 3.0)
        x = np.repeat(x.mean(1, keepdims=True), 2, 1)
        x *= 10 ** (-24 / 20) / np.sqrt((x ** 2).mean())
        x = limit(x, 0.5)
        wavfile.write(os.path.join(ROOT, "audio/sfx/lake_lap_1.wav"), SR, (x[:, 0] * 32767).astype("<i2"))
        data["loops"] = sorted(set(data.get("loops", [])) | {"lake_lap"})
        data["sounds"]["lake_lap"] = ["lake_lap_1.wav"]
        print("lake_lap loop: %.0f s, rms %.1f dBFS, peak %.2f" % (len(x) / SR, 10 * np.log10((x ** 2).mean()), np.abs(x).max()))
    for name, spec in ogg_loops().items():
        if only and name not in only:
            continue
        x = ogg_loop(*spec)
        data["sounds"][name] = [write(name, 0, x, MONO)]
        data["loops"] = sorted(set(data.get("loops", [])) | {name})
        print("%s loop: %.2f s, loud %.1f, peak %.2f" % (name, len(x) / SR, loudness(x), np.abs(x).max()))
    print("note pitches: " + ", ".join("%s %.1f Hz" % kv for kv in _pitch.items()))
    json.dump(data, open(table, "w"), indent=1)
    open(table, "a").write("\n")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--only", default="")
    ARGS = ap.parse_args()
    main()
