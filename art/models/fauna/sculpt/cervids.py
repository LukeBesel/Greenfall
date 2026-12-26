"""Roe deer and roebuck, gazelle, reindeer and Anvil's slag goat with its kid, each sculpted on the skeleton of its own older model (its
joints and gaits). Antlers and horns are part of the skin and go with the head."""
import numpy as np

import sculpt as S
from fur import coat, fill
from sculpt import Ell, Tube, fbm, mix, mirror, noise, norm, sstep

# hips, chest, neck, head; front: upperarm, elbow, knee, fetlock, toe; hind: hip, stifle, hock, fetlock, toe.
DEER = dict(hips=(0.665, 0.31), chest=(0.645, -0.2), neck=(0.66, -0.34), head=(0.885, -0.475), ear=(0.03, 0.955, -0.51),
	F=[(0.085, 0.56, -0.33), (0.082, 0.445, -0.262), (0.076, 0.245, -0.29), (0.076, 0.062, -0.287), (0.076, 0.004, -0.318)],
	B=[(0.08, 0.63, 0.3), (0.088, 0.465, 0.215), (0.078, 0.305, 0.372), (0.078, 0.066, 0.348), (0.078, 0.004, 0.316)],
	T=[(0.672, 0.425), (0.655, 0.462), (0.622, 0.476)], tr=(0.016, 0.017, 0.006))
GOAT = dict(hips=(0.585, 0.28), chest=(0.58, -0.17), neck=(0.595, -0.27), head=(0.74, -0.40), ear=(0.036, 0.800, -0.412),
	F=[(0.09, 0.5, -0.27), (0.092, 0.39, -0.205), (0.088, 0.205, -0.232), (0.088, 0.056, -0.228), (0.088, 0.004, -0.256)],
	B=[(0.085, 0.545, 0.27), (0.095, 0.4, 0.19), (0.086, 0.262, 0.335), (0.086, 0.06, 0.314), (0.086, 0.004, 0.285)],
	T=[(0.605, 0.385), (0.635, 0.418), (0.668, 0.428)])
KIND = {
	"anvil_goat": dict(GOAT, tr=(0.024, 0.026, 0.010), s=0.96, hs=1.10, lg=1.42, u=0.014, tuck=-0.012, ear_l=0.112, ear_w=0.025, mz=1.0, tris=7600, voxel=0.0036),
	"anvil_goat_kid": dict(GOAT, tr=(0.018, 0.019, 0.008), s=0.84, hs=1.10, lg=1.50, u=0.002, tuck=0.004, ear_l=0.128, ear_w=0.029, mz=0.80, tris=5200, voxel=0.0036),
	"deer": dict(DEER, s=1.0, hs=1.0, lg=1.0, u=0.0, tuck=0.0, ear_l=0.128, ear_w=0.034, mz=1.0, tris=7200, voxel=0.0036),
	"stag": dict(DEER, s=1.0, hs=1.03, lg=1.05, u=0.004, tuck=0.0, ear_l=0.122, ear_w=0.033, mz=1.0, tris=8200, voxel=0.0034),
	"gazelle": dict(hips=(0.578, 0.245), chest=(0.564, -0.16), neck=(0.578, -0.27), head=(0.785, -0.385), ear=(0.03, 0.85, -0.41),
		F=[(0.064, 0.5, -0.262), (0.062, 0.4, -0.208), (0.055, 0.224, -0.232), (0.055, 0.056, -0.229), (0.055, 0.004, -0.255)],
		B=[(0.062, 0.545, 0.238), (0.068, 0.412, 0.165), (0.057, 0.276, 0.298), (0.057, 0.06, 0.276), (0.057, 0.004, 0.25)],
		T=[(0.592, 0.335), (0.55, 0.374), (0.5, 0.388), (0.455, 0.39)], tr=(0.012, 0.009, 0.010, 0.004),
		s=0.80, hs=0.86, lg=0.80, u=0.0, tuck=0.022, ear_l=0.112, ear_w=0.024, mz=0.94, tris=8000, voxel=0.0030),
	"reindeer": dict(hips=(0.74, 0.345), chest=(0.715, -0.24), neck=(0.725, -0.44), head=(0.875, -0.68), ear=(0.03, 0.945, -0.715),
		F=[(0.112, 0.61, -0.4), (0.108, 0.48, -0.325), (0.1, 0.27, -0.355), (0.1, 0.072, -0.352), (0.1, 0.006, -0.392)],
		B=[(0.108, 0.67, 0.335), (0.118, 0.5, 0.235), (0.104, 0.325, 0.41), (0.104, 0.076, 0.382), (0.104, 0.006, 0.345)],
		T=[(0.735, 0.465), (0.695, 0.52), (0.645, 0.538)], tr=(0.022, 0.028, 0.010),
		s=1.24, hs=1.20, lg=1.55, u=0.012, tuck=-0.01, ear_l=0.098, ear_w=0.034, mz=1.06, tris=8600, voxel=0.0044),
}


def cervid(sid):
	K = KIND[sid]
	s, hs, lg, u, mz = K["s"], K["hs"], K["lg"], K["u"], K["mz"]
	(hy, hz), (cy, cz), (ny, nz), (HY, HZ) = K["hips"], K["chest"], K["neck"], K["head"]
	F, B = K["F"], K["B"]
	rein = sid == "reindeer"
	goat, kid = sid.startswith("anvil_goat"), sid == "anvil_goat_kid"
	shag = rein or (goat and not kid)     # a winter coat hangs off it
	ear_d = (0.95, 0.62, 0.42) if rein else (1.0, 0.10, 0.22) if goat else (0.52, 1.0, 0.42)
	hd = lambda x, y, z: (x * hs, HY + y * hs, HZ + z * hs)
	mid = (hz + cz) * 0.5
	tk = K["tuck"]
	hx0 = 0.0
	sh = [
		Tube([(0, hy - 0.020 * s, hz - 0.03), (0, hy - 0.028 * s + tk, mid + 0.06), (0, cy - 0.030 * s, mid - 0.09), (0, cy - 0.042 * s, cz - 0.02)],
			[0.092 * s + u, 0.102 * s + u, 0.114 * s + u, 0.112 * s + u], k=0.05, flat=(0.84, 1.10)),
		Ell((0, cy - 0.045 * s, cz + 0.03), (0.092 * s + u, 0.142 * s + u, 0.150 * s), (4, 0, 0), S.BODY, 0.05),          # ribs
		Ell((0, hy - 0.004 * s, hz + 0.030 * s), (0.080 * s + u, 0.082 * s + u, 0.118 * s), (-10, 0, 0), S.BODY, 0.05),   # croup
		Ell((0, cy + 0.066 * s, cz - 0.045), (0.034 * s + u, 0.040 * s + u, 0.105 * s), (0, 0, 0), S.BODY, 0.06),         # withers
		Ell((0, cy - 0.035 * s, cz - 0.135 * s), (0.064 * s + u, 0.098 * s + u, 0.074 * s), (-16, 0, 0), S.BODY, 0.05),   # breast
		Tube([(0, cy + 0.012 * s, cz - 0.075 * s), (0, ny + 0.045 * s, nz + 0.012), (0, (ny + HY) * 0.5 + 0.022, (nz + HZ) * 0.5 + 0.022), (0, HY + 0.012 * hs, HZ - 0.010 * hs)],
			[0.102 * s + u, 0.074 * s + u * 1.6, 0.052 * s + u * 1.3, 0.043 * hs], k=0.045, flat=(0.80, 1.12), n=7),
		# Skull, muzzle, jaw.
		Ell(hd(0, 0.041, -0.062), (0.0365 * hs, 0.040 * hs, 0.056 * hs), (-12, 0, 0), S.HEAD, 0.022 * hs),
		Tube([hd(0, 0.044, -0.090), hd(0, 0.026, -0.090 - 0.052 * mz), hd(0, 0.007, -0.090 - 0.103 * mz)], [0.0335 * hs, 0.0245 * hs, 0.0182 * hs * (1.22 if rein else 1.0)], k=0.018 * hs, part=S.HEAD, flat=(0.84, 1.0), n=5),
		Tube([hd(0, 0.010, -0.058), hd(0, 0.002, -0.110), hd(0, -0.0095, -0.090 - 0.094 * mz)], [0.0245 * hs, 0.0165 * hs, 0.0105 * hs * (1.3 if rein else 1.0)], k=0.010 * hs, part=S.HEAD, flat=(0.92, 0.95), n=5),
		Tube([(0,) + t for t in K["T"]], [r for r in K["tr"]], part=S.TAIL, k=0.016 * s, n=5, tag="tail"),
	]
	if rein:   # the long beard of the neck, and a deep brisket
		sh += [
			Ell((0, ny - 0.045, nz - 0.035), (0.062, 0.135, 0.085), (-34, 0, 0), S.BODY, 0.06),
			Ell((0, ny + 0.030, nz - 0.110), (0.050, 0.115, 0.055), (-40, 0, 0), S.BODY, 0.05),
			Ell((0, ny - 0.150, nz + 0.030), (0.045, 0.060, 0.070), (-20, 0, 0), S.BODY, 0.05),
		]
	if shag and goat:   # the mane down the throat, a fringe under the ribs, the beard
		sh += [
			Ell((0, 0.505, -0.330), (0.058, 0.130, 0.070), (-24, 0, 0), S.BODY, 0.05),
			Tube([(0, 0.415, -0.215), (0, 0.405, 0.0), (0, 0.430, 0.170)], [0.060, 0.066, 0.052], k=0.05, flat=(1.05, 0.8)),
			Tube([hd(0, -0.006, -0.150), hd(0.002, -0.060, -0.140), hd(-0.002, -0.128, -0.122)], [0.0185, 0.0205, 0.0035], k=0.010, part=S.HEAD, flat=(0.85, 1.1), n=6, tag="beard"),
		]
	nose = hd(0, 0.0055, -0.090 - 0.1175 * mz)
	sh.append(Ell(nose, (0.0142 * hs, 0.0118 * hs, 0.0090 * hs), (-22, 0, 0), S.HEAD, 0.006 * hs))
	eye_at = (0.0305, 0.0500, -0.0860)
	ear0 = np.array(K["ear"])
	el, ew = K["ear_l"], K["ear_w"]

	def horn(x):
		X = lambda *q: [(a * x, b, c) for a, b, c in q]
		kw = dict(part=S.HEAD, tag="horn%d" % x)
		if sid == "stag":
			y0, z0 = HY + 0.074, HZ - 0.046
			return [
				Tube(X((0.017, y0, z0), (0.024, y0 + 0.070, z0 + 0.018), (0.038, y0 + 0.135, z0 + 0.022), (0.041, y0 + 0.225, z0 + 0.002)), [0.0115, 0.0098, 0.0082, 0.0024], k=0.004, n=6, **kw),
				Ell(X((0.0175, y0 + 0.007, z0 + 0.001))[0], (0.0150, 0.0062, 0.0150), (-8, 0, 0), S.HEAD, 0.004, tag="horn%d" % x),
				Tube(X((0.030, y0 + 0.098, z0 + 0.016), (0.036, y0 + 0.130, z0 - 0.022), (0.036, y0 + 0.166, z0 - 0.042)), [0.0072, 0.0054, 0.0020], k=0.005, n=5, **kw),
				Tube(X((0.039, y0 + 0.150, z0 + 0.020), (0.045, y0 + 0.176, z0 + 0.046), (0.047, y0 + 0.206, z0 + 0.056)), [0.0066, 0.0048, 0.0020], k=0.005, n=5, **kw),
			]
		if sid == "gazelle":
			y0, z0 = HY + 0.064, HZ - 0.050
			return [Tube(X((0.0155, y0, z0), (0.0215, y0 + 0.075, z0 + 0.030), (0.0390, y0 + 0.155, z0 + 0.075), (0.0440, y0 + 0.215, z0 + 0.082), (0.0330, y0 + 0.262, z0 + 0.058)),
				[0.0112, 0.0102, 0.0080, 0.0056, 0.0022], k=0.003, n=7, **kw)]
		if goat:
			y0, z0 = HY + 0.070 * hs, HZ - 0.040
			if kid:
				return [Tube(X((0.019, y0, z0), (0.023, y0 + 0.030, z0 + 0.012), (0.026, y0 + 0.052, z0 + 0.030)), [0.0110, 0.0085, 0.0028], k=0.004, n=4, **kw)]
			return [Tube(X((0.019, y0, z0), (0.033, y0 + 0.095, z0 + 0.016), (0.053, y0 + 0.172, z0 + 0.080), (0.081, y0 + 0.186, z0 + 0.176), (0.109, y0 + 0.140, z0 + 0.256)),
				[0.0225, 0.0200, 0.0160, 0.0108, 0.0032], k=0.005, n=9, flat=(0.78, 1.15), **kw)]
		if rein:
			y0, z0 = HY + 0.085, HZ - 0.058
			t = lambda q, r, k=0.007: Tube(X(*q), r, k=k, n=5, **kw)
			bud = 1.0 if x > 0 else 0.90    # no two antlers match
			return [
				Tube(X((0.026, y0, z0), (0.074, y0 + 0.105, z0 + 0.095), (0.150, y0 + 0.235, z0 + 0.170), (0.205, y0 + 0.365, z0 + 0.150), (0.205, y0 + 0.490, z0 + 0.060), (0.165, y0 + 0.590, z0 - 0.030)),
					[0.0170, 0.0150, 0.0135, 0.0125, 0.0100, 0.0035], k=0.006, n=9, **kw),
				t(((0.030, y0 + 0.014, z0 - 0.004), (0.026, y0 + 0.050, z0 - 0.090), (0.030 * bud, y0 + 0.092, z0 - 0.150)), [0.0115, 0.0100, 0.0040]),
				t(((0.027, y0 + 0.046, z0 - 0.082), (0.020, y0 + 0.054, z0 - 0.125), (0.018, y0 + 0.060, z0 - 0.158)), [0.0085, 0.0075, 0.0035]),
				t(((0.052, y0 + 0.062, z0 + 0.058), (0.092, y0 + 0.120, z0 - 0.030), (0.108, y0 + 0.190 * bud, z0 - 0.092)), [0.0115, 0.0095, 0.0042]),
				t(((0.094, y0 + 0.128, z0 - 0.038), (0.122, y0 + 0.148, z0 - 0.082), (0.136, y0 + 0.178, z0 - 0.108)), [0.0080, 0.0062, 0.0032]),
				t(((0.172, y0 + 0.280, z0 + 0.168), (0.186, y0 + 0.318, z0 + 0.220), (0.184, y0 + 0.362 * bud, z0 + 0.246)), [0.0095, 0.0072, 0.0034]),
				t(((0.208, y0 + 0.420, z0 + 0.118), (0.190, y0 + 0.500, z0 + 0.130), (0.160, y0 + 0.560 * bud, z0 + 0.128)), [0.0098, 0.0075, 0.0034]),
				t(((0.204, y0 + 0.490, z0 + 0.058), (0.222, y0 + 0.560, z0 + 0.030), (0.214, y0 + 0.622 * bud, z0 - 0.004)), [0.0085, 0.0065, 0.0032]),
			]
		return []

	def side(x):
		m = lambda p: np.array([p[0] * x, p[1], p[2]])
		d = norm(np.array([ear_d[0] * x, ear_d[1], ear_d[2]]))
		up = np.array([0.62 * x, 0.0, -1.0])
		up = norm(up - d * up.dot(d))
		e0 = m(ear0)
		e = lambda t: e0 + d * el * t + up * 0.10 * el * t * t
		fr = up * ew * 0.40
		E = np.array(hd(eye_at[0] * x, eye_at[1], eye_at[2]))
		out = [
			Ell(hd(0.0215 * x, 0.018, -0.066), (0.0170 * hs, 0.0270 * hs, 0.032 * hs), (-8, 6 * x, 0), S.HEAD, 0.014 * hs),        # cheek
			Ell(E + np.array((0.0008 * x, 0.0098, 0.001)) * hs, (0.0088 * hs, 0.0062 * hs, 0.0165 * hs), (12, 10 * x, -14 * x), S.HEAD, 0.007 * hs),   # brow
			Ell(E + np.array((-0.0005 * x, -0.0112, 0.0)) * hs, (0.0072 * hs, 0.0048 * hs, 0.0130 * hs), (0, 12 * x, 10 * x), S.HEAD, 0.006 * hs),     # lower lid
			Ell(E + np.array((0.0072 * x, 0.0, -0.001)) * hs, (0.0060 * hs, 0.0068 * hs, 0.0098 * hs), (0, 14 * x, 0), S.HEAD, 0.004 * hs, cut=True),
			Ell(hd(0.0112 * x, 0.0085, -0.090 - 0.100 * mz), (0.0082 * hs, 0.0082 * hs, 0.0125 * hs), (-14, 8 * x, 0), S.HEAD, 0.006 * hs),            # side of the nose
			Ell(hd(0.0104 * x, 0.0082, -0.0915 - 0.1235 * mz), (0.0030 * hs, 0.0024 * hs, 0.0050 * hs), (0, 40 * x, -28 * x), S.HEAD, 0.0022 * hs, cut=True),
			Tube([e(-0.10), e(0.10), e(0.45), e(0.78), e(1.0)], [ew * 0.46, ew * 0.66, ew, ew * 0.66, ew * 0.10], part=S.HEAD, k=0.010 * hs, flat=(1.0, 0.34), up=up, n=6, tag="ear%d" % x),
			Tube([e(0.10) + fr * 0.95, e(0.45) + fr * 1.05, e(0.76) + fr * 0.85, e(0.95) + fr * 0.4], [ew * 0.34, ew * 0.76, ew * 0.46, ew * 0.05], part=S.HEAD, k=0.0035, flat=(1.0, 0.40), up=up, n=5, cut=True, tag="inner"),
			# Shoulder blade, upper arm, forearm, knee, cannon.
			Ell((F[0][0] * 0.62 * x, (F[0][1] + cy) * 0.5 + 0.012, F[0][2] + 0.048), (0.040 * s + u, 0.130 * s, 0.066 * s), (22, 0, 0), S.BODY, 0.05 * s),
			Tube([m(F[0]) * (0.86, 1, 1), m(F[1]) + (0, 0.012, 0)], [0.052 * s, 0.040 * s], k=0.040 * s, flat=(0.80, 1.1)),
			Tube([m(F[1]), m(F[1]) * 0.55 + m(F[2]) * 0.45 + (0, 0, 0.004), m(F[2])], [0.037 * s, 0.0235 * lg, 0.0162 * lg], k=0.020 * s, flat=(0.86, 1.08)),
			Ell(m(F[2]) + (0, 0, -0.004 * lg), (0.0162 * lg, 0.0250 * lg, 0.0172 * lg), (0, 0, 0), S.BODY, 0.010 * lg),
			Tube([m(F[2]) + (0, -0.012, 0), m(F[2]) * 0.5 + m(F[3]) * 0.5, m(F[3])], [0.0140 * lg, 0.0116 * lg, 0.0130 * lg], k=0.008 * lg, flat=(0.88, 1.08)),
			# Haunch, shank, hock, cannon.
			Ell((B[0][0] * 0.70 * x, (B[0][1] + B[1][1]) * 0.5 + 0.026 * s, B[0][2] - 0.004), (0.048 * s + u, 0.128 * s, 0.098 * s), (-22, 0, 0), S.BODY, 0.05 * s),
			Tube([m(B[0]) * (0.86, 1, 1), m(B[1]) + (0, 0.010, 0.010)], [0.070 * s, 0.046 * s], k=0.045 * s, flat=(0.72, 1.15)),
			Tube([m(B[1]) + (0, 0, 0.012), m(B[1]) * 0.5 + m(B[2]) * 0.5 + (0, 0, 0.004), m(B[2])], [0.041 * s, 0.0245 * lg, 0.0150 * lg], k=0.024 * s, flat=(0.80, 1.12)),
			Tube([m(B[1]) * 0.35 + m(B[2]) * 0.65 + (0, 0.022, 0.020), m(B[2]) + (0, 0.004, 0.012 * lg)], [0.0085 * lg, 0.0095 * lg], k=0.010 * lg),         # the hock's string
			Ell(m(B[2]) + (0, 0.000, 0.003), (0.0150 * lg, 0.0260 * lg, 0.0200 * lg), (-18, 0, 0), S.BODY, 0.010 * lg),
			Tube([m(B[2]) + (0, -0.012, 0.002), m(B[2]) * 0.5 + m(B[3]) * 0.5, m(B[3])], [0.0150 * lg, 0.0122 * lg, 0.0132 * lg], k=0.008 * lg, flat=(0.88, 1.10)),
		]
		wide = 1.16 if rein else 1.0
		for P in (F, B):
			a, b = m(P[3]), m(P[4])
			hh = 0.028 * lg ** 0.6
			out.append(Ell(a, (0.0142 * lg, 0.0165 * lg, 0.0165 * lg), (0, 0, 0), S.BODY, 0.006))
			c = np.array((a[0], hh, b[2] + 0.010 * lg))
			out.append(Tube([a + (0, -0.006, 0.0), c], [0.0128 * lg, 0.0135 * lg], k=0.007 * lg))
			for o in (-1, 1):
				q = np.array((a[0] + o * 0.0088 * lg * wide, 0.0, b[2]))
				out.append(Tube([q + (0, hh, 0.012 * lg), q + (0, hh * 0.52, 0.002 * lg), q + (-o * 0.0010 * lg, 0.0062 * lg, -0.0125 * lg)],
					[0.0096 * lg * wide, 0.0112 * lg * wide, 0.0060 * lg], k=0.0022 * lg, flat=(0.86, 1.1), n=4))
				out.append(Tube([q + (0, hh * 0.40, 0.014 * lg), q + (0, 0.0075 * lg, 0.012 * lg)], [0.0098 * lg * wide, 0.0088 * lg * wide], k=0.0025 * lg))
				out.append(Ell(a + (o * 0.0075 * lg, -0.010 * lg, 0.0165 * lg), (0.0045 * lg, 0.0078 * lg, 0.0045 * lg), (18, 0, 0), S.BODY, 0.003 * lg))   # dew claws
		return out + horn(x)
	sh += mirror(side)
	leg_top = F[1][1] - 0.02

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		ax, y, z, up = np.abs(p[:, 0]), p[:, 1], p[:, 2], n[:, 1]
		one = np.ones(len(p))
		hx, hY, hZ = ax / hs, (y - HY) / hs, (z - HZ) / hs
		head = sstep(-0.012, 0.022, -hZ * 0.92 + hY * 0.38 - 0.036)
		ear = np.maximum(sstep(0.005, 0.0005, np.minimum(f.tag_d(p, "ear1"), f.tag_d(p, "ear-1"))) * sstep(ear0[1] - 0.004, ear0[1] + 0.012, y), 0)
		inn = sstep(0.0045, 0.0012, f.tag_d(p, "inner")) * ear
		hrn = np.zeros(len(p))
		if sid != "deer":
			hd_ = np.minimum(f.tag_d(p, "horn1"), f.tag_d(p, "horn-1"))
			hrn = sstep(0.0022, 0.0006, hd_) * sstep(HY + (0.060 if goat else 0.066) * hs, HY + (0.070 if goat else 0.078) * hs, y)
			ear = ear * (1 - hrn)
			inn = inn * (1 - hrn)
		tail = sstep(0.004, 0.0, f.tag_d(p, "tail")) * sstep(K["T"][0][1] + 0.002, K["T"][0][1] + 0.022, z)
		legs = sstep(leg_top, leg_top - 0.10 * s, y)
		neck = sstep(cz - 0.06, cz - 0.15, z) * sstep(cy - 0.10, cy + 0.0, y) * (1 - head)
		flow = np.stack([p[:, 0] * 1.2, -0.30 * one - 0.8 * sstep(cy, cy - 0.16, y), one], -1)
		flow = mix(flow, np.stack([p[:, 0] * 2, -one, 0.62 * one], -1), neck)
		flow = mix(flow, np.stack([p[:, 0] * 6, 0.40 * one - 1.1 * sstep(0.014, 0.030, hx), one], -1), head)
		flow = mix(flow, np.tile((0.0, -1.0, 0.25), (len(p), 1)), np.maximum(legs, tail))
		flow = mix(flow, np.stack([np.sign(p[:, 0]) * 0.45, one, 0.4 * one], -1), np.maximum(ear, hrn))
		flow = norm(flow + 0.34 * np.stack([noise(p, 14, 31) - 0.5, noise(p, 14, 32) - 0.5, noise(p, 14, 33) - 0.5], -1))
		wob = (fbm(p, 24, 5) - 0.5) * 0.06
		blot = fbm(p, 11, 12)
		back = sstep(0.30, 0.95, up) * (1 - head) * (1 - neck * 0.5)
		under = sstep(-0.30, -0.85, up + wob * 5) * (1 - head) * sstep(leg_top - 0.06, leg_top + 0.02, y)
		inside = legs * 0 + sstep(-0.1, -0.7, n[:, 0] * np.sign(p[:, 0])) * sstep(0.02, 0.05, ax) * (1 - head) * (1 - ear)
		# How far above the belly line, 0 to 1 at the back.
		rib = (y - (cy - 0.185 * s + tk * 1.2 * sstep(cz, hz, z))) / (0.28 * s)
		body = sstep(leg_top - 0.03, leg_top + 0.05, y) * (1 - head) * (1 - ear)
		rump = np.linalg.norm(np.stack([p[:, 0] / 0.074, (y - (hy - 0.045 * s)) / 0.115, (z - (hz + 0.150 * s)) / 0.070], -1) / s, axis=1)
		mzl = -hZ - 0.090      # 0 at the front of the skull, 0.103 mz at the nose
		ml = mzl / (0.1035 * mz)
		top = up * 0.7 + 0.3
		if sid in ("deer", "stag"):
			base = fill(p, (0.375, 0.232, 0.132))
			base = mix(base, (0.265, 0.158, 0.094), back * 0.75)
			base = mix(base, (0.46, 0.300, 0.180), sstep(0.5, 0.78, blot) * 0.40 * (1 - back))
			base = mix(base, (0.48, 0.345, 0.220), sstep(0.42, 0.10, rib + wob * 1.5) * body * 0.7)
			base = mix(base, (0.58, 0.475, 0.345), np.maximum(under * 0.9, inside * 0.65))
			base = mix(base, (0.400, 0.262, 0.158), legs * 0.6)
			base = mix(base, (0.285, 0.180, 0.110), legs * sstep(0.2, -0.6, n[:, 2]) * 0.55)
			base = mix(base, (0.60, 0.44, 0.29), neck * sstep(-0.35, -0.85, n[:, 2] * 0.8 + up * 0.5) * 0.55)       # throat
			base = mix(base, (0.84, 0.80, 0.72), sstep(1.12, 0.92, rump + wob * 2.4) * body)
			base = mix(base, (0.80, 0.74, 0.64), tail)
			face = mix(fill(p, (0.350, 0.240, 0.158)), (0.235, 0.158, 0.105), sstep(0.35, 0.85, up) * sstep(0.028, 0.012, hx))
			face = mix(face, (0.49, 0.365, 0.250), sstep(0.015, -0.012, hY + mzl * 0.12) * 0.8)
			face = mix(face, (0.60, 0.47, 0.34), sstep(0.0250, 0.0165, np.linalg.norm(np.stack([hx - 0.034, hY - 0.050, (hZ + 0.086) * 0.72], -1), axis=1)) * 0.55)
			face = mix(face, (0.86, 0.82, 0.75), sstep(0.60, 0.72, ml) * sstep(0.006, -0.006, hY) * (1 - 0.0 * one))                # chin
			face = mix(face, (0.66, 0.57, 0.46), sstep(0.60, 0.74, ml) * sstep(0.90, 0.80, ml) * 0.55)                              # pale band behind the nose
			face = mix(face, (0.10, 0.075, 0.06), sstep(0.80, 0.93, ml + (hY - 0.006) * 3 + wob * 1.2) * sstep(-0.004, 0.002, hY))
			earc, rim, lin = (0.325, 0.215, 0.135), (0.13, 0.085, 0.06), (0.66, 0.59, 0.51)
		elif sid == "gazelle":
			base = fill(p, (0.500, 0.345, 0.205))
			base = mix(base, (0.405, 0.262, 0.148), back * 0.7)
			base = mix(base, (0.57, 0.415, 0.265), sstep(0.5, 0.78, blot) * 0.35)
			white = (0.76, 0.725, 0.66)
			w2 = wob * 1.1 + 0.07 * np.sin((z - cz) / (hz - cz) * np.pi) - 0.09 * sstep(0.3, 1.1, (z - cz) / (hz - cz))
			trunk = body * sstep(cz - 0.10, cz - 0.02, z + w2) * sstep(hz + 0.02, hz - 0.045, z + (y - hy) * 0.35 + w2)
			base = mix(base, (0.60, 0.455, 0.305), trunk * sstep(0.64, 0.54, rib + w2))
			base = mix(base, (0.125, 0.075, 0.050), trunk * sstep(0.52, 0.45, rib + w2 + (noise(p * (1, 1, 0.35), 90, 6) - 0.5) * 0.07) * 0.96)
			base = mix(base, white, body * (1 - neck) * np.maximum(trunk * sstep(0.335, 0.295, rib + w2), under))
			base = mix(base, white, np.maximum(inside * 0.95, legs * inside))
			base = mix(base, (0.80, 0.70, 0.55), legs * sstep(0.0, 0.5, n[:, 2]) * 0.55)
			base = mix(base, white, neck * sstep(-0.62, -0.88, n[:, 2] * 0.8 + up * 0.5 + wob * 2))
			base = mix(base, (0.20, 0.115, 0.07), sstep(1.22, 1.12, rump + wob) * sstep(0.98, 1.05, rump + wob) * body * 0.85)
			base = mix(base, white, sstep(1.04, 0.96, rump + wob) * body)
			base = mix(base, (0.09, 0.06, 0.05), tail * sstep(hy - 0.045, hy - 0.075, y))
			face = fill(p, (0.500, 0.345, 0.210))
			face = mix(face, white, sstep(0.0035, -0.006, hY - 0.006 + mzl * 0.02))
			lineh = 0.047 - np.clip(mzl + 0.004, 0, 1) * 0.33     # the face's stripes run from the eye to the lip
			sd = hY - lineh
			front = sstep(-0.012, 0.004, mzl) * sstep(0.88, 0.74, ml)
			face = mix(face, white, front * sstep(0.003, 0.006, sd) * sstep(0.022, 0.018, sd + hx * 0.10))
			face = mix(face, (0.13, 0.085, 0.06), front * sstep(-0.0085, -0.0055, sd) * sstep(0.0050, 0.0030, sd))
			face = mix(face, (0.47, 0.245, 0.11), sstep(0.0145, 0.0095, hx) * sstep(0.2, 0.6, up) * sstep(-0.02, 0.01, mzl))
			face = mix(face, white, sstep(0.0210, 0.0165, np.linalg.norm(np.stack([hx - 0.034, hY - 0.050, (hZ + 0.086) * 0.72], -1), axis=1)) * 0.9)
			face = mix(face, (0.12, 0.085, 0.07), sstep(0.90, 0.98, ml) * sstep(-0.004, 0.004, hY))
			earc, rim, lin = (0.51, 0.37, 0.235), (0.16, 0.10, 0.07), (0.70, 0.62, 0.54)
		elif goat:
			dark, pale = ((0.300, 0.190, 0.118), (0.455, 0.335, 0.225)) if kid else ((0.170, 0.118, 0.086), (0.480, 0.415, 0.325))
			split = sstep(0.11, -0.09, z + (blot - 0.5) * 0.34 + wob * 2.4 - (y - 0.5) * 0.30)     # dark in front, pale behind
			base = mix(fill(p, pale), np.array(pale) * 0.80, sstep(0.4, 0.75, blot) * 0.6)
			base = mix(base, dark, split)
			base = mix(base, np.array(dark) * 0.85, sstep(0.024, 0.012, ax) * sstep(0.3, 0.8, up) * body * (1 - neck))   # the eel stripe
			base = mix(base, (0.36, 0.315, 0.26), under * 0.6)
			front = sstep(0.35, -0.35, n[:, 2])
			base = mix(base, mix(fill(p, (0.43, 0.38, 0.31)), (0.125, 0.098, 0.082), front), legs)
			base = mix(base, (0.46, 0.41, 0.34), sstep(1.02, 0.86, rump + wob * 2) * body * 0.7)
			base = mix(base, np.array(dark) * 0.9, tail * sstep(0.3, 0.8, up))
			face = mix(fill(p, np.array(dark) * 1.05), np.array(dark) * 0.8, sstep(0.3, 0.8, up) * 0.6)
			streak = sstep(0.0075, 0.0035, np.abs(hY - (0.055 - np.clip(mzl + 0.01, 0, 1) * 0.30))) * sstep(-0.02, 0.0, mzl) * sstep(0.95, 0.75, ml)
			face = mix(face, (0.46, 0.40, 0.32), streak * 0.85)                    # a pale line past each eye
			face = mix(face, (0.47, 0.41, 0.34), sstep(0.62, 0.86, ml + wob))      # and a pale muzzle
			if shag:
				face = mix(face, (0.22, 0.17, 0.13), sstep(0.003, 0.0, f.tag_d(p, "beard")) * sstep(HY - 0.012 * hs, HY - 0.026 * hs, y))
			earc, rim, lin = tuple(np.array(dark) * 1.15), tuple(np.array(dark) * 0.7), (0.47, 0.38, 0.31)
		else:
			cream = (0.555, 0.52, 0.465)
			base = fill(p, (0.300, 0.245, 0.200))
			base = mix(base, (0.215, 0.170, 0.140), back * 0.7)
			base = mix(base, (0.385, 0.325, 0.27), sstep(0.45, 0.75, blot) * 0.5)
			fore = sstep(cz + 0.02, cz - 0.13, z + wob * 1.8 + (cy + 0.05 - y) * 0.25)
			base = mix(base, (0.47, 0.42, 0.365), sstep(0.46, 0.36, rib + wob) * sstep(0.16, 0.26, rib + wob) * body * 0.75)
			base = mix(base, cream, under * 0.85)
			base = mix(base, cream, fore * body * (0.80 + 0.2 * blot))
			base = mix(base, (0.625, 0.59, 0.535), neck * sstep(-0.2, -0.8, n[:, 2] * 0.8 + up * 0.5) * 0.8)
			base = mix(base, (0.205, 0.160, 0.130), legs)
			base = mix(base, (0.60, 0.555, 0.49), legs * inside * 0.45)
			base = mix(base, (0.60, 0.56, 0.50), sstep(0.115, 0.085, y + wob * 0.6) * sstep(0.030, 0.045, y))
			base = mix(base, (0.76, 0.73, 0.67), sstep(1.02, 0.86, rump + wob * 2.2) * body)
			base = mix(base, (0.74, 0.70, 0.64), tail)
			face = mix(fill(p, (0.285, 0.225, 0.180)), (0.21, 0.165, 0.135), sstep(0.3, 0.8, up))
			face = mix(face, (0.44, 0.38, 0.32), sstep(0.02, -0.01, hY) * 0.7)
			face = mix(face, (0.50, 0.455, 0.40), sstep(0.64, 0.92, ml + wob * 0.8))
			face = mix(face, (0.52, 0.46, 0.39), sstep(0.0260, 0.0170, np.linalg.norm(np.stack([hx - 0.034, hY - 0.050, (hZ + 0.086) * 0.72], -1), axis=1)) * 0.6)
			earc, rim, lin = (0.36, 0.30, 0.25), (0.30, 0.25, 0.21), (0.55, 0.50, 0.44)
		tip = mix(base, face, head * (1 - ear))
		tip = mix(tip, earc, ear * (1 - inn))
		edge = ear * sstep(0.42, 0.98, np.einsum("ij,ij->i", np.stack([ax, y, z], -1) - ear0, norm(np.array(ear_d))[None].repeat(len(p), 0)) / el)
		tip = mix(tip, rim, edge * (1 - inn) * 0.75)
		tuft = 0.5 + 0.5 * sstep(0.35, 0.65, S.flow_hair(f, p, n, flow, 0.03, 0.0032, 21))
		tip = mix(tip, np.array(lin)[None] * (0.50 + 0.50 * tuft)[:, None], inn)
		und = tip * 0.74
		long_ = (neck * sstep(0.3, -0.5, n[:, 2]) if rein else body * np.maximum(sstep(0.70, 0.35, rib + wob), neck) if shag else 0 * one) * (1 - head)
		short = np.clip(head * 0.9 + legs + ear + hrn, 0, 1)
		sc = 1.35 if rein else 1.6 if shag else 1.0
		a, ha = coat(c, flow, 0.034 * sc, 0.0021 * sc, tip, und, 0.8)
		b, hb = coat(c, flow, 0.014, 0.0018, tip, mix(und, tip, 0.5), 0.7)
		rgb, h = mix(a, b, short), ha * (1 - short) + hb * short
		if shag:
			d, hd2 = coat(c, flow, 0.075, 0.0060, tip * 1.04, tip * 0.66, 1.4)
			rgb, h = mix(rgb, d, long_), h * (1 - long_) + hd2 * long_
		rgb = rgb * (0.89 + 0.22 * fbm(p, 18, 8))[:, None]
		# Eye rims, the tear pit, nose, mouth, hooves.
		q = np.stack([hx, hY, hZ], -1) - np.array(eye_at)
		rgb = mix(rgb, (0.050, 0.038, 0.032), sstep(0.0158, 0.0128, np.linalg.norm(q / np.array((1, 0.86, 1.22)), axis=1)) * 0.95)
		tp = np.linalg.norm(np.stack([hx - 0.0285, (hY - 0.0400 + (hZ + 0.106) * -0.35) * 1.0, (hZ + 0.106) * 0.36], -1), axis=1)
		rgb = mix(rgb, (0.085, 0.060, 0.05), sstep(0.0052, 0.0026, tp) * head * 0.75)
		no = np.linalg.norm((np.stack([ax, y, z], -1) - np.array(nose)) / (np.array((0.0158, 0.0125, 0.0105)) * hs), axis=1)
		nz1 = sstep(1.20, 0.98, no) * (0.0 if rein else 1.0)
		rgb = mix(rgb, (0.050, 0.043, 0.043), nz1)
		no2 = np.linalg.norm((np.stack([ax, y, z], -1) - np.array(hd(0.0104, 0.0082, -0.0915 - 0.1235 * mz))) / (np.array((0.0040, 0.0034, 0.0060)) * hs), axis=1)
		rgb = mix(rgb, (0.035, 0.028, 0.028), sstep(1.3, 0.9, no2))
		mh = -0.0062 + np.clip(0.104 * mz - mzl, 0, 1) * 0.20
		mouth = head * sstep(0.0017, 0.0005, np.abs(hY - mh)) * sstep(0.030, 0.042, mzl) * sstep(0.4, 0.0, up)
		rgb = mix(rgb, (0.075, 0.055, 0.05), mouth * 0.85)
		hf = sstep(0.030 * lg ** 0.6, 0.026 * lg ** 0.6, y + 0.10 * (z - np.where(z < 0, F[4][2], B[4][2])))
		grain = fbm(np.stack([p[:, 0] * 0.3, y * 6, z * 0.3], -1), 30, 14)
		rgb = mix(rgb, np.array((0.085, 0.070, 0.062))[None] * (0.8 + 0.5 * grain)[:, None], hf)
		h = h * (1 - nz1) * (1 - hf) - 0.0010 * mouth + 0.0004 * hf * grain
		if sid != "deer":
			hgt = np.clip((y - HY - 0.075 * hs) / {"stag": 0.225, "gazelle": 0.262, "reindeer": 0.60}.get(sid, 0.2), 0, 1)
			ridge = S.flow_hair(f, p, n, np.stack([0.2 * p[:, 0], one, 0.2 * one], -1), 0.05, 0.0034, 77)
			if sid == "gazelle":
				w = (y - HY) * 0.93 + (z - HZ) * 0.35
				ring = 0.5 + 0.5 * np.cos(w * 2 * np.pi / 0.0135)
				on = sstep(0.80, 0.62, hgt)
				hc = mix(fill(p, (0.150, 0.105, 0.080)), (0.060, 0.042, 0.035), (1 - sstep(0.25, 0.75, ring)) * on)
				hh_ = 0.0016 * sstep(0.2, 0.8, ring) * on
			elif goat:   # ridged round, lighter to the tip
				turn = np.arctan2(z - (HZ + 0.10), y - (HY + 0.02)) * 0.17
				ring = 0.5 + 0.5 * np.cos((turn + 0.0025 * noise(p, 60, 9)) * 2 * np.pi / (0.0150 if not kid else 0.0075))
				hc = mix(fill(p, (0.165, 0.130, 0.105)), (0.330, 0.280, 0.225), np.clip((z - HZ + 0.04) / 0.29, 0, 1) * 0.8)
				hc = hc * (0.62 + 0.5 * sstep(0.1, 0.7, ring))[:, None] * (0.85 + 0.25 * ridge)[:, None]
				hh_ = 0.0022 * sstep(0.1, 0.8, ring) + 0.0005 * ridge
			else:
				hc = mix(fill(p, (0.250, 0.175, 0.120) if sid == "stag" else (0.265, 0.205, 0.155)), (0.60, 0.53, 0.43), sstep(0.35, 1.0, hgt + (noise(p, 40, 4) - 0.5) * 0.3) * 0.75)
				pearl = sstep(0.60, 0.72, noise(p, 260, 6)) * sstep(0.45, 0.1, hgt) if sid == "stag" else 0
				hc = hc * (0.62 + 0.55 * sstep(0.25, 0.7, ridge))[:, None]
				hc = mix(hc, (0.36, 0.27, 0.19), pearl * 0.6)
				hh_ = 0.0010 * ridge + 0.0010 * pearl
			rgb, h = mix(rgb, hc, hrn), h * (1 - hrn) + hh_ * hrn
		return rgb, np.ones(len(p)), h

	def eye(c):
		v = c["u"]
		a = -v[:, 2]
		if goat:   # a yellow eye with its slit lying down
			rgb = mix(fill(v, (0.44, 0.31, 0.10)), (0.25, 0.16, 0.05), sstep(0.88, 0.62, a))
			rgb = mix(rgb, (0.012, 0.010, 0.010), sstep(1.12, 0.92, np.hypot(v[:, 0] / 0.52, v[:, 1] / 0.20)) * (a > 0))
			return mix(rgb, (0.03, 0.022, 0.02), sstep(0.62, 0.48, a))
		rgb = mix(fill(v, (0.115, 0.060, 0.032)), (0.05, 0.028, 0.018), sstep(0.88, 0.66, a))
		rgb = mix(rgb, (0.012, 0.010, 0.010), sstep(0.62, 0.48, np.hypot(v[:, 0] * 0.8, v[:, 1] * 1.6)) * (a > 0))
		return mix(rgb, (0.03, 0.022, 0.02), sstep(0.60, 0.45, a))
	eyes = [{"c": hd(eye_at[0] * x, eye_at[1], eye_at[2]), "r": (0.0118 * hs,) * 3, "turn": (3, -66 * x, 0), "part": S.HEAD, "segs": 14, "rings": 9} for x in (1, -1)]
	rig = {"deer": "deer", "stag": "stag"}.get(sid, sid)
	acts = {"deer": ["Eating", "Gallop", "Idle", "Rest", "Sleep", "Walk"], "gazelle": ["Eating", "Gallop", "Idle", "Rest", "Walk"], "reindeer": ["Eating", "Gallop", "Idle", "Lie", "Walk"], "anvil_goat": ["Eating", "Gallop", "Idle", "Walk"], "anvil_goat_kid": ["Eating", "Gallop", "Idle", "Walk"]}
	bind = [("ear1", "ear.L", 0.02), ("ear-1", "ear.R", 0.02)]
	if sid != "deer":
		bind += [("horn1", "head", 0.012), ("horn-1", "head", 0.012)]
	return {"id": sid, "rig": rig, "actions": acts.get(sid, acts["deer"]), "shapes": sh, "voxel": K["voxel"], "tris": K["tris"], "tex": 1024, "reach": 0.08, "soft": 0.012,
		"eyes": eyes, "skin": skin, "eye": eye, "joints": {}, "bind": bind,
		"focus": lambda p: np.where(((HZ - p[:, 2]) * 0.92 + (p[:, 1] - HY) * 0.38 > 0.02 * hs) & (p[:, 1] < HY + 0.09 * hs), 2.2, np.where(p[:, 1] > HY + 0.09 * hs, 0.8, 1.0))}


SPECS = {k: (lambda k=k: cervid(k)) for k in KIND}
