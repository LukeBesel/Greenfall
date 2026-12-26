"""Gulls, tern, oystercatcher and ducks."""
import numpy as np

import birds as B
from birds import bird, cone_bill, lerp3, rgb
from birds_town import fly
from fur import fill
from sculpt import fbm, mix, noise, sstep


def solid(col, under=None, tip=None, at=0.8):
	"""A feather of one colour; tip: colour of its end from `at` on."""
	def quill(t, a, j, n, below, p):
		c = np.tile(col, (len(t), 1)).astype(float)
		if tip is not None:
			c = mix(c, tip, sstep(at - 0.06, at + 0.04, t))
		return mix(c, under, below * 0.85) if under is not None else c
	return quill


def scaled(d, s):
	"""Every measure of a kind times s."""
	keep = {"flat", "fan", "fan_q", "tip_a", "pupil", "yaw", "tilt", "n", "ns", "np", "spread", "up", "out", "web", "one", "round", "fork", "fork_p", "tip_r", "fat", "rise", "droop", "ptip", "feather", "tris", "tex", "focus", "tile", "tail_tip", "roof", "bill_back", "neck_flow", "relief", "scale_head", "tint", "leg_part", "back", "fixed"}

	def go(v, key=""):
		if isinstance(v, dict):
			return {k: (x if k in keep or callable(x) or isinstance(x, (str, np.ndarray, bool)) else go(x, k)) for k, x in v.items()}
		if isinstance(v, (list, tuple)):
			return type(v)(go(x) for x in v)
		return v * s if isinstance(v, (int, float)) and not isinstance(v, bool) else v
	return go(d)


# ------------------------------------------------------------------ gulls
WHITE = rgb("bdbdb9")


def _gull(name, mantle, hood, bill, legs, iris, spots=True):
	"""A herring gull, 0.44 m; the hooded gull is a slimmer one with a dark head."""
	black = rgb("16171a")
	hooded = hood is not None

	def coat(M):
		q, u, ang = M["hq"], M["u"], M["ang"]
		c = mix(fill(M["p"], WHITE), mantle, sstep(1.35, 1.1, ang) * sstep(0.10, 0.2, u) * sstep(0.86, 0.78, u) * (1 - M["head"]))
		if hooded:
			edge = q[:, 1] - 0.55 * q[:, 2] + 0.25 * (M["ns"](60) - 0.5)
			c = mix(c, hood, M["head"] * sstep(-2.1, -1.8, edge) * sstep(1.3, 1.1, q[:, 2]))
			c = mix(c, WHITE, M["eye"](1.25, 1.7) * sstep(0.02, 0.2, q[:, 2] + 0.75) * 0.9)
		return c

	def folded(M, s, t, f):
		c = mix(fill(M["p"], mantle), mantle * 1.12, f["edge"] * 0.7)
		c = mix(c, WHITE, sstep(0.80, 0.84, s - 0.25 * t) * sstep(0.95, 0.88, s) * 0.9)
		return mix(c, black, sstep(0.93, 0.97, s))

	def spread(M, u, span, above, f):
		c = mix(fill(M["p"], mantle), mantle * 1.12, f["edge"] * 0.6)
		return mix(fill(M["p"], WHITE * 0.95), c, above)

	def prim(t, a, j, n, below, p):
		q = j / (n - 1)
		dark = sstep(1.05 - 0.85 * sstep(0.35, 1.0, q), 1.12 - 0.85 * sstep(0.35, 1.0, q), t) * (q > 0.3)
		c = mix(np.tile(mantle, (len(t), 1)), black, dark)
		c = mix(c, WHITE, sstep(0.94, 0.98, t))
		if spots:
			c = mix(c, WHITE, (q > 0.85) * sstep(0.10, 0.07, np.abs(t - 0.82)))
		return mix(c, mix(c, WHITE, 0.55), below)

	def foldf(t, a, j, n, below, p):
		return mix(np.tile(black, (len(t), 1)), WHITE, sstep(0.90, 0.95, t))

	def bill_col(M, bl):
		c = mix(fill(M["p"], bill), bill * 0.75, sstep(0.0, -0.8, bl[1]) * 0.4)
		if not hooded:
			c = mix(c, rgb("b02a18"), sstep(0.10, 0.06, np.abs(bl[0] - 0.80)) * sstep(-0.2, -0.45, bl[1]))
		else:
			c = mix(c, black, sstep(0.8, 0.95, bl[0]) * 0.8)
		c = mix(c, bill * 0.35, sstep(0.14, 0.05, np.abs(bl[1] + 0.15)) * 0.7)
		return c, np.zeros(len(M["p"]))
	return {"id": name, "voxel": 0.0021, "tris": 2000, "tex": 512, "k": 0.018, "relief": 0.4, "tile": 0.04,
		"body": ([(0.1560, -0.0850), (0.1420, -0.0300), (0.1330, 0.0350), (0.1330, 0.1050)], [0.0510, 0.0640, 0.0540, 0.0230]),
		"neck": ([(0.1580, -0.0900), (0.1900, -0.1120), (0.2130, -0.1230)], [0.0480, 0.0360, 0.0280]), "pivot": (0.158, -0.088), "neck_r": 0.04,
		"head": ((0.2300, -0.1340), (0.0265, 0.0275, 0.0350)),
		"bill": cone_bill(0.0520, 0.2240, -0.1620, 0.0085, 0.72, 0.0040, 0.0040), "bill_col": bill_col, "neck_flow": -1.0,
		"eye": {"at": (0.0222, 0.2350, -0.1470), "r": 0.0050, "iris": iris, "pupil": 0.80}, "lid": rgb("a8763a") if not hooded else rgb("5e1b16"),
		"leg": {"hip": (0.0280, 0.1000, 0.0070), "ankle": (0.0300, 0.0600, 0.0150), "foot": (0.0300, 0.0045, 0.0010), "r": 0.0038, "thigh": 0.0190, "toe": 0.0420, "toe_r": 0.0032, "web": True, "back": 0.2},
		"leg_col": legs, "coat": coat,
		"fold": {"a": (0.0480, 0.1580, -0.0480), "b": (0.0270, 0.1440, 0.1300), "thick": 0.0170, "deep": 0.0370, "k": 0.004, "tip": 0.075, "w": 0.0190}, "folded": folded, "foldf": foldf,
		"tail": {"at": (0.1340, 0.1020), "len": 0.090, "w": 0.0240, "n": 9, "spread": 8, "up": -3, "root_w": 0.0130}, "rect": solid(WHITE), "prim": prim, "sec": solid(mantle, WHITE * 0.95, WHITE, 0.86), "spread": spread}


def _gull_fly(d, span=1.0):
	return fly(d, body=([(0.1000, -0.0900), (0.0960, -0.0300), (0.0980, 0.0350), (0.1030, 0.1050)], [0.0470, 0.0570, 0.0480, 0.0210]),
		neck=([(0.1020, -0.0950), (0.1070, -0.1350), (0.1100, -0.1560)], [0.0440, 0.0350, 0.0275]), head=((0.1130, -0.1730), (0.0262, 0.0265, 0.0350)),
		eye={**d["eye"], "at": (0.0220, 0.1180, -0.1860)}, bill=cone_bill(0.0520, 0.1075, -0.2010, 0.0085, 0.72, 0.0040, 0.0040), pivot=(0.102, -0.095),
		tail={**d["tail"], "at": (0.1035, 0.1020), "spread": 28, "up": 0, "len": 0.105, "w": 0.030},
		wing={"ns": 11, "np": 10, "fan_q": (0, 0.3, 0.6, 1), "fan": (76, 48, 24, 8), "shoulder": (0.0400, 0.1180, -0.0420), "wrist": (0.2150 * span, 0.1240, -0.0980), "hand": (0.3200 * span, 0.1240, -0.0600),
			"chord": 0.0340, "sec": (0.110, 0.100), "prim": tuple(x * span for x in (0.110, 0.140, 0.190, 0.222, 0.226)), "pw": 0.0270, "ptip": 0.5, "tip_a": 8, "fat": 0.18}, thick=0.0010)


GULL = ("gull", rgb("757b84"), None, rgb("c98f1c"), rgb("b07a70"), "cfb552")
HOOD = ("hooded_gull", rgb("7f858d"), rgb("2a1c16"), rgb("8c2018"), rgb("8c2018"), "120c0a", False)


def _hood():
	d = scaled(_gull(*HOOD), 0.90)
	d["eye"]["iris"], d["eye"]["pupil"] = HOOD[5], 0.72
	d["bill"] = cone_bill(0.040, 0.2030, -0.1465, 0.0052, 0.8, 0.0020, 0.0014)
	return d


def gull():
	return bird(_gull(*GULL))


def gull_fly():
	return bird(_gull_fly(_gull(*GULL)))


def hooded_gull():
	return bird(_hood())


def _down(d, y):
	"""In the air some kinds are measured from the body's middle: everything y lower."""
	f2 = lambda q: (q[0] - y, q[1])
	d["body"] = ([f2(q) for q in d["body"][0]], d["body"][1])
	d["neck"] = ([f2(q) for q in d["neck"][0]], d["neck"][1])
	d["head"] = (f2(d["head"][0]), *d["head"][1:])
	d["bill"] = [([f2(q) for q in p], r, f) for p, r, f in d["bill"]]
	d["pivot"] = f2(d["pivot"])
	d["eye"] = {**d["eye"], "at": (d["eye"]["at"][0], d["eye"]["at"][1] - y, d["eye"]["at"][2])}
	d["tail"] = {**d["tail"], "at": f2(d["tail"]["at"])}
	d["wing"] = {**d["wing"], **{k: (d["wing"][k][0], d["wing"][k][1] - y, d["wing"][k][2]) for k in ("shoulder", "wrist", "hand")}}
	for k in ("lumps", "face"):
		if k in d:
			d[k] = [((e[0][0], e[0][1] - y, e[0][2]), *e[1:]) for e in d[k]]
	if "trail" in d:
		d["trail"] = [([(q[0], q[1] - y, q[2]) for q in p], r) for p, r in d["trail"]]
	return d


def hooded_gull_fly():
	d = scaled(_gull_fly(_gull(*HOOD), 1.12), 0.90)
	d["eye"]["iris"], d["eye"]["pupil"] = HOOD[5], 0.72
	d["bill"] = cone_bill(0.040, 0.0975, -0.1810, 0.0052, 0.8, 0.0020, 0.0014)
	return bird(_down(d, 0.088))


# ------------------------------------------------------------------ tern
def _tern():
	pale, black, red = rgb("9aa1a9"), rgb("121214"), rgb("a52a1a")

	def coat(M):
		q, u, ang = M["hq"], M["u"], M["ang"]
		c = mix(fill(M["p"], WHITE * 0.98), pale, sstep(1.5, 1.2, ang) * sstep(0.05, 0.16, u) * sstep(0.88, 0.8, u))
		cap = sstep(0.10, 0.22, q[:, 1] + 0.10 * q[:, 2]) * sstep(2.3, 1.9, q[:, 2])
		cap = np.maximum(cap, sstep(0.6, 0.9, q[:, 2]) * sstep(-0.9, -0.5, q[:, 1]) * sstep(2.3, 1.9, q[:, 2]) * sstep(0.95, 0.7, q[:, 0]))
		return mix(c, black, cap * M["head"])

	def bill_col(M, bl):
		return mix(fill(M["p"], red), black, sstep(0.78, 0.9, bl[0])), np.zeros(len(M["p"]))
	prim = lambda t, a, j, n, below, p: mix(mix(np.tile(pale * 1.05, (len(t), 1)), rgb("4a4e55"), sstep(0.55, 1.0, t) * (j / (n - 1)) * 0.9), WHITE, below * 0.7)
	d = _gull("tern", pale, None, red, red, "120c0a")
	d = scaled(d, 0.62)
	d.update({"id": "tern", "coat": coat, "bill_col": bill_col, "leg_col": red, "lid": black, "voxel": 0.0015, "prim": prim, "sec": solid(pale, WHITE * 0.95, WHITE, 0.88), "foldf": solid(rgb("6a6f77")),
		"body": ([(0.0900, -0.0640), (0.0830, -0.0250), (0.0780, 0.0200), (0.0760, 0.0700)], [0.0270, 0.0345, 0.0290, 0.0130]),
		"neck": ([(0.0920, -0.0660), (0.1060, -0.0860), (0.1160, -0.0960)], [0.0255, 0.0205, 0.0165]), "pivot": (0.0920, -0.066), "neck_r": 0.02,
		"head": ((0.1240, -0.1060), (0.0158, 0.0160, 0.0225)), "bill": cone_bill(0.0400, 0.1220, -0.1230, 0.0044, 0.7, 0.0025), "bill_edge": 0.0006,
		"eye": {"at": (0.0136, 0.1255, -0.1140), "r": 0.0028},
		"leg": {"hip": (0.0150, 0.0560, 0.0040), "ankle": (0.0160, 0.0270, 0.0080), "foot": (0.0160, 0.0030, -0.0010), "r": 0.0022, "thigh": 0.0100, "toe": 0.0210, "toe_r": 0.0019, "web": True, "back": 0.25},
		"fold": {"a": (0.0262, 0.0920, -0.0360), "b": (0.0140, 0.0810, 0.0900), "thick": 0.0095, "deep": 0.0200, "k": 0.0025, "tip": 0.070, "w": 0.0120},
		"tail": {"at": (0.0760, 0.0680), "len": 0.066, "w": 0.0120, "n": 8, "spread": 9, "up": -2, "root_w": 0.0070, "fork": 1.0, "fork_p": 2.5, "round": 0.0, "tip": 0.5}, "rect": solid(WHITE)})
	return d


def tern():
	return bird(_tern())


def tern_fly():
	d = _tern()
	return bird(fly(d, body=([(-0.0020, -0.0680), (-0.0040, -0.0250), (-0.0030, 0.0250), (0.0020, 0.0750)], [0.0245, 0.0310, 0.0255, 0.0115]),
		neck=([(-0.0010, -0.0700), (0.0020, -0.0950), (0.0040, -0.1090)], [0.0235, 0.0195, 0.0160]), head=((0.0060, -0.1200), (0.0155, 0.0155, 0.0225)), pivot=(-0.001, -0.070),
		eye={**d["eye"], "at": (0.0134, 0.0080, -0.1280)}, bill=cone_bill(0.0400, 0.0040, -0.1370, 0.0044, 0.7, 0.0025),
		tail={**d["tail"], "at": (0.0020, 0.0720), "spread": 24, "len": 0.074, "w": 0.0145},
		wing={"ns": 9, "np": 10, "fan_q": (0, 0.3, 0.6, 1), "fan": (74, 46, 26, 12), "shoulder": (0.0230, 0.0110, -0.0350), "wrist": (0.1500, 0.0150, -0.0760), "hand": (0.2450, 0.0150, -0.0400),
			"chord": 0.0190, "sec": (0.066, 0.058), "prim": (0.066, 0.090, 0.150, 0.205, 0.226), "pw": 0.0160, "ptip": 0.7, "fat": 0.2}, thick=0.0008))


# ------------------------------------------------------------------ oystercatcher
def _oyster():
	black, white, orange = rgb("17171a"), rgb("bfbeb9"), rgb("c4461a")

	def coat(M):
		u, ang = M["u"], M["ang"]
		c = mix(fill(M["p"], white), black, np.maximum(sstep(2.0, 1.75, ang + 0.1 * (M["ns"](60) - 0.5)), sstep(0.24, 0.16, u - 0.10 * sstep(2.2, 3.1, ang))))
		c = mix(c, white, sstep(0.78, 0.86, u))
		return mix(c, black, M["head"])

	def folded(M, s, t, f):
		c = mix(fill(M["p"], rgb("1f1e20")), rgb("33302f"), f["edge"] * 0.7)
		return mix(c, white, sstep(-0.42, -0.55, t + 0.25 * s) * sstep(0.10, 0.2, s) * sstep(0.75, 0.6, s))

	def spread(M, u, span, above, f):
		c = mix(fill(M["p"], rgb("1f1e20")), white, sstep(0.66, 0.74, u) * sstep(0.95, 0.75, span))
		return mix(fill(M["p"], rgb("aaa8a3")), c, above)

	def sec(t, a, j, n, below, p):
		return mix(mix(np.tile(white, (len(t), 1)), black, sstep(0.60, 0.68, t)), rgb("aaa8a3"), below * 0.7)

	def prim(t, a, j, n, below, p):
		c = mix(np.tile(black, (len(t), 1)), white, sstep(0.45, 0.35, np.abs(t - 0.3) * 2.2 + 0.75 * j / (n - 1)))
		return mix(c, rgb("8d8b87"), below * 0.7)

	def bill_col(M, bl):
		return mix(fill(M["p"], orange), rgb("d08a35"), sstep(0.8, 1.0, bl[0]) * 0.6), np.zeros(len(M["p"]))
	return {"id": "oystercatcher", "voxel": 0.0020, "tris": 2000, "tex": 512, "k": 0.017, "relief": 0.4,
		"body": ([(0.1850, -0.0700), (0.1730, -0.0230), (0.1640, 0.0300), (0.1620, 0.0900)], [0.0440, 0.0550, 0.0470, 0.0210]),
		"neck": ([(0.1870, -0.0750), (0.2130, -0.0960), (0.2310, -0.1050)], [0.0400, 0.0290, 0.0225]), "pivot": (0.187, -0.073), "neck_r": 0.034,
		"head": ((0.2440, -0.1140), (0.0222, 0.0225, 0.0290)), "bill": cone_bill(0.0980, 0.2400, -0.1360, 0.0066, 0.62, 0.0080), "bill_col": bill_col,
		"eye": {"at": (0.0188, 0.2470, -0.1230), "r": 0.0045, "iris": "a51d10", "pupil": 0.80}, "lid": rgb("b53a16"),
		"leg": {"hip": (0.0230, 0.1350, 0.0050), "ankle": (0.0250, 0.0830, 0.0160), "foot": (0.0250, 0.0048, 0.0010), "r": 0.0039, "thigh": 0.0165, "toe": 0.0350, "toe_r": 0.0036, "back": 0},
		"leg_col": rgb("a8605a"), "coat": coat,
		"fold": {"a": (0.0410, 0.1870, -0.0400), "b": (0.0240, 0.1700, 0.1050), "thick": 0.0150, "deep": 0.0330, "k": 0.004, "tip": 0.050, "w": 0.0170}, "folded": folded, "foldf": solid(rgb("1f1e20")),
		"tail": {"at": (0.1630, 0.0880), "len": 0.080, "w": 0.0200, "n": 9, "spread": 7, "up": -4, "root_w": 0.0110}, "rect": lambda t, a, j, n, below, p: mix(np.tile(white, (len(t), 1)), black, sstep(0.55, 0.62, t)),
		"prim": prim, "sec": sec, "spread": spread}


def oystercatcher():
	return bird(_oyster())


def oystercatcher_fly():
	d = _oyster()
	return bird(fly(d, body=([(-0.0020, -0.0750), (-0.0060, -0.0250), (-0.0040, 0.0300), (0.0020, 0.0950)], [0.0410, 0.0500, 0.0420, 0.0190]),
		neck=([(0.0000, -0.0800), (0.0060, -0.1130), (0.0090, -0.1310)], [0.0380, 0.0290, 0.0222]), head=((0.0120, -0.1440), (0.0220, 0.0220, 0.0290)), pivot=(0.0, -0.080),
		eye={**d["eye"], "at": (0.0187, 0.0150, -0.1530)}, bill=cone_bill(0.0980, 0.0080, -0.1660, 0.0066, 0.62, 0.0080), tail={**d["tail"], "at": (0.0020, 0.0920), "spread": 26, "up": 0, "w": 0.026},
		wing={"ns": 10, "np": 10, "fan_q": (0, 0.3, 0.6, 1), "fan": (76, 52, 30, 11), "shoulder": (0.0360, 0.0160, -0.0380), "wrist": (0.1700, 0.0210, -0.0820), "hand": (0.2550, 0.0210, -0.0540),
			"chord": 0.0300, "sec": (0.098, 0.092), "prim": (0.098, 0.120, 0.158, 0.188, 0.200), "pw": 0.0250, "ptip": 0.5, "fat": 0.18}, thick=0.0010))


# ------------------------------------------------------------------ mallards
def _duck(hen):
	green, white, chest, grey, dark = rgb("163a2a"), rgb("bdbab3"), rgb("4a2a1c"), rgb("85827c"), rgb("171718")
	tawny, brown = rgb("86684a"), rgb("33241a")

	def coat(M):
		q, u, ang, p = M["hq"], M["u"], M["ang"], M["p"]
		if hen:
			c = mix(fill(p, tawny), rgb("96795a"), sstep(1.4, 2.4, ang))
			hc = mix(fill(p, rgb("9c8260")), brown, sstep(0.55, 0.72, fbm(p * (1.5, 1, 0.5), 260, 5)) * 0.8)
			hc = mix(hc, brown, np.maximum(sstep(0.45, 0.65, q[:, 1]) * sstep(0.7, 0.45, q[:, 0]), sstep(0.24, 0.1, np.abs(q[:, 1] - 0.12)) * sstep(0.35, 0.5, q[:, 0])) * 0.85)
			return mix(c, hc, M["head"])
		fine = 0.5 + 0.5 * np.sin((p[:, 2] + 0.004 * np.sin(p[:, 1] * 300)) * 1400)
		c = mix(fill(p, grey), grey * 0.78, fine * 0.5)
		c = mix(c, rgb("5d5248"), sstep(1.1, 0.7, ang))
		c = mix(c, chest, sstep(0.24, 0.17, u + 0.05 * (M["ns"](50) - 0.5)))
		c = mix(c, dark, sstep(0.80, 0.86, u))
		hc = mix(fill(p, green), rgb("23304e"), sstep(0.1, 0.9, q[:, 2]) * sstep(-0.8, 0.0, q[:, 1]) * 0.6)
		ring = sstep(0.30, 0.18, np.abs(q[:, 1] + 1.95))
		hc = mix(hc, white, ring)
		hc = mix(hc, chest, sstep(-2.15, -2.3, q[:, 1]))
		return mix(c, hc, M["head"])

	def scale(M, e, q, idn, col):
		ring = sstep(0.12, 0.05, np.abs(np.hypot(e * 1.1 - 0.25, q * 0.7) - 0.42))
		c = mix(col, brown, sstep(0.75, 0.55, np.hypot(e * 1.0 - 0.35, q * 0.75)) * (0.75 + 0.25 * idn))
		return mix(c, tawny * 0.95, ring * 0.6)

	def folded(M, s, t, f):
		c = mix(fill(M["p"], tawny * 0.9 if hen else rgb("6e665e")), brown if hen else rgb("5a524b"), (1 - f["edge"]) * (0.8 if hen else 0.4))
		spec = sstep(0.09, 0.075, np.abs(s - 0.60)) * sstep(-0.05, -0.2, t)
		rim = sstep(0.115, 0.10, np.abs(s - 0.60)) * sstep(-0.05, -0.2, t)
		return mix(mix(c, white, rim), rgb("28377a"), spec)

	def spread(M, u, span, above, f):
		c = mix(fill(M["p"], rgb("6e665e") if not hen else tawny * 0.85), brown, (1 - f["edge"]) * (0.7 if hen else 0.15))
		c = mix(c, white, sstep(0.04, 0.02, np.abs(u - 0.93)) * sstep(0.6, 0.5, span))
		return mix(fill(M["p"], white * 0.95), c, above)

	def sec(t, a, j, n, below, p):
		c = mix(np.tile(rgb("28377a"), (len(t), 1)), dark, sstep(0.78, 0.82, t))
		return mix(mix(c, white, sstep(0.88, 0.92, t)), rgb("a5a29c"), below * 0.85)

	def rect(t, a, j, n, below, p):
		if hen:
			return mix(np.tile(tawny, (len(t), 1)), brown, sstep(0.5, 0.2, np.abs(np.mod(t * 3.5 - np.abs(a) * 0.5, 1) - 0.5)) * 0.7)
		mid = np.abs(j - (n - 1) / 2) < 1.2
		return mix(np.tile(white, (len(t), 1)), dark, mid * 1.0)

	def bill_col(M, bl):
		c = fill(M["p"], rgb("a8672a") if hen else rgb("a99a2c"))
		if hen:
			c = mix(c, rgb("4a3526"), sstep(0.1, 0.4, bl[1]) * sstep(0.95, 0.7, bl[0]) * 0.8)
		nail = sstep(0.93, 0.97, bl[0])
		return mix(c, rgb("2a2620"), nail), np.zeros(len(M["p"]))
	d = {"id": "duck_hen" if hen else "duck", "voxel": 0.0026, "tris": 2100, "tex": 512, "k": 0.022, "relief": 0.45,
		"body": ([(0.0640, -0.1200), (0.0580, -0.0400), (0.0600, 0.0500), (0.0820, 0.1450)], [0.0600, 0.0790, 0.0740, 0.0270]), "flat": (1.18, 0.86),
		"neck": ([(0.0800, -0.1220), (0.1200, -0.1480), (0.1640, -0.1560)], [0.0500, 0.0330, 0.0270]), "pivot": (0.092, -0.128), "neck_r": 0.04,
		"head": ((0.1960, -0.1680), (0.0295, 0.0330, 0.0400)), "face": [((0.0120, 0.1880, -0.1820), (0.0170, 0.0190, 0.0240))],
		"bill": [([(0.1900, -0.1950), (0.1830, -0.2180), (0.1780, -0.2430), (0.1770, -0.2600)], [0.0120, 0.0105, 0.0120, 0.0085], (1.05, 0.50))], "bill_col": bill_col, "neck_flow": -1.0,
		"eye": {"at": (0.0262, 0.2040, -0.1820), "r": 0.0050, "iris": "2a160c"},
		"leg_col": rgb("b55a1f"), "coat": coat,
		"fold": {"a": (0.0700, 0.0880, -0.0780), "b": (0.0400, 0.0960, 0.1250), "thick": 0.0200, "deep": 0.0420, "k": 0.006, "tip": 0.050, "w": 0.0220}, "folded": folded, "foldf": solid(rgb("4d443c")),
		"tail": {"at": (0.0860, 0.1440), "len": 0.085, "w": 0.0270, "n": 9, "spread": 16, "up": 16, "root_w": 0.0180}, "rect": rect, "prim": solid(rgb("5c534b"), rgb("9d9993"), rgb("453d36"), 0.75), "sec": sec, "spread": spread}
	if hen:
		d["scale"] = scale
		d["feather"] = (13, 10)
	return d


def duck():
	return bird(_duck(False))


def duck_hen():
	return bird(_duck(True))


def duck_fly():
	d = _duck(False)
	return bird(fly(d, body=([(-0.0040, -0.1300), (-0.0080, -0.0400), (-0.0040, 0.0550), (0.0080, 0.1500)], [0.0540, 0.0680, 0.0600, 0.0250]), flat=(1.1, 0.92),
		neck=([(0.0020, -0.1350), (0.0120, -0.2050), (0.0200, -0.2650)], [0.0470, 0.0320, 0.0265]), head=((0.0280, -0.2950), (0.0290, 0.0310, 0.0400)), face=[((0.0120, 0.0210, -0.3090), (0.0170, 0.0180, 0.0240))], pivot=(0.002, -0.135),
		eye={**d["eye"], "at": (0.0260, 0.0350, -0.3090)}, bill=[([(0.0210, -0.3220), (0.0140, -0.3450), (0.0090, -0.3700), (0.0080, -0.3870)], [0.0120, 0.0105, 0.0120, 0.0085], (1.05, 0.50))],
		tail={**d["tail"], "at": (0.0080, 0.1480), "up": 2, "spread": 30},
		wing={"ns": 10, "np": 10, "fan_q": (0, 0.3, 0.6, 1), "fan": (76, 50, 28, 10), "shoulder": (0.0520, 0.0260, -0.0520), "wrist": (0.1950, 0.0300, -0.0950), "hand": (0.2850, 0.0300, -0.0660),
			"chord": 0.0370, "sec": (0.110, 0.105), "prim": (0.112, 0.130, 0.160, 0.180, 0.184), "pw": 0.0270, "ptip": 0.45, "fat": 0.18}, thick=0.0010))


def duckling():
	yellow, brown = rgb("a8823a"), rgb("3a2a1c")

	def coat(M):
		q, u, ang, p = M["hq"], M["u"], M["ang"], M["p"]
		w = 0.2 * (M["ns"](170) - 0.5)
		c = mix(fill(p, yellow), brown, sstep(1.55, 1.2, ang + w))
		c = mix(c, yellow, sstep(0.10, 0.06, np.hypot(u - 0.72, (ang - 0.75) * 0.25)) * 0.8)
		h = mix(fill(p, yellow * 1.08), brown, np.maximum(sstep(0.40, 0.62, q[:, 1] + 0.25 * q[:, 2] + w), sstep(0.18, 0.08, np.abs(q[:, 1] - 0.10 + w * 0.3)) * sstep(0.3, 0.5, q[:, 0])))
		return mix(c, h, M["head"])
	d = _duck(True)
	d.pop("scale")
	d.pop("feather")
	d = {**d, "id": "duckling", "voxel": 0.0011, "tris": 1500, "tex": 512, "k": 0.010, "coat": coat, "tile": 0.0, "relief": 0.0, "barb": 0.0013,
		"body": ([(0.0300, -0.0330), (0.0280, -0.0080), (0.0290, 0.0200), (0.0350, 0.0430)], [0.0260, 0.0320, 0.0300, 0.0120]), "flat": (1.1, 0.92),
		"neck": ([(0.0380, -0.0330), (0.0560, -0.0400), (0.0680, -0.0420)], [0.0240, 0.0195, 0.0185]), "pivot": (0.044, -0.036), "neck_r": 0.015,
		"head": ((0.0850, -0.0480), (0.0205, 0.0205, 0.0235)), "face": [((0.0080, 0.0800, -0.0560), (0.0120, 0.0120, 0.0140))],
		"bill": [([(0.0800, -0.0660), (0.0770, -0.0760), (0.0755, -0.0850), (0.0755, -0.0910)], [0.0064, 0.0056, 0.0060, 0.0042], (1.05, 0.55))], "bill_col": lambda M, bl: (mix(fill(M["p"], rgb("4a3f38")), rgb("8c6a4a"), sstep(0.88, 0.95, bl[0])), np.zeros(len(M["p"]))),
		"eye": {"at": (0.0180, 0.0885, -0.0560), "r": 0.0034, "iris": "120c0a"},
		"fold": {"a": (0.0290, 0.0400, -0.0120), "b": (0.0270, 0.0370, 0.0180), "thick": 0.0060, "deep": 0.0100, "k": 0.004, "tip": 0.006, "w": 0.0050, "n": 1}, "folded": lambda M, s, t, f: fill(M["p"], rgb("5a432a")), "foldf": solid(rgb("5a432a")),
		"tail": {"at": (0.0370, 0.0420), "len": 0.020, "w": 0.0080, "n": 4, "spread": 14, "up": 28, "root_w": 0.0040}, "rect": solid(brown)}
	return bird(d)


def tern_chick():
	"""Tern Rocks' broods (planet/planets/tidewell/outer_props.gd): speckled down, a short pointed bill."""
	buff, spot, pale = rgb("9c8260"), rgb("33281d"), rgb("c9b999")

	def coat(M):
		q, ang, p = M["hq"], M["ang"], M["p"]
		s = sstep(0.60, 0.68, noise(p, 150, 9)) * 0.9
		c = mix(fill(p, buff), spot, s * sstep(2.3, 1.7, ang))
		c = mix(c, pale, sstep(1.7, 2.4, ang))
		h = mix(fill(p, buff * 1.05), spot, sstep(0.60, 0.68, noise(p, 210, 4)) * sstep(-0.1, 0.25, q[:, 1]))
		h = mix(h, pale, sstep(0.0, -0.45, q[:, 1]) * 0.8)
		return mix(c, h, M["head"])
	d = _duck(True)
	d.pop("scale")
	d.pop("feather")
	d = {**d, "id": "tern_chick", "voxel": 0.0011, "tris": 1500, "tex": 512, "k": 0.010, "coat": coat, "tile": 0.0, "relief": 0.0, "barb": 0.0013,
		"body": ([(0.0340, -0.0290), (0.0300, -0.0060), (0.0310, 0.0180), (0.0360, 0.0370)], [0.0270, 0.0325, 0.0300, 0.0130]), "flat": (1.04, 0.98),
		"neck": ([(0.0420, -0.0280), (0.0600, -0.0340), (0.0710, -0.0360)], [0.0250, 0.0215, 0.0205]), "pivot": (0.046, -0.032), "neck_r": 0.015,
		"head": ((0.0850, -0.0400), (0.0225, 0.0215, 0.0240)), "face": [((0.0085, 0.0795, -0.0490), (0.0120, 0.0115, 0.0130))],
		"bill": [([(0.0815, -0.0590), (0.0805, -0.0700), (0.0785, -0.0800), (0.0770, -0.0850)], [0.0060, 0.0044, 0.0024, 0.0009], (0.85, 1.0))],
		"bill_col": lambda M, bl: (mix(fill(M["p"], rgb("b5512a")), rgb("1c1614"), sstep(0.66, 0.80, bl[0])), np.zeros(len(M["p"]))),
		"eye": {"at": (0.0190, 0.0890, -0.0480), "r": 0.0037, "iris": "120c0a"},
		"fold": {"a": (0.0300, 0.0420, -0.0080), "b": (0.0275, 0.0380, 0.0210), "thick": 0.0070, "deep": 0.0110, "k": 0.004, "tip": 0.006, "w": 0.0050, "n": 1}, "folded": lambda M, s, t, f: mix(fill(M["p"], buff * 0.85), spot, sstep(0.58, 0.66, noise(M["p"], 170, 21))), "foldf": solid(buff * 0.8),
		"tail": {"at": (0.0370, 0.0360), "len": 0.012, "w": 0.0070, "n": 3, "spread": 12, "up": 20, "root_w": 0.0040}, "rect": solid(buff * 0.8)}
	if "leg_col" in d:
		d["leg_col"] = rgb("a84f26")
	return bird(d)


SPECS = {f.__name__: f for f in (gull, gull_fly, hooded_gull, hooded_gull_fly, tern, tern_fly, oystercatcher, oystercatcher_fly, duck, duck_hen, duck_fly, duckling, tern_chick)}
