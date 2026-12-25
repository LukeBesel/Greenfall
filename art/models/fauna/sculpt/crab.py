"""Shore crab: a broad toothed shell, two unequal claws, eight jointed legs."""
import numpy as np

import sculpt as S
from sculpt import Ell, Tube, fbm, mix, mirror, rnd, sstep


def crab():
	sh = [
		Ell((0, 0.0385, -0.001), (0.0485, 0.0135, 0.034), (4, 0, 0), S.BODY, 0.004),
		Ell((0, 0.043, -0.007), (0.041, 0.0125, 0.025), (6, 0, 0), S.BODY, 0.012),
		Ell((0, 0.034, 0.013), (0.031, 0.0125, 0.026), (0, 0, 0), S.BODY, 0.012),
		Ell((0, 0.0445, -0.0335), (0.012, 0.0045, 0.0062), (0, 0, 0), S.BODY, 0.006),      # brow between the eyes
		Ell((0, 0.0335, -0.031), (0.013, 0.0075, 0.0065), (0, 0, 0), S.BODY, 0.004),       # mouth
	]
	sh += mirror(lambda x: [
		Ell((0.0165 * x, 0.0445, -0.0345), (0.0055, 0.0048, 0.0052), (0, 0, 0), S.BODY, 0.002, cut=True),
		Tube([(0.0155 * x, 0.0415, -0.031), (0.0175 * x, 0.0482, -0.0355)], [0.0028, 0.0026], k=0.0015),
		Ell((0.018 * x, 0.053, -0.004), (0.011, 0.005, 0.012), (0, 0, 0), S.BODY, 0.01),   # swellings of the shell
		Ell((0.016 * x, 0.05, 0.016), (0.009, 0.004, 0.009), (0, 0, 0), S.BODY, 0.009),
	] + [Tube([(px * 0.88 * x, 0.0415, pz * 0.9), (px * x, 0.0425, pz)], [0.0045, 0.0009], k=0.003)
		for px, pz in ((0.0265, -0.0365), (0.0345, -0.0335), (0.0415, -0.0285), (0.047, -0.0215), (0.0515, -0.0125))])

	def legs(x):
		out = []
		for i, (a, l, oz) in enumerate(((-34, 0.98, -0.010), (-9, 1.1, 0.003), (15, 1.06, 0.015), (42, 0.9, 0.025))):
			part = (15 if x < 0 else 16) + (2 if (i + (x > 0)) % 2 else 0)
			t = np.radians(a)
			d = np.array([np.cos(t) * x, 0, np.sin(t)])
			o = np.array([0.030 * x, 0.0325, oz])
			P = [o, o + d * 0.034 * l + (0, 0.021, 0), o + d * 0.049 * l + (0, 0.0165, 0), o + d * 0.067 * l + (0, -0.008, 0), o + d * 0.078 * l + (0, -0.0325, 0)]
			P[-1][1] = 0.0005
			up = np.cross(d, (0, 1, 0))
			kw = dict(part=part, k=0.0016, up=up, n=1)
			out += [Tube(P[0:2], [0.0052, 0.0058], flat=(1.15, 0.62), **kw), Tube(P[1:3], [0.0050, 0.0046], flat=(1.1, 0.75), **kw),
				Tube(P[2:4], [0.0047, 0.0034], flat=(1.15, 0.66), **kw), Tube(P[3:5], [0.0030, 0.0007], tag="tip", **kw)]
		return out
	sh += mirror(legs)

	def claw(x):
		b = 1.14 if x > 0 else 0.94   # one crusher, one cutter
		w = np.array([0.046 * x, 0.031, -0.052])
		c = np.array([0.036 * x, 0.0265, -0.072])
		return [
			Tube([(0.031 * x, 0.034, -0.02), (0.052 * x, 0.034, -0.037)], [0.0065, 0.0082], k=0.003),
			Ell(w, (0.0085, 0.0085, 0.0092), (0, 0, 0), S.BODY, 0.0022),
			Ell(c, (0.0105 * b, 0.0128 * b, 0.0175 * b), (6, 24 * x, 0), S.BODY, 0.003, tag="palm"),
			Tube([c + (-0.004 * x, -0.005, -0.009), c + (-0.0135 * x, -0.0085, -0.025 * b), c + (-0.021 * x, -0.0045, -0.0355 * b)], [0.0066 * b, 0.0046 * b, 0.001], k=0.003, tag="finger"),
			Tube([c + (-0.0035 * x, 0.0065, -0.009), c + (-0.0125 * x, 0.0085, -0.027 * b), c + (-0.0215 * x, 0.0005, -0.038 * b)], [0.0060 * b, 0.0044 * b, 0.001], k=0.0008, tag="finger"),
		]
	sh += mirror(claw)

	def skin(c):
		p, n = c["p"], c["n"]
		f = c["field"]
		ax = np.abs(p[:, 0])
		up = n[:, 1]
		sd, ss = S.seeds_on(c["hv"], c["hf"], lambda q: np.where(np.abs(q[:, 0]) < 0.05, 0.0021, 0.0026), 3)
		i, edge, _ = S.cells(p, sd, ss)
		each = rnd(i, 2)
		bump = sstep(0.15, 0.7, edge) * sstep(0.45, 0.9, each)
		q = np.stack([ax, p[:, 1], p[:, 2]], -1)   # the pattern is the same on both sides
		m1, m2 = fbm(q, 95, 3), fbm(q, 240, 5)
		top = (0.36, 0.20, 0.11)
		rgb = mix(np.tile(top, (len(p), 1)), (0.60, 0.33, 0.15), sstep(0.42, 0.68, m1))
		rgb = mix(rgb, (0.17, 0.115, 0.085), sstep(0.55, 0.74, fbm(q, 130, 11)) * 0.85)
		rgb = mix(rgb, (0.80, 0.64, 0.42), sstep(0.62, 0.76, m2) * 0.55)
		rgb = mix(rgb, (0.84, 0.66, 0.42), bump * 0.4)
		limb = sstep(0.046, 0.056, ax) * sstep(-0.1, 0.0, p[:, 2] + 0.03) + sstep(0.034, 0.03, p[:, 1])
		limb = np.clip(limb, 0, 1)
		orange = mix(np.tile((0.62, 0.32, 0.14), (len(p), 1)), (0.34, 0.17, 0.09), sstep(0.45, 0.7, fbm(p, 160, 21)) * 0.8)
		rgb = mix(rgb, orange, limb * 0.8)
		rgb = mix(rgb, (0.84, 0.66, 0.44), sstep(-0.15, -0.7, up) * 0.75)
		palm = sstep(0.003, 0.0, f.tag_d(p, "palm"))
		rgb = mix(rgb, mix(np.tile((0.66, 0.35, 0.16), (len(p), 1)), (0.88, 0.70, 0.46), sstep(0.1, -0.6, up)), palm * 0.7)
		fin = sstep(-0.086, -0.096, p[:, 2]) * sstep(0.002, 0.0, f.tag_d(p, "finger"))
		rgb = mix(rgb, (0.10, 0.075, 0.07), fin)
		tip = sstep(0.0135, 0.004, p[:, 1]) * sstep(0.06, 0.066, np.hypot(p[:, 0], p[:, 2]))
		rgb = mix(rgb, (0.14, 0.095, 0.075), tip)
		# Joints of the legs show pale; the groove that marks the shell's middle field.
		g = np.abs(np.hypot(ax / 0.021, (p[:, 2] - 0.002) / 0.019) - 1.0)
		groove = sstep(0.16, 0.03, g) * sstep(0.35, 0.75, up) * sstep(0.044, 0.048, p[:, 1])
		rgb = rgb * (1 - 0.45 * groove)[:, None]
		h = 0.00075 * bump * (0.35 + 0.65 * sstep(0.0, 0.5, up)) + 0.00025 * m2 - 0.0009 * groove
		return rgb * (0.86 + 0.24 * each)[:, None], np.full(len(p), 0.7), h

	def eye(c):
		return mix(np.tile((0.05, 0.04, 0.035), (len(c["u"]), 1)), (0.16, 0.1, 0.06), sstep(0.2, 0.7, c["u"][:, 1]))
	eyes = [{"c": (0.0178 * x, 0.0502, -0.0362), "r": (0.0034, 0.0038, 0.0034), "turn": (0, -20 * x, 0), "part": S.BODY, "segs": 10, "rings": 7} for x in (1, -1)]
	j = lambda x: ((0.031 * x, 0.034, 0.008), 0.006, None)
	return {"id": "shore_crab", "shapes": sh, "voxel": 0.00068, "tris": 2300, "tex": 512, "reach": 0.012, "eyes": eyes, "skin": skin, "eye": eye,
		"focus": lambda p: np.where(p[:, 1] < 0.03, 0.75, 1.1), "joints": {15: j(-1), 16: j(1), 17: j(-1), 18: j(1)}}


SPECS = {"shore_crab": crab}
