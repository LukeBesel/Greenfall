"""Round 3 space shots: composes a shot's frames. Per frame, at its own time (nothing is interpolated):
  the planet plate re-projected for this frame's camera, the ground sliding aft; stars behind;
  the Cycles foreground over it; the drawn effects (fx3.py) tested against the foreground's depth;
  a soft halation of what is truly hot; Blender's AgX; a little grain.
python3 comp3.py SHOT FG_DIR OUT_DIR [--plate DIR] [--frames a,b | --from A --to B --stride N] [--mp4 [--film DIR]] [--mp4-only] [--poster F]"""
import os, sys, math, json, subprocess, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../space")); sys.path.insert(0, os.path.join(HERE, "../orbit")); sys.path.insert(0, HERE)
os.environ.setdefault("GF_SCRATCH", "/tmp/gf3/space")
import numpy as np
from PIL import Image
import bpy
from space_common import arg, agx_display
import orbit_post as OP
import shots3, fx3

S = shots3.get(sys.argv[1]); FD, OD = sys.argv[2:4]; os.makedirs(OD, exist_ok=True)
W = arg("--w", 960, int); H = W * 9 // 16
FLOOR = np.array([5, 5, 6], np.float32) / 255.0
PD = arg("--plate", "", str)
PL = None
if S.plate and PD:
	meta = json.load(open(os.path.join(PD, "bg.json")))
	BG = np.load(os.path.join(PD, "BG.npy")).astype(np.float32)
	Rp = np.array(meta["cam_rot"]); Hp, Wp = BG.shape[:2]; fp = 0.5 * Hp / math.tan(math.radians(meta["fov_v"]) / 2)
	Rk, hk = meta["R_km"], meta["alt_km"]
	PL = BG

def sample(dirs):
	c = dirs @ Rp
	zc = np.minimum(c[:, 2], -1e-3)
	x = np.clip(c[:, 0] / -zc * fp + Wp / 2 - 0.5, 0, Wp - 1.001); y = np.clip(Hp / 2 - c[:, 1] / -zc * fp - 0.5, 0, Hp - 1.001)
	x0 = x.astype(np.int64); y0 = y.astype(np.int64); fx = (x - x0)[:, None].astype(np.float32); fy = (y - y0)[:, None].astype(np.float32)
	f = PL.reshape(-1, PL.shape[2]); i = y0 * Wp + x0
	return (f[i] * (1 - fx) + f[i + 1] * fx) * (1 - fy) + (f[i + Wp] * (1 - fx) + f[i + Wp + 1] * fx) * fy

def backdrop(t, pos, R, fov):
	if PL is None: return np.zeros((H, W, 4), np.float32)
	th = math.tan(math.radians(fov / 2)); tw = th * W / H
	ys, xs = np.mgrid[0:H, 0:W].astype(np.float64)
	x = ((xs + 0.5) / W * 2 - 1) * tw; y = (1 - (ys + 0.5) / H * 2) * th
	d = x[..., None] * R[:, 0] + y[..., None] * R[:, 1] - R[:, 2]
	d = (d / np.linalg.norm(d, axis=-1, keepdims=True)).reshape(-1, 3)
	# the ground slides aft under the ship: the nearer the ground along this ray, the more it has moved
	cs = d @ S.DOWN; sn2 = 1 - cs * cs
	disc = Rk * Rk - (Rk + hk) ** 2 * sn2
	dist = np.where((disc > 0) & (cs > 0), (Rk + hk) * cs - np.sqrt(np.maximum(disc, 0)), 1e9)
	delta = S.drift * (t - S.DUR / 2) * (hk / dist)
	m = np.array([0.0, -1.0, 0.0]); m = m - S.DOWN * (m @ S.DOWN); m /= np.linalg.norm(m)
	src = d - delta[:, None] * (m[None] - (d @ m)[:, None] * d)
	src /= np.linalg.norm(src, axis=1, keepdims=True)
	return sample(src).reshape(H, W, 4)

def frame(f):
	t = f / shots3.FPS
	pos, R = S.camera(t); fov = S.fov(t)
	bg = backdrop(t, pos, R, fov)
	fg = np.load(os.path.join(FD, "fg%04d.npy" % f)).astype(np.float32); z = np.load(os.path.join(FD, "z%04d.npy" % f)).astype(np.float32)
	fa = np.clip(fg[..., 3:], 0, 1); ba = np.clip(bg[..., 3:], 0, 1)
	pg = getattr(S, "plate_gain", 1.0); pg = pg(t) if callable(pg) else pg
	if hasattr(S, "grade_bg"): bg = np.concatenate([S.grade_bg(np.maximum(bg[..., :3], 0), t), bg[..., 3:]], -1)
	lin = np.maximum(fg[..., :3], 0) + (1 - fa) * np.maximum(bg[..., :3], 0) * pg
	cov = (fa + (1 - fa) * ba)[..., 0].copy()
	lin = np.ascontiguousarray(lin, np.float32)
	if hasattr(S, "pre"): lin = S.pre(lin, cov, z, t, pos, R, fov)
	C = fx3.Canvas(lin, cov, z, pos, R, fov, sun=S.SUN)
	S.fx(C, t)
	C.flush(); fx3.draw_late(C)
	lin = fx3.bloom(C.lin) * S.expo
	if hasattr(S, "post_lin"): lin = S.post_lin(lin, t)
	dsp = agx_display(lin).astype(np.float32) / 255.0
	st = OP.star_plate({"cam_rot": R.tolist(), "fov_v": fov, "w": W, "h": H}, 1.0)
	dsp = dsp + np.maximum(st * S.stars, FLOOR) * (1 - np.clip(C.cov, 0, 1))[..., None]
	dsp = np.maximum(dsp, FLOOR * 0.8)
	if hasattr(S, "post"): dsp = S.post(dsp, t)
	rng = np.random.default_rng(f)
	dsp = dsp + rng.normal(0, 0.006, (H, W, 1)).astype(np.float32) + (rng.random((H, W, 3)).astype(np.float32) - 0.5) / 255.0
	return (np.clip(dsp, 0, 1) * 255 + 0.5).astype(np.uint8)

if "--frames" in sys.argv: frames = [int(x) for x in arg("--frames", "", str).split(",")]
else: frames = list(range(arg("--from", 0, int), arg("--to", S.NF - 1, int) + 1, arg("--stride", 1, int)))
if "--mp4-only" in sys.argv: frames = []
for f in frames:
	t0 = time.time()
	a8 = frame(f)
	Image.fromarray(a8).save(os.path.join(OD, "f%04d.png" % f))
	if f % 12 == 0 or len(frames) < 12:
		g = a8.max(2); g2 = a8.min(2)
		print("%s frame %d mean %.3f crushed(<=2) %.2f%% clipped %.2f%%  %.1f s" % (S.id, f, a8.mean() / 255, 100 * (g <= 2).mean(), 100 * (g2 >= 254).mean(), time.time() - t0), flush=True)
if "--mp4" in sys.argv or "--mp4-only" in sys.argv:
	film = arg("--film", os.path.join(HERE, "../../film3"), str); os.makedirs(film, exist_ok=True)
	out = os.path.join(film, S.id + ".mp4")
	subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "24", "-i", os.path.join(OD, "f%04d.png"), "-frames:v", str(S.NF), "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-threads", "1", "-movflags", "+faststart", out])
	Image.open(os.path.join(OD, "f%04d.png" % arg("--poster", getattr(S, "poster", S.NF // 2), int))).save(out.replace(".mp4", ".jpg"), quality=92)
	print("wrote", out)
