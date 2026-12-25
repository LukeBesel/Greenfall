"""Long-legged and big water birds: heron, crane, flamingo, pelican, cormorant."""
import numpy as np

from birds import bird, cone_bill, rgb
from birds_town import fly
from birds_water import solid
from fur import fill
from sculpt import mix, sstep

FAN = {"fan_q": (0, 0.3, 0.6, 1), "fan": (78, 55, 32, 9)}
WHITE = rgb("bcbab4")


def plain_wing(cover, edge, quills, under):
	"""Coverts of one colour with pale edges, then long feathers of another."""
	def folded(M, s, t, f):
		c = mix(fill(M["p"], cover), edge, f["edge"] * 0.6)
		return mix(c, quills, sstep(0.74, 0.86, s - 0.12 * t))

	def spread(M, u, span, above, f):
		return mix(fill(M["p"], under), mix(fill(M["p"], cover), edge, f["edge"] * 0.6), above)
	return folded, spread


def big_wing(half, chord, y, z, sec, prim, pw, **kw):
	"""A broad, fingered wing of half a span `half`."""
	return {"ns": 12, "np": 10, **FAN, "shoulder": (chord * 1.05, y, z + chord * 0.6), "wrist": (half * 0.42, y + chord * 0.12, z - chord * 0.5), "hand": (half * 0.62, y + chord * 0.12, z - chord * 0.05),
		"chord": chord, "sec": sec, "prim": tuple(half * 0.40 * k for k in prim), "pw": pw, "ptip": 0.45, "fat": 0.18, **kw}


# ------------------------------------------------------------------ grey heron
def _heron():
	grey, black, yellow = rgb("6f7680"), rgb("17181c"), rgb("b98a2e")
	folded, spread = plain_wing(grey, rgb("8b929b"), rgb("2b2e35"), rgb("7d838b"))

	def coat(M):
		q, u, ang, p = M["hq"], M["u"], M["ang"], M["p"]
		c = mix(fill(p, WHITE * 0.95), grey, sstep(1.9, 1.5, ang))
		c = mix(c, black, sstep(0.10, 0.04, np.abs(ang - 2.1)) * sstep(0.1, 0.25, u) * 0.8)
		neck = fill(p, rgb("a9a7a3"))
		dash = sstep(0.0065, 0.004, np.abs(M["ax"] - 0.007)) * sstep(0.35, 0.6, 0.5 + 0.5 * np.sin(M["y"] * 330)) * sstep(0.1, -0.2, M["n"][:, 2])
		neck = mix(neck, black, dash * sstep(-1.6, -2.2, q[:, 1]))
		hd = mix(fill(p, WHITE), black, sstep(0.10, 0.30, q[:, 1] + 0.30 * q[:, 2] - 0.05) * sstep(0.25, 0.5, q[:, 0] + 0.5 * sstep(0.2, 0.9, q[:, 2])))
		neck = mix(neck, hd, sstep(-1.5, -1.0, q[:, 1]))
		return mix(c, neck, M["head"])

	def bill_col(M, bl):
		return mix(fill(M["p"], yellow), rgb("7c5a24"), sstep(0.1, 0.6, bl[1]) * 0.6), np.zeros(len(M["p"]))
	return {"id": "heron", "voxel": 0.0030, "tris": 2300, "tex": 512, "k": 0.022, "relief": 0.4, "thick": 0.0013,
		"body": ([(0.4950, -0.0900), (0.4700, -0.0200), (0.4450, 0.0600), (0.4260, 0.1350)], [0.0430, 0.0680, 0.0590, 0.0240]),
		"neck": ([(0.5050, -0.0850), (0.5500, -0.1380), (0.6100, -0.1300), (0.6650, -0.0950), (0.7250, -0.1000), (0.7650, -0.1300)], [0.0420, 0.0270, 0.0195, 0.0170, 0.0165, 0.0175]), "pivot": (0.520, -0.095), "neck_r": 0.05,
		"head": ((0.7780, -0.1560), (0.0225, 0.0235, 0.0480), 4), "bill": cone_bill(0.1350, 0.7720, -0.1960, 0.0120, 0.62, 0.0060), "bill_col": bill_col, "neck_flow": -1.0, "bill_edge": 0.0012,
		"eye": {"at": (0.0190, 0.7820, -0.1780), "r": 0.0055, "iris": "c9a21c", "pupil": 0.82}, "lid": rgb("8d7a34"),
		"leg": {"hip": (0.0290, 0.4350, 0.0100), "ankle": (0.0300, 0.2300, 0.0260), "foot": (0.0300, 0.0070, 0.0080), "r": 0.0062, "thigh": 0.0240, "toe": 0.0640, "toe_r": 0.0050, "back": 0.6},
		"leg_col": rgb("6b5a3e"), "coat": coat,
		"fold": {"a": (0.0500, 0.5000, -0.0500), "b": (0.0330, 0.4500, 0.1500), "thick": 0.0190, "deep": 0.0500, "k": 0.005, "tip": 0.055, "w": 0.0290}, "folded": folded, "foldf": solid(rgb("25282e")),
		"tail": {"at": (0.4300, 0.1300), "len": 0.115, "w": 0.0300, "n": 7, "spread": 8, "up": -18, "root_w": 0.0150}, "rect": solid(grey), "spread": spread,
		"prim": solid(rgb("24272d"), rgb("4c5058")), "sec": solid(rgb("343840"), rgb("5a5f67"))}


def heron():
	return bird(_heron())


def heron_fly():
	d = _heron()
	return bird(fly(d, body=([(0.0900, -0.1050), (0.0850, -0.0200), (0.0880, 0.0700), (0.0980, 0.1500)], [0.0430, 0.0620, 0.0520, 0.0230]),
		neck=([(0.0900, -0.1100), (0.0700, -0.1650), (0.0830, -0.2150), (0.1200, -0.1950), (0.1420, -0.2100), (0.1430, -0.2400)], [0.0400, 0.0330, 0.0250, 0.0210, 0.0190, 0.0185]), pivot=(0.090, -0.115),
		head=((0.1420, -0.2700), (0.0225, 0.0230, 0.0480)), eye={**d["eye"], "at": (0.0190, 0.1460, -0.2920)}, bill=cone_bill(0.1350, 0.1370, -0.3100, 0.0120, 0.62, 0.0050),
		trail=[([(0.0200, 0.0800, 0.1200), (0.0170, 0.0880, 0.2700), (0.0150, 0.0930, 0.4300), (0.0170, 0.0900, 0.5000)], [0.0160, 0.0070, 0.0060, 0.0035])], trail_r=0.0060,
		tail={**d["tail"], "at": (0.0980, 0.1450), "up": 0, "spread": 24, "w": 0.040}, wing=big_wing(0.790, 0.052, 0.110, -0.060, (0.185, 0.190), (0.62, 0.74, 0.92, 1.0, 0.98), 0.050)))


# ------------------------------------------------------------------ crane
def _crane():
	black = rgb("141416")
	folded0, spread0 = plain_wing(WHITE, WHITE * 1.05, WHITE, WHITE * 0.95)

	def folded(M, s, t, f):
		return mix(folded0(M, s, t, f), black, sstep(0.62, 0.72, s - 0.15 * t))

	d = _heron()
	d.update({"id": "crane", "folded": folded, "spread": spread0, "foldf": solid(black), "rect": solid(WHITE), "sec": solid(black, rgb("3a3a3c")), "prim": solid(WHITE, WHITE * 0.95), "leg_col": rgb("2a2829"),
		"body": ([(0.4650, -0.1000), (0.4500, -0.0200), (0.4350, 0.0700), (0.4300, 0.1500)], [0.0480, 0.0760, 0.0660, 0.0280]),
		"neck": ([(0.4750, -0.1000), (0.5300, -0.1550), (0.6000, -0.1640), (0.6700, -0.1500), (0.7300, -0.1560)], [0.0480, 0.0300, 0.0205, 0.0175, 0.0175]), "pivot": (0.485, -0.110),
		"head": ((0.7550, -0.1780), (0.0220, 0.0235, 0.0380), 8), "bill": cone_bill(0.1150, 0.7480, -0.2080, 0.0095, 0.65, 0.0100), "bill_col": lambda M, bl: (mix(fill(M["p"], rgb("6e6a50")), rgb("a89c74"), sstep(0.5, 1.0, bl[0])), np.zeros(len(M["p"]))),
		"eye": {"at": (0.0188, 0.7590, -0.1920), "r": 0.0050, "iris": "4a1a0c"}, "lid": black,
		"leg": {"hip": (0.0320, 0.4050, 0.0150), "ankle": (0.0330, 0.2250, 0.0300), "foot": (0.0330, 0.0070, 0.0100), "r": 0.0066, "thigh": 0.0260, "toe": 0.0560, "toe_r": 0.0052, "back": 0.25},
		"fold": {"a": (0.0560, 0.4750, -0.0600), "b": (0.0370, 0.4450, 0.1550), "thick": 0.0200, "deep": 0.0560, "k": 0.005, "tip": 0.060, "w": 0.0360, "off": (0, -0.045, 0)},
		"tail": {"at": (0.4300, 0.1450), "len": 0.085, "w": 0.0300, "n": 7, "spread": 8, "up": -20, "root_w": 0.0150}})
	return d


def _crane_coat(neck_black):
	"""White; black from the face down the front of the neck."""
	black, red = rgb("141416"), rgb("9c2417")

	def coat(M):
		q, p = M["hq"], M["p"]
		c = fill(p, WHITE)
		hd = mix(c, black, neck_black(M))
		hd = mix(hd, WHITE, sstep(0.05, 0.4, q[:, 2]) * sstep(-1.0, -0.5, q[:, 1]))
		hd = mix(hd, red, sstep(0.45, 0.62, q[:, 1]) * sstep(0.55, 0.25, q[:, 2]))
		return mix(c, hd, M["head"])
	return coat


def crane():
	d = _crane()
	d["coat"] = _crane_coat(lambda M: np.maximum(sstep(0.35, 0.15, M["hq"][:, 1]) * sstep(0.565, 0.600, M["y"] + 0.02 * (M["ns"](40) - 0.5)), 0))
	return bird(d)


def crane_fly():
	d = _crane()
	d["coat"] = _crane_coat(lambda M: sstep(0.35, 0.10, M["hq"][:, 1]) * sstep(-0.330, -0.370, M["z"]))
	return bird(fly(d, body=([(0.0980, -0.1150), (0.0940, -0.0200), (0.0980, 0.0750), (0.1080, 0.1600)], [0.0460, 0.0680, 0.0560, 0.0250]),
		neck=([(0.1000, -0.1200), (0.1050, -0.2300), (0.1100, -0.3500), (0.1180, -0.4500)], [0.0440, 0.0260, 0.0190, 0.0180]), pivot=(0.100, -0.120), head=((0.1220, -0.4850), (0.0215, 0.0225, 0.0390)),
		eye={**d["eye"], "at": (0.0186, 0.1270, -0.5000)}, bill=cone_bill(0.1150, 0.1180, -0.5170, 0.0095, 0.65, 0.0060),
		trail=[([(0.0210, 0.0900, 0.1300), (0.0180, 0.0980, 0.2700), (0.0160, 0.1000, 0.4300), (0.0180, 0.0960, 0.5100)], [0.0180, 0.0074, 0.0064, 0.0036])], trail_r=0.0064,
		tail={**d["tail"], "at": (0.1080, 0.1550), "up": 0, "spread": 22, "w": 0.040}, wing=big_wing(1.060, 0.060, 0.122, -0.065, (0.200, 0.205), (0.55, 0.68, 0.90, 1.0, 0.98), 0.056)))


# ------------------------------------------------------------------ flamingo
def _flamingo():
	pink, deep, black = rgb("d0766f"), rgb("b93a34"), rgb("19151a")

	def folded(M, s, t, f):
		c = mix(fill(M["p"], rgb("cd6460")), deep, f["edge"] * 0.35 + 0.35 * sstep(0.35, 0.1, s))
		return mix(c, rgb("d8908a"), sstep(0.7, 0.9, s) * 0.8)

	def spread(M, u, span, above, f):
		return mix(mix(fill(M["p"], deep), rgb("cd6460"), sstep(0.3, 0.8, u)), rgb("d8908a"), f["edge"] * 0.4)

	def coat(M):
		p = M["p"]
		return mix(fill(p, pink), rgb("dc9890"), M["ns"](14) * 0.8) * (1 - 0.06 * M["head"])[:, None]

	def bill_col(M, bl):
		c = mix(fill(M["p"], rgb("b9a49a")), rgb("cc6a62"), sstep(0.25, 0.5, bl[0]) * 0.7)
		c = mix(c, black, sstep(0.60, 0.66, bl[0]))
		return mix(c, c * 0.45, sstep(0.13, 0.05, np.abs(bl[1] + 0.1))), np.zeros(len(M["p"]))
	return {"id": "flamingo", "voxel": 0.0042, "tris": 2500, "tex": 512, "k": 0.03, "relief": 0.4, "thick": 0.0018,
		"body": ([(0.8850, -0.1100), (0.8400, -0.0250), (0.8080, 0.0700), (0.7950, 0.1600)], [0.0560, 0.0930, 0.0840, 0.0330]),
		"neck": ([(0.8900, -0.1200), (0.9300, -0.2050), (1.0200, -0.2150), (1.1200, -0.1550), (1.2300, -0.1150), (1.3300, -0.1350), (1.3850, -0.1900)], [0.0500, 0.0310, 0.0250, 0.0225, 0.0215, 0.0210, 0.0230]), "pivot": (0.900, -0.130), "neck_r": 0.06, "neck_flow": -1.0,
		"head": ((1.3850, -0.2220), (0.0270, 0.0310, 0.0440), 14),
		"bill": [([(1.3780, -0.2580), (1.3670, -0.2880), (1.3370, -0.3130), (1.2980, -0.3160)], [0.0230, 0.0225, 0.0195, 0.0060], (0.72, 1.0))], "bill_col": bill_col, "bill_edge": 0.0015,
		"eye": {"at": (0.0232, 1.3910, -0.2370), "r": 0.0062, "iris": "c0a430", "pupil": 0.80}, "lid": rgb("c07068"),
		"leg": {"hip": (0.0350, 0.8000, 0.0150), "ankle": (0.0360, 0.4300, 0.0330), "foot": (0.0360, 0.0100, 0.0120), "r": 0.0085, "thigh": 0.0280, "toe": 0.0780, "toe_r": 0.0070, "web": True, "back": 0},
		"leg_col": rgb("c65c58"), "coat": coat,
		"fold": {"a": (0.0700, 0.8800, -0.0600), "b": (0.0430, 0.8180, 0.1700), "thick": 0.0240, "deep": 0.0660, "k": 0.007, "tip": 0.055, "w": 0.0360}, "folded": folded, "foldf": solid(rgb("cd6460")),
		"tail": {"at": (0.7980, 0.1550), "len": 0.080, "w": 0.0330, "n": 7, "spread": 9, "up": -22, "root_w": 0.0180}, "rect": solid(pink), "prim": solid(black, rgb("2a2024")), "sec": solid(black, rgb("2a2024")), "spread": spread}


def flamingo():
	return bird(_flamingo())


def flamingo_rest():
	"""On one leg, the neck laid back and the bill in its feathers."""
	d = _flamingo()
	d["id"] = "flamingo_rest"
	d["neck"] = ([(0.8850, -0.1250), (0.8950, -0.2050), (0.9600, -0.2250), (1.0150, -0.1700), (1.0150, -0.0900), (0.9850, -0.0300)], [0.0520, 0.0330, 0.0265, 0.0240, 0.0235, 0.0245])
	d["head"] = ((0.9600, 0.0100), (0.0275, 0.0300, 0.0420), 30)
	d["face"] = []
	d["bill"] = [([(0.9450, 0.0420), (0.9250, 0.0650), (0.9020, 0.0800)], [0.0200, 0.0190, 0.0120], (0.75, 1.0))]
	d["bill_col"] = lambda M, bl: (mix(fill(M["p"], rgb("b9a49a")), rgb("cc6a62"), sstep(0.3, 0.8, bl[0]) * 0.7), np.zeros(len(M["p"])))
	d["eye"] = {**d["eye"], "at": (0.0238, 0.9660, 0.0130)}
	d["pivot"] = (0.895, -0.120)
	d["leg"] = {**d["leg"], "one": True, "hip": (0.0080, 0.8000, 0.0100), "ankle": (0.0030, 0.4300, 0.0250), "foot": (0.0000, 0.0100, 0.0060), "out": 0}
	d["leg_part"] = 3
	return bird(d)


def flamingo_feed():
	"""The bill upside down in the water."""
	d = _flamingo()
	d["id"] = "flamingo_feed"
	d["body"] = ([(0.8600, -0.1150), (0.8300, -0.0250), (0.8150, 0.0700), (0.8150, 0.1600)], d["body"][1])
	d["neck"] = ([(0.8600, -0.1250), (0.8500, -0.2150), (0.7600, -0.2750), (0.6200, -0.2650), (0.4600, -0.2050), (0.3000, -0.1750), (0.1650, -0.1900)], d["neck"][1])
	d["head"] = ((0.1250, -0.1880), (0.0270, 0.0440, 0.0310), 10)
	d["bill"] = [([(0.0900, -0.1800), (0.0620, -0.1680), (0.0370, -0.1420), (0.0300, -0.1080)], [0.0230, 0.0225, 0.0195, 0.0060], (0.72, 1.0))]
	d["eye"] = {**d["eye"], "at": (0.0232, 0.1120, -0.1920)}
	d["pivot"] = (0.850, -0.135)
	d["fold"] = {**d["fold"], "a": (0.0700, 0.8620, -0.0600), "b": (0.0430, 0.8300, 0.1700)}
	d["tail"] = {**d["tail"], "at": (0.8150, 0.1550)}
	return bird(d)


def flamingo_fly():
	d = _flamingo()
	return bird(fly(d, body=([(0.0, -0.1250), (-0.0080, -0.0300), (-0.0020, 0.0750), (0.0080, 0.1700)], [0.0560, 0.0840, 0.0720, 0.0300]),
		neck=([(0.0020, -0.1350), (0.0, -0.2500), (-0.0050, -0.4200), (0.0050, -0.5700), (0.0180, -0.6500)], [0.0500, 0.0290, 0.0230, 0.0215, 0.0225]), pivot=(0.0, -0.130), neck_flow=0.0,
		head=((0.0200, -0.6900), (0.0270, 0.0310, 0.0440), 8), bill=[([(0.0130, -0.7260), (0.0030, -0.7560), (-0.0260, -0.7830), (-0.0650, -0.7880)], [0.0230, 0.0225, 0.0195, 0.0060], (0.72, 1.0))], eye={**d["eye"], "at": (0.0232, 0.0270, -0.7060)},
		trail=[([(0.0240, -0.0100, 0.1300), (0.0200, 0.0, 0.3500), (0.0190, 0.0020, 0.7000), (0.0210, -0.0040, 0.8400)], [0.0190, 0.0095, 0.0085, 0.0050])], trail_r=0.0085,
		tail={**d["tail"], "at": (0.0080, 0.1650), "up": 0, "spread": 20}, wing=big_wing(0.780, 0.054, 0.034, -0.065, (0.170, 0.165), (0.60, 0.72, 0.92, 1.0, 0.99), 0.046)))


# ------------------------------------------------------------------ pelican
def _pelican():
	brown, white, dark = rgb("5c5248"), rgb("b7b0a0"), rgb("1f1a18")
	folded, spread = plain_wing(brown, rgb("8c8071"), rgb("2a2522"), rgb("7d7468"))

	def coat(M):
		q, u, ang, p = M["hq"], M["u"], M["ang"], M["p"]
		c = mix(fill(p, rgb("3b322c")), brown, sstep(1.9, 1.4, ang))
		nk = mix(fill(p, white), rgb("4a2c1c"), sstep(0.25, 0.6, M["n"][:, 2] + 0.1 * (M["ns"](30) - 0.5)) * sstep(-0.9, -1.5, q[:, 1]))
		nk = mix(nk, rgb("bca25e"), sstep(0.1, 0.6, q[:, 1]) * 0.7)
		return mix(c, nk, M["head"])

	def bill_col(M, bl):
		up = sstep(-0.1, 0.25, bl[1])
		c = mix(fill(M["p"], rgb("6b5648")), rgb("9a8c78"), up)
		c = mix(c, rgb("a5603a"), sstep(0.82, 0.95, bl[0]) * 0.8)
		fold = 0.5 + 0.5 * np.sin(bl[1] * 26 + bl[0] * 5)
		return c * (1 - 0.16 * fold * (1 - up))[:, None], (1 - up) * fold * 0.0006
	return {"id": "pelican", "voxel": 0.0036, "tris": 2300, "tex": 512, "k": 0.032, "relief": 0.4, "thick": 0.0018,
		"body": ([(0.3950, -0.1450), (0.3550, -0.0450), (0.3280, 0.0700), (0.3200, 0.2000)], [0.0800, 0.1160, 0.1030, 0.0420]),
		"neck": ([(0.4000, -0.1500), (0.4700, -0.2250), (0.5600, -0.2350), (0.6500, -0.1950), (0.7150, -0.2050)], [0.0750, 0.0450, 0.0350, 0.0320, 0.0320]), "pivot": (0.410, -0.160), "neck_r": 0.08, "neck_flow": -1.0,
		"head": ((0.7450, -0.2350), (0.0350, 0.0370, 0.0580), 10),
		"bill": [([(0.7220, -0.2750), (0.6850, -0.3650), (0.6350, -0.4850), (0.5880, -0.5950), (0.5700, -0.6250)], [0.0260, 0.0205, 0.0170, 0.0125, 0.0060], (1.0, 0.55)), ([(0.6900, -0.2750), (0.6480, -0.3500), (0.6150, -0.4500), (0.5980, -0.5400)], [0.0220, 0.0260, 0.0180, 0.0060], (0.55, 1.15))],
		"bill_col": bill_col, "bill_k": 0.010, "bill_edge": 0.003,
		"eye": {"at": (0.0300, 0.7530, -0.2590), "r": 0.0075, "iris": "b3a47c", "pupil": 0.80}, "lid": rgb("8a5a50"),
		"leg": {"hip": (0.0550, 0.2600, 0.0150), "ankle": (0.0580, 0.1050, 0.0350), "foot": (0.0580, 0.0100, 0.0050), "r": 0.0110, "thigh": 0.0420, "toe": 0.0900, "toe_r": 0.0085, "web": True, "back": 0.3},
		"leg_col": rgb("34302e"), "coat": coat,
		"fold": {"a": (0.0900, 0.3850, -0.0900), "b": (0.0540, 0.3420, 0.2350), "thick": 0.0310, "deep": 0.0760, "k": 0.008, "tip": 0.090, "w": 0.0420}, "folded": folded, "foldf": solid(dark),
		"tail": {"at": (0.3230, 0.1950), "len": 0.120, "w": 0.0460, "n": 8, "spread": 14, "up": -8, "root_w": 0.0270}, "rect": solid(rgb("4c443d")), "prim": solid(dark, rgb("4a433d")), "sec": solid(rgb("3a332e"), rgb("5e564d")), "spread": spread}


def pelican():
	return bird(_pelican())


def pelican_fly():
	d = _pelican()
	return bird(fly(d, body=([(0.0, -0.1700), (-0.0120, -0.0500), (-0.0050, 0.0800), (0.0080, 0.2150)], [0.0780, 0.1080, 0.0920, 0.0390]),
		neck=([(0.0, -0.1750), (0.0250, -0.2600), (0.0850, -0.2800), (0.1050, -0.2450), (0.1050, -0.2800)], [0.0750, 0.0600, 0.0450, 0.0380, 0.0350]), pivot=(0.0, -0.175), head=((0.0980, -0.3250), (0.0350, 0.0365, 0.0580), 6),
		bill=[([(0.0830, -0.3650), (0.0550, -0.4700), (0.0220, -0.6000), (0.0050, -0.7000), (-0.0050, -0.7350)], [0.0260, 0.0205, 0.0170, 0.0125, 0.0060], (1.0, 0.55)), ([(0.0550, -0.3650), (0.0250, -0.4500), (0.0060, -0.5600), (0.0050, -0.6500)], [0.0220, 0.0250, 0.0170, 0.0060], (0.55, 1.1))],
		eye={**d["eye"], "at": (0.0300, 0.1060, -0.3490)}, tail={**d["tail"], "at": (0.0080, 0.2100), "up": 0, "spread": 28, "w": 0.058},
		wing={**big_wing(1.110, 0.066, 0.050, -0.110, (0.205, 0.200), (0.50, 0.62, 0.86, 0.99, 0.98), 0.056), "ns": 14, "wrist": (0.520, 0.062, -0.160), "hand": (0.740, 0.062, -0.120)}))


# ------------------------------------------------------------------ cormorant
def _cormorant():
	black, bronze = rgb("15181b"), rgb("3a2f25")

	def coat(M):
		q, u, ang, p = M["hq"], M["u"], M["ang"], M["p"]
		c = mix(fill(p, black), rgb("14262a"), M["ns"](25) * 0.7)
		hd = mix(c, rgb("a9a49a"), sstep(0.20, 0.02, np.abs(q[:, 1] + 0.62 + 0.25 * q[:, 2])) * sstep(-0.95, -0.6, q[:, 2]) * sstep(0.75, 0.3, q[:, 2]))
		hd = mix(hd, rgb("b5872c"), sstep(-0.45, -0.7, q[:, 2]) * sstep(0.10, -0.15, q[:, 1]) * sstep(-1.3, -1.0, q[:, 1]))
		return mix(c, hd, M["head"])

	def folded(M, s, t, f):
		c = mix(fill(M["p"], bronze), rgb("0f0f10"), f["edge"])
		return mix(c, black, sstep(0.75, 0.9, s))

	def spread(M, u, span, above, f):
		return mix(fill(M["p"], rgb("1c1b1b")), mix(fill(M["p"], bronze), rgb("0f0f10"), f["edge"]), above)

	def bill_col(M, bl):
		return mix(mix(fill(M["p"], rgb("57534c")), rgb("8d8674"), sstep(0.1, -0.6, bl[1])), rgb("2b2826"), sstep(0.85, 0.97, bl[0])), np.zeros(len(M["p"]))
	return {"id": "cormorant", "voxel": 0.0030, "tris": 2200, "tex": 512, "k": 0.022, "relief": 0.5, "thick": 0.0013,
		"body": ([(0.3150, -0.0700), (0.2550, -0.0250), (0.1950, 0.0350), (0.1420, 0.1000)], [0.0500, 0.0760, 0.0730, 0.0320]),
		"neck": ([(0.3250, -0.0700), (0.3900, -0.1100), (0.4600, -0.1000), (0.5250, -0.0800), (0.5700, -0.0980)], [0.0480, 0.0330, 0.0245, 0.0215, 0.0220]), "pivot": (0.330, -0.080), "neck_r": 0.05, "neck_flow": -1.0,
		"head": ((0.5860, -0.1250), (0.0220, 0.0225, 0.0410), -4), "bill": cone_bill(0.0680, 0.5840, -0.1600, 0.0088, 0.68, 0.0000, 0.0085), "bill_col": bill_col, "bill_edge": 0.0010,
		"eye": {"at": (0.0190, 0.5920, -0.1390), "r": 0.0046, "iris": "17695a", "pupil": 0.76}, "lid": rgb("2b2a28"),
		"leg": {"hip": (0.0390, 0.1480, 0.0250), "ankle": (0.0420, 0.0600, 0.0400), "foot": (0.0420, 0.0070, 0.0050), "r": 0.0078, "thigh": 0.0310, "toe": 0.0660, "toe_r": 0.0060, "web": True, "back": 0.3},
		"leg_col": rgb("211f20"), "coat": coat,
		"fold": {"a": (0.0570, 0.3050, -0.0200), "b": (0.0370, 0.1650, 0.1080), "thick": 0.0200, "deep": 0.0480, "k": 0.005, "tip": 0.050, "w": 0.0270}, "folded": folded, "foldf": solid(black),
		"tail": {"at": (0.1420, 0.0950), "len": 0.160, "w": 0.0270, "n": 9, "spread": 9, "up": -34, "root_w": 0.0170, "round": 0.25}, "rect": solid(rgb("1b1b1d")), "prim": solid(rgb("1a191b"), rgb("2f2d2c")), "sec": solid(rgb("201d1b"), rgb("33302e")), "spread": spread}


def cormorant():
	return bird(_cormorant())


def cormorant_fly():
	d = _cormorant()
	return bird(fly(d, body=([(-0.0040, -0.1150), (-0.0100, -0.0300), (-0.0050, 0.0600), (0.0060, 0.1400)], [0.0480, 0.0680, 0.0590, 0.0270]),
		neck=([(-0.0020, -0.1200), (0.0100, -0.2100), (0.0240, -0.3100), (0.0330, -0.3750)], [0.0460, 0.0310, 0.0240, 0.0220]), pivot=(-0.002, -0.125), head=((0.0400, -0.4120), (0.0220, 0.0222, 0.0410)), neck_flow=0.0,
		eye={**d["eye"], "at": (0.0190, 0.0460, -0.4260)}, bill=cone_bill(0.0680, 0.0370, -0.4470, 0.0088, 0.68, 0.0000, 0.0085), tail={**d["tail"], "at": (0.0060, 0.1350), "up": 0, "spread": 20, "w": 0.036},
		wing={**big_wing(0.680, 0.044, 0.036, -0.075, (0.135, 0.130), (0.55, 0.70, 0.92, 1.0, 0.97), 0.036), "ns": 11}))


def cormorant_dry():
	"""Standing with its wings held out in the wind."""
	d = _cormorant()
	d["id"] = "cormorant_dry"
	d.pop("fold")
	w = {**big_wing(0.565, 0.042, 0.315, -0.060, (0.140, 0.140), (0.62, 0.72, 0.88, 0.95, 0.93), 0.034), "ns": 9, "np": 9, "droop": -0.75, "rise": -0.55}
	d["wing"] = w
	return bird(d)


SPECS = {f.__name__: f for f in (heron, heron_fly, crane, crane_fly, flamingo, flamingo_rest, flamingo_feed, flamingo_fly, pelican, pelican_fly, cormorant, cormorant_fly, cormorant_dry)}
