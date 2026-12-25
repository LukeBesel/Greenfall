"""Sculpts an animal as one seamless body with a painted skin.

An animal is a list of soft shapes (ellipsoids, tubes) melted into one signed distance field, so a leg
grows out of a body instead of sticking to it. From that field come:
  <id>_skin.glb      a light mesh; each vertex knows its rig part and how much of that part's turn it
                     follows (0 at the body, 1 out on the limb), so joints bend and do not hinge
  <id>_skin_col.png  the coat (A: how much an animal's own coat colour tints it)
  <id>_skin_nrm.png  hair, scales and scutes as a normal map, and what the light mesh lost

Axes are the game's: -Z forward, +Y up, feet at y = 0, metres. +X is the animal's right.
Needs: pip install numpy scipy scikit-image xatlas fast-simplification pillow
Run: python3 art/models/fauna/sculpt/build.py lizard rabbit ...   (then --import, tools/bake_fauna.gd)

The mesh as fauna_models.gd reads it (FaunaModels.skinned):
  TEXCOORD_0 the skin; TEXCOORD_1 = (part, give + 2 * knee); COLOR = (tint, gloss, occlusion, 1)
  nodes "P<part>" and "K<part>": where that part turns, and its knee
"""
import json
import os
import struct

os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")   # small products: more threads only wait for each other

import numpy as np
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.dirname(HERE)

BODY, FL, FR, BL, BR, HEAD, TAIL, WING_L, WING_R, FLEX, TIP_L, TIP_R, HIND, FRONT, HEAVE = range(15)
SPRAWL = 15  # legs held out to the side (lizard, crab): they swing about Y and lift; +0 and +1 are out of step


def v3(*a):
	return np.array(a, dtype=np.float64)


def rot(deg):
	"""Turns about X, then Y, then Z (degrees)."""
	x, y, z = np.radians(np.asarray(deg, dtype=np.float64))
	cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
	rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
	ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
	rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
	return rz @ ry @ rx


def sstep(a, b, x):
	t = np.clip((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3 - 2 * t)


def mix(a, b, t):
	a, b, t = np.asarray(a, dtype=np.float64), np.asarray(b, dtype=np.float64), np.asarray(t, dtype=np.float64)
	return a + (b - a) * (t[..., None] if t.ndim and (a.ndim > t.ndim or b.ndim >= t.ndim) else t)


def norm(v):
	return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


# ------------------------------------------------------------------------------------- noise
def _hash(i, seed=0):
	i = i.astype(np.int64)
	h = (i[..., 0] * 73856093) ^ (i[..., 1] * 19349663) ^ (i[..., 2] * 83492791) ^ (seed * 2654435761)
	h = (h ^ (h >> 13)) * 1274126177 & 0x7FFFFFFF
	return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def noise(p, scale, seed=0):
	"""Smooth value noise, 0..1. scale: cells per metre (one number, or one an axis)."""
	q = p * scale
	i = np.floor(q)
	f = q - i
	f = f * f * (3 - 2 * f)
	out = 0.0
	for c in range(8):
		o = np.array([c & 1, (c >> 1) & 1, (c >> 2) & 1])
		w = np.prod(np.where(o, f, 1 - f), axis=-1)
		out = out + w * _hash(i + o, seed)
	return out


def fbm(p, scale, seed=0, octaves=3):
	s, a, out = 0.0, 1.0, 0.0
	for k in range(octaves):
		out = out + a * noise(p, scale * 2.1 ** k, seed + k * 17)
		s += a
		a *= 0.5
	return out / s


# ------------------------------------------------------------------------------------- shapes
class Shape:
	"""One soft shape. part: rig part; k: how far it melts into its neighbours (m); cut: takes away."""

	def __init__(self, part, k, cut=False, tag=""):
		self.part, self.k, self.cut, self.tag = part, k, cut, tag

	def lo_hi(self):
		raise NotImplementedError


class Ell(Shape):
	def __init__(self, c, r, turn=(0, 0, 0), part=BODY, k=0.02, **kw):
		super().__init__(part, k, **kw)
		self.c, self.r, self.m = v3(*c), v3(*r), rot(turn)

	def d(self, p):
		q = (p - self.c) @ self.m
		k0 = np.linalg.norm(q / self.r, axis=-1)
		k1 = np.linalg.norm(q / (self.r * self.r), axis=-1)
		return np.where(k1 > 1e-9, k0 * (k0 - 1.0) / np.maximum(k1, 1e-9), -self.r.min())

	def lo_hi(self):
		m = self.r.max()
		return self.c - m, self.c + m


def spline(pts, vals, n):
	"""Points and values resampled along a smooth curve through them."""
	pts = np.asarray(pts, dtype=np.float64)
	vals = np.asarray(vals, dtype=np.float64)
	if len(pts) == 2 or n <= 1:
		return pts, vals
	P = np.vstack([2 * pts[0] - pts[1], pts, 2 * pts[-1] - pts[-2]])
	op, ov = [], []
	for i in range(len(pts) - 1):
		a, b, c, d = P[i], P[i + 1], P[i + 2], P[i + 3]
		for t in np.linspace(0, 1, n, endpoint=False):
			op.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
			ov.append(vals[i] + (vals[i + 1] - vals[i]) * (t * t * (3 - 2 * t) * 0.5 + t * 0.5))
	op.append(pts[-1])
	ov.append(vals[-1])
	return np.array(op), np.array(ov)


class Tube(Shape):
	"""A limb, neck or tail through points with radii; flat: its section's (across, up) stretch."""

	def __init__(self, pts, radii, part=BODY, k=0.01, flat=None, n=5, up=(0, 1, 0), **kw):
		super().__init__(part, k, **kw)
		self.p, self.r = spline(pts, radii, n)
		self.flat = flat
		self.up = v3(*up)

	def d(self, p):
		best = np.full(p.shape[:-1], 1e9)
		for i in range(len(self.p) - 1):
			a, b, ra, rb = self.p[i], self.p[i + 1], self.r[i], self.r[i + 1]
			ab = b - a
			t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
			off = p - (a + ab * t[..., None])
			r = ra + (rb - ra) * t
			if self.flat is not None:
				ax = ab / max(np.linalg.norm(ab), 1e-9)
				side = np.cross(ax, self.up)
				side /= max(np.linalg.norm(side), 1e-9)
				u = np.cross(side, ax)
				off = np.stack([(off @ side) / self.flat[0], (off @ u) / self.flat[1], off @ ax], -1)
				best = np.minimum(best, (np.linalg.norm(off, axis=-1) - r) * min(self.flat))
			else:
				best = np.minimum(best, np.linalg.norm(off, axis=-1) - r)
		return best

	def lo_hi(self):
		m = self.r.max() * (max(self.flat) if self.flat else 1.0)
		return self.p.min(0) - m, self.p.max(0) + m


def mirror(make):
	"""make(x) for x = +1 (right) and -1 (left)."""
	return [s for x in (1.0, -1.0) for s in (make(x) if isinstance(make(x), list) else [make(x)])]


class Field:
	NEAR = 0.06   # d() is exact up to here (m); farther out it only says "far"

	def __init__(self, shapes):
		self.shapes = shapes
		self.box = [s.lo_hi() for s in shapes]

	def d(self, p):
		"""Many points are worked out block by block, each with the shapes that reach into it."""
		q = p.reshape(-1, 3)
		if len(q) < 3000:
			return self._d(q, self.shapes).reshape(p.shape[:-1])
		size = np.clip((q.max(0) - q.min(0)).max() / 14.0, 0.012, 0.06)
		c = np.floor((q - q.min(0)) / size).astype(np.int64)
		key = c[:, 0] * 1000000 + c[:, 1] * 1000 + c[:, 2]
		o = np.argsort(key, kind="stable")
		cut = np.flatnonzero(np.diff(key[o])) + 1
		out = np.empty(len(q))
		for ids in np.split(o, cut):
			a = q[ids]
			lo, hi = a.min(0), a.max(0)
			use = [s for s, (l, h) in zip(self.shapes, self.box) if np.linalg.norm(np.maximum(0, np.maximum(l - hi, lo - h))) < self.NEAR + s.k]
			if not use or use[0].cut:
				use = [next(s for s in self.shapes if not s.cut)] + use
			out[ids] = self._d(a, use)
		return out.reshape(p.shape[:-1])

	@staticmethod
	def _d(p, shapes):
		out = None
		for s in shapes:
			e = s.d(p)
			if s.cut:
				h = np.clip(0.5 - 0.5 * (out + e) / s.k, 0, 1)
				out = out + (-e - out) * h + s.k * h * (1 - h)
			elif out is None:
				out = e
			elif s.k <= 0:
				out = np.minimum(out, e)
			else:
				h = np.clip(0.5 + 0.5 * (e - out) / s.k, 0, 1)
				out = e + (out - e) * h - s.k * h * (1 - h)
		return out

	def grad(self, p, e=2e-4):
		g = np.zeros_like(p)
		for a in range(3):
			o = np.zeros(3)
			o[a] = e
			g[..., a] = self.d(p + o) - self.d(p - o)
		return norm(g)

	def settle(self, p, steps=3):
		"""p moved onto the surface."""
		for _ in range(steps):
			p = p - self.grad(p) * np.clip(self.d(p), -0.004, 0.004)[..., None]
		return p

	def part_d(self, p):
		"""Distance to each rig part's own shapes: {part: d}."""
		out = {}
		for s in self.shapes:
			if not s.cut:
				e = s.d(p)
				out[s.part] = np.minimum(out[s.part], e) if s.part in out else e
		return out

	def tag_d(self, p, tag):
		return np.min([s.d(p) for s in self.shapes if s.tag == tag], axis=0)

	def lo_hi(self):
		b = [s.lo_hi() for s in self.shapes if not s.cut]
		return np.min([x[0] for x in b], 0), np.max([x[1] for x in b], 0)


def march(field, voxel):
	from skimage.measure import marching_cubes
	lo, hi = field.lo_hi()
	lo, hi = lo - voxel * 3, hi + voxel * 3
	n = np.ceil((hi - lo) / voxel).astype(int)
	xs = [lo[a] + voxel * np.arange(n[a]) for a in range(3)]
	# Only blocks the surface can pass through are worked out finely.
	B = 8
	m = (n + B - 1) // B
	mid = np.stack(np.meshgrid(*[lo[a] + voxel * (np.arange(m[a]) * B + (B - 1) * 0.5) for a in range(3)], indexing="ij"), -1)
	coarse = field.d(mid)
	vol = np.repeat(np.repeat(np.repeat(coarse, B, 0), B, 1), B, 2)[:n[0], :n[1], :n[2]].astype(np.float32)
	near = np.argwhere(np.abs(coarse) < voxel * B * 1.6)
	o = np.stack(np.meshgrid(*[np.arange(B)] * 3, indexing="ij"), -1).reshape(-1, 3)
	for k in range(0, len(near), 400):
		c = (near[k:k + 400, None] * B + o[None]).reshape(-1, 3)
		c = c[np.all(c < n, 1)]
		vol[c[:, 0], c[:, 1], c[:, 2]] = field.d(lo + c * voxel)
	v, f, _, _ = marching_cubes(vol, 0.0, spacing=(voxel,) * 3)
	return v + lo, f[:, ::-1].astype(np.int64)


def orient(v, f, field):
	n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
	return f if np.mean(np.sum(n * field.grad(v[f].mean(1)), -1) > 0) > 0.5 else f[:, ::-1]


def ball(c, r, turn=(0, 0, 0), segs=14, rings=9):
	"""An eye: a crisp ball of its own. Its poles lie along its own -Z (the pupil) and +Z."""
	vs, fs = [], []
	for i in range(rings + 1):
		a = np.pi * i / rings
		for j in range(segs):
			b = 2 * np.pi * j / segs
			vs.append([np.sin(a) * np.cos(b), np.sin(a) * np.sin(b), -np.cos(a)])
	for i in range(rings):
		for j in range(segs):
			a, b = i * segs + j, i * segs + (j + 1) % segs
			c2, d = a + segs, b + segs
			if i > 0:
				fs.append([a, b, c2])
			if i < rings - 1:
				fs.append([b, d, c2])
	u = np.array(vs)
	m = rot(turn)
	v = (u * np.asarray(r)) @ m.T + np.asarray(c)
	n = norm((u / np.asarray(r)) @ m.T)
	f = np.array(fs)
	cr = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
	flip = np.sum(cr * n[f].mean(1), -1) < 0
	f[flip] = f[flip][:, ::-1]
	return {"v": v, "n": n, "f": f, "u": u}


def blade(root, tip, width, up=(0, 1, 0), part=BODY, bid=0, segs=4, bend=0.0, tail=0.25, thick=0.0006, neck=0.45, sweep=0.0):
	"""One feather (or fin), two-sided: from root to tip, `width` across. bend: how far its middle bows up,
	sweep: sideways (m); tail: how much of its length the tip takes to round off; neck: how narrow its root is.
	bid tells the painter which one it is (its U is along 0..1, across -1..1, bid, + 0.5 underneath)."""
	root, tip, up = v3(*root), v3(*tip), v3(*up)
	ax = norm(tip - root)
	side = norm(np.cross(ax, up))
	u = np.cross(side, ax)
	ts = 1.0 - (1.0 - np.linspace(0, 1, segs + 1)) ** 1.35
	vs, ns, us, fs = [], [], [], []
	for below in (0, 1):
		sg = -1.0 if below else 1.0
		b0 = len(vs)
		for t in ts:
			w = width * 0.5 * mix(neck, 1.0, sstep(0, 0.45, t)) * np.sqrt(max(1.0 - (max(t - (1 - tail), 0) / tail) ** 2, 0.02))
			c = root + (tip - root) * t + u * bend * np.sin(np.pi * t) + side * sweep * np.sin(np.pi * 0.5 * t) ** 2
			for a in (-1.0, 0.0, 1.0):
				vs.append(c + side * a * w + u * (sg * thick * (1 - abs(a)) + (1 - abs(a)) * width * 0.05))
				ns.append(norm(u * sg + side * a * 0.25 * sg))
				us.append((t, a, bid + 0.5 * below))
		for i in range(segs):
			for j in range(2):
				a, b, c2, d = b0 + i * 3 + j, b0 + i * 3 + j + 1, b0 + (i + 1) * 3 + j, b0 + (i + 1) * 3 + j + 1
				fs += [[a, b, c2], [b, d, c2]]
	v, n, f = np.array(vs), np.array(ns), np.array(fs)
	flip = np.sum(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * n[f].mean(1), -1) < 0
	f[flip] = f[flip][:, ::-1]
	return {"v": v, "n": n, "f": f, "u": np.array(us), "part": part}


def spike(root, tip, r, out, part=BODY, bid=0):
	"""A quill or a blade of grass: a three-sided cone. out: which way the hide faces there."""
	root, tip = v3(*root), v3(*tip)
	ax = norm(tip - root)
	a = norm(np.cross(ax, (0.31, 0.9, 0.27)))
	b = np.cross(ax, a)
	vs, ns, us = [], [], []
	for i in range(3):
		g = 2 * np.pi * i / 3
		d = a * np.cos(g) + b * np.sin(g)
		vs.append(root + d * r)
		ns.append(norm(d * 0.6 + norm(v3(*out))))
		us.append((0.0, i - 1.0, bid))
	vs.append(tip)
	ns.append(norm(norm(v3(*out)) + ax * 0.3))
	us.append((1.0, 0.0, bid))
	f = np.array([[0, 1, 3], [1, 2, 3], [2, 0, 3]])
	v = np.array(vs)
	mid = v[:3].mean(0)
	flip = np.sum(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * (v[f].mean(1) - (mid + tip) / 2), -1) < 0
	f[flip] = f[flip][:, ::-1]
	return {"v": v, "n": np.array(ns), "f": f, "u": np.array(us), "part": part}


def scallop(u, v, seed=0):
	"""Feathers like roof tiles, one a unit along u (the way they lie) and v. Gives how far a spot is from
	its feather's tip edge (0 at the edge, 1 a feather up), across it (-1..1), and the feather's number."""
	r = np.floor(u)

	def edge(row):
		c = v + 0.5 * np.mod(row, 2)
		q = (c - np.floor(c)) * 2 - 1
		return row + 1 - 0.62 * q * q, q, np.floor(c)
	e0, q0, j0 = edge(r)
	e1, q1, j1 = edge(r + 1)
	on = u < e0
	row, q, j = np.where(on, r, r + 1), np.where(on, q0, q1), np.where(on, j0, j1)
	return np.where(on, e0, e1) - u, q, _hash(np.stack([row, j, row * 0 + seed], -1), seed)


# ------------------------------------------------------------------------------------- detail
def flow_hair(field, p, n, flow, length, cell, seed=3, steps=14):
	"""Hair: fine noise drawn out along the way the coat lies. 0..1, about 0.5 on average."""
	f = flow - n * np.sum(flow * n, -1, keepdims=True)
	f = norm(f)
	acc = np.zeros(len(p))
	w = 0.0
	for k in range(steps):
		t = k / (steps - 1)
		g = 1.0 - t * 0.7
		acc += g * noise(p - f * length * t, 1.0 / cell, seed)
		w += g
	acc /= w
	return np.clip((acc - 0.5) * 3.0 + 0.5, 0, 1)


def seeds_on(v, f, spacing, seed=1):
	"""Points strewn over the surface, no two closer than spacing(p) (one scale each)."""
	rng = np.random.default_rng(seed)
	a = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
	smin = float(np.min(spacing(v)))
	m = int(min(a.sum() * 0.5 / (smin * smin) * 9, 400000))
	t = rng.choice(len(f), m, p=a / a.sum())
	r1, r2 = np.sqrt(rng.random(m)), rng.random(m)
	p = v[f[t, 0]] * (1 - r1)[:, None] + v[f[t, 1]] * (r1 * (1 - r2))[:, None] + v[f[t, 2]] * (r1 * r2)[:, None]
	sp = spacing(p)
	tree = cKDTree(p)
	taken = np.zeros(m, bool)
	dead = np.zeros(m, bool)
	for i in range(m):
		if dead[i]:
			continue
		taken[i] = True
		dead[tree.query_ball_point(p[i], sp[i])] = True
	return p[taken], sp[taken]


def cells(p, seeds, size=None):
	"""Nearest seed, and how far p is from the border to the next one (0 at the border), in seed sizes."""
	d, i = cKDTree(seeds).query(p, k=4)
	if size is None:
		size = np.ones(len(seeds))
	w = d / size[i]
	o = np.argsort(w, axis=1)
	w = np.take_along_axis(w, o, 1)
	i = np.take_along_axis(i, o, 1)
	return i[:, 0], (w[:, 1] - w[:, 0]), i[:, 1]


def rnd(i, seed=0):
	return _hash(np.stack([i, i * 7 + 1, i * 13 + 2], -1), seed)


def occlusion(field, p, n, reach):
	"""Soft shade in folds, under the belly and between the legs."""
	occ = np.zeros(len(p))
	w = 0.0
	for k, h in enumerate((0.12, 0.3, 0.6, 1.0)):
		g = 0.6 ** k
		occ += g * np.clip((h * reach - field.d(p + n * h * reach)) / (h * reach), 0, 1)
		w += g
	return np.clip(1.0 - occ / w * 1.25, 0, 1)


# ------------------------------------------------------------------------------------- build
def build(spec):
	"""spec: id, shapes, voxel, tris, tex, joints {part: (pivot, blend range, knee or None)},
	eyes [{ball..., part}], skin(ctx) -> (rgb sRGB 0..1, tint 0..1, height m), eye(ctx) -> rgb."""
	import fast_simplification
	import xatlas
	sid = spec["id"]
	field = Field(spec["shapes"])
	hv, hf = march(field, spec["voxel"])
	hf = orient(hv, hf, field)
	want = spec["tris"]
	lv, lf = fast_simplification.simplify(hv.astype(np.float32), hf.astype(np.int32), target_count=want, agg=3.0)
	lv = field.settle(lv.astype(np.float64), 2)
	lf = lf.astype(np.int64)
	ln = field.grad(lv)
	part, give, knee = _weights(field, lv, spec)
	V, N, F = [lv], [ln], [lf]
	P, G, K = [part], [give], [knee]
	kind = [np.zeros(len(lv), int)]
	U = [np.zeros_like(lv)]
	base = len(lv)
	for e in spec.get("eyes", []):
		b = ball(e["c"], e["r"], e.get("turn", (0, 0, 0)), e.get("segs", 14), e.get("rings", 9))
		V.append(b["v"])
		N.append(b["n"])
		F.append(b["f"] + base)
		P.append(np.full(len(b["v"]), e["part"]))
		G.append(np.zeros(len(b["v"])))
		K.append(np.zeros(len(b["v"])))
		kind.append(np.ones(len(b["v"]), int))
		U.append(b["u"])
		base += len(b["v"])
	for e in spec.get("blades", []):
		V.append(e["v"])
		N.append(e["n"])
		F.append(e["f"] + base)
		P.append(np.full(len(e["v"]), e["part"]))
		G.append(np.zeros(len(e["v"])))
		K.append(np.zeros(len(e["v"])))
		kind.append(np.full(len(e["v"]), 2))
		U.append(e["u"])
		base += len(e["v"])
	V, N, F = np.vstack(V), np.vstack(N), np.vstack(F)
	P, G, K, kind, U = np.concatenate(P), np.concatenate(G), np.concatenate(K), np.concatenate(kind), np.vstack(U)
	if "weigh" in spec:
		P, G, K = spec["weigh"](V, P, G, K)
	# Faces and eyes get more of the texture than their size gives them.
	focus = spec.get("focus", lambda p: np.ones(len(p)))(V)
	size = spec["tex"]
	atlas = xatlas.Atlas()
	fk = np.where(kind[F[:, 0]] == 1, 2.2, np.where((kind[F[:, 0]] == 2) & ("blade_focus" in spec), spec.get("blade_focus", 1.0), np.clip(focus[F].mean(1), 0.25, 3.0)))
	# xatlas packs by size: the mesh it sees has its dear faces blown up, each class on its own.
	classes = np.maximum(np.round(fk * 2) / 2, 0.5)
	uv = np.zeros((len(F), 3, 2))
	order = []
	for c in np.unique(classes):
		sel = np.where(classes == c)[0]
		used, inv = np.unique(F[sel], return_inverse=True)
		atlas.add_mesh((V[used] * c * 100).astype(np.float32), inv.reshape(-1, 3).astype(np.uint32), (N[used]).astype(np.float32))
		order.append((sel, used))
	co = xatlas.ChartOptions()
	co.max_iterations = 4
	co.normal_deviation_weight = 1.0
	co.max_cost = 3.0
	po = xatlas.PackOptions()
	po.resolution = size
	po.padding = 4
	po.bilinear = True
	po.create_image = False
	# One atlas that fits: smaller texels until it does.
	area = sum(0.5 * np.linalg.norm(np.cross(V[F[s, 1]] - V[F[s, 0]], V[F[s, 2]] - V[F[s, 0]]), axis=1).sum() * (classes[s[0]] * 100) ** 2 for s, _ in order)
	po.texels_per_unit = float(size * np.sqrt(0.66 / area))
	while True:
		atlas.generate(co, po)
		if atlas.width <= size and atlas.height <= size and atlas.atlas_count == 1:
			break
		po.texels_per_unit *= 0.96
	aw, ah = atlas.width, atlas.height
	nv, nn, np_, ng, nk, nkind, nu, nuv, nf = [], [], [], [], [], [], [], [], []
	b0 = 0
	for mi, (sel, used) in enumerate(order):
		vm, idx, u = atlas[mi]
		src = used[vm]
		nv.append(V[src]); nn.append(N[src]); np_.append(P[src]); ng.append(G[src]); nk.append(K[src]); nkind.append(kind[src]); nu.append(U[src])
		nuv.append(u * np.array([aw, ah]) / size)
		nf.append(idx.astype(np.int64) + b0)
		b0 += len(src)
	V, N, P, G, K, kind, U, uv, F = (np.concatenate(x) for x in (nv, nn, np_, ng, nk, nkind, nu, nuv, nf))
	col, nrm, fill = _paint(spec, field, hv, hf, V, N, U, kind, uv, F, size)
	tint = np.where(kind == 1, U[:, 1] * 0.5 + 0.5, spec["patch"](V)) if "patch" in spec else np.where(kind == 1, U[:, 1] * 0.5 + 0.5, 1.0) if "rig" in spec else np.ones(len(V))   # FaunaRig: how high on the eye (its lid), or the coat's patches
	gloss = np.where(kind == 1, 1.0, np.where(kind == 2, 0.0, spec.get("gloss", 0.0)))   # wet skin shines
	occ = np.where(kind == 1, 1.0, 1.0)
	C = np.stack([tint, gloss, occ, np.ones(len(V))], -1)
	z = spec.get("zoom", 1.0)     # the same animal, bigger
	if z != 1.0:
		V = V * z
		spec["joints"] = {q: (tuple(t * z for t in j[0]), j[1], None if j[2] is None else tuple(t * z for t in j[2])) for q, j in spec["joints"].items()}
	if "rig" in spec:
		_save_rig(spec, field, V, N, uv, F, P, kind, C, col, nrm)
	else:
		_save(spec, V, N, uv, F, P, G, K, C, col, nrm)
	print("[sculpt] %s: %d tris, %d verts, %d px, %.0f%% of the texture used" % (sid, len(F), len(V), size, fill * 100))


def _weights(field, p, spec):
	joints = spec["joints"]
	ds = field.part_d(p)
	body = np.min([d for q, d in ds.items() if q not in joints], axis=0)
	part = np.zeros(len(p), int)
	give = np.zeros(len(p))
	knee = np.zeros(len(p))
	best = np.zeros(len(p))
	near = np.full(len(p), 1e9)
	for q, j in joints.items():
		if q not in ds:
			continue
		r = j[1]
		w = sstep(-0.15, 1.0, (body - ds[q]) / r)
		if len(j) > 3 and j[3] is not None:  # nothing on the body's side of this plane turns: (point, direction)
			w = w * sstep(0.0, 1.0, ((p - v3(*j[3][0])) @ norm(v3(*j[3][1]))) / r)
		on = (w > best) | ((w > 0) & (w == best) & (ds[q] < near))   # a wing beside the head is not the head's
		near = np.where(on, ds[q], near)
		best = np.where(on, w, best)
		part[on] = q
		if j[2] is not None:
			ky = j[2][1]
			kn = sstep(ky + r * 0.5, ky - r * 0.5, p[:, 1])
			knee = np.where(on, kn, knee)
		else:
			knee = np.where(on, 0.0, knee)
	give = 1.0 - best
	if "whole" in spec:   # all that hangs on no joint moves as one part (a fish's body, FLEX or HEAVE)
		part[best <= 0.0] = spec["whole"][0]
		give[best <= 0.0] = 0.0
	knee = np.where(best > 0.0, knee, 0.0)
	return part, give, knee


def _paint(spec, field, hv, hf, V, N, U, kind, uv, F, size):
	"""Colours and normals for every texel under a triangle, then a margin round each island."""
	yy, xx, tri, bar = _raster(uv, F, size)
	a, b, c = (F[tri, k] for k in range(3))
	lerp = lambda X: X[a] * bar[:, :1] + X[b] * bar[:, 1:2] + X[c] * bar[:, 2:3]
	p = lerp(V)
	gn = norm(lerp(N))
	isk = kind[a] == 1
	isb = kind[a] == 2
	rgb = np.zeros((len(p), 3))
	tint = np.zeros(len(p))
	tn = gn.copy()
	s = ~isk & ~isb
	q = field.settle(p[s], 3)
	n = field.grad(q)
	occ = occlusion(field, q, n, spec.get("reach", 0.05))
	ctx = {"p": q, "n": n, "field": field, "occ": occ, "hv": hv, "hf": hf}
	c3, t1, h = spec["skin"](ctx)
	dark = np.repeat((0.45 + 0.55 * occ)[:, None], 3, 1)
	if spec.get("masks"):    # red is the light on the hair, green and blue say what grows there: only red darkens
		dark[:, 1:] += (1 - dark[:, 1:]) * t1[:, None]
	rgb[s] = np.clip(c3 * dark, 0, 1)
	tint[s] = t1
	if isb.any():
		w = lerp(U)[isb]
		cb, hb = spec["blade"]({"t": w[:, 0], "a": w[:, 1], "id": np.floor(w[:, 2] + 0.01).astype(int), "below": np.mod(w[:, 2] + 0.01, 1) > 0.4, "p": p[isb]})
		rgb[isb], tint[isb] = np.clip(cb, 0, 1), spec.get("blade_tint", 0.0)
		q = np.vstack([q, p[isb]])
		n = np.vstack([n, gn[isb]])
		h = np.concatenate([h, hb])
		order = np.concatenate([np.flatnonzero(s), np.flatnonzero(isb)])
	else:
		order = np.flatnonzero(s)
	s = order
	# The height's slope, from the neighbours in the texture.
	H = np.full((size, size), np.nan)
	H[yy[s], xx[s]] = h
	Q = np.zeros((size, size, 3))
	Q[yy[s], xx[s]] = q
	ids = np.full((size, size), -1)
	ids[yy, xx] = tri
	g = _slope(H, Q, yy[s], xx[s])
	g -= n * np.sum(g * n, -1, keepdims=True)
	m = np.linalg.norm(g, axis=-1, keepdims=True)
	g *= np.minimum(1.0, 1.2 / np.maximum(m, 1e-9))
	tn[s] = norm(n - g)
	if isk.any():
		u = norm(lerp(U)[isk])
		rgb[isk] = np.clip(spec["eye"]({"u": u}), 0, 1)
	# In the frame the shader rebuilds from the texture's own directions (cotangent frame).
	e1, e2 = V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]
	d1, d2 = uv[F[:, 1]] - uv[F[:, 0]], uv[F[:, 2]] - uv[F[:, 0]]
	N0 = gn
	E1, E2, D1, D2 = e1[tri], e2[tri], d1[tri], d2[tri]
	p2 = np.cross(E2, N0)
	p1 = np.cross(N0, E1)
	T = p2 * D1[:, :1] + p1 * D2[:, :1]
	B = p2 * D1[:, 1:] + p1 * D2[:, 1:]
	inv = 1.0 / np.sqrt(np.maximum(np.maximum(np.sum(T * T, -1), np.sum(B * B, -1)), 1e-30))
	T, B = T * inv[:, None], B * inv[:, None]
	sg = np.sign(np.sum(np.cross(E1, E2) * N0, -1))
	T, B = T * sg[:, None], B * sg[:, None]
	M = np.stack([T, B, N0], -1)
	ok = np.abs(np.linalg.det(M)) > 1e-5
	x = np.zeros((len(p), 3))
	x[:, 2] = 1
	x[ok] = np.linalg.solve(M[ok], tn[ok][..., None])[..., 0]
	x[:, 2] = np.maximum(x[:, 2], 0.15)
	x = norm(x)
	col = np.zeros((size, size, 4))
	nrm = np.zeros((size, size, 3))
	nrm[...] = (0.5, 0.5, 1.0)
	mask = np.zeros((size, size), bool)
	mask[yy, xx] = True
	col[yy, xx, :3] = rgb
	col[yy, xx, 3] = tint
	nrm[yy, xx] = x * 0.5 + 0.5
	from scipy.ndimage import distance_transform_edt
	i = distance_transform_edt(~mask, return_distances=False, return_indices=True)
	return col[i[0], i[1]], nrm[i[0], i[1]], mask.mean()


def _raster(uv, F, size):
	"""Every texel whose centre lies in a triangle (or within a texel of it): row, column, triangle, weights."""
	t = uv[F] * size
	own = np.full((size, size), -1)
	far = np.full((size, size), 1e9)
	W = np.zeros((size, size, 3))
	for i in range(len(F)):
		A, B, C = t[i]
		det = (B[0] - A[0]) * (C[1] - A[1]) - (C[0] - A[0]) * (B[1] - A[1])
		if abs(det) < 1e-9:
			continue
		x0, y0 = np.floor(t[i].min(0) - 1).astype(int)
		x1, y1 = np.ceil(t[i].max(0) + 1).astype(int)
		x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, size), min(y1, size)
		X, Y = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
		w1 = ((X - A[0]) * (C[1] - A[1]) - (C[0] - A[0]) * (Y - A[1])) / det
		w2 = ((B[0] - A[0]) * (Y - A[1]) - (X - A[0]) * (B[1] - A[1])) / det
		w = np.stack([1 - w1 - w2, w1, w2], -1)
		wc = np.clip(w, 0, 1)
		wc /= wc.sum(-1, keepdims=True)
		at = wc @ t[i]
		d = np.hypot(at[..., 0] - X, at[..., 1] - Y)
		sl = np.s_[y0:y1, x0:x1]
		on = (d < 0.75) & (d < far[sl])
		far[sl] = np.where(on, d, far[sl])
		own[sl] = np.where(on, i, own[sl])
		W[sl] = np.where(on[..., None], wc, W[sl])
	yy, xx = np.where(own >= 0)
	return yy, xx, own[yy, xx], W[yy, xx]


def _slope(H, Q, yy, xx):
	"""The height's gradient on the surface, in space."""
	size = H.shape[0]

	def step(dy, dx):
		y1, x1 = np.clip(yy + dy, 0, size - 1), np.clip(xx + dx, 0, size - 1)
		y0, x0 = np.clip(yy - dy, 0, size - 1), np.clip(xx - dx, 0, size - 1)
		h1, h0, hc = H[y1, x1], H[y0, x0], H[yy, xx]
		q1, q0, qc = Q[y1, x1], Q[y0, x0], Q[yy, xx]
		b1, b0 = np.isnan(h1), np.isnan(h0)
		q1, h1 = np.where(b1[:, None], qc, q1), np.where(b1, hc, h1)
		q0, h0 = np.where(b0[:, None], qc, q0), np.where(b0, hc, h0)
		return q1 - q0, h1 - h0

	e1, k1 = step(0, 1)
	e2, k2 = step(1, 0)
	a11, a12, a22 = np.sum(e1 * e1, -1), np.sum(e1 * e2, -1), np.sum(e2 * e2, -1)
	det = a11 * a22 - a12 * a12
	bad = det < 1e-6 * (a11 * a22 + 1e-20)
	det = np.where(bad, 1, det)
	x = np.where(bad, 0, (a22 * k1 - a12 * k2) / det)
	y = np.where(bad, 0, (a11 * k2 - a12 * k1) / det)
	return e1 * x[:, None] + e2 * y[:, None]


def _images(sid, col, nrm):
	from PIL import Image
	Image.fromarray((np.clip(col, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, sid + "_skin_col.png"))
	Image.fromarray((np.clip(nrm, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, sid + "_skin_nrm.png"))


def _save(spec, V, N, uv, F, P, G, K, C, col, nrm):
	sid = spec["id"]
	_images(sid, col, nrm)
	rig = np.stack([P.astype(np.float64), np.round(np.clip(K, 0, 1) * 50) * 2 + np.clip(G, 0, 1)], -1)
	arrs = [("POSITION", V, "VEC3"), ("NORMAL", norm(N), "VEC3"), ("TEXCOORD_0", uv, "VEC2"), ("TEXCOORD_1", rig, "VEC2"), ("COLOR_0", C, "VEC4")]
	blob, views, acc, attr = b"", [], [], {}
	for nm, a, ty in arrs:
		d = a.astype(np.float32)
		views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": d.nbytes, "target": 34962})
		x = {"bufferView": len(views) - 1, "componentType": 5126, "count": len(d), "type": ty}
		if nm == "POSITION":
			x["min"], x["max"] = d.min(0).tolist(), d.max(0).tolist()
		attr[nm] = len(acc)
		acc.append(x)
		blob += d.tobytes()
	i = F.astype(np.uint32).reshape(-1)
	views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": i.nbytes, "target": 34963})
	acc.append({"bufferView": len(views) - 1, "componentType": 5125, "count": len(i), "type": "SCALAR"})
	blob += i.tobytes()
	nodes = [{"name": "skin", "mesh": 0}]
	for q, j in {**spec["joints"], **({spec["whole"][0]: (spec["whole"][1], 0, None)} if "whole" in spec else {})}.items():
		nodes.append({"name": "P%d" % q, "translation": [float(t) for t in j[0]]})
		if j[2] is not None:
			nodes.append({"name": "K%d" % q, "translation": [float(t) for t in j[2]]})
	g = {"asset": {"version": "2.0", "generator": "greenfall sculpt"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes,
		"meshes": [{"name": sid, "primitives": [{"attributes": attr, "indices": len(acc) - 1}]}],
		"accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
	js = json.dumps(g).encode()
	js += b" " * (-len(js) % 4)
	with open(os.path.join(OUT, sid + "_skin.glb"), "wb") as fh:
		fh.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)))
		fh.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
		fh.write(struct.pack("<II", len(blob), 0x004E4942) + blob)


COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def _glb(path):
	with open(path, "rb") as fh:
		b = fh.read()
	n = struct.unpack("<I", b[12:16])[0]
	return json.loads(b[20:20 + n]), b[28 + n:]


def _read(g, blob, i):
	a = g["accessors"][i]
	v = g["bufferViews"][a["bufferView"]]
	o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
	w = WIDTH[a["type"]]
	return np.frombuffer(blob, COMP[a["componentType"]], a["count"] * w, o).reshape(a["count"], w)


def _quat(a, b):
	(ax, ay, az, aw), (bx, by, bz, bw) = a.T, b.T
	return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)


def _limited(q, rest, most):
	"""A bone's turns with those past `most` degrees forward eased off (a knee came out through the back)."""
	r = np.asarray(rest, dtype=np.float64)[None]
	rel = _quat(r * (-1, -1, -1, 1), q.astype(np.float64))
	rel *= np.where(rel[:, 3:] < 0, -1, 1)
	a = np.degrees(2 * np.arctan2(rel[:, 0], rel[:, 3]))
	d = np.radians(np.where(a > most, (a - most) * -0.78, 0)) * 0.5
	turn = np.stack([np.sin(d), d * 0, d * 0, np.cos(d)], -1)
	return _quat(q.astype(np.float64), turn).astype(np.float32)


def _save_rig(spec, field, V, N, uv, F, P, kind, C, col, nrm):
	"""A new body on the skeleton and the actions of an existing one (spec["rig"], a glb in OUT): each
	vertex takes the bone weights of the old skin round it; spec["bind"] = [(tag, bone, range)] ties
	what the old body did not have (big ears) to a bone, eyes go with the head."""
	sid = spec["id"]
	_images(sid, col, nrm)
	g, blob = _glb(os.path.join(OUT, spec["rig"] + ".glb"))
	joints = g["skins"][0]["joints"]
	name = [g["nodes"][j]["name"] for j in joints]
	pos, wei = [], []
	body = next((k for k, m in enumerate(g["meshes"]) if m["name"] == "Body"), 0)    # antlers may come first
	for m in g["meshes"][body:body + 1]:
		for pr in m["primitives"]:
			a = pr["attributes"]
			j, w = _read(g, blob, a["JOINTS_0"]).astype(int), _read(g, blob, a["WEIGHTS_0"]).astype(np.float64)
			if w.max() > 1.5:
				w = w / w.max()
			full = np.zeros((len(j), len(joints)))
			np.add.at(full, (np.arange(len(j))[:, None], j), w)
			pos.append(_read(g, blob, a["POSITION"]).astype(np.float64))
			wei.append(full)
	pos, wei = np.vstack(pos), np.vstack(wei)
	d, i = cKDTree(pos).query(V, k=12)
	w = 1.0 / np.square(d + spec.get("soft", 0.006))
	W = np.einsum("ij,ijk->ik", w / w.sum(1, keepdims=True), wei[i])
	tied = {b[0] for b in spec.get("bind", [])}
	rest = Field([s for s in field.shapes if not s.cut and s.tag not in tied])
	for tag, bone, r in spec.get("bind", []):
		k = sstep(-0.3 * r, r, rest.d(V)) * (field.tag_d(V, tag) < 0.004)
		W = W * (1 - k)[:, None]
		W[:, name.index(bone)] += k
	W[kind == 1] = 0
	W[kind == 1, name.index("head")] = 1
	top = np.argsort(-W, axis=1)[:, :4]
	tw = np.take_along_axis(W, top, 1)
	tw[tw < 0.02] = 0
	tw /= tw.sum(1, keepdims=True)
	# Only the skeleton and its actions are kept of the old file.
	out, views, acc = b"", [], []

	def put(d, ty, comp, box=False):
		nonlocal out
		out += b"\0" * (-len(out) % 4)
		views.append({"buffer": 0, "byteOffset": len(out), "byteLength": d.nbytes})
		x = {"bufferView": len(views) - 1, "componentType": comp, "count": len(d), "type": ty}
		if box:
			x["min"], x["max"] = d.min(0).tolist(), d.max(0).tolist()
		acc.append(x)
		out += d.tobytes()
		return len(acc) - 1
	seen = {}

	def keep(k):
		if k not in seen:
			a = g["accessors"][k]
			seen[k] = put(_read(g, blob, k).copy(), a["type"], a["componentType"], "min" in a)
		return seen[k]
	mi = next(k for k, n in enumerate(g["nodes"]) if n.get("mesh") == body)
	g["nodes"][mi]["mesh"] = 0
	gone = [k for k, n in enumerate(g["nodes"]) if "mesh" in n and k != mi]
	for n in g["nodes"]:
		if "children" in n:
			n["children"] = [c for c in n["children"] if c not in gone]
	for k in gone:
		g["nodes"][k] = {"name": "Unused%d" % k}
	g["scenes"][0]["nodes"] = [k for k in g["scenes"][0]["nodes"] if k not in gone]
	f32 = lambda a: a.astype(np.float32)
	attr = {"POSITION": put(f32(V), "VEC3", 5126, True), "NORMAL": put(f32(norm(N)), "VEC3", 5126), "TEXCOORD_0": put(f32(uv), "VEC2", 5126),
		"COLOR_0": put(f32(C), "VEC4", 5126), "JOINTS_0": put(top.astype(np.uint8), "VEC4", 5121), "WEIGHTS_0": put(f32(tw), "VEC4", 5126)}
	ix = put(F.astype(np.uint32).reshape(-1, 1), "SCALAR", 5125)
	sk = g["skins"][0]
	sk["inverseBindMatrices"] = keep(sk["inverseBindMatrices"])
	want = spec.get("actions")
	g["animations"] = [a for a in g["animations"] if want is None or a["name"] in want]
	for a in g["animations"]:
		for c in a["channels"]:
			nd, s = g["nodes"][c["target"]["node"]], a["samplers"][c["sampler"]]
			most = spec.get("limit", {}).get(nd["name"].split(".")[0])
			if most and c["target"]["path"] == "rotation":
				s["bent"] = put(_limited(_read(g, blob, s["output"]), nd["rotation"], most), "VEC4", 5126)
		for s in a["samplers"]:
			s["input"], s["output"] = keep(s["input"]), s.pop("bent", None) or keep(s["output"])
	g.update(skins=[sk], materials=[{"name": "FurSkin"}], accessors=acc, bufferViews=views, buffers=[{"byteLength": len(out)}],
		meshes=[{"name": "Body", "primitives": [{"attributes": attr, "indices": ix, "material": 0}]}])
	js = json.dumps(g).encode()
	js += b" " * (-len(js) % 4)
	out += b"\0" * (-len(out) % 4)
	with open(os.path.join(OUT, sid + "_skin.glb"), "wb") as fh:
		fh.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(out)))
		fh.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
		fh.write(struct.pack("<II", len(out), 0x004E4942) + out)
