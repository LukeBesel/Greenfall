"""Round 3, the landing: 2D tools for the shots that are a rendered plate plus moving elements.

A plate is one Cycles render of the yard, bigger than the film frame, with a .json of its camera (land.py cam_json).
The film camera is a camera turned and zoomed inside the plate (an exact pan/tilt: a homography), so a slow push,
a pan or a shake costs nothing. Smoke, dust, sparks and thrown dirt are particles with positions in the yard's own
metres, projected through the plate's camera, drawn as soft noise sprites. Everything is drawn at the plate's size
and the film frame is cut out last.
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H, FPS = 960, 540, 24
ROOT = os.environ.get("GF3_LAND", "/tmp/gf3/landing")   # the polish pass renders to /tmp/gf3/landing/v4


def srgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


class Plate:
    def __init__(self, png, js=None):
        self.img = np.asarray(Image.open(png).convert("RGB"), np.float32) / 255.0
        self.h, self.w = self.img.shape[:2]
        d = json.load(open(js or png.rsplit(".", 1)[0] + ".json"))
        self.d = d
        self.inv = np.array(d["inv"], np.float64)
        self.tan = d["tan"]
        self.fp = (self.h / 2) / self.tan            # focal length in plate pixels
        self.fov = d.get("fov", 50.0)                # the film camera's own vertical fov at rest
        self.pos = np.array(d["pos"])

    def project(self, p):
        """World points (N, 3) -> x, y in plate pixels, depth in metres."""
        p = np.atleast_2d(np.asarray(p, np.float64))
        q = p @ self.inv[:3, :3].T + self.inv[:3, 3]
        z = -q[:, 2]
        zz = np.where(z > 0.05, z, np.nan)
        return self.w / 2 + self.fp * q[:, 0] / zz, self.h / 2 - self.fp * q[:, 1] / zz, z

    def cut(self, buf, yaw=0.0, pitch=0.0, roll=0.0, fov=None, size=(W, H)):
        """The film frame: a camera turned by yaw (right +), pitch (up +), roll (degrees) inside the plate."""
        fov = fov or self.fov
        fv = (size[1] / 2) / math.tan(math.radians(fov) / 2)
        y, p, r = math.radians(yaw), math.radians(pitch), math.radians(roll)
        Ry = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
        Rx = np.array([[1, 0, 0], [0, math.cos(p), -math.sin(p)], [0, math.sin(p), math.cos(p)]])
        Rz = np.array([[math.cos(r), -math.sin(r), 0], [math.sin(r), math.cos(r), 0], [0, 0, 1]])
        Kp = np.array([[self.fp, 0, self.w / 2], [0, self.fp, self.h / 2], [0, 0, 1]])
        Kv = np.array([[fv, 0, size[0] / 2], [0, fv, size[1] / 2], [0, 0, 1]])
        # image y runs down: pitch up means the view moves to smaller y
        Hm = Kp @ Ry @ Rx @ Rz @ np.linalg.inv(Kv)
        Hm = Hm / Hm[2, 2]
        co = (Hm[0, 0], Hm[0, 1], Hm[0, 2], Hm[1, 0], Hm[1, 1], Hm[1, 2], Hm[2, 0], Hm[2, 1])
        im = Image.fromarray((np.clip(buf, 0, 1) * 255 + 0.5).astype(np.uint8))
        return im.transform(size, Image.PERSPECTIVE, co, Image.BICUBIC)

    def view_px(self, x, y, yaw=0.0, pitch=0.0, fov=None, size=(W, H)):
        """Where a plate pixel lands in the film frame (for checks)."""
        fov = fov or self.fov
        fv = (size[1] / 2) / math.tan(math.radians(fov) / 2)
        d = np.array([(x - self.w / 2) / self.fp, (y - self.h / 2) / self.fp, 1.0])
        yy, p = math.radians(yaw), math.radians(pitch)
        Ry = np.array([[math.cos(yy), 0, math.sin(yy)], [0, 1, 0], [-math.sin(yy), 0, math.cos(yy)]])
        Rx = np.array([[1, 0, 0], [0, math.cos(p), -math.sin(p)], [0, math.sin(p), math.cos(p)]])
        q = (Ry @ Rx).T @ d
        return size[0] / 2 + fv * q[0] / q[2], size[1] / 2 + fv * q[1] / q[2]


# --- sprites -------------------------------------------------------------------------------------------------
def _fbm(n, rng, octaves=5, base=4):
    out = np.zeros((n, n), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        g = base * 2 ** o
        a = rng.random((g, g)).astype(np.float32)
        im = Image.fromarray((a * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)
        out += np.asarray(im, np.float32) / 255.0 * amp
        tot += amp
        amp *= 0.55
    return out / tot


_SPR = {}


def sprites(kind="puff", n=16, size=192, seed=3):
    """Soft cloud sprites: a round fall-off broken by noise ('puff'), wispier ('wisp') or plain soft ('soft')."""
    key = (kind, n, size, seed)
    if key in _SPR:
        return _SPR[key]
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    r = np.hypot(xx - size / 2 + 0.5, yy - size / 2 + 0.5) / (size / 2)
    out = []
    for i in range(n):
        f = _fbm(size, rng)
        if kind == "soft":
            a = np.clip(1 - r, 0, 1) ** 1.6
        elif kind == "wisp":
            a = np.clip(1 - r, 0, 1) ** 1.1 * np.clip((f - 0.42) * 3.4, 0, 1)
        else:
            a = np.clip(1 - r * (0.85 + 0.6 * (f - 0.5)), 0, 1) ** 1.25 * np.clip((f - 0.30) * 2.6, 0, 1)
        a = a / max(1e-6, a.max())
        out.append(Image.fromarray((a * 255).astype(np.uint8)))
    _SPR[key] = out
    return out


def blit(buf, spr, cx, cy, r, col, alpha, mask=None):
    """Over-blend a sprite of radius r (pixels) centred on cx, cy."""
    if not (np.isfinite(cx) and np.isfinite(cy) and np.isfinite(r)) or r < 0.6 or alpha <= 0.002:
        return
    h, w = buf.shape[:2]
    r = min(r, 2400.0)
    d = max(2, int(round(2 * r)))
    x0, y0 = int(round(cx - r)), int(round(cy - r))
    if x0 >= w or y0 >= h or x0 + d <= 0 or y0 + d <= 0:
        return
    bx0, by0, bx1, by1 = max(0, x0), max(0, y0), min(w, x0 + d), min(h, y0 + d)
    if d > 700:
        # big soft veils: resize only the part that is on screen
        sc = spr.width / d
        box = ((bx0 - x0) * sc, (by0 - y0) * sc, (bx1 - x0) * sc, (by1 - y0) * sc)
        a = np.asarray(spr.resize((bx1 - bx0, by1 - by0), Image.BILINEAR, box=box), np.float32)
    else:
        a = np.asarray(spr.resize((d, d), Image.BILINEAR), np.float32)[by0 - y0:by1 - y0, bx0 - x0:bx1 - x0]
    a = a * (alpha / 255.0)
    if mask is not None:
        a = a * mask[by0:by1, bx0:bx1]
    a = a[..., None]
    reg = buf[by0:by1, bx0:bx1]
    reg *= (1 - a)
    reg += a * np.asarray(col, np.float32)


def glow(buf, cx, cy, sigma, col, amount=1.0, mask=None):
    """Additive gaussian light."""
    if not (np.isfinite(cx) and np.isfinite(cy)) or amount <= 0.002:
        return
    h, w = buf.shape[:2]
    R = int(sigma * 3.2)
    x0, y0, x1, y1 = max(0, int(cx) - R), max(0, int(cy) - R), min(w, int(cx) + R), min(h, int(cy) + R)
    if x1 <= x0 or y1 <= y0:
        return
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    g = np.exp(-((xx - cx) ** 2 + (yy - cy) ** 2) / (2 * sigma * sigma)) * amount
    if mask is not None:
        g = g * mask[y0:y1, x0:x1]
    buf[y0:y1, x0:x1] += g[..., None] * np.asarray(col, np.float32)


def streaks(buf, segs, col, width=1.6, blur=0.8, amount=1.0, over=False):
    """Lines (x0, y0, x1, y1, strength): additive light (sparks), or dark paint with over=True (thrown dirt)."""
    segs = [s for s in segs if all(np.isfinite(v) for v in s)]
    if not segs:
        return
    h, w = buf.shape[:2]
    xs = [v for s in segs for v in (s[0], s[2])]
    ys = [v for s in segs for v in (s[1], s[3])]
    pad = int(6 + width * 2 + blur * 3)
    x0, y0, x1, y1 = max(0, int(min(xs)) - pad), max(0, int(min(ys)) - pad), min(w, int(max(xs)) + pad), min(h, int(max(ys)) + pad)
    if x1 <= x0 or y1 <= y0:
        return
    ss = 2
    im = Image.new("L", ((x1 - x0) * ss, (y1 - y0) * ss), 0)
    dr = ImageDraw.Draw(im)
    for (ax, ay, bx, by, st) in segs:
        wd = max(1, int(round(width * ss * (st if over else 1.0))))
        dr.line(((ax - x0) * ss, (ay - y0) * ss, (bx - x0) * ss, (by - y0) * ss), fill=int(255 * min(1.0, st if not over else 1.0)), width=wd)
        if over:
            rr = wd / 2
            dr.ellipse(((bx - x0) * ss - rr, (by - y0) * ss - rr, (bx - x0) * ss + rr, (by - y0) * ss + rr), fill=255)
    if blur > 0:
        im = im.filter(ImageFilter.GaussianBlur(blur * ss))
    a = np.asarray(im.resize((x1 - x0, y1 - y0), Image.BILINEAR), np.float32) / 255.0 * amount
    reg = buf[y0:y1, x0:x1]
    if over:
        a = np.clip(a, 0, 1)[..., None]
        reg *= (1 - a)
        reg += a * np.asarray(col, np.float32)
    else:
        reg += a[..., None] * np.asarray(col, np.float32)


def over(buf, rgba, x0=0, y0=0):
    """A straight-alpha RGBA layer (float 0..1 or uint8 array) over the buffer."""
    a = np.asarray(rgba, np.float32)
    if a.max() > 1.5:
        a = a / 255.0
    h, w = a.shape[:2]
    reg = buf[y0:y0 + h, x0:x0 + w]
    al = a[..., 3:4]
    reg *= (1 - al)
    reg += a[..., :3] * al


def load_rgba(path):
    return np.asarray(Image.open(path).convert("RGBA"), np.float32) / 255.0


def ease(u):
    u = min(1.0, max(0.0, u))
    return u * u * (3 - 2 * u)


def ease_cubic(u):
    u = min(1.0, max(0.0, u))
    return 4 * u * u * u if u < 0.5 else 1 - (-2 * u + 2) ** 3 / 2


def hash01(i, k=0):
    x = math.sin(i * 127.1 + k * 311.7) * 43758.5453
    return x - math.floor(x)


# --- smoke: a thin plume from a point, drifting with the breeze -------------------------------------------------
SMOKE_DARK = np.array([0.105, 0.095, 0.092], np.float32)
SMOKE_LIT = np.array([0.62, 0.47, 0.38], np.float32)
DUST = np.array([0.50, 0.435, 0.385], np.float32)        # warm grey
DUST_LIT = np.array([0.86, 0.68, 0.52], np.float32)


def plume(buf, plate, src, t, rate=9.0, life=6.5, rise=0.62, wind=(0.30, -0.10), r0=0.16, grow=0.30, alpha=0.34, seed=0,
          t_start=-100.0, strength=1.0, sun_px=(1.0, -0.25), mask=None, max_age=None):
    """Particles born every 1/rate s at `src` (world metres). Deterministic in t, so any frame can be drawn alone."""
    spr = sprites("puff")
    src = np.asarray(src, np.float64)
    n0 = int(math.floor((t - life) * rate))
    n1 = int(math.floor(t * rate))
    items = []
    for i in range(n0, n1 + 1):
        b = i / rate
        if b < t_start:
            continue
        a = t - b
        if a < 0 or a > life:
            continue
        h1, h2, h3, h4 = hash01(i, seed), hash01(i, seed + 1), hash01(i, seed + 2), hash01(i, seed + 3)
        up = rise * (0.75 + 0.5 * h1) * a * (1.0 - 0.03 * a)
        dx = wind[0] * a ** 1.25 * (0.7 + 0.6 * h2) + 0.10 * math.sin(a * 1.3 + h3 * 6.3) * a * 0.5 + (h2 - 0.5) * 0.12
        dy = wind[1] * a ** 1.25 * (0.7 + 0.6 * h3) + 0.10 * math.cos(a * 1.1 + h4 * 6.3) * a * 0.5 + (h3 - 0.5) * 0.12
        p = src + np.array([dx, dy, up])
        rad = r0 + grow * a ** 0.85 * (0.8 + 0.4 * h4)
        fade = min(1.0, a / 0.25) * (1.0 - a / life) ** 1.3 * (1.0 + 1.5 * math.exp(-a / 1.1))     # thick and dark where it leaves the pod
        items.append((p, rad, alpha * fade * strength * (0.75 + 0.5 * h1), i))
    if not items:
        return
    P = np.array([it[0] for it in items])
    x, y, z = plate.project(P)
    order = np.argsort(-z)
    for k in order:
        _, rad, al, i = items[k]
        if not z[k] > 0.3:
            continue
        rp = rad * plate.fp / z[k]
        s = spr[i % len(spr)]
        if (i // len(spr)) % 2:
            s = s.transpose(Image.FLIP_LEFT_RIGHT)
        blit(buf, s, x[k], y[k], rp, SMOKE_DARK, al, mask)
        # the side toward the low sun takes its light
        blit(buf, spr[(i + 5) % len(spr)], x[k] + sun_px[0] * rp * 0.34, y[k] + sun_px[1] * rp * 0.34, rp * 0.66, SMOKE_LIT, al * 0.26, mask)


def horizon_haze(buf, plate, sigma=46.0, amount=0.9):
    """The far plain melts into the sky's own colour at the horizon (aerial haze), so it cannot read as a sea."""
    h, w = buf.shape[:2]
    inv = np.linalg.inv(plate.inv)
    # the horizon: where level rays from the camera land in the picture
    xs = np.arange(w, dtype=np.float32)
    R = plate.inv[:3, :3]                     # world -> camera
    upc = R @ np.array([0.0, 0.0, 1.0])       # the world's up, in camera axes
    # a ray (x', y', -1) is level when it has no up part: x'*up.x + y'*up.y - up.z = 0
    xn = (xs - w / 2) / plate.fp
    yn = (upc[2] - xn * upc[0]) / upc[1]
    yh = h / 2 - yn * plate.fp
    yy = np.arange(h, dtype=np.float32)[:, None]
    below = yy - yh[None, :]
    a = np.where(below > 0, np.exp(-(below / sigma) ** 2), np.exp(-(below / (sigma * 0.4)) ** 2)) * amount
    # the sky's colour a little above the horizon, column by column, smoothed
    yi = np.clip((yh - sigma * 1.0).astype(int), 0, h - 1)
    col = buf[yi, np.arange(w)]
    k = 61
    pad = np.pad(col, ((k // 2, k // 2), (0, 0)), mode="edge")
    col = np.stack([np.convolve(pad[:, c], np.ones(k) / k, mode="valid") for c in range(3)], axis=1).astype(np.float32)
    # only the far plain (dim and blue), not the lit towers that stand up through the band
    m = np.clip((buf[..., 2] - buf[..., 0] + 0.03) / 0.05, 0, 1) * np.clip((0.62 - buf.mean(axis=2)) / 0.12, 0, 1)
    m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.5)), np.float32) / 255.0
    a = a * m
    buf *= (1 - a[..., None])
    buf += a[..., None] * col[None, :, :]


def stats(im):
    a = np.asarray(im.convert("RGB"), np.float32)
    lum = a.mean(axis=2)
    return dict(mean=float(lum.mean()), crushed=float((a.max(axis=2) <= 2).mean() * 100), clipped=float((a.min(axis=2) >= 253).mean() * 100),
                rb=float(a[..., 0].mean() / max(1e-3, a[..., 2].mean())))


def finish(im, lift=0.012, knee=0.965):
    """Keep the toe off 0 and the top off 255 (the rule: under 0.5 % crushed or clipped)."""
    a = np.asarray(im, np.float32) / 255.0
    a = lift + a * (1 - lift)
    hi = a > knee
    a = np.where(hi, knee + (a - knee) * 0.45, a)
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))


def encode(shot_dir, n, out_mp4, poster_frame, out_jpg):
    import subprocess
    for f in range(n):
        p = os.path.join(shot_dir, "f_%04d.png" % f)
        if not os.path.exists(p):
            raise SystemExit("missing " + p)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "24", "-i", os.path.join(shot_dir, "f_%04d.png"), "-frames:v", str(n),
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-movflags", "+faststart", out_mp4], check=True)
    Image.open(os.path.join(shot_dir, "f_%04d.png" % poster_frame)).convert("RGB").save(out_jpg, quality=92)
    worst_c = worst_k = 0.0
    mean = 0.0
    for f in range(n):
        s = stats(Image.open(os.path.join(shot_dir, "f_%04d.png" % f)))
        worst_c, worst_k, mean = max(worst_c, s["clipped"]), max(worst_k, s["crushed"]), mean + s["mean"] / n
    print("[encode] %s: %d frames, mean %.0f, worst crushed %.2f%%, worst clipped %.2f%%" % (os.path.basename(out_mp4), n, mean, worst_k, worst_c))
