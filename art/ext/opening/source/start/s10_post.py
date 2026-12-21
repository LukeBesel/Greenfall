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
- In the hold Lumi still moves (her hover bob, her head turning to the guide). Only the part of the play frame she
  touches is rendered for those frames (--hold, h_NNNN.png and h_ref.png at the plate's 1920x1080 scale); the
  difference (frame - ref) is added to the plate there, with a feathered edge. Without --hold frames the hold is a still.
- The last LAND frames of the glide are mixed into the plate, so the hand-over has no visible step.
"""
import argparse
import os
import subprocess

import numpy as np
from PIL import Image, ImageFilter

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


HOLD_BORDER = (0.44, 0.30, 0.60, 0.58)   # build_start_scene.py S10_HOLD_BORDER (x0, y0, x1, y1 from the bottom left)


class Hold:
    """Lumi's part of the play frame during the hold, as a difference from the plate's own pose."""

    def __init__(self, d, plate_full):
        self.d = d
        self.ok = bool(d) and os.path.exists(os.path.join(d, "h_ref.png"))
        if not self.ok:
            return
        self.ref = np.asarray(Image.open(os.path.join(d, "h_ref.png")).convert("RGB"), np.float32)
        h, w = self.ref.shape[:2]
        fh, fw = plate_full.shape[:2]
        gx, gy = int(round(HOLD_BORDER[0] * fw)), int(round((1 - HOLD_BORDER[3]) * fh))
        best = None
        for dy in range(-3, 4):          # the crop's exact pixel origin: where the ref matches the plate best
            for dx in range(-3, 4):
                e = np.abs(plate_full[gy + dy:gy + dy + h, gx + dx:gx + dx + w] - self.ref).mean()
                if best is None or e < best[0]:
                    best = (e, gx + dx, gy + dy)
        self.err, self.x, self.y = best
        f = 24
        m = Image.new("L", (w, h), 0)
        m.paste(255, (f, f, w - f, h - f))
        self.mask = np.asarray(m.filter(ImageFilter.GaussianBlur(f / 2.5)), np.float32)[..., None] / 255.0
        self.size = (fw, fh)
        print("hold: crop %dx%d at (%d, %d), ref against plate mean abs %.2f" % (w, h, self.x, self.y, self.err))

    def delta(self, f):
        """Full-frame (960x540) difference for film frame f, or None."""
        p = os.path.join(self.d, "h_%04d.png" % f) if self.ok else ""
        if not p or not os.path.exists(p):
            return None
        cur = np.asarray(Image.open(p).convert("RGB"), np.float32)
        d = (cur - self.ref) * self.mask
        h, w = d.shape[:2]
        full = np.zeros((self.size[1], self.size[0], 3), np.float32)
        full[self.y:self.y + h, self.x:self.x + w] = d
        # scale the signed difference down with the frame: shift it into 0..255 for PIL and back
        im = Image.fromarray(np.clip(full / 2 + 127.5, 0, 255).astype(np.uint8)).resize((W, H), Image.LANCZOS)
        return (np.asarray(im, np.float32) - 127.0) * 2


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", default="/tmp/gf2/start/s10")
    ap.add_argument("--out", default="/tmp/gf2/start/s10_final")
    ap.add_argument("--last", type=int, default=-1, help="last rendered glide frame (default: the highest found)")
    ap.add_argument("--hold", default="/tmp/gf2/start/s10_hold", help="Lumi's part of the hold frames ('' = a still hold)")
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
    hold = Hold(a.hold, np.asarray(Image.open(os.path.join(V2, "play_dusk.jpg")).convert("RGB"), np.float32))
    n_hold = 0
    for f in range(N):
        t = f / FPS
        g = ease((t - GUIDE[0]) / (GUIDE[1] - GUIDE[0]))
        plate = off + (on - off) * g
        d = hold.delta(f)
        if d is not None:
            plate = plate + d
            n_hold += 1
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
    print("hold frames with Lumi moving: %d" % n_hold)
    if a.no_encode:
        return
    os.makedirs(FILM, exist_ok=True)
    mp4 = os.path.join(FILM, "s10_handoff.mp4")
    subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(a.out, "s10_%04d.png"),
                           "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-threads", "1", "-movflags", "+faststart", mp4])
    Image.open(os.path.join(a.out, "s10_%04d.png" % (N - 1))).save(os.path.join(FILM, "s10_handoff.jpg"), quality=92)
    print("wrote", mp4)


main()
