"""Red fox, fennec and arctic fox, sculpted on the red fox's skeleton (fox.glb: its joints and its gaits).
The two small ones are built at the red fox's size and drawn smaller (FaunaRig.HEIGHT)."""
import numpy as np

import sculpt as S
from fur import coat, fill, near
from sculpt import Ell, Tube, fbm, mix, mirror, noise, norm, sstep

HY, HZ = 0.412, -0.298   # the middle of the skull
F = [(0.044, 0.292, -0.165), (0.044, 0.215, -0.118), (0.041, 0.088, -0.134), (0.041, 0.030, -0.138), (0.041, 0.008, -0.170)]
B = [(0.044, 0.310, 0.170), (0.050, 0.214, 0.112), (0.044, 0.125, 0.218), (0.044, 0.030, 0.188), (0.044, 0.008, 0.152)]
T = [(0, 0.335, 0.215), (0, 0.300, 0.310), (0, 0.260, 0.390), (0, 0.225, 0.470), (0, 0.200, 0.550), (0, 0.190, 0.625)]

KIND = {
	"fox": dict(muzzle=1.0, ear=(0.074, 0.0235), tail=1.0, fluff=0.0, leg=1.0, head=1.0),
	"fennec": dict(muzzle=0.60, ear=(0.158, 0.047), tail=0.90, fluff=0.004, leg=1.0, head=1.24),
	"arctic_fox": dict(muzzle=0.58, ear=(0.046, 0.0260), tail=1.22, fluff=0.021, leg=1.45, head=1.16),
}


def canid(sid):
	K = KIND[sid]
	u, mz, lg, hs = K["fluff"], K["muzzle"], K["leg"], K["head"]
	hd = lambda x, y, z: (x * hs, HY + y * hs, HZ + z * hs)
	sh = [
		Ell((0, 0.296, -0.110), (0.057 + u, 0.083 + u, 0.105), (6, 0, 0), S.BODY, 0.02),                       # ribs
		Tube([(0, 0.300, 0.150), (0, 0.302, 0.03), (0, 0.302, -0.09)], [0.057 + u, 0.066 + u, 0.069 + u], k=0.05, flat=(0.94, 1.06)),
		Ell((0, 0.299, 0.168), (0.055 + u, 0.058 + u, 0.078), (-4, 0, 0), S.BODY, 0.05),                      # croup
		Ell((0, 0.345, -0.150), (0.034 + u, 0.038, 0.065), (0, 0, 0), S.BODY, 0.04),                           # withers
		Ell((0, 0.276, -0.190), (0.038 + u, 0.056 + u, 0.042 + u), (-14, 0, 0), S.BODY, 0.035),                # breast
		Tube([(0, 0.325, -0.178), (0, 0.362, -0.232), (0, 0.396, -0.275)], [0.059 + u, 0.052 + u, 0.042], k=0.035, flat=(0.92, 1.08)),
		Ell((0, 0.340, -0.243), (0.030, 0.045 + u, 0.026 + u), (-34, 0, 0), S.BODY, 0.03),                     # throat fur
		Ell(hd(0, 0.004, 0.0), (0.0405 * hs, 0.0365 * hs, 0.048 * hs), (-6, 0, 0), S.HEAD, 0.016),
		Tube([hd(0, 0.002, -0.028), hd(0, -0.010, -0.028 - 0.048 * mz), hd(0, -0.0195, -0.03 - 0.087 * mz)], [0.0262 * hs, 0.0172 * hs, 0.0118 * hs], k=0.017, part=S.HEAD, flat=(0.96, 0.94)),
		Tube([hd(0, -0.024, -0.012), hd(0, -0.029, -0.026 - 0.074 * mz)], [0.0165 * hs, 0.0074 * hs], k=0.007, part=S.HEAD, flat=(1.0, 0.72)),
		Tube(T, [0.020, 0.036 * K["tail"], 0.050 * K["tail"], 0.054 * K["tail"], 0.043 * K["tail"], 0.009], part=S.TAIL, k=0.02, n=6, tag="tail"),
	]
	el, ew = K["ear"]
	nz = -0.03 - 0.087 * mz

	def side(x):
		m = lambda p: np.array([p[0] * x, p[1], p[2]])
		lean = 0.34 if sid == "fennec" else 0.17
		e0 = np.array(hd(0.0245 * x, 0.022, 0.014))
		d = norm(np.array([lean * x, 1.0, 0.13]))
		up = norm(np.array([0.42 * x, 0.0, -1.0]))
		e = lambda t: e0 + d * el * t
		fr = up * ew * 0.42
		out = [
			Ell(hd(0.0275 * x, -0.010, 0.004), (0.0225 + u * 0.5, 0.0255, 0.030), (0, 18 * x, 0), S.HEAD, 0.016),      # cheek fur
			Ell(hd(0.0105 * x, -0.0185, -0.026 - 0.066 * mz), (0.0088, 0.0078, 0.0165), (4, 6 * x, 0), S.HEAD, 0.006),  # lips
			Ell(hd(0.0200 * x, 0.0152, -0.0305), (0.0098, 0.0056, 0.0140), (14, 18 * x, -18 * x), S.HEAD, 0.008),        # brow
			Ell(hd(0.0268 * x, 0.0062, -0.0395), (0.0056, 0.0044, 0.0076), (0, 32 * x, 0), S.HEAD, 0.006, cut=True),
			Tube([e(-0.08), e(0.32), e(0.70), e(1.0)], [ew * 0.72, ew, ew * 0.62, ew * 0.12], part=S.HEAD, k=0.010, flat=(1.0, 0.36), up=up, n=4, tag="ear%d" % x),
			Tube([e(0.06) + fr * 0.95, e(0.36) + fr, e(0.70) + fr * 0.78, e(0.93) + fr * 0.4], [ew * 0.44, ew * 0.74, ew * 0.42, ew * 0.06], part=S.HEAD, k=0.0035, flat=(1.0, 0.40), up=up, n=4, cut=True, tag="inner"),
			# Shoulder and foreleg.
			Ell((0.040 * x, 0.292, -0.152), (0.028 + u, 0.068, 0.046), (20, 0, 0), S.BODY, 0.028),
			Tube([m(F[0]), m(F[1])], [0.034, 0.0245 * lg], k=0.022),
			Tube([m(F[1]), m((0.0425, 0.150, -0.128)), m(F[2])], [0.0235 * lg, 0.0165 * lg, 0.0128 * lg], k=0.012),
			Tube([m(F[2]), m(F[3])], [0.0128 * lg, 0.0120 * lg], k=0.007),
			# Thigh, shank, hock, foot.
			Ell((0.041 * x, 0.268, 0.150), (0.031 + u, 0.074, 0.056), (-26, 0, 0), S.BODY, 0.028),
			Tube([m(B[0]), m(B[1])], [0.040, 0.0285], k=0.024),
			Tube([m(B[1]), m((0.0465, 0.170, 0.165)), m(B[2])], [0.0275 * lg, 0.0178 * lg, 0.0122 * lg], k=0.014),
			Tube([m(B[2]) + (0, 0.004, 0.003), m(B[3])], [0.0126 * lg, 0.0115 * lg], k=0.006),
		]
		for P in (F, B):
			a, b = m(P[3]), m(P[4])
			out.append(Tube([a + (0, -0.010, 0.006), b + (0, 0.0075, 0.010)], [0.0125 * lg, 0.0138 * lg], k=0.008, flat=(1.1, 0.9)))
			for o in (-1.5, -0.5, 0.5, 1.5):
				fw = 0.004 if abs(o) < 1 else -0.0015
				out.append(Ell(b + (o * 0.0072 * lg, 0.0015, 0.0005 - fw), (0.0048 * lg, 0.0078, 0.0115), (0, 0, 0), S.BODY, 0.0022))
		return out
	sh += mirror(side)

	def skin(c):
		p, n, f = c["p"], c["n"], c["field"]
		ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
		up = n[:, 1]
		ear = np.minimum(1, np.maximum(sstep(0.004, 0.0005, np.minimum(f.tag_d(p, "ear1"), f.tag_d(p, "ear-1"))) * sstep(HY + 0.028 * hs, HY + 0.040 * hs, y), 0))
		inn = sstep(0.0035, 0.0012, f.tag_d(p, "inner")) * ear
		head = sstep(-0.245, -0.275, z) * sstep(0.365, 0.385, y)
		tail = sstep(0.225, 0.262, z) * sstep(0.150, 0.165, y) * sstep(0.02, 0.0, f.tag_d(p, "tail"))
		legs = np.where(y < 0.205, sstep(0.205, 0.15, y), 0.0) * (1 - tail)
		hx, hy, hz = ax / hs, (y - HY) / hs, (z - HZ) / hs
		one = np.ones(len(p))
		flow = np.stack([p[:, 0] * 2, -0.32 * one - 0.4 * sstep(0.3, 0.24, y), one], -1)
		neck = sstep(-0.15, -0.21, z) * (1 - head)
		flow = mix(flow, np.stack([p[:, 0] * 3, -0.9 * one, 0.75 * one], -1), neck)
		flow = mix(flow, np.stack([p[:, 0] * 9, 0.28 * one - 1.2 * sstep(0.015, 0.035, hx), one], -1), head)
		flow = mix(flow, np.tile((0.0, -0.32, 1.0), (len(p), 1)), tail)
		flow = mix(flow, np.tile((0.0, -1.0, -0.12), (len(p), 1)), legs)
		flow = mix(flow, np.stack([-np.sign(p[:, 0]) * 0.2, one, 0.1 * one], -1), ear)
		flow = norm(flow + 0.4 * np.stack([noise(p, 26, 31) - 0.5, noise(p, 26, 32) - 0.5, noise(p, 26, 33) - 0.5], -1))
		wob = (fbm(p, 42, 5) - 0.5) * 0.035    # no coat ends in a ruled line
		belly = sstep(-0.25, -0.8, up + wob * 6) * sstep(0.215, 0.25, y)
		bib = sstep(-0.17, -0.205, z + wob) * sstep(-0.05, -0.45, n[:, 2] * 0.75 + up * 0.75 + wob * 4) * sstep(0.215, 0.24, y) * sstep(0.044, 0.030, ax + wob)
		jaw = head * sstep(0.002, -0.0085, hy + wob * 0.35 + 0.16 * np.minimum(hz + 0.03, 0) * -1 * 0.9)
		white = np.clip(np.maximum(np.maximum(belly, bib * (1 - head)), jaw * (1 - ear)), 0, 1)
		side = fbm(p, 24, 12)
		if sid == "fox":
			tip = mix(fill(p, (0.64, 0.315, 0.125)), (0.50, 0.225, 0.090), sstep(0.35, 0.95, up) * 0.75)
			tip = mix(tip, (0.70, 0.42, 0.20), sstep(0.5, 0.8, side) * 0.35)
			tip = mix(tip, (0.60, 0.42, 0.28), sstep(0.02, 0.16, z) * sstep(0.27, 0.33, y) * 0.35)          # greyer rump
			und = tip * 0.52 + 0.02
			tip = mix(tip, (0.58, 0.33, 0.16), tail)
			dark = tail * np.maximum(sstep(0.15, 0.8, up) * 0.45, near(p, (0, 0.318, 0.315), 0.02, 0.05) * 0.5)
			tip, und = mix(tip, (0.16, 0.10, 0.07), dark), mix(und, (0.07, 0.05, 0.04), dark)
			sock = np.maximum(legs * sstep(0.155, 0.10, y + wob - 0.03 * sstep(-0.3, 0.6, -n[:, 2])), 0)
			black, wc = (0.085, 0.065, 0.055), (0.90, 0.875, 0.82)
			end, ec = sstep(0.565, 0.59, z + wob * 0.8), (0.92, 0.90, 0.85)
			back = (0.085, 0.065, 0.055)
			lining = (0.80, 0.70, 0.60)
		elif sid == "fennec":
			tip = mix(fill(p, (0.70, 0.54, 0.36)), (0.61, 0.43, 0.27), sstep(0.35, 0.95, up) * 0.75)
			tip = mix(tip, (0.77, 0.64, 0.47), sstep(0.5, 0.8, side) * 0.4)
			und = tip * 0.56 + 0.04
			dark = tail * near(p, (0, 0.318, 0.315), 0.012, 0.036) * 0.7
			tip, und = mix(tip, (0.30, 0.20, 0.13), dark), mix(und, (0.2, 0.13, 0.09), dark)
			sock = legs * 0.55
			black, wc = (0.80, 0.68, 0.52), (0.87, 0.81, 0.71)
			end, ec = sstep(0.540, 0.575, z + wob * 0.8), (0.16, 0.115, 0.085)
			back = (0.76, 0.58, 0.40)
			lining = (0.90, 0.79, 0.68)
		else:
			tip = mix(fill(p, (0.63, 0.64, 0.66)), (0.72, 0.72, 0.72), sstep(0.4, 0.7, side))
			und = tip * 0.74 + (0.0, 0.004, 0.012)
			sock, dark = legs * 0.0, 0
			black, wc = (0.8, 0.8, 0.8), (0.74, 0.74, 0.735)
			end, ec = tail * 0.0, (0.9, 0.9, 0.9)
			back = (0.66, 0.67, 0.69)
			lining = (0.76, 0.72, 0.71)
		tip, und = mix(tip, wc, white * (1 - tail)), mix(und, np.array(wc) * 0.72, white * (1 - tail))
		tip, und = mix(tip, black, sock), mix(und, np.array(black) * 0.6, sock)
		tip, und = mix(tip, ec, end * tail), mix(und, np.array(ec) * 0.65, end * tail)
		eb = ear * (1 - inn) * (sstep(0.05, 0.5, (y - HY) / el) if sid == "fox" else 1.0)
		tip, und = mix(tip, back, eb), mix(und, np.array(back) * 0.6, eb)
		tuft = 0.5 + 0.5 * sstep(0.35, 0.65, S.flow_hair(f, p, n, flow, 0.03, 0.003, 21))
		skinc = np.array(lining)[None] * (0.52 + 0.48 * tuft)[:, None]
		tip, und = mix(tip, skinc, inn), mix(und, skinc * 0.7, inn)
		if sid != "arctic_fox":   # the dark tear line from the eye to the lip
			g = np.abs(hx - (0.0215 + (hz + 0.045) * 0.20)) + np.abs(hy - (0.002 + (hz + 0.045) * 0.24)) * 0.6
			tear = head * sstep(0.0075, 0.002, g) * sstep(-0.043, -0.050, hz) * sstep(-0.030 - 0.062 * mz, -0.026 - 0.05 * mz, hz)
			tip, und = mix(tip, (0.30, 0.17, 0.10), tear * 0.65), mix(und, (0.2, 0.11, 0.07), tear * 0.65)
		short = np.clip(head * 0.9 + legs + ear, 0, 1)
		a, ha = coat(c, flow, 0.022, 0.0019, tip, und, 1.3)
		b, hb = coat(c, flow, 0.011, 0.0013, tip, mix(und, tip, 0.45), 0.8)
		rgb, h = mix(a, b, short), ha * (1 - short) + hb * short
		rgb = rgb * (0.88 + 0.24 * fbm(p, 30, 8))[:, None]
		# Eye rims, nose, the line of the mouth, claws.
		ec0 = np.array((0.0222, 0.0066, -0.0372))
		q = np.stack([hx, hy, hz], -1) - ec0
		slant = np.linalg.norm(q / np.array((1, 0.80, 1.35)), axis=1)
		rgb = mix(rgb, (0.06, 0.045, 0.04), sstep(0.0098, 0.0080, slant) * 0.95)
		no = np.linalg.norm(np.stack([hx, hy + 0.0135, hz - nz + 0.0095], -1) / (0.0078, 0.0064, 0.0068), axis=1)
		nose = sstep(1.18, 0.98, no)
		rgb = mix(rgb, (0.055, 0.045, 0.045), nose)
		mouth = head * sstep(0.0014, 0.0004, np.abs(hy + 0.0262 + (hz - nz) * 0.02)) * sstep(-0.036, -0.044, hz) * sstep(0.3, -0.1, up)
		rgb = mix(rgb, (0.10, 0.07, 0.065), mouth * 0.8)
		cl = sstep(0.006, 0.003, y) * sstep(-0.3, -0.7, n[:, 2])
		rgb = mix(rgb, (0.11, 0.09, 0.08), cl * 0.8)
		return rgb, np.ones(len(p)), h * (1 - nose) - 0.0008 * mouth

	iris = {"fox": (0.40, 0.22, 0.06), "fennec": (0.13, 0.07, 0.035), "arctic_fox": (0.24, 0.14, 0.06)}[sid]

	def eye(c):
		v = c["u"]
		a = -v[:, 2]
		rgb = mix(fill(v, iris), np.array(iris) * 0.45, sstep(0.86, 0.62, a))
		pu = np.hypot(v[:, 0] * 1.7, v[:, 1] * 0.8)
		rgb = mix(rgb, (0.015, 0.012, 0.01), sstep(0.52, 0.42, pu) * (a > 0))
		return mix(rgb, (0.04, 0.03, 0.028), sstep(0.62, 0.45, a))
	r = 0.0070 if sid != "fennec" else 0.0082
	eyes = [{"c": hd(0.0204 * x, 0.0064, -0.0360), "r": (r * hs,) * 3, "turn": (5, -44 * x, 0), "part": S.HEAD, "segs": 14, "rings": 9} for x in (1, -1)]
	nosec = hd(0, -0.0135, nz - 0.0095)
	sh.append(Ell(nosec, (0.0074 * hs, 0.0062 * hs, 0.0062 * hs), (-10, 0, 0), S.HEAD, 0.0025))
	return {"id": sid, "rig": "fox", "actions": ["Eating", "Gallop", "Idle", "Sit", "Sleep", "Walk"], "shapes": sh, "voxel": 0.0024, "tris": 6200, "tex": 1024, "reach": 0.05,
		"eyes": eyes, "skin": skin, "eye": eye, "joints": {}, "limit": {"thigh": 48}, "bind": [("ear1", "ear.R", 0.02), ("ear-1", "ear.L", 0.02)],
		"focus": lambda p: np.where((p[:, 2] < -0.265) & (p[:, 1] > 0.37), 2.0, 1.0)}


SPECS = {k: (lambda k=k: canid(k)) for k in KIND}
