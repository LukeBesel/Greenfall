"""Round 3 space shots: every shot's numbers in one place (no bpy): length, camera, the ark's state over time, debris,
meteors and the drawn effects. Ark frame, metres: nose +Y, up +Z, the planet straight down (-Z), 300 km below.
render3.py renders a shot's foreground with these, plate3.py its planet, comp3.py puts the frame together.

Story (docs/ext/opening_round3.md): 03 calm; 06 the storm arrives, the alarm comes on; 07 the engine block is hit at
0.25 s and the dome on the music's hit at 0.5 s; 10 the pod is let go under the burning ship; 11 the ark sails on."""
import math
import numpy as np
import fx3
from fx3 import norm, smooth, ease_out, wob, look_at, alarm_pulse

FPS = 24
_el, _az = math.radians(20), math.radians(50)
SUN = norm((-math.cos(_el) * math.sin(_az), math.cos(_el) * math.cos(_az), math.sin(_el)))      # low, ahead and to port
DOWN = np.array([0.0, 0.0, -1.0])
MV = norm((0.45, 0.35, -0.82))                            # the storm's heading: down out of the sky from port and astern (it crosses both storm shots' frames)
NOZ = [np.array(p) for p in ((3.0, -18.23, 4.9), (-3.0, -18.23, 4.9), (9.6, -18.23, 1.7), (-9.6, -18.23, 1.7), (0.0, -19.75, 2.6))]
LEAK = np.array([7.3, 4.5, -1.5]); LEAK_OUT = norm((0.90, 0.30, -0.10))      # a split seam in the starboard flank under the dome: the garden's air finds it too
P_ENG = np.array([3.0, -15.6, 6.15])                      # where the engine block is hit: the top of the upper starboard nacelle
BREACH = np.array([2.25, 5.55, 7.95]); BREACH_OUT = norm((0.59, 0.12, 0.80))
RACK_Y = [8.5 - 2.7 * k for k in range(6)]
POD_Z = -5.9 - 2.26


def lerp(a, b, k):
	return np.asarray(a, np.float64) * (1 - k) + np.asarray(b, np.float64) * k


def debris_burst(seed, n, at, t0, speed, bias, kinds, smin, smax):
	rng = np.random.default_rng(seed); out = []
	for i in range(n):
		g = rng.normal(0, 1, 3); g = norm(norm(g) + np.asarray(bias) * 0.9)
		s = smin + (smax - smin) * rng.random() ** 2.2
		out.append({"t0": t0, "p": np.asarray(at, np.float64) + rng.normal(0, 0.25, 3), "v": g * speed * (0.2 + rng.random() ** 1.6) / (0.6 + s),
			"axis": norm(rng.normal(0, 1, 3)), "rate": rng.uniform(1.5, 9.0), "size": (s, s * rng.uniform(0.4, 0.9), s * rng.uniform(0.08, 0.35)),
			"kind": kinds[i % len(kinds)], "rot0": rng.uniform(0, 6.3)})
	return out


class Shot:
	SUN = SUN; DOWN = DOWN
	sun_e, shine_e, fill_e = 6.0, 1.2, 0.12
	spp = 8
	pods = None; debris = []; plate = None; drift = math.radians(0.22); garden = True; stars = 0.30
	ALT = 300.0
	expo = 1.0

	def t(self, f): return f / FPS
	def fov(self, t): return 40.0
	def state(self, t): return {}
	def fx(self, C, t): pass
	def loose_pod(self, t): return None
	def meteor_light(self, t, meteors, gain=5.0e4):
		"""The brightest meteor near the ship as a lamp: (pos, watts, colour) or None."""
		best = None
		for m in meteors:
			if t < m["tq"] - m.get("T", 2.0) or (m.get("hit") and t > m["tq"]) or t > m["tq"] + m.get("T2", 2.0): continue
			p = fx3.meteor_pos(m, t); d = np.linalg.norm(p - np.array([0, -2, 2]))
			if d > 90: continue
			w = gain * m.get("size", 1.0) / (1 + (d / 40.0) ** 2)
			if best is None or w > best[1]: best = (tuple(p), w, (1.0, 0.62, 0.34))
		return best


def flash_light(t, hits):
	"""hits: [(time, position, watts)]. The lamp of the latest flash still alight."""
	best = None
	for th, p, w in hits:
		a = t - th
		if 0 <= a < 0.4:
			e = w * math.exp(-a / 0.055)
			if best is None or e > best[1]: best = (tuple(np.asarray(p) + np.array([1.0, -1.5, 2.8])), e, (1.0, 0.86, 0.70))
	return best


def pick(a, b):
	if a is None: return b
	if b is None: return a
	return a if a[1] >= b[1] else b


# ------------------------------------------------------------------ 03 ARK: calm
class S03(Shot):
	id = "03_ark"; NF = 182; DUR = 182 / FPS
	plate = {"margin": 12.0}
	spp = 6

	def fov(self, t): return 34.0 - 2.0 * smooth(t / self.DUR)

	def camera(self, t):
		u = t / self.DUR; k = 0.35 * u + 0.65 * smooth(u)       # already moving at the cut, easing a little
		pos = lerp((39.0, 43.0, 13.5), (36.0, 12.0, 10.5), k)
		tgt = lerp((0.0, 5.0, 2.0), (0.0, -3.5, 2.6), k)
		return look_at(pos, tgt, yaw=math.radians(0.04) * wob(t, 1.0, 0.25), pitch=math.radians(0.04) * wob(t, 4.0, 0.21))

	def state(self, t):
		return dict(power=1.0, alarm=0.0, thrust=1.0 + 0.03 * wob(t, 2.0, 1.3), garden=1.0)


# ------------------------------------------------------------------ 06 STORM
class S06(Shot):
	id = "06_storm"; NF = 139; DUR = 139 / FPS
	plate = {"margin": 14.0}
	T_WING = 1.95; T_PORT = 3.55; T_ALARM = 2.25
	P_WING = np.array([24.6, -8.5, -0.75]); P_PORT = np.array([-14.0, -6.0, 0.62])

	def __init__(self):
		rng = np.random.default_rng(61)
		ms = []
		# near: they rake through the ship's own space, a few between the ship and the lens
		for n in range(15):
			tq = 0.25 + n * 0.37 + rng.uniform(-0.12, 0.12)
			near = n % 4 == 1
			q = np.array([rng.uniform(-50, 28), rng.uniform(-45, 40), rng.uniform(-8, 24)])
			if near: q = np.array([rng.uniform(16, 32), rng.uniform(-30, -10), rng.uniform(3, 12)])
			ms.append({"q": q, "tq": tq, "v": MV * rng.uniform(120, 180), "size": rng.uniform(0.6, 1.0) * (1.25 if near else 1.0), "T": 1.6, "T2": 1.6, "seed": 100 + n})
		# the body of the storm, a few hundred metres off on the far side
		for n in range(26):
			q = np.array([rng.uniform(-420, -90), rng.uniform(-60, 260), rng.uniform(-80, 110)])
			ms.append({"q": q, "tq": rng.uniform(-0.3, 6.2), "v": MV * rng.uniform(150, 240), "size": rng.uniform(1.2, 2.6), "T": 2.2, "T2": 2.2, "seed": 300 + n})
		# and far below, the ones that reach the air: thin slow scratches of light over the planet
		for n in range(12):
			q = np.array([rng.uniform(-5000, -700), rng.uniform(300, 4500), rng.uniform(-2600, -700)])
			ms.append({"q": q, "tq": rng.uniform(0.0, 6.0), "v": MV * rng.uniform(420, 700), "size": rng.uniform(9, 16), "T": 1.4, "T2": 0.9, "seed": 400 + n})
		ms.append({"q": self.P_WING, "tq": self.T_WING, "v": MV * 200.0, "size": 1.0, "hit": True, "T": 1.6, "seed": 77})
		ms.append({"q": self.P_PORT, "tq": self.T_PORT, "v": MV * 210.0, "size": 1.1, "hit": True, "T": 1.6, "seed": 78})
		# the two that will find the engines and the dome in the next shot are already on their way at the cut
		ms.append({"q": P_ENG, "tq": self.DUR + 0.25, "v": MV * 230.0, "size": 1.5, "T": 1.0, "T2": 0.0, "seed": 79})
		ms.append({"q": BREACH, "tq": self.DUR + 0.5, "v": MV * 220.0, "size": 1.3, "T": 1.0, "T2": 0.0, "seed": 80})
		self.meteors = ms
		self.debris = (debris_burst(5, 14, self.P_WING, self.T_WING, 14.0, (0.4, -0.5, -0.5), ("hull", "hull", "dark"), 0.12, 0.6)
			+ debris_burst(6, 12, self.P_PORT, self.T_PORT, 12.0, (0.2, -0.4, 0.6), ("hull", "dark"), 0.12, 0.5))
		self.hits = [(self.T_WING, self.P_WING, 1.2e5), (self.T_PORT, self.P_PORT, 1.2e5)]

	def fov(self, t): return 44.0 - 2.0 * smooth(t / self.DUR)

	def trauma(self, t):
		k = 0.0
		for th, a in ((self.T_WING, 0.8), (self.T_PORT, 0.7)):
			if t >= th: k += a * math.exp(-(t - th) / 0.45)
		for m in self.meteors[:15]:                         # a close pass rattles the lens a little
			if m["size"] > 1.05: k += 0.25 * math.exp(-((t - m["tq"]) / 0.12) ** 2)
		return min(k, 1.0)

	def camera(self, t):
		u = t / self.DUR; k = 0.4 * u + 0.6 * smooth(u)
		pos = lerp((50.0, -32.0, 13.5), (44.5, -28.0, 12.0), k)
		tgt = lerp((-3.0, -1.0, 1.0), (-1.0, -2.0, 1.5), k)
		tr = self.trauma(t) ** 1.5; hh = math.radians(0.10)
		return look_at(pos, tgt, yaw=hh * wob(t, 1.0, 0.5) + math.radians(0.5) * tr * wob(t, 7.0, 9.0), pitch=hh * wob(t, 4.0, 0.42) + math.radians(0.4) * tr * wob(t, 11.0, 11.0),
			roll=math.radians(0.3) * tr * wob(t, 3.0, 7.0))

	def state(self, t):
		power = 1.0
		for th in (self.T_WING, self.T_PORT):
			if t >= th: power = min(power, 0.86 + 0.14 * min(1.0, (t - th) / 0.6) - 0.5 * math.exp(-(t - th) / 0.07))      # the lights dip on a hit
		fl = pick(flash_light(t, self.hits), self.meteor_light(t, self.meteors))
		return dict(power=max(0.2, power), alarm=alarm_pulse(t, self.T_ALARM), thrust=1.0 + 0.03 * wob(t, 2.0, 1.3), garden=1.0, flash=fl)

	def fx(self, C, t):
		for m in self.meteors: fx3.meteor(C, t, m)
		fx3.burst(C, t, self.P_WING, self.T_WING, 31, n=45, speed=26.0, life=0.9, size=0.7, bias=(0.5, -0.6, -0.4))
		fx3.burst(C, t, self.P_PORT, self.T_PORT, 32, n=40, speed=24.0, life=0.9, size=0.7, bias=(0.3, -0.5, 0.6))
		# what a hit leaves: a short puff of grey dust that thins as it drifts
		for th, p, sd in ((self.T_WING, self.P_WING, 41), (self.T_PORT, self.P_PORT, 42)):
			if t > th:
				fx3.smoke_fire(C, t, p, (0.3, -0.7, 0.3), th, sd, size=0.7, rate=10.0, life=2.2, speed=2.5, fire=0.35 * math.exp(-(t - th) / 0.6), smoke=1.0, stop=th + 1.0)


# ------------------------------------------------------------------ 07 HIT
class S07(Shot):
	id = "07_hit"; NF = 70; DUR = 70 / FPS
	plate = {"margin": 14.0}
	T_ENG = 0.25; T_DOME = 0.5

	def __init__(self):
		rng = np.random.default_rng(71)
		ms = [{"q": P_ENG, "tq": self.T_ENG, "v": MV * 230.0, "size": 1.5, "hit": True, "T": 1.0, "seed": 79},
			{"q": BREACH, "tq": self.T_DOME, "v": MV * 220.0, "size": 1.3, "hit": True, "T": 1.0, "seed": 80}]
		for n in range(7):
			ms.append({"q": np.array([rng.uniform(-60, 10), rng.uniform(0, 70), rng.uniform(-10, 25)]), "tq": rng.uniform(0.6, 3.0), "v": MV * rng.uniform(150, 220),
				"size": rng.uniform(0.5, 1.0), "T": 1.6, "T2": 1.6, "seed": 200 + n})
		for n in range(14):
			ms.append({"q": np.array([rng.uniform(-400, -80), rng.uniform(40, 400), rng.uniform(-80, 110)]), "tq": rng.uniform(-0.3, 3.2), "v": MV * rng.uniform(150, 240),
				"size": rng.uniform(1.2, 2.6), "T": 2.2, "T2": 2.2, "seed": 240 + n})
		self.meteors = ms
		self.debris = (debris_burst(7, 30, P_ENG, self.T_ENG, 17.0, (0.25, -0.5, 0.75), ("hull", "dark", "hull", "steel"), 0.10, 0.5)
			+ debris_burst(8, 26, BREACH, self.T_DOME + 0.02, 13.0, BREACH_OUT, ("glass", "glass", "glass", "steel"), 0.08, 0.5))
		self.hits = [(self.T_ENG, P_ENG, 2.2e5), (self.T_DOME, BREACH, 1.5e5)]

	def fov(self, t): return 42.0 - 2.0 * ease_out(t / self.DUR)

	def trauma(self, t):
		k = 0.0
		for th, a in ((self.T_ENG, 0.9), (self.T_DOME, 1.0)):
			if t >= th: k += a * math.exp(-(t - th) / 0.5)
		return min(k, 1.0)

	def camera(self, t):
		k = ease_out(t / self.DUR)
		pos = lerp((17.0, -36.0, 15.0), (15.6, -33.2, 14.0), k)
		tgt = lerp((1.0, -3.0, 4.2), (1.2, -3.6, 4.0), k)
		tr = self.trauma(t) ** 1.5; hh = math.radians(0.12)
		return look_at(pos, tgt, yaw=hh * wob(t, 1.0, 0.5) + math.radians(0.75) * tr * wob(t, 7.0, 9.0), pitch=hh * wob(t, 4.0, 0.42) + math.radians(0.6) * tr * wob(t, 11.0, 11.0),
			roll=math.radians(0.5) * tr * wob(t, 3.0, 7.0))

	def state(self, t):
		a = t - self.T_ENG; b = t - self.T_DOME
		thrust = 1.0 + 0.03 * wob(t, 2.0, 1.3)
		fire = 0.0; power = 0.88; garden = 1.0
		if a >= 0:
			thrust = max(0.0, 1.0 - a / 0.40) * (0.45 + 0.55 * (math.sin(a * 95.0) > -0.2))             # sputters and dies
			fire = (1.0 + 1.3 * math.exp(-a / 0.25)) * (0.82 + 0.18 * wob(t, 3.0, 7.0))
			power = 0.55 + 0.1 * min(1.0, a / 0.5) - 0.45 * math.exp(-a / 0.06)
		if b >= 0:
			power = 0.42 - 0.35 * math.exp(-b / 0.08) + 0.06 * wob(t, 9.0, 5.0)
			garden = 0.30 + 0.25 * (math.sin(b * 37.0) > 0.3) * math.exp(-b / 0.8)
		fl = pick(flash_light(t, self.hits), self.meteor_light(t, self.meteors))
		return dict(power=max(0.05, power), alarm=alarm_pulse(t + 0.45), thrust=thrust, breach=b >= 0.02, craze=1.0 if b >= 0.02 else 0.0, fire=fire, garden=garden, flash=fl, fire_at=tuple(P_ENG + np.array([0.5, -1.5, 1.6])))

	def fx(self, C, t):
		for m in self.meteors: fx3.meteor(C, t, m)
		fx3.burst(C, t, P_ENG, self.T_ENG, 33, n=60, speed=30.0, life=1.1, size=1.5, bias=(0.2, -0.5, 0.7))
		fx3.burst(C, t, BREACH, self.T_DOME, 34, n=40, speed=22.0, life=0.8, size=1.1, bias=BREACH_OUT, col_k=0.8)
		fx3.smoke_fire(C, t, P_ENG + np.array([0, -0.4, 0.3]), (0.12, -1.0, 0.45), self.T_ENG, 51, size=1.15, rate=16.0, life=3.2, speed=3.4, fire=1.0)
		fx3.smoke_fire(C, t, NOZ[0] + np.array([0, -0.6, 0]), (0.05, -1.0, 0.1), self.T_ENG + 0.12, 55, size=0.8, rate=10.0, life=2.6, speed=4.0, fire=0.7)
		fx3.smoke_fire(C, t, NOZ[4] + np.array([0, -0.6, 0]), (0.0, -1.0, 0.0), self.T_ENG + 0.3, 58, size=0.9, rate=9.0, life=2.6, speed=3.5, fire=0.45)
		fx3.vent(C, t, BREACH, BREACH_OUT, self.T_DOME + 0.03, 61, size=1.0)


def tilt_frame(pitch_deg):
	"""The ark nose-up by pitch_deg (no engines to hold it level): the planet's 'down' and the sun, in the ark's frame."""
	p = math.radians(pitch_deg)
	up = np.array([0.0, math.sin(p), math.cos(p)]); fwd_h = np.array([0.0, math.cos(p), -math.sin(p)]); left = np.array([-1.0, 0.0, 0.0])
	return -up, norm(math.cos(_el) * (math.cos(_az) * fwd_h + math.sin(_az) * left) + math.sin(_el) * up)


def euler_mat(rx, ry, rz):
	cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
	X = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]); Y = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]); Z = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
	return Z @ Y @ X


def wounded(t, seed=0.0):
	"""The ark's state after the storm: engines dead and burning, the dome open, few lights, the alarm."""
	return dict(power=0.34 + 0.06 * wob(t, 9.0 + seed, 5.0) - 0.25 * (wob(t, 2.0 + seed, 1.7) > 0.72), alarm=alarm_pulse(t + 0.3 + seed), thrust=0.0, breach=True, craze=1.0,
		fire=0.95 + 0.25 * wob(t, 3.0 + seed, 7.0), garden=0.28 + 0.2 * (wob(t, 5.0 + seed, 3.1) > 0.5))


# ------------------------------------------------------------------ 10 RELEASE: under the keel, looking aft
class S10(Shot):
	id = "10_release"; NF = 139; DUR = 139 / FPS
	spp = 6
	DOWN, SUN = tilt_frame(15.0)
	plate = {"margin": 12.0, "twist": 200.0}              # the coast and the sea astern (round 2's keel shot looked ahead at them)
	pods = {"rack": [0, 1, 3, 4, 5], "loose": True, "jaws": True}
	K = 2; T_REL = 1.1
	AWAY = norm((0.12, -0.90, -0.42))
	FIRE_AT = NOZ[2] + np.array([0.0, 0.3, -1.1])
	shine_e = 1.6

	def __init__(self):
		rng = np.random.default_rng(101)
		self.debris = []
		for i in range(9):                                   # shards of the dome, long clear of the ship, falling past
			v = self.DOWN * rng.uniform(0.5, 1.4) + rng.normal(0, 0.25, 3) + np.array([0, -0.5, 0])
			p = np.array([rng.uniform(-5, 12), rng.uniform(-10, 12), rng.uniform(-10, -3)])
			s = rng.uniform(0.08, 0.3)
			self.debris.append({"t0": -20.0, "p": p - v * (20.0 + rng.uniform(0, 5.8)), "v": v, "axis": norm(rng.normal(0, 1, 3)), "rate": rng.uniform(0.6, 3.0),
				"size": (s, s * rng.uniform(0.4, 0.9), s * 0.12), "kind": ("glass", "glass", "hull")[i % 3], "rot0": rng.uniform(0, 6.3)})
		n = 26
		self.leaf_p = np.stack([rng.uniform(-4, 11, n), rng.uniform(-2, 16, n), rng.uniform(-11, -4, n)], 1)
		self.leaf_v = (self.DOWN[None] * rng.uniform(0.3, 1.1, (n, 1)) + rng.normal(0, 0.22, (n, 3)) + np.array([[0.1, -0.6, 0.0]]))
		self.leaf_u = rng.random((n, 4))

	def fov(self, t): return 46.0 + 2.0 * smooth(t / self.DUR)

	def grade_bg(self, rgb, t):
		"""This lens looks down at the sea astern, which the plate has dark olive: warmed toward the brown of shots 6 and 7."""
		return rgb * np.array([1.22, 1.0, 0.78], np.float32)

	def clamp_open(self, t):
		x = (t - self.T_REL) / 0.30
		if x <= 0: return 0.0
		if x >= 3: return 1.0
		return 1 - math.exp(-4.2 * x) * math.cos(5.5 * x)

	def jaw_open(self, t, k): return self.clamp_open(t) if k == self.K else 0.0

	def pod_state(self, t):
		tr = max(0.0, t - self.T_REL - 0.12)
		TK = 0.9
		te = min(tr, TK); tl = max(0.0, tr - TK)
		drop = 0.5 * 1.5 * te * te * (te / (te + 0.25) if te > 0 else 0) + (1.5 * TK) * tl      # pushed off, then coasting
		far = 0.50 * max(0.0, tr - 0.7) ** 3                 # about 30 m off at the cut: small, still a pod
		return np.array([0.0, 0.0, -drop]) + self.AWAY * far, np.array([1.7 * tr, -1.1 * tr, 3.2 * tr])

	def loose_pod(self, t):
		off, rot = self.pod_state(t)
		M = np.eye(4)
		M[:3, :3] = euler_mat(math.radians(rot[0]), math.radians(rot[1]), math.radians(90 + rot[2]))
		M[:3, 3] = np.array([0.0, RACK_Y[self.K], POD_Z]) + off
		return M

	def camera(self, t):
		u = t / self.DUR; k = 0.4 * u + 0.6 * smooth(u)
		pos = lerp((5.0, 12.2, -7.0), (5.5, 12.9, -7.3), k)
		tr = max(0.0, t - self.T_REL - 0.12)
		follow = smooth(tr / 2.6) ** 1.1
		tgt = np.array([0.9, -6.0, -6.3 - 3.4 * follow])
		hh = math.radians(0.10)
		sh = 0.25 * math.exp(-max(0.0, t - self.T_REL) / 0.3) * (t >= self.T_REL)        # the clamp's clunk
		return look_at(pos, tgt, yaw=hh * wob(t, 1.0, 0.5) + math.radians(0.3) * sh * wob(t, 7.0, 9.0), pitch=hh * wob(t, 4.0, 0.42) + math.radians(0.3) * sh * wob(t, 11.0, 11.0))

	def state(self, t):
		d = wounded(t); d["fire_at"] = tuple(self.FIRE_AT + np.array([0, -1.0, -0.8])); d["fire"] *= 0.8
		return d

	# the alarm under the keel: red lamps down both sides of the rack (the ark's own keel lamps sit inside the pods' tops)
	RED_AT = ((2.6, 7.2, -6.5), (2.6, 1.8, -6.5), (2.6, -3.6, -6.5), (-2.6, 4.5, -6.5), (-2.6, -1.0, -6.5), (3.4, 12.5, -6.2))
	RED_W = 400.0

	def build(self, O, sc, pods):
		import bpy
		out = []
		for i, p in enumerate(S10.RED_AT):
			ld = bpy.data.lights.new("keel_red%d" % i, 'POINT'); ld.energy = 0.0; ld.color = (1.0, 0.06, 0.03); ld.shadow_soft_size = 0.3
			lo = bpy.data.objects.new("keel_red%d" % i, ld); sc.collection.objects.link(lo); lo.location = p
			out.append(lo)
		return out

	def animate(self, lamps, t, sc):
		a = alarm_pulse(t + 0.3)
		for lo in lamps: lo.data.energy = 30.0 + self.RED_W * a          # never quite dark between the beats

	SMOKE_DIR = norm((0.55, -0.50, -0.62))                    # the smoke streams down and to starboard, into the open sky under the wing
	VENT_AT = np.array([6.45, -2.4, -3.4]); VENT_OUT = norm((0.02, -0.30, -0.95))      # a second split seam, in the starboard chine: the only one this lens can see

	def fx(self, C, t):
		fx3.smoke_fire(C, t, self.FIRE_AT, self.SMOKE_DIR, -8.0, 151, size=0.72, rate=24.0, life=5.0, speed=6.5, fire=2.2, lit=(0.20, 0.55))
		fx3.smoke_fire(C, t, NOZ[4] + np.array([0, -0.6, -0.6]), (0.25, -0.8, -0.5), -8.0, 155, size=0.9, rate=12.0, life=4.4, speed=4.0, fire=0.9, lit=(0.2, 0.55))
		fx3.vent(C, t, self.VENT_AT, self.VENT_OUT, -8.0, 265, size=0.6, k=0.45, leaf=0.6, near=True, air=0.9)
		a = t - self.T_REL                                    # the clamp lets go: a small breath of gas, no bang
		if 0 <= a < 0.9:
			rng = np.random.default_rng(5)
			g = rng.normal(0, 1, (10, 3)); g[:, 2] = -abs(g[:, 2]) * 0.3
			P = np.array([[0.0, RACK_Y[self.K], -6.1]]) + g * 0.15 + g * 1.8 * (1 - math.exp(-a * 3.0)) / 1.5
			C.puffs(P, 0.18 + 0.9 * a, (0.8, 0.84, 0.88), 0.22 * (1 - a / 0.9) ** 1.5, lit=(0.5, 0.8), seed=3)
		# leaves that left the dome a while ago, drifting down past the keel
		P = self.leaf_p + self.leaf_v * t
		C.late.append(("leaves2", P, 0.030 + 0.030 * self.leaf_u[:, 3], self.leaf_u[:, 2], np.ones(len(P)), t * (2 + 5 * self.leaf_u[:, 0]) + self.leaf_u[:, 1] * 6.3, 1.7))


# ------------------------------------------------------------------ 11 APART: beside the falling pod, looking back up
class S11(Shot):
	id = "11_apart"; NF = 120; DUR = 120 / FPS
	spp = 6
	DOWN, SUN = tilt_frame(15.0)
	pods = {"rack": [0, 1, 3, 4, 5], "loose": True}
	OUT = norm((0.34, -0.52, -0.78))                       # where the pod has gone from the ark: down, aft, a little to starboard
	shine_e = 1.9; fill_e = 0.2
	stars = 0.34
	POD_YAW = 2.2

	def fov(self, t): return 48.0 - 4.0 * smooth(t / self.DUR)

	def dist(self, t): return 24.0 + 7.0 * t + 4.4 * t * t

	def base_cam(self, t):
		pos = np.array([0.0, -3.0, -2.0]) + self.OUT * self.dist(t)
		u = smooth(t / self.DUR)
		tgt = np.array([0.0, -3.0 - 4.0 * u, -1.0])
		return look_at(pos, tgt, yaw=math.radians(-2.0 - 6.5 * u), pitch=math.radians(1.5 - 6.5 * u))

	def camera(self, t):
		pos, R = self.base_cam(t)
		hh = math.radians(0.16)
		y, p = hh * wob(t, 1.0, 0.45), hh * wob(t, 4.0, 0.38)
		f = norm(-R[:, 2] + R[:, 0] * y + R[:, 1] * p); r = norm(np.cross(f, R[:, 1])); u = np.cross(r, f)
		return pos, np.stack([r, u, -f], axis=1)

	def loose_pod(self, t):
		pos, R = self.base_cam(t)
		r, u, f = R[:, 0], R[:, 1], -R[:, 2]
		root = pos + r * (-1.75 + 0.10 * t) + u * (-1.95 - 0.03 * t) + f * (4.4 + 0.16 * t)
		rock = 0.10 * math.sin(t * 0.9) - 0.05
		z = norm(u * 0.88 + f * 0.36 + r * (0.22 + rock))
		ya = self.POD_YAW + 0.10 * t
		ref = r * math.cos(ya) + f * math.sin(ya)
		x = norm(ref - z * np.dot(ref, z)); y = np.cross(z, x)
		M = np.eye(4); M[:3, 0], M[:3, 1], M[:3, 2], M[:3, 3] = x, y, z, root
		return M

	def state(self, t):
		return wounded(t, 2.0)

	# shot 10's red lamps down the rack, so the keel is as red here as it was a moment ago
	def build(self, O, sc, pods): return S10.build(self, O, sc, pods)

	def animate(self, lamps, t, sc):
		a = alarm_pulse(t + 0.3 + 2.0)
		for lo in lamps: lo.data.energy = 30.0 + S10.RED_W * a

	def fx(self, C, t):
		k = 1.5
		L = (0.24, 0.60)                                       # the planet lights the smoke from below, on the lens's side
		fx3.smoke_fire(C, t, P_ENG + np.array([0, -0.4, 0.3]), (0.1, -1.0, 0.35), -8.0, 251, size=1.1 * k, rate=12.0, life=4.2, speed=2.6, fire=0.9, lit=L)
		fx3.smoke_fire(C, t, NOZ[0] + np.array([0, -0.6, 0]), (0.05, -1.0, 0.0), -8.0, 255, size=0.8 * k, rate=9.0, life=3.6, speed=2.8, fire=0.8, lit=L)
		fx3.smoke_fire(C, t, NOZ[2] + np.array([0, -0.6, 0]), (0.05, -1.0, -0.1), -8.0, 257, size=0.8 * k, rate=9.0, life=3.6, speed=2.8, fire=0.8, lit=L)
		fx3.smoke_fire(C, t, NOZ[4] + np.array([0, -0.6, 0]), (0.0, -1.0, 0.0), -8.0, 258, size=0.9 * k, rate=9.0, life=3.8, speed=2.6, fire=0.6, lit=L)
		fx3.vent(C, t, BREACH, BREACH_OUT, -8.0, 261, size=1.3, k=0.8)
		fx3.vent(C, t, LEAK, LEAK_OUT, -8.0, 265, size=1.1, k=0.9, near=True)
		fx3.vent(C, t, S10.VENT_AT, S10.VENT_OUT, -8.0, 267, size=1.0, k=0.8, near=True)      # the seam shot 10 looks at


# ------------------------------------------------------------------ 12 REENTRY: the pod burns into the air
class S12(Shot):
	id = "12_reentry"; NF = 108; DUR = 108 / FPS
	no_ark = True
	ALT = 105.0
	plate = {"margin": 16.0, "haze": 0.9}
	pods = {"rack": [], "loose": True}
	V = norm((0.0, 0.955, -0.297))                         # shallow: mostly along the orbit, sinking
	drift = math.radians(2.4)                               # the cloud tops, 95 km down, sliding by
	sun_e, shine_e, fill_e = 5.0, 1.3, 0.25
	stars = 0.26
	DIP = 0.6                                               # seconds of dip to warm off-white at the end (the game's fade_col); 0 = none

	def fov(self, t): return 40.0 - 2.0 * smooth(t / self.DUR)

	def plate_gain(self, t): return 0.58 - 0.26 * self.heat(t)      # the lens stops down as the fire grows

	def grade_bg(self, rgb, t):
		"""The air below goes greyer and a little cool beside the fire, so the fire is the only strong colour."""
		lum = rgb @ np.array([0.25, 0.65, 0.10], np.float32)
		return (rgb * 0.62 + lum[..., None] * 0.38) * np.array([0.93, 0.98, 1.09], np.float32)

	def heat(self, t):
		x = min(max((t - 0.35) / 3.1, 0.0), 1.0)
		return 0.07 + 0.93 * (x * x * (3 - 2 * x)) ** 1.15

	def pod_axes(self, t):
		k = self.heat(t)
		z = -self.V
		x0 = norm(np.cross(z, (0, 0, 1.0))); y0 = np.cross(z, x0)
		wb = math.radians(4.0 + 4.0 * k)
		z = norm(z + x0 * wb * math.cos(t * 1.9) + y0 * wb * math.sin(t * 1.9) + y0 * math.radians(-10.0))       # trimmed a little, coning slowly
		sp = 0.6 + 0.45 * t
		x = norm(x0 * math.cos(sp) + y0 * math.sin(sp)); x = norm(x - z * np.dot(x, z)); y = np.cross(z, x)
		return x, y, z

	def pod_root(self, t):
		k = self.heat(t)
		return np.array([0.0, 0.0, 0.0]) + 0.05 * k * np.array([wob(t, 1.0, 6.0), 0.0, wob(t, 2.0, 7.3)])      # buffeting

	def loose_pod(self, t):
		x, y, z = self.pod_axes(t)
		M = np.eye(4); M[:3, 0], M[:3, 1], M[:3, 2], M[:3, 3] = x, y, z, self.pod_root(t) - z * 1.1
		return M

	def camera(self, t):
		u = t / self.DUR; k = self.heat(t)
		pos = self.V * (5.6 - 0.9 * u) + np.array([5.0 - 0.5 * u, 0.0, 4.3 + 0.3 * u])
		tgt = -self.V * (1.1 + 0.6 * u) + np.array([0.0, 0.0, 0.1])
		tr = 0.25 + 0.75 * k
		return look_at(pos, tgt, yaw=math.radians(0.28) * tr * wob(t, 7.0, 8.0) + math.radians(0.12) * wob(t, 1.0, 0.6),
			pitch=math.radians(0.24) * tr * wob(t, 11.0, 9.5) + math.radians(0.10) * wob(t, 4.0, 0.5), roll=math.radians(0.25) * tr * wob(t, 3.0, 5.0))

	def build(self, O, sc, pods):
		import reentry3
		return reentry3.build(sc, pods["loose"])

	def animate(self, h, t, sc):
		import reentry3
		reentry3.animate(h, self.heat(t) * (1.0 + 0.06 * wob(t, 9.0, 2.3)), t)

	def fx(self, C, t):
		k = self.heat(t)
		x, y, z = self.pod_axes(t); root = self.pod_root(t) - z * 1.1
		back = -self.V
		# the wake's body: one smooth tapering plume behind the pod (many soft glows along it), gold at the pod, dull red far back
		n = 60
		sj = (np.arange(n) + (t * 9.0) % 1.0) * 0.55
		wig = np.stack([np.sin(sj * 0.9 + t * 7.0), np.cos(sj * 0.7 + t * 5.3), np.sin(sj * 1.3 + t * 6.1)], 1) * (0.02 + 0.03 * sj)[:, None]
		P = (root + z * 0.9)[None] + back[None] * sj[:, None] + wig
		hk = np.exp(-sj / 7.0)
		C.puffs(P, 0.95 + 0.085 * sj, fx3.blackbody(0.25 + 0.6 * hk) * 1.0 * k ** 1.5, 0.75 * np.exp(-sj / 16.0), add=True, plain=True, seed=7, soft=1.5)
		# filaments of hot gas torn off the shield's rim, streaming back
		E = fx3.Emitter(301, -1.0, 12.0, 120.0, 0.42)
		m, age, kk = E.alive(t)
		if m.any():
			u = E.u[m]; g = E.g[m]
			ang = u[:, 1] * 2 * math.pi
			rim = root[None] + z[None] * 0.25 + (x[None] * np.cos(ang)[:, None] + y[None] * np.sin(ang)[:, None]) * (1.0 * np.sqrt(0.5 + 0.5 * u[:, 2]))[:, None]
			sp = 42.0 * (0.55 + 0.6 * u[:, 3])
			v = back[None] * sp[:, None] + g * 1.2
			P = rim + v * age[:, None] + (z[None] - back[None]) * 0.5 * np.minimum(age, 0.04)[:, None]
			c = fx3.blackbody((1 - kk) ** 1.3 * 0.5) * 0.9 * k ** 1.6 * (0.3 + u[:, 4:5])
			for i in range(len(P)):
				C.late.append(("streak", P[i], P[i] - v[i] * (0.025 + 0.03 * u[i, 5]), 0.05, c[i], c[i] * 0.5, 0.6))
		# the bow glow just ahead of the shield
		C.puffs((root - z * 0.15)[None], [1.9], np.array([[1.0, 0.50, 0.18]]) * 0.9 * k ** 1.5, [1.0], add=True, plain=True, soft=2.0)
		# flecks of the shield burning off
		B = fx3.Emitter(305, -1.0, 12.0, 46.0, 0.45)
		m, age, kk = B.alive(t)
		if m.any():
			u = B.u[m]; g = B.g[m]
			ang = u[:, 1] * 2 * math.pi
			rim = root[None] + z[None] * 0.25 + (x[None] * np.cos(ang)[:, None] + y[None] * np.sin(ang)[:, None]) * 1.0
			v = back[None] * (38.0 + 30.0 * u[:, 3:4]) + g * 2.5
			P = rim + v * age[:, None]
			c = fx3.blackbody((1 - kk) * 0.75) * 3.0 * k ** 2
			for i in range(len(P)):
				C.late.append(("streak", P[i], P[i] - v[i] / 60.0, 0.02, c[i], c[i] * 0.3, 0.8))
		C.through = 0.0

	def post_lin(self, lin, t):
		k = self.heat(t)
		return lin * (1.0 + 0.15 * k)

	def post(self, dsp, t):
		if self.DIP <= 0: return dsp
		a = smooth((t - (self.DUR - self.DIP)) / (self.DIP - 0.04)) ** 1.5
		return dsp * (1 - a) + np.array([1.0, 0.92, 0.82], np.float32) * 0.97 * a


SHOTS = {"03": S03, "06": S06, "07": S07, "10": S10, "11": S11, "12": S12}


def get(name):
	return SHOTS[name]()
