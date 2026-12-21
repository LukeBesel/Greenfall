"""Greenfall opening, loading art: a seamless 6 s loop of a harbour painting in which only the water moves.

    python3 harbour_loop.py PRESET BEAUTY.png FINAL.jpg OUT_PREFIX [--w 1280] [--secs 6]

BEAUTY.png is the harbour_scene.py render (its BEAUTY_depth.png gives the distance per pixel), FINAL.jpg
the finished painting (harbour_post.py). The sea is found from the camera of PRESET and the depth
(points that lie on the water plane); inside it the picture is resampled along two small travelling
swells laid out in world space, so the ripples keep their perspective. Whole numbers of cycles in the
loop make the last frame meet the first. Writes OUT_PREFIX.mp4, .gif (480 wide, 12 fps) and .ogv.
"""
import math, os, subprocess, sys, shutil
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))


def camera_points(cam, depth, W, H, sensor=36.0, depth_max=400.0):
    loc = np.array(cam["loc"], np.float64)
    fwd = np.array(cam["target"], np.float64) - loc
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, [0, 0, 1.0])
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)
    tx = sensor / 2 / cam.get("lens", 35)
    ty = tx * H / W
    xs = ((np.arange(W) + 0.5) / W * 2 - 1) * tx
    ys = (1 - (np.arange(H) + 0.5) / H * 2) * ty
    d = fwd[None, None, :] + right[None, None, :] * xs[None, :, None] + up[None, None, :] * ys[:, None, None]
    d /= np.linalg.norm(d, axis=2, keepdims=True)
    return loc[None, None, :] + d * (depth * depth_max)[..., None]


def sample(img, x, y):
    H, W, _ = img.shape
    x = np.clip(x, 0, W - 1.001)
    y = np.clip(y, 0, H - 1.001)
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]
    return (img[y0, x0] * (1 - fx) + img[y0, x0 + 1] * fx) * (1 - fy) + (img[y0 + 1, x0] * (1 - fx) + img[y0 + 1, x0 + 1] * fx) * fy


def main():
    a = sys.argv[1:]
    preset, beauty, final, prefix = a[:4]
    W = 1280
    secs = 6.0
    water_z = -1.35
    for i in range(4, len(a), 2):
        if a[i] == "--w":
            W = int(a[i + 1])
        elif a[i] == "--secs":
            secs = float(a[i + 1])
    sys.path.insert(0, HERE)
    import re
    src = open(os.path.join(HERE, "harbour_scene.py")).read()
    m = re.search(r'"%s": dict\(.*?cam=(dict\(.*?\))\)' % preset, src, re.S)
    cam = eval(m.group(1))
    Hh = W * 9 // 16
    dep = np.asarray(Image.open(beauty[:-4] + "_depth.png").resize((W, Hh), Image.BILINEAR)).astype(np.float64)
    dep /= 65535.0 if dep.max() > 255 else 255.0
    P = camera_points(cam, dep, W, Hh)
    dist = dep * 400.0
    water = (np.abs(P[..., 2] - water_z) < 0.20 + dist * 0.004) & (dep < 0.99)
    # soften the mask so the motion dies away at the shore, the pilings and the horizon
    mk = Image.fromarray((water * 255).astype(np.uint8))
    from PIL import ImageFilter
    mk = np.asarray(mk.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(3))).astype(np.float32) / 255.0
    img = np.asarray(Image.open(final).convert("RGB").resize((W, Hh), Image.LANCZOS)).astype(np.float32)
    yy, xx = np.mgrid[0:Hh, 0:W].astype(np.float32)
    amp = np.clip(70.0 / np.maximum(dist, 4.0), 0.25, 3.0) * (W / 1280.0) * mk
    fps = 24
    n = int(secs * fps)
    tmp = prefix + "_frames"
    os.makedirs(tmp, exist_ok=True)
    k1 = (0.30, 1.00, 2.6, 3)      # direction x, y, wavelength m, cycles per loop
    k2 = (1.00, -0.40, 0.95, 5)
    k3 = (-0.6, 0.8, 6.0, 2)
    for f in range(n):
        t = f / n
        ph = []
        for (kx, ky, lam, cyc) in (k1, k2, k3):
            nrm = math.hypot(kx, ky)
            ph.append(2 * np.pi * ((P[..., 0] * kx + P[..., 1] * ky) / nrm / lam + cyc * t))
        dy = amp * (0.55 * np.sin(ph[0]) + 0.30 * np.sin(ph[1]) + 0.35 * np.sin(ph[2]))
        dx = amp * (0.45 * np.cos(ph[0] + 1.3) + 0.25 * np.sin(ph[1] + 0.4))
        out = sample(img, xx + dx, yy + dy)
        out = out * (1 + (0.05 * np.sin(ph[1] + 2.0) * np.sin(ph[0]) * mk)[..., None])
        out = img * (1 - mk[..., None]) + out * mk[..., None]
        Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(tmp, "f%04d.png" % f), compress_level=1)
    ff = ["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(fps), "-i", os.path.join(tmp, "f%04d.png")]
    subprocess.check_call(ff + ["-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "23", "-movflags", "+faststart", prefix + ".mp4"])
    subprocess.check_call(ff + ["-vf", "fps=12,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=160[p];[b][p]paletteuse=dither=bayer:bayer_scale=4", prefix + ".gif"])
    try:
        subprocess.check_call(ff + ["-c:v", "libtheora", "-q:v", "7", "-an", prefix + ".ogv"])
    except Exception as e:
        print("no ogv:", e)
    shutil.rmtree(tmp)
    print("water pixels %.1f%%" % (100 * water.mean()))


if __name__ == "__main__":
    main()
