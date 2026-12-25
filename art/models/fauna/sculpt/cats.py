"""The house cat, sculpted on the old cat's skeleton (cat.glb). Its skin holds no colours but masks (see
`coated` in fauna_fur.gdshader), so one skin serves all of FaunaRig.CAT_COATS: tabbies, tuxedo, calico."""
import numpy as np

import sculpt as S
from fur import fill
from sculpt import Ell, Tube, fbm, mix, mirror, noise, norm, sstep

C = np.array((0.0, 0.2510, -0.1900))     # the middle of the skull
HS = 1.15
F = [(0.034, 0.185, -0.088), (0.035, 0.128, -0.058), (0.033, 0.046, -0.070), (0.033, 0.019, -0.074)]
B = [(0.038, 0.198, 0.118), (0.045, 0.136, 0.084), (0.040, 0.090, 0.168), (0.040, 0.020, 0.150)]
T = [(0, 0.214, 0.150), (0, 0.206, 0.200), (0, 0.186, 0.250), (0, 0.158, 0.298), (0, 0.142, 0.335), (0, 0.135, 0.372)]
EYE = (0.0158, 0.0050, -0.0288)
EAR = (0.0205, 0.0225, 0.0040)


def hd(x, y, z):
	return (x * HS, C[1] + y * HS, C[2] + z * HS)


def over(a, b, t):
	return a + (b - a) * t


def cat():
	sh = [
		Tube([(0, 0.197, 0.118), (0, 0.190, 0.040), (0, 0.189, -0.050)], [0.0415, 0.0465, 0.0455], k=0.03, flat=(0.88, 1.06)),
		Ell((0, 0.186, -0.045), (0.0410, 0.0520, 0.0600), (4, 0, 0), S.BODY, 0.03),                         # ribs
		Ell((0, 0.200, 0.122), (0.0385, 0.0395, 0.0480), (-10, 0, 0), S.BODY, 0.03),                        # croup
		Ell((0, 0.228, -0.082), (0.0200, 0.0170, 0.0400), (0, 0, 0), S.BODY, 0.03),                         # shoulders' top
		Ell((0, 0.186, -0.100), (0.0300, 0.0420, 0.0330), (-10, 0, 0), S.BODY, 0.03),                       # breast
		Tube([(0, 0.204, -0.082), (0, 0.228, -0.130), (0, 0.246, -0.168)], [0.0400, 0.0335, 0.0290], k=0.026, flat=(0.94, 1.06)),
		Ell(tuple(C), (0.0335 * HS, 0.0305 * HS, 0.0375 * HS), (-8, 0, 0), S.HEAD, 0.014),
		Tube([hd(0, 0.0090, -0.0240), hd(0, 0.0015, -0.0345), hd(0, -0.0035, -0.0405)], [0.0125 * HS, 0.0086 * HS, 0.0054 * HS], k=0.010, part=S.HEAD),
		Ell(hd(0, -0.0195, -0.0300), (0.0092 * HS, 0.0066 * HS, 0.0092 * HS), (0, 0, 0), S.HEAD, 0.007),    # chin
		Ell(hd(0, -0.0050, -0.0450), (0.0056 * HS, 0.0040 * HS, 0.0034 * HS), (-18, 0, 0), S.HEAD, 0.0016, tag="nose"),
		Tube(T, [0.0150, 0.0130, 0.0125, 0.0122, 0.0112, 0.0060], part=S.TAIL, k=0.014, n=6, tag="tail"),
	]

	def side(x):
		m = lambda p: np.array([p[0] * x, p[1], p[2]])
		d = norm(np.array([0.36 * x, 1.0, 0.10]))
		up = np.array([0.40 * x, 0.0, -1.0])
		up = norm(up - d * up.dot(d))
		el, ew = 0.0400 * HS, 0.0175 * HS
		e0 = np.array(hd(EAR[0] * x, EAR[1], EAR[2]))
		e = lambda t: e0 + d * el * t
		fr = up * ew * 0.42
		E = np.array(hd(EYE[0] * x, EYE[1], EYE[2]))
		out = [
			Ell(hd(0.0190 * x, -0.0080, -0.0110), (0.0165 * HS, 0.0170 * HS, 0.0200 * HS), (0, 14 * x, 0), S.HEAD, 0.012),      # cheek
			Ell(hd(0.0082 * x, -0.0120, -0.0345), (0.0100 * HS, 0.0078 * HS, 0.0092 * HS), (0, 16 * x, 0), S.HEAD, 0.0045),      # whisker pad
			Ell(E + np.array((-0.0022 * x, 0.0088, 0.0030)) * HS, (0.0088 * HS, 0.0040 * HS, 0.0088 * HS), (24, 26 * x, 24 * x), S.HEAD, 0.008),  # brow
			Ell(E + np.array((0.0018 * x, -0.0002, -0.0052)) * HS, (0.0086 * HS, 0.0070 * HS, 0.0064 * HS), (0, -24 * x, 14 * x), S.HEAD, 0.0030, cut=True),
			Ell(E + np.array((0.0012 * x, -0.0088, 0.0004)) * HS, (0.0100 * HS, 0.0034 * HS, 0.0080 * HS), (-10, 14 * x, 12 * x), S.HEAD, 0.004),
			Tube([e(-0.10), e(0.20), e(0.60), e(1.0)], [ew * 1.02, ew * 0.98, ew * 0.60, ew * 0.10], part=S.HEAD, k=0.007, flat=(1.0, 0.36), up=up, n=5, tag="ear%d" % x),
			Tube([e(0.17) + fr * 1.10, e(0.32) + fr * 1.05, e(0.62) + fr * 0.75, e(0.90) + fr * 0.3], [ew * 0.50, ew * 0.70, ew * 0.40, ew * 0.05], part=S.HEAD, k=0.003, flat=(1.0, 0.44), up=up, n=5, cut=True, tag="inner"),
			# Foreleg.
			Ell((0.0285 * x, 0.182, -0.078), (0.0170, 0.0440, 0.0300), (18, 0, 0), S.BODY, 0.018),
			Tube([m(F[0]) * (0.92, 1, 1), m(F[1])], [0.0225, 0.0170], k=0.014),
			Tube([m(F[1]), m((0.034, 0.088, -0.064)), m(F[2])], [0.0168, 0.0138, 0.0112], k=0.009),
			Tube([m(F[2]), m(F[3])], [0.0112, 0.0114], k=0.006),
			# Thigh, shank, hock.
			Ell((0.0300 * x, 0.172, 0.108), (0.0190, 0.0480, 0.0400), (-24, 0, 0), S.BODY, 0.018),
			Tube([m(B[0]) * (0.88, 1, 1), m(B[1])], [0.0285, 0.0205], k=0.016),
			Tube([m(B[1]), m((0.0425, 0.112, 0.128)), m(B[2])], [0.0195, 0.0140, 0.0104], k=0.010),
			Tube([m(B[2]), m((0.040, 0.054, 0.158)), m(B[3])], [0.0108, 0.0098, 0.0108], k=0.006),
		]
		for a, z in ((F[3], -0.0905), (B[3], 0.1340)):
			q = np.array((a[0] * x, 0.0, z))
			out.append(Ell(q + (0, 0.0108, 0.004), (0.0132, 0.0104, 0.0200), (6, 0, 0), S.BODY, 0.006))
			for o in (-1.5, -0.5, 0.5, 1.5):
				fw = 0.0035 if abs(o) < 1 else 0.0
				out.append(Ell(q + (o * 0.0066, 0.0074, -0.0125 - fw), (0.0044, 0.0070, 0.0078), (0, 0, 0), S.BODY, 0.0020))
		return out
	sh += mirror(side)

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		ax, y, z, up = np.abs(p[:, 0]), p[:, 1], p[:, 2], n[:, 1]
		one = np.ones(len(p))
		hx, hy, hz = ax / HS, (y - C[1]) / HS, (z - C[2]) / HS
		ear = np.maximum(sstep(0.003, 0.0004, np.minimum(f.tag_d(p, "ear1"), f.tag_d(p, "ear-1"))) * sstep(0.022, 0.032, hy), 0)
		inn = sstep(0.0026, 0.0008, f.tag_d(p, "inner")) * ear
		head = sstep(0.038, 0.026, np.linalg.norm(np.stack([hx * 0.8, hy * 0.9, np.maximum(hz, 0) * 1.1], -1), axis=1)) * (1 - ear)
		tail = sstep(0.003, 0.0, f.tag_d(p, "tail")) * sstep(0.160, 0.176, z)
		legs = sstep(0.142, 0.110, y) * (1 - tail) * (1 - head)
		flow = np.stack([p[:, 0] * 3, -0.35 * one - 0.6 * sstep(0.19, 0.15, y), one], -1)
		flow = mix(flow, np.stack([p[:, 0] * 5, -0.8 * one, 0.8 * one], -1), sstep(-0.09, -0.13, z) * (1 - head))
		flow = mix(flow, np.stack([p[:, 0] * 14, 0.35 * one - 1.4 * sstep(0.010, 0.026, hx), one], -1), head)
		flow = mix(flow, np.tile((0.0, -0.5, 1.0), (len(p), 1)), tail)
		flow = mix(flow, np.tile((0.0, -1.0, 0.10), (len(p), 1)), legs)
		flow = mix(flow, np.stack([np.sign(p[:, 0]) * 0.35, one, 0.1 * one], -1), ear)
		flow = norm(flow + 0.4 * np.stack([noise(p, 45, 31) - 0.5, noise(p, 45, 32) - 0.5, noise(p, 45, 33) - 0.5], -1))
		fine = S.flow_hair(f, p, n, flow, 0.0115, 0.00090, 3)
		lock = S.flow_hair(f, p, n, flow, 0.018, 0.0027, 9)
		hair = np.clip(0.65 * fine + 0.35 * lock, 0, 1)
		light = (0.60 + 0.24 * sstep(0.12, 0.65, hair)) * (0.90 + 0.18 * fbm(p, 55, 8))
		wob = fbm(p, 60, 5) - 0.5
		trunk = (1 - head) * (1 - tail) * (1 - legs) * (1 - ear)
		# Mackerel stripes: down from the dark line of the back, leaning, broken here and there.
		lean = z + 0.018 * np.sin((y - 0.19) * 32) + 0.028 * (fbm(p, 24, 6) - 0.5) + 0.05 * (0.2 - y) * sstep(0.05, 0.12, z)
		wave = 0.5 + 0.5 * np.cos(lean * 2 * np.pi / 0.0275)
		gaps = sstep(0.30, 0.46, noise(p * (1, 0.75, 1), 48, 17))
		st = sstep(0.56, 0.80, wave + wob * 0.35) * (0.55 + 0.45 * gaps) * trunk * sstep(0.150, 0.172, y + wob * 0.03)
		spine = sstep(0.0095, 0.0045, ax + wob * 0.008) * sstep(0.4, 0.8, up) * sstep(-0.12, -0.09, z) * trunk
		st = np.maximum(st, spine * 0.9)
		bars = sstep(0.55, 0.80, 0.5 + 0.5 * np.cos((y + 0.010 * n[:, 2] + wob * 0.012) * 2 * np.pi / 0.0235))
		st = np.maximum(st, bars * legs * sstep(0.024, 0.040, y) * sstep(-0.7, 0.2, n[:, 0] * np.sign(p[:, 0])) * 0.9)
		along = z + (0.20 - y) * 0.55
		st = np.maximum(st, tail * np.maximum(sstep(0.50, 0.78, 0.5 + 0.5 * np.cos((along + wob * 0.006) * 2 * np.pi / 0.032)), sstep(0.372, 0.388, along)))
		neckb = sstep(-0.10, -0.125, z) * (1 - head) * (1 - legs)
		st = over(st, sstep(0.55, 0.8, 0.5 + 0.5 * np.cos((y * 0.8 - z * 0.75 + wob * 0.012) * 2 * np.pi / 0.026)) * 0.85, neckb * sstep(0.10, -0.25, up * 0.4 + n[:, 2] * 0.0 + 0.0 - 0.2))
		# The face: the M on the brow, lines over the skull, two on the cheek, one from the eye.
		m_ = sstep(0.0022, 0.0010, np.abs(np.abs(hx - 0.0085 - 0.10 * (hz + 0.02)) - 0.0042)) * sstep(0.013, 0.017, hy)
		m_ = np.maximum(m_, sstep(0.0018, 0.0006, hx) * sstep(0.020, 0.024, hy) * 0.7)
		ck = sstep(0.0024, 0.0010, np.abs(hy - 0.0030 - (hz + 0.018) * 0.30)) * sstep(-0.022, -0.016, hz) * sstep(0.018, 0.022, hx)
		ck = np.maximum(ck, sstep(0.0024, 0.0010, np.abs(hy + 0.0085 - (hz + 0.018) * 0.22)) * sstep(-0.018, -0.010, hz) * sstep(0.018, 0.022, hx) * 0.9)
		st = over(st, np.maximum(m_, ck), head)
		st = over(st, 0.45 + 0.3 * wob, ear * (1 - inn))
		# How soon a spot is white: chin and muzzle first, then paws and bib, belly, at last the lower flanks.
		wb = wob * 0.5
		under = sstep(0.1, -0.75, up)
		w = np.maximum(0.98 * sstep(1.45, 0.70, np.hypot(hx / 0.0185, (hy + 0.0125) / 0.0130) + wob * 0.5) * sstep(-0.018, -0.028, hz) * head, 0)
		w = np.maximum(w, 0.86 * sstep(-0.012, -0.018, hy) * sstep(0.004, -0.010, hz) * head)
		w = np.maximum(w, 0.34 * sstep(0.0085, 0.0040, hx + np.maximum(hy, 0) * 0.13) * sstep(-0.022, -0.028, hz) * head)                 # blaze
		w = np.maximum(w, (1 - head) * (1 - tail) * (0.86 * sstep(0.050, 0.012, y + wb * 0.030)))
		bib = sstep(0.034, 0.010, ax + wb * 0.022) * sstep(-0.085, -0.118, z) * sstep(0.10, -0.35, n[:, 2] * 0.8 + up * 0.5)
		w = np.maximum(w, 0.80 * bib * (1 - head) * (1 - tail))
		w = np.maximum(w, (1 - head) * (1 - tail) * under * sstep(0.135, 0.150, y) * 0.68)
		w = np.maximum(w, (1 - head) * (1 - tail) * 0.44 * sstep(0.195, 0.150, y + wob * 0.055))
		w = w * (1 - ear)
		rgb = np.stack([light, np.clip(st, 0, 1), np.clip(w, 0, 1)], -1)
		plain = np.zeros(len(p))
		# Bare skin and dark lines are painted as they are.
		def put(col, k):
			nonlocal rgb, plain
			rgb = mix(rgb, np.array(col), np.maximum(k, sstep(0.02, 0.10, k)))
			plain = np.maximum(plain, k)
		tuft = sstep(0.45, 0.70, S.flow_hair(f, p, n, flow, 0.014, 0.0016, 21)) * sstep(0.6, 0.1, (hy - 0.024) / 0.036)
		pink = mix(fill(p, (0.50, 0.31, 0.27)), (0.66, 0.60, 0.54), tuft * 0.8)
		k = inn
		rgb = np.where((k > 0.5)[:, None], pink, rgb)
		plain = np.where(k > 0.5, 1.0, plain)
		q = np.stack([hx, hy, hz], -1) - np.array(EYE)
		put((0.045, 0.035, 0.030), (np.linalg.norm(q / np.array((1.08, 0.94, 1.25)), axis=1) < 0.0083).astype(float))
		no = f.tag_d(p, "nose")
		# Masks beside bare skin take its own green and blue, or the texture's blur gives a bright seam.
		rim = np.maximum(ear * (1 - inn), (no < 0.0026) * (hz < -0.0400)) > 0.5
		rgb[rim, 1:] = (0.30, 0.27)
		nose = ((no < 0.0010) & (hz < -0.0425) & (hx < 0.0052 - np.maximum(-hy - 0.0045, 0) * 0.9)).astype(float)
		put((0.52, 0.29, 0.26), nose)
		nst = (np.linalg.norm(np.stack([hx - 0.0032, hy + 0.0062, (hz + 0.0470) * 0.4], -1) / np.array((0.0012, 0.0009, 0.0018)), axis=1) < 1).astype(float)
		put((0.10, 0.05, 0.05), nst)
		mline = -0.0135 - 0.0026 * np.sin(np.clip(hx / 0.0105, 0, 1.25) * np.pi)
		mouth = (((np.abs(hy - mline) < 0.00045) & (hx < 0.0125)) | ((hx < 0.0004) & (hy < -0.0085) & (hy > -0.0138))) & (hz < -0.0330)
		rgb[:, 0] *= 1 - 0.62 * mouth    # a line in the hair, whatever its colour
		dots = np.zeros(len(p))
		for dy, dz in ((-0.0095, -0.0400), (-0.0125, -0.0385), (-0.0105, -0.0360), (-0.0135, -0.0350)):
			dots = np.maximum(dots, sstep(0.0008, 0.0004, np.linalg.norm(np.stack([(hx - 0.0125) * 0.3, hy - dy, hz - dz], -1), axis=1)))
		rgb[:, 0] *= 1 - 0.45 * dots * (1 - plain)
		h = (0.45 * lock + 0.55 * fine) * 0.00095 * (1 - plain) - 0.0004 * mouth
		return rgb, 1 - plain, h

	def eye(c):
		v = c["u"]
		a = -v[:, 2]
		r = np.hypot(v[:, 0], v[:, 1])
		ang = np.arctan2(v[:, 1], v[:, 0])
		lum = 0.60 + 0.08 * np.sin(ang * 23 + np.sin(ang * 7) * 2) + 0.16 * sstep(0.55, 0.25, r) - 0.25 * sstep(0.2, 0.8, v[:, 1])
		lum = lum * sstep(0.88, 0.76, r) * (a > 0)
		lum = lum * sstep(0.40, 0.50, np.hypot(v[:, 0] * 1.18, v[:, 1] * 0.80))
		return np.stack([lum, lum * 0, lum * 0], -1)
	eyes = [{"c": hd(EYE[0] * x, EYE[1], EYE[2] + 0.0008), "r": (0.0077 * HS,) * 3, "turn": (4, -24 * x, 0), "part": S.HEAD, "segs": 16, "rings": 10} for x in (1, -1)]

	def patch(V):
		side = V * (1.0, 0.8, 0.8) + (0.013, 0.0, 0.0)
		return np.clip(0.5 + (fbm(side, 15, 41, 2) - 0.52) * 3.2, 0, 1)
	return {"id": "cat", "rig": "cat", "actions": ["Groom", "Idle", "Pet", "Sit", "Sleep", "Stretch", "Trot", "Walk"], "shapes": sh, "voxel": 0.0017, "tris": 6000, "tex": 1024, "reach": 0.035,
		"eyes": eyes, "skin": skin, "eye": eye, "joints": {}, "soft": 0.005, "masks": True, "patch": patch, "bind": [("ear1", "ear.L", 0.012), ("ear-1", "ear.R", 0.012)],
		"focus": lambda p: np.where((p[:, 2] < -0.165) & (p[:, 1] > 0.21), 2.2, 1.0)}


SPECS = {"cat": cat}
