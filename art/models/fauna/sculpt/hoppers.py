"""Rabbit (and its kin): one round-backed body, folded haunches, thin cupped ears."""
import numpy as np

import sculpt as S
from fur import coat, fill, near
from sculpt import Ell, Tube, fbm, mix, mirror, noise, norm, sstep


def rabbit(snow=False):
	H, F, B = S.HEAD, S.FRONT, S.HIND
	sh = [
		Ell((0, 0.106, 0.070), (0.062, 0.082, 0.086), (8, 0, 0), S.BODY, 0.02),
		Ell((0, 0.100, -0.012), (0.056, 0.070, 0.086), (-2, 0, 0), S.BODY, 0.045),
		Ell((0, 0.102, -0.078), (0.045, 0.055, 0.052), (0, 0, 0), S.BODY, 0.03),
		Tube([(0, 0.114, -0.088), (0, 0.142, -0.124)], [0.038, 0.030], part=H, k=0.022),
		Ell((0, 0.1545, -0.139), (0.0285, 0.0315, 0.038), (-14, 0, 0), H, 0.014),
		Tube([(0, 0.151, -0.150), (0, 0.1415, -0.1785)], [0.0245, 0.0165], part=H, k=0.012),
		Ell((0, 0.1345, -0.170), (0.0125, 0.0095, 0.0145), (-10, 0, 0), H, 0.008),
		Ell((0, 0.110, 0.152), (0.0185, 0.0215, 0.0195), (0, 0, 0), S.TAIL, 0.006),
	]

	def side(x):
		e0, e1, e2 = (0.0125 * x, 0.176, -0.126), (0.0195 * x, 0.212, -0.108), (0.0225 * x, 0.262, -0.094)
		return [
			Ell((0.0155 * x, 0.143, -0.150), (0.0145, 0.0165, 0.021), (0, 0, 0), H, 0.01),                  # cheek
			Ell((0.0088 * x, 0.1405, -0.1835), (0.0088, 0.0082, 0.0085), (0, 0, 0), H, 0.004),              # whisker pad
			Ell((0.0265 * x, 0.1595, -0.1525), (0.006, 0.0082, 0.0092), (0, 0, 0), H, 0.004, cut=True),     # eye socket
			Tube([e0, e1, (0.0222 * x, 0.243, -0.0975), e2], [0.0078, 0.0136, 0.0118, 0.0035], part=H, k=0.006, flat=(1.0, 0.42), up=(0.35 * x, 0, -1), n=4, tag="ear"),
			Tube([(0.0165 * x, 0.189, -0.1262), (0.0208 * x, 0.213, -0.1165), (0.0236 * x, 0.250, -0.1015)], [0.0052, 0.0098, 0.0045], part=H, k=0.0025, flat=(1.0, 0.42), up=(0.35 * x, 0, -1), n=4, cut=True, tag="inner"),
			Ell((0.041 * x, 0.082, 0.066), (0.0275, 0.060, 0.064), (-24, 0, 6 * x), B, 0.014),              # haunch
			Tube([(0.050 * x, 0.046, 0.030), (0.050 * x, 0.022, 0.082)], [0.0215, 0.0135], part=B, k=0.014),
			Tube([(0.050 * x, 0.0155, 0.098), (0.051 * x, 0.0115, 0.05), (0.052 * x, 0.0102, 0.004)], [0.0125, 0.0112, 0.0098], part=B, k=0.007, flat=(1.12, 0.95)),
			Tube([(0.027 * x, 0.086, -0.088), (0.0275 * x, 0.052, -0.083), (0.0265 * x, 0.02, -0.0985)], [0.0215, 0.0138, 0.0095], part=F, k=0.012),
			Ell((0.0265 * x, 0.0102, -0.106), (0.0098, 0.0098, 0.0155), (0, 0, 0), F, 0.006),
		]
	sh += mirror(side)

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
		up = n[:, 1]
		pt = np.min([np.where(True, d, d) for q, d in f.part_d(p).items() if q in (S.BODY,)], axis=0)
		legs = np.minimum(1, sstep(0.05, 0.028, y))
		ear = sstep(0.182, 0.194, y)
		head = sstep(-0.108, -0.125, z) * sstep(0.115, 0.125, y)
		# The coat lies back along the body and down its sides, back over the head, up the ears.
		flow = np.stack([p[:, 0] * 3, np.full(len(p), -0.45), np.full(len(p), 1.0)], -1)
		flow = mix(flow, np.stack([p[:, 0] * 8, np.full(len(p), 0.25), np.full(len(p), 1.0)], -1), head)
		flow = mix(flow, np.tile((0.0, 1.0, 0.25), (len(p), 1)), ear)
		flow = mix(flow, np.tile((0.0, -0.6, -0.8), (len(p), 1)), legs)
		flow = norm(flow + 0.35 * np.stack([noise(p, 45, 31) - 0.5, noise(p, 45, 32) - 0.5, noise(p, 45, 33) - 0.5], -1))
		tip = mix(fill(p, (0.52, 0.41, 0.29)), (0.41, 0.32, 0.23), sstep(0.3, 0.9, up) * 0.8)
		tip = mix(tip, (0.66, 0.46, 0.28), near(p, (0, 0.152, -0.098), 0.018, 0.045))                          # rusty nape
		tip = mix(tip, (0.62, 0.53, 0.42), sstep(0.045, 0.075, ax) * 0.4)
		und = tip * 0.44 + np.array((0.03, 0.03, 0.03))
		white = np.maximum(sstep(-0.35, -0.8, up) * sstep(0.105, 0.075, y), sstep(-0.1, -0.7, up) * head * 0.9)
		white = np.maximum(white, near(p, (0, 0.128, -0.172), 0.012, 0.022))
		tl = sstep(0.0035, 0.0, np.linalg.norm(p - (0, 0.110, 0.152), axis=1) - 0.0225) * sstep(0.136, 0.146, z)
		white = np.maximum(white, tl * sstep(0.75, 0.2, up))
		white = np.maximum(white, legs * sstep(0.1, -0.5, up))
		ring = near(p, (0.0275, 0.1595, -0.1525), 0.0105, 0.0165)
		tip = mix(tip, (0.88, 0.80, 0.68), ring * 0.45)
		und = mix(und, (0.62, 0.53, 0.43), ring * 0.45)
		tip, und = mix(tip, (0.93, 0.90, 0.85), white), mix(und, (0.72, 0.67, 0.60), white)
		tip = mix(tip, (0.66, 0.54, 0.40), legs * (1 - white) * 0.6)
		if snow:   # the winter coat: white over grey, a little of the summer's brown on the face
			grey = mix(fill(p, (0.74, 0.745, 0.75)), (0.62, 0.60, 0.57), head * sstep(-0.4, 0.6, up) * 0.55 * (1 - ear))
			tip, und = grey, grey * 0.80
		inn = sstep(0.0026, 0.0010, f.tag_d(p, "inner")) * ear
		tip, und = mix(tip, (0.80, 0.60, 0.52), inn), mix(und, (0.66, 0.44, 0.38), inn)
		rim = ear * (1 - inn) * sstep(0.235, 0.256, y)
		tip, und = mix(tip, (0.17, 0.13, 0.11), rim * 0.85), mix(und, (0.1, 0.08, 0.07), rim * 0.85)
		short = np.clip(head + legs, 0, 1)
		a, ha = coat(c, flow, 0.012, 0.0013, tip, und)
		b, hb = coat(c, flow, 0.007, 0.0011, tip, mix(und, tip, 0.4), 0.6)
		rgb, h = mix(a, b, short), ha * (1 - short) + hb * short
		rgb = rgb * (0.86 + 0.28 * fbm(p, 60, 8))[:, None]
		dark = near(p, (0.0275, 0.1595, -0.1525), 0.0083, 0.0102)
		rgb = mix(rgb, (0.09, 0.065, 0.05), dark * 0.9)
		nose = near(p, (0, 0.1468, -0.1935), 0.0042, 0.0062)
		rgb = mix(rgb, (0.42, 0.27, 0.24), nose)
		slit = sstep(0.0011, 0.0003, ax) * sstep(0.1445, 0.143, y) * sstep(0.134, 0.136, y) * sstep(-0.183, -0.186, z)
		nost = near(p, (0.0036, 0.1462, -0.1935), 0.0009, 0.0021)
		rgb = mix(rgb, (0.13, 0.08, 0.075), np.maximum(slit, nost))
		return rgb, np.full(len(p), 0.8) * (1 - white * 0.7), h * (1 - nose)

	def eye(c):
		a = -c["u"][:, 2]
		rgb = mix(fill(c["u"], (0.16, 0.085, 0.04)), (0.02, 0.014, 0.012), sstep(0.62, 0.78, a))
		return mix(rgb, (0.05, 0.035, 0.03), sstep(0.35, 0.1, a))
	eyes = [{"c": (0.0228 * x, 0.1595, -0.1525), "r": (0.0082,) * 3, "turn": (4, -78 * x, 0), "part": H, "segs": 14, "rings": 9} for x in (1, -1)]
	return {"id": "rabbit", "shapes": sh, "voxel": 0.00155, "tris": 3300, "tex": 512, "reach": 0.03, "eyes": eyes, "skin": skin, "eye": eye,
		"focus": lambda p: np.where((p[:, 2] < -0.118) & (p[:, 1] > 0.12), 1.5, 1.0),
		"joints": {H: ((0, 0.12, -0.098), 0.022, None), F: ((0, 0.082, -0.086), 0.014, None), B: ((0, 0.085, 0.08), 0.02, None), S.TAIL: ((0, 0.108, 0.137), 0.006, None)}}


def snow_hare():
	return {**rabbit(True), "id": "snow_hare", "zoom": 1.27}


def snow_hare_sit():
	"""Up on its haunches, looking out."""
	H, F, B = S.HEAD, S.FRONT, S.HIND
	sh = [
		Ell((0, 0.110, 0.040), (0.082, 0.098, 0.088), (0, 0, 0), S.BODY, 0.03),
		Tube([(0, 0.130, 0.030), (0, 0.230, -0.004), (0, 0.300, -0.022)], [0.080, 0.066, 0.046], part=S.BODY, k=0.05),
		Tube([(0, 0.300, -0.022), (0, 0.345, -0.036)], [0.044, 0.036], part=H, k=0.025),
		Ell((0, 0.368, -0.050), (0.036, 0.040, 0.048), (-10, 0, 0), H, 0.016),
		Tube([(0, 0.362, -0.066), (0, 0.352, -0.100)], [0.031, 0.021], part=H, k=0.014),
		Ell((0, 0.342, -0.090), (0.016, 0.012, 0.018), (-10, 0, 0), H, 0.01),
		Ell((0, 0.050, 0.128), (0.024, 0.026, 0.024), (0, 0, 0), S.TAIL, 0.008),
	]

	def side(x):
		return [
			Ell((0.0195 * x, 0.354, -0.064), (0.018, 0.021, 0.026), (0, 0, 0), H, 0.012),
			Ell((0.0335 * x, 0.376, -0.066), (0.0076, 0.0104, 0.0116), (0, 0, 0), H, 0.005, cut=True),
			Tube([(0.0155 * x, 0.398, -0.032), (0.0245 * x, 0.442, -0.020), (0.0285 * x, 0.485, -0.014), (0.0285 * x, 0.532, -0.012)], [0.0098, 0.0172, 0.0150, 0.0045], part=H, k=0.008, flat=(1.0, 0.42), up=(0.35 * x, 0, -1), n=4, tag="ear"),
			Tube([(0.0205 * x, 0.414, -0.0355), (0.0260 * x, 0.444, -0.0305), (0.0300 * x, 0.505, -0.0225)], [0.0066, 0.0124, 0.0055], part=H, k=0.003, flat=(1.0, 0.42), up=(0.35 * x, 0, -1), n=4, cut=True, tag="inner"),
			Ell((0.066 * x, 0.082, 0.030), (0.034, 0.072, 0.078), (-18, 0, 5 * x), B, 0.018),
			Tube([(0.070 * x, 0.020, 0.075), (0.070 * x, 0.0150, 0.0), (0.070 * x, 0.0130, -0.070)], [0.0170, 0.0150, 0.0125], part=B, k=0.012, flat=(1.12, 0.95)),
			Tube([(0.036 * x, 0.270, -0.040), (0.040 * x, 0.205, -0.070), (0.034 * x, 0.150, -0.082)], [0.0270, 0.0175, 0.0120], part=F, k=0.016),
			Ell((0.034 * x, 0.136, -0.086), (0.0125, 0.0190, 0.0125), (0, 0, 0), F, 0.008),
		]
	sh += mirror(side)
	at = (0.0290, 0.376, -0.066)

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		y = p[:, 1]
		ear = sstep(0.404, 0.420, y)
		head = sstep(0.325, 0.345, y)
		flow = np.stack([p[:, 0] * 3, np.full(len(p), -1.0), np.full(len(p), 0.25)], -1)
		flow = mix(flow, np.stack([p[:, 0] * 8, np.full(len(p), 0.2), np.full(len(p), 1.0)], -1), head)
		flow = norm(mix(flow, np.tile((0.0, 1.0, 0.25), (len(p), 1)), ear) + 0.35 * np.stack([noise(p, 36, 31) - 0.5, noise(p, 36, 32) - 0.5, noise(p, 36, 33) - 0.5], -1))
		tip = mix(fill(p, (0.74, 0.745, 0.75)), (0.62, 0.60, 0.57), head * sstep(-0.4, 0.6, n[:, 1]) * 0.55 * (1 - ear))
		und = tip * 0.80
		inn = sstep(0.0034, 0.0013, f.tag_d(p, "inner")) * ear
		tip, und = mix(tip, (0.80, 0.62, 0.55), inn), mix(und, (0.66, 0.46, 0.40), inn)
		rim = ear * (1 - inn) * sstep(0.488, 0.508, y)
		tip, und = mix(tip, (0.12, 0.10, 0.09), rim * 0.9), mix(und, (0.08, 0.07, 0.06), rim * 0.9)
		rgb, h = coat(c, flow, 0.012, 0.0016, tip, und)
		rgb = rgb * (0.88 + 0.24 * fbm(p, 45, 8))[:, None]
		rgb = mix(rgb, (0.09, 0.065, 0.05), near(p, at, 0.0105, 0.0130) * 0.9)
		nose = near(p, (0, 0.3585, -0.1210), 0.0052, 0.0080)
		rgb = mix(rgb, (0.36, 0.24, 0.22), nose)
		slit = sstep(0.0014, 0.0004, np.abs(p[:, 0])) * sstep(0.3560, 0.3540, y) * sstep(0.342, 0.345, y) * sstep(-0.106, -0.110, p[:, 2])
		return mix(rgb, (0.13, 0.08, 0.075), slit), np.zeros(len(p)), h * (1 - nose)
	eyes = [{"c": (at[0] * x, at[1], at[2]), "r": (0.0104,) * 3, "turn": (4, -78 * x, 0), "part": H, "segs": 14, "rings": 9} for x in (1, -1)]
	return {"id": "snow_hare_sit", "shapes": sh, "voxel": 0.0021, "tris": 3300, "tex": 512, "reach": 0.035, "eyes": eyes, "skin": skin, "eye": rabbit()["eye"],
		"focus": lambda p: np.where(p[:, 1] > 0.34, 1.5, 1.0),
		"joints": {H: ((0, 0.305, -0.022), 0.03, None), F: ((0, 0.270, -0.045), 0.016, None), B: ((0, 0.085, 0.05), 0.02, None), S.TAIL: ((0, 0.052, 0.112), 0.008, None)}}


def jerboa():
	"""Hind legs like stilts, a tail with a flag. (Its hind pair and tail swing as FRONT: they lead.)"""
	H, A, L = S.HEAD, S.HIND, S.FRONT
	sh = [
		Ell((0, 0.108, 0.018), (0.042, 0.043, 0.054), (-32, 0, 0), S.BODY, 0.02),
		Ell((0, 0.130, -0.022), (0.033, 0.035, 0.040), (-30, 0, 0), S.BODY, 0.025),
		Tube([(0, 0.142, -0.036), (0, 0.157, -0.056)], [0.031, 0.027], part=H, k=0.016),
		Ell((0, 0.162, -0.066), (0.0270, 0.0250, 0.0310), (-6, 0, 0), H, 0.012),
		Tube([(0, 0.158, -0.082), (0, 0.152, -0.110)], [0.0185, 0.0095], part=H, k=0.010),
		Tube([(0, 0.080, 0.062), (0, 0.050, 0.110), (0, 0.040, 0.180), (0, 0.062, 0.245), (0, 0.092, 0.285)], [0.0085, 0.0046, 0.0038, 0.0036, 0.0040], part=L, k=0.008, n=6, tag="tail"),
		Tube([(0, 0.088, 0.280), (0, 0.108, 0.301), (0, 0.130, 0.320)], [0.0050, 0.0115, 0.0030], part=L, k=0.004, flat=(1.0, 0.55), up=(1, 0, 0), tag="tail"),
	]

	def side(x):
		return [
			Ell((0.0235 * x, 0.1665, -0.0780), (0.0064, 0.0084, 0.0090), (0, 0, 0), H, 0.004, cut=True),
			Tube([(0.0140 * x, 0.182, -0.056), (0.0230 * x, 0.208, -0.046), (0.0270 * x, 0.232, -0.042), (0.0275 * x, 0.253, -0.043)], [0.0074, 0.0142, 0.0122, 0.0038], part=H, k=0.006, flat=(1.0, 0.36), up=(0.45 * x, 0, -1), n=4, tag="ear"),
			Tube([(0.0185 * x, 0.193, -0.0565), (0.0245 * x, 0.210, -0.0530), (0.0285 * x, 0.240, -0.0490)], [0.0048, 0.0106, 0.0046], part=H, k=0.0025, flat=(1.0, 0.36), up=(0.45 * x, 0, -1), n=4, cut=True, tag="inner"),
			Ell((0.0330 * x, 0.092, 0.030), (0.0200, 0.0340, 0.0360), (-20, 0, 5 * x), L, 0.012),
			Tube([(0.0370 * x, 0.078, 0.010), (0.0385 * x, 0.060, 0.040), (0.0390 * x, 0.038, 0.062)], [0.0165, 0.0095, 0.0062], part=L, k=0.010),
			Tube([(0.0390 * x, 0.038, 0.062), (0.0395 * x, 0.012, 0.030), (0.0395 * x, 0.0058, 0.0)], [0.0060, 0.0052, 0.0050], part=L, k=0.004),
			*[Tube([(0.0395 * x, 0.0060, 0.002), ((0.0395 + 0.0065 * o) * x, 0.0040, -0.026)], [0.0046, 0.0026], part=L, k=0.003) for o in (-1, 0, 1)],
			Tube([(0.0200 * x, 0.122, -0.046), (0.0235 * x, 0.104, -0.056), (0.0185 * x, 0.099, -0.074)], [0.0105, 0.0056, 0.0042], part=A, k=0.007),
			Ell((0.0175 * x, 0.0975, -0.0790), (0.0044, 0.0040, 0.0060), (0, 0, 0), A, 0.003),
		]
	sh += mirror(side)
	at = (0.0208, 0.1665, -0.0780)

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		y, z, up = p[:, 1], p[:, 2], n[:, 1]
		m = len(p)
		ear = sstep(0.186, 0.196, y)
		tail = sstep(0.0030, 0.0008, f.tag_d(p, "tail")) * sstep(0.070, 0.082, z)
		head = sstep(-0.050, -0.062, z) * sstep(0.128, 0.138, y)
		flow = np.stack([p[:, 0] * 3, np.full(m, -0.5), np.ones(m)], -1)
		flow = mix(flow, np.tile((0.0, 1.0, 0.25), (m, 1)), ear)
		flow = norm(flow + 0.35 * np.stack([noise(p, 60, 31) - 0.5, noise(p, 60, 32) - 0.5, noise(p, 60, 33) - 0.5], -1))
		tip = mix(fill(p, (0.60, 0.43, 0.26)), (0.50, 0.35, 0.20), sstep(0.2, 0.9, up))
		white = np.maximum(sstep(-0.05, -0.55, up) * sstep(0.150, 0.120, y), sstep(0.060, 0.045, y) * (1 - tail))
		white = np.maximum(white, sstep(-0.1, -0.6, up) * head)
		white = np.maximum(white, near(p, (0, 0.121, -0.078), 0.016, 0.026) * 0.9)
		white = np.maximum(white, near(p, (0.020, 0.178, -0.070), 0.0045, 0.0085) * 0.8)
		tip = mix(tip, (0.76, 0.72, 0.65), white)
		flag = sstep(0.268, 0.282, z)
		tip = mix(tip, (0.10, 0.08, 0.07), flag)
		tip = mix(tip, (0.80, 0.78, 0.74), sstep(0.302, 0.308, z))
		inn = sstep(0.0026, 0.0010, f.tag_d(p, "inner")) * ear
		tip = mix(tip, (0.70, 0.50, 0.42), inn)
		rgb, h = coat(c, flow, 0.009, 0.0011, tip, tip * 0.62, 0.8)
		rgb = mix(rgb, (0.10, 0.07, 0.05), near(p, at, 0.0088, 0.0110) * 0.9)
		nose = near(p, (0, 0.1545, -0.1185), 0.0030, 0.0052)
		return mix(rgb, (0.46, 0.27, 0.24), nose), np.full(m, 0.8) * (1 - white), h * (1 - nose)
	eyes = [{"c": (at[0] * x, at[1], at[2]), "r": (0.0088,) * 3, "turn": (6, -74 * x, 0), "part": H, "segs": 14, "rings": 9} for x in (1, -1)]
	return {"id": "jerboa", "shapes": sh, "voxel": 0.0013, "tris": 3100, "tex": 512, "reach": 0.025, "eyes": eyes, "skin": skin, "eye": rabbit()["eye"],
		"focus": lambda p: np.where((p[:, 2] < -0.05) & (p[:, 1] > 0.13), 1.5, 1.0),
		"joints": {H: ((0, 0.142, -0.045), 0.018, None), L: ((0, 0.082, 0.036), 0.012, None), A: ((0, 0.120, -0.050), 0.008, None)}}


SPECS = {"rabbit": rabbit, "snow_hare": snow_hare, "snow_hare_sit": snow_hare_sit, "jerboa": jerboa}
