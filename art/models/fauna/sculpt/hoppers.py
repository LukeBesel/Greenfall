"""Rabbit (and its kin): one round-backed body, folded haunches, thin cupped ears."""
import numpy as np

import sculpt as S
from fur import coat, fill, near
from sculpt import Ell, Tube, fbm, mix, mirror, noise, norm, sstep


def rabbit():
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


SPECS = {"rabbit": rabbit}
