# Greenfall opening, ground half: the sky of the harbour set, painted in numpy (no photos, no HDRI).
#   python3 harbour_sky.py dusk 2048 out.exr [preview.jpg]      kinds: dusk | dusk_gold | night | dawn
# make_sky(kind, W) returns an equirect float32 image (H = W/2, linear Rec.709, scene-referred) in
# Blender's Environment Texture convention (u = atan2(y, -x), v = elevation; Z up). The same array is
# used three ways: the world light of harbour_scene.py (8192 wide), the Godot skybox
# skybox/dusk_harbour.exr (2048 wide), and the haze colour of harbour_post.py (its horizon row).
# Model: an elevation gradient (cool zenith -> warm horizon, the horizon is the brightest band), a
# wide warm glow on the sun side, a soft veiled sun disc, and two cloud layers ray-cast onto planes
# (a broken stratocumulus deck and thin high streaks) built from one tileable FFT fBm field. Clouds
# are shaded by thickness: thin edges take the low sun, thick cores go slate.
import math, sys, os
import numpy as np

SUN_AZ = math.radians(160.0)   # direction TO the sun, from +X counter-clockwise (west-north-west)
SUN_EL = math.radians(6.5)


def srgb(h):
    h = h.lstrip('#')
    c = np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).astype(np.float32)


PAL = {
    # zenith, mid sky, low sky, horizon (away from sun), horizon glow (sun side), sun, cloud lit, cloud core, exposure
    'dusk': dict(zen=srgb('#56647e') * 0.42, mid=srgb('#7f8ea6') * 0.62, low=srgb('#cda287') * 1.05,
                 hor=srgb('#d8b494') * 1.25, glow=srgb('#ffb070') * 2.6, sun=srgb('#ffd9a8') * 9.0,
                 lit=srgb('#f0b98c') * 1.35, core=srgb('#5a6274') * 0.42, high=srgb('#e9b596') * 0.95,
                 cover=0.50, sun_el=SUN_EL, ground=srgb('#3c4658') * 0.25),
    # the harbour set's own dusk: more gold on the sun side and in the cloud edges (the owner's world target)
    'dusk_gold': dict(zen=srgb('#465672') * 0.34, mid=srgb('#6f82a0') * 0.50, low=srgb('#d8a070') * 0.80,
                 hor=srgb('#f0b070') * 1.10, glow=srgb('#ffb04a') * 2.1, sun=srgb('#ffe0a8') * 9.0,
                 lit=srgb('#ffb060') * 1.9, core=srgb('#4a5266') * 0.24, high=srgb('#f2b27c') * 1.0,
                 cover=0.60, edge=0.75, sun_el=SUN_EL, ground=srgb('#3c4658') * 0.25, glow_h=10.0, glow_az=34.0, coff=(0.25, 0.9)),
    'dawn': dict(zen=srgb('#5c6a82') * 0.40, mid=srgb('#8b98ac') * 0.66, low=srgb('#d2b29c') * 1.00,
                 hor=srgb('#dcc2a8') * 1.20, glow=srgb('#ffc08a') * 2.0, sun=srgb('#ffe2bd') * 5.0,
                 lit=srgb('#eec4a0') * 1.2, core=srgb('#626a7a') * 0.45, high=srgb('#e8c4a8') * 0.9,
                 cover=0.36, sun_el=math.radians(2.0), ground=srgb('#3c4658') * 0.25),
    'night': dict(zen=srgb('#141c2e') * 0.30, mid=srgb('#1c2a44') * 0.45, low=srgb('#33415c') * 0.55,
                  hor=srgb('#46546c') * 0.60, glow=srgb('#6f7f9c') * 0.55, sun=srgb('#dfe8f8') * 6.0,
                  lit=srgb('#8c9cb8') * 0.55, core=srgb('#1a2233') * 0.30, high=srgb('#5c6c88') * 0.40,
                  cover=0.42, sun_el=math.radians(24.0), ground=srgb('#1c2a44') * 0.12),
}


def fbm_field(n=2048, beta=1.75, seed=7):
    """Tileable fractal noise from a 1/f^beta spectrum, normalised to mean 0, sd 1."""
    rng = np.random.default_rng(seed)
    fx = np.fft.fftfreq(n)[:, None]
    fy = np.fft.rfftfreq(n)[None, :]
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    amp = f ** (-beta)
    amp[0, 0] = 0.0
    spec = amp * np.exp(1j * rng.uniform(0, 2 * np.pi, amp.shape))
    a = np.fft.irfft2(spec, s=(n, n)).astype(np.float32)
    return (a - a.mean()) / a.std()


def bilinear(tex, u, v):
    """Wrapped bilinear lookup; u, v in texture units (1 = one tile)."""
    n = tex.shape[0]
    x = (u % 1.0) * n
    y = (v % 1.0) * n
    x0 = np.floor(x).astype(np.int32) % n
    y0 = np.floor(y).astype(np.int32) % n
    x1 = (x0 + 1) % n
    y1 = (y0 + 1) % n
    fx = (x - np.floor(x)).astype(np.float32)
    fy = (y - np.floor(y)).astype(np.float32)
    return (tex[y0, x0] * (1 - fx) + tex[y0, x1] * fx) * (1 - fy) + (tex[y1, x0] * (1 - fx) + tex[y1, x1] * fx) * fy


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def make_sky(kind='dusk', W=2048, clouds=True):
    P = PAL[kind]
    H = W // 2
    u = (np.arange(W, dtype=np.float32) + 0.5) / W
    v = (np.arange(H, dtype=np.float32) + 0.5) / H      # row 0 = bottom (Blender image order)
    phi = (u - 0.5) * 2 * np.pi
    el = (v - 0.5) * np.pi
    out = np.zeros((H, W, 3), np.float32)
    f1 = fbm_field(2048, 1.9, 7)
    f2 = fbm_field(2048, 1.5, 21)
    sun_el = P['sun_el']
    sd = np.array([math.cos(SUN_AZ) * math.cos(sun_el), math.sin(SUN_AZ) * math.cos(sun_el), math.sin(sun_el)], np.float32)
    dx_row = -np.cos(phi)
    dy_row = np.sin(phi)
    band = 64
    for r0 in range(0, H, band):
        e = el[r0:r0 + band, None]
        ce, se = np.cos(e), np.sin(e)
        dx = dx_row[None, :] * ce
        dy = dy_row[None, :] * ce
        dz = np.broadcast_to(se, dx.shape)
        ee = np.maximum(np.degrees(e), 0.0)              # elevation in degrees, clamped at the horizon
        # 1. elevation gradient
        t_low = np.exp(-ee / 5.0)[..., None]
        t_mid = smooth(8.0, 55.0, ee)[..., None]
        col = P['mid'] * (1 - t_mid) + P['zen'] * t_mid
        col = col * (1 - t_low) + P['low'] * t_low
        # 2. horizon band (brightest) and the sun-side glow
        cosang = np.clip(dx * sd[0] + dy * sd[1] + dz * sd[2], -1, 1)
        ang = np.degrees(np.arccos(cosang))
        az_d = np.degrees(np.arccos(np.clip(dx_row * math.cos(SUN_AZ) + dy_row * math.sin(SUN_AZ), -1, 1)))[None, :]
        hb = np.exp(-ee / 3.2)[..., None]
        side = (0.30 + 0.70 * np.exp(-(az_d / 70.0) ** 2))[..., None]
        col = col * (1 - hb * 0.85) + P['hor'] * side * hb * 0.85
        glow = (np.exp(-(az_d / P.get('glow_az', 38.0)) ** 2) * np.exp(-ee / P.get('glow_h', 9.0)))[..., None]
        col = col + P['glow'] * glow * 0.42
        col = col + P['glow'] * (np.exp(-(ang / 14.0) ** 2) * 0.30)[..., None]
        # 3. clouds
        if clouds:
            zc = np.maximum(dz, 0.012)
            fade = smooth(0.8, 7.0, ee)                   # no cloud detail in the haze band
            # deck: stratocumulus, stretched along the wind (x' axis rotated 25 deg)
            px, py = dx / zc, dy / zc
            ca, sa = math.cos(0.45), math.sin(0.45)
            qx, qy = px * ca + py * sa, -px * sa + py * ca
            warp = bilinear(f2, qx * 0.021 + 0.3, qy * 0.05 + 0.7) * 0.02
            ox, oy = P.get('coff', (0.0, 0.0))
            d = bilinear(f1, qx * 0.016 + warp + ox, qy * 0.044 + 0.37 + oy) * 0.75 + bilinear(f2, qx * 0.07, qy * 0.19) * 0.25
            big = bilinear(f1, qx * 0.004 + 0.11 + ox * 0.31, qy * 0.009 + 0.53 + oy * 0.27)   # where the deck is broken
            dens = smooth(0.85 - P['cover'], 0.85 - P['cover'] + P.get('edge', 1.2), d + big * 0.9) * fade
            dens = dens * smooth(90.0, 30.0, np.degrees(e) + 0 * dens + 10)  # thin toward the zenith
            thin = np.clip(dens * (1 - dens) * 4, 0, 1)
            sunside = np.exp(-(ang / 75.0) ** 2)
            lit = (0.35 + 0.65 * sunside) * (0.30 + 0.70 * thin) * np.exp(-ee / 40.0)
            ccol = P['core'][None, None, :] * (1 - lit[..., None]) + P['lit'][None, None, :] * lit[..., None]
            # a cloud near the horizon takes the haze colour
            ccol = ccol * (1 - t_low * 0.75) + col * t_low * 0.75
            a = (dens ** 0.8 * 0.90)[..., None]
            col = col * (1 - a) + ccol * a
            # high streaks, thin, always lit
            hx, hy = px * 0.35, py * 0.35
            s = bilinear(f2, hx * 0.010 + hy * 0.004 + 0.2, hy * 0.085 - hx * 0.03 + 0.1)
            sa_ = smooth(0.55, 1.9, s) * fade * 0.30 * (1 - a[..., 0])
            col = col * (1 - sa_[..., None]) + P['high'] * (0.5 + 0.5 * sunside[..., None]) * sa_[..., None]
        # 4. the sun (dusk/dawn: a small veiled disc in the haze; night: the moon, a clean pale disc)
        rad = 0.75 if kind != 'night' else 0.62
        disc = smooth(rad * 1.25, rad * 0.8, ang)
        if kind == 'night':
            col = col * (1 - disc[..., None]) + P['sun'] * disc[..., None] * 0.55
            col = col + P['sun'] * (np.exp(-ang / 2.5) * 0.02 + np.exp(-ang / 12.0) * 0.006)[..., None]
        else:
            col = col + P['sun'] * (disc * 0.55 + np.exp(-ang / 1.6) * 0.20)[..., None]
        # 5. below the horizon: a dim mirror of the low sky (the sea and ground planes cover it)
        below = (np.degrees(e) < 0)
        gcol = P['ground'][None, None, :] * (1 + 0 * col) + col * 0.10
        col = np.where(below[..., None] & np.ones_like(col, bool), gcol, col)
        out[r0:r0 + band] = col
    if kind == 'night':
        # a few faint stars high up, none near the horizon (kept sparse: empty sky stays empty)
        rng = np.random.default_rng(3)
        n = int(900 * (W / 2048) ** 2)
        sz = rng.uniform(0.25, 1.0, n)
        sv = np.arccos(rng.uniform(0, 0.93, n))          # polar angle from zenith
        se_ = (np.pi / 2 - sv)
        yy = np.clip(((se_ / np.pi + 0.5) * H).astype(int), 0, H - 1)
        xx = rng.integers(0, W, n)
        lum = out[yy, xx].mean(axis=1)
        k = (rng.uniform(0.0, 1.0, n) ** 6) * 0.9 * smooth(8, 40, np.degrees(se_)) * (lum < 0.05)
        out[yy, xx] += k[:, None] * np.array([0.9, 0.95, 1.0], np.float32)
    return out


def horizon_colours(sky, el_deg=1.2):
    """Haze colour per azimuth: the sky row just above the horizon, smoothed. Returns (W, 3)."""
    H, W, _ = sky.shape
    r = int((el_deg / 180.0 + 0.5) * H)
    row = sky[r:r + max(2, H // 256)].mean(axis=0)
    k = max(3, W // 48)
    ker = np.hanning(k * 2 + 1)
    ker /= ker.sum()
    pad = np.concatenate([row[-k:], row, row[:k]], axis=0)
    return np.stack([np.convolve(pad[:, c], ker, mode='valid') for c in range(3)], axis=1).astype(np.float32)


def save_exr(arr, path, half=True, codec='ZIP'):
    import bpy
    H, W, _ = arr.shape
    img = bpy.data.images.new('sky_tmp', W, H, alpha=False, float_buffer=True)
    rgba = np.ones((H, W, 4), np.float32)
    rgba[..., :3] = arr
    img.pixels.foreach_set(rgba.ravel())
    sc = bpy.context.scene
    st = sc.render.image_settings
    old = (st.file_format, st.color_mode, st.color_depth, st.exr_codec)
    try:
        st.media_type = 'IMAGE'
    except Exception:
        pass
    st.file_format = 'OPEN_EXR'
    st.color_mode = 'RGB'
    st.color_depth = '16' if half else '32'
    st.exr_codec = codec
    img.save_render(path, scene=sc)
    bpy.data.images.remove(img)
    try:
        st.file_format, st.color_mode, st.color_depth, st.exr_codec = old
    except Exception:
        pass


def tonemap_preview(arr, path, w=1024):
    """A plain filmic-ish preview (not AgX): x/(x+0.6) then gamma, for the README thumbnail."""
    from PIL import Image
    a = arr[::-1]
    a = a / (a + 0.55) * 1.22
    a = np.clip(a, 0, 1) ** (1 / 2.2)
    im = Image.fromarray((a * 255 + 0.5).astype(np.uint8))
    im.resize((w, w // 2), Image.LANCZOS).save(path, quality=90)


if __name__ == '__main__':
    kind = sys.argv[1] if len(sys.argv) > 1 else 'dusk'
    W = int(sys.argv[2]) if len(sys.argv) > 2 else 2048
    out = sys.argv[3] if len(sys.argv) > 3 else 'sky_%s.exr' % kind
    sky = make_sky(kind, W)
    if out.endswith('.npy'):
        np.save(out, sky.astype(np.float16))
    else:
        save_exr(sky, out)
    if len(sys.argv) > 4:
        tonemap_preview(sky, sys.argv[4])
    print('sky', kind, sky.shape, 'max', float(sky.max()), 'mean', float(sky.mean()))
