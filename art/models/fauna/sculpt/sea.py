"""Swimmers: dolphin, eagle ray, sea turtle, reef fish and the pond's fish."""
import numpy as np

import sculpt as S
from fur import fill, near
from pond import _turtle_skin, pupil
from sculpt import Ell, Tube, blade, fbm, mix, mirror, noise, rnd, sstep


def _fin_rays(col, tip, tint=0.0):
	def paint(c):
		t, a = c["t"], c["a"]
		ray = 0.5 + 0.5 * np.sin(a * 24)
		return mix(fill(c["p"], col), tip, sstep(0.55, 1.0, t))* (0.82 + 0.2 * ray)[:, None], ray * 0.0004
	return paint


def fish():
	"""A trout-like fish; its species' coat colours the back."""
	X = S.FLEX
	sh = [Tube([(0, 0.002, -0.124), (0, 0.003, -0.095), (0, 0.001, -0.035), (0, 0.001, 0.040), (0, 0.002, 0.110), (0, 0.002, 0.132)], [0.0085, 0.0215, 0.0330, 0.0290, 0.0125, 0.0100], part=X, k=0.01, flat=(0.66, 1.05), n=14),
		Ell((0, -0.0065, -0.118), (0.0085, 0.0058, 0.0135), (-8, 0, 0), X, 0.004)]
	pt = 0.0009
	fins = [blade((0, 0.003, 0.122), (0, 0.040, 0.176), 0.034, (1, 0, 0), X, 1, 3, tail=0.3, neck=0.5, thick=pt), blade((0, 0.001, 0.122), (0, -0.036, 0.176), 0.034, (1, 0, 0), X, 1, 3, tail=0.3, neck=0.5, thick=pt),
		blade((0, 0.026, 0.000), (0, 0.058, 0.026), 0.036, (1, 0, 0), X, 2, 3, tail=0.4, neck=0.9, thick=pt), blade((0, 0.016, 0.082), (0, 0.030, 0.098), 0.012, (1, 0, 0), X, 2, 2, thick=pt),
		blade((0, -0.018, 0.066), (0, -0.040, 0.086), 0.026, (1, 0, 0), X, 2, 3, neck=0.9, thick=pt)]
	fins += [blade((0.016 * x, -0.012, -0.070), (0.040 * x, -0.026, -0.034), 0.020, (0.3 * x, 1, 0.3), X, 2, 3, thick=pt) for x in (1, -1)]

	def skin(c):
		p, n = c["p"], c["n"]
		y, z = p[:, 1], p[:, 2]
		e, q, i = S.scallop(z * 190, y * 150 + 0.3 * np.sin(z * 30), 2)
		body = sstep(-0.086, -0.078, z)
		rgb = mix(fill(p, (0.78, 0.76, 0.70)), (0.88, 0.88, 0.86), sstep(-0.004, 0.012, y))
		rgb = rgb * (0.86 + 0.2 * i * body)[:, None] * (1 - 0.25 * body * sstep(0.25, 0.0, e))[:, None]
		spot = sstep(0.62, 0.70, noise(p * (0.3, 1, 1), 120, 4)) * sstep(-0.004, 0.008, y)
		rgb = mix(rgb, (0.16, 0.14, 0.12), spot * 0.85)
		pink = sstep(0.0060, 0.0015, np.abs(y - 0.002)) * body
		rgb = mix(rgb, (0.74, 0.38, 0.34), pink * 0.5)
		gill = sstep(0.0022, 0.0006, np.abs(z + 0.080 - 14.0 * np.square(y))) * sstep(0.022, 0.018, np.abs(y))
		mouth = sstep(0.0011, 0.0003, np.abs(y + 0.0030 + 0.10 * (z + 0.13))) * sstep(-0.108, -0.114, z)
		rgb = mix(rgb, (0.07, 0.06, 0.05), np.maximum(gill * 0.7, mouth))
		return rgb, 0.25 + 0.75 * sstep(-0.010, 0.010, y), 0.0004 * sstep(1, 0, e) * body - 0.0008 * gill
	eyes = [{"c": (0.0122 * x, 0.0070, -0.1040), "r": (0.0052,) * 3, "turn": (0, -76 * x, 0), "part": X, "segs": 10, "rings": 7} for x in (1, -1)]
	return {"id": "fish", "shapes": sh, "voxel": 0.0014, "tris": 1100, "tex": 256, "reach": 0.02, "eyes": eyes, "skin": skin, "eye": pupil((0.42, 0.36, 0.20), 1.0, 0.62), "gloss": 0.7, "blades": fins, "blade": _fin_rays((0.62, 0.58, 0.50), (0.50, 0.42, 0.34)), "blade_tint": 0.8,
		"joints": {}, "whole": (X, (0, 0, -0.060))}


def reef_fish():
	"""A butterflyfish: a tall thin disc, yellow and white, black bars."""
	X = S.FLEX
	sh = [Ell((0, 0.000, 0.012), (0.0180, 0.0560, 0.0660), (0, 0, 0), X, 0.01), Ell((0, -0.002, -0.044), (0.0150, 0.0330, 0.0400), (0, 0, 0), X, 0.02),
		Tube([(0, -0.006, -0.066), (0, -0.010, -0.098), (0, -0.0110, -0.114)], [0.0130, 0.0066, 0.0040], part=X, k=0.012, flat=(0.8, 1.1)),
		Tube([(0, 0.000, 0.066), (0, 0.000, 0.094)], [0.0150, 0.0115], part=X, k=0.014, flat=(0.55, 1.0)),
		# the long fins above and below are part of the disc
		Tube([(0, 0.046, -0.022), (0, 0.066, 0.020), (0, 0.056, 0.066), (0, 0.034, 0.088)], [0.0080, 0.0150, 0.0165, 0.0060], part=X, k=0.012, flat=(0.24, 1.0), up=(0, 1, 0)),
		Tube([(0, -0.048, 0.010), (0, -0.062, 0.040), (0, -0.050, 0.072), (0, -0.032, 0.088)], [0.0070, 0.0135, 0.0150, 0.0060], part=X, k=0.012, flat=(0.24, 1.0), up=(0, 1, 0))]
	fins = [blade((0, 0.0, 0.086), (0, 0.004 * s, 0.142), 0.052, (1, 0, 0), X, 1, 3, tail=0.18, neck=0.4, thick=0.0008) for s in (1,)]
	fins += [blade((0.0155 * x, -0.012, -0.026), (0.036 * x, -0.018, 0.012), 0.024, (0.6 * x, 0.6, 0.5), X, 2, 3, thick=0.0008) for x in (1, -1)]

	def skin(c):
		p = c["p"]
		y, z = p[:, 1], p[:, 2]
		e, q, i = S.scallop(z * 150, y * 120, 2)
		rgb = mix(fill(p, (0.76, 0.75, 0.70)), (0.80, 0.58, 0.10), np.maximum(sstep(0.024, 0.060, z + 0.25 * np.abs(y)), sstep(0.040, 0.058, np.abs(y))))
		chev = sstep(0.55, 0.85, 0.5 + 0.5 * np.sin((z - np.abs(y - 0.004) * 0.85) * 520)) * sstep(-0.034, -0.026, z) * sstep(0.044, 0.036, np.abs(y))
		rgb = mix(rgb, (0.50, 0.42, 0.30), chev * 0.6)
		bar = lambda at, w, lean=0.0: sstep(w, w * 0.65, np.abs(z - at - lean * y))
		rgb = mix(rgb, (0.035, 0.035, 0.04), np.maximum(bar(-0.050, 0.0090, 0.10), np.maximum(bar(0.072, 0.0060), 0)))
		rgb = mix(rgb, (0.80, 0.58, 0.10), sstep(-0.080, -0.090, z) * 0.8)
		rgb = rgb * (0.90 + 0.14 * i)[:, None] * (1 - 0.16 * sstep(0.25, 0.0, e))[:, None]
		mouth = sstep(0.0010, 0.0003, np.abs(y + 0.0115)) * sstep(-0.108, -0.111, z)
		return mix(rgb, (0.10, 0.07, 0.05), mouth), np.full(len(p), 0.7), 0.0003 * sstep(1, 0, e)
	eyes = [{"c": (0.0108 * x, 0.0060, -0.0560), "r": (0.0062,) * 3, "turn": (0, -80 * x, 0), "part": X, "segs": 10, "rings": 7} for x in (1, -1)]
	return {"id": "reef_fish", "shapes": sh, "voxel": 0.0014, "tris": 900, "tex": 256, "reach": 0.02, "eyes": eyes, "skin": skin, "eye": pupil((0.40, 0.34, 0.14), 1.0, 0.6), "gloss": 0.6, "blades": fins, "blade": _fin_rays((0.80, 0.60, 0.14), (0.78, 0.74, 0.62)),
		"joints": {}, "whole": (X, (0, 0, -0.040))}


def dolphin():
	X = S.HEAVE
	sh = [
		Tube([(0, -0.020, -0.930), (0, 0.000, -0.780), (0, 0.000, -0.450), (0, -0.005, 0.000), (0, 0.010, 0.450), (0, 0.010, 0.820), (0, 0.005, 1.060)], [0.090, 0.165, 0.225, 0.235, 0.155, 0.072, 0.036], part=X, k=0.05, flat=(0.92, 1.0), n=18),
		Ell((0, 0.030, -0.900), (0.092, 0.092, 0.110), (0, 0, 0), X, 0.06),
		Tube([(0, -0.050, -0.960), (0, -0.062, -1.080), (0, -0.060, -1.190)], [0.060, 0.041, 0.024], part=X, k=0.045, flat=(1.15, 0.85)),
		Tube([(0, 0.200, 0.030), (0, 0.320, 0.130), (0, 0.415, 0.250)], [0.130, 0.082, 0.018], part=X, k=0.03, flat=(0.16, 1.0), up=(0, 0, 1)),
	]

	def side(x):
		return [
			Tube([(0.150 * x, -0.110, -0.480), (0.270 * x, -0.200, -0.380), (0.375 * x, -0.262, -0.250)], [0.080, 0.068, 0.018], part=X, k=0.03, flat=(1.0, 0.20), up=(0.5 * x, 1, 0)),
			Tube([(0.0, 0.005, 1.080), (0.140 * x, 0.006, 1.155), (0.290 * x, 0.004, 1.262)], [0.075, 0.066, 0.014], part=X, k=0.02, flat=(1.0, 0.17), up=(0, 1, 0)),
		]
	sh += mirror(side)
	at = (0.108, -0.010, -0.850)

	def skin(c):
		p, n = c["p"], c["n"]
		ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
		w = 0.05 * (fbm(p, 6, 3) - 0.5)
		v = y / 0.23 + w
		rgb = mix(fill(p, (0.62, 0.62, 0.61)), (0.31, 0.345, 0.38), sstep(-0.55, -0.25, v + 0.25 * np.sin(z * 2.2)))
		rgb = mix(rgb, (0.125, 0.15, 0.185), sstep(0.05, 0.42, v + 0.18 * np.cos(z * 3.0 + 0.6)))
		fins = np.maximum(sstep(0.19, 0.24, ax), sstep(0.235, 0.27, y))
		rgb = mix(rgb, (0.105, 0.125, 0.155), np.maximum(fins, sstep(0.95, 1.08, z)))
		patch = sstep(0.030, 0.012, np.abs(y + 0.018 + 0.05 * (z + 0.85))) * sstep(-0.98, -0.95, z) * sstep(-0.62, -0.80, z) * sstep(0.05, 0.08, ax)
		rgb = mix(rgb, (0.15, 0.17, 0.20), patch * 0.75)
		mouth = sstep(0.0060, 0.0018, np.abs(y + 0.066 - 0.32 * np.square(np.maximum(z + 1.06, 0)) * 3)) * sstep(-0.915, -0.94, z)
		rgb = mix(rgb, (0.06, 0.07, 0.08), mouth)
		hole = near(p, (0, 0.142, -0.800), 0.010, 0.020)
		rgb = mix(rgb, (0.07, 0.08, 0.09), hole)
		scratch = sstep(0.80, 0.90, noise(p * (1, 3, 0.35), 40, 8))
		rgb = mix(rgb, (0.40, 0.43, 0.46), scratch * 0.12)
		return rgb * (0.95 + 0.1 * fbm(p, 30, 5))[:, None], np.full(len(p), 0.6), -0.005 * np.maximum(mouth, hole)
	eyes = [{"c": (at[0] * x, at[1] - 0.018, at[2]), "r": (0.0165,) * 3, "turn": (0, -82 * x, 0), "part": X, "segs": 12, "rings": 8} for x in (1, -1)]
	return {"id": "dolphin", "shapes": sh, "voxel": 0.0105, "tris": 2300, "tex": 512, "reach": 0.12, "eyes": eyes, "skin": skin, "eye": pupil((0.10, 0.08, 0.07), 1.3, 0.6), "gloss": 0.8, "focus": lambda p: np.where(p[:, 2] < -0.72, 1.5, 1.0),
		"joints": {}, "whole": (X, (0, 0, -0.350))}


def eagle_ray():
	sh = [
		Tube([(0, 0.010, -0.330), (0, 0.016, -0.180), (0, 0.016, 0.040), (0, 0.006, 0.240)], [0.062, 0.100, 0.105, 0.036], part=S.BODY, k=0.04, flat=(1.0, 0.56)),
		Ell((0, 0.006, -0.370), (0.066, 0.040, 0.062), (0, 0, 0), S.BODY, 0.03), Ell((0, -0.008, -0.425), (0.046, 0.017, 0.036), (0, 0, 0), S.BODY, 0.02),
		Tube([(0, 0.004, 0.220), (0, 0.004, 0.600), (0, 0.000, 1.050), (0, 0.000, 1.480)], [0.0160, 0.0095, 0.0070, 0.0042], part=S.TAIL, k=0.012),
	]

	def side(x):
		a, t = (S.WING_R, S.TIP_R) if x > 0 else (S.WING_L, S.TIP_L)
		return [
			Tube([(0.040 * x, 0.012, -0.030), (0.180 * x, 0.014, -0.040), (0.420 * x, 0.017, 0.000)], [0.215, 0.195, 0.120], part=a, k=0.03, flat=(1.0, 0.11), n=5),
			Tube([(0.420 * x, 0.017, 0.000), (0.600 * x, 0.020, 0.050), (0.765 * x, 0.024, 0.120)], [0.120, 0.070, 0.014], part=t, k=0.03, flat=(1.0, 0.13), n=5),
			Tube([(0.040 * x, 0.004, 0.180), (0.100 * x, 0.002, 0.290)], [0.050, 0.022], part=S.BODY, k=0.02, flat=(1.0, 0.18)),
		]
	sh += mirror(side)

	def skin(c):
		p, n = c["p"], c["n"]
		sd, ss = S.seeds_on(c["hv"], c["hf"], lambda q: 0.052 + 0.030 * noise(q, 9, 3), 5)
		d = np.sqrt(np.square(p[:, None, 0] - sd[None, :, 0]) + np.square(p[:, None, 2] - sd[None, :, 2]) + 4 * np.square(p[:, None, 1] - sd[None, :, 1])).min(1) if len(sd) * len(p) < 1.2e8 else np.full(len(p), 1.0)
		top = sstep(-0.15, 0.15, n[:, 1])
		rgb = mix(fill(p, (0.07, 0.085, 0.11)), (0.11, 0.13, 0.16), fbm(p, 14, 2))
		r = 0.0125 + 0.004 * noise(p, 16, 9)
		dots = sstep(r + 0.004, r, d) * sstep(-0.30, -0.24, p[:, 2]) * sstep(0.32, 0.28, p[:, 2])
		rgb = mix(rgb, (0.70, 0.71, 0.70), dots)
		rgb = mix(fill(p, (0.70, 0.70, 0.68)), rgb, top)
		return rgb, np.full(len(p), 0.5), np.zeros(len(p))
	eyes = [{"c": (0.0610 * x, 0.0120, -0.3700), "r": (0.0125,) * 3, "turn": (0, -80 * x, 0), "part": S.BODY, "segs": 10, "rings": 7} for x in (1, -1)]

	def weigh(V, P, G, K):
		ax = np.abs(V[:, 0])
		on = np.isin(P, (S.WING_L, S.WING_R, S.TIP_L, S.TIP_R))
		out, right = ax > 0.42, V[:, 0] > 0
		P = np.where(on, np.where(out, np.where(right, S.TIP_R, S.TIP_L), np.where(right, S.WING_R, S.WING_L)), P)
		return P, np.where(on, np.where(out, 1 - sstep(0.42, 0.62, ax), 1 - sstep(0.05, 0.22, ax)), G), K
	return {"id": "eagle_ray", "shapes": sh, "voxel": 0.0058, "tris": 2300, "tex": 512, "reach": 0.05, "eyes": eyes, "skin": skin, "eye": pupil((0.16, 0.13, 0.10), 1.3, 0.5), "gloss": 0.7, "weigh": weigh,
		"joints": {S.TAIL: ((0, 0.004, 0.270), 0.04, None), S.WING_L: ((-0.070, 0.012, 0), 0.08, None), S.WING_R: ((0.070, 0.012, 0), 0.08, None),
			S.TIP_L: ((-0.420, 0.017, 0), 0.05, (-0.070, 0.012, 0)), S.TIP_R: ((0.420, 0.017, 0), 0.05, (0.070, 0.012, 0))}}


def sea_turtle():
	H = S.HEAD
	sh = [
		Ell((0, 0.040, 0.020), (0.290, 0.122, 0.380), (0, 0, 0), S.BODY, 0.01), Ell((0, 0.022, 0.020), (0.310, 0.036, 0.400), (0, 0, 0), S.BODY, 0.04), Ell((0, -0.015, 0.010), (0.230, 0.045, 0.320), (0, 0, 0), S.BODY, 0.03),
		Tube([(0, 0.022, -0.340), (0, 0.034, -0.450)], [0.072, 0.062], part=H, k=0.02), Ell((0, 0.046, -0.510), (0.070, 0.062, 0.084), (0, 0, 0), H, 0.03), Ell((0, 0.030, -0.575), (0.040, 0.038, 0.046), (0, 0, 0), H, 0.025),
		Tube([(0, 0.0, 0.380), (0, -0.004, 0.460)], [0.030, 0.008], part=S.BODY, k=0.015),
	]

	def side(x):
		w, b = (S.WING_R, S.BR) if x > 0 else (S.WING_L, S.BL)
		return [
			Tube([(0.190 * x, 0.004, -0.265), (0.330 * x, 0.004, -0.350), (0.460 * x, 0.002, -0.310)], [0.056, 0.064, 0.074], part=w, k=0.02, flat=(1.0, 0.34)),
			Tube([(0.460 * x, 0.002, -0.310), (0.590 * x, 0.0, -0.200), (0.690 * x, -0.004, -0.050)], [0.074, 0.060, 0.016], part=w, k=0.03, flat=(1.0, 0.22)),
			Tube([(0.130 * x, -0.004, 0.300), (0.200 * x, -0.008, 0.390), (0.250 * x, -0.012, 0.480)], [0.050, 0.060, 0.026], part=b, k=0.02, flat=(1.0, 0.26)),
			Ell((0.0650 * x, 0.0580, -0.5380), (0.016, 0.018, 0.021), (0, 0, 0), H, 0.008, cut=True),
		]
	sh += mirror(side)

	def hide(p, n, i, e):
		rgb = fill(p, (0.27, 0.23, 0.15)) * (0.8 + 0.4 * rnd(i, 2))[:, None]
		rgb = mix((0.66, 0.62, 0.46), rgb, sstep(0.10, 0.30, e))
		rgb = mix(rgb, (0.68, 0.64, 0.48), sstep(-0.1, -0.5, n[:, 1]))
		mouth = sstep(0.0040, 0.0012, np.abs(p[:, 1] - 0.0200 - 0.3 * np.maximum(p[:, 2] + 0.56, 0))) * sstep(-0.505, -0.525, p[:, 2])
		return mix(rgb, (0.08, 0.07, 0.05), mouth)
	paint = _turtle_skin(((0.30, 0.20, 0.10), (0.52, 0.38, 0.18)), None, hide, np.array((0.345, 0.66, 0.350)), np.array((0, 0.058, -0.003)), 0.020)
	only, rest = S.Field(sh[:3]), S.Field([s for s in sh[3:] if not s.cut])

	def skin(c):
		a, b, ha, hb = paint(c)
		w = sstep(-0.006, 0.006, only.d(c["p"]) - rest.d(c["p"]))
		a = mix(a, (0.66, 0.60, 0.40), sstep(-0.2, -0.7, c["n"][:, 1]))
		return mix(a, b, w), np.full(len(w), 0.5), ha * (1 - w) + hb * w
	eyes = [{"c": (0.0590 * x, 0.0580, -0.5390), "r": (0.0170,) * 3, "turn": (4, -68 * x, 0), "part": H, "segs": 12, "rings": 8} for x in (1, -1)]
	return {"id": "sea_turtle", "shapes": sh, "voxel": 0.0062, "tris": 2900, "tex": 512, "reach": 0.08, "eyes": eyes, "skin": skin, "eye": pupil((0.10, 0.08, 0.06), 1.0, 0.7), "gloss": 0.5, "focus": lambda p: np.where(p[:, 2] < -0.42, 1.5, 1.0),
		"joints": {H: ((0, 0.022, -0.380), 0.04, None), S.BL: ((-0.140, -0.004, 0.320), 0.03, None), S.BR: ((0.140, -0.004, 0.320), 0.03, None), S.WING_L: ((-0.200, 0.004, -0.270), 0.05, None), S.WING_R: ((0.200, 0.004, -0.270), 0.05, None)}}


SPECS = {f.__name__: f for f in (fish, reef_fish, dolphin, eagle_ray, sea_turtle)}
