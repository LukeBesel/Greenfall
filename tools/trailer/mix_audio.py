#!/usr/bin/env python3
"""Mix trailer music and a list of sound effects into one limited 48 kHz stereo wav.

  python3 tools/trailer/mix_audio.py --music music.wav --events events.json --out trailer_mix.wav
      [--lufs -14] [--peak -1] [--seconds 72] [--music-db 0] [--sfx-stem sfx.wav]

events.json: [{"t": sec, "file": path, "gain_db": 0, "start": 0, "dur": null, "fade_in": 0.003,
"fade_out": 0.03, "duck_music_db": 0, "pan": 0, "speed": 1}]. Only t and file are required. A path may be absolute,
relative to the repo, or relative to events.json. duck_music_db is how far the music dips while that
sound plays (3 and -3 mean the same). pan runs from -1 (left) to 1 (right). speed also changes the pitch
(2 = an octave up). start and dur are measured in the source file, before speed.
{"t": 8, "moment": "can_picked_up"} plays that moment's layers from sfx_map.json (--map, by default the
one beside events.json, then the one beside the music); gain_db and duck_music_db on it are added to every layer.
Needs numpy and ffmpeg.
"""
import argparse
import json
import math
from pathlib import Path
import re
import subprocess
import wave
import numpy as np

SR = 48000
ROOT = Path(__file__).resolve().parents[2]


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-af", "aresample=48000:filter_size=64",
                          "-ac", "2", "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "f4").reshape(-1, 2).astype(float)


def write(path, x):
    rng = np.random.default_rng(1)
    dither = (rng.random(x.shape) - rng.random(x.shape)) / 32768
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x + dither, -1, 1) * 32767).round().astype("<i2").tobytes())


def loudness(x):
    """Integrated LUFS and true peak (dB), as measured by ffmpeg's EBU R128 meter."""
    log = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                          "-af", "ebur128=peak=true:framelog=quiet", "-f", "null", "-"],
                         input=x.astype("<f4").tobytes(), capture_output=True, check=True).stderr.decode()
    log = log[log.rfind("Summary"):]
    pick = lambda pattern: float(re.search(pattern, log).group(1).replace("-inf", "-120"))
    return pick(r"I:\s+(\S+) LUFS"), pick(r"Peak:\s+(\S+) dBFS")


def oversampled_peak(x):
    """The highest level between samples, one value per sample (4x, in overlapping pieces)."""
    out = np.zeros(len(x))
    size, edge = 1 << 16, 512
    for a in range(0, len(x), size):
        lo, hi = max(0, a - edge), min(len(x), a + size + edge)
        part = x[lo:hi]
        up = np.fft.irfft(np.fft.rfft(part, axis=0) * 4, 4 * len(part), axis=0)
        top = np.abs(up).max(1).reshape(-1, 4).max(1)
        out[a:min(len(x), a + size)] = top[a - lo:a - lo + min(size, len(x) - a)]
    return np.maximum(out, np.abs(x).max(1))


def limit(x, ceiling_db, attack_ms=4.0, release_db_s=60.0):
    """Look-ahead true-peak limiter. Gain is set per millisecond and glides between values."""
    n = SR // 1000
    peak = oversampled_peak(x)
    peak = np.pad(peak, (0, -len(peak) % n)).reshape(-1, n).max(1)
    want = np.minimum(0, ceiling_db - 20 * np.log10(peak + 1e-9))
    padded = np.pad(want, 1, mode="edge")
    gain = np.minimum(np.minimum(padded[:-2], padded[2:]), want)
    for k in range(1, len(gain)):
        gain[k] = min(gain[k], gain[k - 1] + release_db_s / 1000)
    for k in range(len(gain) - 2, -1, -1):
        gain[k] = min(gain[k], gain[k + 1] + 12.0 / attack_ms)
    curve = np.interp(np.arange(len(x)), np.arange(len(gain)) * n + n / 2, gain)
    return x * 10 ** (curve / 20)[:, None], float(-gain.min())


def master(x, lufs, peak_db):
    """Bring the mix to a loudness with its true peak held under peak_db."""
    gain = lufs - loudness(x)[0]
    for _ in range(5):
        y, reduction = limit(x * 10 ** (gain / 20), peak_db - 0.15)
        level, peak = loudness(y)
        if abs(level - lufs) < 0.1:
            break
        gain += lufs - level
    return y, {"lufs": level, "true_peak_db": peak, "max_limiting_db": round(reduction, 2)}


def ramp(n):
    return np.sin(np.linspace(0, math.pi / 2, n)) ** 2


def find(name, base):
    for path in (Path(name), ROOT / name, base / name):
        if path.is_file():
            return path
    raise SystemExit("No such sound: %s" % name)


def expand(events, sfx_map, base):
    """Swap each named moment for its layers."""
    out = []
    for e in events:
        if "moment" not in e:
            out.append(e)
            continue
        if e["moment"] not in sfx_map:
            raise SystemExit("No such moment: %s. There are: %s" % (e["moment"], ", ".join(sfx_map)))
        for part in sfx_map[e["moment"]]["layers"]:
            out.append(dict(part, file=str(find(part["file"], base)), t=float(e["t"]) + part.get("t", 0), gain_db=part.get("gain_db", 0) + e.get("gain_db", 0),
                            duck_music_db=max(abs(part.get("duck_music_db", 0)), abs(e.get("duck_music_db", 0)))))
    return out


def mix(music, events, base=Path("."), seconds=None, music_db=0.0):
    length = int(seconds * SR) if seconds else len(music)
    bed = np.zeros((length, 2))
    bed[:min(length, len(music))] = music[:length] * 10 ** (music_db / 20)
    dip = np.zeros(length)
    sfx = np.zeros_like(bed)
    cache = {}
    for e in events:
        path = find(e["file"], base)
        if path not in cache:
            cache[path] = read(path)
        a = int(round(float(e.get("start") or 0) * SR))
        x = cache[path][a:]
        if e.get("dur"):
            x = x[:int(float(e["dur"]) * SR)]
        if not len(x):
            raise SystemExit("start is past the end of %s" % path)
        x = x.copy()
        speed = float(e.get("speed") or 1)
        if speed != 1:
            at = np.arange(0, len(x) - 1, speed)
            x = np.stack([np.interp(at, np.arange(len(x)), x[:, side]) for side in (0, 1)], axis=1)
        for key, default, end in (("fade_in", 0.003, 0), ("fade_out", 0.03, 1)):
            value = e.get(key)
            m = min(int((default if value is None else float(value)) * SR), len(x))
            if m:
                if end:
                    x[-m:] *= ramp(m)[::-1, None]
                else:
                    x[:m] *= ramp(m)[:, None]
        pan = float(e.get("pan") or 0)
        x *= 10 ** (float(e.get("gain_db") or 0) / 20) * np.array([min(1, 1 - pan), min(1, 1 + pan)])
        i = int(round(float(e["t"]) * SR))
        if i < 0:
            x, i = x[-i:], 0
        if i >= length or not len(x):
            print("skipped, outside the mix: %s at %s" % (e["file"], e["t"]))
            continue
        x = x[:length - i]
        sfx[i:i + len(x)] += x
        duck = abs(float(e.get("duck_music_db") or 0))
        if duck:
            down, up = int(.06 * SR), int(.35 * SR)
            lo, hi = max(0, i - down), min(length, i + len(x) + up)
            shape = np.interp(np.arange(lo, hi), [i - down, i, i + len(x), i + len(x) + up], [0, duck, duck, 0])
            dip[lo:hi] = np.maximum(dip[lo:hi], shape)
    return bed * 10 ** (-dip / 20)[:, None], sfx


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--music", type=Path, required=True)
    p.add_argument("--events", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--lufs", type=float, default=-14.0)
    p.add_argument("--peak", type=float, default=-1.0)
    p.add_argument("--seconds", type=float)
    p.add_argument("--music-db", type=float, default=0.0)
    p.add_argument("--sfx-stem", type=Path)
    p.add_argument("--map", type=Path)
    a = p.parse_args()
    events = json.loads(a.events.read_text())
    base = a.events.resolve().parent
    if any("moment" in e for e in events):
        table = a.map or next((d / "sfx_map.json" for d in (base, a.music.resolve().parent) if (d / "sfx_map.json").is_file()), None)
        if not table:
            raise SystemExit("events.json names moments, but there is no sfx_map.json. Pass --map.")
        events = expand(events, json.loads(table.read_text())["moments"], table.resolve().parent)
    bed, sfx = mix(read(a.music), events, base, a.seconds, a.music_db)
    out, report = master(bed + sfx, a.lufs, a.peak)
    write(a.out, out)
    if a.sfx_stem:
        write(a.sfx_stem, sfx)
    report.update(seconds=round(len(out) / SR, 3), events=len(events), out=str(a.out))
    print(json.dumps(report))


if __name__ == "__main__":
    main()
