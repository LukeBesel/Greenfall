"""Anvil's small animals: jackdaw, kestrel, noctule bat, silk moth, brown hare and slag toad (the goats: cervids.py)."""
import numpy as np

import sculpt as S
from birds import bird, cone_bill, rgb
from birds_land import barred
from birds_town import _up
from fur import coat, fill, near
from pond import frog, pupil
from sculpt import Ell, Tube, blade, fbm, mix, mirror, noise, norm, rnd, sstep


def sheet(grid, part, bid=0, thick=0.0003):
	"""A thin two-sided skin through a grid of points (rows, columns, xyz); its U is (row, column, bid)."""
	g = np.array(grid, dtype=float)
	r, c = g.shape[:2]
	n = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1))
	ln = np.linalg.norm(n, axis=-1, keepdims=True)
	n = np.where(ln > 1e-12, n / np.maximum(ln, 1e-12), (0.0, 1.0, 0.0))
	n = n * np.where(n[..., 1:2] < 0, -1.0, 1.0)
	t, a = np.meshgrid(np.linspace(0, 1, r), np.linspace(-1, 1, c), indexing="ij")
	vs, ns, us, fs = [], [], [], []
	for below in (0, 1):
		sg = 1.0 - 2.0 * below
		b0 = r * c * below
		vs.append((g + n * thick * sg).reshape(-1, 3))
		ns.append((n * sg).reshape(-1, 3))
		us.append(np.stack([t, a, np.full(t.shape, bid + 0.5 * below)], -1).reshape(-1, 3))
		for i in range(r - 1):
			for j in range(c - 1):
				k = b0 + i * c + j
				fs += [[k, k + 1, k + c], [k + 1, k + c + 1, k + c]]
	v, n, f = np.concatenate(vs), np.concatenate(ns), np.array(fs)
	cr = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
	flip = np.sum(cr * n[f].mean(1), -1) < 0
	f[flip] = f[flip][:, ::-1]
	f = f[np.linalg.norm(cr, axis=1) > 1e-10]
	return {"v": v, "n": n, "f": f, "u": np.concatenate(us), "part": part}


def along(pts, n):
	"""n points spread evenly along a rounded line."""
	p, _ = S.spline(np.array(pts, dtype=float), np.ones(len(pts)), 12)
	d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
	s = np.linspace(0, d[-1], n)
	return np.stack([np.interp(s, d, p[:, k]) for k in range(p.shape[1])], -1)


def seg(p, a, b):
	"""Distance to the line a-b on the flat (x, z), and how far along it."""
	a, b = np.array(a), np.array(b)
	t = np.clip((p - a) @ (b - a) / np.dot(b - a, b - a), 0, 1)
	return np.linalg.norm(p - a - t[:, None] * (b - a), axis=1), t


# ------------------------------------------------------------------ jackdaw
def _jackdaw():
	black, gloss, nape = rgb("1b1c21"), rgb("2b303c"), rgb("666b73")

	def body(M):
		q, u, ang, p = M["hq"], M["u"], M["ang"], M["p"]
		h = M["head"]
		c = mix(fill(p, rgb("2a2b30")), black, sstep(2.0, 1.2, ang))
		shawl = sstep(0.25, 0.05, u + 0.05 * (M["ns"](90) - 0.5)) * sstep(2.4, 1.6, ang)
		c = mix(c, nape * 0.8, shawl * 0.75 * (1 - h))
		hood = sstep(0.30, -0.05, q[:, 2] - 0.55 * q[:, 1] + 0.15 * (M["ns"](110, 2) - 0.5))       # cap and face stay black
		hc = mix(fill(p, nape), black, hood)
		return mix(c, mix(hc, rgb("33353b"), sstep(-0.6, -1.4, q[:, 1]) * sstep(0.2, -0.3, q[:, 2])), h)

	def folded(M, s, t, f):
		return mix(mix(fill(M["p"], black), gloss, f["edge"] * 0.9), rgb("262b3a"), 0.35 * f["id"])

	def spread(M, u, span, above, f):
		return mix(fill(M["p"], rgb("33353c")), mix(fill(M["p"], black), gloss, f["edge"]), above)

	def quill(t, a, j, n, below, p):
		c = mix(np.tile(rgb("1d1f26"), (len(t), 1)), gloss, sstep(0.5, 1.0, np.abs(a)) * 0.7)
		return mix(c, rgb("3d4047"), below * 0.7)

	def bill_col(M, bl):
		return mix(fill(M["p"], rgb("1c1c1f")), rgb("393a3e"), sstep(0.2, 0.8, bl[1]) * 0.6), np.zeros(len(M["p"]))
	return {"id": "jackdaw", "voxel": 0.0016, "tris": 2000, "tex": 512, "k": 0.013,
		"body": ([(0.1180, -0.0580), (0.1040, -0.0220), (0.0920, 0.0220), (0.0860, 0.0680)], [0.0350, 0.0440, 0.0390, 0.0190]),
		"neck": ([(0.1180, -0.0580), (0.1430, -0.0770), (0.1600, -0.0840)], [0.0345, 0.0285, 0.0235]), "pivot": (0.118, -0.060), "neck_r": 0.03,
		"head": ((0.1700, -0.0920), (0.0205, 0.0205, 0.0255)),
		"bill": cone_bill(0.0270, 0.1665, -0.1150, 0.0062, 0.72, 0.0045, 0.0014), "bill_col": bill_col, "neck_flow": -1.0,
		"eye": {"at": (0.0176, 0.1735, -0.1030), "r": 0.0042, "iris": "a9b4ba", "pupil": 0.84}, "lid": rgb("131316"),
		"leg": {"hip": (0.0210, 0.0720, 0.0040), "ankle": (0.0225, 0.0400, 0.0140), "foot": (0.0225, 0.0038, -0.0040), "r": 0.0028, "thigh": 0.0150, "toe": 0.0260},
		"leg_col": rgb("26262a"), "coat": body, "tile": 0.10,
		"fold": {"a": (0.0355, 0.1160, -0.0350), "b": (0.0200, 0.0900, 0.0870), "thick": 0.0130, "deep": 0.0300, "k": 0.003, "tip": 0.040, "w": 0.0160}, "folded": folded, "foldf": lambda t, a, j, n, below, p: np.tile(rgb("1f222b"), (len(t), 1)),
		"tail": {"at": (0.0865, 0.0660), "len": 0.108, "w": 0.0200, "n": 9, "spread": 9, "up": -8, "root_w": 0.0100}, "rect": quill, "prim": quill, "sec": quill, "spread": spread}


def jackdaw():
	return bird(_jackdaw())


def jackdaw_fly():
	return bird(_up(_jackdaw(), ([(0.0650, -0.0560), (0.0620, -0.0180), (0.0640, 0.0300), (0.0690, 0.0760)], [0.0340, 0.0410, 0.0355, 0.0175]),
		([(0.0670, -0.0580), (0.0720, -0.0850), (0.0760, -0.1000)], [0.0325, 0.0275, 0.0235]), ((0.0800, -0.1130), (0.0200, 0.0198, 0.0255)),
		(0.0172, 0.0835, -0.1240), cone_bill(0.0270, 0.0765, -0.1360, 0.0062, 0.72, 0.0045, 0.0014), (0.0670, -0.0580), {"at": (0.0690, 0.0740), "spread": 34, "up": 0},
		wing={"ns": 9, "np": 10, "fan_q": (0, 0.3, 0.6, 1), "fan": (82, 60, 36, 14), "shoulder": (0.0320, 0.0790, -0.0300), "wrist": (0.1350, 0.0810, -0.0600), "hand": (0.1960, 0.0810, -0.0400),
			"chord": 0.0290, "sec": (0.108, 0.112), "prim": (0.116, 0.134, 0.152, 0.158, 0.146), "pw": 0.0250, "tip_a": 14, "ptip": 0.4}))


# ------------------------------------------------------------------ kestrel
def _kestrel():
	rust, dark, buff, grey = rgb("8a4a26"), rgb("1c1714"), rgb("b39a76"), rgb("6b727c")

	def spots(M, size, amount=0.56):
		return sstep(amount, amount + 0.08, noise(M["p"] * (1, 0.6, 1), size, 9))

	def body(M):
		q, u, ang, p = M["hq"], M["u"], M["ang"], M["p"]
		h = M["head"]
		c = mix(fill(p, buff), rust, sstep(1.75, 1.35, ang))
		streak = sstep(0.62, 0.74, noise(np.stack([M["ax"] * 1.0, p[:, 1] * 0.30, p[:, 2] * 0.5], -1), 210, 4)) * sstep(1.5, 1.9, ang) * sstep(0.95, 0.75, u)
		c = mix(c, dark, streak * 0.85)
		c = mix(c, dark, spots(M, 85, 0.66) * sstep(1.6, 1.2, ang) * 0.8)
		hc = mix(fill(p, grey), grey * 0.72, sstep(0.60, 0.72, noise(p * (1.5, 0.7, 0.7), 260, 3)) * 0.6)
		cheek = sstep(0.35, -0.15, q[:, 2] + 0.5 * q[:, 1] + 0.15) * sstep(0.12, -0.20, q[:, 1])
		hc = mix(hc, rgb("bdb29d"), cheek)
		tache = sstep(0.20, 0.09, np.abs(q[:, 2] + 0.42 + 0.10 * q[:, 1])) * sstep(0.10, -0.05, q[:, 1]) * sstep(-1.05, -0.8, q[:, 1]) * sstep(0.45, 0.65, q[:, 0])
		hc = mix(hc, rgb("33302f"), tache * 0.9)
		hc = mix(hc, c, sstep(-0.75, -1.25, q[:, 1]))
		return mix(c, hc, h)

	def folded(M, s, t, f):
		c = mix(fill(M["p"], rust), rgb("a5673a"), f["edge"] * 0.5)
		c = mix(c, dark, sstep(0.30, 0.18, np.hypot(f["e"] - 0.30, f["q"] * 0.55)) * (1 - f["zone"]) * 0.9)
		return mix(c, mix(fill(M["p"], rgb("2b2320")), rgb("6b5542"), f["edge"] * 0.6), f["zone"] * sstep(0.62, 0.40, t))

	def spread(M, u, span, above, f):
		mark = sstep(0.30, 0.18, np.hypot(f["e"] - 0.30, f["q"] * 0.55))
		c = mix(mix(fill(M["p"], rust), rgb("a5673a"), f["edge"] * 0.5), dark, mark * 0.9)
		c = mix(c, rgb("2f2622"), sstep(0.60, 0.70, span))
		return mix(mix(fill(M["p"], rgb("c2b197")), rgb("6a513b"), mark * 0.7), c, above)

	def prim(t, a, j, n, below, p):
		top = mix(np.tile(rgb("2b2320"), (len(t), 1)), rgb("8c6d50"), sstep(0.35, 0.65, np.abs(np.mod(t * 7, 1) - 0.5) * 2) * sstep(0.1, 0.5, -a * np.sign(p[:, 0])) * sstep(0.8, 0.6, t))
		low = barred(rgb("bdb09b"), rgb("5a4a3c"), 6.5, None, 0.35)(t, a, j, n, below, p)
		return mix(top, mix(low, rgb("4a3f38"), sstep(0.75, 0.95, t)), below)

	def sec(t, a, j, n, below, p):
		return mix(barred(rgb("83492a"), dark, 5, None, 0.36)(t, a, j, n, below, p), barred(rgb("c2b197"), rgb("7a624c"), 5, None, 0.3)(t, a, j, n, below, p), below)

	def rect(t, a, j, n, below, p):
		c = mix(np.tile(grey, (len(t), 1)), dark, sstep(0.76, 0.80, t) * sstep(0.955, 0.925, t))
		c = mix(c, rgb("c9c2b4"), sstep(0.935, 0.965, t))
		return mix(c, mix(c, rgb("b5afa4"), 0.5), below)

	def bill_col(M, bl):
		return mix(fill(M["p"], rgb("b98f2a")), rgb("30343b"), sstep(0.16, 0.30, bl[0])), np.zeros(len(M["p"]))
	return {"id": "kestrel", "voxel": 0.0016, "tris": 2100, "tex": 512, "k": 0.012, "feather": (15, 12),
		"body": ([(0.1400, -0.0360), (0.1180, -0.0140), (0.0920, 0.0120), (0.0700, 0.0400)], [0.0300, 0.0375, 0.0330, 0.0170]),
		"neck": ([(0.1430, -0.0360), (0.1640, -0.0460)], [0.0290, 0.0235]), "pivot": (0.143, -0.036), "neck_r": 0.026, "neck_flow": -1.0,
		"head": ((0.1760, -0.0530), (0.0208, 0.0208, 0.0235)),
		"bill": [([(0.1750, -0.0720), (0.1745, -0.0795), (0.1700, -0.0850), (0.1635, -0.0850)], [0.0074, 0.0062, 0.0040, 0.0010], (0.74, 1.0))], "bill_col": bill_col, "bill_edge": 0.0009,
		"eye": {"at": (0.0170, 0.1795, -0.0640), "r": 0.0052, "iris": "21140d", "pupil": 0.70}, "lid": rgb("a9842f"),
		"leg": {"hip": (0.0170, 0.0820, 0.0040), "ankle": (0.0180, 0.0330, 0.0060), "foot": (0.0180, 0.0040, -0.0060), "r": 0.0029, "thigh": 0.0165, "toe": 0.0225}, "leg_col": rgb("b98f2a"), "thigh": rgb("a98a63"),
		"coat": body, "tile": 0.09,
		"fold": {"a": (0.0330, 0.1380, -0.0230), "b": (0.0170, 0.0850, 0.0700), "thick": 0.0120, "deep": 0.0270, "k": 0.003, "tip": 0.055, "w": 0.0150}, "folded": folded, "foldf": lambda t, a, j, n, below, p: np.tile(rgb("2b2320"), (len(t), 1)),
		"tail": {"at": (0.0720, 0.0400), "len": 0.150, "w": 0.0180, "n": 9, "spread": 7, "up": -20, "root_w": 0.0090, "round": 0.2}, "rect": rect, "prim": prim, "sec": sec, "spread": spread}


def kestrel():
	return bird(_kestrel())


def kestrel_fly():
	return bird(_up(_kestrel(), ([(0.0620, -0.0530), (0.0590, -0.0180), (0.0610, 0.0260), (0.0660, 0.0680)], [0.0290, 0.0355, 0.0305, 0.0155]),
		([(0.0640, -0.0550), (0.0680, -0.0780)], [0.0280, 0.0235]), ((0.0710, -0.0950), (0.0204, 0.0200, 0.0235)),
		(0.0165, 0.0745, -0.1060), [([(0.0700, -0.1140), (0.0695, -0.1215), (0.0650, -0.1270), (0.0585, -0.1270)], [0.0074, 0.0062, 0.0040, 0.0010], (0.74, 1.0))], (0.0640, -0.0550),
		{"at": (0.0660, 0.0670), "spread": 52, "up": -3, "w": 0.0230},
		wing={"ns": 9, "np": 10, "fan_q": (0, 0.3, 0.6, 1), "fan": (82, 58, 34, 14), "shoulder": (0.0270, 0.0730, -0.0290), "wrist": (0.1380, 0.0750, -0.0600), "hand": (0.2060, 0.0750, -0.0370),
			"chord": 0.0240, "sec": (0.092, 0.096), "prim": (0.100, 0.122, 0.152, 0.176, 0.176), "pw": 0.0205, "tip_a": 14, "ptip": 0.55}))


# ------------------------------------------------------------------ noctule bat
def works_bat():
	"""Eight centimetres of brown fur between wings of forty: arm and hand sheets with the finger bones in them."""
	H = S.HEAD
	sh = [
		Tube([(0, 0.0015, -0.030), (0, 0.0, -0.008), (0, 0.0005, 0.014), (0, 0.0, 0.032)], [0.0150, 0.0205, 0.0175, 0.0085], k=0.008, flat=(1.1, 0.92), n=6),
		Ell((0, 0.0065, -0.0470), (0.0130, 0.0118, 0.0142), (-6, 0, 0), H, 0.007),
		Tube([(0, 0.0045, -0.0550), (0, 0.0020, -0.0650)], [0.0088, 0.0058], part=H, k=0.004, flat=(1.12, 0.9)),
	]
	shoulder, wrist = np.array((0.012, 0.004, -0.014)), np.array((0.094, 0.004, -0.038))
	sh += mirror(lambda x: [
		Tube([(0.0070 * x, 0.0135, -0.0480), (0.0125 * x, 0.0215, -0.0480), (0.0155 * x, 0.0290, -0.0445)], [0.0052, 0.0066, 0.0020], part=H, k=0.003, flat=(1.0, 0.42), up=(0.5 * x, 0, -1), n=4, tag="ear"),
		Tube([(0.0090 * x, 0.0165, -0.0512), (0.0135 * x, 0.0222, -0.0510), (0.0158 * x, 0.0270, -0.0480)], [0.0030, 0.0046, 0.0014], part=H, k=0.0016, flat=(1.0, 0.42), up=(0.5 * x, 0, -1), n=4, cut=True, tag="inner"),
		Ell((0.0032 * x, 0.0052, -0.0695), (0.0022, 0.0021, 0.0020), (0, 0, 0), H, 0.001),
		Tube([shoulder * (x, 1, 1), np.array((0.052 * x, 0.0065, -0.024)), wrist * (x, 1, 1)], [0.0062, 0.0038, 0.0030], part=S.WING_R if x > 0 else S.WING_L, k=0.004, n=5, tag="arm"),
		Tube([(0.0085 * x, -0.002, 0.026), (0.0165 * x, -0.003, 0.038)], [0.0040, 0.0018], k=0.003, tag="leg")])
	tips = [(0.112, 0.036), (0.070, 0.062), (0.006, 0.080)]
	blades = []
	for x in (1, -1):
		arm, tip = (S.WING_R, S.TIP_R) if x > 0 else (S.WING_L, S.TIP_L)
		to = lambda q, o: np.stack([(q[:, 0] + o[0]), np.full(len(q), o[1]), q[:, 1] + o[2]], -1)
		lead = along([(-0.008, 0.0), (0.040, -0.013), (0.082, -0.025)], 9)
		back = along([(-0.008, 0.046), (0.018, 0.056), (0.042, 0.043), (0.066, 0.045), (0.088, 0.056)], 9)
		lead, back = to(lead, shoulder), to(back, shoulder)
		k = np.linspace(0, 1, 7)[None, :, None]
		g = lead[:, None] * (1 - k) + back[:, None] * k
		g[..., 1] += 0.0075 * np.sin(np.pi * k[..., 0] ** 0.7) * np.linspace(0.5, 1, 9)[:, None] - 0.004 * k[..., 0] ** 2
		blades.append(sheet(g * (x, 1, 1), arm, 1))
		rim = np.concatenate([along([tips[0], (0.090, 0.043), tips[1]], 7), along([tips[1], (0.040, 0.057), tips[2]], 6)[1:]])
		rays = []
		for i, e in enumerate(rim):
			b = 0.010 * max(1 - i / 3.0, 0)       # the front finger bows forward
			rays.append([(e[0] * t + b * 0.4 * np.sin(np.pi * t), 0.0045 * np.sin(np.pi * t) * np.sin(np.pi * i / (len(rim) - 1)) - 0.004 * t * t, e[1] * t - b * np.sin(np.pi * t)) for t in np.linspace(0, 1, 6)])
		blades.append(sheet((np.array(rays) + wrist) * (x, 1, 1), tip, 2))
	tm = [[(q[0] * t, -0.002 - 0.003 * t, 0.020 + (q[1] - 0.020) * t) for t in np.linspace(0, 1, 4)] for q in ((-0.030, 0.040), (-0.018, 0.052), (0.0, 0.066), (0.018, 0.052), (0.030, 0.040))]
	blades.append(sheet(tm, S.TAIL, 3))

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		flow = norm(np.stack([p[:, 0] * 6, np.full(len(p), -0.25), np.ones(len(p))], -1) + 0.4 * np.stack([noise(p, 120, 31) - 0.5, noise(p, 120, 32) - 0.5, np.zeros(len(p))], -1))
		tip = mix(fill(p, (0.36, 0.225, 0.130)), (0.46, 0.34, 0.225), sstep(0.0, -0.7, n[:, 1]))
		tip = mix(tip, (0.42, 0.275, 0.160), sstep(-0.030, -0.040, p[:, 2]) * sstep(0.0, 0.6, n[:, 1]))
		rgb_, h = coat(c, flow, 0.0062, 0.0007, tip, tip * 0.42)
		bare = np.max([sstep(0.0016, 0.0004, f.tag_d(p, t)) for t in ("ear", "arm", "leg")], axis=0) * sstep(0.004, 0.010, np.abs(p[:, 0]) + np.maximum(p[:, 1] - 0.012, 0))
		bare = np.maximum(bare, sstep(-0.0615, -0.0660, p[:, 2]))
		hide = mix(fill(p, (0.155, 0.112, 0.092)), (0.235, 0.165, 0.130), fbm(p, 160, 6))
		hide = mix(hide, (0.30, 0.205, 0.165), sstep(0.0016, 0.0004, f.tag_d(p, "inner")))
		rgb_ = mix(rgb_, hide, bare)
		rgb_ = mix(rgb_, (0.03, 0.02, 0.02), near(p, (0.0034, 0.0056, -0.0716), 0.0006, 0.0013))
		return rgb_, np.zeros(len(p)), h * (1 - bare)

	def wing(c):
		p = np.stack([np.abs(c["p"][:, 0]), c["p"][:, 2]], -1)
		w, s = wrist[[0, 2]], shoulder[[0, 2]]
		bones = [seg(p, w, w + np.array(t)) for t in tips] + [seg(p, s, w)]
		d = np.min([b[0] / (0.0019 * (1 - 0.55 * b[1])) for b in bones], axis=0)
		on = sstep(1.0, 0.45, d) * (c["id"] != 3)
		vein = sstep(0.030, 0.010, np.abs(fbm(np.stack([p[:, 0], np.zeros(len(p)), p[:, 1]], -1), 70, 12) - 0.5)) * 0.35
		folds = 0.5 + 0.5 * np.sin(c["a"] * 17 + 2.5 * noise(c["p"], 50, 5))
		col = mix(fill(c["p"], (0.125, 0.090, 0.078)), (0.205, 0.142, 0.112), fbm(c["p"], 45, 3))
		col = mix(col, (0.28, 0.185, 0.140), vein)
		col = col * (0.88 + 0.16 * folds)[:, None]
		col = mix(col, (0.315, 0.220, 0.170), on)
		return mix(col, col * 1.18, c["below"]), 0.0006 * on + 0.00012 * folds
	eyes = [{"c": (0.0092 * x, 0.0088, -0.0560), "r": (0.0021,) * 3, "part": H, "segs": 8, "rings": 6} for x in (1, -1)]

	def weigh(V, P, G, K):
		ax = np.abs(V[:, 0])
		on = np.isin(P, (S.WING_L, S.WING_R, S.TIP_L, S.TIP_R))
		hand, right = ax > wrist[0], V[:, 0] > 0
		P = np.where(on, np.where(hand, np.where(right, S.TIP_R, S.TIP_L), np.where(right, S.WING_R, S.WING_L)), P)
		g = np.where(hand, 1 - sstep(wrist[0], wrist[0] + 0.024, ax), 1 - sstep(shoulder[0] * 0.55, shoulder[0] * 1.6, ax))
		return P, np.where(on, g, G), K
	joints = {H: ((0, 0.004, -0.034), 0.007, None), S.TAIL: ((0, 0, 0.022), 0.004, None)}
	for x, arm, tip in ((1, S.WING_R, S.TIP_R), (-1, S.WING_L, S.TIP_L)):
		joints[arm] = (tuple(shoulder * (x, 1, 1)), 0.008, None)
		joints[tip] = (tuple(wrist * (x, 1, 1)), 0.010, tuple(shoulder * (x, 1, 1)))
	return {"id": "works_bat", "shapes": sh, "voxel": 0.0009, "tris": 1700, "tex": 512, "reach": 0.012, "eyes": eyes, "skin": skin, "eye": pupil((0.03, 0.022, 0.02)), "blades": blades, "blade": wing, "weigh": weigh, "joints": joints}


# ------------------------------------------------------------------ silk moth
def lantern_moth():
	"""A pale silk moth, 13 cm across: furred body, combed feelers, an eye on every wing."""
	H = S.HEAD
	sh = [Ell((0, 0.0005, -0.0085), (0.0088, 0.0086, 0.0110), (0, 0, 0), S.BODY, 0.003), Tube([(0, 0, 0.001), (0, -0.0010, 0.014), (0, -0.0020, 0.029)], [0.0072, 0.0070, 0.0028], k=0.003, n=5),
		Ell((0, 0.0002, -0.0200), (0.0050, 0.0046, 0.0044), (0, 0, 0), H, 0.002)]
	sh += mirror(lambda x: [Tube([(0.0040 * x, -0.006, z), (0.0095 * x, -0.0085, z - 0.002), (0.0100 * x, -0.0130, z - 0.005)], [0.0012, 0.0009, 0.0006], k=0.0008) for z in (-0.012, -0.006)])
	sho = np.array((0.004, 0.0040, -0.008))
	fore = [(0.020, -0.0150), (0.044, -0.0235), (0.058, -0.0235), (0.0655, -0.0160), (0.0625, -0.0030), (0.0565, 0.0115), (0.036, 0.0110), (0.0150, 0.0100)]
	hind = [(0.018, 0.0050), (0.037, 0.0095), (0.0475, 0.0210), (0.0440, 0.0350), (0.0300, 0.0425), (0.0145, 0.0375), (0.0040, 0.0260)]
	blades = []
	for x in (1, -1):
		part = S.WING_R if x > 0 else S.WING_L
		for i, (line, rows, y) in enumerate(((fore, 15, 0.0), (hind, 13, -0.0014))):
			rim = along(line, rows)
			g = [[(e[0] * t, y + 0.0030 * np.sin(np.pi * t) - 0.0025 * t * t, (0.004 * i + (e[1] - 0.004 * i) * t)) for t in np.linspace(0.02, 1, 5)] for e in rim]
			blades.append(sheet((np.array(g) + sho) * (x, 1, 1), part, 1 + i, 0.00015))
		blades.append(blade((0.0018 * x, 0.0026, -0.0225), (0.0185 * x, 0.0062, -0.0400), 0.0070, (0, 1, 0), H, 5, 4, bend=0.0015, tail=0.6, neck=0.35, thick=0.0002, sweep=0.004 * x))

	def skin(c):
		p, z = c["p"], c["p"][:, 2]
		flow = norm(np.stack([p[:, 0] * 25, np.full(len(p), 0.1), np.ones(len(p))], -1) + 0.6 * np.stack([noise(p, 300, 31) - 0.5, noise(p, 300, 32) - 0.5, np.zeros(len(p))], -1))
		ring = sstep(0.55, 0.85, 0.5 + 0.5 * np.cos(z * 1450)) * sstep(0.003, 0.007, z)
		tip = mix(fill(p, (0.66, 0.60, 0.47)), (0.36, 0.245, 0.150), ring * 0.8)
		tip = mix(tip, (0.42, 0.29, 0.18), sstep(0.0025, 0.0012, np.abs(z + 0.0165)))          # a brown collar
		tip = mix(tip, (0.30, 0.21, 0.14), sstep(-0.0060, -0.0085, p[:, 1]))
		out, h = coat(c, flow, 0.0040, 0.0005, tip, tip * 0.62)
		return out, np.zeros(len(p)), h

	def wing(c):
		p = np.stack([np.abs(c["p"][:, 0]) - sho[0], c["p"][:, 2] - sho[2]], -1)
		feeler, back = c["id"] == 5, c["id"] == 2
		o3 = np.stack([p[:, 0], np.zeros(len(p)), p[:, 1]], -1)
		out = c["a"] * 0.5 + 0.5                       # 0 at the shoulder, 1 at the rim
		wob = 0.05 * (fbm(o3, 130, 4) - 0.5) + 0.012 * np.sin(c["t"] * 38)
		col = mix(fill(c["p"], (0.66, 0.595, 0.455)), (0.73, 0.675, 0.545), fbm(o3, 60, 8))
		col = mix(col, (0.53, 0.41, 0.27), sstep(0.30, 0.02, out + wob) * 0.7)
		col = mix(col, (0.38, 0.255, 0.155), sstep(0.022, 0.010, np.abs(out - 0.36 - wob)) * 0.8)
		col = mix(col, (0.38, 0.255, 0.155), sstep(0.024, 0.010, np.abs(out - 0.76 - wob)) * 0.85)
		col = mix(col, (0.56, 0.42, 0.285), sstep(0.77, 0.82, out - wob) * 0.75)
		col = mix(col, (0.37, 0.25, 0.155), sstep(0.93, 0.975, out + wob * 0.5) * 0.9)
		col = mix(col, (0.44, 0.31, 0.20), sstep(0.13, 0.03, c["t"]) * (~back) * 0.85)      # the strong front edge
		vein = np.abs(np.mod(c["t"] * 7.0, 1) - 0.5) * 2
		col = mix(col, (0.45, 0.35, 0.24), sstep(0.10, 0.03, vein) * sstep(0.12, 0.3, out) * 0.45)
		at = np.where(back[:, None], (0.0265, 0.0225), (0.0375, -0.0070))
		r = np.linalg.norm(p - at, axis=1) / np.where(back, 0.0066, 0.0060)
		eye = mix(fill(c["p"], (0.045, 0.035, 0.035)), (0.60, 0.34, 0.10), sstep(0.52, 0.62, r))
		eye = mix(eye, (0.80, 0.74, 0.62), sstep(0.34, 0.22, np.linalg.norm(p - at - (-0.0014, -0.0012), axis=1) / 0.0066))
		eye = mix(eye, (0.075, 0.050, 0.045), sstep(0.80, 0.88, r))
		col = mix(col, eye, sstep(1.06, 0.98, r))
		dust = noise(o3, 900, 3)
		col = col * (0.94 + 0.12 * dust)[:, None]
		col = mix(col, mix(col, (0.56, 0.47, 0.34), 0.45), c["below"])
		comb = 0.5 + 0.5 * np.cos((c["t"] * 26 - np.abs(c["a"]) * 5) * 2)
		fc = mix(fill(c["p"], (0.27, 0.175, 0.105)), (0.52, 0.38, 0.23), comb)
		fc = mix(fc, (0.60, 0.47, 0.31), sstep(0.16, 0.06, np.abs(c["a"])))
		return np.where(feeler[:, None], fc, col), np.where(feeler, 0.0003 * comb, 0.00012 * sstep(0.10, 0.03, vein))
	eyes = [{"c": (0.0038 * x, 0.0002, -0.0218), "r": (0.0017,) * 3, "part": H, "segs": 8, "rings": 6} for x in (1, -1)]
	return {"id": "lantern_moth", "shapes": sh, "voxel": 0.0005, "tris": 1500, "tex": 512, "reach": 0.006, "eyes": eyes, "skin": skin, "eye": pupil((0.05, 0.035, 0.03)), "blades": blades, "blade": wing, "blade_focus": 2.2,
		"joints": {S.WING_L: (tuple(sho * (-1, 1, 1)), 0.003, None), S.WING_R: (tuple(sho), 0.003, None), H: ((0, 0, -0.017), 0.003, None)}}


# ------------------------------------------------------------------ brown hare
def anvil_hare():
	"""Up on its forelegs, long in the leg and ear, never as round as a rabbit."""
	H, F, B = S.HEAD, S.FRONT, S.HIND
	at = (0.0312, 0.2640, -0.1760)
	sh = [
		Ell((0, 0.146, 0.110), (0.070, 0.092, 0.104), (10, 0, 0), S.BODY, 0.03),
		Ell((0, 0.156, 0.010), (0.056, 0.070, 0.116), (8, 0, 0), S.BODY, 0.05),
		Ell((0, 0.158, -0.090), (0.049, 0.064, 0.062), (24, 0, 0), S.BODY, 0.035),
		Tube([(0, 0.176, -0.098), (0, 0.222, -0.138), (0, 0.246, -0.156)], [0.046, 0.034, 0.030], part=H, k=0.03),
		Ell((0, 0.2570, -0.1660), (0.0315, 0.0345, 0.0450), (-16, 0, 0), H, 0.016),
		Tube([(0, 0.2530, -0.1860), (0, 0.2400, -0.2220)], [0.0265, 0.0180], part=H, k=0.014),
		Ell((0, 0.2320, -0.2090), (0.0140, 0.0105, 0.0190), (-14, 0, 0), H, 0.009),
		Ell((0, 0.1400, 0.2180), (0.0190, 0.0225, 0.0280), (28, 0, 0), S.TAIL, 0.008),
	]

	def side(x):
		return [
			Ell((0.0170 * x, 0.2430, -0.1840), (0.0155, 0.0185, 0.0250), (0, 0, 0), H, 0.012),
			Ell((0.0098 * x, 0.2385, -0.2270), (0.0096, 0.0092, 0.0100), (0, 0, 0), H, 0.005),
			Ell((0.0300 * x, 0.2640, -0.1760), (0.0072, 0.0096, 0.0112), (0, 0, 0), H, 0.005, cut=True),
			Tube([(0.0130 * x, 0.282, -0.148), (0.0220 * x, 0.322, -0.132), (0.0280 * x, 0.366, -0.116), (0.0300 * x, 0.420, -0.100)], [0.0092, 0.0165, 0.0152, 0.0040], part=H, k=0.008, flat=(1.0, 0.40), up=(0.45 * x, 0, -1), n=5, tag="ear"),
			Tube([(0.0180 * x, 0.297, -0.1475), (0.0250 * x, 0.326, -0.1390), (0.0300 * x, 0.392, -0.1155)], [0.0062, 0.0122, 0.0054], part=H, k=0.003, flat=(1.0, 0.40), up=(0.45 * x, 0, -1), n=4, cut=True, tag="inner"),
			Ell((0.0530 * x, 0.120, 0.112), (0.0330, 0.080, 0.080), (-26, 0, 6 * x), B, 0.020),
			Tube([(0.0640 * x, 0.076, 0.072), (0.0660 * x, 0.046, 0.128), (0.0670 * x, 0.024, 0.162)], [0.0290, 0.0190, 0.0125], part=B, k=0.016),
			Tube([(0.0670 * x, 0.0200, 0.164), (0.0680 * x, 0.0145, 0.100), (0.0690 * x, 0.0125, 0.034)], [0.0140, 0.0128, 0.0118], part=B, k=0.009, flat=(1.1, 0.95)),
			Tube([(0.0330 * x, 0.142, -0.104), (0.0340 * x, 0.086, -0.108), (0.0320 * x, 0.050, -0.124), (0.0315 * x, 0.022, -0.128)], [0.0270, 0.0160, 0.0118, 0.0102], part=F, k=0.016, n=6),
			Ell((0.0315 * x, 0.0118, -0.1390), (0.0114, 0.0112, 0.0195), (0, 0, 0), F, 0.007),
		]
	sh += mirror(side)

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
		up, m = n[:, 1], len(p)
		ear = sstep(0.0030, 0.0008, f.tag_d(p, "ear")) * sstep(0.286, 0.298, y)
		head = sstep(-0.128, -0.150, z) * sstep(0.205, 0.225, y)
		legs = np.maximum(sstep(0.085, 0.045, y), sstep(0.120, 0.080, y) * sstep(-0.075, -0.09, z))
		tail = sstep(0.004, 0.0, np.linalg.norm((p - (0, 0.140, 0.218)) / (0.0205, 0.0245, 0.0300), axis=1) * 0.02 - 0.0205) * sstep(0.190, 0.202, z)
		flow = np.stack([p[:, 0] * 2.5, np.full(m, -0.45), np.ones(m)], -1)
		flow = mix(flow, np.stack([p[:, 0] * 7, np.full(m, 0.25), np.ones(m)], -1), head)
		flow = mix(flow, np.tile((0.0, 1.0, 0.25), (m, 1)), ear)
		flow = mix(flow, np.tile((0.0, -1.0, 0.1), (m, 1)), legs)
		flow = norm(flow + 0.4 * np.stack([noise(p, 34, 31) - 0.5, noise(p, 34, 32) - 0.5, noise(p, 34, 33) - 0.5], -1))
		tip = mix(fill(p, (0.46, 0.325, 0.190)), (0.345, 0.240, 0.145), sstep(0.2, 0.9, up) * 0.8)
		tip = mix(tip, (0.52, 0.345, 0.185), sstep(0.3, -0.5, n[:, 2]) * sstep(-0.05, -0.12, z) * (1 - head) * 0.9)       # a russet chest
		tip = mix(tip, (0.49, 0.340, 0.195), legs * 0.8)
		tip = mix(tip, (0.42, 0.375, 0.310), sstep(0.06, 0.14, z) * sstep(0.0, 0.5, np.abs(n[:, 0])) * 0.45)       # greyer over the haunch
		und = tip * 0.36
		white = sstep(-0.45, -0.85, up) * sstep(0.115, 0.095, y) * sstep(-0.09, -0.05, z)
		white = np.maximum(white, near(p, (0, 0.225, -0.205), 0.014, 0.024))
		tip, und = mix(tip, (0.70, 0.655, 0.575), white), mix(und, (0.50, 0.45, 0.38), white)
		face = head * (1 - ear)
		ring = near(p, at, 0.0140, 0.0205) * face
		tip, und = mix(tip, (0.62, 0.52, 0.375), ring * 0.7), mix(und, (0.42, 0.33, 0.22), ring * 0.7)
		streak = sstep(0.0065, 0.003, np.abs(y - 0.2560 - 0.10 * (z + 0.20))) * sstep(-0.188, -0.200, z) * sstep(-0.236, -0.222, z)
		tip = mix(tip, (0.60, 0.49, 0.35), streak * 0.5 * face)
		inn = sstep(0.0032, 0.0012, f.tag_d(p, "inner")) * ear
		tip, und = mix(tip, (0.60, 0.44, 0.34), inn), mix(und, (0.47, 0.32, 0.25), inn)
		black = ear * sstep(0.376, 0.396, y + 0.006 * (noise(p, 260, 7) - 0.5))
		black = np.maximum(black, tail * sstep(-0.2, 0.35, up + 0.3 * n[:, 2] * 0))
		tip, und = mix(tip, (0.060, 0.050, 0.047), black), mix(und, (0.035, 0.03, 0.03), black)
		lit = tail * (1 - black)
		tip, und = mix(tip, (0.78, 0.75, 0.69), lit), mix(und, (0.58, 0.54, 0.48), lit)
		short = np.clip(head + legs, 0, 1)
		a, ha = coat(c, flow, 0.0165, 0.0018, tip, und)
		b, hb = coat(c, flow, 0.0090, 0.0014, tip, mix(und, tip, 0.35), 0.6)
		out, h = mix(a, b, short), ha * (1 - short) + hb * short
		fleck = sstep(0.60, 0.74, noise(p * (1, 1, 0.45), 190, 12)) * (1 - short) * sstep(-0.3, 0.3, up)       # the black hairs through its back
		out = mix(out, (0.10, 0.075, 0.055), fleck * 0.45)
		out = out * (0.86 + 0.28 * fbm(p, 42, 8))[:, None]
		out = mix(out, (0.060, 0.042, 0.032), near(p, at, 0.0112, 0.0140) * 0.9)
		nose = near(p, (0, 0.2435, -0.2385), 0.0050, 0.0076)
		out = mix(out, (0.27, 0.185, 0.160), nose)
		slit = sstep(0.0013, 0.0004, ax) * sstep(0.2415, 0.2395, y) * sstep(0.2280, 0.2305, y) * sstep(-0.224, -0.228, z)
		nost = near(p, (0.0044, 0.2430, -0.2385), 0.0011, 0.0026)
		return mix(out, (0.07, 0.045, 0.04), np.maximum(slit, nost)), np.full(m, 0.8) * (1 - np.maximum(white, lit) * 0.7), h * (1 - nose)

	def eye(c):
		a = -c["u"][:, 2]
		out = mix(fill(c["u"], (0.40, 0.225, 0.065)), (0.24, 0.125, 0.035), sstep(0.88, 0.62, a))
		out = mix(out, (0.012, 0.010, 0.010), sstep(0.80, 0.86, a))
		return mix(out, (0.035, 0.025, 0.02), sstep(0.55, 0.42, a))
	eyes = [{"c": (0.0268 * x, at[1], at[2]), "r": (0.0106,) * 3, "turn": (4, -76 * x, 0), "part": H, "segs": 14, "rings": 9} for x in (1, -1)]
	return {"id": "anvil_hare", "shapes": sh, "voxel": 0.0022, "tris": 3500, "tex": 512, "reach": 0.035, "eyes": eyes, "skin": skin, "eye": eye,
		"focus": lambda p: np.where((p[:, 2] < -0.14) & (p[:, 1] > 0.215), 1.6, 1.0),
		"joints": {H: ((0, 0.190, -0.112), 0.032, None), F: ((0, 0.140, -0.106), 0.018, None), B: ((0, 0.140, 0.110), 0.026, None), S.TAIL: ((0, 0.135, 0.196), 0.008, None)}}


# ------------------------------------------------------------------ slag toad
def slag_toad():
	"""Broad and warty, the colours of the heap it lives on: ash, rust and a copper eye."""
	base = frog()
	sh = list(base["shapes"]) + [Ell((0, 0.0400, 0.016), (0.0465, 0.0300, 0.0520), (16, 0, 0), S.BODY, 0.02)]
	sh += mirror(lambda x: [Ell((0.0270 * x, 0.0655, -0.0190), (0.0080, 0.0062, 0.0175), (14, -16 * x, 0), S.BODY, 0.004, tag="gland")])
	trunk = [s for s in sh if s.part == S.BODY]
	rng, warts = np.random.default_rng(7), []
	while len(warts) < 34:
		x, z = rng.uniform(-0.038, 0.038), rng.uniform(-0.022, 0.058)
		if any(np.hypot(x - w[0], z - w[2]) < 0.0090 for w in warts):
			continue
		ys = np.linspace(0.085, 0.030, 120)
		d = np.min([s.d(np.stack([np.full(120, x), ys, np.full(120, z)], -1)) for s in trunk], axis=0)
		if d.min() < 0:
			warts.append((x, ys[np.argmax(d < 0)] - 0.0004, z))
	for w in warts:
		r = rng.uniform(0.0019, 0.0036)
		sh.append(Ell(w, (r, r * 0.85, r), (0, 0, 0), S.BODY, 0.0016, tag="wart"))

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
		sd, ss = S.seeds_on(c["hv"], c["hf"], lambda q: 0.0020 + 0.0026 * noise(q, 90, 3), 5)
		i, e, _ = S.cells(p, sd, ss)
		w = fbm(p, 46, 11)
		col = mix(fill(p, (0.225, 0.195, 0.165)), (0.330, 0.290, 0.240), fbm(p, 34, 2))
		col = mix(col, (0.340, 0.170, 0.085), sstep(0.52, 0.64, fbm(p, 52, 21)) * 0.65)              # rust
		dark = sstep(0.545, 0.585, w) * sstep(-0.1, 0.3, n[:, 1])
		col = mix(col, (0.085, 0.073, 0.066), dark * 0.88)
		legs = sstep(0.040, 0.047, ax)
		col = mix(col, (0.10, 0.085, 0.075), sstep(0.55, 0.8, 0.5 + 0.5 * np.sin((ax + z * 0.6) * 330)) * legs * sstep(0.012, 0.018, y) * 0.7)
		col = mix(col, (0.455, 0.405, 0.320), sstep(0.0022, 0.0009, ax) * sstep(0.3, 0.7, n[:, 1]) * 0.8)       # a pale line down its back
		wart = sstep(0.0016, 0.0002, f.tag_d(p, "wart"))
		col = mix(col, (0.420, 0.235, 0.120), wart * 0.75)
		gland = sstep(0.0018, 0.0, f.tag_d(p, "gland"))
		col = mix(col, (0.365, 0.255, 0.165), gland * 0.7)
		belly = np.maximum(sstep(0.0, -0.5, n[:, 1]) * (1 - legs), sstep(0.0455, 0.0435, y + 0.10 * (z + 0.05)) * sstep(-0.010, -0.030, z) * (1 - legs))
		col = mix(col, mix(fill(p, (0.50, 0.455, 0.365)), (0.25, 0.215, 0.18), sstep(0.55, 0.65, fbm(p, 110, 4)) * 0.7), belly * 0.9)
		mouth = sstep(0.0011, 0.0003, np.abs(y - 0.0462 + 0.10 * (z + 0.05))) * sstep(-0.016, -0.026, z) * sstep(0.040, 0.034, ax)
		col = mix(col, (0.06, 0.05, 0.045), mouth * 0.9)
		col = mix(col, (0.03, 0.028, 0.025), near(p, (0.0068, 0.0610, -0.0755), 0.0010, 0.0022))
		col = col * (0.72 + 0.36 * sstep(0.0, 0.5, e))[:, None]
		return col, np.full(len(p), 0.5), 0.0012 * sstep(0.0, 0.6, e) * (0.35 + rnd(i, 3)) - 0.0009 * mouth
	return {**base, "id": "slag_toad", "shapes": sh, "tris": 3000, "skin": skin, "eye": pupil((0.46, 0.225, 0.060), 1.9, 0.40), "gloss": 0.18}


SPECS = {f.__name__: f for f in (jackdaw, jackdaw_fly, kestrel, kestrel_fly, works_bat, lantern_moth, anvil_hare, slag_toad)}
