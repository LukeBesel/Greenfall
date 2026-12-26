#!/usr/bin/env python3
"""Finds a song's tempo and first beat for Lumi's dances (data/lumi_dances.json).

    pip install librosa soundfile
    python3 tools/song_beats.py audio/songs/clean_sweep.mp3 120

The second value is a guess of the tempo (songs.json has one). Prints the line to paste. A song whose
tempo wanders gets "every16", the seconds of every 16th beat, instead of "bpm".
"""
import sys

import librosa
import numpy as np

HOP = 128
BINS = 48


def main() -> None:
    path, guess = sys.argv[1], float(sys.argv[2])
    y, sr = librosa.load(path, sr=22050)
    mel = librosa.power_to_db(librosa.feature.melspectrogram(y=y, sr=sr, hop_length=HOP, n_fft=1024, n_mels=64), ref=np.max)
    rise = np.maximum(np.diff(mel, axis=1), 0)
    low = rise[:6].sum(0)
    hits = rise.sum(0) + 3 * low
    t = np.arange(len(hits)) * HOP / sr

    def fold(bpm: float) -> np.ndarray:
        beat = 60 / bpm
        b = ((t % beat) / beat * BINS).astype(int) % BINS
        h = np.bincount(b, hits, BINS) / np.maximum(np.bincount(b, minlength=BINS), 1)
        return (h + np.roll(h, 1) + np.roll(h, -1)) / 3

    best = max(np.arange(guess - 0.3, guess + 0.3, 0.01), key=lambda bpm: fold(bpm).max() / fold(bpm).mean())
    h = fold(best)
    beat = 60 / best
    first = h.argmax() / BINS * beat
    n = np.round((t - first) / beat).astype(int)
    near = np.abs(t - first - n * beat) < 0.05
    bar = int(np.argmax([low[near & (n % 4 == j)].mean() for j in range(4)]))
    clear = h.max() / h.mean()
    if clear > 2.5:
        print('{"style": "groove", "bpm": %.2f, "beat": %.3f}' % (best, first + bar * beat))
    else:
        on = librosa.onset.onset_strength(y=y, sr=sr, hop_length=256)
        _, beats = librosa.beat.beat_track(onset_envelope=on, sr=sr, hop_length=256, bpm=guess, tightness=400, trim=False, units="time")
        strong = on[librosa.time_to_frames(beats, sr=sr, hop_length=256)]
        bar = int(np.argmax([strong[j::4].mean() for j in range(4)]))
        print('{"style": "groove", "every16": %s}' % [round(float(x), 2) for x in beats[bar::16]])
    print("# how clearly the beat stands out: %.2f (over 2.5 is steady)" % clear, file=sys.stderr)


if __name__ == "__main__":
    main()
