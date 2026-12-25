"""Verdance's own: the mossback, the sand skipper; and the bee."""
import numpy as np

import sculpt as S
from fur import coat, fill, near
from pond import pupil
from sculpt import Ell, Tube, blade, fbm, mix, mirror, noise, norm, rnd, spike, sstep


def _mossback(tuck):
	"""A leathery grazer under a cushion of moss: grass, small flowers and toadstools grow on it."""
	H = S.HEAD
	y0 = 0.0 if not tuck else -0.052
	dome = [
		Ell((0, 0.100 + y0, 0), (0.146, 0.074, 0.186), (0, 0, 0), S.BODY, 0.01), Ell((0, 0.118 + y0, -0.040), (0.110, 0.066, 0.115), (8, 0, 0), S.BODY, 0.04), Ell((0.012, 0.120 + y0, 0.062), (0.112, 0.062, 0.112), (-10, 0, 0), S.BODY, 0.04),
		Ell((0, 0.082 + y0, 0), (0.160, 0.0235, 0.202), (0, 0, 0), S.BODY, 0.025), Ell((0, 0.068 + y0, 0), (0.118, 0.026, 0.155), (0, 0, 0), S.BODY, 0.02),
		Ell((-0.066, 0.146 + y0, 0.014), (0.045, 0.026, 0.056), (0, 0, 24), S.BODY, 0.03), Ell((0.064, 0.148 + y0, -0.052), (0.042, 0.024, 0.046), (0, 0, -22), S.BODY, 0.03),
	]
	rest = []
	if not tuck:
		rest = [Tube([(0, 0.078, -0.150), (0, 0.082, -0.196)], [0.046, 0.041], part=H, k=0.016), Ell((0, 0.084, -0.222), (0.0430, 0.0370, 0.0400), (6, 0, 0), H, 0.018), Ell((0, 0.071, -0.254), (0.0330, 0.0235, 0.0260), (4, 0, 0), H, 0.014),
			Tube([(0, 0.070, 0.180), (0, 0.054, 0.222), (0.003, 0.046, 0.240)], [0.0200, 0.0100, 0.0035], part=S.BODY, k=0.012)]

		def side(x):
			f, b = (S.FR, S.BR) if x > 0 else (S.FL, S.BL)
			out = [Tube([(0.040 * x, 0.108, -0.206), (0.052 * x, 0.122, -0.198)], [0.0110, 0.0065], part=H, k=0.008), Ell((0.0365 * x, 0.0930, -0.2420), (0.0080, 0.0085, 0.0100), (0, 0, 0), H, 0.004, cut=True),
				Ell((0.0100 * x, 0.0800, -0.2790), (0.0036, 0.0030, 0.0040), (0, 0, 0), H, 0.002, cut=True)]
			for part, z in ((f, -0.104), (b, 0.106)):
				out += [Tube([(0.086 * x, 0.078, z), (0.098 * x, 0.044, z - 0.004), (0.100 * x, 0.018, z - 0.006)], [0.040, 0.0320, 0.0310], part=part, k=0.014)]
				out += [Ell(((0.100 + 0.017 * o) * x, 0.0090, z - 0.030 + 0.006 * abs(o)), (0.0095, 0.0092, 0.0110), (0, 0, 0), part, 0.005, tag="toe") for o in (-1, 0, 1)]
			return out
		rest += mirror(side)
	else:
		rest = mirror(lambda x: [Ell((0.082 * x, 0.016, z), (0.030, 0.016, 0.026), (0, 0, 0), S.BODY, 0.008, tag="toe") for z in (-0.122, 0.124)]) + [Ell((0, 0.026, -0.176), (0.040, 0.022, 0.026), (0, 0, 0), S.BODY, 0.008)]
	sh = dome + rest
	only, others = S.Field(dome), S.Field([s for s in rest if not s.cut])

	def moss_at(p, up):
		th = np.arctan2(p[:, 0], -p[:, 2])
		hang = 0.110 + y0 + 0.006 * np.sin(th * 7.0 + 0.4) + 0.034 * (noise(p * (1, 0.4, 1), 30, 5) - 0.5) + 0.014 * np.maximum(np.cos(th), 0) ** 3
		return sstep(hang - 0.004, hang + 0.004, p[:, 1])

	def skin(c):
		p, n = c["p"], c["n"]
		m = moss_at(p, n[:, 1])
		sd, ss = S.seeds_on(c["hv"], c["hf"], lambda q: np.full(len(q), 0.0075), 4)
		i, e, _ = S.cells(p, sd, ss)
		tuft = sstep(0.0, 0.7, e)
		fine = noise(p, 520, 3)
		moss = mix(fill(p, (0.52, 0.58, 0.34)), (0.80, 0.84, 0.52), tuft * (0.4 + 0.6 * rnd(i, 3)))
		moss = mix(moss, (0.90, 0.80, 0.50), sstep(0.62, 0.72, fbm(p, 17, 7)) * 0.6) * (0.72 + 0.5 * fine)[:, None]
		li = sstep(0.66, 0.70, fbm(p, 60, 12)) * sstep(0.07, 0.09, p[:, 1])
		sd2, s2 = S.seeds_on(c["hv"], c["hf"], lambda q: np.where(np.abs(q[:, 1] - 0.080 - y0) < 0.03, 0.0125, 0.0085), 8)
		j, e2, _ = S.cells(p, sd2, s2)
		hide = mix(fill(p, (0.37, 0.31, 0.22)), (0.47, 0.40, 0.29), rnd(j, 1)) * (0.62 + 0.38 * sstep(0.0, 0.30, e2))[:, None]
		w = sstep(-0.004, 0.004, only.d(p) - others.d(p))
		hide = mix(hide, mix(fill(p, (0.40, 0.36, 0.29)), (0.50, 0.44, 0.35), rnd(j, 2)) * (0.70 + 0.30 * sstep(0.0, 0.3, e2))[:, None], w)
		hide = mix(hide, (0.58, 0.60, 0.50), li * (1 - w) * 0.7)
		hide = mix(hide, (0.20, 0.16, 0.12), sstep(0.004, 0.001, c["field"].tag_d(p, "toe")) * sstep(0.014, 0.010, p[:, 1]) * 0.7)
		m = m * (1 - w)
		if not tuck:
			mouth = sstep(0.0018, 0.0005, np.abs(p[:, 1] - 0.0640 - 0.10 * (p[:, 2] + 0.26))) * sstep(-0.236, -0.246, p[:, 2])
			hide = mix(hide, (0.10, 0.08, 0.06), mouth)
			hide = mix(hide, (0.14, 0.11, 0.08), near(p, (0.0365, 0.0930, -0.2420), 0.0095, 0.0120) * 0.8)
		h = m * (0.0040 * tuft + 0.0016 * fine) + (1 - m) * 0.0011 * sstep(0, 0.4, e2)
		return mix(hide, moss, m), m, h
	# What grows on it: a blade's bid tells grass (0-5), a flower's or toadstool's stalk (6), cap (7), petal (8).
	rng = np.random.default_rng(7)
	grow = []
	g = np.pi * (3 - np.sqrt(5))
	c0, r0 = np.array((0, 0.100 + y0, 0)), np.array((0.146, 0.092, 0.186))
	for i in range(420):
		yy = 1 - i / 420 * 0.82
		s = np.sqrt(max(1 - yy * yy, 0))
		u = np.array((s * np.cos(g * i), yy, s * np.sin(g * i)))
		p = c0 + u * r0
		p = only.settle(p[None], 25)[0]
		n = only.grad(p[None])[0]
		if moss_at(p[None], n[None, 1])[0] < 0.6 or rng.random() < 0.25:
			continue
		d = norm(n * 0.8 + (0, 0.55, 0) + rng.normal(0, 0.28, 3))
		grow.append(spike(p - n * 0.002, p + d * rng.uniform(0.010, 0.022), 0.0017, n, S.BODY, int(rng.integers(0, 6))))
	for x, z, h in ((-0.050, -0.060, 0.030), (0.074, 0.030, 0.026), (-0.012, 0.100, 0.030), (0.040, -0.098, 0.024), (-0.088, 0.050, 0.024)):
		p = only.settle(np.array([[x, 0.17 + y0, z]]), 40)[0]
		top = p + (0.004, h * 0.8, -0.002)
		grow.append(spike(p - (0, 0.003, 0), top, 0.0024, (0, 1, 0), S.BODY, 6))
		for k in range(5):
			a = 2 * np.pi * k / 5
			grow.append(blade(top, top + (0.0135 * np.cos(a), 0.0040, 0.0135 * np.sin(a)), 0.0105, (0, 1, 0), S.BODY, 8, 2, tail=0.5, thick=0.0003))

	def grown(c):
		i, t = c["id"], c["t"]
		rgb = mix(fill(c["p"], (0.40, 0.46, 0.26)), (0.86, 0.90, 0.56), t) * (0.8 + 0.06 * np.minimum(i, 5))[:, None]
		rgb = np.where((i == 6)[:, None], (0.42, 0.50, 0.24), rgb)
		return np.where((i == 8)[:, None], mix(fill(c["p"], (0.86, 0.66, 0.20)), (0.93, 0.92, 0.88), sstep(0.15, 0.4, t)), rgb), np.zeros(len(t))
	eyes = [] if tuck else [{"c": (0.0338 * x, 0.0930, -0.2420), "r": (0.0078,) * 3, "turn": (6, -62 * x, 0), "part": H, "segs": 12, "rings": 8} for x in (1, -1)]
	jl = lambda x, z: ((0.092 * x, 0.076, z), 0.016, None)
	return {"id": "mossback_tuck" if tuck else "mossback", "shapes": sh, "voxel": 0.0029, "tris": 1500 if tuck else 2500, "tex": 512, "reach": 0.05, "eyes": eyes, "skin": skin, "eye": pupil((0.16, 0.10, 0.05), 1.4, 0.55), "blades": grow, "blade": grown, "blade_tint": 0.6,
		"focus": lambda p: np.where(p[:, 2] < -0.19, 1.4, 1.0), "joints": {} if tuck else {H: ((0, 0.080, -0.165), 0.025, None), S.FL: jl(-1, -0.104), S.FR: jl(1, -0.104), S.BL: jl(-1, 0.104), S.BR: jl(1, 0.104)}}


def mossback():
	return _mossback(False)


def mossback_tuck():
	return _mossback(True)


def skipper():
	"""A sand skipper: a flat plated back, six long legs in two tripods, eyes on stalks."""
	H = S.HEAD
	sh = [
		Ell((0, 0.0310, 0.002), (0.0400, 0.0105, 0.0490), (0, 0, 0), S.BODY, 0.004), Ell((0, 0.0360, 0.004), (0.0310, 0.0130, 0.0410), (0, 0, 0), S.BODY, 0.012), Ell((0, 0.0265, 0.002), (0.0290, 0.0085, 0.0400), (0, 0, 0), S.BODY, 0.006),
		Tube([(0, 0.0300, -0.040), (0, 0.0295, -0.0535)], [0.0170, 0.0110], part=H, k=0.008, flat=(1.15, 0.72)),
	]
	sh += mirror(lambda x: [Tube([(0.0095 * x, 0.0330, -0.0480), (0.0125 * x, 0.0420, -0.0530), (0.0135 * x, 0.0490, -0.0545)], [0.0031, 0.0022, 0.0026], part=H, k=0.004),
		Tube([(0.0050 * x, 0.0270, -0.0560), (0.0080 * x, 0.0215, -0.0630), (0.0040 * x, 0.0185, -0.0660)], [0.0030, 0.0022, 0.0008], part=H, k=0.002)])
	sh += [Ell((0, 0.0410 - 0.0006 * abs(k), -0.026 + 0.0135 * k), (0.0235 - 0.0016 * abs(k - 1.5), 0.0036, 0.0085), (-14, 0, 0), S.BODY, 0.0016, tag="plate") for k in range(5)]
	hips = {S.FL: (-1, -0.030, -30), S.FR: (1, -0.030, -30), S.FRONT: (-1, -0.004, -2), S.HIND: (1, -0.004, -2), S.BL: (-1, 0.024, 28), S.BR: (1, 0.024, 28)}
	joints = {H: ((0, 0.030, -0.042), 0.008, None)}
	for part, (x, z, a) in hips.items():
		t = np.radians(a)
		d = np.array((np.cos(t) * x, 0, np.sin(t)))
		o = np.array((0.031 * x, 0.030, z))
		P = [o, o + d * 0.030 + (0, 0.0120, 0), o + d * 0.050 + (0, -0.0020, 0), o + d * 0.0610]
		P[3][1] = 0.0006
		sh += [Tube(P[:2], [0.0060, 0.0046], part=part, k=0.003, n=1), Tube(P[1:3], [0.0047, 0.0032], part=part, k=0.0014, n=1), Tube(P[2:], [0.0031, 0.0008], part=part, k=0.0012, n=1, tag="toe")]
		joints[part] = (tuple(o), 0.006, None)

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		sd, ss = S.seeds_on(c["hv"], c["hf"], lambda q: np.full(len(q), 0.0021), 3)
		i, e, _ = S.cells(p, sd, ss)
		ax, z = np.abs(p[:, 0]), p[:, 2]
		rgb = mix(fill(p, (0.86, 0.90, 0.94)), (1.0, 1.0, 1.0), rnd(i, 2))
		body = sstep(0.044, 0.038, ax) * sstep(0.0, 0.3, n[:, 1])
		w = fbm(p, 110, 6)
		rgb = mix(rgb, (0.58, 0.52, 0.48), sstep(0.56, 0.66, w) * body * 0.7)
		seam = sstep(0.0011, 0.0002, np.abs(f.tag_d(p, "plate") - 0.0005)) * body
		rgb = mix(rgb, (0.26, 0.18, 0.13), seam * 0.7)
		rgb = mix(rgb, (0.95, 0.90, 0.80), sstep(-0.1, -0.6, n[:, 1]) * 0.8)
		ring = sstep(0.60, 0.85, 0.5 + 0.5 * np.sin(np.hypot(ax, z) * 620)) * sstep(0.044, 0.050, ax)
		rgb = mix(rgb, (0.60, 0.54, 0.50), ring * 0.75)
		rgb = mix(rgb, (0.24, 0.17, 0.13), sstep(0.008, 0.003, p[:, 1]))
		return rgb * (0.78 + 0.25 * sstep(0, 0.4, e))[:, None], np.full(len(p), 1.0), 0.0004 * sstep(0, 0.5, e) - 0.0006 * seam
	eyes = [{"c": (0.0137 * x, 0.0512, -0.0548), "r": (0.0039, 0.0043, 0.0039), "turn": (0, -30 * x, 0), "part": H, "segs": 10, "rings": 8} for x in (1, -1)]
	return {"id": "skipper", "shapes": sh, "voxel": 0.00105, "tris": 2000, "tex": 512, "reach": 0.012, "eyes": eyes, "skin": skin, "eye": pupil((0.09, 0.07, 0.06), 2.4, 0.4), "joints": joints}


def bee():
	sh = [Ell((0, 0.0002, -0.0010), (0.0046, 0.0044, 0.0050), (0, 0, 0), S.BODY, 0.001), Ell((0, -0.0004, 0.0088), (0.0046, 0.0043, 0.0076), (-8, 0, 0), S.BODY, 0.0012), Ell((0, -0.0006, -0.0078), (0.0034, 0.0032, 0.0028), (0, 0, 0), S.BODY, 0.001)]
	sh += mirror(lambda x: [Tube([(0.0012 * x, 0.0014, -0.0098), (0.0024 * x, 0.0022, -0.0132)], [0.00045, 0.0004], k=0.0004)] + [Tube([(0.0028 * x, -0.0028, z), (0.0056 * x, -0.0040, z + 0.001), (0.0052 * x, -0.0064, z + 0.003)], [0.0006, 0.0005, 0.0004], k=0.0005) for z in (-0.003, 0.0, 0.003)])
	wings = [blade((0.003 * x, 0.0045, -0.002), (0.0155 * x, 0.0066, 0.0034 + 0.004 * k), 0.0064 - 0.0016 * k, (0, 1, 0), S.WING_R if x > 0 else S.WING_L, k, 2, tail=0.5, neck=0.4, thick=0.00012) for x in (1, -1) for k in (0, 1)]

	def skin(c):
		p, z = c["p"], c["p"][:, 2]
		band = sstep(0.35, 0.65, 0.5 + 0.5 * np.cos((z - 0.0040) * 1500)) * sstep(0.0025, 0.0040, z) * sstep(0.0150, 0.0135, z)
		tip = mix(fill(p, (0.12, 0.085, 0.055)), (0.72, 0.46, 0.10), np.maximum(band, sstep(-0.0065, -0.0045, z) * sstep(0.0030, 0.0018, z) * 0.75))
		rgb, h = coat(c, np.tile((0, 0.2, 1.0), (len(p), 1)), 0.0016, 0.00022, tip, tip * 0.55)
		return rgb, np.zeros(len(p)), h

	def wing(c):
		vein = sstep(0.7, 0.9, 0.5 + 0.5 * np.sin(c["a"] * 9 + c["t"] * 4))
		return mix(fill(c["p"], (0.62, 0.64, 0.64)), (0.30, 0.25, 0.20), vein * 0.12), np.zeros(len(c["t"]))
	eyes = [{"c": (0.0026 * x, 0.0002, -0.0088), "r": (0.0014, 0.0021, 0.0017), "part": S.BODY, "segs": 8, "rings": 6} for x in (1, -1)]
	return {"id": "bee", "shapes": sh, "voxel": 0.00038, "tris": 560, "tex": 128, "reach": 0.003, "eyes": eyes, "skin": skin, "eye": pupil((0.05, 0.04, 0.04)), "blades": wings, "blade": wing,
		"joints": {S.WING_L: ((-0.003, 0.005, -0.003), 0.002, None), S.WING_R: ((0.003, 0.005, -0.003), 0.002, None)}}


SPECS = {f.__name__: f for f in (mossback, mossback_tuck, skipper, bee)}
