"""S3 KEEL: the shot's numbers (no bpy). Ark frame, metres: nose +Y, belly -Z; the planet lies 'down' (nose-down 24 deg)."""
import math
import numpy as np
FPS = 24; DUR = 6.0; NF = 144
FOV = 46.0
T_REL = 1.5                                             # the clamp lets go
NOSE_DOWN = math.radians(24)
DOWN = np.array([0.0, math.sin(NOSE_DOWN), -math.cos(NOSE_DOWN)])
UP = -DOWN
FWD_H = np.array([0.0, 1.0, 0.0]) - UP[1] * UP; FWD_H /= np.linalg.norm(FWD_H)
LEFT = -np.cross(FWD_H, UP)
_el, _az = math.radians(20), math.radians(50)
SUN = math.cos(_el) * (math.cos(_az) * FWD_H + math.sin(_az) * LEFT) + math.sin(_el) * UP
RACK_Y = [8.5 - 2.7 * k for k in range(6)]
CLAMP_Z = -5.9                                          # underside of the rack's clamp blocks (art/models/ship/build_ark.py)
POD_H = 2.26
POD_Z = CLAMP_Z - POD_H                                 # pod root (the shield's lowest point) when held
DROP_K = 3
CAM = np.array([5.5, -7.5, -8.9])                      # under the keel, behind the rack, looking forward along it
_e2, _a2 = math.radians(4), math.radians(62)
SUN_FG = math.cos(_e2) * (math.cos(_a2) * FWD_H + math.sin(_a2) * LEFT) + math.sin(_e2) * UP      # the key on the rack: low, raking under the keel


AWAY = np.array([-0.45, 0.80, -0.26]); AWAY /= np.linalg.norm(AWAY)      # where the pod goes once it is clear: ahead and down, into the picture


def smooth(t):
	t = min(max(t, 0.0), 1.0); return t * t * (3 - 2 * t)


def wobble(t, seed=0.0, f=0.35):
	return (math.sin(2 * math.pi * f * t + seed) * 0.5 + math.sin(2 * math.pi * f * 1.73 * t + seed * 2.1 + 1.3) * 0.3 + math.sin(2 * math.pi * f * 3.1 * t + seed * 3.7 + 0.4) * 0.2)


def clamp_open(t):
	"""0 shut .. 1 open: snaps open in 0.3 s with a small overshoot and settles."""
	x = (t - T_REL) / 0.30
	if x <= 0: return 0.0
	if x >= 3: return 1.0
	e = 1 - math.exp(-4.2 * x) * math.cos(5.5 * x)
	return e


def pod_state(t):
	"""Returns (offset xyz in metres from the held position, euler degrees xyz added to the held rotation).
	The pod hangs a beat after the jaws open, drops straight out of the cradle (eased), then falls away ahead and
	down toward the planet, shrinking into the picture: it stays in frame (inside the 2.39:1 bars) to the last frame."""
	tr = max(0.0, t - T_REL - 0.10)
	TK = 1.3
	te = min(tr, TK); tl = max(0.0, tr - TK)
	drop = 0.5 * 1.9 * te * te * (te / (te + 0.25) if te > 0 else 0) + (1.9 * TK * 0.9) * tl      # eased start, then it keeps its speed
	far = 1.5 * max(0.0, tr - 0.7) ** 3                    # and it falls away from the ark, faster and faster
	return np.array([0.0, 0.0, -drop]) + AWAY * far, np.array([1.7 * tr, -1.1 * tr, 3.2 * tr])


def camera(t):
	"""(pos, R) with R's columns right, up, back. Locked to the ark; tilts down with the pod for 2 s, then lets it go."""
	tr = max(0.0, t - T_REL - 0.10)
	settle = 0.5 * 1.9 * 4.0 * (2.0 / 2.25)                                      # m: how far the pod had dropped after 2 s when the camera move was set (kept, so the plate still fits)         # how far the pod has dropped after 2 s
	follow = settle * smooth(tr / 2.5) ** 1.1             # one eased move down with the pod, then the camera lets it go
	tgt = np.array([-0.6, 1.5, -8.3 - 0.62 * follow])
	f = tgt - CAM; f /= np.linalg.norm(f)
	hh = math.radians(0.05)
	c, s = math.cos(hh * wobble(t, 2.0, 0.3)), math.sin(hh * wobble(t, 2.0, 0.3))
	f = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]) @ f
	f[2] += hh * wobble(t, 5.0, 0.26); f /= np.linalg.norm(f)
	r = np.cross(f, [0, 0, 1.0]); r /= np.linalg.norm(r)
	u = np.cross(r, f)
	return CAM, np.stack([r, u, -f], axis=1)
