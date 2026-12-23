#!/usr/bin/env python3
"""Re-render in-game songs from their composer scripts and compare them with the shipped files.

  python3 tools/trailer/verify_rerender.py --out DIR [song ...]

Writes only to DIR (never audio/songs) and prints duration, correlation and level difference.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import scipy_signal_lite
ENGINE = scipy_signal_lite.install()
import compose_bonus
import compose_old_world as cow


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ar", "44100", "-ac", "2", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, "f4").reshape(-1, 2).astype(float)


def compare(new, old):
    a, b = read(new), read(old)
    n = min(len(a), len(b))
    x, y = a[:n].mean(1), b[:n].mean(1)
    size = scipy_signal_lite.fast_len(2 * n)
    lag = int(np.argmax(np.fft.irfft(np.fft.rfft(x, size) * np.conj(np.fft.rfft(y, size)), size)))
    lag = lag - size if lag > size // 2 else lag
    if lag:
        a, b = (a[lag:], b) if lag > 0 else (a, b[-lag:])
        n = min(len(a), len(b))
    a, b = a[:n], b[:n]
    diff = a - b * (a * b).sum() / (b * b).sum()
    return {"seconds_new": round(len(read(new)) / 44100, 3), "seconds_shipped": round(len(read(old)) / 44100, 3),
            "lag_samples": lag, "correlation": round(float(np.corrcoef(a.ravel(), b.ravel())[0, 1]), 6),
            "level_difference_db": round(20 * float(np.log10(np.std(a) / np.std(b))), 3),
            "residual_db": round(20 * float(np.log10(np.std(diff) / np.std(a))), 1),
            "shipped_sha256": hashlib.sha256(Path(old).read_bytes()).hexdigest()}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("songs", nargs="*", default=["sprout_step"])
    a = p.parse_args()
    shipped = compose_bonus.SONGS
    assert a.out.resolve() != shipped.resolve(), "--out must not be the game's song folder"
    a.out.mkdir(parents=True, exist_ok=True)
    meta = {s["id"]: s for s in json.loads((cow.ROOT / "data/songs.json").read_text())["songs"]}
    report = {"filters": ENGINE}
    for song in a.songs:
        if song in cow.SCORES:
            cow.compose(song, meta[song]["bpm"]).save(a.out / (song + ".ogg"), meta[song]["title"])
        else:
            compose_bonus.SONGS = a.out
            compose_bonus.render(song)
        report[song] = compare(a.out / (song + ".ogg"), shipped / (song + ".ogg"))
        print(song, json.dumps(report[song]), flush=True)
    (a.out / "report.json").write_text(json.dumps(report, indent=1))


if __name__ == "__main__":
    main()
