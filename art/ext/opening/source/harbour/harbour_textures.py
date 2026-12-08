"""Greenfall opening, harbour set: tileable ground textures painted in numpy (no photos).

    python3 harbour_textures.py OUTDIR        -> ground_wet_asphalt_{albedo,roughness,normal}.png
                                                 ground_clean_asphalt_{albedo,roughness,normal}.png  (1024, tile 3 m)
                                                 plus *_tiled3x3.jpg checks in OUTDIR/check/

wet   = the dirty quay: dark asphalt (#3b3634 .. #55453d) under a pale film of grime that gathers in
        drifts, hollows that hold water (low roughness, flat normal), stone aggregate showing through.
clean = what Lumi leaves: the same asphalt, darker and evenly wet, no grime, aggregate crisp.
Every layer comes from periodic FFT noise, so the maps tile exactly. Normal maps are OpenGL (+Y up).
"""
import os, sys
import numpy as np
from PIL import Image

N = 1024


def srgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


def fbm(beta, seed, lo=0.0, hi=1e9):
    """Periodic noise with a 1/f^beta spectrum, band-limited to [lo, hi] cycles per tile; mean 0, sd 1."""
    rng = np.random.default_rng(seed)
    fx = np.fft.fftfreq(N)[:, None] * N
    fy = np.fft.rfftfreq(N)[None, :] * N
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    amp = f ** (-beta) * (f >= lo) * (f <= hi)
    amp[0, 0] = 0.0
    a = np.fft.irfft2(amp * np.exp(1j * rng.uniform(0, 2 * np.pi, amp.shape)), s=(N, N)).astype(np.float32)
    return (a - a.mean()) / a.std()


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def stones(seed, n=5200, rmin=1.2, rmax=4.2):
    """Aggregate: small rounded stones, periodic. Returns (height 0..1, per-stone tone -1..1)."""
    rng = np.random.default_rng(seed)
    h = np.zeros((N, N), np.float32)
    tone = np.zeros((N, N), np.float32)
    xs, ys = rng.uniform(0, N, n), rng.uniform(0, N, n)
    rs = rmin + (rmax - rmin) * rng.random(n) ** 2.2
    ts = rng.uniform(-1, 1, n)
    for x, y, r, t in zip(xs, ys, rs, ts):
        R = int(r + 2)
        ix, iy = int(x), int(y)
        gx = (np.arange(ix - R, ix + R + 1))
        gy = (np.arange(iy - R, iy + R + 1))
        X, Y = np.meshgrid(gx - x, gy - y)
        e = 1 + 0.35 * t
        d = np.sqrt((X * e) ** 2 + (Y / e) ** 2) / r
        dome = np.clip(1 - d * d, 0, 1) ** 0.6
        sl = np.ix_(gy % N, gx % N)
        m = dome > h[sl]
        h[sl] = np.where(m, dome, h[sl])
        tone[sl] = np.where(m, t, tone[sl])
    return h, tone


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    n = np.stack([-dx, dy, np.ones_like(h)], axis=2)      # image rows go down: +Y up in GL = -row
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def save(a, path):
    a = np.clip(a, 0, 1)
    if a.ndim == 2:
        Image.fromarray((a * 255 + 0.5).astype(np.uint8), "L").save(path, optimize=True)
    else:
        Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGB").save(path, optimize=True)


def tiled(path, out):
    im = Image.open(path).convert("RGB").resize((384, 384), Image.LANCZOS)
    sh = Image.new("RGB", (384 * 3, 384 * 3))
    for i in range(3):
        for j in range(3):
            sh.paste(im, (i * 384, j * 384))
    sh.save(out, quality=88)


def build(outdir):
    os.makedirs(os.path.join(outdir, "check"), exist_ok=True)
    st_h, st_t = stones(3)
    fine = fbm(0.6, 5, lo=60)                      # bitumen grain
    mid = fbm(1.6, 7, lo=3, hi=80)
    big = fbm(1.8, 9, lo=4, hi=16)                 # hollows: small, many, so the tile does not read as a repeat
    drift = fbm(1.5, 11, lo=5, hi=70)
    crack = fbm(1.2, 13, lo=4, hi=120)
    # hairline cracks: zero crossings of a band-limited field, kept sparse by a second field
    cr = smooth(0.030, 0.0, np.abs(crack)) * smooth(0.2, 0.9, fbm(2.0, 15, lo=1, hi=5))
    # ---- asphalt body (shared)
    binder = srgb("#3b3634")
    stone_lo, stone_hi = srgb("#55453d"), srgb("#7a6d66")
    body = binder[None, None, :] * (1 + 0.10 * mid[..., None] + 0.05 * fine[..., None])
    sc = stone_lo[None, None, :] + (stone_hi - stone_lo)[None, None, :] * (st_t[..., None] * 0.5 + 0.5)
    show = smooth(0.25, 0.75, st_h)[..., None] * 0.80
    body = body * (1 - show) + sc * show
    body = body * (1 - cr[..., None] * 0.6)
    height = st_h * 0.55 + fine * 0.05 + mid * 0.04 - cr * 0.6
    # ---- wet / dirty
    hollow = smooth(1.25, 1.75, big + mid * 0.12)                 # standing water
    damp = smooth(0.2, 1.3, big + mid * 0.12)
    grime = smooth(-0.9, 1.5, drift + fine * 0.10) * 0.85 * (1 - hollow * 0.8)
    grime = np.clip(grime * (1 - 0.45 * smooth(0.3, 0.8, st_h)), 0, 1)   # the film sits between the stones
    gcol = srgb("#8c7671") * 0.55 + srgb("#a8875f") * 0.45
    gcol = gcol[None, None, :] * (0.88 + 0.10 * mid[..., None])
    alb = body * (1 - 0.18 * damp[..., None])
    alb = alb * (1 - grime[..., None] * 0.70) + gcol * grime[..., None] * 0.70
    alb = alb * (1 - hollow[..., None] * 0.45)
    # a few paper / plastic crumbs caught in the film (kept sparse: no confetti)
    rng = np.random.default_rng(21)
    cm = (fbm(0.2, 23, lo=120) > 3.15) & (grime > 0.45)
    cm = np.maximum.reduce([np.roll(np.roll(cm, i, 0), j, 1) for i in (0, 1) for j in (0, 1)])
    alb = np.where(cm[..., None], alb * 0.45 + srgb("#b8a98c")[None, None, :] * 0.5, alb)
    rough = 0.42 + 0.10 * fine * 0.3 - 0.10 * damp
    rough = rough * (1 - grime) + 0.86 * grime
    rough = rough * (1 - hollow) + 0.06 * hollow
    h_wet = height * (1 - hollow) * (1 - 0.5 * grime)
    save(alb, os.path.join(outdir, "ground_wet_asphalt_albedo.png"))
    save(rough, os.path.join(outdir, "ground_wet_asphalt_roughness.png"))
    save(normal_from_height(h_wet, 9.0), os.path.join(outdir, "ground_wet_asphalt_normal.png"))
    # ---- clean: darker, evenly wet, crisp
    albc = body * 0.62 * (1 + 0.04 * big[..., None])
    roughc = 0.16 + 0.05 * (1 - smooth(0.2, 0.8, st_h)) + 0.03 * mid - 0.06 * smooth(0.5, 1.0, big)
    save(albc, os.path.join(outdir, "ground_clean_asphalt_albedo.png"))
    save(roughc, os.path.join(outdir, "ground_clean_asphalt_roughness.png"))
    save(normal_from_height(height, 7.0), os.path.join(outdir, "ground_clean_asphalt_normal.png"))
    for k in ("wet", "clean"):
        for m in ("albedo", "roughness", "normal"):
            tiled(os.path.join(outdir, "ground_%s_asphalt_%s.png" % (k, m)), os.path.join(outdir, "check", "ground_%s_asphalt_%s_tiled3x3.jpg" % (k, m)))
    for k, a in (("wet", alb), ("clean", albc)):
        print(k, "albedo mean sRGB", (np.clip(a, 0, 1).mean(axis=(0, 1)) * 255).round(0))


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else ".")
