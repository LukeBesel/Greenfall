#!/usr/bin/env python3
"""Q12 (issue #98): luminance at the key E spots of a night yard, from a q12 run's log.
Usage: tools/claude/q12_stats.py LOG [LOG...]  [--md]
For each `[q12] shot` line: the whole frame (tools/frame_stats.py's mean, p5, p95, crushed %),
then the spot: a box of half-size r round where the station's middle (0.7 m up) lands on screen,
with Lumi's own body masked out (he stands between the camera and the spot):
  spot   mean luminance of the box (0..255, Rec.709 on the 8-bit values)
  rms    RMS contrast in the box (std / mean): how much detail the station shows
  span   p95 - p5 in the box (luminance levels a station's shapes spread over)
  weber  (spot - surround) / surround, surround = a ring 1r..2.5r out (Lumi masked too):
         does the station stand out of its ground
  dark   share of box pixels under 20/255 (lost in the dark at a typical monitor's black level)
Frames are matched by the path printed in the log; coordinates in the log are in the viewport's
own space (vw x vh) and scaled to the PNG."""
import re
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, __file__.rsplit("/", 3)[0] + "/tools")
from frame_stats import stats  # noqa: E402

SHOT = re.compile(r"\[q12\] shot (\S+) spot=(\w+) variant=(\w+) sx=(-?\d+) sy=(-?\d+) r=(\d+) lx=(-?\d+) ly=(-?\d+) vw=(\d+) vh=(\d+) cam_d=([\d.]+) behind=(\w+)")


def lum_of(path):
    a = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32)
    return a @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)


def spot_stats(path, sx, sy, r, lx, ly, vw, vh):
    lum = lum_of(path)
    h, w = lum.shape
    k = w / vw
    sx, sy, r, lx, ly = sx * k, sy * k, max(r * k, 8.0), lx * k, ly * k
    yy, xx = np.mgrid[0:h, 0:w]
    lumi = (np.abs(xx - lx) < 0.75 * r) & (yy > ly - 0.9 * r) & (yy < ly + 1.0 * r)
    box = (np.abs(xx - sx) <= r) & (np.abs(yy - sy) <= r) & ~lumi
    ring = (np.abs(xx - sx) <= 2.5 * r) & (np.abs(yy - sy) <= 2.5 * r) & ~((np.abs(xx - sx) <= r) & (np.abs(yy - sy) <= r)) & ~lumi
    b = lum[box]
    s = lum[ring]
    m = float(b.mean())
    sm = float(s.mean())
    return {"spot": m, "rms": float(b.std()) / max(m, 1e-3), "span": float(np.percentile(b, 95) - np.percentile(b, 5)),
            "weber": (m - sm) / max(sm, 1e-3), "dark": float((b < 20).mean() * 100), "sur": sm,
            "lumi": float(lum[lumi].mean()) if lumi.any() else 0.0}


def main():
    md = "--md" in sys.argv
    rows = []
    for logp in [a for a in sys.argv[1:] if not a.startswith("--")]:
        planet = logp.rsplit("/", 1)[-1].split(".")[0]
        seen = set()
        for line in open(logp, errors="replace"):
            m = SHOT.search(line)
            if not m or m.group(1) in seen:
                continue
            seen.add(m.group(1))
            path, spot, var = m.group(1), m.group(2), m.group(3)
            sx, sy, r, lx, ly, vw, vh = (float(m.group(i)) for i in range(4, 11))
            try:
                f = stats(path)
                s = spot_stats(path, sx, sy, r, lx, ly, vw, vh)
            except FileNotFoundError:
                continue
            rows.append((planet, spot, var, f, s))
    if md:
        print("| planet | spot | variant | frame mean | frame p5/p95 | spot mean | surround | weber | rms | span | dark<20 % |")
        print("|---|---|---|---|---|---|---|---|---|---|---|")
    else:
        print("%-9s %-5s %-13s %6s %5s %5s | %6s %6s %6s %5s %5s %6s %6s" % ("planet", "spot", "variant", "mean", "p5", "p95", "spot", "surr", "weber", "rms", "span", "dark%", "lumi"))
    for planet, spot, var, f, s in rows:
        if md:
            print("| %s | %s | %s | %.1f | %.0f / %.0f | %.1f | %.1f | %+.2f | %.2f | %.0f | %.1f |" % (
                planet, spot, var, f["mean"], f["p5"], f["p95"], s["spot"], s["sur"], s["weber"], s["rms"], s["span"], s["dark"]))
        else:
            print("%-9s %-5s %-13s %6.1f %5.0f %5.0f | %6.1f %6.1f %+6.2f %5.2f %5.0f %6.1f %6.1f" % (
                planet, spot, var, f["mean"], f["p5"], f["p95"], s["spot"], s["sur"], s["weber"], s["rms"], s["span"], s["dark"], s["lumi"]))


if __name__ == "__main__":
    main()
