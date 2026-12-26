"""Sand lizard, desert tortoise (walking, and drawn into its shell)."""
import numpy as np

import sculpt as S
from sculpt import Ell, Tube, fbm, mix, mirror, noise, rnd, sstep


# ------------------------------------------------------------------------------------- lizard
def lizard(marked=False):
	"""A spiny desert lizard: 15 cm of head and body, a tail half as long again. marked: Anvil's, in rust and slag."""
	sh = []
	# Low, broad and flat-bellied: chest, waist, hips, then a tail that starts thick.
	sh.append(Tube([(0, 0.043, -0.074), (0, 0.041, -0.045), (0, 0.037, 0.0), (0, 0.034, 0.045), (0, 0.032, 0.075)],
		[0.019, 0.0235, 0.027, 0.0225, 0.0165], flat=(1.22, 0.78), n=6, k=0.01))
	sh.append(Tube([(0, 0.032, 0.07), (0.004, 0.027, 0.12), (0.012, 0.0165, 0.18), (0.006, 0.0085, 0.245), (-0.014, 0.0045, 0.31), (-0.03, 0.0035, 0.36)],
		[0.0168, 0.0125, 0.0088, 0.0058, 0.0032, 0.0012], part=S.BODY, k=0.012, n=6))
	sh.append(Tube([(0, 0.044, -0.072), (0, 0.0475, -0.098)], [0.0175, 0.0165], part=S.HEAD, k=0.012, flat=(1.1, 0.9)))
	# Head: a blunt wedge, wide at the jaw, a brow over each eye.
	sh.append(Ell((0, 0.0495, -0.109), (0.0185, 0.0125, 0.02), (4, 0, 0), S.HEAD, 0.01))
	sh.append(Tube([(0, 0.049, -0.114), (0, 0.0465, -0.137), (0, 0.0455, -0.1475)], [0.0128, 0.0098, 0.0066], part=S.HEAD, k=0.01, flat=(1.12, 0.74)))
	sh.append(Tube([(0, 0.0425, -0.106), (0, 0.0415, -0.144)], [0.0125, 0.007], part=S.HEAD, k=0.006, flat=(1.15, 0.5)))
	sh += mirror(lambda x: [
		Ell((0.0145 * x, 0.0445, -0.1), (0.0085, 0.0095, 0.0125), (0, 0, 0), S.HEAD, 0.007),       # jowl
		Ell((0.0098 * x, 0.0572, -0.1195), (0.0048, 0.0032, 0.0095), (6, 8 * x, -12 * x), S.HEAD, 0.004),  # brow
		Ell((0.0168 * x, 0.0525, -0.1185), (0.0042, 0.0042, 0.005), (0, 0, 0), S.HEAD, 0.003, cut=True),   # eye socket
		Ell((0.0205 * x, 0.0462, -0.0925), (0.0028, 0.0036, 0.0024), (0, 0, 0), S.HEAD, 0.002, cut=True),  # ear
	])

	def legs(x):
		a = S.SPRAWL + (0 if x < 0 else 1)
		fore = a if x < 0 else a + 2      # diagonal pairs step together: FL with BR, FR with BL
		hind = a + 2 if x < 0 else a
		out = [
			Tube([(0.018 * x, 0.041, -0.056), (0.046 * x, 0.037, -0.047)], [0.0098, 0.0072], part=fore, k=0.008),
			Tube([(0.046 * x, 0.037, -0.047), (0.061 * x, 0.0085, -0.062)], [0.0072, 0.0044], part=fore, k=0.005),
			Tube([(0.019 * x, 0.034, 0.064), (0.049 * x, 0.037, 0.04)], [0.0118, 0.0092], part=hind, k=0.009),
			Tube([(0.049 * x, 0.037, 0.04), (0.064 * x, 0.0095, 0.069)], [0.0092, 0.005], part=hind, k=0.005),
		]
		for ang, l in ((-62, 0.013), (-32, 0.019), (-6, 0.021), (20, 0.0185), (52, 0.0125)):
			t = np.radians(ang)
			o = np.array([0.063 * x, 0.0062, -0.066])
			d = np.array([np.sin(t) * x * 0.9 + 0.35 * x, 0, -np.cos(t)])
			d /= np.linalg.norm(d)
			out.append(Tube([o, o + d * l * 0.55 + (0, 0.0012, 0), o + d * l + (0, -0.0036, 0)], [0.0031, 0.0023, 0.0011], part=fore, k=0.003, n=3))
		for ang, l in ((-50, 0.013), (-22, 0.02), (4, 0.027), (24, 0.031), (62, 0.018)):
			t = np.radians(ang)
			o = np.array([0.066 * x, 0.0066, 0.063])
			d = np.array([np.sin(t) * x * 0.9 + 0.4 * x, 0, -np.cos(t)])
			d /= np.linalg.norm(d)
			out.append(Tube([o, o + d * l * 0.55 + (0, 0.0015, 0), o + d * l + (0, -0.004, 0)], [0.0035, 0.0025, 0.0011], part=hind, k=0.003, n=3))
		return out
	sh += mirror(legs)

	def skin(c):
		p, n = c["p"], c["n"]
		x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
		up = n[:, 1]
		# Scales: large keeled ones along the back and tail, grains on the flanks, plates on the head.
		def grow(q):
			s = np.full(len(q), 0.0029)
			s = np.where(q[:, 2] < -0.096, 0.0036, s)
			s = np.where(q[:, 2] > 0.09, 0.0027, s)
			s = np.where((np.abs(q[:, 0]) > 0.036) & (q[:, 1] < 0.03), 0.0021, s)
			s = np.where(q[:, 1] < 0.0095, 0.0018, s)
			return s
		sd, ss = S.seeds_on(c["hv"], c["hf"], grow, 5)
		i, edge, _ = S.cells(p * (1, 1, 0.8), sd * (1, 1, 0.8), ss)
		dome = sstep(0.0, 0.55, edge)
		off = p - sd[i]
		keel = sstep(0.0008, 0.0, np.abs(off[:, 0])) * sstep(0.2, 0.7, up) * sstep(-0.095, -0.08, z)
		h = ss[i] * (0.26 * dome + 0.12 * keel) + ss[i] * 0.12 * sstep(0, 1, off[:, 2] / ss[i] + 0.5) * dome
		each = rnd(i, 3)
		sand, rust, dark, pale = (0.60, 0.49, 0.36), (0.53, 0.38, 0.26), (0.21, 0.155, 0.115), (0.86, 0.79, 0.66)
		if marked:
			sand, rust, dark, pale = (0.34, 0.275, 0.225), (0.30, 0.215, 0.165), (0.060, 0.052, 0.052), (0.62, 0.54, 0.43)
		s = sd[i]  # the pattern takes whole scales, as on a real one
		sx, sz = np.abs(s[:, 0]), s[:, 2]
		rgb = mix(np.tile(sand, (len(p), 1)), rust, sstep(0.45, 0.75, fbm(s, 45, 2)) * 0.7)
		# Two rows of dark saddles with a pale rear edge down the back, bars on the tail and legs.
		ph = sz * 52.0 + np.sign(s[:, 0]) * 0.5
		sad = sstep(0.15, 0.6, np.sin(ph * 2)) * sstep(0.025, 0.017, sx) * sstep(0.0025, 0.0055, sx) * sstep(-0.09, -0.075, sz) * sstep(0.1, 0.085, sz)
		edgep = sstep(0.35, 0.8, np.sin(ph * 2 - 1.75)) * sstep(0.026, 0.017, sx) * sstep(0.003, 0.006, sx) * sstep(-0.09, -0.075, sz) * sstep(0.1, 0.085, sz)
		tail = sstep(0.1, 0.12, sz) * sstep(0.2, 0.7, np.sin(sz * 150.0 + noise(s, 60, 4)))
		legb = sstep(0.034, 0.042, sx) * sstep(0.0, 0.7, np.sin(sx * 380.0 + sz * 150)) * 0.75
		side = sstep(0.0, 0.5, fbm(s, 70, 8) - 0.45) * sstep(0.02, 0.028, sx) * sstep(0.034, 0.03, sx)
		if marked:   # slag-black saddles right across, each with a rusty rear edge; pale flecks along the side
			ph = sz * 40.0 - sx * 22.0
			band = np.sin(ph * 2 + 1.1 * (noise(s, 90, 7) - 0.5))
			on = sstep(0.030, 0.021, sx) * sstep(-0.09, -0.075, sz) * sstep(0.1, 0.085, sz)
			sad = sstep(0.05, 0.4, band) * on
			edgep = sstep(0.45, 0.85, np.sin(ph * 2 - 1.3)) * on
			rgb = mix(rgb, (0.48, 0.21, 0.085), sstep(0.18, 0.33, sz))
			fleck = (rnd(i, 9) > 0.72) * sstep(0.024, 0.028, sx) * sstep(0.037, 0.033, sx) * sstep(0.08, 0.06, np.abs(sz))
		rgb = mix(rgb, (0.50, 0.215, 0.085) if marked else pale, edgep * (0.95 if marked else 0.7))
		rgb = mix(rgb, dark, np.clip(sad + tail * 0.75 + legb * 0.8 + side * 0.9, 0, 1) * 0.88)
		if marked:
			rgb = mix(rgb, pale, fleck * 0.9)
		# Dark collar, pale stripe from the eye.
		col = sstep(0.006, 0.002, np.abs(sz + 0.084)) * sstep(0.006, 0.012, sx)
		rgb = mix(rgb, dark, col * 0.9)
		eye = sstep(0.0035, 0.001, np.abs(s[:, 1] - 0.0525 + (sz + 0.118) * 0.1)) * sstep(-0.115, -0.11, sz) * sstep(-0.088, -0.094, sz) * sstep(0.01, 0.013, sx)
		rgb = mix(rgb, dark, eye * 0.75)
		belly = sstep(-0.05, -0.6, up) * sstep(0.044, 0.036, x)
		rgb = mix(rgb, pale, np.maximum(belly, sstep(-0.1, -0.5, up) * 0.6))
		lip = sstep(0.0011, 0.0003, np.abs(y - 0.0448 + 0.00012 / 0.02 * 0)) * sstep(-0.1, -0.108, z) * sstep(0.3, 0.0, np.abs(up))
		rgb = rgb * (1 - 0.6 * lip)[:, None]
		h = h - 0.0009 * lip
		rgb = rgb * (0.80 + 0.30 * each)[:, None] * (0.66 + 0.34 * sstep(0.0, 0.35, edge))[:, None]
		nostril = sstep(0.0017, 0.0008, np.linalg.norm(np.stack([x - 0.0044, y - 0.0488, z + 0.1508], -1), axis=-1))
		rgb = mix(rgb, (0.06, 0.05, 0.045), np.maximum(nostril, sstep(0.0042, 0.003, np.linalg.norm(np.stack([x - 0.02, y - 0.0462, z + 0.0925], -1), axis=-1)) * 0.8))
		return rgb, np.full(len(p), 0.55), h

	def eye(c):
		a = -c["u"][:, 2]
		rgb = np.tile((0.62, 0.42, 0.16), (len(a), 1))
		rgb = mix(rgb, (0.34, 0.2, 0.07), noise(c["u"], 9, 2) * 0.6)
		rgb = mix(rgb, (0.02, 0.015, 0.01), sstep(0.8, 0.86, a))
		return mix(rgb, (0.03, 0.02, 0.02), sstep(0.35, 0.05, a))
	eyes = [{"c": (0.0137 * x, 0.0525, -0.1185), "r": (0.0045,) * 3, "turn": (8, -72 * x, 0), "part": S.HEAD, "segs": 12, "rings": 8} for x in (1, -1)]
	jl = lambda x, z: ((0.019 * x, 0.04, z), 0.02, None)
	return {"id": "lizard_marked" if marked else "lizard", "shapes": sh, "voxel": 0.00095, "tris": 2600, "tex": 512, "reach": 0.02, "eyes": eyes, "skin": skin, "eye": eye,
		"focus": lambda p: np.where(p[:, 2] < -0.095, 1.5, np.where(p[:, 2] > 0.14, 0.8, 1.0)),
		"joints": {S.HEAD: ((0, 0.044, -0.08), 0.02, None), 15: jl(-1, -0.056), 16: jl(1, 0.06), 17: jl(-1, 0.06), 18: jl(1, -0.056)}}


# ----------------------------------------------------------------------------------- tortoise
SHELL = np.array([0.0, 0.086, 0.004])  # middle of the shell, for the scutes' directions
HORN, SKIN = (0.47, 0.34, 0.20), (0.47, 0.38, 0.28)


def shell(high=1.0):
	"""A high dome, a little flared at the rim, over a flat plastron."""
	return [
		Ell((0, 0.083, 0.004), (0.096, 0.074 * high, 0.127), (0, 0, 0), S.BODY, 0.001),
		Ell((0, 0.098, -0.028), (0.078, 0.057 * high, 0.082), (6, 0, 0), S.BODY, 0.03),
		Ell((0, 0.098, 0.04), (0.08, 0.056 * high, 0.078), (-8, 0, 0), S.BODY, 0.03),
		Ell((0, 0.064, 0.006), (0.108, 0.0165, 0.138), (0, 0, 0), S.BODY, 0.018),
		Ell((0, 0.047, 0.004), (0.082, 0.014, 0.113), (0, 0, 0), S.BODY, 0.012),
		Ell((0, 0.054, -0.128), (0.034, 0.022, 0.028), (0, 0, 0), S.BODY, 0.01, cut=True),
	]


def scutes():
	"""Where each horny plate has its middle: 5 along the spine, 4 a side, 11 a side round the rim."""
	mid = [(0, 0.150, -0.086), (0, 0.172, -0.043), (0, 0.176, 0.006), (0, 0.17, 0.054), (0, 0.14, 0.098)]
	side = [(0.062, 0.128, -0.068), (0.078, 0.134, -0.022), (0.079, 0.133, 0.029), (0.063, 0.124, 0.076)]
	rim = []
	for k in range(11):
		a = np.radians(9 + k * 16.4)
		rim.append((0.116 * np.sin(a), 0.066, 0.004 - 0.146 * np.cos(a)))
	out = [(p, 1.0) for p in mid]
	for x in (1, -1):
		out += [((p[0] * x, p[1], p[2]), 1.06) for p in side]
		out += [((p[0] * x, p[1], p[2]), 0.56) for p in rim]
	return np.array([o[0] for o in out]), np.array([o[1] for o in out])


def shell_skin(c, p, n):
	"""Plates with growth rings, raised in the middle, worn pale on top and dark along the seams."""
	sd, ss = scutes()
	d = np.linalg.norm(p[:, None] - sd[None], axis=2) / ss[None]
	o = np.argsort(d, axis=1)
	i = o[:, 0]
	d1, d2 = np.take_along_axis(d, o[:, :1], 1)[:, 0], np.take_along_axis(d, o[:, 1:2], 1)[:, 0]
	e = (d2 - d1)                       # 0 at the seam, up to about 0.045 in the middle
	wob = 0.0016 * (fbm(p, 90, 4) - 0.5)
	t = np.clip((e + wob) / 0.042, 0, 1)
	ring = 0.5 + 0.5 * np.cos((t + 0.07 * (fbm(p, 55, 12) - 0.5)) * 2 * np.pi * 8.0)
	fade = sstep(1.0, 0.62, t)
	h = 0.0052 * sstep(0.0, 0.5, t) + 0.00055 * ring * fade * sstep(0.02, 0.1, t) - 0.0022 * sstep(0.0011, 0.0002, e)
	h = h + 0.0003 * fbm(p, 400, 6)
	horn = mix(np.tile(HORN, (len(p), 1)), (0.62, 0.48, 0.30), sstep(0.45, 1.0, t) * 0.8)
	horn = mix(horn, (0.36, 0.25, 0.14), (1 - ring) * fade * 0.24)
	horn = mix(horn, (0.23, 0.16, 0.10), sstep(0.38, 0.08, t) * 0.72 * (0.6 + 0.4 * noise(p, 60, 3)))
	horn = mix(horn, (0.12, 0.09, 0.065), sstep(0.0016, 0.0004, e))
	horn = mix(horn, (0.55, 0.46, 0.33), sstep(0.6, 0.85, fbm(p, 34, 9)) * 0.35)
	horn = horn * (0.84 + 0.3 * rnd(i, 2))[:, None] * (0.9 + 0.2 * fbm(p, 220, 5))[:, None]
	under = sstep(0.052, 0.046, p[:, 1]) * sstep(-0.1, -0.6, n[:, 1])
	horn = mix(horn, (0.66, 0.55, 0.37), under * 0.8)
	return horn, h


def leather(c, p, n, grow, seed=7):
	"""Tortoise skin: horny scales on the forelegs' fronts, fine grain elsewhere."""
	sd, ss = S.seeds_on(c["hv"], c["hf"], grow, seed)
	i, edge, _ = S.cells(p, sd, ss)
	dome = sstep(0.0, 0.5, edge)
	h = ss[i] * 0.3 * dome
	rgb = mix(np.tile(SKIN, (len(p), 1)), (0.60, 0.48, 0.33), rnd(i, 4) * 0.7)
	big = sstep(0.0036, 0.006, ss[i])
	rgb = mix(rgb, (0.52, 0.38, 0.23), big * 0.6)
	rgb = rgb * (0.82 + 0.28 * rnd(i, 1))[:, None] * (0.6 + 0.4 * sstep(0, 0.32, edge))[:, None]
	return rgb, h


def tortoise(tuck=False):
	sh = shell()
	head = S.HEAD
	if not tuck:
		sh.append(Tube([(0, 0.058, -0.09), (0, 0.071, -0.135), (0, 0.085, -0.163)], [0.021, 0.0165, 0.0155], part=head, k=0.006))
		sh.append(Ell((0, 0.0905, -0.176), (0.0205, 0.0178, 0.0245), (8, 0, 0), head, 0.012))
		sh.append(Ell((0, 0.0865, -0.1945), (0.0135, 0.0122, 0.0145), (4, 0, 0), head, 0.01))
		sh.append(Ell((0, 0.0785, -0.186), (0.0148, 0.0068, 0.018), (4, 0, 0), head, 0.006))
		sh += mirror(lambda x: [Ell((0.0155 * x, 0.099, -0.182), (0.006, 0.0045, 0.0095), (0, 14 * x, -20 * x), head, 0.005),
			Ell((0.0212 * x, 0.0925, -0.1835), (0.0055, 0.0056, 0.0062), (0, 0, 0), head, 0.003, cut=True)])

		def legs(x):
			f, b = (S.FR, S.BR) if x > 0 else (S.FL, S.BL)
			out = [
				# Forelegs: flat paddles, elbows out, the front face armoured.
				Tube([(0.055 * x, 0.06, -0.082), (0.083 * x, 0.05, -0.108)], [0.025, 0.0235], part=f, k=0.007),
				Tube([(0.083 * x, 0.05, -0.108), (0.081 * x, 0.024, -0.121), (0.079 * x, 0.0115, -0.127)], [0.0235, 0.0195, 0.0178], part=f, k=0.01, flat=(1.12, 0.88)),
				# Hind legs: an elephant's, round and straight.
				Tube([(0.055 * x, 0.058, 0.085), (0.075 * x, 0.046, 0.103)], [0.027, 0.0255], part=b, k=0.007),
				Tube([(0.075 * x, 0.046, 0.103), (0.076 * x, 0.0125, 0.107)], [0.0255, 0.0195], part=b, k=0.01),
			]
			for k in range(4):
				o = (k - 1.5) * 0.0098
				out.append(Tube([(0.079 * x + o * 1.05, 0.0095, -0.1385), (0.0795 * x + o * 1.2, 0.0035, -0.1525)], [0.0054, 0.0018], part=f, k=0.002, tag="claw"))
				if k < 3:
					o = (k - 1.0) * 0.0112
					out.append(Tube([(0.076 * x + o, 0.0085, 0.0935), (0.076 * x + o * 1.15, 0.0035, 0.081)], [0.0056, 0.002], part=b, k=0.002, tag="claw"))
			return out
		sh += mirror(legs)
		sh.append(Tube([(0, 0.05, 0.12), (0.003, 0.04, 0.148), (0.006, 0.034, 0.158)], [0.0105, 0.0055, 0.002], part=S.TAIL, k=0.004))
	else:
		# Drawn in: the forearms shut the front like a door, the soles show behind.
		sh += mirror(lambda x: [
			Ell((0.036 * x, 0.056, -0.102), (0.034, 0.0185, 0.018), (0, -24 * x, 8 * x), S.BODY, 0.003, tag="limb"),
			Ell((0.06 * x, 0.05, 0.102), (0.0205, 0.019, 0.022), (0, 20 * x, 0), S.BODY, 0.003, tag="limb")])
		sh.append(Ell((0, 0.066, -0.098), (0.0165, 0.013, 0.018), (0, 0, 0), S.BODY, 0.003, tag="limb"))
	only = S.Field([s for s in sh[:6]])
	rest = S.Field([s for s in sh[6:] if not s.cut])

	def skin(c):
		p, n = c["p"], c["n"]
		a, ha = shell_skin(c, p, n)

		def grow(q):
			s = np.full(len(q), 0.0034)
			s = np.where((q[:, 2] < -0.098) & (np.abs(q[:, 0]) > 0.055), 0.0082, s)
			s = np.where((q[:, 2] > 0.1) & (np.abs(q[:, 0]) > 0.055), 0.0052, s)
			s = np.where((q[:, 2] < -0.16) & (np.abs(q[:, 0]) < 0.035), 0.0042, s)
			return np.where((q[:, 2] < -0.2) & (np.abs(q[:, 0]) < 0.035), 0.01, s)
		b, hb = leather(c, p, n, (lambda q: np.full(len(q), 0.0072)) if tuck else grow)
		w = sstep(-0.0015, 0.0015, only.d(p) - rest.d(p))
		rgb, h = mix(a, b, w), ha * (1 - w) + hb * w
		if not tuck:
			cl = sstep(0.0022, 0.0008, c["field"].tag_d(p, "claw")) * sstep(0.012, 0.0095, p[:, 1])
			rgb = mix(rgb, (0.24, 0.19, 0.14), cl)
			h = h * (1 - cl)
			m = sstep(0.0012, 0.0004, np.abs(p[:, 1] - 0.0828 - 0.16 * np.maximum(-0.196 - p[:, 2], 0) + 3.0 * np.square(p[:, 0]))) * sstep(-0.172, -0.177, p[:, 2]) * w
			rgb = mix(rgb, (0.1, 0.075, 0.06), m * 0.85)
			h = h - 0.001 * m
			nose = sstep(0.0017, 0.0009, np.linalg.norm(np.stack([np.abs(p[:, 0]) - 0.0035, p[:, 1] - 0.0905, p[:, 2] + 0.2085], -1), axis=1))
			rgb = mix(rgb, (0.05, 0.04, 0.035), nose)
		return rgb, np.full(len(p), 0.5), h

	def eye(c):
		a = -c["u"][:, 2]
		rgb = mix(np.tile((0.20, 0.13, 0.07), (len(a), 1)), (0.03, 0.02, 0.015), sstep(0.72, 0.8, a))
		return mix(rgb, (0.12, 0.09, 0.07), sstep(0.3, 0.1, a))
	z = lambda x, y, zz: (x, y, zz)
	joints = {} if tuck else {S.HEAD: (z(0, 0.06, -0.105), 0.016, None), S.TAIL: (z(0, 0.05, 0.122), 0.01, None),
		S.FL: (z(-0.06, 0.062, -0.088), 0.012, None), S.FR: (z(0.06, 0.062, -0.088), 0.012, None),
		S.BL: (z(-0.06, 0.06, 0.09), 0.012, None), S.BR: (z(0.06, 0.06, 0.09), 0.012, None)}
	eyes = [] if tuck else [{"c": (0.0165 * x, 0.0928, -0.1838), "r": (0.0049,) * 3, "turn": (4, -62 * x, 0), "part": S.HEAD, "segs": 12, "rings": 8} for x in (1, -1)]
	return {"id": "tortoise_tuck" if tuck else "tortoise", "shapes": sh, "voxel": 0.0014, "tris": 1700 if tuck else 3000, "tex": 512, "reach": 0.035,
		"eyes": eyes, "skin": skin, "eye": eye, "joints": joints,
		"focus": lambda p: np.where((p[:, 2] < -0.15) & (np.abs(p[:, 0]) < 0.035), 1.5, np.where(p[:, 1] < 0.046, 0.6, 1.0))}


SPECS = {"lizard": lizard, "lizard_marked": lambda: lizard(True), "tortoise": tortoise, "tortoise_tuck": lambda: tortoise(True)}
