"""S2 LIMB (8.0 s, 192 frames) and S1 BLACK (4.0 s, 96 frames) from the plates of s2_limb.py.
python3 s2_post.py PLATES_DIR OUT_DIR [--frames a,b | --from A --to B] [--s1 S1_OUT_DIR] [--mp4 FILM_DIR]

Per frame (nothing is interpolated between frames; every frame is composed from the layers at its own time):
  light    the sun climbs 0.64 degrees and breaks through the haze at 2.5 s (film 6.5 s); the lamp layer and the
           forward-scatter lobe follow it (linear light, summed before the view transform)
  push     the planet layer is re-sampled 2.36 % larger about the planet's centre (the 3 % push; the stars are at
           infinity and stay put, the ark rides with the camera)
  ark      drifts left across the lit crescent
  title    the wordmark, in from 2.0 s over 1.5 s, out from 6.5 s over 1.0 s; it does not move or glow
S1 is this shot's own star field coming up to 30 % from 2.5 s, so the cut into S2 is invisible."""
import os, sys, math, json, subprocess
import numpy as np
from PIL import Image, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, "../orbit"))
import bpy
from space_common import arg, smooth, smoother, ease_out, agx_display, gblur, OPENING
import orbit_post as OP

PD, OD = sys.argv[1], sys.argv[2]; os.makedirs(OD, exist_ok=True)
W, H, FPS, NF, DUR = 960, 540, 24, 192, 8.0
meta = json.load(open(os.path.join(PD, "plates.json")))
A, B, C, ARK = [np.load(os.path.join(PD, n + ".npy")).astype(np.float32) for n in ("A", "B", "C", "ARK")]
Hp, Wp = A.shape[:2]; S_ = Wp / W
Rm = np.array(meta["cam_rot"]); a_deg = meta["a"]
M0 = 1.03                                               # the plates cover exactly the frame, so the shot sits 3 % inside them: that margin is what the push uses
f_out = 0.5 * H / math.tan(math.radians(meta["fov_v"]) / 2) * M0
FOV_OUT = 2 * math.degrees(math.atan(math.tan(math.radians(meta["fov_v"]) / 2) / M0))

def cone(theta_deg, phi_deg):
	t = math.radians(theta_deg); p = math.radians(phi_deg)
	return np.array([math.sin(t) * math.sin(p), math.cos(t), math.sin(t) * math.cos(p)])
def project(d):
	"""World direction -> output pixel (x, y)."""
	c = d @ Rm
	return np.array([c[0] / -c[2] * f_out + W / 2, H / 2 - c[1] / -c[2] * f_out])

PC = project(np.array([0.0, 1.0, 0.0]))                  # the planet's centre (under the frame)
stars = OP.star_plate({"cam_rot": meta["cam_rot"], "fov_v": FOV_OUT, "w": W, "h": H}, 1.0)
FLOOR = np.array([5, 5, 6], np.float32) / 255.0

def rise(t): return -0.14 + 0.64 * (1 - (1 - t / DUR) ** 1.4)
def zoom(t): return (1 + 0.0236 * ease_out(t / DUR)) / 1.0236      # relative to the end of the push (the plates' own scale)
def ark_az(t):
	u = t / DUR; return 24.5 - 2.4 * (0.3 * u + 0.7 * smooth(u))

def resample(a, z, shift=(0.0, 0.0)):
	"""Plate (Hp,Wp,C) -> (H,W,C): scaled by z about the planet's centre, then moved by shift (output pixels)."""
	out = []
	k = S_ / (M0 * z)
	cx = Wp / 2 + (PC[0] * (1 - 1 / z) - shift[0] / z - W / 2) * S_ / M0 + (k - 1) * 0.5
	cy = Hp / 2 + (PC[1] * (1 - 1 / z) - shift[1] / z - H / 2) * S_ / M0 + (k - 1) * 0.5
	for c in range(a.shape[2]):
		out.append(np.asarray(Image.fromarray(a[..., c], 'F').transform((W, H), Image.AFFINE, (k, 0, cx, 0, k, cy), Image.BICUBIC), np.float32))
	return np.stack(out, -1)

wm = Image.open(os.path.join(OPENING, "title/greenfall_wordmark.png")).convert("RGBA")
ww = int(round(W * 0.38 / 0.91)); wm = wm.resize((ww, int(round(wm.size[1] * ww / wm.size[0]))), Image.LANCZOS)
WM = np.asarray(wm, np.float32) / 255.0
WX, WY = (W - wm.size[0]) // 2, int(H * 0.30 - wm.size[1] / 2)
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
ARK0 = project(cone(meta["ark_el"], meta["ark_az"]))

def frame(f):
	t = f / FPS
	up = smoother((rise(t) + 0.16) / 0.5)                 # 0 at first light .. 1 with the disc clear of the haze
	L = (0.22 + 0.78 * up) * A + B + up * C
	L[..., 3] = A[..., 3]
	z = zoom(t)
	P = resample(L, z)
	P[..., 3] = np.clip(P[..., 3], 0, 1); P[..., :3] = np.maximum(P[..., :3], 0)
	# the ark rides with the camera: no zoom, only its own drift
	sh = project(cone(meta["ark_el"], ark_az(t))) - ARK0
	K = resample(ARK, 1.0, sh); ka = np.clip(K[..., 3:], 0, 1)
	krgb = np.maximum(K[..., :3], 0); lum = krgb.max(-1, keepdims=True)
	krgb = krgb * np.where(lum > 0.5, 1.0, 0.45 + 0.55 * up)             # the hull is dimmer before sunrise; its lamps are not
	rgb = krgb + (1 - ka) * P[..., :3]; al = ka + (1 - ka) * P[..., 3:]
	# the sun: a small hard disc behind the planet and its haze (the haze's own opacity dims it as it climbs out)
	sp = PC + (project(cone(a_deg + rise(t), meta["sun_az"])) - PC) * z
	rpx = 0.105 * math.pi / 180 * f_out * z
	disc = np.clip(rpx - np.hypot(xx - sp[0], yy - sp[1]) + 0.5, 0, 1)[..., None]
	vis = disc * (1 - al)
	lin = rgb * 1.2 + vis * np.array([60.0, 52.0, 42.0], np.float32)
	d = agx_display(lin).astype(np.float32) / 255.0
	# halation round the disc: a small soft glow, no streaks, no ghosts
	seen = float(vis.sum()) / (math.pi * rpx * rpx)       # how much of the disc is out
	if seen > 0.002:
		v = vis[..., 0]; g = 0.0
		for rad, wgt in ((3.0, 0.50), (11.0, 0.22), (35.0, 0.075)):
			b = gblur(v, rad)
			g = g + wgt * b / max(float(b.max()), 1e-6)
		hal = (g * 1.15 * min(1.0, seen * 1.6) ** 0.7)[..., None] * np.array([1.0, 0.86, 0.68], np.float32)
		d = 1 - (1 - np.clip(d, 0, 1)) * (1 - np.clip(hal, 0, 1))
	kin = smooth(t / 1.4)                                  # up from S1: its stars are already there at 30 %
	d = d * kin + np.maximum(stars, FLOOR) * (1 - al * kin) * (0.30 + 0.70 * kin)
	d = np.maximum(d, FLOOR * 0.8)
	ta = smooth((t - 2.0) / 1.5) * (1 - smooth((t - 6.5) / 1.0))
	if ta > 0:
		m = WM[..., 3:] * ta
		d[WY:WY + WM.shape[0], WX:WX + WM.shape[1]] = d[WY:WY + WM.shape[0], WX:WX + WM.shape[1]] * (1 - m) + WM[..., :3] * m
	rng = np.random.default_rng(f)
	d = d + rng.normal(0, 0.004, (H, W, 1)).astype(np.float32) + (rng.random((H, W, 3)).astype(np.float32) - 0.5) / 255.0
	return (np.clip(d, 0, 1) * 255 + 0.5).astype(np.uint8)

def encode(src, n, out, poster_frame):
	subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "24", "-i", os.path.join(src, "f%04d.png"), "-frames:v", str(n), "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-threads", "1", "-movflags", "+faststart", out])
	Image.open(os.path.join(src, "f%04d.png" % poster_frame)).save(out.replace(".mp4", ".jpg"), quality=92)
	print("wrote", out)

if "--frames" in sys.argv: frames = [int(x) for x in arg("--frames", "", str).split(",")]
else: frames = list(range(arg("--from", 0, int), arg("--to", NF - 1, int) + 1))
if "--s1-only" in sys.argv: frames = []
for f in frames:
	a8 = frame(f)
	Image.fromarray(a8).save(os.path.join(OD, "f%04d.png" % f))
	if f % 24 == 0 or len(frames) < 12:
		print("S2 frame %d mean %.3f crushed(0) %.2f%% clipped %.2f%%" % (f, a8.mean() / 255, 100 * (a8.max(2) == 0).mean(), 100 * (a8.min(2) >= 254).mean()), flush=True)
if "--s1" in sys.argv:                                     # S1 BLACK: 4.0 s; black, then this star field up to 30 % from 2.5 s
	S1 = arg("--s1", "", str); os.makedirs(S1, exist_ok=True)
	for f in range(96):
		t = f / FPS; k = 0.30 * smooth((t - 2.5) / 1.5)
		rng = np.random.default_rng(5000 + f)
		d = np.maximum(np.maximum(stars, FLOOR) * k, FLOOR * (0.5 + k))          # black is never 0; ends exactly on S2's first frame
		d = d + (rng.random((H, W, 3)).astype(np.float32) - 0.5) / 255.0
		Image.fromarray((np.clip(d, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(S1, "f%04d.png" % f))
if "--mp4" in sys.argv:
	film = arg("--mp4", "", str)
	if "--s1-only" not in sys.argv: encode(OD, NF, os.path.join(film, "s02_limb.mp4"), 96)
	if "--s1" in sys.argv: encode(arg("--s1", "", str), 96, os.path.join(film, "s01_black.mp4"), 95)
