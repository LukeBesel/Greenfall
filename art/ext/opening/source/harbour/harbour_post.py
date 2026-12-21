"""Greenfall opening, harbour set: the finish for harbour_scene.py renders.

    python3 harbour_post.py IN.png OUT.jpg [--haze 300] [--haze-max 0.72] [--haze-sat 0.75] [--cool 0.5] [--quiet 1 --quiet-from 0.75] [--wb 0.08] [--sat 1.12] [--bloom 0.2] [--size WxH] [--lift 0.0]

IN.png is the AgX beauty, IN_depth.png the camera distance (16 bit, 0..400 m). Adds distance haze in
the colour of the sky just above the horizon (warm toward the sun, cooler away from it), a small
highlight bloom, a touch of saturation and a faint vignette; prints mean / crushed / clipped.
"""
import sys
import numpy as np
from PIL import Image, ImageFilter

DEPTH_MAX = 400.0


def to_lin(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def to_srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def blur(a, sigma):
    """Gaussian blur of a float HxWxC array in 0..1 (through 8 bit PIL per channel is too coarse: FFT)."""
    H, W = a.shape[:2]
    fy = np.fft.fftfreq(H)[:, None]
    fx = np.fft.rfftfreq(W)[None, :]
    k = np.exp(-2 * (np.pi * sigma) ** 2 * (fx * fx + fy * fy))
    pad = int(sigma * 3)
    out = np.empty_like(a)
    for c in range(a.shape[2]):
        p = np.pad(a[..., c], pad, mode="edge")
        fyp = np.fft.fftfreq(p.shape[0])[:, None]
        fxp = np.fft.rfftfreq(p.shape[1])[None, :]
        kp = np.exp(-2 * (np.pi * sigma) ** 2 * (fxp * fxp + fyp * fyp))
        out[..., c] = np.fft.irfft2(np.fft.rfft2(p) * kp, s=p.shape)[pad:pad + H, pad:pad + W]
    return out


def finish(src, dst, haze=300.0, haze_max=0.72, sat=1.12, bloom=0.2, size=None, lift=0.0, haze_start=6.0, vig=0.10, quality=92, gain=1.0, haze_sat=0.75, cool=0.5, quiet=0.0, quiet_from=0.75, wb=0.0, horizon_fix=0.0):
    im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32) / 255.0
    H, W, _ = im.shape
    dep = np.asarray(Image.open(src[:-4] + "_depth.png")).astype(np.float32)
    dep = dep / (65535.0 if dep.max() > 255 else 255.0)
    if dep.ndim == 3:
        dep = dep[..., 0]
    sky = dep >= 0.995
    d = dep * DEPTH_MAX
    lin = to_lin(im) * gain
    # haze colour: the sky a little above the horizon in each column, spread sideways
    hz = np.zeros((W, 3), np.float32)
    ok = np.zeros(W, bool)
    for x in range(W):
        rows = np.nonzero(sky[:, x])[0]
        if len(rows) > 4:
            lo = rows.max()
            band = lin[max(0, lo - max(4, H // 18)):lo + 1, x][sky[max(0, lo - max(4, H // 18)):lo + 1, x]]
            if len(band):
                hz[x] = band.mean(axis=0)
                ok[x] = True
    if not ok.any():
        hz[:] = np.array([0.50, 0.36, 0.25], np.float32)       # no sky in frame (aerial): a fixed warm haze
        ok[:] = True
    if ok.any():
        xs = np.arange(W)
        for c in range(3):
            hz[:, c] = np.interp(xs, xs[ok], hz[ok, c])
        k = max(3, W // 10)
        ker = np.hanning(2 * k + 1)
        ker /= ker.sum()
        hz = np.stack([np.convolve(np.pad(hz[:, c], k, mode="edge"), ker, mode="valid") for c in range(3)], axis=1)
        f = (1 - np.exp(-np.maximum(d - haze_start, 0) / haze)) * haze_max
        f = np.where(sky, 0.0, f)[..., None]
        hzl = hz.mean(axis=1, keepdims=True)
        hz = hzl + (hz - hzl) * haze_sat                  # haze is paler than the sky it comes from
        lin = lin * (1 - f) + hz[None, :, :] * f * 0.92
    # the sea plane ends before the true horizon: mend the 1-2 px strip of under-sky that shows there
    if horizon_fix > 0:
        far = dep > 0.9
        lum_r = np.array([lin[r][far[r]].mean() if far[r].sum() > W // 3 else np.nan for r in range(H)])
        dip = np.full(H, 0.0)
        for r in range(6, H - 6):
            nb = np.nanmean([lum_r[r - 4], lum_r[r - 3], lum_r[r + 3], lum_r[r + 4]])
            if np.isfinite(nb) and np.isfinite(lum_r[r]):
                dip[r] = nb - lum_r[r]
        r = int(np.argmax(dip))
        if dip[r] > 0.01:
            for k in range(-2, 3):
                t_ = (k + 3) / 6.0
                row = lin[r - 3] * (1 - t_) + lin[r + 3] * t_
                lin[r + k] = np.where(far[r + k][:, None], row, lin[r + k])
            print("horizon seam mended at row", r)
    # bloom from the highlights only
    if bloom > 0:
        lum = lin.mean(axis=2, keepdims=True)
        hi = lin * np.clip((lum - 0.55) / 0.45, 0, 1)
        lin = lin + (blur(hi, W * 0.012) * 0.6 + blur(hi, W * 0.04) * 0.4) * bloom
    out = to_srgb(lin)
    # saturation and vignette in display space
    if wb != 0:
        out = out * np.array([1 - 0.5 * wb, 1.0, 1 + wb], np.float32)[None, None, :]      # wb > 0 cools the whole frame a touch
    g = out.mean(axis=2, keepdims=True)
    out = g + (out - g) * sat
    # split tone: the shade leans to the bible's cool #4a5a78, the lights stay warm
    if cool > 0:
        sh = np.clip(1 - g / 0.42, 0, 1) ** 1.3
        tint = np.array([0.29, 0.35, 0.47], np.float32)
        tint = tint / tint.mean()
        out = out * (1 - cool * sh) + out.mean(axis=2, keepdims=True) * tint[None, None, :] * (cool * sh)
    yy, xx = np.mgrid[0:H, 0:W]
    r2 = ((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2
    out = out * (1 - vig * np.clip(r2 - 0.35, 0, 2)[..., None] * 0.6)
    # loading art: the band where the bar sits is calmed (softer, a little darker), never blanked
    if quiet > 0:
        m = np.clip((yy / H - (quiet_from - 0.10)) / 0.22, 0, 1)
        m = (m * m * (3 - 2 * m))[..., None] * quiet
        soft = blur(out, W * 0.006)
        out = out * (1 - m * 0.65) + soft * (m * 0.65)
        gq = out.mean(axis=2, keepdims=True)
        out = np.where(gq > 0.30, 0.30 + (out - 0.30) * (1 - 0.55 * m), out) * (1 - 0.22 * m)
    out = lift + out * (1 - lift)
    rng = np.random.default_rng(1)
    out = np.clip(out + rng.uniform(-0.5, 0.5, out.shape) / 255.0, 2.0 / 255.0, 253.0 / 255.0)
    img = Image.fromarray((out * 255 + 0.5).astype(np.uint8))
    if size:
        img = img.resize(size, Image.LANCZOS)
    if dst.lower().endswith(".png"):
        img.save(dst)
    else:
        img.save(dst, quality=quality, subsampling=0)
    a = np.asarray(img).astype(float)
    print("%s  mean %.1f  crushed(<=2) %.2f%%  clipped(>=253) %.2f%%  p1 %.0f p99 %.0f" % (
        dst, a.mean(), 100 * (a.max(axis=2) <= 2).mean(), 100 * (a.min(axis=2) >= 253).mean(), np.percentile(a, 1), np.percentile(a, 99)))


if __name__ == "__main__":
    a = sys.argv[1:]
    kw = {}
    i = 2
    while i < len(a):
        k = a[i].lstrip("-").replace("-", "_")
        v = a[i + 1]
        kw[k] = tuple(int(x) for x in v.split("x")) if k == "size" else float(v)
        i += 2
    finish(a[0], a[1], **kw)
