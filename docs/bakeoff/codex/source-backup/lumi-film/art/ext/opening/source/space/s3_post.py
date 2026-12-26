"""S3 KEEL: composes the frames. python3 s3_post.py PLATE_DIR FG_DIR OUT_DIR [--frames a,b] [--mp4 FILM_DIR]
Per frame: the planet plate re-projected for the camera's tilt (exact: the camera only turns), with the ground sliding
slowly aft under the ark (a depth-scaled warp: 1.6 degrees at the nadir over the shot, nothing at the limb);
the stars behind at 30 %; the rendered foreground (ark, rack, pods) over it; Blender's AgX; a little grain."""
import os, sys, math, json, subprocess
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, "../orbit"))
import bpy
from space_common import arg, agx_display
import orbit_post as OP
import s3_shot as S

PD, FD, OD = sys.argv[1:4]; os.makedirs(OD, exist_ok=True)
W, H = 960, 540
meta = json.load(open(os.path.join(PD, "bg.json")))
BG = np.load(os.path.join(PD, "BG.npy")).astype(np.float32)
Rp = np.array(meta["cam_rot"]); Hp, Wp = BG.shape[:2]; fp = 0.5 * Hp / math.tan(math.radians(meta["fov_v"]) / 2)
STARS = OP.star_plate({"cam_rot": meta["cam_rot"], "fov_v": meta["fov_v"], "w": Wp, "h": Hp}, 1.0)
PL = np.concatenate([BG, STARS], -1)                      # 7 channels, sampled together
Rk, hk = meta["R_km"], meta["alt_km"]
FLOOR = np.array([5, 5, 6], np.float32) / 255.0
DRIFT = math.radians(arg("--drift", 1.6))                 # at the nadir, over the whole shot

def sample(dirs):
	c = dirs @ Rp
	x = np.clip(c[:, 0] / -c[:, 2] * fp + Wp / 2 - 0.5, 0, Wp - 1.001); y = np.clip(Hp / 2 - c[:, 1] / -c[:, 2] * fp - 0.5, 0, Hp - 1.001)
	x0 = x.astype(np.int64); y0 = y.astype(np.int64); fx = (x - x0)[:, None].astype(np.float32); fy = (y - y0)[:, None].astype(np.float32)
	f = PL.reshape(-1, PL.shape[2]); i = y0 * Wp + x0
	return (f[i] * (1 - fx) + f[i + 1] * fx) * (1 - fy) + (f[i + Wp] * (1 - fx) + f[i + Wp + 1] * fx) * fy

def frame(f):
	t = f / S.FPS
	pos, R = S.camera(t)
	th = math.tan(math.radians(S.FOV / 2)); tw = th * W / H
	ys, xs = np.mgrid[0:H, 0:W].astype(np.float64)
	x = ((xs + 0.5) / W * 2 - 1) * tw; y = (1 - (ys + 0.5) / H * 2) * th
	d = x[..., None] * R[:, 0] + y[..., None] * R[:, 1] - R[:, 2]
	d = (d / np.linalg.norm(d, axis=-1, keepdims=True)).reshape(-1, 3)
	# the ground slides aft: the nearer the ground along this ray, the more it has moved since the plate's moment (t = 3 s)
	cs = d @ S.DOWN; sn2 = 1 - cs * cs
	disc = Rk * Rk - (Rk + hk) ** 2 * sn2
	dist = np.where((disc > 0) & (cs > 0), (Rk + hk) * cs - np.sqrt(np.maximum(disc, 0)), 1e9)
	delta = DRIFT * (t - 3.0) / S.DUR * (hk / dist)
	m = -S.FWD_H
	src = d - delta[:, None] * (m[None] - (d @ m)[:, None] * d)
	src /= np.linalg.norm(src, axis=1, keepdims=True)
	s = sample(src).reshape(H, W, 7)
	bg = s[..., :4]; st = sample(d).reshape(H, W, 7)[..., 4:]
	fg = np.load(os.path.join(FD, "fg%04d.npy" % f)).astype(np.float32)
	fa = np.clip(fg[..., 3:], 0, 1); ba = np.clip(bg[..., 3:], 0, 1)
	lin = np.maximum(fg[..., :3], 0) + (1 - fa) * np.maximum(bg[..., :3], 0)
	al = fa + (1 - fa) * ba
	dsp = agx_display(lin).astype(np.float32) / 255.0
	dsp = dsp + np.maximum(st * 0.30, FLOOR) * (1 - al)
	dsp = np.maximum(dsp, FLOOR * 0.8)
	rng = np.random.default_rng(f)
	dsp = dsp + rng.normal(0, 0.006, (H, W, 1)).astype(np.float32) + (rng.random((H, W, 3)).astype(np.float32) - 0.5) / 255.0
	return (np.clip(dsp, 0, 1) * 255 + 0.5).astype(np.uint8)

if "--frames" in sys.argv: frames = [int(x) for x in arg("--frames", "", str).split(",")]
else: frames = list(range(arg("--from", 0, int), arg("--to", S.NF - 1, int) + 1))
for f in frames:
	a8 = frame(f)
	Image.fromarray(a8).save(os.path.join(OD, "f%04d.png" % f))
	if f % 24 == 0 or len(frames) < 12:
		print("S3 frame %d mean %.3f crushed(0) %.2f%% clipped %.2f%%" % (f, a8.mean() / 255, 100 * (a8.max(2) == 0).mean(), 100 * (a8.min(2) >= 254).mean()), flush=True)
if "--mp4" in sys.argv:
	out = os.path.join(arg("--mp4", "", str), "s03_keel.mp4")
	subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "24", "-i", os.path.join(OD, "f%04d.png"), "-frames:v", str(S.NF), "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-threads", "1", "-movflags", "+faststart", out])
	Image.open(os.path.join(OD, "f%04d.png" % arg("--poster-frame", 92, int))).save(out.replace(".mp4", ".jpg"), quality=92)
	print("wrote", out)
