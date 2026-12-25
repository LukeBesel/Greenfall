"""Birds. One body plan (body, neck, head, bill, folded or spread wings, legs), each kind its own
measures and plumage. The body, bill and legs are one soft field; the long feathers of wings and tail
are blades of their own (sculpt.blade), so a spread wing has a real feathered edge."""
import numpy as np

import sculpt as S
from fur import fill, near
from sculpt import Ell, Tube, blade, fbm, mix, noise, norm, scallop, sstep

PRIM, SEC, TAILF, FOLD = 100, 200, 300, 400
BL, BR = S.BL, S.BR


def rgb(h):
	return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def yz(pts):
	return [(0.0, y, z) for y, z in pts]


def bird(b):
	"""b: the kind's measures, see KINDS below. Points down the middle are (y, z)."""
	fly = "wing" in b
	H = S.HEAD
	k = b.get("k", 0.012)
	sh = [Tube(yz(b["body"][0]), b["body"][1], part=S.BODY, k=k, flat=b.get("flat"), n=6)]
	for e in b.get("lumps", []):
		sh.append(Ell(e[0], e[1], e[2] if len(e) > 2 else (0, 0, 0), S.BODY, k))
	sh.append(Tube(yz(b["neck"][0]), b["neck"][1], part=H, k=b.get("neck_k", k), n=6, tag="neck"))
	hc, hr = b["head"][0], b["head"][1]
	sh.append(Ell((0, hc[0], hc[1]), hr, (b["head"][2] if len(b["head"]) > 2 else 0, 0, 0), H, k * 0.7))
	for e in b.get("face", []):
		sh += [Ell((x * e[0][0], e[0][1], e[0][2]), e[1], e[2] if len(e) > 2 else (0, 0, 0), H, e[3] if len(e) > 3 else k * 0.4) for x in ((1, -1) if e[0][0] else (1,))]
	bills = b["bill"]
	for pts, rad, flat in bills:
		sh.append(Tube(yz(pts), rad, part=H, k=b.get("bill_k", 0.0012), flat=flat, n=5, tag="bill"))
	fold = b.get("fold")
	if fold:
		for x in (1, -1):
			a, z1 = fold["a"], fold["b"]
			mid = [(a[i] + z1[i]) * 0.5 for i in range(3)]
			ln = np.linalg.norm(np.subtract(z1, a)) * 0.5
			tilt = np.degrees(np.arctan2(-(z1[1] - a[1]), z1[2] - a[2]))
			yaw = np.degrees(np.arctan2(z1[0] - a[0], z1[2] - a[2]))
			sh.append(Ell((x * mid[0], mid[1], mid[2]), (fold["thick"], fold["deep"], ln * 1.08), (tilt, x * yaw, 0), S.BODY, fold.get("k", 0.004), tag="wing"))
	leg = b.get("leg")
	joints = {H: ((0, *b["pivot"]), b.get("neck_r", k * 1.6), None)}
	if leg:
		for x in (1, -1):
			part = b.get("leg_part", BR if x > 0 else BL)
			if leg.get("one") and x < 0:
				continue
			hip, ank, ft = ((x * q[0], q[1], q[2]) for q in (leg["hip"], leg["ankle"], leg["foot"]))
			r = leg["r"]
			sh.append(Tube([hip, ank], [leg["thigh"], r * 1.25], part=part, k=k * 0.8, tag="thigh"))
			sh.append(Tube([ank, ft], [r * 1.12, r], part=part, k=r * 0.8, n=4, tag="leg"))
			sh.append(Ell(ank, (r * 1.45,) * 3, (0, 0, 0), part, r, tag="leg"))
			tl, tr = leg["toe"], leg.get("toe_r", r * 0.85)
			for ang in (-26, 0, 26):
				t = np.radians(ang + x * leg.get("out", 6))
				end = (ft[0] + np.sin(t) * tl, tr * 0.75, ft[2] - np.cos(t) * tl)
				sh.append(Tube([ft, (ft[0] + np.sin(t) * tl * 0.5, tr * 1.15, ft[2] - np.cos(t) * tl * 0.5), end], [tr * 1.1, tr, tr * 0.6], part=part, k=tr * 0.8, n=3, tag="leg"))
			if leg.get("back", 0.45):
				sh.append(Tube([ft, (ft[0], tr * 0.7, ft[2] + tl * leg.get("back", 0.45))], [tr, tr * 0.6], part=part, k=tr * 0.8, tag="leg"))
			if leg.get("web"):
				sh.append(Tube([(ft[0], tr * 0.8, ft[2] - tl * 0.1), (ft[0] + x * np.sin(np.radians(leg.get("out", 6))) * tl * 0.86, tr * 0.62, ft[2] - tl * 0.84)], [tl * 0.08, tl * 0.40], part=part, k=tr, flat=(1.0, tr * 0.45 / (tl * 0.4)), n=2, tag="leg"))
			if not leg.get("fixed"):
				joints[part] = (hip, k, None)
	for pts, rad in b.get("trail", []):   # legs held out behind in flight
		for x in (1, -1):
			sh.append(Tube([(x * q[0], q[1], q[2]) for q in pts], rad, part=S.BODY, k=0.004, n=4, tag="leg"))
	blades = []
	t = b["tail"]
	n = t["n"]
	for i in range(n):
		q = (i - (n - 1) / 2) / max((n - 1) / 2, 1)
		a = np.radians(q * t["spread"])
		ln = t["len"] * (1 - t.get("round", 0.12) * q * q + t.get("fork", 0.0) * abs(q) ** t.get("fork_p", 1.5))
		r0 = v3 = (q * t["root_w"], t["at"][0] - 0.0012 * abs(q) * n * 0.5, t["at"][1])
		d = (np.sin(a) * ln, np.sin(np.radians(t["up"])) * ln * np.cos(a), np.cos(a) * np.cos(np.radians(t["up"])) * ln)
		blades.append(blade(r0, np.add(v3, d), t["w"], (q * -t.get("roof", 0.25), 1, 0), S.TAIL, TAILF + i, 3, tail=t.get("tip", 0.22), neck=0.6, thick=b.get("thick", 0.0006)))
	joints[S.TAIL] = ((0, *t["at"]), k, None)
	if fold:
		m = fold.get("n", 4)
		for x in (1, -1):
			for i in range(m):
				e = np.array(fold["b"]) + (-0.10 * fold["deep"] * i * 0, 0, 0)
				a = np.array(fold["a"])
				ax = norm(e - a)
				rt = e - ax * fold["tip"] * 0.95 + np.array((0.0006 * (m - i), fold["deep"] * (0.28 - 0.22 * i), 0))
				en = e + ax * fold["tip"] * (1 - 0.17 * (m - 1 - i)) + np.array((-0.25 * fold["thick"], fold["deep"] * (-0.05 - 0.05 * i), 0)) + np.array(fold.get("off", (0, 0, 0)))
				rt[0] *= x
				en[0] *= x
				blades.append(blade(rt, en, fold["w"], (x * 0.8, 0.75, 0), S.BODY, FOLD + i, 3, tail=0.35, neck=0.8, thick=b.get("thick", 0.0006)))
	if fly:
		w = b["wing"]
		_wings(b, w, sh, blades, joints)
	eye = b["eye"]
	eyes = []
	for x in (1, -1):
		eyes.append({"c": (x * eye["at"][0], eye["at"][1], eye["at"][2]), "r": (eye["r"],) * 3, "turn": (eye.get("tilt", 0), -eye.get("yaw", 78) * x, 0), "part": H, "segs": 12, "rings": 8})

	def paint_eye(c):
		a = -c["u"][:, 2]
		o = mix(fill(c["u"], rgb(eye.get("iris", "1a110c"))), (0.012, 0.010, 0.010), sstep(eye.get("pupil", 0.72) - 0.1, eye.get("pupil", 0.72), a))
		return mix(o, (0.03, 0.025, 0.02), sstep(0.35, 0.15, a))

	spec = {"id": b["id"], "shapes": sh, "voxel": b["voxel"], "tris": b.get("tris", 2000), "tex": b.get("tex", 512), "reach": b.get("reach", 0.02), "eyes": eyes,
		"blades": blades, "skin": lambda c: _skin(b, c), "eye": paint_eye, "blade": lambda c: _blade(b, c), "joints": joints,
		"focus": lambda p: np.where(np.linalg.norm(p - np.array((0, hc[0], hc[1])), axis=1) < max(hr) * 1.7, b.get("focus", 1.5), 1.0)}
	if fly:
		w = b["wing"]

		def weigh(V, P, G, K):
			ax = np.abs(V[:, 0])
			on = (P == S.WING_L) | (P == S.WING_R) | (P == S.TIP_L) | (P == S.TIP_R)
			hand = ax > w["wrist"][0]
			right = V[:, 0] > 0
			P = np.where(on, np.where(hand, np.where(right, S.TIP_R, S.TIP_L), np.where(right, S.WING_R, S.WING_L)), P)
			s0, w0 = w["shoulder"][0], w["wrist"][0]
			# The bend lies close round its joint: spread along the wing it would add to the slope and break the wing.
			g = np.where(hand, 1 - sstep(w0, w0 + (w["hand"][0] - w0) * 0.35, ax), 1 - sstep(s0 * 0.55, s0 * 1.45, ax))
			return P, np.where(on, g, G), K
		spec["weigh"] = weigh
	return spec


def _wings(b, w, sh, blades, joints):
	"""Spread: a flat arm (shoulder, wrist, hand) in the field, secondaries on the arm, primaries on the hand."""
	th = b.get("thick", 0.0006)
	for x in (1, -1):
		arm, tip = (S.WING_R, S.TIP_R) if x > 0 else (S.WING_L, S.TIP_L)
		p = [np.array((x * q[0], q[1], q[2])) for q in (w["shoulder"], w["wrist"], w["hand"])]
		c = w["chord"]
		fl = (1.0, w.get("fat", 0.2))
		sh.append(Tube([p[0] * (0.25, 1, 1), p[0], (p[0] + p[1]) * 0.5 + (0, 0, -0.1 * c), p[1]], [c * 1.0, c, c * 0.95, c * 0.72], part=arm, k=b.get("k", 0.012) * 0.6, flat=fl, n=4, tag="arm"))
		sh.append(Tube([p[1], (p[1] + p[2]) * 0.5, p[2]], [c * 0.72, c * 0.55, c * 0.22], part=tip, k=c * 0.3, flat=fl, n=3, tag="arm"))
		n = w["ns"]
		for i in range(n):
			q = i / (n - 1)
			rt = p[0] * (0.8, 1, 1) + (p[1] - p[0] * (0.8, 1, 1)) * q + (0, -0.0008 - 0.0002 * i, 0)
			ln = w["sec"][0] + (w["sec"][1] - w["sec"][0]) * q
			a = np.radians(mix(94, 80, q))
			end = rt + np.array((x * np.cos(a) * ln, w.get("droop", -0.04) * ln, np.sin(a) * ln))
			gap = abs(p[1][0] - p[0][0]) / (n - 1)
			blades.append(blade(rt, end, gap * 1.75, (0, 1, 0), arm, SEC + i, 3, bend=ln * 0.05, tail=0.2, neck=0.8, thick=th))
		m = w["np"]
		for i in range(m):   # 0: next to the arm, m - 1: the wing's tip
			q = i / (m - 1)
			rt = p[1] + (p[2] - p[1]) * q + (0, -0.0008 - 0.0002 * (n + i), 0)
			a = np.radians(np.interp(q, w["fan_q"], w["fan"]) if "fan_q" in w else mix(78, w.get("tip_a", 12), q ** 0.85))
			ln = np.interp(q, (0, 0.35, 0.7, 0.88, 1), w["prim"])
			end = rt + np.array((x * np.cos(a) * ln, w.get("rise", 0.03) * ln * q, np.sin(a) * ln))
			blades.append(blade(rt, end, w["pw"], (0, 1, 0), tip, PRIM + i, 4, bend=ln * 0.03, tail=w.get("ptip", 0.3), neck=0.7, thick=th, sweep=x * -0.03 * ln * q))
		joints[arm] = (tuple(p[0]), 0.02, None)
		joints[tip] = (tuple(p[1]), 0.02, tuple(p[0]))


# ------------------------------------------------------------------------------------- plumage
def _axis(b):
	pts = np.array(yz(b["body"][0]))
	return pts[0], pts[-1]


def _skin(b, c):
	p, n, f = c["p"], c["n"], c["field"]
	m = len(p)
	ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
	front, back = _axis(b)     # the body's line, breast to rump
	d = norm(back - front)
	ln = np.linalg.norm(back - front)
	u = (p - front) @ d / ln
	on = front + np.clip(u, 0, 1)[:, None] * (back - front)
	ang = np.arctan2(ax, np.sum((p - on) * np.cross((1.0, 0, 0), d) * (-1 if np.cross((1.0, 0, 0), d)[1] < 0 else 1), -1))   # 0 along the back, pi along the belly
	tags = {s.tag for s in f.shapes}
	dist = lambda t: f.tag_d(p, t) if t in tags else np.full(m, 1.0)
	hc, hr = np.array((0, *b["head"][0])), np.array(b["head"][1])
	parts = f.part_d(p)
	head = sstep(-0.3, 0.5, (parts[S.BODY] - parts[S.HEAD]) / (hr[0] * 0.8)) * sstep(0.6, 0.15, parts[S.HEAD] / hr[0])
	hq = (p - hc) / hr          # in head radii: x out, y up, z back
	M = {"p": p, "n": n, "ax": ax, "y": y, "z": z, "u": u, "ang": ang, "up": n[:, 1], "head": head, "hq": np.stack([np.abs(hq[:, 0]), hq[:, 1], hq[:, 2]], -1),
		"ns": lambda s, k=1: fbm(p, s, k), "eye": lambda r0, r1: near(p, b["eye"]["at"], b["eye"]["r"] * r0, b["eye"]["r"] * r1)}
	base = b["coat"](M)
	nf = b.get("feather", (15, 13))
	e, q, idn = scallop(u * nf[0] + 0.25 * np.cos(ang * 3), ang / np.pi * nf[1], 3)
	small = np.clip(head * 1.3, 0, 1)
	flow = norm(np.tile(d, (m, 1)) * 1.0 + np.stack([p[:, 0] * 2, np.full(m, -0.35), np.zeros(m)], -1) + 0.25 * np.stack([noise(p, 1.6 / hr[0], 31) - 0.5, noise(p, 1.6 / hr[0], 32) - 0.5, np.zeros(m)], -1))
	flow = np.where((head > 0.5)[:, None], norm(np.stack([p[:, 0] / hr[0] * 0.3, np.full(m, b.get("neck_flow", -0.7)), np.full(m, 0.7)], -1)), flow)
	cell = b.get("barb", hr[0] * 0.055)
	hair = S.flow_hair(f, p, n, flow, cell * 7, cell, 5)
	tip = sstep(0.22, 0.0, e)
	under = sstep(0.55, 1.0, e)
	col = np.array(base, dtype=float)
	if "scale" in b:                               # each body feather drawn on its own (hen, owl, grouse)
		s = b["scale"](M, e, q, idn, col)
		col = mix(col, s, 1 - small * b.get("scale_head", 1.0))
	else:
		col = col * (1 + (1 - small) * b.get("tile", 0.07) * (tip * 0.9 - under * 0.9))[:, None]
	col = col * (0.93 + 0.14 * hair)[:, None] * (0.94 + 0.12 * fbm(p, 0.9 / hr[0], 8))[:, None]
	h = (1 - small) * cell * b.get("relief", 0.55) * (sstep(1, 0, e) * 0.8 - sstep(0.06, 0.0, e) * 0.5) + hair * cell * 0.4
	soft = np.zeros(m)
	fold = b.get("fold")
	if fold:
		wd = dist("wing")
		wm = sstep(0.0022 if hr[0] < 0.03 else 0.004, 0.0005, wd) * (1 - small)
		a, z1 = np.array(fold["a"]), np.array(fold["b"])
		wx = norm(z1 - a)
		wl = np.linalg.norm(z1 - a)
		q3 = np.stack([ax, y, z], -1)
		s = ((q3 - a) @ wx) / wl
		wy = np.cross(wx, (1.0, 0, 0))
		wy = wy * np.sign(wy[1])
		t = ((q3 - a) @ wy) / fold["deep"]
		wc, wh = _folded(b, M, s, t, cell)
		col, h = mix(col, wc, wm), h * (1 - wm) + wh * wm
	arm = dist("arm")
	if "wing" in b:
		am = sstep(0.004, 0.001, arm) * sstep(b["wing"]["shoulder"][0] * 0.6, b["wing"]["shoulder"][0] * 1.0, ax)
		s0 = b["wing"]["shoulder"][0]
		am = np.maximum(am, sstep(s0 * 1.5, s0 * 2.0, ax) * sstep(hr[0] * 0.6, hr[0] * 1.2, parts[S.HEAD]))    # the wrist swells out over its two tubes
		ac, ah = _arm(b, M, cell)
		col, h = mix(col, ac, am), h * (1 - am) + ah * am
	th = dist("thigh")
	if "thigh" in b:
		tm = sstep(0.003, 0.0005, th) * sstep(0.0, 0.4, (parts[S.BODY]) / hr[0])
		col = mix(col, b["thigh"] * (0.9 + 0.2 * hair)[:, None], tm)
	lg = dist("leg")
	r = b["leg"]["r"] if "leg" in b else b.get("trail_r", 0.003)
	lm = sstep(r * 0.55, r * 0.15, lg) * (1 - sstep(r * 0.2, -r * 1.2, np.minimum(parts[S.BODY], th) if "thigh" in tags else parts[S.BODY]))
	if "leg_col" in b:
		ring = np.abs(np.mod(y / (r * 1.5) + 0.2 * np.sin(ax / r * 2), 1) - 0.5) * 2
		toe = np.abs(np.mod(z / (r * 1.3), 1) - 0.5) * 2
		pat = np.where(y > r * 2.4, ring, toe)
		lc = b["leg_col"] * (0.8 + 0.25 * sstep(0.05, 0.4, pat))[:, None] * (0.9 + 0.2 * fbm(p, 1 / r, 4))[:, None]
		col, h = mix(col, lc, lm), h * (1 - lm) + lm * sstep(0.02, 0.3, pat) * r * 0.10
	bl = dist("bill")
	bm = sstep(b.get("bill_edge", hr[0] * 0.05), 0.0, bl) * sstep(-0.35, 0.05, (np.min([s.d(p) for s in f.shapes if s.part == S.HEAD and s.tag != "bill"], axis=0)) / hr[0] * 6 + b.get("bill_back", 0.0))
	bc, bh = b["bill_col"](M, _bill(b, p))
	col = mix(col, bc, bm)
	h = h * (1 - bm) + bh * bm
	sk = near(p, b["eye"]["at"], b["eye"]["r"] * 1.02, b["eye"]["r"] * 1.28)
	col = mix(col, b.get("lid", np.array((0.07, 0.06, 0.055))), sk * 0.9)
	return col, (1 - np.maximum(np.maximum(bm, lm), soft)) * b.get("tint", 0.0), h * (1 - sk)


def _bill(b, p):
	"""(along 0 at the face .. 1 at the tip, height over its middle in radii)."""
	pts = np.array(yz(b["bill"][0][0]))
	rad = b["bill"][0][1]
	sp, sr = S.spline(pts, rad, 8)
	i = np.argmin(np.linalg.norm(p[:, None] - sp[None], axis=-1), axis=1)
	return i / (len(sp) - 1), (p[:, 1] - sp[i, 1]) / np.maximum(sr[i], 1e-5)


def _folded(b, M, s, t, cell):
	"""The closed wing: rows of coverts, then the long feathers lying along each other."""
	e, q, idn = scallop(s * 9.0 + 0.35 * t, t * 3.2 + 0.4 * s, 11)
	big = scallop(s * 3.4 + 0.9 + 0.35 * t, t * 4.5, 12)
	st = (t + 0.35 * s) * 5.0
	fr = st - np.floor(st)
	zone = sstep(0.40, 0.44, s + 0.12 * t)          # 0 coverts, 1 long feathers
	mid = sstep(0.24, 0.26, s + 0.12 * t) * (1 - zone)
	col = b["folded"](M, s, t, {"zone": zone, "mid": mid, "edge": np.where(zone > 0.5, sstep(0.16, 0.03, fr), np.where(mid > 0.5, sstep(0.16, 0.02, big[0]), sstep(0.2, 0.03, e))),
		"id": np.where(zone > 0.5, S.rnd(np.floor(st).astype(int) + 50, 2), np.where(mid > 0.5, big[2], idn)), "row": np.floor(st), "fr": fr, "e": np.where(mid > 0.5, big[0], e), "q": np.where(mid > 0.5, big[1], q)})
	line = np.where(zone > 0.5, sstep(0.0, 0.10, fr) , np.where(mid > 0.5, sstep(1.05, 0.7, big[0]), sstep(1.1, 0.7, e)))
	col = col * (0.72 + 0.28 * line)[:, None]
	bar = 0.5 + 0.5 * np.sin((s * 60 + np.abs(fr - 0.5) * 14) * 2)
	col = col * (0.97 + 0.05 * bar)[:, None]
	h = cell * 1.5 * np.where(zone > 0.5, sstep(1.0, 0.0, fr) , np.where(mid > 0.5, sstep(1, 0, big[0]), sstep(1, 0, e)))
	return col, h


def _arm(b, M, cell):
	"""The spread wing's coverts, above and below."""
	w = b["wing"]
	ax, z = M["ax"], M["z"]
	zl = np.interp(ax, (w["shoulder"][0], w["wrist"][0], w["hand"][0]), (w["shoulder"][2], w["wrist"][2], w["hand"][2]))
	c = w["chord"]
	u = (z - zl) / c + 1.0         # 0 leading edge .. 2 back edge
	span = ax / w["hand"][0]
	e, q, idn = scallop(u * 2.6, ax / c * 2.3, 21)
	above = sstep(-0.15, 0.15, M["up"])
	col = b["spread"](M, u * 0.5, span, above, {"edge": sstep(0.22, 0.03, e), "id": idn, "e": e, "q": q})
	col = col * (0.78 + 0.22 * sstep(1.05, 0.7, e))[:, None]
	return col, cell * 1.4 * sstep(1, 0, e)


def _blade(b, c):
	i = c["id"]
	kind, j = i // 100, i % 100
	a, t = c["a"], c["t"]
	col = np.zeros((len(a), 3))
	for kd, name, cnt in ((1, "prim", b.get("wing", {}).get("np", 1)), (2, "sec", b.get("wing", {}).get("ns", 1)), (3, "rect", b["tail"]["n"]), (4, "foldf", b.get("fold", {}).get("n", 4))):
		m = kind == kd
		if m.any():
			fn = b.get(name) or b["foldf"]
			col[m] = fn(t[m], a[m], j[m], cnt, c["below"][m], c["p"][m])
	barb = 0.5 + 0.5 * np.sin((t * 26 - np.abs(a) * 5) * 6.0)
	shaft = sstep(0.10, 0.03, np.abs(a)) * sstep(1.0, 0.85, t)
	col = col * (0.95 + 0.07 * barb)[:, None] * (1 - 0.20 * sstep(0.72, 1.0, np.abs(a)))[:, None]
	col = mix(col, col * 0.62 + 0.03, shaft * 0.7)
	wd = b.get("fold", {}).get("w", 0.01)
	return col, shaft * wd * 0.03 + barb * wd * 0.004


def lerp3(t, stops):
	"""Colours along t: [(t, rgb), ...]"""
	ts = [s[0] for s in stops]
	cs = np.array([s[1] for s in stops])
	return np.stack([np.interp(t, ts, cs[:, k]) for k in range(3)], -1)


def flat(col):
	return lambda t, a, j, n, below, p: np.tile(col, (len(t), 1)).astype(float)


def cone_bill(length, y0, z0, deep, wide, drop=0.0, hook=0.0):
	"""A plain bill from the face at (y0, z0): upper and lower half."""
	up = ([(y0, z0 + deep), (y0 - drop * 0.35, z0 - length * 0.5), (y0 - drop - hook * 0.4, z0 - length * 0.93), (y0 - drop - hook, z0 - length)],
		[deep, deep * 0.72, deep * 0.3, deep * 0.12], (wide, 1.0))
	return [up]
