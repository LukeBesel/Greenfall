"""S10 HAND-OFF: put the rendered glide, the play-camera plates, the letterbox and the amber guide together.

    python3 art/ext/opening/source/start/s10_post.py [--frames /tmp/gf2/start/s10] [--last 58]

Inputs
- /tmp/gf2/start/s10/f_NNNN.png: the glide, rendered frame by frame by
  art/ext/start/build_start_scene.py --anim s10 (960x540, Cycles, one frame per film frame, no interpolation).
- art/ext/start/renders/v2/play_dusk.jpg: the exact game camera with no guide (the plate the glide lands on).
- art/ext/start/renders/v2/play_dusk_guide.jpg: the same frame with the amber guide column lit at the bench.

What is done here and why it is honest
- After the glide the game camera does not move, and nothing in the yard moves. Those frames are the plate, not
  another render of the same picture. The plate is the 1920x1080 still scaled to 960x540.
- The amber guide is light added to the frame, so its fade-in is a mix of the two plates (guide off, guide on).
- The 2.39:1 letterbox is drawn here: closed until 2.3 s, then it opens over 1.1 s (ease in-out cubic).
- The last LAND frames of the glide are mixed into the plate, so the hand-over has no visible step.
"""
import argparse
import os
import subprocess

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", ".."))
V2 = os.path.join(REPO, "art", "ext", "start", "renders", "v2")
FILM = os.path.join(REPO, "art", "ext", "opening", "film")
W, H, FPS, N = 960, 540, 24, 96
BARS = (2.30, 3.40)      # the letterbox opens (same numbers as build_start_scene.py S10_BARS)
GUIDE = (2.55, 3.55)     # the amber guide comes up
LAND = 4                 # frames of the glide mixed into the plate
BAR_H = (H - W / 2.39) / 2


def ease(u):
    u = min(1.0, max(0.0, u))
    return 4 * u ** 3 if u < 0.5 else 1 - (-2 * u + 2) ** 3 / 2


def load(path):
    im = Image.open(path).convert("RGB")
    if im.size != (W, H):
        im = im.resize((W, H), Image.LANCZOS)
    return np.asarray(im, np.float32)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", default="/tmp/gf2/start/s10")
    ap.add_argument("--out", default="/tmp/gf2/start/s10_final")
    ap.add_argument("--last", type=int, default=-1, help="last rendered glide frame (default: the highest found)")
    ap.add_argument("--no-encode", action="store_true")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    have = sorted(int(f[2:6]) for f in os.listdir(a.frames) if f.startswith("f_") and f.endswith(".png"))
    last = a.last if a.last >= 0 else max(have)
    missing = [f for f in range(last + 1) if f not in have]
    if missing:
        raise SystemExit("missing glide frames: %s" % missing)
    off = load(os.path.join(V2, "play_dusk.jpg"))
    on = load(os.path.join(V2, "play_dusk_guide.jpg"))
    for f in range(N):
        t = f / FPS
        g = ease((t - GUIDE[0]) / (GUIDE[1] - GUIDE[0]))
        plate = off + (on - off) * g
        if f <= last:
            img = load(os.path.join(a.frames, "f_%04d.png" % f))
            w = (f - (last - LAND)) / LAND
            if w > 0:
                img = img + (plate - img) * min(1.0, w)
        else:
            img = plate
        bar = int(round(BAR_H * (1.0 - ease((t - BARS[0]) / (BARS[1] - BARS[0])))))
        if bar > 0:
            img = img.copy()
            img[:bar] = 0
            img[H - bar:] = 0
        Image.fromarray(np.clip(img + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(a.out, "s10_%04d.png" % f))
    if a.no_encode:
        return
    os.makedirs(FILM, exist_ok=True)
    mp4 = os.path.join(FILM, "s10_handoff.mp4")
    subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(a.out, "s10_%04d.png"),
                           "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-threads", "1", "-movflags", "+faststart", mp4])
    Image.open(os.path.join(a.out, "s10_%04d.png" % (N - 1))).save(os.path.join(FILM, "s10_handoff.jpg"), quality=92)
    print("wrote", mp4)


main()
