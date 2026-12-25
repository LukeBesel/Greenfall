"""Frog, turtles, hedgehog and seal."""
import numpy as np

import sculpt as S
from fur import coat, fill, near
from reptiles import shell_skin
from sculpt import Ell, Tube, fbm, mix, mirror, noise, norm, rnd, spike, sstep


def pupil(iris, wide=1.0, size=0.55):
	"""An eye with a slit lying down (wide > 1) or a round pupil."""
	def eye(c):
		u = c["u"]
		r = np.hypot(u[:, 0] / wide, u[:, 1])
		rgb = mix(fill(u, iris), np.array(iris) * 0.45, noise(u, 8, 3) * 0.7)
		rgb = mix(rgb, (0.015, 0.012, 0.012), sstep(size + 0.06, size, r))
		return mix(rgb, (0.05, 0.045, 0.035), sstep(0.35, 0.1, -u[:, 2]))
	return eye


def frog():
	H, F = S.HIND, S.FRONT
	sh = [
		Ell((0, 0.037, 0.018), (0.040, 0.029, 0.052), (20, 0, 0), S.BODY, 0.02),
		Ell((0, 0.047, -0.020), (0.037, 0.028, 0.040), (16, 0, 0), S.BODY, 0.03),
		Ell((0, 0.054, -0.047), (0.034, 0.0185, 0.031), (10, 0, 0), S.BODY, 0.015),
		Ell((0, 0.0400, -0.040), (0.030, 0.0150, 0.028), (6, 0, 0), S.BODY, 0.012),
	]

	def side(x):
		ft, hd = (0.070, 0.0045, 0.012), (0.052, 0.0050, -0.050)
		return [
			Ell((0.0215 * x, 0.0705, -0.0440), (0.0110, 0.0095, 0.0125), (0, 0, 0), S.BODY, 0.006),
			Tube([(0.024 * x, 0.030, 0.050), (0.052 * x, 0.034, 0.030), (0.071 * x, 0.030, 0.006)], [0.0185, 0.0165, 0.0095], part=H, k=0.008),
			Tube([(0.071 * x, 0.030, 0.006), (0.066 * x, 0.020, 0.036), (0.053 * x, 0.011, 0.058)], [0.0095, 0.0100, 0.0058], part=H, k=0.005),
			Tube([(0.053 * x, 0.010, 0.058), (0.062 * x, 0.0060, 0.034), (ft[0] * x, ft[1], ft[2])], [0.0062, 0.0055, 0.0055], part=H, k=0.004),
			*[Tube([(ft[0] * x, ft[1], ft[2]), ((ft[0] + dx * 0.55) * x, 0.0042, ft[2] + dz * 0.55), ((ft[0] + dx) * x, 0.0028, ft[2] + dz)], [0.0040, 0.0026, 0.0032], part=H, k=0.003, n=3) for dx, dz in ((-0.006, -0.026), (0.008, -0.034), (0.020, -0.026), (0.024, -0.012))],
			Tube([(0.030 * x, 0.036, -0.030), (0.052 * x, 0.024, -0.022), (hd[0] * x, hd[1] + 0.002, hd[2])], [0.0125, 0.0085, 0.0060], part=F, k=0.007),
			*[Tube([(hd[0] * x, hd[1], hd[2]), ((hd[0] + dx) * x, 0.0028, hd[2] + dz)], [0.0038, 0.0027], part=F, k=0.0025) for dx, dz in ((-0.013, -0.010), (-0.004, -0.018), (0.008, -0.016), (0.015, -0.006))],
		]
	sh += mirror(side)

	def skin(c):
		p, n = c["p"], c["n"]
		ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
		sd, ss = S.seeds_on(c["hv"], c["hf"], lambda q: 0.0022 + 0.0022 * noise(q, 90, 3), 5)
		i, e, _ = S.cells(p, sd, ss)
		rgb = mix(fill(p, (0.21, 0.25, 0.10)), (0.29, 0.31, 0.13), fbm(p, 40, 2))
		w = fbm(p, 62, 11)
		spot = sstep(0.57, 0.62, w) * sstep(0.0, 0.3, n[:, 1])
		rgb = mix(rgb, (0.10, 0.11, 0.045), spot * 0.9)
		rgb = mix(rgb, (0.42, 0.45, 0.17), sstep(0.05, 0.0, np.abs(w - 0.545)) * 0.5 * sstep(0.0, 0.3, n[:, 1]))
		legs = sstep(0.036, 0.042, ax)
		bars = sstep(0.55, 0.8, 0.5 + 0.5 * np.sin((ax + z * 0.6) * 420))
		rgb = mix(rgb, (0.11, 0.12, 0.05), bars * legs * sstep(0.012, 0.018, y) * 0.75)
		line = 0.0205 + 0.006 * sstep(-0.03, 0.02, z) - 0.010 * sstep(0.02, 0.06, z)
		fold = sstep(0.0030, 0.0012, np.abs(ax - line)) * sstep(-0.030, -0.022, z) * sstep(0.056, 0.045, z) * sstep(0.1, 0.4, n[:, 1])
		rgb = mix(rgb, (0.46, 0.43, 0.17), fold * 0.8)
		belly = sstep(0.0, -0.5, n[:, 1]) * (1 - legs)
		belly = np.maximum(belly, sstep(0.0455, 0.0435, y + 0.10 * (z + 0.05)) * sstep(-0.010, -0.030, z) * (1 - legs))
		rgb = mix(rgb, (0.62, 0.60, 0.42), belly * 0.9)
		mask = near(p, (0.0310, 0.0560, -0.0260), 0.0070, 0.0095)
		rgb = mix(rgb, (0.16, 0.10, 0.05), mask * 0.9)
		mouth = sstep(0.0011, 0.0003, np.abs(y - 0.0462 + 0.10 * (z + 0.05))) * sstep(-0.016, -0.026, z) * sstep(0.040, 0.034, ax)
		rgb = mix(rgb, (0.08, 0.07, 0.04), mouth * 0.9)
		nost = near(p, (0.0068, 0.0610, -0.0755), 0.0010, 0.0022)
		rgb = mix(rgb, (0.04, 0.04, 0.03), nost)
		rgb = rgb * (0.86 + 0.2 * sstep(0.0, 0.4, e))[:, None]
		return rgb, np.full(len(p), 0.6), 0.0005 * sstep(0.0, 0.5, e) * (0.4 + rnd(i, 3)) + 0.0011 * fold - 0.0009 * mouth
	eyes = [{"c": (0.0245 * x, 0.0725, -0.0460), "r": (0.0092,) * 3, "turn": (10, -62 * x, 0), "part": S.BODY, "segs": 14, "rings": 10} for x in (1, -1)]
	return {"id": "frog", "shapes": sh, "voxel": 0.00115, "tris": 2600, "tex": 512, "reach": 0.02, "eyes": eyes, "skin": skin, "eye": pupil((0.55, 0.40, 0.10), 1.6, 0.42), "gloss": 0.45,
		"focus": lambda p: np.where(p[:, 2] < -0.03, 1.4, 1.0),
		"joints": {H: ((0, 0.036, 0.045), 0.008, None), F: ((0, 0.036, -0.034), 0.008, None)}}


def _turtle_skin(shape, stripe, base, scale, off, hide):
	"""shell_skin was made for the tortoise: `scale` and `off` bring this shell into its measures."""
	def skin(c):
		p, n = c["p"], c["n"]
		q = p * scale + off
		a, ha = shell_skin(c, q, n)
		lum = a @ (0.3, 0.6, 0.1)
		a = mix(np.array(shape[0]) * (lum / 0.36)[:, None], shape[1], sstep(0.60, 0.72, fbm(p * (1, 1, 0.5), 7.0 / np.ptp(c["hv"][:, 2]) * 3, 6)) * 0.45)
		sd, ss = S.seeds_on(c["hv"], c["hf"], lambda v: np.full(len(v), hide), 7)
		i, e, _ = S.cells(p, sd, ss)
		b = base(p, n, i, e)
		return a, b, ha / scale[0], hide * 0.10 * sstep(0, 0.4, e)
	return skin


def turtle():
	"""The pond's slider: a low olive shell, yellow stripes, a red mark behind the eye."""
	H = S.HEAD
	sh = [
		Ell((0, 0.060, 0.015), (0.142, 0.066, 0.188), (0, 0, 0), S.BODY, 0.01),
		Ell((0, 0.050, 0.015), (0.160, 0.022, 0.204), (0, 0, 0), S.BODY, 0.03),
		Ell((0, 0.030, 0.015), (0.120, 0.022, 0.165), (0, 0, 0), S.BODY, 0.02),
		Tube([(0, 0.046, -0.150), (0, 0.062, -0.215), (0, 0.074, -0.252)], [0.034, 0.0285, 0.0270], part=H, k=0.010),
		Ell((0, 0.0790, -0.2760), (0.0325, 0.0275, 0.0390), (6, 0, 0), H, 0.018),
		Ell((0, 0.0740, -0.3040), (0.0200, 0.0180, 0.0210), (4, 0, 0), H, 0.014),
		Tube([(0, 0.040, 0.190), (0.006, 0.034, 0.235), (0.010, 0.032, 0.268)], [0.0150, 0.0080, 0.0025], part=S.TAIL, k=0.006),
	]

	def legs(x):
		f, b = (S.FR, S.BR) if x > 0 else (S.FL, S.BL)
		out = [Tube([(0.095 * x, 0.040, -0.115), (0.150 * x, 0.036, -0.150)], [0.030, 0.0270], part=f, k=0.010),
			Tube([(0.150 * x, 0.036, -0.150), (0.196 * x, 0.028, -0.178)], [0.027, 0.0330], part=f, k=0.012, flat=(1.0, 0.38)),
			Tube([(0.090 * x, 0.038, 0.130), (0.135 * x, 0.034, 0.175)], [0.032, 0.0280], part=b, k=0.010),
			Tube([(0.135 * x, 0.034, 0.175), (0.172 * x, 0.028, 0.222)], [0.028, 0.0360], part=b, k=0.012, flat=(1.0, 0.36))]
		for k in range(4):
			o = (k - 1.5) * 0.30
			d = np.array((np.cos(0.55 + o), 0, -np.sin(0.55 + o)))
			e = np.array((np.cos(-0.90 - o), 0, -np.sin(-0.90 - o)))
			out.append(Tube([np.array((0.196, 0.028, -0.178)) * (x, 1, 1) + d * (x, 1, 1) * 0.018, np.array((0.196, 0.024, -0.178)) * (x, 1, 1) + d * (x, 1, 1) * 0.052], [0.0085, 0.0025], part=f, k=0.007))
			out.append(Tube([np.array((0.172, 0.028, 0.222)) * (x, 1, 1) + e * (x, 1, 1) * 0.018, np.array((0.172, 0.024, 0.222)) * (x, 1, 1) + e * (x, 1, 1) * 0.055], [0.0085, 0.0025], part=b, k=0.007))
		return out
	sh += mirror(legs)
	sh += mirror(lambda x: [Ell((0.0300 * x, 0.0850, -0.2870), (0.0070, 0.0080, 0.0095), (0, 0, 0), H, 0.004, cut=True)])
	yellow = (0.62, 0.55, 0.17)

	def hide(p, n, i, e):
		ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
		rgb = fill(p, (0.17, 0.21, 0.12)) * (0.85 + 0.3 * rnd(i, 2))[:, None]
		phi = np.arctan2(y - np.interp(z, (-0.30, -0.25, -0.15), (0.077, 0.074, 0.046)), ax)
		neck = sstep(-0.14, -0.17, z)
		st = sstep(0.62, 0.85, 0.5 + 0.5 * np.cos(phi * 7.5 + 0.7))
		rgb = mix(rgb, yellow, st * neck)
		limb = sstep(0.62, 0.86, 0.5 + 0.5 * np.sin((np.abs(z) - 0.75 * ax) * 230)) * sstep(0.10, 0.12, ax)
		rgb = mix(rgb, yellow, limb * 0.85)
		red = sstep(1.0, 0.75, np.hypot((y - 0.085) / 0.0075, (z + 0.257) / 0.0190)) * sstep(0.015, 0.02, ax)
		rgb = mix(rgb, (0.58, 0.10, 0.05), red)
		mouth = sstep(0.0018, 0.0005, np.abs(y - 0.0700 - 0.12 * (z + 0.31))) * sstep(-0.272, -0.282, z)
		rgb = mix(rgb, (0.05, 0.05, 0.04), mouth)
		return mix(rgb, (0.05, 0.05, 0.04), near(p, (0.0055, 0.0800, -0.3235), 0.0012, 0.0032)) * (0.8 + 0.2 * sstep(0, 0.35, e))[:, None]
	shell_of = _turtle_skin(((0.23, 0.24, 0.13), (0.50, 0.44, 0.16)), None, hide, np.array((0.69, 1.25, 0.70)), np.array((0, 0.005, -0.006)), 0.0052)
	only, rest = S.Field(sh[:3]), S.Field([s for s in sh[3:] if not s.cut])

	def skin(c):
		a, b, ha, hb = shell_of(c)
		w = sstep(-0.003, 0.003, only.d(c["p"]) - rest.d(c["p"]))
		under = sstep(0.034, 0.026, c["p"][:, 1]) * sstep(-0.3, -0.8, c["n"][:, 1])
		a = mix(a, (0.58, 0.50, 0.20), under * 0.9)
		return mix(a, b, w), np.zeros(len(w)), ha * (1 - w) + hb * w
	eyes = [{"c": (0.0270 * x, 0.0850, -0.2870), "r": (0.0078,) * 3, "turn": (6, -66 * x, 0), "part": H, "segs": 12, "rings": 8} for x in (1, -1)]
	return {"id": "turtle", "shapes": sh, "voxel": 0.0026, "tris": 2700, "tex": 512, "reach": 0.04, "eyes": eyes, "skin": skin, "eye": pupil((0.50, 0.50, 0.16), 1.0, 0.5), "gloss": 0.4,
		"focus": lambda p: np.where(p[:, 2] < -0.22, 1.5, np.where(p[:, 1] < 0.035, 0.7, 1.0)),
		"joints": {H: ((0, 0.046, -0.170), 0.02, None), S.TAIL: ((0, 0.040, 0.195), 0.015, None), S.FL: ((-0.105, 0.040, -0.120), 0.02, None), S.FR: ((0.105, 0.040, -0.120), 0.02, None),
			S.BL: ((-0.100, 0.038, 0.140), 0.02, None), S.BR: ((0.100, 0.038, 0.140), 0.02, None)}}


# ----------------------------------------------------------------------------------- hedgehog
def _quills(c, r, spots, low, face, length, lean, seed=4):
	"""Spikes over an ellipsoid: spots tries, none under `low` (share of its height) or on the face."""
	rng = np.random.default_rng(seed)
	out = []
	g = np.pi * (3 - np.sqrt(5))
	c, r = np.array(c), np.array(r)
	for i in range(spots):
		y = 1 - 2 * (i + 0.5) / spots
		if y < low:
			continue
		a = g * i
		s = np.sqrt(1 - y * y)
		u = np.array((s * np.cos(a), y, s * np.sin(a)))
		if face(u):
			continue
		n = norm(u / r)
		d = norm(n + np.array(lean) + rng.normal(0, 0.16, 3))
		p = c + u * r
		ln = length * rng.uniform(0.8, 1.15)
		out.append(spike(p - n * 0.003, p + d * ln, length * 0.075, n, S.BODY, int(rng.integers(0, 9))))
	return out


def _quill_paint(c):
	t = c["t"]
	rgb = mix(fill(t[:, None] * (1, 1, 1), (0.36, 0.28, 0.20)), (0.10, 0.07, 0.05), sstep(0.25, 0.45, t))
	rgb = mix(rgb, (0.70, 0.60, 0.46), sstep(0.68, 0.80, t))
	return rgb * (0.82 + 0.04 * c["id"])[:, None], np.zeros(len(t))


def hedgehog():
	H = S.HEAD
	sh = [
		Ell((0, 0.072, 0.040), (0.068, 0.060, 0.090), (0, 0, 0), S.BODY, 0.02),
		Ell((0, 0.058, 0.030), (0.064, 0.040, 0.092), (0, 0, 0), S.BODY, 0.02),
		Tube([(0, 0.066, -0.040), (0, 0.060, -0.082)], [0.047, 0.037], part=H, k=0.020),
		Ell((0, 0.056, -0.100), (0.0320, 0.0290, 0.0360), (6, 0, 0), H, 0.015),
		Tube([(0, 0.050, -0.118), (0, 0.045, -0.150), (0, 0.046, -0.168)], [0.0190, 0.0100, 0.0066], part=H, k=0.012),
		Ell((0, 0.0475, -0.1725), (0.0068, 0.0060, 0.0062), (0, 0, 0), H, 0.002, tag="nose"),
	]

	def side(x):
		f, b = (S.FR, S.BR) if x > 0 else (S.FL, S.BL)
		return [
			Ell((0.0265 * x, 0.0785, -0.0800), (0.0105, 0.0125, 0.0055), (-14, -24 * x, 0), H, 0.004, tag="ear"),
			Ell((0.0275 * x, 0.0785, -0.0862), (0.0072, 0.0088, 0.0040), (-14, -24 * x, 0), H, 0.003, cut=True),
			Tube([(0.036 * x, 0.050, -0.030), (0.040 * x, 0.026, -0.040), (0.040 * x, 0.010, -0.052)], [0.0190, 0.0120, 0.0095], part=f, k=0.010),
			*[Tube([(0.040 * x, 0.0070, -0.055), ((0.040 + o) * x, 0.0035, -0.071)], [0.0056, 0.0018], part=f, k=0.003) for o in (-0.007, 0.0, 0.007)],
			Tube([(0.040 * x, 0.048, 0.080), (0.045 * x, 0.024, 0.084), (0.045 * x, 0.010, 0.074)], [0.0220, 0.0130, 0.0100], part=b, k=0.010),
			*[Tube([(0.045 * x, 0.0070, 0.070), ((0.045 + o) * x, 0.0035, 0.052)], [0.0058, 0.0018], part=b, k=0.003) for o in (-0.007, 0.0, 0.007)],
		]
	sh += mirror(side)
	at = (0.0205, 0.0640, -0.1195)

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		y, z = p[:, 1], p[:, 2]
		m = len(p)
		flow = norm(np.stack([p[:, 0] * 6, np.full(m, -0.5), np.ones(m)], -1) + 0.4 * np.stack([noise(p, 70, 31) - 0.5, noise(p, 70, 32) - 0.5, noise(p, 70, 33) - 0.5], -1))
		tip = mix(fill(p, (0.50, 0.39, 0.27)), (0.36, 0.26, 0.17), sstep(-0.105, -0.150, z) * 0.8)
		tip = mix(tip, (0.62, 0.52, 0.39), sstep(-0.050, -0.075, z) * sstep(-0.128, -0.105, z) * 0.6)
		tip = mix(tip, (0.20, 0.14, 0.09), near(p, at, 0.0065, 0.0140) * 0.8)
		back = sstep(0.045, 0.060, y) * sstep(-0.075, -0.060, z)
		tip = mix(tip, mix(fill(p, (0.12, 0.09, 0.07)), (0.48, 0.38, 0.27), sstep(0.55, 0.75, noise(p * (1, 1, 0.3), 420, 6))), back)
		tip = mix(tip, (0.26, 0.19, 0.14), sstep(0.022, 0.012, y))
		rgb, h = coat(c, flow, 0.010, 0.0013, tip, tip * 0.5)
		rgb = mix(rgb, (0.045, 0.04, 0.04), sstep(0.0012, 0.0002, f.tag_d(p, "nose")))
		return rgb, np.zeros(m), h
	eyes = [{"c": (at[0] * x, at[1], at[2]), "r": (0.0052,) * 3, "turn": (8, -60 * x, 0), "part": H, "segs": 12, "rings": 8} for x in (1, -1)]
	qs = _quills((0, 0.066, 0.030), (0.066, 0.062, 0.102), 1050, -0.02, lambda u: u[2] < -0.86 and u[1] < 0.42, 0.033, (0, 0.05, 0.85))
	return {"id": "hedgehog", "shapes": sh, "voxel": 0.0017, "tris": 1700, "tex": 512, "reach": 0.03, "eyes": eyes, "skin": skin, "eye": pupil((0.10, 0.06, 0.04)), "blades": qs, "blade_focus": 0.5, "blade": _quill_paint,
		"focus": lambda p: np.where(p[:, 2] < -0.07, 1.6, 0.8),
		"joints": {H: ((0, 0.066, -0.060), 0.02, None), S.FL: ((-0.038, 0.048, -0.032), 0.010, None), S.FR: ((0.038, 0.048, -0.032), 0.010, None), S.BL: ((-0.042, 0.046, 0.080), 0.010, None), S.BR: ((0.042, 0.046, 0.080), 0.010, None)}}


def hedgehog_tuck():
	"""Rolled up: a ball of spikes, the nose just showing."""
	sh = [Ell((0, 0.066, 0), (0.074, 0.066, 0.080), (0, 0, 0), S.BODY, 0.01), Ell((0, 0.030, -0.060), (0.026, 0.020, 0.024), (0, 0, 0), S.BODY, 0.010), Ell((0, 0.024, -0.083), (0.0062, 0.0056, 0.0056), (0, 0, 0), S.BODY, 0.003, tag="nose")]

	def skin(c):
		p = c["p"]
		tip = mix(fill(p, (0.20, 0.15, 0.11)), (0.46, 0.35, 0.24), sstep(0.052, 0.040, p[:, 1]) * sstep(-0.040, -0.060, p[:, 2]))
		rgb, h = coat(c, np.tile((0.0, 0.3, 1.0), (len(p), 1)), 0.010, 0.0013, tip, tip * 0.5)
		return mix(rgb, (0.045, 0.04, 0.04), sstep(0.0012, 0.0002, c["field"].tag_d(p, "nose"))), np.zeros(len(p)), h
	qs = _quills((0, 0.066, 0), (0.072, 0.064, 0.078), 700, -0.70, lambda u: u[2] < -0.62 and u[1] < -0.28, 0.033, (0, 0.15, 0.45))
	return {"id": "hedgehog_tuck", "shapes": sh, "voxel": 0.0019, "tris": 900, "tex": 512, "reach": 0.03, "skin": skin, "eye": pupil((0.1, 0.1, 0.1)), "blades": qs, "blade_focus": 0.5, "blade": _quill_paint, "joints": {}}


# ----------------------------------------------------------------------------------- harbour seal
def seal():
	H, X = S.HEAD, S.FLEX
	sh = [
		Tube([(0, 0.215, -0.270), (0, 0.180, -0.080), (0, 0.160, 0.160), (0, 0.120, 0.400), (0, 0.090, 0.590)], [0.120, 0.172, 0.160, 0.108, 0.050], part=X, k=0.04, flat=(1.10, 0.92), n=14),
		Tube([(0, 0.235, -0.280), (0, 0.320, -0.390), (0, 0.375, -0.440)], [0.115, 0.086, 0.078], part=H, k=0.05),
		Ell((0, 0.395, -0.475), (0.0860, 0.0830, 0.0960), (4, 0, 0), H, 0.03),
		Ell((0, 0.372, -0.565), (0.0480, 0.0400, 0.0520), (6, 0, 0), H, 0.03),
	]

	def side(x):
		return [
			Ell((0.0240 * x, 0.3640, -0.5880), (0.0290, 0.0250, 0.0300), (0, 0, 0), H, 0.012),
			Ell((0.0610 * x, 0.4100, -0.5270), (0.0170, 0.0190, 0.0200), (0, 0, 0), H, 0.010, cut=True),
			Tube([(0.120 * x, 0.130, -0.200), (0.190 * x, 0.060, -0.170), (0.235 * x, 0.024, -0.100)], [0.058, 0.058, 0.040], part=S.FRONT, k=0.03, flat=(1.0, 0.34), up=(0.5 * x, 1, 0)),
			*[Tube([(0.215 * x, 0.028, -0.150 + o * 0.028), ((0.255 - 0.006 * o) * x, 0.013, -0.100 + o * 0.030)], [0.0150, 0.0070], part=S.FRONT, k=0.012) for o in range(4)],
			Tube([(0.020 * x, 0.085, 0.580), (0.060 * x, 0.080, 0.670), (0.100 * x, 0.085, 0.750)], [0.036, 0.046, 0.030], part=S.TAIL, k=0.02, flat=(1.0, 0.36), up=(0.6 * x, 1, 0)),
			*[Tube([((0.066 + 0.016 * o) * x, 0.082, 0.700), ((0.074 + 0.026 * o) * x, 0.084, 0.790 - 0.012 * o)], [0.0140, 0.0060], part=S.TAIL, k=0.010) for o in range(3)],
		]
	sh += mirror(side)
	at = (0.0560, 0.4100, -0.5280)

	def skin(c):
		p, n = c["p"], c["n"]
		m = len(p)
		up = n[:, 1]
		flow = norm(np.stack([p[:, 0], np.full(m, -0.25), np.ones(m)], -1))
		tip = mix(fill(p, (0.66, 0.66, 0.65)), (0.50, 0.50, 0.50), sstep(-0.2, 0.9, up))
		w = fbm(p, 21, 5)
		big = sstep(0.56, 0.62, w)
		ring = sstep(0.05, 0.0, np.abs(w - 0.53))
		small = sstep(0.62, 0.68, fbm(p, 48, 9))
		tip = mix(tip, (0.80, 0.80, 0.78), ring * 0.5)
		tip = mix(tip, (0.17, 0.17, 0.18), np.maximum(big, small) * (0.45 + 0.45 * sstep(-0.7, 0.3, up)))
		face = near(p, (0, 0.366, -0.600), 0.030, 0.070)
		tip = mix(tip, (0.70, 0.69, 0.66), face * 0.7)
		rgb, h = coat(c, flow, 0.030, 0.0034, tip, tip * 0.72, 0.6)
		tear = near(p, at, 0.017, 0.027)
		rgb = mix(rgb, (0.10, 0.10, 0.10), tear * 0.8)
		nose = near(p, (0, 0.3850, -0.6120), 0.0120, 0.0170)
		rgb = mix(rgb, (0.07, 0.065, 0.07), nose)
		cleft = sstep(0.0035, 0.001, np.abs(p[:, 0])) * sstep(0.380, 0.372, p[:, 1]) * sstep(0.345, 0.350, p[:, 1]) * sstep(-0.585, -0.595, p[:, 2])
		mouth = sstep(0.0035, 0.001, np.abs(p[:, 1] - 0.3480 - 0.25 * (np.abs(p[:, 0]) - 0.02))) * sstep(-0.555, -0.575, p[:, 2])
		dots = near(p, (0.030, 0.362, -0.606), 0.010, 0.020) * sstep(0.62, 0.72, noise(p, 170, 3))
		rgb = mix(rgb, (0.08, 0.07, 0.07), np.maximum(np.maximum(cleft, mouth) * 0.9, dots * 0.8))
		return rgb, np.full(m, 0.75), h * (1 - nose) - 0.003 * np.maximum(cleft, mouth)
	eyes = [{"c": (at[0] * x, at[1], at[2]), "r": (0.0190,) * 3, "turn": (6, -50 * x, 0), "part": H, "segs": 16, "rings": 10} for x in (1, -1)]
	return {"id": "seal", "shapes": sh, "voxel": 0.0068, "tris": 3300, "tex": 512, "reach": 0.10, "eyes": eyes, "skin": skin, "eye": pupil((0.07, 0.05, 0.045), 1.0, 0.7), "gloss": 0.35,
		"focus": lambda p: np.where(p[:, 2] < -0.40, 1.6, 1.0),
		"joints": {H: ((0, 0.250, -0.300), 0.07, None), S.FRONT: ((0, 0.120, -0.210), 0.03, None), S.TAIL: ((0, 0.100, 0.580), 0.03, None)}, "whole": (X, (0, 0.150, -0.100))}


SPECS = {"frog": frog, "turtle": turtle, "hedgehog": hedgehog, "hedgehog_tuck": hedgehog_tuck, "seal": seal}
