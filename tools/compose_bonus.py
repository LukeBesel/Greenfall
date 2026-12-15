#!/usr/bin/env python3
"""Render the two hidden Verdance records. Requires NumPy, SciPy and FFmpeg.

Every note and drum hit is synthesized here. There are no sampled loops or
external instruments. Run from any directory, optionally with one song ID.
"""

from pathlib import Path
import subprocess
import sys
import numpy as np
from scipy import signal

RATE = 44100
TAU = np.pi * 2
SONGS = Path(__file__).resolve().parents[1] / "audio" / "songs"

# Each form has its own 8-bar verse and lift. The bass roots are independent
# of the piano voicings to leave the melodies room on small speakers.
HARBOR = [
    (38, [53, 57, 60, 64]), (43, [53, 57, 59, 64]),
    (36, [52, 55, 59, 62]), (33, [52, 55, 60, 64]),
    (41, [52, 55, 57, 60]), (40, [50, 55, 59, 62]),
    (38, [53, 57, 60, 64]), (43, [53, 57, 60, 62]),
    (34, [53, 57, 62, 65]), (41, [53, 57, 60, 64]),
    (36, [52, 55, 59, 64]), (33, [52, 55, 60, 62]),
    (38, [53, 57, 60, 65]), (40, [55, 59, 62, 67]),
    (41, [53, 57, 60, 64]), (43, [53, 55, 59, 62]),
]
ORBIT = [
    (35, [54, 57, 62, 64]), (31, [54, 57, 59, 62]),
    (38, [54, 57, 61, 64]), (33, [55, 59, 61, 64]),
    (35, [54, 57, 62, 66]), (40, [55, 59, 62, 66]),
    (31, [54, 57, 59, 62]), (33, [55, 57, 62, 64]),
    (38, [54, 57, 61, 64]), (42, [52, 57, 61, 66]),
    (31, [54, 59, 62, 66]), (40, [55, 59, 62, 66]),
    (38, [54, 57, 61, 66]), (33, [52, 55, 59, 61]),
    (31, [54, 57, 59, 62]), (33, [55, 57, 61, 64]),
]
# Syncopated phrases. Each pair is (beat in bar, MIDI note).
PIER = [
    [(0.5, 69), (1.25, 72), (1.75, 74), (3, 76)],
    [(0, 74), (1.5, 71), (2, 69), (3.5, 67)],
    [(0.5, 64), (1, 67), (2.5, 71), (3, 74)],
    [(0, 72), (2.5, 69)],
    [(0.5, 69), (1.25, 72), (1.75, 76), (2.75, 79), (3.5, 76)],
    [(0.5, 74), (1.5, 71), (2.5, 67)],
    [(0.25, 65), (1, 69), (1.75, 72), (3, 69)],
    [(0, 67), (1.75, 62), (3.5, 64)],
    [(0, 65), (0.75, 69), (1.5, 74), (2.5, 77)],
    [(0.5, 76), (1.5, 72), (2.75, 69), (3.5, 67)],
    [(0, 67), (1.5, 71), (2, 74), (3, 76)],
    [(0.5, 72), (2.5, 69), (3, 67)],
    [(0, 69), (0.75, 72), (1.5, 77), (2, 76), (3, 74)],
    [(0, 71), (1.75, 74), (2.5, 79)],
    [(0, 76), (1, 72), (1.75, 69), (2.75, 67)],
    [(0.5, 64), (1.5, 62), (2.5, 67)],
]
WHISKERS = [
    [(0, 66), (0.75, 69), (1.5, 74), (2.75, 73), (3.25, 69)],
    [(0.5, 67), (1, 66), (1.5, 62), (3, 59)],
    [(0.25, 62), (0.75, 66), (1.5, 69), (2.5, 76), (3, 74)],
    [(0, 73), (1.75, 71), (2.5, 69)],
    [(0, 66), (0.75, 69), (1.5, 74), (2.5, 78), (3, 76)],
    [(0.25, 74), (1.25, 71), (2, 67), (3.25, 66)],
    [(0, 62), (1.25, 66), (1.75, 69), (2.5, 71)],
    [(0, 69), (1, 64), (2.25, 61), (3.5, 64)],
    [(0, 74), (0.5, 73), (1.25, 69), (2, 66), (3.5, 69)],
    [(0.75, 73), (1.5, 76), (2.5, 78), (3.25, 76)],
    [(0, 74), (0.75, 71), (1.5, 69), (2.75, 66)],
    [(0, 67), (1, 71), (2.5, 74), (3, 76)],
    [(0, 78), (1, 76), (1.5, 74), (2, 69)],
    [(0.25, 71), (1, 73), (2.5, 69), (3.5, 64)],
    [(0, 66), (1.5, 71), (2.25, 74), (3.25, 71)],
    [(0.5, 69), (1.5, 64), (2.5, 61)],
]


def voice(kind, hz, duration, rng):
    t = np.arange(int(RATE * duration), dtype=np.float32) / RATE
    phase = TAU * hz * t
    attack, decay, release = 0.003, 2.2, 0.08
    if kind == "keys":
        # Tine, resonant bar and a softer slightly sharp upper partial.
        y = np.sin(phase + 0.46 * np.sin(phase * 2.001) * np.exp(-6*t))
        y += 0.28 * np.sin(phase * 2.006) * np.exp(-3*t)
        y += 0.16 * np.sin(phase * 5.03) * np.exp(-13*t)
        y *= 1 + 0.06 * np.sin(TAU * 4.3 * t)
        attack, decay, release = 0.009, 1.3, 0.19
    elif kind == "bass":
        phase += 0.19 * (1 - np.exp(-30*t))
        y = np.sin(phase) + 0.39*np.sin(2*phase) + 0.16*np.sin(3*phase)*np.exp(-5*t)
        y = np.tanh(1.14*y)
        attack, decay, release = 0.006, 2.0, 0.07
    elif kind == "reed":
        phase += np.sin(TAU * 5.2 * t) * np.minimum(0.27, t*0.72)
        phase -= 0.8*(1 - np.exp(-45*t))
        y = np.sin(phase) + 0.24*np.sin(2*phase) + 0.13*np.sin(3*phase)
        y += 0.15*np.sin(phase * 0.996)
        attack, decay, release = 0.045, 1.3, 0.13
    elif kind == "pluck":
        y = np.sin(phase) + 0.29*np.sin(phase*2.003)*np.exp(-3*t)
        y += 0.24*np.sin(phase*3.01)*np.exp(-12*t) + 0.18*np.sin(phase*0.997)
        decay = 3.4
    elif kind == "pad":
        y = (np.sin(phase*0.996) + np.sin(phase*1.004) + 0.34*np.sin(phase*2.001))*0.54
        attack, decay, release = 0.22, 0.19, 0.43
    elif kind == "kick":
        y = np.sin(TAU * (51*t + 2.35*(1-np.exp(-52*t))))
        y += 0.25*np.sin(TAU*102*t)*np.exp(-25*t)
        attack, decay = 0.0008, 11
    else:
        noise = rng.normal(size=t.size).astype(np.float32)
        if kind == "rim":
            noise = signal.sosfilt(signal.butter(2, [750, 8400], fs=RATE, btype="band", output="sos"), noise)
            y = np.sin(TAU*192*t)*np.exp(-11*t) + 0.24*np.sin(TAU*458*t)*np.exp(-48*t) + 0.7*noise
            decay = 19
        else:
            y = signal.sosfilt(signal.butter(2, [6400, 11300], fs=RATE, btype="band", output="sos"), noise)
            attack, decay = 0.002, (10 if kind == "brush" else 41)
    envelope = (1-np.exp(-t/attack))*np.exp(-decay*t) * np.clip((duration-t)/release, 0, 1)
    return (y * envelope).astype(np.float32)


def render(song):
    fast = song == "pocket_orbit"
    beat = 60.0 / (112 if fast else 86)
    chords, phrases = (ORBIT, WHISKERS) if fast else (HARBOR, PIER)
    rng = np.random.default_rng(174 if fast else 403)
    order = ([0, 8, 0, 8, 0, 8] if fast else [0, 0, 8, 0, 8])
    bars = 8 * len(order)
    mix = np.zeros((int((bars*4*beat + 6)*RATE), 2), dtype=np.float32)
    send = np.zeros_like(mix)
    cache = {}

    def play(kind, key, pos, length, amp, pan=0, room=0.0):
        swing = (0.032 if fast else 0.052) if pos%1 == 0.5 else 0
        onset = 0.10 + (pos+swing)*beat + rng.uniform(-0.009, 0.009)
        idx = round(onset * RATE)
        k = kind, key, round(length, 3)
        if k not in cache or kind in ("rim", "hat", "brush"):
            cache[k] = voice(kind, 440.0 * 2**((key-69)/12), length*beat, rng)
        buf = cache[k]
        gain = amp*rng.uniform(0.91, 1.06)
        for side, weight in enumerate([1-pan, 1+pan]):
            out = buf * (gain*np.sqrt(0.5*weight))
            mix[idx:idx+len(buf), side] += out
            if room:
                send[idx:idx+len(buf), side] += out*room

    for bar in range(bars):
        section, j = divmod(bar, 8)
        i = order[section]+j
        base = bar*4
        root, keys = chords[i]
        opening = bar < 4
        break_down = (section == len(order)-2 and j < 4)
        hook = (i >= 8)
        last = bar == bars-1
        for n, key in enumerate(keys):
            play("keys", key, base+n*0.026, 3.3 if opening else 2.2, 0.118, -0.42+n*0.25, 0.28)
            if n and (hook or break_down or j >= 6):
                play("pad", key, base+n*0.02, 4.4, 0.053, (-1)**n*0.67, 0.48)
            if not opening and not break_down:
                play("keys", key, base+(2.5 if j%2 else 2.75)+n*0.014, 0.91, 0.071, 0.2, 0.13)
        if not opening or bar >= 2:
            play("bass", root, base, 1.46, 0.47)
            if not break_down:
                play("bass", root+7, base+1.75, 0.48, 0.27)
                play("bass", root+(12 if j%2 else 0), base+2.5, 0.96, 0.36)
                if j%2 or hook:
                    next_root = chords[order[((bar+1)//8)%len(order)]+((j+1)%8)][0]
                    play("bass", next_root-1, base+3.63, 0.34, 0.25)
        if not opening and not break_down:
            for hit in ([0, 1.75, 2.5] if j%2 else [0, 2, 3.5]):
                if not last or hit < 2:
                    play("kick", 0, base+hit, 0.61, 0.6 if hit == 0 else 0.43)
            for hit in [1, 3]:
                play("rim", 0, base+hit, 0.52, 0.205, -0.08, 0.26)
            if j%4 == 3:
                for hit in [2.75, 3.5, 3.75]:
                    play("rim", 0, base+hit, 0.35, 0.079, 0.12, 0.3)
            for hit in range(8):
                play("hat", 0, base+hit*0.5, 0.26, 0.058 if hit%2==0 else 0.088, 0.32, 0.15)
            if hook or j == 7:
                play("brush", 0, base+3.5, 0.78, 0.067, -0.48, 0.24)
        if bar >= 2:
            for n,(at,key) in enumerate(phrases[i]):
                if (break_down or opening) and n%2:
                    continue
                play("pluck" if fast or break_down else "reed", key, base+at, 1.43 if n==len(phrases[i])-1 else 0.83,
                     0.28 if fast else 0.21, 0.08, 0.66)
                if hook and section == len(order)-1 and n%2==0:
                    play("pluck", key-12, base+at+0.02, 1.14, 0.118, -0.38, 0.42)
        if (j%2 == 1 or hook) and not last:
            for n, k in enumerate([1, 3, 2]):
                play("pluck", keys[k]+(12 if j%4==3 else 0), base+2.5+n*0.44, 0.83, 0.102, -0.55, 0.78)
    root, keys = chords[2]
    for n,k in enumerate([root+12] + keys + [keys[-1]+12]):
        play("keys", k, bars*4+n*0.052, 7.0, 0.16, -0.42+n*0.16, 0.67)
    play("bass", root, bars*4, 3.0, 0.37)
    # Soft high-cut echoes, early room reflections and a diffuse tail.
    send = signal.sosfilt(signal.butter(2, 4200, fs=RATE, output="sos"), send, axis=0).astype(np.float32)
    for sec, gain in [(0.029, 0.16), (0.059, 0.13), (0.75*beat, 0.225), (1.5*beat, 0.09)]:
        d = round(sec*RATE)
        mix[d:] += send[:-d, ::-1]*gain
    for side in range(2):
        t = np.arange(int(RATE*1.62), dtype=np.float32)/RATE
        ir = rng.normal(size=len(t))*np.exp(-4.7*t)*np.minimum(1, 21*t)
        ir = (ir * 0.48/np.linalg.norm(ir)).astype(np.float32)
        mix[:,side] += signal.oaconvolve(send[:,side], ir)[:len(mix)]
    mix = np.tanh(mix * 1.2)
    mix *= 0.86 / np.max(np.abs(mix))
    mix[-RATE:] *= np.linspace(1,0,RATE)[:,None]
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2",
                    "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", "5", "-metadata",
                    "title="+song.replace("_"," ").title(), "-metadata", "artist=Lucas",
                    str(SONGS/(song+".ogg"))], input=mix.astype("<f4").tobytes(), check=True)
    print(f"{song} · {len(mix)/RATE:.2f} seconds")


if __name__ == "__main__":
    ids = ["harbor_lights", "pocket_orbit"]
    for track in sys.argv[1:] or ids:
        if track not in ids:
            raise SystemExit("Choose harbor_lights or pocket_orbit")
        render(track)
