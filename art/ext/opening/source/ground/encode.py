"""Frames -> the shot's clip and poster, and the value check.

    python3 encode.py s8 s08_first_look 150      # shot scratch name, output name, poster frame
    python3 encode.py s7 s07_eyes 100 --lift 0.013  # a toe lift so the darkest pixels are not at 0
    python3 encode.py s5c s05_harbour 36            # S5: the frames of `shots.py s5c --anim`
    (--push 0.02: a slow 2% push-in on the finished frames; not used any more)

Frames smaller than 960x540 are scaled up (Lanczos) on the way.

Reads /tmp/gf2/ground/<shot>/f_####.png, writes art/ext/opening/film/<name>.mp4 (H.264, yuv420p,
crf 20, 24 fps, +faststart) and <name>.jpg, prints per-shot numbers: frames, mean luma, the worst
frame's share of pixels at 0 and at 255, and the warm/cool balance (mean R / mean B).
"""
import glob
import os
import subprocess
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
FILM = os.path.abspath(os.path.join(HERE, "..", "..", "film"))


def main():
    shot, name, poster = sys.argv[1], sys.argv[2], int(sys.argv[3])
    d = os.path.join("/tmp/gf2/ground", shot)
    frames = sorted(glob.glob(os.path.join(d, "f_????.png")))
    os.makedirs(FILM, exist_ok=True)
    out = os.path.join(FILM, name + ".mp4")
    push = float(sys.argv[sys.argv.index("--push") + 1]) if "--push" in sys.argv else 0.0
    lift = float(sys.argv[sys.argv.index("--lift") + 1]) if "--lift" in sys.argv else 0.0     # a toe lift: 0 -> lift (cool-neutral), 1 stays 1
    fin = os.path.join(d, "fin")
    os.makedirs(fin, exist_ok=True)
    n = len(frames)
    for k, p in enumerate(frames):
        im = Image.open(p).convert("RGB")
        if push > 0.0:
            t = k / max(n - 1, 1)
            e = t * t * (3 - 2 * t)                       # eased in and out
            z = 1.0 + push * e
            w, h = im.size
            cw, ch = w / z, h / z
            im = im.resize((960, 540), Image.LANCZOS, box=((w - cw) / 2, (h - ch) / 2, (w + cw) / 2, (h + ch) / 2))
        elif im.size != (960, 540):
            im = im.resize((960, 540), Image.LANCZOS)
        if lift > 0.0:
            a = np.asarray(im).astype(np.float32) / 255.0
            a = a + (1.0 - a) * lift * np.array([0.92, 1.0, 1.08], np.float32)
            im = Image.fromarray((np.clip(a, 0, 1) * 255.0 + 0.5).astype(np.uint8))
        im.save(os.path.join(fin, "f_%04d.png" % (k + 1)), compress_level=1)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "24", "-start_number", "1", "-i", os.path.join(fin, "f_%04d.png"),
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-preset", "slow", "-movflags", "+faststart", "-r", "24", out], check=True)
    Image.open(os.path.join(fin, "f_%04d.png" % poster)).convert("RGB").save(os.path.join(FILM, name + ".jpg"), quality=92)
    worst0 = worst255 = 0.0
    means, rb = [], []
    for p in sorted(glob.glob(os.path.join(fin, "f_????.png")))[:n][::4]:      # the finished frames, as encoded
        a = np.asarray(Image.open(p).convert("RGB")).astype(np.float32)
        worst0 = max(worst0, float((a.max(axis=2) <= 0).mean() * 100))
        worst255 = max(worst255, float((a.min(axis=2) >= 255).mean() * 100))
        means.append(a.mean())
        rb.append(a[..., 0].mean() / max(a[..., 2].mean(), 1e-3))
    dur = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", out], capture_output=True, text=True).stdout.strip()
    print("%s: %d frames, %s s, %.0f kB, mean %.0f, worst at 0: %.2f%%, worst at 255: %.2f%%, R/B %.2f" % (
        name, len(frames), dur, os.path.getsize(out) / 1024, float(np.mean(means)), worst0, worst255, float(np.mean(rb))))


if __name__ == "__main__":
    main()
