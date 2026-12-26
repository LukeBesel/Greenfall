"""S4 DESCENT: the shot's numbers (no bpy), shared by the cloud renderer (s4_clouds.py) and the pod pass (s4_pod.py).
Pod frame: metres, Z up, the pod's middle at the origin; the air streams past along -V. Air frame = pod frame at t=0."""
import math
import numpy as np

FPS = 24; DUR = 7.0; NF = 168
FOV = 53.0
A = math.radians(54.0)                                  # flight path, below the horizon
V = np.array([math.cos(A), 0.0, -math.sin(A)])
V0, DRAG = 330.0, 6.0                                   # m/s at the start; the thickening air slows the pod a little
T_OUT = 3.45                                            # the deck's base passes the pod (the music's entry is at 3.5 s)
DECK_TOP = 170.0                                        # m under the pod at t=0: the highest tops
GROUND = 8300.0                                         # m under the pod at t=0
SUN_EL, SUN_AZ = math.radians(15.0), math.radians(38.0) # low gold sun ahead of the camera, to the right
SUN = np.array([math.sin(SUN_AZ) * math.cos(SUN_EL), math.cos(SUN_AZ) * math.cos(SUN_EL), math.sin(SUN_EL)])
CAM_OFF = [3.4, -6.2, 2.9]                             # beside the pod, a little ahead of it and above
AOA = math.radians(14.0)                                # the capsule flies trimmed: its shield is turned a little toward the camera
FADE = 0.4                                              # dip to warm off-white over the last 0.4 s
FADE_COL = (1.0, 0.92, 0.82)


def fallen(t):
	return V0 * t - 0.5 * DRAG * t * t

DECK_BASE = fallen(T_OUT) * math.sin(A)                 # m under the pod at t=0


def smooth(t):
	t = min(max(t, 0.0), 1.0); return t * t * (3 - 2 * t)


def smoother(t):
	t = min(max(t, 0.0), 1.0); return t * t * t * (t * (t * 6 - 15) + 10)


def wobble(t, seed=0.0, f=0.35):
	return (math.sin(2 * math.pi * f * t + seed) * 0.5 + math.sin(2 * math.pi * f * 1.73 * t + seed * 2.1 + 1.3) * 0.3 + math.sin(2 * math.pi * f * 3.1 * t + seed * 3.7 + 0.4) * 0.2)


def rot(axis, a):
	c, s = math.cos(a), math.sin(a)
	if axis == 'X': return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
	if axis == 'Y': return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
	return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def camera(t):
	"""Returns (pos, R): pos in the pod frame, R's columns = right, up, back (Blender's camera axes)."""
	u = t / DUR
	drift = math.radians(-3.0 + 6.0 * smoother(u))        # a slow 6 degree drift round the pod, eased both ends
	off = rot('Z', drift) @ np.array(CAM_OFF)
	tgt = np.array([1.64, 0.5, -1.1]) + np.array([0.1, 0, -0.3]) * smooth((t - 3.0) / 3.0)   # settles lower once the coast shows
	f = tgt - off; f /= np.linalg.norm(f)
	hh = math.radians(0.2)                                # hand-held, 0.2 degrees
	f = rot('Z', hh * wobble(t, 2.0, 0.31)) @ rot('X', hh * wobble(t, 5.0, 0.27)) @ f
	r = np.cross(f, [0, 0, 1.0]); r /= np.linalg.norm(r)
	up = np.cross(r, f)
	R = np.stack([r, up, -f], axis=1) @ rot('Z', math.radians(0.12) * wobble(t, 7.0, 0.19))
	return off, R


def pod_matrix(t, centre_z=1.05):
	"""4x4: pod model space (Z up, shield at z=0) -> pod frame. Shield first along V, a slow turn, a heavy small sway."""
	z = -V; x = np.cross([0, 1.0, 0], z); x /= np.linalg.norm(x); y = np.cross(z, x)
	q = np.stack([x, y, z], axis=1)
	c = np.array(CAM_OFF); c = c / np.linalg.norm(c)
	ax = np.cross(V, c); ax /= np.linalg.norm(ax)          # turn the shield's face from V toward the camera by AOA
	K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
	q = (np.eye(3) + math.sin(AOA) * K + (1 - math.cos(AOA)) * K @ K) @ q
	sway = rot('X', math.radians(1.5 * wobble(t, 1.0, 0.22))) @ rot('Y', math.radians(1.1 * wobble(t, 4.0, 0.17)))
	spin = rot('Z', math.radians(-52.0 + 10.0 * smooth(t / DUR) + 4.0 * t / DUR))
	m = np.eye(4); m[:3, :3] = sway @ q @ spin
	m[:3, 3] = m[:3, :3] @ np.array([0, 0, -centre_z])
	return m


def heat(t):
	"""0..1: the shield's glow grows as the air thickens, then eases back a little as the pod slows."""
	return (0.12 + 0.88 * smooth(t / 3.0)) * (1.0 - 0.22 * smooth((t - 4.0) / 3.0))
