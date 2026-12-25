"""Small and town birds: sparrow, robin (songbird), pigeon."""
import numpy as np

import birds as B
from birds import bird, cone_bill, lerp3, rgb
from fur import fill
from sculpt import fbm, mix, sstep


def fly(d, **kw):
	"""The same bird in the air: no folded wings, legs tucked away."""
	o = {k: v for k, v in d.items() if k not in ("fold", "leg")}
	o["id"] = d["id"] + "_fly"
	o.update(kw)
	return o


# ------------------------------------------------------------------ house sparrow
def _sparrow():
	grey, brown, black, white, buff = rgb("6a6c70"), rgb("5e331c"), rgb("191512"), rgb("cfc9bd"), rgb("a98d68")

	def coat(M):
		q, up, u, ang = M["hq"], M["up"], M["u"], M["ang"]
		back = sstep(2.0, 1.45, ang + 0.15 * (M["ns"](260) - 0.5))
		c = mix(fill(M["p"], rgb("9f998e")), rgb("857f74"), sstep(0.3, 0.9, M["ns"](200)) * 0.5)
		streak = sstep(0.52, 0.66, fbm(M["p"] * (2.2, 1, 0.35), 210, 5))
		c = mix(c, mix(fill(M["p"], rgb("74502f")), black, streak), back)
		c = mix(c, rgb("86796a"), back * sstep(0.72, 0.9, u))
		h = M["head"]
		hc = mix(fill(M["p"], rgb("aaa59a")), brown, sstep(0.05, 0.3, q[:, 1] + 0.25 * q[:, 2] - 0.05) * sstep(-0.9, -0.6, q[:, 2]))
		hc = mix(hc, grey, sstep(0.66, 0.5, q[:, 0]) * sstep(0.25, 0.5, q[:, 1]) * sstep(1.0, 0.6, q[:, 2]))
		hc = mix(hc, brown, sstep(0.2, 0.7, q[:, 2]) * sstep(-0.5, 0.1, q[:, 1]))
		hc = mix(hc, black, sstep(0.30, 0.16, np.abs(q[:, 1] - 0.05)) * sstep(-0.40, -0.55, q[:, 2]) * sstep(0.2, 0.5, q[:, 0]))
		c = mix(c, hc, h)
		bib = sstep(0.95, 0.65, M["ax"] / 0.010) * sstep(-0.25, -0.45, q[:, 1]) * sstep(-2.4, -1.9, q[:, 1]) * sstep(0.1, -0.15, q[:, 2])
		return mix(c, black, bib * 0.95)

	def folded(M, s, t, f):
		c = mix(fill(M["p"], rgb("7a4526")), rgb("2d2019"), (1 - f["edge"]) * sstep(0.2, 0.7, f["e"]) * f["mid"])
		c = mix(c, rgb("2f241d"), f["zone"])
		c = mix(c, rgb("a5764a"), f["edge"] * np.maximum(f["mid"], f["zone"]) * 0.9)
		return mix(c, white, sstep(0.05, 0.0, np.abs(s + 0.12 * t - 0.245)) * 0.9)

	def spread(M, u, span, above, f):
		c = mix(fill(M["p"], rgb("7a4526")), rgb("2d2019"), sstep(0.45, 0.7, u) * (1 - f["edge"]))
		c = mix(c, white, sstep(0.06, 0.02, np.abs(u - 0.42)))
		return mix(fill(M["p"], rgb("b5aea2")), c, above)

	def quill(t, a, j, n, below, p):
		c = mix(np.tile(rgb("33271f"), (len(t), 1)), rgb("9a6b43"), sstep(0.62, 0.95, np.abs(a)) * 0.85)
		return mix(c, rgb("8f877c"), below * 0.75)
	return {"id": "sparrow", "voxel": 0.0009, "tris": 1900, "tex": 512, "k": 0.007,
		"body": ([(0.0600, -0.0300), (0.0530, -0.0090), (0.0480, 0.0150), (0.0465, 0.0360)], [0.0185, 0.0245, 0.0215, 0.0105]),
		"neck": ([(0.0610, -0.0290), (0.0735, -0.0420)], [0.0175, 0.0152]), "pivot": (0.062, -0.030),
		"head": ((0.0770, -0.0465), (0.0136, 0.0136, 0.0158)),
		"bill": cone_bill(0.0105, 0.0762, -0.0605, 0.0041, 0.92, 0.0012), "bill_col": lambda M, bl: (mix(fill(M["p"], rgb("2b2724")), rgb("57504a"), sstep(0.1, 0.6, bl[1]) * 0.6), np.zeros(len(M["p"]))),
		"eye": {"at": (0.0113, 0.0789, -0.0530), "r": 0.0025},
		"leg": {"hip": (0.0100, 0.0370, 0.0050), "ankle": (0.0115, 0.0190, 0.0095), "foot": (0.0115, 0.0018, -0.0010), "r": 0.0011, "thigh": 0.0072, "toe": 0.0115},
		"leg_col": rgb("a3705a"), "coat": coat,
		"fold": {"a": (0.0195, 0.0590, -0.0170), "b": (0.0135, 0.0490, 0.0400), "thick": 0.0068, "deep": 0.0140, "k": 0.0015, "tip": 0.019, "w": 0.0080}, "folded": folded, "foldf": quill, "rect": quill,
		"tail": {"at": (0.0475, 0.0360), "len": 0.047, "w": 0.0085, "n": 8, "spread": 9, "up": 3, "root_w": 0.0045}, "prim": quill, "sec": quill, "spread": spread}


SMALL_WING = {"ns": 8, "np": 9, "fan_q": (0, 0.3, 0.6, 1), "fan": (80, 60, 36, 14)}


def sparrow():
	return bird(_sparrow())


def _up(d, body, neck, head, eye, bill, pivot, tail, **kw):
	return fly(d, body=body, neck=neck, head=head, eye={**d["eye"], "at": eye}, bill=bill, pivot=pivot, tail={**d["tail"], **tail}, **kw)


def _small_fly(d, s=1.0, deep=0.0048, long=0.0125, wing=None):
	z = lambda pts: [(y * s, z_ * s) for y, z_ in pts]
	return _up(d, (z([(0.0400, -0.0300), (0.0380, -0.0080), (0.0375, 0.0160), (0.0400, 0.0360)]), [r * s for r in (0.0175, 0.0225, 0.0195, 0.0095)]),
		(z([(0.0415, -0.0300), (0.0465, -0.0430)]), [0.0165 * s, 0.0150 * s]), ((0.0490 * s, -0.0490 * s), tuple(r * s for r in (0.0136, 0.0136, 0.0158))),
		(0.0115 * s, 0.0507 * s, -0.0560 * s), cone_bill(long, 0.0477 * s, -0.0625 * s, deep, 0.92, 0.001), (0.0430 * s, -0.0300 * s),
		{"at": (0.0405 * s, 0.0350 * s), "spread": 24, "up": 0}, wing={**SMALL_WING, "shoulder": (0.0165 * s, 0.0470 * s, -0.0170 * s), "wrist": (0.0760 * s, 0.0480 * s, -0.0300 * s), "hand": (0.1120 * s, 0.0480 * s, -0.0220 * s),
			"chord": 0.0150 * s, "sec": (0.058 * s, 0.062 * s), "prim": tuple(x * s for x in (0.066, 0.078, 0.092, 0.098, 0.092)), "pw": 0.0135 * s, **(wing or {})})


def sparrow_fly():
	return bird(_small_fly(_sparrow()))


# ------------------------------------------------------------------ robin
def _robin():
	olive, red, grey, white = rgb("5b4b36"), rgb("b0481a"), rgb("767a80"), rgb("b9b2a5")

	def coat(M):
		q, u, ang = M["hq"], M["u"], M["ang"]
		w = 0.12 * (M["ns"](220) - 0.5)
		c = mix(fill(M["p"], white), rgb("b59b78"), sstep(2.5, 1.9, ang + w) * 0.8)
		c = mix(c, olive, sstep(1.95, 1.6, ang + w))
		h = M["head"]
		c = mix(c, olive, h)
		face = sstep(0.05, -0.25, q[:, 2] - 0.55 * sstep(0.2, -0.7, q[:, 1]) + w) * sstep(0.62, 0.42, q[:, 1] + 0.2 * (q[:, 2] + 0.8))
		breast = sstep(0.46, 0.33, u + w * 0.6) * sstep(1.35, 1.75, ang + w) * (1 - h)
		orange = np.maximum(face * h, breast)
		rim = np.clip(np.maximum(sstep(0.35, -0.05, q[:, 2] - 0.55 * sstep(0.2, -0.7, q[:, 1])) * h * sstep(0.85, 0.6, q[:, 1]), sstep(0.56, 0.42, u) * sstep(1.15, 1.5, ang) * (1 - h)) - orange, 0, 1)
		return mix(mix(c, grey, rim * 0.75), red, orange)

	def folded(M, s, t, f):
		c = mix(fill(M["p"], olive), rgb("4c3f30"), f["zone"])
		return mix(c, rgb("94795a"), f["edge"] * (0.35 + 0.4 * np.maximum(f["mid"], f["zone"])))

	def spread(M, u, span, above, f):
		return mix(fill(M["p"], rgb("b9a88c")), mix(fill(M["p"], olive), rgb("8a7153"), f["edge"] * 0.6), above)

	def quill(t, a, j, n, below, p):
		c = mix(np.tile(rgb("4c3f30"), (len(t), 1)), rgb("8a7050"), sstep(0.6, 0.95, np.abs(a)) * 0.8)
		return mix(c, rgb("9a8b76"), below * 0.75)
	d = _sparrow()
	d.update({"id": "songbird", "coat": coat, "folded": folded, "foldf": quill, "rect": quill, "prim": quill, "sec": quill, "spread": spread, "leg_col": rgb("6b4a35"),
		"body": ([(0.0670, -0.0270), (0.0575, -0.0080), (0.0505, 0.0140), (0.0480, 0.0330)], [0.0200, 0.0262, 0.0222, 0.0105]),
		"neck": ([(0.0680, -0.0250), (0.0810, -0.0360)], [0.0190, 0.0168]), "pivot": (0.069, -0.027),
		"head": ((0.0855, -0.0405), (0.0158, 0.0152, 0.0165)),
		"bill": cone_bill(0.0130, 0.0842, -0.0550, 0.0027, 0.95, 0.0008), "bill_col": lambda M, bl: (fill(M["p"], rgb("231d19")), np.zeros(len(M["p"]))),
		"eye": {"at": (0.0133, 0.0872, -0.0480), "r": 0.0033},
		"leg": {"hip": (0.0105, 0.0390, 0.0060), "ankle": (0.0115, 0.0215, 0.0110), "foot": (0.0115, 0.0018, 0.0000), "r": 0.0010, "thigh": 0.0070, "toe": 0.0120},
		"fold": {"a": (0.0212, 0.0645, -0.0130), "b": (0.0135, 0.0505, 0.0370), "thick": 0.0068, "deep": 0.0140, "k": 0.0015, "tip": 0.016, "w": 0.0075},
		"tail": {"at": (0.0490, 0.0330), "len": 0.050, "w": 0.0085, "n": 8, "spread": 8, "up": 8, "root_w": 0.0045}})
	return d


def songbird():
	return bird(_robin())


def songbird_fly():
	d = _small_fly(_robin(), 1.02, 0.0027, 0.0130)
	return bird(d)


# ------------------------------------------------------------------ pigeon
def _pigeon():
	pale, slate, dark, white = rgb("767d89"), rgb("3f4653"), rgb("1d2026"), rgb("b9babb")

	def coat(M):
		q, u, ang, p = M["hq"], M["u"], M["ang"], M["p"]
		c = mix(fill(p, rgb("6a727f")), pale, sstep(1.9, 1.2, ang))
		c = mix(c, white, sstep(0.72, 0.8, u) * sstep(0.95, 0.88, u) * sstep(1.2, 0.8, ang) * 0.8)
		h = M["head"]
		neck = sstep(-0.35, -0.75, q[:, 1] + 0.12 * (M["ns"](90) - 0.5))
		sheen = mix(fill(p, rgb("2c4a43")), rgb("4c3d57"), sstep(-1.5, -2.3, q[:, 1] + 0.7 * (M["ns"](70, 2) - 0.5) + 0.35 * np.sin(np.arctan2(p[:, 0], -p[:, 2]) * 2)))
		body = sstep(0.02, 0.24, u)
		c = mix(sheen, c, np.where(h > 0.5, 0, body)[..., ] * (1 - h))
		return mix(c, mix(fill(p, slate), sheen, neck), h)

	def folded(M, s, t, f):
		c = mix(fill(M["p"], rgb("868d98")), rgb("9aa0aa"), f["edge"] * 0.6)
		v = s + 0.32 * t
		bars = np.maximum(sstep(0.035, 0.02, np.abs(v - 0.44)) , sstep(0.04, 0.025, np.abs(v - 0.62)))
		c = mix(c, rgb("1f2228"), bars * sstep(0.75, 0.55, t))
		return mix(c, rgb("50555f"), sstep(0.80, 0.90, s))

	def spread(M, u, span, above, f):
		c = mix(fill(M["p"], rgb("838a95")), rgb("9aa0aa"), f["edge"] * 0.6)
		c = mix(c, rgb("1f2228"), sstep(0.05, 0.03, np.abs(u - 0.80)) * sstep(0.62, 0.5, span))
		return mix(fill(M["p"], rgb("d3d6d9")), c, above)

	def quill(t, a, j, n, below, p):
		c = mix(np.tile(rgb("6f7681"), (len(t), 1)), rgb("43474f"), sstep(0.45, 0.95, t))
		return mix(c, rgb("c3c7cb"), below * 0.6)

	def sec(t, a, j, n, below, p):
		c = mix(np.tile(rgb("838a95"), (len(t), 1)), rgb("1f2228"), sstep(0.08, 0.05, np.abs(t - 0.62)))
		c = mix(c, rgb("6e747e"), sstep(0.8, 1.0, t))
		return mix(c, rgb("c9ccd0"), below * 0.6)

	def rect(t, a, j, n, below, p):
		return mix(np.tile(rgb("69707c"), (len(t), 1)), rgb("2c2f36"), sstep(0.68, 0.76, t))

	def bill_col(M, bl):
		c = mix(fill(M["p"], rgb("2e2b2d")), rgb("4a4547"), sstep(0.2, 0.8, bl[1]) * 0.5)
		return mix(c, rgb("d9d6d2"), sstep(0.36, 0.26, bl[0]) * sstep(-0.1, 0.3, bl[1])), np.zeros(len(M["p"]))
	return {"id": "pigeon", "voxel": 0.0016, "tris": 1900, "tex": 512, "k": 0.013,
		"body": ([(0.1080, -0.0640), (0.0970, -0.0260), (0.0880, 0.0220), (0.0860, 0.0720)], [0.0370, 0.0470, 0.0410, 0.0190]),
		"neck": ([(0.1080, -0.0640), (0.1360, -0.0860), (0.1560, -0.0945)], [0.0355, 0.0240, 0.0180]), "pivot": (0.108, -0.066), "neck_r": 0.03,
		"head": ((0.1690, -0.1020), (0.0168, 0.0178, 0.0215)),
		"face": [((0, 0.1695, -0.1240), (0.0050, 0.0040, 0.0055), (20, 0, 0), 0.002)],
		"bill": cone_bill(0.0230, 0.1655, -0.1200, 0.0036, 0.95, 0.0030, 0.0012), "bill_col": bill_col, "neck_flow": -1.0,
		"eye": {"at": (0.0146, 0.1720, -0.1085), "r": 0.0035, "iris": "d2571f", "pupil": 0.80}, "lid": rgb("8d8f94"),
		"leg": {"hip": (0.0200, 0.0640, 0.0060), "ankle": (0.0215, 0.0330, 0.0120), "foot": (0.0215, 0.0036, -0.0040), "r": 0.0026, "thigh": 0.0135, "toe": 0.0240},
		"leg_col": rgb("96362f"), "coat": coat, "tile": 0.06,
		"fold": {"a": (0.0375, 0.1065, -0.0400), "b": (0.0210, 0.0900, 0.0850), "thick": 0.0135, "deep": 0.0300, "k": 0.003, "tip": 0.040, "w": 0.0150}, "folded": folded, "foldf": lambda t, a, j, n, below, p: np.tile(rgb("474b54"), (len(t), 1)),
		"tail": {"at": (0.0865, 0.0700), "len": 0.092, "w": 0.0180, "n": 9, "spread": 9, "up": -7, "root_w": 0.0100}, "rect": rect, "prim": quill, "sec": sec, "spread": spread}


def pigeon():
	return bird(_pigeon())


def pigeon_fly():
	d = _pigeon()
	return bird(_up(d, ([(0.0650, -0.0580), (0.0620, -0.0180), (0.0640, 0.0300), (0.0690, 0.0760)], [0.0340, 0.0420, 0.0360, 0.0170]),
		([(0.0670, -0.0600), (0.0740, -0.0900), (0.0800, -0.1110)], [0.0320, 0.0240, 0.0185]), ((0.0850, -0.1230), (0.0165, 0.0172, 0.0215)),
		(0.0144, 0.0880, -0.1300), cone_bill(0.0230, 0.0815, -0.1410, 0.0036, 0.95, 0.0030, 0.0012), (0.0670, -0.0600), {"at": (0.0690, 0.0740), "spread": 30, "up": 0},
		face=[((0, 0.0855, -0.1450), (0.0050, 0.0040, 0.0055), (20, 0, 0), 0.002)],
		wing={"ns": 9, "np": 10, "fan_q": (0, 0.3, 0.6, 1), "fan": (80, 58, 32, 10), "shoulder": (0.0320, 0.0800, -0.0320), "wrist": (0.1300, 0.0820, -0.0620), "hand": (0.1900, 0.0820, -0.0440),
			"chord": 0.0270, "sec": (0.098, 0.102), "prim": (0.108, 0.126, 0.146, 0.156, 0.152), "pw": 0.0230, "tip_a": 10, "ptip": 0.4}))


SPECS = {f.__name__: f for f in (sparrow, sparrow_fly, songbird, songbird_fly, pigeon, pigeon_fly)}
