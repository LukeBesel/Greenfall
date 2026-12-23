#!/usr/bin/env python3
"""Mixes one area's recorded sounds (a chapter, a planet's weather, ...) from CC0 recordings.

  python3 tools/build_area_sounds.py --src DIR --area tw_lost [--only=tw_lost_bell,...]

The mixed files are in the repo, so this is only needed to change one. DIR holds fs/<freesound id>.ogg
and meta/<freesound id>.json {"title", "user", "lic"}. The recipes are in tools/sounds/<area>.py:

  from build_sounds import L, fs, note, KALIMBA, MARIMBA, GLOCK
  def shots():  # name: (loudness, stereo, [take, take, ...]), a take is a list of layers
      return {"tw_lost_bell": (-24, True, [[L(fs(675693), 7.4, 3.0, lo=120)]])}
  def loops():  # name: (rms dB, seconds, crossfade s, layers[, blur s])
      return {"tw_lost_under": (-34, 14.0, 3.0, [L(fs(567347), 4.0, 17.5, hi=900)])}
  FINE = {"tw_lost_winch": "a pawl: clicks are what it is"}  # sounds that may fail the click rule, and why

  GAIN_DB = -8.0  # optional: how much softer the area's one-shots play in the game (film cues and loops as mixed)
It writes audio/sfx/<area>/, data/sounds/<area>.json and the source list docs/sounds/<area>.md, and
measures every file as tools/check_audio.py does. It ends with an error if a sound fails or a source
is not CC0.
"""
import argparse, importlib, json, os, re, subprocess, sys
import numpy as np
from scipy.signal import butter, sosfiltfilt

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "sounds")]
import build_sounds as bs
import build_planet_sounds as bp
import check_audio as ca

ROOT, SR = bs.ROOT, bs.SR


def write(area, name, k, x, stereo):
    d = os.path.join(ROOT, "audio/sfx", area)
    os.makedirs(d, exist_ok=True)
    file = "%s_%d.ogg" % (name, k + 1)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                    "-ac", "2" if stereo else "1", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "5",
                    os.path.join(d, file)], input=x.astype("<f4").tobytes(), check=True)
    return area + "/" + file


def measure(name, file, x, fine):
    m = x.mean(1)
    beat, hz = ca.rotor(m, SR)[:2]
    clicks, low = ca.clicks_per_s(m, SR), bp.low_share(x)
    faults = []
    if beat > 0.12:
        faults.append("a steady beat, %.2f at %.0f Hz" % (beat, hz))
    if low > 30:
        faults.append("%.0f%% below 80 Hz" % low)
    if clicks > 2.0 and len(m) >= SR and name not in fine:
        faults.append("%.1f clicks/s" % clicks)
    print("%-34s %5.2f s  loud %6.1f  rms %6.1f  peak %.2f  low %2.0f%%  clicks %4.1f  beat %.2f  %s" % (
        file, len(m) / SR, bs.loudness(x), bp.rms_db(x), np.abs(x).max(), low, clicks, beat,
        "FAIL " + "; ".join(faults) if faults else "ok"))
    return not faults


def make_loop(rms, seconds, cross, layers, blur=0.0):
    x = bp.even(bs.mix(layers))
    if len(x) < (seconds + cross) * SR:
        sys.exit("a loop of %.1f s with a %.1f s crossfade needs %.1f s of sound" % (seconds, cross, seconds + cross))
    x = bs.loop(x, seconds, cross)
    if blur > 0.0:
        x = bp.diffuse(x, blur)
    x = sosfiltfilt(butter(2, 60, "hp", fs=SR, output="sos"), np.concatenate([x, x, x]), axis=0)[len(x):2 * len(x)]
    return bs.limit(x * 10 ** ((rms - bp.rms_db(x)) / 20), 0.7)


def sources(area, title, used):
    rows = ["# Sound sources: %s" % title, "",
            "Every recording is [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/), read on its page; "
            "Freesound's high-quality previews. Mixed by [tools/build_area_sounds.py](../../tools/build_area_sounds.py) "
            "from [tools/sounds/%s.py](../../tools/sounds/%s.py). Measured, not heard." % (area, area), "",
            "| Recording | Author | Source | Used in |", "|---|---|---|---|"]
    for i in sorted(used, key=int):
        m = json.load(open(os.path.join(ARGS.src, "meta", i + ".json")))
        if "publicdomain/zero" not in m["lic"]:
            sys.exit("freesound %s is not CC0: %s" % (i, m["lic"]))
        name = m["title"].rsplit(" by ", 1)[0].replace("|", "/")
        rows.append("| %s | %s | https://freesound.org/people/%s/sounds/%s/ | %s |" % (
            name, m["user"], m["user"], i, ", ".join(sorted(used[i]))))
    open(os.path.join(ROOT, "docs/sounds", area + ".md"), "w").write("\n".join(rows) + "\n")


def main():
    mod = importlib.import_module(ARGS.area)
    shots = mod.shots() if hasattr(mod, "shots") else {}
    loops = mod.loops() if hasattr(mod, "loops") else {}
    fine = getattr(mod, "FINE", {})
    only = [s for s in ARGS.only.split(",") if s]
    table, used, good = {}, {}, True
    for name, recipe in list(shots.items()) + list(loops.items()):
        looped = name in loops
        takes = [recipe[3]] if looped else recipe[2]
        for layers in takes:
            for o in layers:
                i = re.fullmatch(r"fs/(\d+)\.ogg", o["src"]).group(1)
                used.setdefault(i, set()).add(name)
        table[name] = ["%s/%s_%d.ogg" % (ARGS.area, name, k + 1) for k in range(len(takes))]
        if only and name not in only:
            continue
        for k, layers in enumerate(takes):
            if looped:
                x, stereo = make_loop(*recipe), True
            else:
                x, stereo = bs.level(bs.mix(layers), recipe[0], 0.66), recipe[1]
                if not stereo:
                    x = np.repeat(x.mean(1, keepdims=True), 2, 1)
            good = measure(name, write(ARGS.area, name, k, x, stereo), x, fine) and good
    sources(ARGS.area, getattr(mod, "TITLE", ARGS.area), used)
    data = {"_doc": "Made by tools/build_area_sounds.py from tools/sounds/%s.py. Sources: docs/sounds/%s.md." % (ARGS.area, ARGS.area),
            "sounds": table, "loops": sorted(loops), "gain_db": getattr(mod, "GAIN_DB", 0.0)}
    with open(os.path.join(ROOT, "data/sounds", ARGS.area + ".json"), "w") as f:
        json.dump(data, f, indent=1)
        f.write("\n")
    if not good:
        sys.exit("some sounds fail: change the recipe")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--area", required=True)
    ap.add_argument("--only", default="")
    ARGS = ap.parse_args()
    bs.ARGS = bp.ARGS = ARGS
    main()
