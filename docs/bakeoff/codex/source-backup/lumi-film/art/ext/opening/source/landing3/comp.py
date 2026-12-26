"""Round 3, the landing: the shots, put together from plates, layers and 2D elements (fx.py).

    python3 comp.py dust                 # all frames of 15_dust -> /tmp/gf3/landing/out/dust/f_%04d.png
    python3 comp.py impact --frames 40,53,56,70,114   # some frames (to look at)
    python3 comp.py dust --encode        # frames (if missing) + art/ext/opening/film3/15_dust.mp4 and .jpg

Shots: sky impact dust hatch look voice bench alone handoff. Frames that exist are kept (resumable); --force redoes.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fx  # noqa: E402
from fx import Plate, ease, ease_cubic, hash01  # noqa: E402

ROOT = fx.ROOT
PL = os.path.join(ROOT, "plates")
FILM = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "film3"))
FPS = 24
SHOTS = {"sky": (13, 96), "impact": (14, 115), "dust": (15, 101), "hatch": (16, 134), "look": (17, 134), "voice": (18, 151),
         "bench": (19, 192), "alone": (20, 62), "handoff": (21, 82)}
POSTER = {"sky": 40, "impact": 62, "dust": 60, "hatch": 80, "look": 110, "voice": 70, "bench": 150, "alone": 40, "handoff": 81}
WIND = (-0.42, -0.17)             # the evening breeze, the same in every shot (world metres a second)
HIT_F = 53                        # 14_impact: the pod touches the ground at 2.2 s
T_DUST0 = (115 - HIT_F) / FPS     # seconds after the hit when 15_dust begins


def v3(a):
    return np.array(a, np.float64)


def sun_px(plate, at):
    """Unit vector in plate pixels pointing toward the sun from world point `at` (for the lit side of smoke)."""
    s = v3(plate.d["sun"])
    x0, y0, _ = plate.project([at])
    x1, y1, _ = plate.project([v3(at) + s * 2.0])
    d = np.array([x1[0] - x0[0], y1[0] - y0[0]])
    n = np.hypot(*d)
    return (1.0, -0.2) if not np.isfinite(n) or n < 1e-3 else tuple(d / n)


def sway(t, amp, seed=0.0):
    """Hand-held: slow, small, never still (degrees)."""
    return (amp * (math.sin(t * 1.3 + seed) * 0.6 + math.sin(t * 2.9 + seed * 2.1) * 0.4),
            amp * (math.sin(t * 1.7 + 1.0 + seed) * 0.6 + math.sin(t * 3.4 + seed * 1.7) * 0.4))


# ---------------------------------------------------------------------------------------------------------------
# the dust of the crash: one field for 14_impact (from the hit) and 15_dust (what is left of it)
# ---------------------------------------------------------------------------------------------------------------
def dust_field(buf, plate, th, n=260, strength=1.0, seed=11, cap=0.5):
    """th: seconds since the hit. Low warm-grey dust thrown out along the furrow, rolling on the way the pod was going,
    slowing, rising a little, thinning over about 6 s."""
    if th <= 0:
        return
    d = plate.d
    pod, back, side = v3(d["pod"]), v3(d["back"]), v3(d["side"])
    spr = fx.sprites("puff")
    sp = sun_px(plate, pod + np.array([0, 0, 1.0]))
    P, R, A, I = [], [], [], []
    for i in range(n):
        h = [hash01(i, seed + k) for k in range(8)]
        u0 = 9.5 * h[0] ** 0.7                                   # where along the furrow it was thrown up
        t0 = (1.0 - u0 / 9.5) * 0.30                             # the pod reaches that place this long after the hit
        a = th - t0
        if a <= 0:
            continue
        ang = (h[1] - 0.5) * 2.6                                 # mostly ahead (the way the pod went), fanned out
        speed = 2.5 + 9.5 * h[2] ** 1.6
        if i % 3 == 0:                                           # and a part of it every way, slower: no hard edge to the cloud
            ang, speed = (h[1] - 0.5) * 6.283, 1.5 + 5.0 * h[2]
        k = 1.35 + 0.8 * h[3]                                    # drag
        run = speed / k * (1.0 - math.exp(-k * a))
        dirv = -back * math.cos(ang) + side * math.sin(ang)
        p = pod + back * u0 + side * (h[4] - 0.5) * 1.6 + dirv * run
        p = p + np.array([WIND[0], WIND[1], 0.0]) * 0.45 * a
        z = 0.25 + (0.5 + 1.9 * h[5] ** 2) * (1.0 - math.exp(-1.1 * a)) + 0.05 * a
        p[2] = z
        rad = 0.35 + (1.0 + 1.5 * h[6]) * (1.0 - math.exp(-0.9 * a)) + 0.10 * a
        al = (0.62 * min(1.0, a / 0.12)) * math.exp(-a / (1.7 + 1.6 * h[7])) * (0.55 + 0.45 * h[5])
        P.append(p)
        R.append(rad)
        A.append(al * strength)
        I.append(i)
    if not P:
        return
    x, y, z = plate.project(np.array(P))
    for kk in np.argsort(-z):
        if not z[kk] > 0.25:
            continue
        rp = R[kk] * plate.fp / max(z[kk], 0.6)
        near = min(1.0, max(0.25, z[kk] / 2.5))                  # right at the lens it is a veil, not a wall
        al = min(cap, A[kk]) * near
        s = spr[I[kk] % len(spr)]
        fx.blit(buf, s, x[kk], y[kk], rp, fx.DUST, al)
        fx.blit(buf, spr[(I[kk] + 7) % len(spr)], x[kk] + sp[0] * rp * 0.3, y[kk] + sp[1] * rp * 0.3, rp * 0.8, fx.DUST_LIT, al * 0.5)


def sparks(buf, plate, at, t, times, seed=0, scale=1.0, mask=None):
    """Short bursts at the torn panel: a flash, and a dozen sparks that arc and fall."""
    at = v3(at)
    for bi, t0 in enumerate(times):
        a = t - t0
        if a < 0 or a > 0.7:
            continue
        x, y, z = plate.project([at])
        if not z[0] > 0:
            continue
        px = plate.fp / z[0]
        fl = math.exp(-a * 16.0)
        fx.glow(buf, x[0], y[0], 0.035 * px * scale + 2, (1.0, 0.92, 0.75), 1.1 * fl, mask)
        fx.glow(buf, x[0], y[0], 0.30 * px * scale, (1.0, 0.62, 0.28), 0.30 * fl, mask)
        segs = []
        for i in range(13):
            h = [hash01(i + bi * 31, seed + k) for k in range(5)]
            life = 0.22 + 0.4 * h[0]
            if a > life:
                continue
            v = np.array([(h[1] - 0.5) * 3.2, (h[2] - 0.5) * 3.2, 0.6 + 2.6 * h[3]]) * scale
            def pos(tt):
                return at + v * tt + np.array([0, 0, -4.9 * tt * tt])
            p0, p1 = pos(max(0.0, a - 0.035)), pos(a)
            xs, ys, zs = plate.project(np.array([p0, p1]))
            segs.append((xs[0], ys[0], xs[1], ys[1], (1.0 - a / life) ** 0.7))
        fx.streaks(buf, segs, (1.0, 0.72, 0.36), width=1.3, blur=0.7, amount=1.5)


def base(plate):
    return plate.img.copy()


def save(im, shot, f):
    d = os.path.join(ROOT, "out", shot)
    os.makedirs(d, exist_ok=True)
    fx.finish(im).save(os.path.join(d, "f_%04d.png" % f))


# ---------------------------------------------------------------------------------------------------------------
# 15 DUST
# ---------------------------------------------------------------------------------------------------------------
def shot_dust(frames):
    pl = Plate(os.path.join(PL, "dust.png"))
    fx.horizon_haze(pl.img, pl, sigma=30.0, amount=0.8)
    d = pl.d
    top = v3(d["top"])
    spark = v3(d["spark"])
    sp = sun_px(pl, top)
    for f in frames:
        t = f / FPS
        th = T_DUST0 + t
        buf = base(pl)
        fx.plume(buf, pl, top + np.array([0.0, 0.0, -0.15]), t + 8.0, rate=8.0, life=7.0, wind=WIND, alpha=0.36, seed=5, sun_px=sp,
                 strength=ease((th - 1.0) / 3.0))
        fx.plume(buf, pl, spark + np.array([0.0, 0.0, 0.1]), t + 8.0, rate=5.0, life=4.0, wind=WIND, r0=0.07, grow=0.2, alpha=0.22, seed=9, sun_px=sp,
                 strength=ease((th - 1.5) / 2.5))
        sparks(buf, pl, spark, t, (0.85, 2.30, 2.48, 3.55), seed=3, scale=1.3)
        dust_field(buf, pl, th, strength=0.85)
        air = 0.10 * math.exp(-t / 2.2)                                  # the fine dust still in the air everywhere
        buf = buf * (1 - air) + fx.DUST_LIT * air
        e = ease(t / 4.2)
        sx, sy = sway(t, 0.05, 2.0)
        im = pl.cut(buf, yaw=-0.6 + 0.9 * e + sx, pitch=0.25 - 0.1 * e + sy, fov=41.5 - 2.6 * e)
        save(im, "dust", f)


# ---------------------------------------------------------------------------------------------------------------
# 14 IMPACT
# ---------------------------------------------------------------------------------------------------------------
def fall_point(d, s):
    """A point s metres up the line the pod falls along (33 degrees), from where it touches down."""
    pod, back = v3(d["pod"]), v3(d["back"])
    hit = pod + back * 9.5
    el = math.radians(33.0)
    return hit + back * (s * math.cos(el)) + np.array([0, 0, s * math.sin(el) + 0.8])


def fireball(buf, plate, p, size=1.0, heat=1.0, core=True, tail=None):
    """The pod in its own fire: a small hot core, an orange body, a wide soft glow; `tail` = points behind it on its path
    (nearest first) pull the fire out into a streak."""
    x, y, z = plate.project([p])
    if not z[0] > 0.5:
        return None
    px = plate.fp / z[0]
    r = max(1.2, 1.15 * px * size)
    fx.glow(buf, x[0], y[0], r * 4.0 + 6, (1.0, 0.46, 0.17), 0.20 * heat)
    if tail is not None:
        tx, ty, tz = plate.project(np.array(tail))
        for i in range(len(tail)):
            if tz[i] > 0.5:
                k = 1.0 - (i + 1) / (len(tail) + 1.0)
                fx.glow(buf, tx[i], ty[i], r * (0.55 + 0.5 * k) + 1, (1.0, 0.50, 0.19), 0.42 * heat * k)
    fx.glow(buf, x[0], y[0], r * 1.25 + 1.5, (1.0, 0.58, 0.25), 0.62 * heat)
    if core:
        fx.glow(buf, x[0], y[0], r * 0.5 + 0.8, (1.0, 0.88, 0.66), 0.85 * heat)
    return x[0], y[0], r


def trail(buf, plate, path, t, t_from, step=1 / 48.0, life=2.6, alpha=0.5, r0=0.7, grow=1.5, seed=0, hot=0.35, t_to=None):
    """Smoke left along a path(t) -> world point: each puff stays where it was born, swells and thins."""
    spr = fx.sprites("puff")
    n0 = int(math.ceil(max(t_from, t - life) / step))
    n1 = int(math.floor(min(t, t_to if t_to is not None else t) / step))
    if n1 < n0:
        return
    P, meta = [], []
    for i in range(n0, n1 + 1):
        b = i * step
        a = t - b
        h1, h2, h3 = hash01(i, seed), hash01(i, seed + 1), hash01(i, seed + 2)
        p = path(b) + np.array([(h1 - 0.5) * 0.9, (h2 - 0.5) * 0.9, (h3 - 0.5) * 0.9 + 0.35 * a]) + np.array([WIND[0], WIND[1], 0]) * a
        P.append(p)
        meta.append((i, a, r0 + grow * a ** 0.8 * (0.8 + 0.4 * h1), alpha * min(1.0, a / 0.06) * (1 - a / life) ** 1.5 * (0.7 + 0.6 * h2)))
    x, y, z = plate.project(np.array(P))
    sp = sun_px(plate, P[len(P) // 2])
    for k in np.argsort(-z):
        i, a, rad, al = meta[k]
        if not z[k] > 0.5:
            continue
        rp = rad * plate.fp / z[k]
        fx.blit(buf, spr[i % len(spr)], x[k], y[k], rp, fx.SMOKE_DARK * 1.25, al)
        fx.blit(buf, spr[(i + 3) % len(spr)], x[k] + sp[0] * rp * 0.3, y[k] + sp[1] * rp * 0.3, rp * 0.75, fx.SMOKE_LIT, al * 0.45)
        if a < hot:
            fx.glow(buf, x[k], y[k], rp * 0.8 + 1, (1.0, 0.45, 0.16), 0.5 * (1 - a / hot) ** 2)


def debris(buf, plate, th, n=260, seed=21):
    """Dirt, lumps of paving and trash thrown up as the pod ploughs in: ballistic, with weight."""
    if th <= 0:
        return
    d = plate.d
    pod, back, side = v3(d["pod"]), v3(d["back"]), v3(d["side"])
    dark, pale = [], []
    for i in range(n):
        h = [hash01(i, seed + k) for k in range(8)]
        u0 = 9.5 * h[0]
        t0 = (1.0 - u0 / 9.5) * 0.30
        a = th - t0
        if a <= 0:
            continue
        v = -back * (1.5 + 8.5 * h[1]) + side * ((h[2] - 0.5) * 9.0) + np.array([0, 0, 3.0 + 8.0 * h[3] ** 1.3])
        p0 = pod + back * u0 + side * (h[4] - 0.5) * 1.4 + np.array([0, 0, 0.2])
        def pos(tt):
            return p0 + v * tt + np.array([0, 0, -4.9 * tt * tt])
        if pos(a)[2] < 0.03:
            continue
        pa, pb = pos(max(0.0, a - 1 / 60.0)), pos(a)
        xs, ys, zs = plate.project(np.array([pa, pb]))
        if not (zs[0] > 0.4 and zs[1] > 0.4):
            continue
        size = min(7.0, (0.018 + 0.075 * h[5] ** 3) * plate.fp / zs[1])
        (pale if h[6] > 0.82 else dark).append((xs[0], ys[0], xs[1], ys[1], max(0.7, size), h[7]))
    for lo, hi in ((0.0, 1.4), (1.4, 2.8), (2.8, 99.0)):
        wdt = (1.0, 2.0, 3.6)[(lo > 0) + (lo > 2)]
        for tone, col in ((0, (0.085, 0.068, 0.058)), (1, (0.20, 0.15, 0.11))):
            fx.streaks(buf, [(a_, b_, c_, d_, s_ / wdt) for (a_, b_, c_, d_, s_, hh) in dark if lo <= s_ < hi and (hh > 0.6) == bool(tone)], col,
                       width=wdt, blur=0.45, over=True)
        fx.streaks(buf, [(a_, b_, c_, d_, s_ / wdt) for (a_, b_, c_, d_, s_, hh) in pale if lo <= s_ < hi], (0.46, 0.40, 0.33), width=wdt, blur=0.45, over=True)


def splash(buf, plate, th, n=74, seed=71):
    """The dirt the pod throws up where it digs in: a dense, dark fountain along its last metres that hides it while
    it ploughs, then falls back and thins into the dust."""
    if th <= 0:
        return
    d = plate.d
    pod, back, side = v3(d["pod"]), v3(d["back"]), v3(d["side"])
    spr = fx.sprites("puff")
    P, meta = [], []
    for i in range(n):
        h = [hash01(i, seed + k) for k in range(7)]
        u0 = 7.0 * h[0] ** 1.5 - 0.6
        t0 = max(0.0, (1.0 - (u0 + 0.6) / 9.5) * 0.30 - 0.12)
        a = th - t0
        if a <= 0:
            continue
        vz = 2.6 + 5.2 * h[1] ** 1.5
        z = 0.3 + vz * a - 4.9 * a * a * 0.8
        z = max(0.25 + 0.5 * h[5], z) if a > 0.5 else z
        out = (1.0 - math.exp(-3.0 * a)) * (0.9 + 2.6 * h[2])
        p = pod + back * u0 + side * ((h[3] - 0.5) * 2.0 + (h[4] - 0.5) * 2.0 * out) - back * out * 0.8
        p[2] = max(0.2, z)
        P.append(p)
        rad = 0.3 + 1.05 * (1.0 - math.exp(-3.5 * a)) * (0.7 + 0.6 * h[6]) + 0.2 * a
        al = (0.55 + 0.4 * h[5]) * min(1.0, a / 0.05) * math.exp(-max(0.0, a - 0.3) / (0.32 + 0.4 * h[6]))
        meta.append((i, rad, al, h[5]))
    if not P:
        return
    x, y, z = plate.project(np.array(P))
    sp = sun_px(plate, pod + np.array([0, 0, 1.0]))
    for k in np.argsort(-z):
        i, rad, al, tone = meta[k]
        if not z[k] > 0.3:
            continue
        rp = rad * plate.fp / z[k]
        col = np.array([0.20, 0.155, 0.12], np.float32) * (0.75 + 0.7 * tone)
        fx.blit(buf, spr[i % len(spr)], x[k], y[k], rp, col, al)
        fx.blit(buf, spr[(i + 4) % len(spr)], x[k] + sp[0] * rp * 0.3, y[k] + sp[1] * rp * 0.3, rp * 0.7, fx.DUST_LIT * 0.8, al * 0.35)


def shards(buf, plate, th, n=15, seed=91):
    """The big pieces: lumps of paving, a sheet of card, a tyre's worth of dark rubber, turning as they fly."""
    if th <= 0:
        return
    from PIL import ImageDraw, ImageFilter
    d = plate.d
    pod, back, side = v3(d["pod"]), v3(d["back"]), v3(d["side"])
    h_, w_ = buf.shape[:2]
    layer = Image.new("RGBA", (w_, h_), (0, 0, 0, 0))
    dr = ImageDraw.Draw(layer)
    cols = [(92, 78, 72), (70, 60, 56), (116, 96, 70), (46, 39, 36), (58, 48, 42), (84, 70, 62), (40, 34, 31)]
    any_ = False
    for i in range(n):
        h = [hash01(i, seed + k) for k in range(9)]
        u0 = 8.5 * h[0]
        t0 = (1.0 - u0 / 9.5) * 0.30
        a = th - t0
        if a <= 0:
            continue
        v = -back * (2.0 + 7.5 * h[1]) + side * ((h[2] - 0.5) * 8.0) + np.array([0, 0, 4.5 + 6.5 * h[3]])
        p = pod + back * u0 + side * (h[4] - 0.5) * 1.2 + np.array([0, 0, 0.3]) + v * a + np.array([0, 0, -4.9 * a * a])
        if p[2] < 0.05:
            continue
        x, y, z = plate.project([p])
        if not z[0] > 0.5:
            continue
        sz = min(13.0, (0.07 + 0.13 * h[5]) * plate.fp / z[0])
        if sz < 1.2:
            continue
        ang = h[6] * 6.3 + a * (4.0 + 9.0 * h[7]) * (1 if h[8] > 0.5 else -1)
        squash = 0.35 + 0.65 * abs(math.cos(a * (3.0 + 6.0 * h[8]) + h[5] * 6.3))        # it turns: wide, then edge-on
        pts = []
        for cx_, cy_ in ((-1, -0.5 - 0.3 * h[7]), (0.2 * h[8], -0.9), (0.9, -0.6 * h[6] - 0.2), (1.0, 0.55), (-0.3 - 0.5 * h[5], 0.8)):
            px_, py_ = cx_ * sz, cy_ * sz * squash
            pts.append((x[0] + px_ * math.cos(ang) - py_ * math.sin(ang), y[0] + px_ * math.sin(ang) + py_ * math.cos(ang)))
        c = cols[i % len(cols)]
        dr.polygon(pts, fill=c + (255,))
        any_ = True
    if any_:
        layer = layer.filter(ImageFilter.GaussianBlur(0.7))
        fx.over(buf, np.asarray(layer, np.float32) / 255.0)


def trash_flung(buf, plate, th, n=52, seed=131):
    """The trash the pod ploughed through, thrown up and turning: card and paper (they flutter and hang in the air),
    bottles, cans, black bag, a monitor's grey shell. Real sizes, lit on one face by the low sun as they turn."""
    if th <= 0:
        return
    from PIL import ImageDraw, ImageFilter
    d = plate.d
    pod, back, side = v3(d["pod"]), v3(d["back"]), v3(d["side"])
    h_, w_ = buf.shape[:2]
    layer = Image.new("RGBA", (w_, h_), (0, 0, 0, 0))
    dr = ImageDraw.Draw(layer)
    kinds = [  # (colour lit, colour shade, size m, aspect, drag)
        ((168, 135, 95), (96, 76, 52), 0.42, 0.75, 1.6),      # cardboard
        ((184, 169, 140), (110, 100, 84), 0.28, 0.7, 2.6),    # paper
        ((150, 140, 120), (84, 78, 68), 0.32, 0.55, 2.2),     # newspaper
        ((40, 38, 38), (22, 21, 21), 0.45, 0.8, 1.2),         # black bag
        ((150, 82, 62), (80, 44, 34), 0.14, 0.45, 0.4),       # faded red can / bottle
        ((86, 104, 126), (46, 56, 70), 0.24, 0.4, 0.5),       # blue bottle
        ((196, 190, 176), (120, 116, 106), 0.20, 0.5, 0.6),   # white plastic
        ((116, 110, 102), (64, 60, 56), 0.38, 0.85, 0.3),     # grey monitor shell / pc case
        ((108, 80, 52), (60, 44, 30), 0.5, 0.35, 0.5),        # crate slat
    ]
    order = []
    for i in range(n):
        h = [hash01(i, seed + k) for k in range(10)]
        kind = kinds[(0, 1, 3, 3, 4, 5, 6, 7, 7, 8, 8, 0, 2)[int(h[9] * 13) % 13]]
        u0 = 9.5 * h[0]
        t0 = (1.0 - u0 / 9.5) * 0.30
        a = th - t0
        if a <= 0:
            continue
        drag = kind[4]
        v = -back * (1.0 + 4.5 * h[1]) + side * ((h[2] - 0.5) * 6.0) + np.array([0, 0, 2.5 + 4.5 * h[3]])
        # light things slow down in the air and sink slowly, swaying; heavy things fly a clean arc
        k = 1.0 / (1.0 + drag * 0.9)
        tt = (1.0 - math.exp(-drag * a)) / drag
        vt = 9.8 / (drag * 2.2)
        zfall = -4.9 * a * a if drag < 0.7 else -min(4.9 * a * a, vt * a)
        p = pod + back * u0 + side * (h[4] - 0.5) * 1.6 + np.array([0, 0, 0.3]) + v * (tt if drag >= 0.7 else a) + np.array([0, 0, zfall])
        p = p + np.array([math.sin(a * 3.1 + h[5] * 6.0), math.cos(a * 2.6 + h[6] * 6.0), 0]) * 0.25 * min(1.0, a) * (drag > 1.0)
        if p[2] < 0.04:
            continue
        x, y, z = plate.project([p])
        if not z[0] > 0.5:
            continue
        sz = min(16.0, kind[2] * (0.75 + 0.5 * h[7]) * plate.fp / z[0] * 0.5)
        if sz < 0.8:
            continue
        spin = (3.0 + 7.0 * h[8]) / (1.0 + 0.4 * drag)
        ang = h[6] * 6.3 + a * spin * (1 if h[8] > 0.5 else -1)
        turn = math.cos(a * spin * 0.8 + h[5] * 6.3)
        squash = 0.12 + 0.88 * abs(turn)
        lit = turn > 0
        col = tuple(int(c * 0.82) for c in (kind[0] if lit else kind[1]))
        asp = kind[3]
        pts = []
        for cx_, cy_ in ((-1, -asp), (1, -asp * (0.8 + 0.3 * h[4])), (1, asp), (-1 + 0.3 * h[2], asp * 1.05)):
            px_, py_ = cx_ * sz, cy_ * sz * squash
            pts.append((x[0] + px_ * math.cos(ang) - py_ * math.sin(ang), y[0] + px_ * math.sin(ang) + py_ * math.cos(ang)))
        fade = min(1.0, max(0.0, 1.0 - (a - 3.2) / 0.8))
        order.append((z[0], pts, col + (int(235 * fade),)))
    for _, pts, c in sorted(order, key=lambda o: -o[0]):
        dr.polygon(pts, fill=c)
    if order:
        layer = layer.filter(ImageFilter.GaussianBlur(0.55))
        fx.over(buf, np.asarray(layer, np.float32) / 255.0)


def embers(buf, plate, th, n=46, seed=55):
    """Hot bits from the heat shield, for half a second."""
    if th <= 0 or th > 0.9:
        return
    d = plate.d
    pod, back, side = v3(d["pod"]), v3(d["back"]), v3(d["side"])
    segs = []
    for i in range(n):
        h = [hash01(i, seed + k) for k in range(6)]
        life = 0.3 + 0.55 * h[0]
        if th > life:
            continue
        v = -back * (3.0 + 10.0 * h[1]) + side * ((h[2] - 0.5) * 12.0) + np.array([0, 0, 2.5 + 9.0 * h[3]])
        p0 = pod + back * (9.5 * (0.4 + 0.6 * h[4])) + np.array([0, 0, 0.3])
        def pos(tt):
            return p0 + v * tt + np.array([0, 0, -4.9 * tt * tt])
        xs, ys, zs = plate.project(np.array([pos(max(0.0, th - 0.03)), pos(th)]))
        if zs[0] > 0.4 and zs[1] > 0.4:
            segs.append((xs[0], ys[0], xs[1], ys[1], (1 - th / life) ** 0.8))
    fx.streaks(buf, segs, (1.0, 0.60, 0.25), width=1.4, blur=0.8, amount=1.3)


def shake(th, amp=1.0):
    """The camera at the hit: one hard kick, then it rings down in under a second (degrees yaw, pitch, roll)."""
    if th < 0:
        return 0.0, 0.0, 0.0
    e = math.exp(-th * 4.6) * amp
    return (e * 0.55 * math.sin(th * 41.0 + 0.5), e * (0.9 * math.cos(th * 33.0) - 0.25 * math.exp(-th * 14.0) * 3.0), e * 0.5 * math.sin(th * 27.0 + 1.3))


def shot_impact(frames):
    pa = Plate(os.path.join(PL, "impact_a.png"))
    pb = Plate(os.path.join(PL, "impact_b.png"))
    d = pb.d
    pod, back = v3(d["pod"]), v3(d["back"])
    hit = pod + back * 9.5
    t_hit = HIT_F / FPS

    def s_of(t):
        u = min(1.0, max(0.0, t / t_hit))
        return 150.0 * (1.0 - u) ** 1.0 * (1.0 - 0.45 * u)            # far and slow in the frame, then all at once

    def path(t):
        if t <= t_hit:
            return fall_point(d, s_of(t))
        k = 1.0 - math.exp(-(t - t_hit) * 9.0)                            # ploughing: from the touch to where it stops
        return hit + (pod - hit) * k + np.array([0, 0, 0.9])

    for f in frames:
        t = f / FPS
        th = t - t_hit
        mix = ease((th - 0.10) / 0.22)
        buf = pa.img * (1 - mix) + pb.img * mix
        # the fire's light on the yard before it lands, and its dying glow in the furrow after
        if th < 0:
            u = t / t_hit
            buf *= 1.0 + np.array([0.20, 0.07, -0.02], np.float32) * u ** 4
            trail(buf, pa, path, t, 0.0, life=1.6, alpha=0.42, r0=0.9, grow=2.2, seed=4)
            fireball(buf, pa, path(t), size=1.0, heat=0.9 + 0.3 * u, tail=[path(t - 0.01 * (i + 1)) for i in range(6)])
        else:
            trail(buf, pb, path, t, 0.0, life=1.8, alpha=0.42, r0=0.9, grow=2.2, seed=4, t_to=t_hit)
            fx.plume(buf, pb, v3(d["top"]), th, rate=10.0, life=5.0, wind=WIND, alpha=0.36, seed=5, sun_px=sun_px(pb, pod), t_start=0.5, r0=0.22, grow=0.4)
            if th < 0.9:
                fireball(buf, pb, path(t), size=1.3 * math.exp(-th * 4.0) + 0.3, heat=math.exp(-th * 5.0), core=th < 0.2)
            dust_field(buf, pb, th)
            trash_flung(buf, pb, th)
            splash(buf, pb, th)
            debris(buf, pb, th)
            shards(buf, pb, th)
            embers(buf, pb, th)
            x, y, z = pb.project([hit + (pod - hit) * 0.3])
            fl = math.exp(-th * 17.0)
            # the flash: a warm veil from the place it hit, never to white
            veil = np.zeros(buf.shape[:2], np.float32)[..., None] + np.zeros(3, np.float32)
            fx.glow(veil, x[0], y[0], 0.20 * buf.shape[1], (1.0, 1.0, 1.0), 1.0)
            al = np.clip(veil[..., :1] * 1.25 * fl + 0.10 * fl, 0, 0.90)
            buf = buf * (1 - al) + np.array([0.93, 0.80, 0.62], np.float32) * al
        e = ease(t / 4.8)
        sx, sy = sway(t, 0.10, 1.0)
        ky, kp, kr = shake(th, 1.0)
        rumble = 0.10 * ease((t - 0.9) / 1.2) * (1 if th < 0 else 0)      # the air shakes a little as it comes
        im = pb.cut(buf, yaw=0.5 - 0.5 * e + sx + ky + rumble * math.sin(t * 57.0), pitch=1.3 - 2.4 * ease(t / 2.6) + sy + kp + rumble * math.sin(t * 47.0),
                    roll=kr, fov=50.0 - 2.0 * e)
        save(im, "impact", f)


# ---------------------------------------------------------------------------------------------------------------
# 13 SKY
# ---------------------------------------------------------------------------------------------------------------
def shot_sky(frames):
    pl = Plate(os.path.join(PL, "sky.png"))
    d = pl.d
    cam = v3(d["pos"])

    # In this shot the pod comes in over the camera's left shoulder and falls away to the yard: fast while it is near,
    # slower and smaller as it sinks toward the roofs (one straight line in the air, eased along its length).
    right, up, fwd = pl.inv[0, :3], pl.inv[1, :3], -pl.inv[2, :3]
    yw, pt = math.radians(-21.0), math.radians(43.0)
    A = cam + (fwd * math.cos(pt) * math.cos(yw) + right * math.cos(pt) * math.sin(yw) + up * math.sin(pt)) * 42.0
    B = fall_point(d, 39.0)
    T0 = 0.3

    def path(t):
        u = min(1.0, max(-0.2, (t - T0) / (4.0 - T0)))
        k = 1.0 - (1.0 - u) ** 2.7 if u >= 0 else u * 2.7
        return A + (B - A) * k

    tn = T0 + 0.15
    hazed = base(pl)
    fx.horizon_haze(hazed, pl)
    for f in frames:
        t = f / FPS
        buf = hazed.copy()
        heat = 1.0 - 0.5 * ease((t - 1.0) / 3.0)                         # the glow fades as it slows in the thick air
        near = math.exp(-((t - tn) / 0.45) ** 2)
        buf *= 1.0 + np.array([0.16, 0.06, -0.01], np.float32) * near       # its light passes over the roofs
        trail(buf, pl, path, t, T0 - 0.2, step=1 / 96.0, life=3.6, alpha=0.30, r0=0.7, grow=1.7, seed=2, hot=0.45)
        p = path(t)
        fb = fireball(buf, pl, p, size=0.8, heat=heat, tail=[path(t - 0.012 * (i + 1)) for i in range(7)]) if t > T0 - 0.2 else None
        if fb:
            # the pod itself inside the fire: a small dark body ahead of the glow
            x, y, r = fb
            fx.blit(buf, fx.sprites("soft")[0], x, y, max(1.0, r * 0.5), (0.10, 0.07, 0.06), 0.5)
            fx.glow(buf, x, y, r * 0.3 + 0.8, (1.0, 0.86, 0.66), 0.45 * heat)
        e = ease_cubic(t / 4.0)
        sx, sy = sway(t, 0.30, 0.3)
        k = math.exp(-abs(t - tn) * 3.6) * 0.7                             # the air shakes as it goes over
        ky, kp = k * math.sin(t * 43.0), k * math.cos(t * 37.0)
        im = pl.cut(buf, yaw=-2.0 + 4.5 * e + sx + ky, pitch=7.0 - 11.5 * e + sy + kp, roll=0.3 * k * math.sin(t * 29.0), fov=50.0 - 4.0 * e)
        save(im, "sky", f)


# ---------------------------------------------------------------------------------------------------------------
# small things in the air: dust that hangs in the low sun (a few, soft, slow; anchored in the yard, so they have depth)
# ---------------------------------------------------------------------------------------------------------------
def motes(buf, plate, t, centre, spread=(5.0, 5.0, 2.2), n=70, seed=40, amount=0.10, mask=None):
    c = v3(centre)
    for i in range(n):
        h = [hash01(i, seed + k) for k in range(6)]
        p = c + np.array([(h[0] - 0.5) * 2 * spread[0], (h[1] - 0.5) * 2 * spread[1], h[2] * spread[2] + 0.15])
        p = p + np.array([WIND[0] * 0.25 * t + 0.08 * math.sin(t * 0.7 + h[3] * 6.3), WIND[1] * 0.25 * t + 0.08 * math.cos(t * 0.6 + h[4] * 6.3),
                          0.05 * math.sin(t * 0.9 + h[5] * 6.3)])
        x, y, z = plate.project([p])
        if not z[0] > 0.6:
            continue
        tw = 0.6 + 0.4 * math.sin(t * (1.0 + h[3]) + h[4] * 6.3)
        fx.glow(buf, x[0], y[0], max(0.7, 0.012 * plate.fp / z[0]), (1.0, 0.82, 0.62), amount * tw * min(1.0, 3.0 / z[0] + 0.35), mask)


# ---------------------------------------------------------------------------------------------------------------
# 16 HATCH (the frames are whole renders: land.py mode=fg shot=hatch; here only the slow push-in)
# ---------------------------------------------------------------------------------------------------------------
def shot_hatch(frames):
    src = os.path.join(ROOT, "hatch")
    f0 = np.asarray(Image.open(os.path.join(src, "f_0000.png")).convert("RGB"), np.float32)
    p1p = os.path.join(ROOT, "hatch_p1", "f_0000.png")
    red = np.clip(np.asarray(Image.open(p1p).convert("RGB"), np.float32) - f0, 0, 255) if os.path.exists(p1p) else 0.0   # what the low-battery lamp adds
    if not isinstance(red, float):                      # a dim lamp in a dark cabin: its light on the wall three times over, and a soft halo
        from PIL import ImageFilter
        halo = np.asarray(Image.fromarray(np.clip(red, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(16)), np.float32)
        red = np.clip(red - 2.0, 0, 255) * 3.0 + halo * 5.0 * np.array([1.0, 0.35, 0.25], np.float32)
    H0, W0 = f0.shape[:2]
    yy, xx = np.mgrid[0:H0, 0:W0].astype(np.float32)
    # the cut-away shell's edges (the camera looks in through the door side) go to black: the cabin is a pool of dim light
    ex = np.clip((np.abs(xx / W0 - 0.5) - 0.33) / 0.17, 0, 1)
    ey = np.clip((np.abs(yy / H0 - 0.5) - 0.36) / 0.14, 0, 1)
    low_left = np.clip((yy / H0 - 0.62) / 0.2, 0, 1) * (xx < W0 / 2)          # not over the tray of seedlings
    vig = (1.0 - 0.93 * (ex * ex * (3 - 2 * ex)) * (1.0 - 0.75 * low_left)) * (1.0 - 0.45 * ey * ey * (1.0 - low_left))
    vig = vig[..., None]
    for f in frames:
        t = f / FPS
        k = 0 if f < 36 else f                          # nothing moves before the eyes flutter: one render
        a = np.asarray(Image.open(os.path.join(src, "f_%04d.png" % k)).convert("RGB"), np.float32)
        pulse = (0.5 + 0.5 * math.sin(t * 2 * math.pi / 1.25 - 1.2)) ** 2
        im = Image.fromarray(np.clip((a + red * pulse) * vig, 0, 255).astype(np.uint8))
        e = ease(f / 133.0)
        z = 1.05 + 0.05 * e                             # the slow push-in
        w, h = im.width / z, im.height / z
        x0, y0 = (im.width - w) / 2 - 4.0, (im.height - h) * (0.80 - 0.15 * e)
        im = im.resize((960, 540), Image.LANCZOS, box=(x0, y0, x0 + w, y0 + h))
        save(im, "hatch", f)


# ---------------------------------------------------------------------------------------------------------------
# 17 LOOK: through Lumi's eyes. The hatch jams, gives, falls; the yard; she looks left, right, and far, to the bench.
# ---------------------------------------------------------------------------------------------------------------
LOOK_FG_LAST = 76


def shot_look(frames):
    from PIL import ImageFilter
    pl = Plate(os.path.join(PL, "look_bg.png"))
    d = pl.d
    door = v3(d["door"])
    fgd = os.path.join(ROOT, "look_fg")
    cache = {}
    hole = None
    for f in frames:
        t = f / FPS
        buf = base(pl)
        motes(buf, pl, t, door + v3(d["f"]) * 2.0 + np.array([0, 0, 0.2]), (3.0, 4.0, 1.8), n=80, seed=41, amount=0.11)
        k = min(f, LOOK_FG_LAST)
        if k not in cache:
            cache.clear()
            g = Image.open(os.path.join(fgd, "g_%04d.png" % k)).convert("RGBA")
            if g.size != (pl.w, pl.h):          # the cabin is rendered smaller (it is the soft, dark frame of the picture)
                g = g.resize((pl.w, pl.h), Image.BICUBIC)
            a = np.asarray(g, np.float32) / 255.0
            # the furrow's rim dips under the slabs at its edge: seen from in here that is two black patches. Out they go
            # (found once, in the last frame, where the ramp lies open; a pixel leaves only while it is black)
            if hole is None:
                g76 = np.asarray(Image.open(os.path.join(fgd, "g_%04d.png" % LOOK_FG_LAST)).convert("RGBA").resize((pl.w, pl.h), Image.BICUBIC), np.float32) / 255.0
                hm = (g76[..., 3] > 0.8) & (g76[..., :3].max(axis=2) < 0.016)
                hm[:int(pl.h * 0.62)] = False
                hole = np.asarray(Image.fromarray((hm * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(1.5)), np.float32) / 255.0
            dark = np.clip(1.0 - a[..., :3].max(axis=2) / 0.05, 0, 1)
            a[..., 3] *= 1.0 - hole * dark
            # the cabin round the door is only a dark frame to her: warm walls go down to a deep brown, the cool ramp stays
            warm = np.clip((a[..., 0] - a[..., 2] * 1.15) / (a[..., 0] + 1e-3) * 4.0, 0, 1)[..., None]
            a[..., :3] *= 1.0 - 0.60 * warm
            cache[k] = a
        fg = cache[k]
        # her eyes are used to the dark: the first light blooms, then settles
        open_k = ease((t - 1.95) / 0.6)
        adapt = open_k * (0.10 + 0.90 * math.exp(-max(0.0, t - 2.6) * 1.7)) + 0.6 * min(1.0, max(0.0, (t - 0.55) / 0.2)) * (1 - open_k)
        seen = buf * (1 - fg[..., 3:4])
        hi = np.clip(seen - 0.42, 0, 1)
        bl = np.asarray(Image.fromarray((np.clip(hi * 1.6, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(22)), np.float32) / 255.0
        fx.over(buf, fg)
        buf = buf + bl * (0.65 * adapt) * np.array([1.0, 0.86, 0.70], np.float32)
        buf = buf * (1.0 + 0.10 * adapt * (1 if t > 1.9 else 0))
        # where she looks
        yaw = -7.5 * (ease_cubic((t - 2.95) / 0.75) - ease_cubic((t - 3.75) / 0.9)) + 3.0 * (ease_cubic((t - 3.75) / 0.9) - ease_cubic((t - 4.65) / 0.8)) \
            - 1.5 * ease_cubic((t - 4.65) / 0.8)
        pitch = -1.5 * ease_cubic((t - 2.95) / 0.75) + 2.6 * ease_cubic((t - 4.65) / 0.8)
        jolt = 0.0
        for at, amp in ((0.55, 0.35), (1.15, 0.12), (1.52, 0.2), (2.73, 0.5)):
            if t >= at:
                jolt += amp * math.exp(-(t - at) * 9.0) * math.sin((t - at) * 34.0)
        sx, sy = sway(t, 0.10, 4.0)
        im = pl.cut(buf, yaw=yaw + sx, pitch=pitch + sy - jolt, roll=-2.0 + 2.0 * ease((t - 2.6) / 2.0) + 0.5 * jolt, fov=56.0 - 5.0 * ease_cubic((t - 4.4) / 1.2))
        save(im, "look", f)


# ---------------------------------------------------------------------------------------------------------------
# 18 VOICE
# ---------------------------------------------------------------------------------------------------------------
def shot_voice(frames):
    pl = Plate(os.path.join(PL, "voice.png"))
    d = pl.d
    top = v3(d["top"])
    sp = sun_px(pl, top)
    ld = os.path.join(ROOT, "voice_lumi")
    for f in frames:
        t = f / FPS
        buf = base(pl)
        fx.plume(buf, pl, top + np.array([0, 0, -0.15]), t + 40.0, rate=8.0, life=7.0, wind=WIND, alpha=0.17, seed=5, sun_px=sp)
        fx.plume(buf, pl, v3(d["spark"]) + np.array([0, 0, 0.1]), t + 40.0, rate=5.0, life=4.0, wind=WIND, r0=0.07, grow=0.2, alpha=0.2, seed=9, sun_px=sp)
        motes(buf, pl, t, v3(d["door"]) + np.array([0, 0, 0.3]), (2.5, 2.5, 1.8), n=40, seed=43, amount=0.08)
        fx.over(buf, fx.load_rgba(os.path.join(ld, "l_%04d.png" % f)))
        e = ease(t / 6.3)
        up = ease((t - 0.4) / 1.6)
        sx, sy = sway(t, 0.05, 5.0)
        im = pl.cut(buf, yaw=0.4 - 0.4 * e + sx, pitch=-0.8 + 2.2 * up + sy, fov=35.5 - 2.5 * e)
        save(im, "voice", f)


# ---------------------------------------------------------------------------------------------------------------
# 19 BENCH: the plate is wide; the film camera pans in it with Lumi, from the pod to the bench
# ---------------------------------------------------------------------------------------------------------------
def shot_bench(frames):
    pl = Plate(os.path.join(PL, "bench.png"))
    d = pl.d
    top = v3(d["top"])
    sp = sun_px(pl, top)
    ld = os.path.join(ROOT, "bench_lumi")
    for f in frames:
        t = f / FPS
        buf = base(pl)
        fx.plume(buf, pl, top + np.array([0, 0, -0.15]), t + 60.0, rate=8.0, life=7.0, wind=WIND, alpha=0.36, seed=5, sun_px=sp)
        motes(buf, pl, t, v3(d["end"]) + np.array([0, 0, 0.3]), (4.0, 4.0, 1.8), n=60, seed=44, amount=0.07)
        # her soft shade and the thrusters' cyan on the slabs under her (the layer has no ground of its own)
        kk = ease_cubic((t - 2.6) / 3.4)
        feet = v3(d["door"]) * (1 - kk) + v3(d["end"]) * kk
        feet[2] = d["pad_z"]
        fxp, fyp, fzp = pl.project([feet, feet + v3(d["r"]) * 0.30])
        rx = abs(fxp[1] - fxp[0])
        yy, xx = np.mgrid[0:pl.h, 0:pl.w]
        g = np.exp(-(((xx - fxp[0]) / (rx * 1.15)) ** 2 + ((yy - fyp[0]) / (rx * 0.30)) ** 2))[..., None].astype(np.float32)
        buf = buf * (1 - 0.42 * g)
        g2 = np.exp(-(((xx - fxp[0]) / (rx * 0.75)) ** 2 + ((yy - fyp[0]) / (rx * 0.19)) ** 2))[..., None].astype(np.float32)
        buf = buf + g2 * 0.085 * np.array([0.35, 0.95, 1.0], np.float32)
        fx.over(buf, fx.load_rgba(os.path.join(ld, "l_%04d.png" % f)))
        # the pan: holds on her by the pod, starts a little after her head finds the bench, lands before she does
        e = ease_cubic((t - 1.3) / 5.4)
        sx, sy = sway(t, 0.06, 6.0)
        im = pl.cut(buf, yaw=23.0 - 46.0 * e + sx, pitch=-1.2 + 0.7 * e + sy, fov=40.0)
        save(im, "bench", f)


# ---------------------------------------------------------------------------------------------------------------
# 20 ALONE
# ---------------------------------------------------------------------------------------------------------------
def shot_alone(frames):
    pl = Plate(os.path.join(PL, "alone.png"))
    d = pl.d
    top = v3(d["top"])
    sp = sun_px(pl, top)
    for f in frames:
        t = f / FPS
        buf = base(pl)
        fx.plume(buf, pl, top + np.array([0, 0, -0.15]), t + 80.0, rate=8.0, life=7.5, wind=WIND, alpha=0.36, seed=5, sun_px=sp)
        fx.plume(buf, pl, v3(d["spark"]) + np.array([0, 0, 0.1]), t + 80.0, rate=5.0, life=4.0, wind=WIND, r0=0.07, grow=0.2, alpha=0.2, seed=9, sun_px=sp)
        motes(buf, pl, t, v3(d["end"]) + np.array([0, 0, 0.3]), (5.0, 5.0, 2.5), n=70, seed=45, amount=0.06)
        e = ease(t / 2.6)
        sx, sy = sway(t, 0.04, 7.0)
        im = pl.cut(buf, yaw=0.5 * e + sx, pitch=-0.6 + 1.0 * e + sy, fov=44.0 + 3.0 * e)       # it draws back: she is small, the town is big
        save(im, "alone", f)


# ---------------------------------------------------------------------------------------------------------------
# 21 HAND-OFF: frames 0-57 are whole renders (the glide ends on the game camera); the hold is the last of them,
# with the one amber guide coming up at the bench.
# ---------------------------------------------------------------------------------------------------------------
HO_LAST = 57
GUIDE_H = 7.5


class FramePlate(Plate):
    """A whole rendered frame used as a plate (its own camera json)."""
    def __init__(self, png, js):
        Plate.__init__(self, png, js)


def guide(buf, plate, level):
    """The one amber guide: a thin soft column of light on the bench, no ring (art direction: amber = the next step)."""
    if level <= 0.003:
        return
    b = v3(plate.d["bench"])
    amber = fx.srgb("#ffb342")
    foot = np.array([b[0] - 0.25, b[1] - 0.05, plate.d["pad_z"] + 0.96])
    n = 90
    pts = np.array([foot + np.array([0, 0, GUIDE_H * i / (n - 1)]) for i in range(n)])
    x, y, z = plate.project(pts)
    for i in range(n):
        u = i / (n - 1)
        fade = min(1.0, u / 0.05) * (1.0 - 0.45 * min(1.0, u / 0.3)) * (1.0 - max(0.0, (u - 0.3) / 0.7)) if u > 0 else 0.0
        if not z[i] > 0:
            continue
        px = plate.fp / z[i]
        fx.glow(buf, x[i], y[i], max(1.1, 0.055 * px), amber, 0.20 * fade * level)
        fx.glow(buf, x[i], y[i], max(2.0, 0.22 * px), amber, 0.022 * fade * level)
    px = plate.fp / z[0]
    fx.glow(buf, x[0], y[0] + 0.05 * px, 0.42 * px, amber, 0.16 * level)        # its light on the bench top


def shot_handoff(frames):
    src = os.path.join(ROOT, "handoff")
    for f in frames:
        k = min(f, HO_LAST)
        pl = Plate(os.path.join(src, "f_%04d.png" % k), os.path.join(src, "cam_%04d.json" % k))
        t = f / FPS
        buf = base(pl)
        motes(buf, pl, t, v3(pl.d["end"]) + v3(pl.d["f"]) * 2.5 + np.array([0, 0, 0.3]), (4.5, 5.0, 2.2), n=70, seed=46, amount=0.07)
        guide(buf, pl, ease((t - 2.45) / 0.75))
        im = Image.fromarray((np.clip(buf, 0, 1) * 255 + 0.5).astype(np.uint8))
        save(im, "handoff", f)


# ---------------------------------------------------------------------------------------------------------------
def main():
    shot = sys.argv[1]
    num, n = SHOTS[shot]
    frames = list(range(n))
    if "--frames" in sys.argv:
        frames = [int(v) for v in sys.argv[sys.argv.index("--frames") + 1].split(",")]
    if "--force" not in sys.argv and "--frames" not in sys.argv:
        frames = [f for f in frames if not os.path.exists(os.path.join(ROOT, "out", shot, "f_%04d.png" % f))]
    if "--part" in sys.argv:        # "k/n": every n-th frame starting at k (two processes side by side)
        k, m = (int(v) for v in sys.argv[sys.argv.index("--part") + 1].split("/"))
        frames = [f for f in frames if f % m == k]
    if frames:
        globals()["shot_" + shot](frames)
    if "--encode" in sys.argv:
        os.makedirs(FILM, exist_ok=True)
        fx.encode(os.path.join(ROOT, "out", shot), n, os.path.join(FILM, "%02d_%s.mp4" % (num, shot)), POSTER[shot], os.path.join(FILM, "%02d_%s.jpg" % (num, shot)))


if __name__ == "__main__":
    main()
