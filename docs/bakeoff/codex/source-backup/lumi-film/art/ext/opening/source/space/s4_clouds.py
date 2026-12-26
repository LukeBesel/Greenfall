"""S4 DESCENT: the cloud and the ground, rendered by a small numpy volume ray-marcher (Cycles' procedural volumes took
3 min a frame at quarter size on one thread, so the cloud is marched here instead: about 10 s a frame).

python3 s4_clouds.py OUTDIR [--frames a,b,c | --from A --to B] [--cw 480] [--light-table]

The cloud is real 3D: two voxel grids in the air frame (the upper deck the pod falls through, 12 m voxels, tiled in
x and y; the broken cumulus under it, 40 m voxels), density from periodic fbm, lit once (the cloud does not move in its
own frame): the sun's transmittance marched through the grid, a cool sky term from above, a warm bounce from below.
Per frame the camera's rays are marched front to back through both grids and end on the painted coast (s4_ground.py).
Near the camera the march is repeated over the open shutter (1/48 s), so the near wisps streak past.
Writes per frame: back.npy (ground + cloud behind the pod, linear RGB) and front.npy (cloud in front of the pod, RGBA).
"""
import os, sys, math, json, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s4_shot as S

def arg(name, default, cast=float):
	return cast(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else default
OUTDIR = sys.argv[1]; os.makedirs(OUTDIR, exist_ok=True)
SCR = os.environ.get("GF_SCRATCH", "/tmp/gf2/space")
CW = arg("--cw", 480, int); CH = CW * 9 // 16
W, H = 960, 540
F32 = np.float32

def sst(a, b, x):
	t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ------------------------------------------------------------------ grids
def fbm3(shape, vox, feature, seed, beta=2.1, zstretch=1.0):
	"""Periodic 3D fractal noise by FFT, mapped to a uniform 0..1 by rank. feature: the dominant size in metres."""
	nz, ny, nx = shape
	rng = np.random.default_rng(seed)
	kz = np.fft.fftfreq(nz, vox[2])[:, None, None] * zstretch; ky = np.fft.fftfreq(ny, vox[1])[None, :, None]; kx = np.fft.rfftfreq(nx, vox[0])[None, None, :]
	k = np.sqrt(kx * kx + ky * ky + kz * kz)
	amp = 1.0 / np.maximum(k, 1.0 / feature) ** beta
	amp[0, 0, 0] = 0
	spec = (rng.standard_normal(k.shape) + 1j * rng.standard_normal(k.shape)) * amp
	f = np.fft.irfftn(spec, s=shape, axes=(0, 1, 2)).astype(F32)
	order = np.argsort(f.ravel())
	out = np.empty(f.size, F32); out[order] = np.linspace(0, 1, f.size, dtype=F32)
	return out.reshape(shape)

SUN_COL = np.array([2.3, 1.62, 0.98], F32)               # low gold sun
SKY_COL = np.array([0.33, 0.36, 0.42], F32)              # cool fill from the sky above (kept near neutral: with the heat's orange a bluer fill reads mauve)
DEEP_COL = np.array([0.17, 0.155, 0.14], F32)             # light that has scattered many times: the warm grey inside a cloud
BNC_COL = np.array([0.20, 0.165, 0.13], F32)             # warm bounce from the land below

def light(D, vox, sigma, sun_steps=44, sun_dl=None, sun_gain=1.0):
	"""Returns rgb(z,y,x,3) and tau_sun. D(z,y,x) in 0..1, periodic in x and y."""
	nz, ny, nx = D.shape
	dl = sun_dl or vox[0] * 1.5
	tau = np.zeros_like(D)
	for k in range(1, sun_steps + 1):
		d = S.SUN * dl * (k - 0.5)
		dx, dy, dz = int(round(d[0] / vox[0])), int(round(d[1] / vox[1])), int(round(d[2] / vox[2]))
		if dz >= nz: break
		sh = np.roll(D, (-dy, -dx), axis=(1, 2))
		tau[:nz - dz] += sh[dz:] if dz > 0 else sh
	tau *= sigma * dl
	up = np.cumsum(D[::-1], axis=0)[::-1] * (sigma * vox[2])
	dn = np.cumsum(D, axis=0) * (sigma * vox[2])
	ms = 0.72 * np.exp(-tau) + 0.28 * np.exp(-0.22 * tau)            # single + a cheap multiple-scattering tail
	rgb = ms[..., None] * SUN_COL * sun_gain + np.exp(-0.45 * up)[..., None] * SKY_COL + np.exp(-0.5 * dn)[..., None] * BNC_COL + np.exp(-0.035 * np.minimum(tau, up * 3))[..., None] * DEEP_COL
	return rgb.astype(F32), tau

class Grid:
	def __init__(self, D, rgb, tau, origin, vox, sigma):
		nz, ny, nx = D.shape
		self.n = (nx, ny, nz); self.o = np.array(origin, F32); self.v = np.array(vox, F32); self.sigma = sigma
		G = np.zeros((nz + 2, ny, nx, 4), F32)             # a zero layer under and over: clamp in z, wrap in x and y
		G[1:-1, ..., :3] = rgb; G[1:-1, ..., 3] = D
		self.G = G.reshape(-1, 4); self.tau = tau
		self.z0 = origin[2]; self.z1 = origin[2] + nz * vox[2]
	def sample(self, p):
		"""p (N,3) air frame -> (N,4) rgb + density, trilinear."""
		nx, ny, nz = self.n
		f = (p - self.o) / self.v - 0.5
		i = np.floor(f); w = (f - i).astype(F32); i = i.astype(np.int64)
		x0 = i[:, 0] % nx; x1 = (x0 + 1) % nx; y0 = i[:, 1] % ny; y1 = (y0 + 1) % ny
		z0 = np.clip(i[:, 2] + 1, 0, nz + 1); z1 = np.clip(i[:, 2] + 2, 0, nz + 1)
		wx, wy, wz = w[:, 0:1], w[:, 1:2], w[:, 2:3]
		G = self.G; sx = 1; sy = nx; sz = nx * ny
		def g(z, y, x): return np.take(G, z * sz + y * sy + x, axis=0)
		c00 = g(z0, y0, x0) * (1 - wx) + g(z0, y0, x1) * wx
		c01 = g(z0, y1, x0) * (1 - wx) + g(z0, y1, x1) * wx
		c10 = g(z1, y0, x0) * (1 - wx) + g(z1, y0, x1) * wx
		c11 = g(z1, y1, x0) * (1 - wx) + g(z1, y1, x1) * wx
		return (c00 * (1 - wy) + c01 * wy) * (1 - wz) + (c10 * (1 - wy) + c11 * wy) * wz

class Tile:
	"""A small periodic 3D noise (1.5 m voxels, 96 m across): the fine wisps inside cloud near the camera. With the open
	shutter they smear along the fall, which is what makes the cloud stream."""
	def __init__(self):
		self.n = 64; self.v = 1.5
		self.T = fbm3((64, 64, 64), (1.5, 1.5, 1.5), 16.0, 77, 1.7).reshape(-1)
	def sample(self, p):
		n = self.n
		f = p / self.v
		i = np.floor(f); w = (f - i).astype(F32); i = i.astype(np.int64)
		x0 = i[:, 0] % n; x1 = (x0 + 1) % n; y0 = i[:, 1] % n; y1 = (y0 + 1) % n; z0 = i[:, 2] % n; z1 = (z0 + 1) % n
		wx, wy, wz = w[:, 0], w[:, 1], w[:, 2]; T = self.T
		def g(z, y, x): return np.take(T, (z * n + y) * n + x)
		c0 = (g(z0, y0, x0) * (1 - wx) + g(z0, y0, x1) * wx) * (1 - wy) + (g(z0, y1, x0) * (1 - wx) + g(z0, y1, x1) * wx) * wy
		c1 = (g(z1, y0, x0) * (1 - wx) + g(z1, y0, x1) * wx) * (1 - wy) + (g(z1, y1, x0) * (1 - wx) + g(z1, y1, x1) * wx) * wy
		return (c0 * (1 - wz) + c1 * wz)[:, None]

def pod_path(z_air):
	"""The pod's x in the air frame when it is at height z_air (z_air < 0)."""
	return -z_air / math.tan(S.A)

def build_deck():
	vox = (12.0, 12.0, 12.0); nx, ny = 256, 256
	z1 = -S.DECK_TOP; z0 = -S.DECK_BASE
	nd = int(round((z1 - z0) / vox[2])); vox = (12.0, 12.0, (z1 - z0) / nd)
	NS = 36                                                 # layers under the base in the main block (more scud is added under it below)
	NX = 70                                                 # extra layers of thin scud under that: the pod is among it until the end
	nz = nd + NS; z0 -= NS * vox[2]
	shape = (nz, ny, nx)
	big = fbm3(shape, vox, 620.0, 3, 2.2, zstretch=0.65)
	det = fbm3(shape, vox, 150.0, 5, 1.9)
	zr = ((np.arange(nz) + 0.5 - NS) / nd).astype(F32)[:, None, None]    # 0 base .. 1 top (under 0: the scud)
	f = big + 0.16 * (det - 0.5)
	thr = 0.36 + 0.30 * np.maximum(zr, 0) ** 1.8                                           # less cloud higher up: towers with gaps between
	D = sst(-0.025, 0.07, f - thr)
	D *= sst(0.0, 0.07, zr + 0.10 * (det - 0.5))                            # a ragged, flat-ish base
	D *= sst(1.0, 0.93, zr)
	# art direction along the pod's path (the grid tiles, so this repeats every 3 km, which is never in one view):
	zc = (z0 + (np.arange(nz) + 0.5) * vox[2]).astype(F32)[:, None, None]
	xc = ((np.arange(nx) + 0.5) * vox[0]).astype(F32)[None, None, :]; yc = ((np.arange(ny) + 0.5) * vox[1]).astype(F32)[None, :, None]
	px = pod_path(zc) % (nx * vox[0])
	dx = np.abs(xc - px); dx = np.minimum(dx, nx * vox[0] - dx); dy = np.minimum(yc, ny * vox[1] - yc)
	# the view line runs from the pod toward +y and down, so the clearing reaches ahead (+y) of the path
	yy_ = np.where(yc > ny * vox[1] / 2, yc - ny * vox[1], yc)
	rr = np.sqrt(dx ** 2 + (np.maximum(np.abs(yy_ - 260.0) - 320.0, 0)) ** 2)
	# 1. the deck opens under the pod from about 3.3 s: a widening shaft down to the base (the pod is out at 3.45 s)
	# 1. the deck opens under the pod at 3.3 to 3.45 s (the music comes in at 3.5 s): the last 200 m above the base
	#    are kept solid round the path, so nothing of the ground shows early, then a shaft that widens fast
	z_open = -S.fallen(3.40) * math.sin(S.A)
	plug = sst(620.0, 420.0, rr) * sst(z_open + 300.0, z_open + 200.0, zc) * (zc > z_open + 30.0)
	D = np.maximum(D, 0.8 * plug * (0.8 + 0.4 * det))
	rad = 20.0 + 520.0 * sst(z_open + 30.0, z_open - 30.0, zc) ** 0.9
	D *= 1 - sst(rad, rad * 0.55, rr) * (zc < z_open + 40)
	# 2. a tower where the pod meets the deck (about 0.8 s), so the entry is into real cloud
	z_in = -S.fallen(1.3) * math.sin(S.A)
	bump = np.exp(-(dx ** 2 + yy_ ** 2) / 170.0 ** 2 - ((zc - z_in) / 130.0) ** 2)
	D = np.maximum(D, sst(0.45, 0.8, bump + 0.35 * (det - 0.5)))
	# 3. a canyon inside the deck (about 1.6 to 2.1 s): the pod drops through a cleft with cloud walls streaming up past it
	z_c = -S.fallen(1.85) * math.sin(S.A)
	cleft = np.sqrt((dx / 150.0) ** 2 + ((yy_ - 180.0) / 420.0) ** 2 + ((zc - z_c) / 85.0) ** 2) + 0.5 * (det - 0.5)
	D *= sst(0.75, 1.15, cleft)
	# 4. a slot from the cleft up toward the sun, so gold light falls on the cleft's far wall
	cx = pod_path(z_c); Lx = nx * vox[0]
	wx = (xc - cx + Lx / 2) % Lx - Lx / 2; wy = yy_ - 180.0; wz = zc - z_c
	lam = np.clip(wx * S.SUN[0] + wy * S.SUN[1] + wz * S.SUN[2], 0, 1500.0)
	dist = np.sqrt((wx - lam * S.SUN[0]) ** 2 + (wy - lam * S.SUN[1]) ** 2 + (wz - lam * S.SUN[2]) ** 2)
	rs = 70.0 + 0.07 * lam
	D *= sst(rs * 0.7, rs * 1.3, dist + 70.0 * (det - 0.5))
	mid = fbm3(shape, vox, 90.0, 9, 1.8)
	# 5. scud: torn fragments hanging under the base, thin, so the coast shows through them as they stream past
	sc_ = fbm3(shape, vox, 260.0, 31, 2.0)
	zbot = z0 - NX * vox[2]
	def scud_of(sc, dt, zc_):
		depth = np.clip((-S.DECK_BASE - zc_) / (-S.DECK_BASE - zbot), 0, 1)   # 0 at the base .. 1 at the bottom of the scud
		thr_s = 0.988 + 0.006 * depth ** 0.5        # a long slant path meets even 1 % of cloud nearly always: the scud must be a few wisps
		sd = sst(thr_s, thr_s + 0.008, sc + 0.03 * (dt - 0.5)) * sst(zbot, zbot + 120.0, zc_) * (zc_ < -S.DECK_BASE + 15.0) * (0.5 - 0.15 * depth)
		# the line of sight from the pod to the bay stays open: the scud passes beside it, not over the town
		zcam = zc_ + np.clip(yy_, 0, None) / 1.2
		dxw = (xc - pod_path(zcam) % Lx + Lx / 2) % Lx - Lx / 2
		sd = sd * np.where((yy_ > -60) & (yy_ < 1400), sst(110.0, 320.0, np.abs(dxw - 60.0)), 1.0)
		# only near the pod's path: far off, scud reads as dots; near, it is the wisps that give the speed
		pxz = pod_path(zc_) % Lx
		ddx = np.abs(xc - pxz); ddx = np.minimum(ddx, Lx - ddx)
		return sd * sst(700.0, 330.0, np.sqrt(ddx ** 2 + yy_ ** 2))
	D = np.maximum(D, scud_of(sc_, det, zc))
	D *= 0.30 + 0.70 * sst(0.2, 0.8, mid)                                   # the inside is not even fog: thick and thin
	# the extra block under it (its own noise, so the main block is the same field whatever NX is)
	shx = (NX, ny, nx)
	zcx = (zbot + (np.arange(NX) + 0.5) * vox[2]).astype(F32)[:, None, None]
	DX = scud_of(fbm3(shx, vox, 260.0, 41, 2.0), fbm3(shx, vox, 150.0, 43, 1.9), zcx)
	D = np.concatenate([DX, D], axis=0); z0 = zbot
	D = D.astype(F32)
	sigma = 1 / 26.0
	rgb, tau = light(D, vox, sigma)
	return Grid(D, rgb, tau, (0.0, 0.0, z0), vox, sigma)

def build_puffs(bay):
	"""Broken cumulus between the deck and the ground, flat bases at one height. bay: the town's place in the air frame."""
	vox = (60.0, 60.0, 36.0); nx, ny, nz = 256, 384, 40
	z0 = -6400.0
	shape = (nz, ny, nx)
	big = fbm3(shape, vox, 3600.0, 21, 2.4, zstretch=0.3)
	det = fbm3(shape, vox, 700.0, 23, 2.0)
	zr = ((np.arange(nz) + 0.5) / nz).astype(F32)[:, None, None]
	f = big + 0.20 * (det - 0.5)
	thr = 0.86 + 0.18 * zr ** 1.3
	D = sst(-0.02, 0.10, f - thr) * sst(0.0, 0.06, zr)
	D *= sst(0.50, 0.72, fbm3((1, ny, nx), vox, 9000.0, 27, 2.6))          # in a few loose groups, wide clear air between
	# keep the line of sight to the town open: a clear corridor from the pod's path (t 3.5..6 s) to the bay
	zc = (z0 + (np.arange(nz) + 0.5) * vox[2]).astype(F32)[:, None, None]
	xc = ((np.arange(nx) + 0.5) * vox[0]).astype(F32)[None, None, :]; yc = ((np.arange(ny) + 0.5) * vox[1]).astype(F32)[None, :, None]
	p0 = S.V * S.fallen(4.8); u = (zc - p0[2]) / (bay[2] - p0[2])            # 0 at the pod, 1 at the ground
	lx = p0[0] + (bay[0] - p0[0]) * u; ly = p0[1] + (bay[1] - p0[1]) * u
	Lx = nx * vox[0]; Ly = ny * vox[1]
	ddx = (xc - lx + Lx / 2) % Lx - Lx / 2; ddy = (yc - ly + Ly / 2) % Ly - Ly / 2
	rr = np.sqrt(ddx ** 2 + ddy ** 2)
	D *= sst(2200.0, 4800.0, rr + 900.0 * (det - 0.5))
	D = D.astype(F32)
	sigma = 1 / 55.0
	rgb, tau = light(D, vox, sigma, sun_steps=40, sun_dl=90.0, sun_gain=0.42)      # under the deck most of the low cloud is in its shade
	return Grid(D, rgb, tau, (0.0, 0.0, z0), vox, sigma)

# ------------------------------------------------------------------ ground
MAP_M = arg("--mapkm", 38.0) * 1000.0
def load_ground():
	im = Image.open(os.path.join(SCR, "ground.png")).convert("RGB"); sea = Image.open(os.path.join(SCR, "ground_sea.png")).convert("L")
	mips = []
	for k in range(5):
		a = np.asarray(im, F32) / 255.0
		a = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4).astype(F32)
		mips.append(np.concatenate([a, np.asarray(sea, F32)[..., None] / 255.0], -1))
		im = im.resize((im.width // 2, im.height // 2), Image.BOX); sea = sea.resize(im.size, Image.BOX)
	return mips
def bilinear(a, u, v):
	h, w = a.shape[:2]
	x = np.clip(u * w - 0.5, 0, w - 1.001); y = np.clip(v * h - 0.5, 0, h - 1.001)
	x0 = x.astype(np.int64); y0 = y.astype(np.int64); fx = (x - x0)[:, None].astype(F32); fy = (y - y0)[:, None].astype(F32)
	f = a.reshape(-1, a.shape[2])
	i = y0 * w + x0
	return (f[i] * (1 - fx) + f[i + 1] * fx) * (1 - fy) + (f[i + w] * (1 - fx) + f[i + w + 1] * fx) * fy

HAZE = np.array([float(x) for x in arg('--haze', '0.50,0.51,0.54', str).split(',')], F32)      # the air between the camera and the coast
HAZE_L = arg('--hazel', 85000.0)                        # m: its e-folding distance over the ground
YAW = math.radians(arg("--mapyaw", 205.0))
def ground(mips, o, d, bay, exposure=1.0):
	"""o (3,), d (N,3) in the air frame -> linear RGB (N,3) with distance haze, and the distance."""
	s = (bay[2] - o[2]) / np.minimum(d[:, 2], -1e-4)
	p = o[None, :2] + d[:, :2] * s[:, None] - bay[None, :2]
	c, sn = math.cos(YAW), math.sin(YAW)
	mx = (p[:, 0] * c + p[:, 1] * sn) / MAP_M + 0.5; my = 0.5 - (-p[:, 0] * sn + p[:, 1] * c) / MAP_M
	foot = s * (2 * math.tan(math.radians(S.FOV / 2)) / H) / np.maximum(-d[:, 2], 0.05)        # metres a pixel covers on the ground
	lod = np.clip(np.log2(np.maximum(foot / (MAP_M / mips[0].shape[0]), 1.0)) - 0.8, 0, len(mips) - 1.001)
	l0 = lod.astype(np.int64); lf = (lod - l0)[:, None].astype(F32)
	col = np.zeros((len(s), 4), F32)
	for k in range(len(mips)):
		m = (l0 == k) | (l0 == k - 1)
		if not m.any(): continue
		c_ = bilinear(mips[k], mx[m], my[m])
		wgt = np.where(l0[m] == k, 1 - lf[m, 0], lf[m, 0])[:, None]
		col[m] += c_ * wgt
	# outside the painted map the haze takes over
	# low sun on the sea: a broad dull-gold sheen where the water mirrors the sky near the sun
	refl = d * np.array([1, 1, -1], F32)
	gl = np.clip((refl * S.SUN.astype(F32)).sum(1), 0, 1)
	sheen = (0.9 * gl ** 60 + 0.22 * gl ** 8)[:, None] * col[:, 3:4] * np.array([1.9, 1.35, 0.85], F32)
	rgb = col[:, :3] * exposure + sheen
	edge = sst(0.5, 0.34, np.maximum(np.abs(mx - 0.5), np.abs(my - 0.5)))[:, None].astype(F32)
	rgb = rgb * edge + np.array([0.20, 0.17, 0.145], F32) * (1 - edge)          # past the painted map: plain far land
	hz = (1 - np.exp(-s / HAZE_L))[:, None].astype(F32)
	return rgb * (1 - hz) + HAZE * hz, s

# ------------------------------------------------------------------ camera rays
def rays(t, w, h, jit=None):
	pos, R = S.camera(t)
	th = math.tan(math.radians(S.FOV / 2)); tw = th * w / h
	ys, xs = np.mgrid[0:h, 0:w].astype(F32)
	x = ((xs + 0.5) / w * 2 - 1) * tw; y = (1 - (ys + 0.5) / h * 2) * th
	d = x[..., None] * R[:, 0] + y[..., None] * R[:, 1] - R[:, 2]
	d /= np.linalg.norm(d, axis=-1, keepdims=True)
	return pos + S.V * S.fallen(t), d.reshape(-1, 3).astype(F32), pos            # origin in the air frame, dirs, origin in the pod frame

HEAT_COL = np.array([1.0, 0.36, 0.07], F32)
_b = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], F32) / 16.0
JIT = np.tile(_b, (CH // 4 + 1, CW // 4 + 1))[:CH, :CW].reshape(-1)        # ordered offsets: the 3x3 blur below turns them into a smooth average
def soften(a):
	a = a.reshape(CH, CW, -1); p = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode='edge')
	r = (p[:-2] + 2 * p[1:-1] + p[2:]) / 4; r = (r[:, :-2] + 2 * r[:, 1:-1] + r[:, 2:]) / 4
	return r.reshape(CH * CW, -1)
SPLIT = 7.0                                               # m: cloud nearer than this is composited over the pod
NEAR = 60.0

def march(grid, o, d, s0, s1, n, rng, power=1.0, heat=None, T=None, C=None, wisp=None):
	"""Front to back between s0 and s1 (per ray). Returns colour and transmittance."""
	N = len(d)
	if T is None: T = np.ones((N, 1), F32); C = np.zeros((N, 3), F32)
	valid = s1 > s0
	if not valid.any(): return C, T
	jit = (JIT[:N] + rng.random()) % 1.0 if N == len(JIT) else rng.random(N).astype(F32)
	span = np.maximum(s1 - s0, 0)
	for i in range(n):
		a0 = (i / n) ** power; a1 = ((i + 1) / n) ** power
		s = s0 + span * (a0 + (a1 - a0) * jit); ds = span * (a1 - a0)
		p = o[None] + d * s[:, None]
		g = grid.sample(p)
		dens = g[:, 3:4]
		col = g[:, :3]
		if wisp is not None:
			wv = wisp.sample(p)
			ws = sst(0.70, 0.92, wv)                          # sparse filaments, a few metres thick
			dens = dens * (0.55 + 4.0 * ws)
			col = col * (0.80 + 0.75 * ws)                    # denser strands catch more light
		if heat is not None:                                 # the shield's glow in the cloud round the pod
			hp, hs, o_pod = heat
			r2 = ((o_pod[None] + d * s[:, None] - hp[None]) ** 2).sum(1, keepdims=True)
			col = col + HEAT_COL * (hs * np.exp(-np.sqrt(r2) / 5.0) / (r2 + 1.0))
		a = 1 - np.exp(-grid.sigma * dens * ds[:, None])
		C = C + T * a * col; T = T * (1 - a)
	return C, T

def slab(o, d, z0, z1):
	"""Ray parameters where z is inside [z0, z1] (all rays point down)."""
	dz = np.minimum(d[:, 2], -1e-4)
	sa = (z1 - o[2]) / dz; sb = (z0 - o[2]) / dz
	return np.maximum(sa, 0), np.maximum(sb, 0)

def render_frame(f, deck, puffs, mips, bay):
	t = f / S.FPS
	rng = np.random.default_rng(1000 + f)
	# ---- ground, full size
	o, d, _ = rays(t, W, H)
	gcol, gs = ground(mips, o, d, bay)
	gcol = gcol.reshape(H, W, 3)
	# ---- cloud, CW x CH
	NT_NEAR, NT_FAR = 6, 2
	shutter = 0.5 / S.FPS
	hp_model = S.pod_matrix(t) @ np.array([0, 0, 0.0, 1.0]); hp = (hp_model[:3] + S.V * 0.5).astype(F32)       # just ahead of the shield
	hs = 2.2 * S.heat(t)
	Cf = np.zeros((CH * CW, 3), F32); Tf = np.zeros((CH * CW, 1), F32)
	Cm = np.zeros_like(Cf); Tm = np.zeros_like(Tf)
	for k in range(NT_NEAR):
		tk = t + shutter * (k + 0.5) / NT_NEAR - shutter / 2
		o, d, op = rays(tk, CW, CH)
		z = np.zeros(len(d), F32)
		c, tr = march(deck, o, d, z, z + SPLIT, 5, rng, heat=(hp, hs, op.astype(F32)), wisp=WISP)
		Cf += c / NT_NEAR; Tf += tr / NT_NEAR
		c, tr = march(deck, o, d, z + SPLIT, z + NEAR, 13, rng, power=1.5, heat=(hp, hs, op.astype(F32)), wisp=WISP)
		Cm += c / NT_NEAR; Tm += tr / NT_NEAR
	Cd = np.zeros_like(Cf); Td = np.zeros_like(Tf); Cp = np.zeros_like(Cf); Tp = np.zeros_like(Tf)
	for k in range(NT_FAR):
		tk = t + shutter * (k + 0.5) / NT_FAR - shutter / 2
		o, d, op = rays(tk, CW, CH)
		sa, sb = slab(o, d, deck.z0, deck.z1)
		sa = np.maximum(sa, NEAR); sb = np.minimum(sb, 9000.0)
		c, tr = march(deck, o, d, sa, sb, 60, rng, power=1.9)
		Cd += c / NT_FAR; Td += tr / NT_FAR
		sa, sb = slab(o, d, puffs.z0, puffs.z1)
		sb = np.minimum(sb, 40000.0)
		c, tr = march(puffs, o, d, sa, sb, 40, rng, power=1.0)
		smid = (sa + np.minimum(sb, sa + 3000))[:, None] * 0.5
		hz = (1 - np.exp(-smid / 34000.0)).astype(F32)       # aerial haze over the far cumulus
		Cp += (c * (1 - hz) + HAZE * hz * (1 - tr)) / NT_FAR; Tp += tr / NT_FAR
	up = lambda a: np.asarray(Image.fromarray(a.reshape(CH, CW)).resize((W, H), Image.BICUBIC), F32)
	def up3(a): return np.stack([up(a[:, i]) for i in range(a.shape[1])], -1)
	Cf, Tf, Cm, Tm, Cd, Td, Cp, Tp = [up3(soften(a)) for a in (Cf, Tf, Cm, Tm, soften(Cd), soften(Td), Cp, Tp)]
	Tf = np.clip(Tf, 0, 1); Tm = np.clip(Tm, 0, 1); Td = np.clip(Td, 0, 1); Tp = np.clip(Tp, 0, 1)
	if '--ground-only' in sys.argv: return gcol, np.zeros((H, W, 4), F32)
	back = Cm + Tm * (Cd + Td * (Cp + Tp * gcol))
	front = np.concatenate([Cf, 1 - Tf], -1)
	return np.maximum(back, 0), np.maximum(front, 0)

def bay_position():
	"""The bay's centre in the air frame: under a chosen point of the frame at t = 5.0 s."""
	t = 5.0; pos, R = S.camera(t)
	th = math.tan(math.radians(S.FOV / 2)); tw = th * W / H
	sx, sy = arg("--bx", 0.63), arg("--by", 0.64)
	d = (sx * 2 - 1) * tw * R[:, 0] + (1 - sy * 2) * th * R[:, 1] - R[:, 2]
	o = pos + S.V * S.fallen(t)
	s = (-S.GROUND - o[2]) / d[2]
	return o + d * s

def tonemap(x):
	"""Linear -> display linear 0..1 with a soft shoulder (no clipped whites)."""
	return x * (1 + x / 9.0) / (1 + x)

def oetf(x):
	x = np.clip(x, 0, 1)
	return np.where(x <= 0.0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - 0.055)

if __name__ == "__main__":
	t0 = time.time()
	bay = bay_position()
	cache = os.path.join(SCR, "s4_grids.npz")
	deck = build_deck(); puffs = build_puffs(bay); WISP = Tile()
	print("grids %.1f s; deck %s cover %.2f; puffs %s cover %.2f; bay %s" % (time.time() - t0, deck.n, float(deck.G[:, 3].mean()), puffs.n, float(puffs.G[:, 3].mean()), np.round(bay)), flush=True)
	# what the pod meets on its way: density and the sun's transmittance at the pod, per frame
	nx, ny, nz = deck.n
	table = []
	for f in range(S.NF):
		p = (S.V * S.fallen(f / S.FPS)).astype(F32)[None]
		g = deck.sample(p)[0]
		i = np.floor((p[0] - deck.o) / deck.v).astype(int)
		tau = float(deck.tau[min(max(i[2], 0), nz - 1), i[1] % ny, i[0] % nx]) if deck.z0 <= p[0, 2] else 60.0
		if p[0, 2] > deck.z1: tau = 0.0
		if p[0, 2] < deck.z0:                              # under the deck: is the sun's line through the deck open?
			q = p[0] + S.SUN * ((deck.z0 + 6 - p[0, 2]) / S.SUN[2]); i = np.floor((q - deck.o) / deck.v).astype(int)
			tau = float(deck.tau[0, i[1] % ny, i[0] % nx]) + 0.6
		table.append({"f": f, "dens": float(g[3]), "tau": tau})
	json.dump(table, open(os.path.join(SCR, "s4_light.json"), "w"))
	print("path density:", " ".join("%d" % round(9 * e["dens"]) for e in table[::2]))
	print("path sun T  :", " ".join("%d" % round(9 * math.exp(-e["tau"])) for e in table[::2]))
	if "--light-table" in sys.argv: sys.exit()
	mips = load_ground()
	if "--frames" in sys.argv: frames = [int(x) for x in arg("--frames", "", str).split(",")]
	else: frames = list(range(arg("--from", 0, int), arg("--to", S.NF - 1, int) + 1, arg("--stride", 1, int)))
	for f in frames:
		t1 = time.time()
		back, front = render_frame(f, deck, puffs, mips, bay)
		np.save(os.path.join(OUTDIR, "back%04d.npy" % f), back.astype(np.float16)); np.save(os.path.join(OUTDIR, "front%04d.npy" % f), front.astype(np.float16))
		if "--preview" in sys.argv:
			img = front[..., :3] + (1 - front[..., 3:]) * back
			Image.fromarray((oetf(tonemap(img)) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUTDIR, "prev%04d.jpg" % f), quality=90)
		print("frame %d  %.1f s" % (f, time.time() - t1), flush=True)
