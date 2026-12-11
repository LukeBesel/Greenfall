"""Round 3 space shots: the effects that are drawn per frame in numpy over the Cycles foreground (no bpy here).
Smoke, fire, vented air, leaves, sparks and meteors are particles with closed-form motion (a particle's place is a
function of the frame's time alone, so any frame can be made on its own and a render can resume anywhere). They are
projected with the shot's camera and tested against the foreground's depth pass, so smoke goes behind the hull where
it should. Everything is scene-linear; the view transform comes after."""
import math
import numpy as np
from PIL import Image

FPS = 24


def norm(v):
	v = np.asarray(v, np.float64); return v / np.linalg.norm(v)


def smooth(t):
	t = min(max(t, 0.0), 1.0); return t * t * (3 - 2 * t)


def ease_out(t):
	t = min(max(t, 0.0), 1.0); return 1 - (1 - t) ** 3


def wob(t, seed=0.0, f=1.0):
	"""Smooth -1..1 noise of time (sines with no common period)."""
	return (math.sin(2 * math.pi * f * t + seed) * 0.5 + math.sin(2 * math.pi * f * 1.73 * t + seed * 2.1 + 1.3) * 0.3 + math.sin(2 * math.pi * f * 3.1 * t + seed * 3.7 + 0.4) * 0.2)


def look_at(pos, tgt, roll=0.0, up=(0, 0, 1.0), yaw=0.0, pitch=0.0):
	"""(pos, R): R's columns are right, up, back. yaw / pitch / roll in radians are added after the aim (shake)."""
	pos = np.asarray(pos, np.float64)
	f = norm(np.asarray(tgt, np.float64) - pos)
	r = norm(np.cross(f, up)); u = np.cross(r, f)
	if yaw or pitch:
		f = norm(f + r * yaw + u * pitch); r = norm(np.cross(f, up)); u = np.cross(r, f)
	if roll:
		c, s = math.cos(roll), math.sin(roll)
		r, u = r * c + u * s, u * c - r * s
	return pos, np.stack([r, u, -f], axis=1)


# ------------------------------------------------------------------ sprites
def _make_sprites(n=24, S=64, seed=3):
	rng = np.random.default_rng(seed)
	yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
	x = (xx + 0.5) / S * 2 - 1; y = (yy + 0.5) / S * 2 - 1
	out = []
	for k in range(n):
		a = np.zeros((S, S), np.float32)
		for j in range(9):
			ang = rng.uniform(0, 2 * math.pi); rr = 0.48 * math.sqrt(rng.uniform(0, 1))
			cx, cy = rr * math.cos(ang), rr * math.sin(ang); r = rng.uniform(0.30, 0.52)
			a = a + np.exp(-((x - cx) ** 2 + (y - cy) ** 2) / (r * r * 0.55)) * rng.uniform(0.5, 1.0)
		a = a / a.max()
		a = np.clip(a * 1.25 - 0.12, 0, 1) * np.clip(1 - (x * x + y * y), 0, 1) ** 1.5
		gy, gx = np.gradient(a); gx *= S / 2; gy *= S / 2
		# a broad lit side as well as the lumps' own
		gx = 0.45 * gx - 0.42 * x * a; gy = 0.45 * gy - 0.42 * y * a
		out.append((a, gx, gy))
	return out


SPRITES = _make_sprites()
_yy, _xx = np.mgrid[0:64, 0:64].astype(np.float32)
_r2 = ((_xx + 0.5) / 32 - 1) ** 2 + ((_yy + 0.5) / 32 - 1) ** 2
SOFT = (np.exp(-4.0 * _r2) * np.clip(1 - _r2, 0, 1)).astype(np.float32)      # a plain soft glow, no edge


class Canvas:
	def __init__(self, lin, cov, zbuf, pos, R, fov_deg, sun=None):
		"""lin: (H,W,3) scene-linear picture so far; cov: (H,W) how much of the sky is hidden; zbuf: (H,W) metres along
		the view axis to the foreground (large where there is none)."""
		self.lin, self.cov, self.z = lin, cov, zbuf
		self.H, self.W = lin.shape[:2]
		self.pos = np.asarray(pos, np.float64); self.R = np.asarray(R, np.float64)
		self.f = 0.5 * self.H / math.tan(math.radians(fov_deg) / 2)
		l2 = np.array([0.5, -0.6])
		if sun is not None:
			c = np.asarray(sun) @ self.R
			l2 = np.array([c[0], -c[1]]); n = np.linalg.norm(l2); l2 = l2 / n if n > 1e-3 else np.array([0.0, -1.0])
		self.l2 = l2
		self.shade = [np.clip(0.60 + 0.9 * (-gx * l2[0] - gy * l2[1]), 0.15, 1.3).astype(np.float32) for (a, gx, gy) in SPRITES]
		self.items = []
		self.late = []
		self.through = 0.3

	def project(self, P):
		"""World points (N,3) -> x, y (pixels), depth (metres along the view axis; <= 0 behind the camera)."""
		c = (np.atleast_2d(P) - self.pos) @ self.R
		d = -c[:, 2]
		ds = np.where(d > 1e-3, d, 1e-3)
		return c[:, 0] / ds * self.f + self.W / 2 - 0.5, self.H / 2 - c[:, 1] / ds * self.f - 0.5, d

	# -- queue: everything is drawn far to near by flush()
	def puffs(self, P, radius, col, alpha, lit=(0.25, 1.0), glow=None, add=False, seed=0, soft=None, plain=False):
		"""P (N,3); radius (N) metres; col (N,3) or (3,) albedo (or the light itself if add); alpha (N).
		lit: (ambient, sun) factors on the albedo; glow (N,3): light of its own, added."""
		P = np.atleast_2d(P); n = len(P)
		if n == 0: return
		x, y, d = self.project(P)
		radius = np.broadcast_to(np.asarray(radius, np.float64), (n,)); alpha = np.broadcast_to(np.asarray(alpha, np.float64), (n,))
		col = np.broadcast_to(np.asarray(col, np.float64), (n, 3))
		glow = np.zeros((n, 3)) if glow is None else np.broadcast_to(np.asarray(glow, np.float64), (n, 3))
		for i in range(n):
			if d[i] < 0.3 or alpha[i] < 0.004: continue
			rp = radius[i] / d[i] * self.f
			if rp < 0.35 or x[i] < -rp or x[i] > self.W + rp or y[i] < -rp or y[i] > self.H + rp: continue
			self.items.append((d[i], x[i], y[i], min(rp, 700.0), col[i], alpha[i], lit, glow[i], add, (seed + i) % len(SPRITES), radius[i] if soft is None else soft, plain))

	def flush(self):
		self.items.sort(key=lambda it: -it[0])
		lin, cov, zb = self.lin, self.cov, self.z
		glows = []
		for (d, x, y, rp, col, alpha, lit, glow, add, k, soft, plain) in self.items:
			D = max(2, int(round(2 * rp)))
			x0 = int(round(x - D / 2)); y0 = int(round(y - D / 2))
			xa, xb = max(x0, 0), min(x0 + D, self.W); ya, yb = max(y0, 0), min(y0 + D, self.H)
			if xa >= xb or ya >= yb: continue
			if plain:
				a = np.asarray(Image.fromarray(SOFT, 'F').resize((D, D), Image.BILINEAR))[ya - y0:yb - y0, xa - x0:xb - x0]
				sh = 1.0
			else:
				a = np.asarray(Image.fromarray(SPRITES[k][0], 'F').resize((D, D), Image.BILINEAR))[ya - y0:yb - y0, xa - x0:xb - x0]
				sh = np.asarray(Image.fromarray(self.shade[k], 'F').resize((D, D), Image.BILINEAR))[ya - y0:yb - y0, xa - x0:xb - x0][..., None]
			vis = np.clip((zb[ya:yb, xa:xb] - d) / max(soft, 1e-3) + 0.5, 0, 1)
			a = (a * alpha * vis)[..., None]
			reg = lin[ya:yb, xa:xb]
			if add:
				reg += a * (np.asarray(col, np.float32) * sh)
				glows.append((ya, yb, xa, xb, a * (np.asarray(col, np.float32) * sh)))
			else:
				c = np.asarray(col, np.float32) * (lit[0] + lit[1] * sh) + np.asarray(glow, np.float32)
				reg *= (1 - a); reg += a * c
				cv = cov[ya:yb, xa:xb]; cv += (1 - cv) * a[..., 0]
		for (ya, yb, xa, xb, g) in glows:                    # a flame shines through the smoke in front of it
			lin[ya:yb, xa:xb] += self.through * g
		self.items = []

	# -- drawn at once (additive light): call after flush() for things in front, or before for things behind smoke
	def stamp(self, x, y, sigma, col, d=None):
		"""An additive Gaussian dot at pixel (x, y); tested against the depth pass at its centre if d is given."""
		if not (-3 * sigma < x < self.W + 3 * sigma and -3 * sigma < y < self.H + 3 * sigma): return
		if d is not None:
			xi = min(max(int(round(x)), 0), self.W - 1); yi = min(max(int(round(y)), 0), self.H - 1)
			if self.z[yi, xi] < d: return
		r = max(1, int(math.ceil(3 * sigma)))
		xa, xb = max(int(x) - r, 0), min(int(x) + r + 2, self.W); ya, yb = max(int(y) - r, 0), min(int(y) + r + 2, self.H)
		if xa >= xb or ya >= yb: return
		gx = np.exp(-((np.arange(xa, xb) - x) ** 2) / (2 * sigma * sigma)); gy = np.exp(-((np.arange(ya, yb) - y) ** 2) / (2 * sigma * sigma))
		self.lin[ya:yb, xa:xb] += (gy[:, None] * gx[None, :])[..., None].astype(np.float32) * np.asarray(col, np.float32)

	def streak(self, P_head, P_tail, w_head_m, col_head, col_tail, power=1.6, min_px=0.6, depth_test=True, n=None):
		"""A hot streak from tail to head (world points): Gaussian stamps, wider and brighter at the head."""
		x, y, d = self.project(np.array([P_head, P_tail]))
		if d[0] < 0.5 and d[1] < 0.5: return
		if d[1] < 0.5 or d[0] < 0.5:                         # one end is behind the lens: pull it to just in front
			return
		L = math.hypot(x[1] - x[0], y[1] - y[0])
		if (max(x) < -50 or min(x) > self.W + 50 or max(y) < -50 or min(y) > self.H + 50): return
		sig_t = w_head_m / d[0] * self.f
		sig_h = max(min_px, sig_t)
		dim = 1.0 if sig_t >= min_px else max(0.03, (sig_t / min_px) ** 1.5)        # too small to resolve: it gets its light, not more
		n = n or int(min(400, max(3, L / max(0.5, sig_h * 0.6))))
		ch = np.asarray(col_head, np.float64); ct = np.asarray(col_tail, np.float64)
		for i in range(n + 1):
			u = i / n                                          # 0 head .. 1 tail
			k = (1 - u) ** power
			sg = max(min_px * 0.8, sig_h * (0.35 + 0.65 * k))
			c = (ch * k + ct * (1 - k)) * k * dim * (min(1.0, L / n / (sg * 1.2)) if n > 3 else 1.0)
			self.stamp(x[0] + (x[1] - x[0]) * u, y[0] + (y[1] - y[0]) * u, sg, c, (d[0] + (d[1] - d[0]) * u) if depth_test else None)


# ------------------------------------------------------------------ particles with closed-form motion
class Emitter:
	"""Particles born at a steady rate from t0 to t1 (seconds). Particle i's random numbers are fixed, so its state at
	any time is known without stepping."""
	def __init__(self, seed, t0, t1, rate, life, n_rand=8):
		self.t0, self.rate = t0, rate
		self.n = max(0, int((t1 - t0) * rate))
		rng = np.random.default_rng(seed)
		self.u = rng.random((self.n, n_rand))
		self.g = rng.normal(0, 1, (self.n, 3))
		self.born = t0 + (np.arange(self.n) + rng.random(self.n) * 0.9) / rate
		self.life = life * (0.7 + 0.6 * self.u[:, 0])

	def alive(self, t):
		age = t - self.born
		m = (age >= 0) & (age < self.life)
		return m, age[m], (age[m] / self.life[m])


def drift(v0, age, drag):
	"""Distance gone after `age` seconds from speed v0 with a drag (1/s): fast out, then coasting slowly."""
	return v0 * (1 - np.exp(-drag * age)) / drag


def blackbody(k):
	"""k (N) 1 hot .. 0 cold -> (N,3) linear light: white-yellow, orange, deep red."""
	k = np.clip(k, 0, 1)[:, None]
	return np.concatenate([np.ones_like(k), 0.09 + 0.70 * k ** 1.7, 0.008 + 0.30 * k ** 4.0], 1) * (0.25 + 0.75 * k ** 1.5)


def flame(k):
	"""k (N) 1 at the root .. 0 at the tip -> (N,3): a yellow-white root, saturated orange body, deep red tip."""
	k = np.clip(k, 0, 1)[:, None]
	return np.concatenate([np.ones_like(k), 0.16 + 0.75 * k ** 3.0, 0.015 + 0.45 * k ** 7.0], 1) * (0.35 + 0.65 * k)


def smoke_fire(C, t, src, back, start, seed, size=1.0, rate=14.0, life=3.4, speed=3.2, fire=1.0, smoke=1.0, burst_t=None, stop=12.0, side=None, lit=(0.13, 0.85)):
	"""An engine fire: flame at the source that turns to grey-brown smoke streaming along `back`.
	start: when it lights (seconds; particles born before the shot's 0 are there on frame 0)."""
	src = np.asarray(src, np.float64); back = norm(back)
	# --- smoke
	E = Emitter(seed, start, stop, rate * smoke * 2.2, life)
	m, age, k = E.alive(t)
	if m.any():
		u = E.u[m]; g = E.g[m]
		v = back[None] * speed * (0.6 + 0.8 * u[:, 1:2]) + g * 0.55
		P = src[None] + back[None] * 1.2 * size + g * 0.55 * size + drift(v, age[:, None], 0.55)
		P += 0.5 * size * np.sqrt(age)[:, None] * np.stack([np.sin(age * 1.7 + u[:, 2] * 6.3), np.cos(age * 1.3 + u[:, 3] * 6.3), np.sin(age * 1.1 + u[:, 4] * 6.3)], 1)
		r = size * (0.9 + 1.5 * np.sqrt(age) + 0.5 * age) * (0.75 + 0.5 * u[:, 5])
		a = 0.62 * np.clip(age / 0.45, 0, 1) ** 1.5 * (1 - k) ** 1.2
		hot = np.exp(-age / 0.55)[:, None]                  # young smoke is lit from inside by the fire
		alb = np.array([0.16, 0.145, 0.135]) * (0.6 + 0.4 * u[:, 6:7])
		hot = np.exp(-age / 0.3)[:, None]
		C.puffs(P, r, alb, a, lit=lit, glow=hot * np.array([0.45, 0.10, 0.015]) * fire, seed=seed)
	# --- flame: short-lived, additive, licking back
	F = Emitter(seed + 1, start, stop, 300.0 * max(fire, 0.05), 0.55)
	m, age, k = F.alive(t)
	if m.any():
		u = F.u[m]; g = F.g[m]
		v = back[None] * (speed * 1.7) * (0.4 + u[:, 1:2]) + g * 0.8
		heat = (1 - k) ** 1.1 * (0.8 + 0.2 * np.sin(t * 31 + u[:, 2] * 40))
		r = size * (0.42 + 0.95 * k) * (0.7 + 0.6 * u[:, 5])
		a = 0.20 * np.clip(age / 0.03, 0, 1) * (1 - k) ** 0.7
		for q in (0.0, 0.035, 0.07):                           # each tongue drawn as three overlapping glows along its way: a lick, not a ball
			ag = np.maximum(age - q, 0.0)
			P = src[None] + g * 0.30 * size + v * ag[:, None]
			C.puffs(P, r * (1 - 2.5 * q) * (1.25 if q == 0.0 else 1.0), flame(heat) * (2.6 if q == 0.0 else 1.9) * fire, a, add=True, seed=seed + 5, plain=(q != 0.0))
	# --- embers: a few bright bits that fly off and cool
	B = Emitter(seed + 2, start, stop, 5.0 * max(fire, 0.05), 1.6)
	m, age, k = B.alive(t)
	if m.any():
		u = B.u[m]; g = B.g[m]
		v = back[None] * 6.0 + g * 3.5
		P = src[None] + v * age[:, None]
		x, y, d = C.project(P); x2, y2, d2 = C.project(P - v / 30.0)
		c = blackbody(1 - k) * 3.5 * min(1.0, fire * 2)
		for i in range(len(P)):
			if d[i] > 0.5 and d2[i] > 0.5:
				C.late.append(("streak", P[i], P[i] - v[i] / 24.0, 0.025 * size, c[i], c[i] * 0.3))


def vent(C, t, hole, out, start, seed, size=1.0, k=1.0, stop=12.0, leaf=1.0, near=False, air=1.0):
	"""The garden's air out of the broken dome: a pale jet that widens and thins, and torn leaves in it."""
	hole = np.asarray(hole, np.float64); out = norm(out)
	E = Emitter(seed, start, stop, 170.0, 1.3)
	m, age, kk = E.alive(t)
	surge = 1.0 + 1.4 * math.exp(-max(0.0, t - start) / 0.5)                    # the first rush
	if m.any():
		u = E.u[m]; g = E.g[m]
		v = (out[None] + g * 0.16) * 13.0 * k * (0.6 + 0.8 * u[:, 1:2])
		P = hole[None] + g * 0.22 * size + drift(v, age[:, None], 0.9)
		r = size * (0.40 + 2.3 * age ** 0.8) * (0.8 + 0.4 * u[:, 5])
		a = 0.085 * surge * np.clip(age / 0.05, 0, 1) * (1 - kk) ** 1.5
		C.puffs(P, r * 1.3, (0.80, 0.84, 0.88), a * 0.45 * air, lit=(1.7, 0.0), seed=seed + 3, plain=True)
	Lf = Emitter(seed + 1, start, stop, 34.0, 3.2)
	m, age, kk = Lf.alive(t)
	if m.any():
		u = Lf.u[m]; g = Lf.g[m]
		v = (out[None] + g * 0.36) * (4.0 + 7.0 * u[:, 1:2]) * k
		P = hole[None] + g * 0.2 + drift(v, age[:, None], 0.5)
		tw = 0.55 + 0.45 * np.sin(age * (9 + 14 * u[:, 2]) + u[:, 3] * 6.3)        # a tumbling leaf flashes as it turns
		col = np.array([[0.105, 0.15, 0.04]]) * (0.5 + 0.9 * u[:, 4:5]) * (0.35 + 1.3 * tw[:, None])
		if near:                                               # seen from close by: real leaf shapes, turning (leaves2_draw)
			C.late.append(("leaves2", P, (0.07 + 0.06 * u[:, 5]) * leaf, u[:, 4], np.clip(1.2 * (1 - kk), 0, 1), age * (3 + 6 * u[:, 2]) + u[:, 3] * 6.3, 1.7))
		else:
			C.late.append(("leaves", P, (0.07 + 0.06 * u[:, 5]) * leaf, col, np.clip(1.2 * (1 - kk), 0, 1)))


LEAF_COLS = np.array([[0.050, 0.085, 0.022], [0.075, 0.105, 0.030], [0.035, 0.065, 0.020], [0.095, 0.085, 0.028], [0.060, 0.095, 0.035]], np.float32)


def leaves2_draw(C, P, size, hue, alpha, phase, gain=1.0):
	"""Leaves near the lens: each a small pointed oval, turning (its width breathes and it flashes pale as it faces the
	light), a dark olive-green, a few of them yellowed. size: half length in metres; phase: its turn now (radians)."""
	x, y, d = C.project(P)
	for i in range(len(P)):
		if d[i] < 0.4: continue
		L = max(1.1, size[i] / d[i] * C.f)
		xi = int(round(x[i])); yi = int(round(y[i]))
		if not (0 <= xi < C.W and 0 <= yi < C.H) or C.z[yi, xi] < d[i]: continue
		ph = float(phase[i]); ang = 0.7 * ph + 6.3 * float(hue[i])
		wd = max(0.7, L * (0.16 + 0.34 * abs(math.sin(ph))))
		r = int(math.ceil(L + 2))
		xa, xb = max(xi - r, 0), min(xi + r + 1, C.W); ya, yb = max(yi - r, 0), min(yi + r + 1, C.H)
		dx = (np.arange(xa, xb) - x[i])[None, :]; dy = (np.arange(ya, yb) - y[i])[:, None]
		ca, sa = math.cos(ang), math.sin(ang)
		a_ = (dx * ca + dy * sa) / L; b_ = (-dx * sa + dy * ca) / wd
		q = np.abs(a_) ** 1.6 + b_ * b_ / np.maximum(1 - np.abs(a_) ** 1.5, 0.05)        # pointed at both ends
		m = np.clip((1 - q) * max(1.0, 0.8 * wd) + 0.5, 0, 1)
		a = (m * alpha[i] * min(1.0, (L / 1.6) ** 2 + 0.3))[..., None].astype(np.float32)
		face = 0.45 + 0.9 * abs(math.sin(ph)) ** 2
		col = LEAF_COLS[int(hue[i] * 997) % len(LEAF_COLS)] * face * gain
		reg = C.lin[ya:yb, xa:xb]; reg *= (1 - a); reg += a * col


def leaves_draw(C, P, size, col, alpha):
	x, y, d = C.project(P)
	for i in range(len(P)):
		if d[i] < 0.4: continue
		sg = max(0.5 * C.W / 960.0, size[i] / d[i] * C.f)
		xi = int(round(x[i])); yi = int(round(y[i]))
		if not (0 <= xi < C.W and 0 <= yi < C.H) or C.z[yi, xi] < d[i]: continue
		r = max(1, int(math.ceil(2.5 * sg)))
		xa, xb = max(xi - r, 0), min(xi + r + 1, C.W); ya, yb = max(yi - r, 0), min(yi + r + 1, C.H)
		g = np.exp(-((np.arange(xa, xb) - x[i]) ** 2)[None, :] / (2 * sg * sg) - ((np.arange(ya, yb) - y[i]) ** 2)[:, None] / (2 * sg * sg * 0.5))
		a = (np.clip(g * 1.6, 0, 1) * alpha[i] * min(1.0, (size[i] / d[i] * C.f / 0.55) ** 2 + 0.25))[..., None].astype(np.float32)
		reg = C.lin[ya:yb, xa:xb]; reg *= (1 - a); reg += a * col[i].astype(np.float32)


def burst(C, t, at, t_hit, seed, n=60, speed=16.0, life=1.0, size=1.0, bias=None, col_k=1.0):
	"""An impact: a white-hot flash that is gone in a few frames, and sparks that fly straight and cool."""
	age = t - t_hit
	if age < 0: return
	at = np.asarray(at, np.float64)
	if age < 0.30:
		k = age / 0.30
		C.puffs(at[None], [size * (2.0 + 4.0 * k ** 0.6)], np.array([[1.0, 0.55, 0.22]]) * 1.6 * (1 - k) ** 3, [1.0], add=True, plain=True, soft=3.0 * size)
		C.puffs(at[None], [size * (0.9 + 1.6 * k)], np.array([[1.0, 0.90, 0.75]]) * 90.0 * (1 - k) ** 5, [1.0], add=True, plain=True, soft=3.0 * size)
	rng = np.random.default_rng(seed)
	g = rng.normal(0, 1, (n, 3)); g /= np.linalg.norm(g, axis=1, keepdims=True)
	if bias is not None: g = g + np.asarray(bias)[None] * 0.8; g /= np.linalg.norm(g, axis=1, keepdims=True)
	sp = speed * (0.25 + 1.0 * rng.random(n) ** 1.5); lf = life * (0.4 + 0.9 * rng.random(n))
	m = age < lf
	v = g[m] * sp[m, None]
	P = at[None] + v * age
	c = blackbody((1 - age / lf[m]) * 0.8) * 4.0 * col_k * (0.3 + rng.random(n)[m, None])
	for i in range(len(P)):
		C.late.append(("streak", P[i], P[i] - v[i] / 34.0, 0.018 * size, c[i], c[i] * 0.4, 0.8))


def meteor_pos(m, t):
	return np.asarray(m["q"], np.float64) + np.asarray(m["v"], np.float64) * (t - m["tq"])


def meteor(C, t, m):
	"""m: q (a point it passes or hits), tq (when), v (velocity, m/s), size, hit (it ends at q), T (seconds seen before
	tq). A white-hot head, a short orange tail (a shutter's worth and a little glow behind), a few shed sparks."""
	if t < m["tq"] - m.get("T", 2.0) or (m.get("hit") and t > m["tq"]) or t > m["tq"] + m.get("T2", 2.0): return
	v = np.asarray(m["v"], np.float64); sp = np.linalg.norm(v); dirv = v / sp
	fade = min(1.0, (t - (m["tq"] - m.get("T", 2.0))) / 0.25, ((m["tq"] + m.get("T2", 2.0)) - t) / 0.25 if not m.get("hit") else 1.0)
	head = meteor_pos(m, t); s = m.get("size", 1.0)
	tail = head - dirv * (sp / 48.0 + 9.0 * s)             # the shutter's smear plus the glowing wake
	g = min(s, 1.6) * max(fade, 0.0)
	C.late.append(("streak", head, tail, 0.15 * s, np.array([50.0, 27.0, 10.0]) * g, np.array([5.0, 1.2, 0.2]) * g))
	C.late.append(("streak", head, head - dirv * (sp / 48.0 + 1.5 * s), 0.07 * s, np.array([120.0, 105.0, 85.0]) * g, np.array([30.0, 16.0, 5.0]) * g))
	if s > 3.0: return                                      # far off: no sparks to see
	rng = np.random.default_rng(int(m.get("seed", 1)))
	for j in range(3):                                      # shed sparks: born on the path, slowing, cooling
		per = 0.25 + 0.3 * rng.random(); ph = rng.random(); off = rng.normal(0, 1, 3) * 0.35 * s
		age = ((t - m["tq"]) / per + ph) % 1.0 * per
		P = meteor_pos(m, t - age) + off * (1 + 3 * age) - dirv * 0.0
		if m.get("hit") and t - age > m["tq"]: continue
		c = blackbody(np.array([1 - age / per]))[0] * 4.0 * s * max(fade, 0.0)
		C.late.append(("streak", P, P - dirv * 0.8 * s, 0.05 * s, c, c * 0.2))


def draw_late(C):
	for it in C.late:
		if it[0] == "streak": C.streak(it[1], it[2], it[3], it[4], it[5], power=it[6] if len(it) > 6 else 1.6)
		elif it[0] == "leaves": leaves_draw(C, it[1], it[2], it[3], it[4])
		elif it[0] == "leaves2": leaves2_draw(C, it[1], it[2], it[3], it[4], it[5], it[6] if len(it) > 6 else 1.0)
	C.late = []


def alarm_pulse(t, t_on=0.0):
	"""The alarm's level at time t (seconds): two quick beats and a rest, 1.1 s a cycle; 0 before t_on."""
	if t < t_on: return 0.0
	x = ((t - t_on) % 1.1) / 1.1
	def beat(c): return math.exp(-((x - c) / 0.075) ** 2)
	return min(1.0, 0.10 + beat(0.12) + 0.8 * beat(0.38))


def gblur(a, sigma):
	sq = a.ndim == 2
	if sq: a = a[..., None]
	p = int(sigma * 3) + 1
	a = np.pad(a, ((p, p), (p, p), (0, 0)), mode='edge')
	fy = np.fft.fftfreq(a.shape[0])[:, None]; fx = np.fft.rfftfreq(a.shape[1])[None, :]
	g = np.exp(-2 * (math.pi * sigma) ** 2 * (fx * fx + fy * fy))[..., None]
	r = np.fft.irfft2(np.fft.rfft2(a, axes=(0, 1)) * g, s=a.shape[:2], axes=(0, 1))[p:-p, p:-p].astype(np.float32)
	return r[..., 0] if sq else r


def bloom(lin, thresh=1.6, gain=(0.30, 0.14), sig=(3.5, 12.0), cap=12.0):
	"""A soft halation round what is truly hot. No streaks, no ghosts."""
	lum = lin.max(-1, keepdims=True)
	hot = np.minimum(lin * np.clip((lum - thresh) / np.maximum(lum, 1e-6), 0, 1), cap)
	if float(hot.max()) <= 0: return lin
	out = lin
	for g, s in zip(gain, sig):
		out = out + g * gblur(hot, s)
	return out
