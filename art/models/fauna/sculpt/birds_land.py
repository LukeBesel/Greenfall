"""Owl, kite, sandgrouse, ptarmigan and penguins."""
import numpy as np

import sculpt as S
from birds import bird, cone_bill, rgb
from birds_big import big_wing
from birds_town import fly
from birds_water import _down, solid
from fur import fill
from sculpt import fbm, mix, sstep


def barred(base, dark, n, under=None, wide=0.5):
	"""Long feathers with n dark bars."""
	def quill(t, a, j, cnt, below, p):
		k = np.abs(np.mod(t * n - 0.25 * np.abs(a), 1) - 0.5) * 2
		c = mix(np.tile(base, (len(t), 1)), dark, sstep(1 - wide - 0.12, 1 - wide + 0.12, k))
		return mix(c, mix(c, under, 0.6), below) if under is not None else c
	return quill


# ------------------------------------------------------------------ tawny owl
def _owl():
	tawny, dark, pale = rgb("7c5c3e"), rgb("2c1d13"), rgb("b9a588")

	def coat(M):
		q, ang, p = M["hq"], M["ang"], M["p"]
		c = mix(fill(p, pale), tawny, sstep(2.0, 1.4, ang))
		hc = mix(fill(p, tawny), dark, sstep(0.52, 0.72, fbm(p * (1.6, 0.6, 1), 130, 5)) * 0.8)
		r = np.hypot((q[:, 0] - 0.40) * 1.1, q[:, 1] + 0.02)
		front = sstep(-0.25, -0.5, q[:, 2])
		disc = mix(fill(p, rgb("a08c72")), rgb("85694c"), sstep(0.15, 0.5, r))
		rays = 0.5 + 0.5 * np.sin(np.arctan2(q[:, 1], q[:, 0] - 0.40) * 26)
		disc = disc * (0.9 + 0.12 * rays)[:, None]
		disc = mix(disc, dark, sstep(0.52, 0.60, r) * sstep(0.74, 0.64, r) * 0.9)
		brow = sstep(0.16, 0.06, np.abs(q[:, 0] - 0.10 - 0.30 * np.abs(q[:, 1]))) * sstep(0.75, 0.55, np.abs(q[:, 1] - 0.05))
		disc = mix(disc, pale * 1.05, brow)
		hc = mix(hc, disc, front * sstep(0.74, 0.66, r))
		return mix(c, hc, M["head"])

	def scale(M, e, q, idn, col):
		streak = sstep(0.30, 0.12, np.abs(q)) * sstep(0.02, 0.15, e)
		cross = sstep(0.16, 0.06, np.abs(e - 0.35 - 0.1 * np.abs(q))) * sstep(0.9, 0.5, np.abs(q))
		return mix(col, dark, np.maximum(streak, cross * 0.7) * (0.65 + 0.35 * idn))

	def folded(M, s, t, f):
		c = mix(fill(M["p"], tawny), dark, sstep(0.45, 0.65, fbm(M["p"] * (1, 1.4, 1), 75, 7)) * 0.75)
		c = mix(c, dark, f["zone"] * sstep(0.2, 0.6, np.sin(s * 34)) * 0.7)
		drop = sstep(0.24, 0.12, np.hypot(f["e"] - 0.25, f["q"] * 0.6)) * (f["id"] > 0.62) * (1 - f["zone"]) * sstep(0.1, 0.45, t)
		return mix(c, pale * 1.08, drop * 0.9)

	def spread(M, u, span, above, f):
		c = mix(fill(M["p"], tawny), dark, sstep(0.42, 0.62, fbm(M["p"], 70, 7)) * 0.7)
		c = mix(c, pale, sstep(0.3, 0.1, np.hypot(f["e"] - 0.25, f["q"] * 0.6)) * (f["id"] > 0.7))
		return mix(mix(fill(M["p"], pale), tawny, sstep(0.5, 0.7, M["ns"](60)) * 0.5), c, above)
	q1 = barred(rgb("8d7150"), dark, 5.5, pale, 0.42)
	return {"id": "tawny_owl", "voxel": 0.0023, "tris": 2300, "tex": 512, "k": 0.024, "relief": 0.45, "feather": (13, 9), "scale_head": 1.0, "focus": 1.8,
		"body": ([(0.2300, -0.0160), (0.1750, -0.0100), (0.1150, 0.0060), (0.0550, 0.0300)], [0.0640, 0.0790, 0.0720, 0.0350]),
		"neck": ([(0.2350, -0.0100), (0.2600, -0.0100)], [0.0640, 0.0640]), "pivot": (0.232, -0.006), "neck_r": 0.03, "neck_flow": -0.9,
		"head": ((0.2790, -0.0100), (0.0720, 0.0610, 0.0600)), "face": [((0.0270, 0.2780, -0.0620), (0.0300, 0.0360, 0.0080), (0, 0, 0), 0.012)],
		"bill": [([(0.2720, -0.0640), (0.2660, -0.0800), (0.2560, -0.0840), (0.2470, -0.0800)], [0.0085, 0.0078, 0.0050, 0.0016], (0.75, 1.0))], "bill_col": lambda M, bl: (mix(fill(M["p"], rgb("a59b6c")), rgb("6c6644"), sstep(0.6, 1.0, bl[0])), np.zeros(len(M["p"]))), "bill_edge": 0.0015,
		"eye": {"at": (0.0275, 0.2790, -0.0660), "r": 0.0120, "iris": "140d0a", "yaw": 14}, "lid": rgb("3b2a20"),
		"leg": {"hip": (0.0290, 0.0700, 0.0050), "ankle": (0.0300, 0.0260, 0.0020), "foot": (0.0300, 0.0085, -0.0100), "r": 0.0090, "thigh": 0.0230, "toe": 0.0270, "toe_r": 0.0068, "back": 0.4, "fixed": True}, "leg_part": S.BODY,
		"leg_col": rgb("9b8567"), "coat": coat, "scale": scale,
		"fold": {"a": (0.0700, 0.2250, 0.0050), "b": (0.0480, 0.0900, 0.0500), "thick": 0.0190, "deep": 0.0520, "k": 0.006, "tip": 0.050, "w": 0.0290}, "folded": folded, "foldf": q1,
		"tail": {"at": (0.0620, 0.0400), "len": 0.105, "w": 0.0290, "n": 7, "spread": 8, "up": -62, "root_w": 0.0170}, "rect": q1, "prim": q1, "sec": q1, "spread": spread}


def tawny_owl():
	return bird(_owl())


def tawny_owl_fly():
	d = _owl()
	return bird(fly(d, body=([(0.0060, -0.0600), (0.0, -0.0100), (-0.0020, 0.0550), (0.0040, 0.1250)], [0.0590, 0.0680, 0.0560, 0.0240]), neck=([(0.0080, -0.0700), (0.0120, -0.0880)], [0.0600, 0.0600]), pivot=(0.008, -0.070),
		head=((0.0180, -0.1080), (0.0680, 0.0590, 0.0580)), face=[((0.0270, 0.0160, -0.1590), (0.0300, 0.0350, 0.0080), (0, 0, 0), 0.012)],
		eye={**d["eye"], "at": (0.0275, 0.0170, -0.1610)}, bill=[([(0.0100, -0.1590), (0.0040, -0.1750), (-0.0060, -0.1790), (-0.0150, -0.1750)], [0.0085, 0.0078, 0.0050, 0.0016], (0.75, 1.0))],
		tail={"at": (0.0040, 0.1150), "len": 0.140, "w": 0.0420, "n": 9, "spread": 30, "up": 0, "root_w": 0.0170},
		wing={**big_wing(0.500, 0.052, 0.026, -0.060, (0.150, 0.150), (0.72, 0.86, 1.02, 0.98, 0.84), 0.046), "ns": 10, "ptip": 0.35}, thick=0.0012))


# ------------------------------------------------------------------ black kite
def kite_fly():
	brown, dark, pale = rgb("4f3a28"), rgb("1f1711"), rgb("8a7256")

	def coat(M):
		q, p = M["hq"], M["p"]
		c = fill(p, rgb("5c4230"))
		h = mix(fill(p, rgb("8d8070")), dark, sstep(0.55, 0.7, fbm(p * (1.8, 1.8, 0.5), 160, 4)) * 0.6)
		h = mix(h, dark, sstep(0.45, 0.2, np.hypot(q[:, 1] - 0.05, (q[:, 2] - 0.05) * 0.5)) * 0.6)
		return mix(c, h, M["head"])

	def scale(M, e, q, idn, col):
		return mix(col, dark, sstep(0.28, 0.1, np.abs(q)) * 0.7)

	def spread(M, u, span, above, f):
		c = mix(fill(M["p"], brown), pale, sstep(0.25, 0.45, u) * sstep(0.75, 0.55, u) * 0.55)
		c = mix(c, pale, f["edge"] * 0.35)
		return mix(mix(fill(M["p"], rgb("5c4230")), pale, f["edge"] * 0.3), c, above)

	def prim(t, a, j, n, below, p):
		c = mix(np.tile(dark, (len(t), 1)), rgb("3c2d20"), 0.3)
		return mix(c, rgb("a3927c"), below * sstep(0.55, 0.35, t) * (j / (n - 1) > 0.35) * 0.8)
	d = {"id": "kite_fly", "voxel": 0.0030, "tris": 2000, "tex": 512, "k": 0.020, "relief": 0.45, "thick": 0.0012, "scale": scale, "coat": coat,
		"body": ([(0.0600, -0.1000), (0.0540, -0.0300), (0.0560, 0.0550), (0.0640, 0.1450)], [0.0440, 0.0520, 0.0430, 0.0200]), "neck": ([(0.0620, -0.1080), (0.0680, -0.1450)], [0.0410, 0.0310]), "pivot": (0.063, -0.112), "neck_flow": 0.0,
		"head": ((0.0720, -0.1700), (0.0285, 0.0280, 0.0370)),
		"bill": [([(0.0710, -0.2000), (0.0690, -0.2130), (0.0620, -0.2230), (0.0530, -0.2240)], [0.0100, 0.0088, 0.0058, 0.0016], (0.72, 1.0))], "bill_col": lambda M, bl: (mix(fill(M["p"], rgb("b8902f")), rgb("1c1a19"), sstep(0.25, 0.4, bl[0])), np.zeros(len(M["p"]))), "bill_edge": 0.0012,
		"eye": {"at": (0.0240, 0.0770, -0.1840), "r": 0.0052, "iris": "6b4220", "pupil": 0.80}, "lid": dark,
		"tail": {"at": (0.0640, 0.1400), "len": 0.215, "w": 0.0480, "n": 9, "spread": 24, "up": 0, "root_w": 0.0190, "round": 0.0, "fork": 0.24, "fork_p": 1.5}, "rect": barred(rgb("664c35"), rgb("33261a"), 7, pale, 0.35), "prim": prim, "sec": barred(rgb("3c2d20"), dark, 6, rgb("6b5743"), 0.4), "spread": spread,
		"wing": {**big_wing(0.775, 0.052, 0.082, -0.070, (0.150, 0.150), (0.62, 0.76, 0.98, 1.02, 0.94), 0.050), "tip_a": 6, "ptip": 0.3}}
	return bird(d)


# ------------------------------------------------------------------ sandgrouse
def _grouse():
	sand, gold, brown, black = rgb("8d7250"), rgb("a6803e"), rgb("4c3423"), rgb("1b1512")

	def coat(M):
		q, u, ang, p = M["hq"], M["u"], M["ang"], M["p"]
		w = 0.05 * (M["ns"](90) - 0.5)
		c = mix(fill(p, rgb("947754")), sand, sstep(1.9, 1.4, ang))
		breast = sstep(1.0, 1.5, ang)
		c = mix(c, rgb("b8a17c"), sstep(0.045, 0.03, np.abs(u + w - 0.33)) * breast)
		c = mix(c, black, sstep(0.022, 0.012, np.abs(u + w - 0.375)) * breast)
		c = mix(c, brown, sstep(0.44, 0.60, u + w) * sstep(1.5, 1.9, ang))
		h = mix(fill(p, rgb("a88c62")), gold, sstep(0.5, -0.4, q[:, 1]) * 0.9)
		return mix(c, h, M["head"])

	def scale(M, e, q, idn, col):
		back = sstep(1.7, 1.3, M["ang"])
		c = mix(col, brown, sstep(0.35, 0.6, e) * back * 0.8)
		return mix(c, gold, sstep(0.24, 0.1, np.hypot(e - 0.22, q * 0.5)) * back * 0.9)

	def folded(M, s, t, f):
		c = mix(fill(M["p"], sand), gold, sstep(0.3, 0.1, np.hypot(f["e"] - 0.25, f["q"] * 0.5)) * (1 - f["zone"]))
		c = mix(c, brown, sstep(0.5, 0.75, f["e"]) * (1 - f["zone"]) * 0.8)
		return mix(c, rgb("33271f"), f["zone"] * (1 - f["edge"] * 0.7) * sstep(0.4, 0.7, s))

	def spread(M, u, span, above, f):
		c = mix(fill(M["p"], sand), gold, f["edge"] * 0.6)
		return mix(fill(M["p"], rgb("3a2b21")), c, above)
	pr = solid(rgb("33271f"), rgb("3a2b21"))
	return {"id": "sandgrouse", "voxel": 0.0015, "tris": 2000, "tex": 512, "k": 0.013, "coat": coat, "scale": scale,
		"body": ([(0.0990, -0.0520), (0.0880, -0.0150), (0.0780, 0.0280), (0.0770, 0.0800)], [0.0370, 0.0470, 0.0410, 0.0180]), "neck": ([(0.1010, -0.0560), (0.1290, -0.0720), (0.1420, -0.0750)], [0.0340, 0.0225, 0.0185]), "pivot": (0.101, -0.058), "neck_r": 0.026, "neck_flow": -1.0,
		"head": ((0.1530, -0.0815), (0.0168, 0.0172, 0.0205)), "bill": cone_bill(0.0150, 0.1500, -0.0985, 0.0042, 0.9, 0.0020, 0.0010), "bill_col": lambda M, bl: (fill(M["p"], rgb("57606a")), np.zeros(len(M["p"]))),
		"eye": {"at": (0.0146, 0.1560, -0.0880), "r": 0.0036, "iris": "1c110a"}, "lid": rgb("a48f4c"),
		"leg": {"hip": (0.0180, 0.0480, 0.0050), "ankle": (0.0190, 0.0210, 0.0090), "foot": (0.0190, 0.0040, -0.0010), "r": 0.0036, "thigh": 0.0150, "toe": 0.0150, "toe_r": 0.0030, "back": 0.2}, "leg_col": rgb("9c8763"),
		"fold": {"a": (0.0360, 0.0980, -0.0330), "b": (0.0200, 0.0800, 0.0880), "thick": 0.0130, "deep": 0.0290, "k": 0.003, "tip": 0.040, "w": 0.0140}, "folded": folded, "foldf": pr,
		"tail": {"at": (0.0770, 0.0780), "len": 0.105, "w": 0.0160, "n": 9, "spread": 6, "up": -3, "root_w": 0.0090, "round": 0.45, "tip": 0.8}, "rect": barred(rgb("977a51"), brown, 9, None, 0.4), "prim": pr, "sec": solid(rgb("3a2b21"), rgb("33271f"), rgb("a08a66"), 0.85), "spread": spread}


def sandgrouse():
	return bird(_grouse())


def sandgrouse_fly():
	d = _grouse()
	return bird(fly(d, body=([(0.0500, -0.0560), (0.0460, -0.0150), (0.0480, 0.0300), (0.0530, 0.0850)], [0.0330, 0.0410, 0.0350, 0.0160]), neck=([(0.0510, -0.0600), (0.0560, -0.0850), (0.0590, -0.0980)], [0.0310, 0.0220, 0.0182]), pivot=(0.051, -0.062),
		head=((0.0620, -0.1110), (0.0165, 0.0168, 0.0205)), eye={**d["eye"], "at": (0.0144, 0.0650, -0.1175)}, bill=cone_bill(0.0150, 0.0590, -0.1280, 0.0042, 0.9, 0.0020, 0.0010), tail={**d["tail"], "at": (0.0530, 0.0820), "spread": 16, "up": 0},
		wing={"ns": 9, "np": 10, "fan_q": (0, 0.3, 0.6, 1), "fan": (78, 54, 32, 11), "shoulder": (0.0300, 0.0650, -0.0300), "wrist": (0.1250, 0.0680, -0.0620), "hand": (0.1900, 0.0680, -0.0420), "chord": 0.0240, "sec": (0.078, 0.076), "prim": (0.082, 0.098, 0.128, 0.150, 0.158), "pw": 0.0200, "ptip": 0.55, "fat": 0.2}))


# ------------------------------------------------------------------ ptarmigan in winter white
def _ptarmigan():
	white, black = rgb("bfc1c3"), rgb("151517")

	def coat(M):
		q, p = M["hq"], M["p"]
		c = mix(fill(p, white), rgb("a9b0b8"), sstep(0.5, 0.8, M["ns"](50)) * 0.35)
		h = mix(c, black, sstep(0.20, 0.10, np.abs(q[:, 1] - 0.05)) * sstep(-0.42, -0.6, q[:, 2]) * sstep(0.25, 0.4, q[:, 0]))
		h = mix(h, rgb("a8291b"), sstep(0.13, 0.07, np.hypot(q[:, 1] - 0.50, (q[:, 2] + 0.33) * 0.40)) * sstep(0.35, 0.5, q[:, 0]))
		return mix(c, h, M["head"])
	folded = lambda M, s, t, f: mix(fill(M["p"], white * 1.02), white * 0.86, (1 - f["edge"]) * 0.4)
	spread = lambda M, u, span, above, f: mix(fill(M["p"], white * 0.95), white * 1.05, f["edge"])
	w = solid(white * 1.02, white * 0.95)
	return {"id": "ptarmigan", "voxel": 0.0018, "tris": 2000, "tex": 512, "k": 0.018, "coat": coat, "relief": 0.5, "tile": 0.05,
		"body": ([(0.1240, -0.0480), (0.1110, -0.0100), (0.1030, 0.0340), (0.1030, 0.0900)], [0.0480, 0.0610, 0.0540, 0.0230]), "neck": ([(0.1280, -0.0520), (0.1640, -0.0680), (0.1860, -0.0710)], [0.0440, 0.0290, 0.0225]), "pivot": (0.128, -0.054), "neck_r": 0.034, "neck_flow": -1.0,
		"head": ((0.2010, -0.0790), (0.0205, 0.0210, 0.0250)), "bill": cone_bill(0.0170, 0.1965, -0.1000, 0.0052, 0.9, 0.0035, 0.0015), "bill_col": lambda M, bl: (fill(M["p"], black), np.zeros(len(M["p"]))),
		"eye": {"at": (0.0180, 0.2040, -0.0870), "r": 0.0042, "iris": "140d0a"}, "lid": black,
		"leg": {"hip": (0.0260, 0.0720, 0.0060), "ankle": (0.0280, 0.0330, 0.0120), "foot": (0.0280, 0.0090, 0.0000), "r": 0.0090, "thigh": 0.0220, "toe": 0.0280, "toe_r": 0.0068, "back": 0.3}, "leg_col": white * 0.95,
		"fold": {"a": (0.0480, 0.1240, -0.0280), "b": (0.0300, 0.1080, 0.0880), "thick": 0.0160, "deep": 0.0360, "k": 0.005, "tip": 0.030, "w": 0.0190}, "folded": folded, "foldf": w,
		"tail": {"at": (0.1030, 0.0850), "len": 0.090, "w": 0.0230, "n": 9, "spread": 9, "up": -8, "root_w": 0.0130}, "rect": lambda t, a, j, n, below, p: mix(np.tile(white, (len(t), 1)), black, (np.abs(j - (n - 1) / 2) > 1.6) * sstep(0.96, 0.92, t)), "prim": w, "sec": w, "spread": spread}


def ptarmigan():
	return bird(_ptarmigan())


def ptarmigan_sit():
	"""Down in the snow, feet out of sight."""
	d = _ptarmigan()
	d.pop("leg")
	d["id"] = "ptarmigan_sit"
	low = _down({**d, "wing": {"shoulder": (0, 0, 0), "wrist": (0, 0, 0), "hand": (0, 0, 0)}}, 0.052)
	low.pop("wing")
	low["fold"] = {**d["fold"], "a": (0.0520, 0.0720, -0.0280), "b": (0.0340, 0.0590, 0.0880)}
	low["body"] = (low["body"][0], [0.0490, 0.0590, 0.0530, 0.0230])
	low["flat"] = (1.10, 1.0)
	return bird(low)


def ptarmigan_fly():
	d = _ptarmigan()
	return bird(fly(d, body=([(-0.0020, -0.0600), (-0.0080, -0.0150), (-0.0050, 0.0400), (0.0020, 0.0950)], [0.0430, 0.0540, 0.0460, 0.0210]), neck=([(0.0, -0.0650), (0.0090, -0.0980), (0.0130, -0.1130)], [0.0400, 0.0280, 0.0222]), pivot=(0.0, -0.068),
		head=((0.0170, -0.1290), (0.0202, 0.0205, 0.0250)), eye={**d["eye"], "at": (0.0178, 0.0200, -0.1370)}, bill=cone_bill(0.0170, 0.0125, -0.1500, 0.0052, 0.9, 0.0035, 0.0015), tail={**d["tail"], "at": (0.0020, 0.0900), "spread": 26, "up": 0, "w": 0.029},
		trail=[([(0.0180, -0.0350, 0.0400), (0.0170, -0.0330, 0.0850)], [0.0110, 0.0060])], trail_r=0.006,
		wing={"ns": 9, "np": 10, "fan_q": (0, 0.3, 0.6, 1), "fan": (80, 58, 34, 12), "shoulder": (0.0400, 0.0230, -0.0350), "wrist": (0.1380, 0.0270, -0.0680), "hand": (0.1980, 0.0270, -0.0480), "chord": 0.0300, "sec": (0.092, 0.092), "prim": (0.100, 0.122, 0.150, 0.158, 0.150), "pw": 0.0250, "ptip": 0.4, "fat": 0.2}, thick=0.0009))


# ------------------------------------------------------------------ penguins
def _flippers(sh_y, x, length, w, out):
	"""A penguin's body is a bird's; its wings are stiff paddles hanging from the shoulder."""
	def add(spec):
		for s in (1, -1):
			q = S.WING_R if s > 0 else S.WING_L
			spec["shapes"] += [S.Tube([(s * x, sh_y, 0.0), (s * (x + out[0]), sh_y - 0.45 * length, 0.004), (s * (x + out[1]), sh_y - length, 0.026)], [w * 0.9, w, w * 0.34], part=q, k=0.010, flat=(0.26, 1.0), up=(0, 0, 1), tag="flip")]
			spec["joints"][q] = ((s * x * 0.95, sh_y, 0.0), 0.03, None)
		return spec
	return add


def penguin():
	black, white, gold = rgb("191c22"), rgb("bdbcb6"), rgb("c08a2a")

	def coat(M):
		q, p, y, z = M["hq"], M["p"], M["y"], M["z"]
		phi = np.abs(np.arctan2(p[:, 0], -(z - np.interp(y, (0.05, 0.6), (0.012, 0.0)))))      # 0 in front, pi behind
		w = 0.05 * (M["ns"](30) - 0.5)
		back = mix(fill(p, rgb("30363e")), rgb("4a515a"), M["ns"](110) * 0.6)
		c = mix(fill(p, white), back, sstep(1.52, 1.66, phi + w))
		c = mix(c, black, sstep(0.10, 0.05, np.abs(phi + w - 1.58)) * sstep(0.02, 0.10, y))
		c = mix(c, rgb("c0a25a"), sstep(0.55, 0.66, y) * sstep(1.4, 0.7, phi) * 0.55)
		ph = np.arctan2(q[:, 0], -q[:, 2])
		h = fill(p, black)
		patch = sstep(0.30, 0.18, np.hypot((ph - 1.62) * 0.62, (y - 0.735 - 0.035 * (ph - 1.6)) / 0.115)) * sstep(0.64, 0.68, y + 0.02 * ph)
		chest = sstep(0.725, 0.69, y + 0.055 * (ph - 0.2)) * sstep(1.75, 1.5, ph)
		h = mix(h, mix(fill(p, gold), rgb("c4b27c"), sstep(0.755, 0.68, y)), np.maximum(patch, 0))
		h = mix(h, mix(fill(p, rgb("c4aa66")), white, sstep(0.68, 0.62, y)), chest * (1 - patch))
		return mix(c, h, M["head"])

	def bill_col(M, bl):
		return mix(fill(M["p"], black), rgb("a8583a"), sstep(-0.05, -0.35, bl[1]) * sstep(0.12, 0.3, bl[0]) * sstep(0.95, 0.8, bl[0])), np.zeros(len(M["p"]))
	d = {"id": "penguin", "voxel": 0.0036, "tris": 3200, "tex": 512, "k": 0.03, "relief": 0.35, "tile": 0.03, "feather": (40, 34), "coat": coat, "neck_flow": -1.0,
		"body": ([(0.6100, -0.0060), (0.4600, -0.0160), (0.2700, -0.0120), (0.1100, 0.0100)], [0.0840, 0.1250, 0.1400, 0.0920]),
		"neck": ([(0.6400, -0.0040), (0.7200, -0.0060), (0.7700, -0.0080)], [0.0760, 0.0560, 0.0500]), "pivot": (0.660, 0.0), "neck_r": 0.05,
		"head": ((0.8050, -0.0180), (0.0480, 0.0480, 0.0580)), "bill": cone_bill(0.0860, 0.8020, -0.0700, 0.0125, 0.62, 0.0100, 0.0070), "bill_col": bill_col, "bill_edge": 0.0018,
		"eye": {"at": (0.0425, 0.8130, -0.0360), "r": 0.0075, "iris": "2a1a12"}, "lid": rgb("0e0f12"),
		"leg": {"hip": (0.0620, 0.0850, 0.0050), "ankle": (0.0640, 0.0350, 0.0050), "foot": (0.0640, 0.0170, -0.0150), "r": 0.0200, "thigh": 0.0420, "toe": 0.0700, "toe_r": 0.0125, "web": True, "back": 0, "out": 10}, "leg_col": rgb("24252a"),
		"tail": {"at": (0.0900, 0.0850), "len": 0.105, "w": 0.0260, "n": 7, "spread": 14, "up": -38, "root_w": 0.0300, "tip": 0.7}, "rect": solid(rgb("23262c")), "foldf": solid(black), "thick": 0.002}
	return _with_flippers(d, 0.590, 0.086, 0.330, 0.046, (0.062, 0.084), lambda M: mix(fill(M["p"], rgb("2a2f37")), white, sstep(0.2, -0.4, M["n"][:, 0] * np.sign(M["p"][:, 0]))))


def _with_flippers(d, y, x, length, w, out, col):
	spec = _flippers(y, x, length, w, out)(bird(d))
	plain = spec["skin"]

	def skin(c):
		rgb_, tint, h = plain(c)
		p = c["p"]
		on = sstep(0.004, 0.0005, c["field"].tag_d(p, "flip")) * sstep(x * 0.98, x * 1.12, np.abs(p[:, 0]))
		fine = 0.9 + 0.2 * S.noise(p, 260, 4)
		return mix(rgb_, col({"p": p, "n": c["n"]}) * fine[:, None], on), tint, h
	spec["skin"] = skin
	return spec


def penguin_chick():
	grey, black, white = rgb("7d8288"), rgb("17181c"), rgb("b9bbbb")

	def coat(M):
		q, p = M["hq"], M["p"]
		c = mix(fill(p, grey), rgb("9a9ea2"), sstep(2.0, 0.8, np.abs(np.arctan2(p[:, 0], -p[:, 2]))))
		c = c * (0.86 + 0.28 * fbm(p, 60, 4))[:, None]
		h = mix(fill(p, black), white, sstep(0.50, 0.36, np.hypot((q[:, 2] + 0.52) * 0.75, q[:, 1] + 0.05)) * sstep(0.12, 0.3, q[:, 0]))
		h = mix(h, white, sstep(-0.45, -0.7, q[:, 1]) * sstep(0.35, -0.1, q[:, 2]))
		h = mix(h, c, sstep(-0.95, -1.35, q[:, 1]))
		return mix(c, h, M["head"])
	d = {"id": "penguin_chick", "voxel": 0.0023, "tris": 2300, "tex": 512, "k": 0.03, "relief": 0.0, "tile": 0.0, "barb": 0.0032, "coat": coat, "neck_flow": -1.0,
		"body": ([(0.2900, -0.0050), (0.2150, -0.0120), (0.1400, -0.0080), (0.0700, 0.0080)], [0.0680, 0.0900, 0.0980, 0.0720]), "neck": ([(0.3100, -0.0050), (0.3500, -0.0070)], [0.0600, 0.0480]), "pivot": (0.315, 0.0), "neck_r": 0.03,
		"head": ((0.3900, -0.0140), (0.0445, 0.0440, 0.0500)), "bill": cone_bill(0.0360, 0.3850, -0.0590, 0.0085, 0.7, 0.0050, 0.0030), "bill_col": lambda M, bl: (fill(M["p"], black), np.zeros(len(M["p"]))), "bill_edge": 0.0014,
		"eye": {"at": (0.0385, 0.3960, -0.0340), "r": 0.0072, "iris": "120c0a"}, "lid": rgb("55585c"),
		"leg": {"hip": (0.0460, 0.0600, 0.0050), "ankle": (0.0470, 0.0240, 0.0030), "foot": (0.0470, 0.0120, -0.0150), "r": 0.0130, "thigh": 0.0280, "toe": 0.0440, "toe_r": 0.0085, "web": True, "back": 0, "out": 10}, "leg_col": rgb("24252a"),
		"tail": {"at": (0.0560, 0.0660), "len": 0.040, "w": 0.0140, "n": 5, "spread": 14, "up": -30, "root_w": 0.0140}, "rect": solid(rgb("55585c")), "foldf": solid(black), "thick": 0.0014}
	return _with_flippers(d, 0.280, 0.066, 0.150, 0.029, (0.040, 0.052), lambda M: fill(M["p"], rgb("6b7076")))


SPECS = {f.__name__: f for f in (tawny_owl, tawny_owl_fly, kite_fly, sandgrouse, sandgrouse_fly, ptarmigan, ptarmigan_sit, ptarmigan_fly, penguin, penguin_chick)}
