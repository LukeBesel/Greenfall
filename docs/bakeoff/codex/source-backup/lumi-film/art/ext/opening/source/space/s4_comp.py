"""S4 DESCENT: puts the layers together and writes the frames and the clip.
python3 s4_comp.py CLOUD_DIR POD_DIR OUT_DIR [--frames a,b | --from A --to B] [--mp4 OUT.mp4 --poster OUT.jpg --poster-frame N]

Linear light throughout: ground + cloud behind the pod, the pod pass (scene-linear, premultiplied), a soft bloom from
the hot shield only (no flare, no streaks), the cloud in front of the pod, one tone curve, a little grain, and the dip
to warm off-white over the last 0.4 s."""
import os, sys, math, subprocess
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s4_shot as S
from space_common import gblur
def arg(name, default, cast=float):
	return cast(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else default
CD, PD, OD = sys.argv[1:4]; os.makedirs(OD, exist_ok=True)
H, W = 540, 960

def gblur_(a, sigma):
	"""Gaussian blur by FFT (wraps at the edges: the source is padded first)."""
	p = int(sigma * 3)
	a = np.pad(a, ((p, p), (p, p), (0, 0)))
	fy = np.fft.fftfreq(a.shape[0])[:, None]; fx = np.fft.rfftfreq(a.shape[1])[None, :]
	g = np.exp(-2 * (math.pi * sigma) ** 2 * (fx * fx + fy * fy))[..., None]
	return np.fft.irfft2(np.fft.rfft2(a, axes=(0, 1)) * g, s=a.shape[:2], axes=(0, 1))[p:-p, p:-p].astype(np.float32)

def tonemap(x):
	x = np.maximum(x, 0) * 1.0
	y = x * (1 + x / 16.0) / (1 + x)                      # soft shoulder: nothing clips
	return y

def oetf(x):
	x = np.clip(x, 0, 1)
	return np.where(x <= 0.0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - 0.055)

yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
VIG = 1 - 0.10 * (((xx / W - 0.5) * 2) ** 2 + ((yy / H - 0.5) * 2) ** 2) ** 1.2
VIG = VIG[..., None]

# ---- the smoke trail: thin and grey, streaming back up the pod's path (-V); drawn here so it can be judged against the cloud
_r = np.random.default_rng(3)
NOISE = gblur(_r.random((256, 256, 1)).astype(np.float32), 3.0)[..., 0]
NOISE = (NOISE - NOISE.min()) / (NOISE.max() - NOISE.min())
def noise2(u, v):
	u, v = np.broadcast_arrays(np.asarray(u, np.float32), np.asarray(v, np.float32))
	x = (u % 1.0) * 255.999; y = (v % 1.0) * 255.999
	x0 = x.astype(np.int64); y0 = y.astype(np.int64); fx = x - x0; fy = y - y0
	x1 = (x0 + 1) % 256; y1 = (y0 + 1) % 256
	return (NOISE[y0, x0] * (1 - fx) + NOISE[y0, x1] * fx) * (1 - fy) + (NOISE[y1, x0] * (1 - fx) + NOISE[y1, x1] * fx) * fy

def trail(t):
	"""Returns (rgb premultiplied, alpha), scene-linear. The wake behind the pod: a thin grey plume along the path it
	has come down (-V), densest in its core, streaked along the flow, warm for its first metres. From this camera the
	path leaves the frame at the top left a few metres behind the pod, so the plume is cut where it would pass the lens."""
	pos, R = S.camera(t)
	fl = 0.5 * H / math.tan(math.radians(S.FOV / 2))
	def proj(sm):
		p = -S.V * sm - pos; c = p @ R
		return np.array([c[0] / -c[2] * fl + W / 2, H / 2 - c[1] / -c[2] * fl]), -c[2]
	S0 = 0.2                                              # starts inside the hull (the pod pass covers it)
	z0 = proj(0.0)[1]; dz = proj(1.0)[1] - z0
	S1 = min(40.0, (1.2 - z0) / dz) if dz < 0 else 40.0   # stop before the path passes the lens
	(a, za), (b, zb) = proj(S0), proj(S1)
	ab = b - a; L2 = float(ab @ ab)
	u = ((xx - a[0]) * ab[0] + (yy - a[1]) * ab[1]) / L2
	uc = np.clip(u, 0, 1)
	w0, w1 = 1 / za, 1 / zb
	sm = (S0 * w0 * (1 - uc) + S1 * w1 * uc) / (w0 * (1 - uc) + w1 * uc)
	z = 1 / (w0 * (1 - uc) + w1 * uc)
	d = ((xx - a[0]) * ab[1] - (yy - a[1]) * ab[0]) / math.sqrt(L2)          # signed px off the axis
	rad = (0.62 + 0.085 * np.clip(sm - S0, 0, 40)) * fl / z                # px: leaves the pod's shoulders and widens slowly
	q = d / rad
	n = 0.5 * noise2((sm - t * 55.0) / 6.0, q * 1.1 + 0.2) + 0.5 * noise2((sm - t * 90.0) / 2.2, q * 2.6 + 0.7)     # streaks along the flow, streaming back
	prof = np.exp(-(q / 0.62) ** 2)
	h = S.heat(t)
	al = prof * (0.35 + 0.65 * np.clip((n - 0.25) / 0.4, 0, 1)) * np.clip((sm - S0) / 0.5, 0, 1) * ((u > 0) & (u < 1))
	al = np.clip(al * arg("--trail", 0.8) * (0.25 + 0.75 * h), 0, 0.9)
	hotk = np.exp(-(sm - 0.9) / 1.1)[..., None] * h * prof[..., None]    # the first metres still glow
	col = np.array([0.17, 0.162, 0.158], np.float32) * (0.8 + 0.5 * n[..., None]) + np.array([0.75, 0.27, 0.07], np.float32) * np.clip(hotk, 0, 1)
	pm = gblur(np.concatenate([col * al[..., None], al[..., None]], 2).astype(np.float32), 1.6)       # smoke has no hard grain
	return pm[..., :3], pm[..., 3:]

def comp(f):
	t = f / S.FPS
	back = np.load(os.path.join(CD, "back%04d.npy" % f)).astype(np.float32)
	front = np.load(os.path.join(CD, "front%04d.npy" % f)).astype(np.float32)
	pod = np.load(os.path.join(PD, "pod%04d.npy" % f)).astype(np.float32)
	pa = np.clip(pod[..., 3:], 0, 1); prgb = np.maximum(pod[..., :3], 0) * arg("--podgain", 1.0)
	trgb, ta = trail(t)                                  # behind the pod
	img = back * (1 - ta) + trgb
	img = img * (1 - pa) + prgb
	hot = np.maximum(prgb - 1.3, 0) * np.clip((prgb[..., 0:1] - 1.8 * prgb[..., 2:3]) / (prgb[..., 0:1] + 1e-3), 0, 1)        # only the orange heat blooms
	hot = np.minimum(hot, 12.0)
	bloom = 0.55 * gblur(hot, 5) + 0.8 * gblur(hot, 16) + 0.45 * gblur(hot, 48)
	img = img + bloom * np.array([1.0, 0.68, 0.38], np.float32)
	img = front[..., :3] + (1 - np.clip(front[..., 3:], 0, 1)) * img
	d = oetf(tonemap(img * arg("--exposure", 1.0)))
	lum = d @ np.array([0.2126, 0.7152, 0.0722], np.float32)
	c = np.clip(lum, 0, 1); s_ = c * c * (3 - 2 * c)                   # an S curve on the luminance: deeper shade, the same whites
	lum2 = lum + 0.55 * (s_ - c) - 0.02
	d = d * (lum2 / np.maximum(lum, 1e-3))[..., None]
	shade = np.clip(1 - lum2 / 0.5, 0, 1)[..., None]                    # the shade leans cool, the light stays warm
	d = d * (1 + shade * np.array([-0.05, 0.0, 0.07], np.float32))
	d = d * VIG
	rng = np.random.default_rng(f)
	d = d + rng.normal(0, 0.011, (H, W, 1)).astype(np.float32)       # grain, luminance only
	k = S.smooth((t - (S.DUR - S.FADE)) / (S.FADE - 1.0 / S.FPS))     # dip to warm off-white; the last frame is the colour itself
	d = d * (1 - k) + np.array(S.FADE_COL, np.float32) * k
	d = np.clip(d, 0.012, 0.985)
	d = d + (rng.random((H, W, 3)).astype(np.float32) - 0.5) / 255.0
	return (np.clip(d, 0, 1) * 255 + 0.5).astype(np.uint8)

if "--frames" in sys.argv: frames = [int(x) for x in arg("--frames", "", str).split(",")]
else: frames = list(range(arg("--from", 0, int), arg("--to", S.NF - 1, int) + 1))
for f in frames:
	if "--trail-alpha" in sys.argv:                       # a look at the wake layer alone
		ta = trail(f / S.FPS)[1][..., 0]
		print("trail alpha max %.3f mean %.4f" % (ta.max(), ta.mean()))
		Image.fromarray((np.clip(ta * 2, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OD, "ta%04d.png" % f))
	a = comp(f)
	Image.fromarray(a).save(os.path.join(OD, "f%04d.png" % f))
	if f % 12 == 0 or len(frames) < 20:
		print("frame %d mean %.3f crushed %.2f%% clipped %.2f%%" % (f, a.mean() / 255, 100 * (a.max(2) <= 2).mean(), 100 * (a.min(2) >= 253).mean()), flush=True)
if "--mp4" in sys.argv:
	out = arg("--mp4", "", str)
	subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "24", "-i", os.path.join(OD, "f%04d.png"), "-frames:v", str(S.NF), "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-threads", "1", "-movflags", "+faststart", out])
	pf = arg("--poster-frame", 110, int)
	Image.open(os.path.join(OD, "f%04d.png" % pf)).save(arg("--poster", out.replace(".mp4", ".jpg"), str), quality=92)
	print("wrote", out)
