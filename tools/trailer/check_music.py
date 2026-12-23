#!/usr/bin/env python3
"""Check the trailer music by numbers: level per section, spectrum, clicks, holes, chop, cue timing.

  python3 tools/trailer/check_music.py music.wav cues.json
"""
import json
import sys
import numpy as np
from mix_audio import SR, loudness, read

x = read(sys.argv[1])
cues = json.load(open(sys.argv[2]))
db = lambda v: 20 * np.log10(v + 1e-9)
mono = x.mean(1)
print("integrated %.1f LUFS, true peak %.2f dB, clipped samples %d, DC %.5f, %.2f s" %
      (*loudness(x), (np.abs(x) > .999).sum(), np.abs(x.mean(0)).max(), len(x) / SR))
bands = ((30, 80), (80, 250), (250, 800), (800, 2500), (2500, 6000), (6000, 16000))
print("section        LUFS  peak  width  " + "  ".join("%d-%d" % b for b in bands))
for s in cues["sections"]:
    y = x[int(s["start"] * SR):int(s["end"] * SR)]
    power = np.abs(np.fft.rfft(y.mean(1))) ** 2
    f = np.fft.rfftfreq(len(y), 1 / SR)
    share = [10 * np.log10(power[(f >= a) & (f < b)].sum() / power.sum() + 1e-9) for a, b in bands]
    side = db((y[:, 0] - y[:, 1]).std()) - db((y[:, 0] + y[:, 1]).std())
    print("%-13s %5.1f %5.1f %5.1f   " % (s["name"], loudness(y)[0], db(np.abs(y).max()), side) + "  ".join("%6.1f" % v for v in share))
frame = SR // 100
rms = db(np.sqrt((mono[:len(mono) // frame * frame].reshape(-1, frame) ** 2).mean(1)))
print("each bar, dB rms:", " ".join("%.0f" % db(mono[int(b * SR):int(b * SR) + 2 * SR].std()) for b in cues["bars"][:-1]))
low = [k / 100 for k in range(len(rms)) if rms[k] < -55]
runs = []
for v in low:
    if runs and v - runs[-1][1] < .03:
        runs[-1][1] = v
    else:
        runs.append([v, v])
print("quieter than -55 dB:", [(round(a, 2), round(b + .01, 2)) for a, b in runs if b - a > .05])
# A click is one sample-to-sample step far above its neighbourhood's.
step = np.abs(np.diff(x, 2, axis=0)).max(1)
n = 64
blocks = step[:len(step) // n * n].reshape(-1, n)
crest = blocks.max(1) / (np.median(blocks, 1) + 1e-5)
quiet = np.repeat(rms, frame // n + 1)
bad = [round(k * n / SR, 3) for k in np.flatnonzero((crest > 25) & (blocks.max(1) > .02))]
print("suspected clicks:", bad)
# Chop: how much of the level's movement in sustained parts sits at 6-20 Hz.
env = 10 ** (rms / 20)
for s in cues["sections"]:
    e = env[int(s["start"] * 100):int(s["end"] * 100)]
    p = np.abs(np.fft.rfft((e - e.mean()) * np.hanning(len(e)))) ** 2
    f = np.fft.rfftfreq(len(e), .01)
    print("chop %-13s %.2f" % (s["name"], p[(f > 6) & (f < 20)].sum() / p[f > .4].sum()), end=" ")
print()
# Where the attack really is, against the cue.
flux = np.zeros(len(mono) // 120)
win = np.hanning(960)
mag = np.array([np.log1p(200 * np.abs(np.fft.rfft(mono[max(0, i * 120 - 480):max(0, i * 120 - 480) + 960] * win[:len(mono[max(0, i * 120 - 480):max(0, i * 120 - 480) + 960])], 960))) for i in range(len(flux))])
flux[1:] = np.maximum(0, np.diff(mag, axis=0)).sum(1)
for name, t in list(cues["cues"].items()) + [("planet%d" % (n + 1), v) for n, v in enumerate(cues["planet_hits"])]:
    a, b = max(0, int((t - .08) * 400)), int((t + .08) * 400)
    if b < len(flux):
        k = a + int(flux[a:b].argmax())
        print("%s %+0.0f ms (x%.1f)" % (name, (k / 400 - t) * 1000, flux[k] / (np.median(flux[max(0, a - 200):b + 200]) + 1e-6)), end=" | ")
print()
