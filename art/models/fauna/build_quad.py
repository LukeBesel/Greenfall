"""[a6] The four-legged animals of Verdance as real small animals: house cat, roe deer (doe and
buck) and red fox. Measured proportions (shoulder height, head and leg lengths of the living
animal), one seamless skin, natural coat colours, and gaits keyed on the feet: every action is
written as foot, hip and chest positions over time and the legs follow by IK, so a foot that is
down stays where it was put and the body's weight goes over it.

Run: blender -b --python art/models/fauna/build_quad.py -- [--only=cat,deer,stag,fox] [--preview=DIR]
Writes art/models/fauna/<id>.glb and the gaits' ground speeds to art/models/fauna/gaits.json
(fauna/fauna_rig.gd plays an action at speed / that, so feet do not slide).

Axes as in fauna_blend: +Y forward, +Z up; metres. Rotations below are about the armature's own
axes, relative to the parent: pitch > 0 lifts the front end, yaw > 0 turns to -X.
Vertex colours: the cat carries coat masks (R white, G tabby, B patches, A occlusion) for the
per-cat coats of fauna_rig.gd; deer and fox carry their albedo ("FurBaked").
"""
import bpy
import bmesh
import sys
import os
import math
import json
from mathutils import Vector, Matrix, noise

sys.path.append(os.path.dirname(__file__))
import fauna_blend as fb

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opt = {a.split("=")[0].lstrip("-"): (a.split("=", 1)[1] if "=" in a else "1") for a in args}
HERE = os.path.dirname(__file__)
PREVIEW = opt.get("preview", "")
ONLY = opt.get("only", "cat,deer,stag,fox").split(",")
FPS = 30.0


def V(x, y, z):
	return Vector((x, y, z))


def rx(a):
	return Matrix.Rotation(math.radians(a), 3, 'X')


def ry(a):
	return Matrix.Rotation(math.radians(a), 3, 'Y')


def rz(a):
	return Matrix.Rotation(math.radians(a), 3, 'Z')


def lin(c):
	return (c[0] ** 2.2, c[1] ** 2.2, c[2] ** 2.2)


def asis(c):
	"""Baked coats. Tuned by eye in the game's own light (tools/fauna_lineup.tscn): plain sRGB
	values came out washed, 2.2 came out near black under the AgX tonemap."""
	l = 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
	return tuple((k + (l - k) * 0.62) ** 1.35 for k in c)


def mixc(a, b, t):
	t = max(0.0, min(1.0, t))
	return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def sstep(a, b, x):
	t = max(0.0, min(1.0, (x - a) / (b - a))) if b != a else (1.0 if x >= a else 0.0)
	return t * t * (3 - 2 * t)


def fbm(p, s):
	return noise.noise(p * s) * 0.6 + noise.noise(p * s * 2.3) * 0.3


def mir(v, x):
	return Vector((v.x * x, v.y, v.z))


def seg_dist(p, a, b):
	ab = b - a
	t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
	return (p - (a + ab * t)).length


def ear_bm(base, tip, width, thick, cup=0.0):
	"""A leaf-shaped ear: wide low down, pointed at the tip, thin, facing +Y before it is turned."""
	bm = fb.capsule(base, tip, width * 0.5, width * 0.08, segs=12)
	bmesh.ops.scale(bm, vec=(1.0, thick, 1.0), space=Matrix.Translation(-Vector(base)), verts=bm.verts)
	return bm


# =========================================================================== species
def spec_cat():
	"""Domestic shorthair: 25 cm at the shoulder, 46 cm nose to rump, head 9 cm long."""
	s = {"id": "cat", "mat": "Fur", "voxel": 0.0042, "tris": 7000}
	s["F"] = [V(0.034, 0.088, 0.185), V(0.035, 0.058, 0.128), V(0.033, 0.07, 0.046), V(0.033, 0.074, 0.019), V(0.033, 0.098, 0.006)]
	s["H"] = [V(0.038, -0.118, 0.198), V(0.045, -0.084, 0.136), V(0.04, -0.168, 0.09), V(0.04, -0.15, 0.02), V(0.04, -0.124, 0.006)]
	s["Fr"] = [(0.031, 0.025), (0.022, 0.0165), (0.0158, 0.015), (0.015, 0.013)]
	s["Hr"] = [(0.043, 0.029), (0.025, 0.0155), (0.015, 0.0145), (0.015, 0.013)]
	s["spine"] = [V(0, -0.125, 0.212), V(0, -0.02, 0.208), V(0, 0.07, 0.204), V(0, 0.112, 0.21), V(0, 0.158, 0.24), V(0, 0.25, 0.236)]
	s["tail"] = [V(0, -0.172, 0.222), V(0, -0.225, 0.2), V(0, -0.275, 0.17), V(0, -0.32, 0.145), V(0, -0.365, 0.135), V(0, -0.41, 0.15)]
	s["tail_r"] = [0.016, 0.0145, 0.013, 0.012, 0.011, 0.008]
	HEAD = V(0, 0.192, 0.254)
	s["HEAD"] = HEAD
	P = []
	P.append(fb.ellipsoid((0, 0.066, 0.186), (0.058, 0.08, 0.07)))                   # ribcage
	P.append(fb.capsule((0, -0.085, 0.194), (0, 0.05, 0.19), 0.058, 0.06))            # barrel
	P.append(fb.ellipsoid((0, -0.04, 0.172), (0.054, 0.09, 0.05)))                    # belly, tucked up behind
	P.append(fb.ellipsoid((0, -0.125, 0.198), (0.058, 0.066, 0.062)))                 # pelvis
	P.append(fb.ellipsoid((0, 0.098, 0.214), (0.046, 0.05, 0.042)))                   # withers
	P.append(fb.capsule((0, 0.108, 0.208), (0, 0.16, 0.236), 0.05, 0.043))           # neck: short, thick with fur
	P.append(fb.ellipsoid(HEAD, (0.042, 0.044, 0.038)))                               # skull
	P.append(fb.ellipsoid(HEAD + V(0, 0.033, -0.017), (0.021, 0.022, 0.017)))         # muzzle
	P.append(fb.ellipsoid(HEAD + V(0, 0.027, -0.029), (0.014, 0.018, 0.009)))         # chin
	P.append(fb.ellipsoid(HEAD + V(0, 0.026, 0.002), (0.015, 0.022, 0.015)))          # nose bridge
	for x in (-1, 1):
		P.append(fb.ellipsoid(HEAD + V(0.026 * x, 0.01, -0.012), (0.022, 0.026, 0.021)))    # cheek
		P.append(fb.ellipsoid(HEAD + V(0.011 * x, 0.045, -0.021), (0.0105, 0.011, 0.0095)))  # whisker pad
		P.append(fb.ellipsoid(V(0.04 * x, 0.09, 0.188), (0.026, 0.04, 0.054), rot=(18, 0, 0)))  # shoulder blade
		P.append(fb.ellipsoid(V(0.042 * x, -0.108, 0.165), (0.034, 0.056, 0.062), rot=(-28, 0, 0)))  # thigh
	s["solids"] = P
	s["paw"] = (0.019, 0.024, 0.013)

	def face(parts):
		eyes = []
		for x in (-1, 1):
			ec = HEAD + V(0.021 * x, 0.0325, 0.007)
			fwd = V(0.42 * x, 1.0, 0.1).normalized()
			e = fb.mesh_obj("Eye%d" % x, fb.ellipsoid(ec, (0.0105, 0.0072, 0.0098), segs=24, rings=14), fb.material("Eye"))
			fb.eye_uv(e, ec, fwd)
			fb.colors(e, lambda co, n: (0, 0, 0, 1))
			fb.bind_rigid(e, "head")
			parts.append(e)
			eyes.append(ec)
			# Ears: 4.5 cm, set on the corners of the skull, turned a little outward, open to the front.
			eb = HEAD + V(0.027 * x, -0.008, 0.022)
			tip = eb + V(0.01 * x, -0.004, 0.044)
			ear = fb.mesh_obj("Ear%d" % x, ear_bm(eb, tip, 0.04, 0.22), fb.material("Fur"))
			bmesh_turn(ear, eb, -32 * x)
			fb.bind_rigid(ear, "ear.L" if x > 0 else "ear.R")
			parts.append(ear)
			ib = eb + V(0.001 * x, 0.0045, 0.006)
			inner = fb.mesh_obj("EarIn%d" % x, ear_bm(ib, ib + V(0.008 * x, -0.002, 0.032), 0.027, 0.16), fb.material("Skin"))
			bmesh_turn(inner, eb, -32 * x)
			fb.colors(inner, lambda co, n, z0=ib.z: lin(mixc((0.5, 0.36, 0.33), (0.74, 0.6, 0.55), (co.z - z0) / 0.036)) + (1,))
			fb.bind_rigid(inner, "ear.L" if x > 0 else "ear.R")
			parts.append(inner)
		nb = fb.ellipsoid(HEAD + V(0, 0.0545, -0.0135), (0.0074, 0.0046, 0.0054), rot=(15, 0, 0))
		nose = fb.mesh_obj("Nose", nb, fb.material("Skin"))
		fb.colors(nose, lambda co, n: lin((0.55, 0.36, 0.34)) + (1,))
		fb.bind_rigid(nose, "head")
		parts.append(nose)
		return eyes
	s["face"] = face

	def coat(co, n):
		x, y, z = co.x, co.y, co.z
		white = sstep(0.034, 0.02, (co - (HEAD + V(0, 0.045, -0.026))).length)                      # muzzle and chin
		white = max(white, sstep(0.05, 0.02, abs(x)) * sstep(0.26, 0.2, z) * sstep(0.07, 0.12, y) * sstep(-0.2, 0.5, n.y))  # bib
		white = max(white, sstep(0.168, 0.15, z) * sstep(-0.13, -0.09, y) * sstep(0.13, 0.09, y) * sstep(0.1, -0.5, n.z))   # belly
		white = max(white, sstep(0.05, 0.03, z))                                                    # socks
		white = max(0.0, min(1.0, white * (0.85 + 0.3 * fbm(co, 30.0))))
		# Mackerel tabby: narrow bars down the flanks, rings on the legs and tail, faint on the head.
		wob = fbm(co, 12) * 1.2
		if y < -0.17:
			sv = math.sin((-y) * 120.0 + wob)
		elif z < 0.12:
			sv = math.sin(z * 120.0 + wob)
		elif y > 0.14:
			sv = -1.0
		else:
			sv = math.sin(y * 95.0 + wob)
		stripe = sstep(0.35, 0.95, sv) * 0.8 * (1.0 if n.z > -0.3 else 0.3)
		stripe = max(stripe, sstep(0.016, 0.006, abs(x)) * sstep(0.2, 0.215, z) * sstep(0.16, 0.1, y) * 0.9)  # dark line down the spine
		patch = max(0.0, min(1.0, fbm(co, 9.0) * 1.6 + 0.5))
		occ = 0.72 + 0.28 * max(0.0, min(1.0, n.z * 0.7 + 0.55))
		# The face has to read at petting distance: a dark rim round each eye, a dark line from its
		# outer corner, the mouth line under the nose.
		for ex in (-1, 1):
			ec = HEAD + V(0.021 * ex, 0.0325, 0.007)
			occ *= 1.0 - 0.6 * sstep(0.0175, 0.0115, (co - ec).length)
			occ *= 1.0 - 0.45 * sstep(0.004, 0.0015, abs(z - ec.z - 0.002)) * sstep(0.024, 0.03, abs(x)) * sstep(0.046, 0.038, abs(x)) * sstep(0.0, 0.02, y - HEAD.y)
		occ *= 1.0 - 0.5 * sstep(0.0022, 0.0008, abs(x)) * sstep(-0.03, -0.02, z - HEAD.z) * sstep(-0.012, -0.018, z - HEAD.z) * sstep(0.04, 0.05, y - HEAD.y)
		return (white, stripe, patch, occ)
	s["color"] = coat
	s["gaits"] = {
		"Walk": {"kind": "walk", "T": 0.84, "S": 0.3, "duty": 0.64, "lift": 0.028, "bob": 0.004, "sway": 0.004, "flexF": 55, "flexH": 40},
		"Trot": {"kind": "trot", "T": 0.44, "S": 0.46, "duty": 0.46, "lift": 0.04, "bob": 0.009, "sway": 0.002, "flexF": 75, "flexH": 55},
	}
	s["extra"] = ["Idle", "Sit", "Groom", "Pet", "Sleep", "Stretch"]
	s["tail_rest"] = {"lift": 0.0}
	return s


def spec_deer(buck):
	"""Roe deer: 72 cm at the shoulder, 110 cm long, a long upright neck, almost no tail."""
	s = {"id": "stag" if buck else "deer", "mat": "FurBaked", "voxel": 0.011, "tris": 8000}
	s["F"] = [V(0.085, 0.33, 0.56), V(0.082, 0.262, 0.445), V(0.076, 0.29, 0.245), V(0.076, 0.287, 0.062), V(0.076, 0.318, 0.004)]
	s["H"] = [V(0.08, -0.3, 0.63), V(0.088, -0.215, 0.465), V(0.078, -0.372, 0.305), V(0.078, -0.348, 0.066), V(0.078, -0.316, 0.004)]
	s["Fr"] = [(0.055, 0.04), (0.034, 0.02), (0.0155, 0.0145), (0.0165, 0.019)]
	s["Hr"] = [(0.075, 0.045), (0.04, 0.02), (0.017, 0.015), (0.0165, 0.019)]
	s["spine"] = [V(0, -0.31, 0.665), V(0, -0.05, 0.655), V(0, 0.2, 0.645), V(0, 0.34, 0.66), V(0, 0.475, 0.885), V(0, 0.68, 0.875)]
	s["tail"] = [V(0, -0.445, 0.67), V(0, -0.47, 0.655), V(0, -0.49, 0.635)]
	s["tail_r"] = [0.022, 0.02, 0.014]
	HEAD = V(0, 0.52, 0.935)
	s["HEAD"] = HEAD
	P = []
	P.append(fb.ellipsoid((0, 0.21, 0.56), (0.118, 0.2, 0.165)))                      # ribcage, deep
	P.append(fb.capsule((0, -0.2, 0.585), (0, 0.15, 0.57), 0.118, 0.125))             # barrel
	P.append(fb.ellipsoid((0, -0.1, 0.545), (0.11, 0.2, 0.115)))                      # belly, rising to the flank
	P.append(fb.ellipsoid((0, -0.32, 0.615), (0.115, 0.14, 0.13)))                    # croup
	P.append(fb.ellipsoid((0, 0.3, 0.665), (0.06, 0.1, 0.06)))                        # withers
	P.append(fb.capsule((0, 0.32, 0.61), (0, 0.41, 0.76), 0.095, 0.07))               # neck, thick at the base
	P.append(fb.capsule((0, 0.41, 0.76), (0, 0.49, 0.895), 0.07, 0.056))              # neck, upper
	P.append(fb.ellipsoid(HEAD, (0.055, 0.07, 0.056)))                                # skull
	P.append(fb.capsule(HEAD + V(0, 0.04, -0.012), HEAD + V(0, 0.15, -0.058), 0.044, 0.027))   # muzzle
	P.append(fb.ellipsoid(HEAD + V(0, 0.06, -0.045), (0.026, 0.06, 0.018)))           # jaw
	for x in (-1, 1):
		P.append(fb.ellipsoid(HEAD + V(0.033 * x, 0.02, -0.02), (0.022, 0.04, 0.03)))            # cheek
		P.append(fb.ellipsoid(HEAD + V(0.034 * x, 0.035, 0.022), (0.016, 0.022, 0.012)))          # brow
		P.append(fb.ellipsoid(V(0.088 * x, 0.31, 0.57), (0.05, 0.085, 0.13), rot=(22, 0, 0)))     # shoulder
		P.append(fb.ellipsoid(V(0.082 * x, -0.275, 0.55), (0.065, 0.115, 0.15), rot=(-25, 0, 0)))  # thigh
		P.append(fb.ellipsoid(V(0.078 * x, -0.372, 0.305), (0.02, 0.03, 0.03)))                    # hock
		P.append(fb.ellipsoid(V(0.076 * x, 0.29, 0.245), (0.021, 0.022, 0.026)))                   # knee
	s["solids"] = P
	s["paw"] = None  # hooves: the last segment is the hoof


	def face(parts):
		for x in (-1, 1):
			ec = HEAD + V(0.04 * x, 0.042, 0.008)
			e = fb.mesh_obj("Eye%d" % x, fb.ellipsoid(ec, (0.011, 0.014, 0.012), segs=16, rings=10), fb.material("Gloss"))
			fb.colors(e, lambda co, n: asis((0.05, 0.035, 0.025)) + (1,))
			fb.bind_rigid(e, "head")
			parts.append(e)
			# Ears: 13 cm, oval, carried up and out.
			eb = HEAD + V(0.042 * x, -0.035, 0.034)
			tip = eb + V(0.05 * x, -0.03, 0.1)
			ear = fb.mesh_obj("Ear%d" % x, ear_bm(eb, tip, 0.058, 0.24), fb.material("FurBaked"))
			bmesh_turn(ear, eb, -40 * x)

			def earc(co, n, x=x, eb=eb):
				inner = sstep(0.1, 0.6, n.y * 0.77 + n.x * x * 0.64)
				c = mixc((0.4, 0.29, 0.2), (0.7, 0.63, 0.54), inner)
				c = mixc(c, (0.16, 0.12, 0.1), sstep(0.085, 0.12, co.z - eb.z) * (1 - inner) * 0.7)
				return asis(c) + (1,)
			fb.colors(ear, earc)
			fb.bind_rigid(ear, "ear.L" if x > 0 else "ear.R")
			parts.append(ear)
			if buck:
				# Roe antlers: a rough upright beam of about 20 cm with a front tine and a back tine.
				a0 = HEAD + V(0.022 * x, -0.012, 0.04)
				a1 = a0 + V(0.016 * x, -0.02, 0.1)
				a2 = a1 + V(0.012 * x, -0.035, 0.085)
				bm = fb.capsule(a0, a1, 0.0105, 0.008, segs=8)
				fb.merge_bm(bm, fb.capsule(a1, a2, 0.008, 0.0035, segs=8))
				fb.merge_bm(bm, fb.capsule(a0 + (a1 - a0) * 0.75, a1 + V(0.004 * x, 0.05, 0.035), 0.0065, 0.003, segs=8))
				fb.merge_bm(bm, fb.capsule(a1 + (a2 - a1) * 0.35, a1 + V(0.02 * x, -0.07, 0.05), 0.006, 0.003, segs=8))
				fb.merge_bm(bm, fb.ellipsoid(a0, (0.015, 0.015, 0.008)))
				an = fb.mesh_obj("Antler%d" % x, bm, fb.material("FurBaked"))
				fb.colors(an, lambda co, n, z0=a0.z: asis(mixc((0.3, 0.23, 0.17), (0.62, 0.56, 0.46), (co.z - z0 - 0.1) / 0.1)) + (1,))
				fb.bind_rigid(an, "head")
				activate_smooth(an)
				parts.append(an)
		nose = fb.mesh_obj("Nose", fb.ellipsoid(HEAD + V(0, 0.166, -0.056), (0.019, 0.012, 0.015)), fb.material("Gloss"))
		fb.colors(nose, lambda co, n: asis((0.06, 0.05, 0.05)) + (1,))
		fb.bind_rigid(nose, "head")
		parts.append(nose)
		return []
	s["face"] = face
	F, H = s["F"], s["H"]

	def coat(co, n):
		x, y, z = co.x, co.y, co.z
		red = (0.47, 0.335, 0.225)
		c = mixc(red, (0.39, 0.285, 0.2), sstep(0.2, 0.9, n.z) * 0.6)                 # a little darker along the back
		c = mixc(c, (0.7, 0.6, 0.47), sstep(0.5, 0.42, z) * sstep(-0.2, -0.75, n.z) * sstep(0.34, 0.2, abs(y)))  # paler belly
		c = mixc(c, (0.66, 0.56, 0.43), sstep(0.4, 0.2, z) * 0.5)                     # legs paler, greyer
		rump = sstep(0.2, 0.09, (V(0, y, z) - V(0, -0.45, 0.6)).length) * sstep(0.2, -0.4, n.y)
		c = mixc(c, (0.85, 0.8, 0.7), rump)                                           # the pale rump patch
		rel = co - HEAD
		if y > 0.42:
			c = mixc(c, (0.36, 0.3, 0.26), sstep(0.03, 0.1, rel.y) * 0.7)             # greyer face
			c = mixc(c, (0.13, 0.11, 0.1), sstep(0.115, 0.15, rel.y))                 # dark muzzle band
			c = mixc(c, (0.84, 0.8, 0.72), sstep(0.03, 0.012, (rel - V(0, 0.118, -0.068)).length))  # white chin
			c = mixc(c, (0.72, 0.64, 0.52), sstep(0.07, 0.02, abs(z - 0.79)) * sstep(0.0, 0.6, n.y) * sstep(0.05, 0.0, abs(x)) * 0.8)  # throat patch
		if z < 0.05:
			c = mixc(c, (0.09, 0.08, 0.075), sstep(0.05, 0.035, z))                   # hooves
		c = tuple(k * (0.95 + 0.1 * fbm(co, 14.0)) for k in c)
		occ = 0.8 + 0.2 * max(0.0, min(1.0, n.z * 0.7 + 0.6))
		return asis(tuple(k * occ for k in c)) + (1,)
	s["color"] = coat
	s["gaits"] = {
		"Walk": {"kind": "walk", "T": 1.04, "S": 0.62, "duty": 0.62, "lift": 0.075, "bob": 0.012, "sway": 0.008, "flexF": 70, "flexH": 40, "nod": 5},
		"Gallop": {"kind": "bound", "T": 0.46, "S": 2.4, "duty": 0.3, "lift": 0.16, "bob": 0.11, "flexF": 110, "flexH": 60},
	}
	s["extra"] = ["Idle", "Eating", "Rest"]
	return s


def spec_fox():
	"""Red fox: 38 cm at the shoulder, 68 cm long, a brush of 40 cm carried low."""
	s = {"id": "fox", "mat": "FurBaked", "voxel": 0.0062, "tris": 7500}
	s["F"] = [V(0.044, 0.165, 0.292), V(0.044, 0.118, 0.215), V(0.041, 0.134, 0.088), V(0.041, 0.138, 0.03), V(0.041, 0.17, 0.008)]
	s["H"] = [V(0.044, -0.17, 0.31), V(0.05, -0.112, 0.214), V(0.044, -0.218, 0.125), V(0.044, -0.188, 0.03), V(0.044, -0.152, 0.008)]
	s["Fr"] = [(0.034, 0.025), (0.021, 0.014), (0.0135, 0.013), (0.0145, 0.012)]
	s["Hr"] = [(0.046, 0.028), (0.024, 0.013), (0.0125, 0.0125), (0.0145, 0.012)]
	s["spine"] = [V(0, -0.18, 0.335), V(0, -0.03, 0.332), V(0, 0.12, 0.325), V(0, 0.195, 0.335), V(0, 0.27, 0.395), V(0, 0.42, 0.385)]
	s["tail"] = [V(0, -0.235, 0.335), V(0, -0.31, 0.3), V(0, -0.39, 0.26), V(0, -0.47, 0.225), V(0, -0.55, 0.2), V(0, -0.625, 0.19)]
	s["tail_r"] = [0.026, 0.044, 0.054, 0.056, 0.048, 0.02]
	HEAD = V(0, 0.298, 0.412)
	s["HEAD"] = HEAD
	P = []
	P.append(fb.ellipsoid((0, 0.125, 0.292), (0.062, 0.112, 0.088)))
	P.append(fb.capsule((0, -0.13, 0.305), (0, 0.09, 0.298), 0.06, 0.063))
	P.append(fb.ellipsoid((0, -0.06, 0.285), (0.055, 0.12, 0.058)))
	P.append(fb.ellipsoid((0, -0.185, 0.315), (0.062, 0.08, 0.07)))
	P.append(fb.ellipsoid((0, 0.17, 0.335), (0.045, 0.06, 0.04)))
	P.append(fb.capsule((0, 0.185, 0.322), (0, 0.27, 0.39), 0.056, 0.047))
	P.append(fb.ellipsoid(HEAD, (0.044, 0.05, 0.04)))
	P.append(fb.capsule(HEAD + V(0, 0.035, -0.008), HEAD + V(0, 0.118, -0.026), 0.024, 0.0125))   # long narrow muzzle
	P.append(fb.ellipsoid(HEAD + V(0, 0.05, -0.028), (0.017, 0.05, 0.011)))
	for x in (-1, 1):
		P.append(fb.ellipsoid(HEAD + V(0.034 * x, -0.002, -0.014), (0.026, 0.034, 0.028)))      # cheek ruff
		P.append(fb.ellipsoid(V(0.046 * x, 0.155, 0.292), (0.028, 0.048, 0.07), rot=(20, 0, 0)))
		P.append(fb.ellipsoid(V(0.046 * x, -0.155, 0.265), (0.036, 0.066, 0.082), rot=(-28, 0, 0)))
	s["solids"] = P
	s["paw"] = (0.0175, 0.024, 0.012)

	def face(parts):
		for x in (-1, 1):
			ec = HEAD + V(0.0215 * x, 0.036, 0.008)
			e = fb.mesh_obj("Eye%d" % x, fb.ellipsoid(ec, (0.0062, 0.0075, 0.0065), segs=14, rings=9), fb.material("Gloss"))
			fb.colors(e, lambda co, n: asis((0.2, 0.11, 0.035)) + (1,))
			fb.bind_rigid(e, "head")
			parts.append(e)
			eb = HEAD + V(0.028 * x, -0.022, 0.024)
			tip = eb + V(0.01 * x, -0.008, 0.072)
			ear = fb.mesh_obj("Ear%d" % x, ear_bm(eb, tip, 0.046, 0.24), fb.material("FurBaked"))
			bmesh_turn(ear, eb, -30 * x)

			def earc(co, n, eb=eb, x=x):
				inner = sstep(0.1, 0.6, n.y * 0.87 + n.x * x * 0.5)
				c = mixc((0.1, 0.08, 0.07), (0.74, 0.67, 0.58), inner)
				c = mixc((0.6, 0.33, 0.16), c, sstep(0.01, 0.035, co.z - eb.z) if inner < 0.5 else 1.0)
				return asis(c) + (1,)
			fb.colors(ear, earc)
			fb.bind_rigid(ear, "ear.L" if x > 0 else "ear.R")
			parts.append(ear)
		nose = fb.mesh_obj("Nose", fb.ellipsoid(HEAD + V(0, 0.127, -0.024), (0.0078, 0.006, 0.007)), fb.material("Gloss"))
		fb.colors(nose, lambda co, n: asis((0.05, 0.045, 0.045)) + (1,))
		fb.bind_rigid(nose, "head")
		parts.append(nose)
		return []
	s["face"] = face
	T = s["tail"]

	def coat(co, n):
		x, y, z = co.x, co.y, co.z
		rust = (0.56, 0.33, 0.17)
		white = (0.86, 0.83, 0.76)
		c = mixc(rust, (0.46, 0.28, 0.16), sstep(0.3, 0.9, n.z) * 0.5)
		rel = co - HEAD
		under = sstep(-0.1, -0.7, n.z)
		c = mixc(c, white, under * sstep(0.2, 0.3, z) * sstep(-0.16, -0.08, y))                   # chest and belly
		c = mixc(c, white, sstep(0.36, 0.3, z) * sstep(0.17, 0.21, y) * sstep(-0.3, 0.3, n.y - n.z) * sstep(0.34, 0.3, y))  # throat
		if y > 0.27:
			c = mixc(c, white, sstep(-0.004, -0.02, rel.z) * sstep(0.0, 0.03, rel.y))             # lower face and jaw
		# Black stockings (front of the legs first) and feet.
		leg = sstep(0.17, 0.09, z)
		c = mixc(c, (0.08, 0.065, 0.06), leg * (0.55 + 0.45 * sstep(-0.3, 0.5, n.y)))
		# The brush: rust, darker hairs on top, a white tip.
		td = min(seg_dist(co, T[i], T[i + 1]) for i in range(len(T) - 1))
		if y < -0.26 and td < 0.07:
			c = mixc(rust, (0.3, 0.2, 0.13), sstep(0.2, 0.8, n.z) * 0.6)
			c = mixc(c, white, sstep(-0.545, -0.585, y))
		c = tuple(k * (0.94 + 0.12 * fbm(co, 22.0)) for k in c)
		occ = 0.8 + 0.2 * max(0.0, min(1.0, n.z * 0.7 + 0.6))
		return asis(tuple(k * occ for k in c)) + (1,)
	s["color"] = coat
	s["gaits"] = {
		"Walk": {"kind": "trot", "T": 0.6, "S": 0.5, "duty": 0.52, "lift": 0.04, "bob": 0.008, "sway": 0.003, "flexF": 70, "flexH": 50},
		"Gallop": {"kind": "bound", "T": 0.4, "S": 1.5, "duty": 0.32, "lift": 0.09, "bob": 0.05, "flexF": 100, "flexH": 60},
	}
	s["extra"] = ["Idle", "Eating", "Sit", "Curl"]
	return s


def bmesh_turn(o, pivot, deg):
	"""Turns a mesh object's vertices about the vertical through pivot (ears turned outward)."""
	m = Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(deg), 4, 'Z') @ Matrix.Translation(-pivot)
	for v in o.data.vertices:
		v.co = m @ v.co


def activate_smooth(o):
	fb.activate(o)
	bpy.ops.object.shade_smooth()


# =========================================================================== build
def leg_solids(J, R, paw, x):
	out = []
	pts = [mir(p, x) for p in J]
	for i in range(4):
		out.append(fb.capsule(pts[i], pts[i + 1], R[i][0], R[i][1], segs=14))
	if paw:
		c = (pts[3] + pts[4]) * 0.5 + V(0, 0.004, 0.002)
		out.append(fb.ellipsoid(c, paw))
	else:
		# Hoof: a short wedge, wider at the ground.
		out.append(fb.capsule(pts[4] + V(0, -0.018, 0.012), pts[4] + V(0, 0.004, 0.006), 0.02, 0.014, segs=12))
	return out


def build(s):
	mat = fb.material(s["mat"], (1, 1, 1, 1), 0.8)
	P = list(s["solids"])
	for x in (-1, 1):
		P += leg_solids(s["F"], s["Fr"], s["paw"], x)
		P += leg_solids(s["H"], s["Hr"], s["paw"], x)
	T = s["tail"]
	for i in range(len(T) - 1):
		P.append(fb.capsule(T[i], T[i + 1], s["tail_r"][i], s["tail_r"][i + 1], segs=12))
	body = fb.skin("Body", P, voxel=s["voxel"], smooth_repeat=8, ratio=1.0, mat=mat)
	fb.activate(body)
	tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
	d = body.modifiers.new("dec", 'DECIMATE')
	d.ratio = min(1.0, s["tris"] / float(tris))
	bpy.ops.object.modifier_apply(modifier=d.name)
	bpy.ops.object.shade_smooth()
	# Feet stand on the ground: the smoothing pulled the soles up a little.
	zmin = min(v.co.z for v in body.data.vertices)
	for v in body.data.vertices:
		if v.co.z < 0.03 * (s["F"][0].z / 0.19):
			v.co.z -= zmin * sstep(0.03 * (s["F"][0].z / 0.19), 0.0, v.co.z)
	fb.colors(body, s["color"])
	parts = []
	eyes = s["face"](parts)
	for o in parts:
		if o.data.color_attributes.get("Col") is None:
			fb.colors(o, s["color"])  # fur parts (ears) take the coat

	# ---- rig
	SP = s["spine"]
	bones = [
		("root", (0, 0, 0), (0, 0.1, 0), None, False),
		("hips", tuple(SP[0]), tuple(SP[1]), "root", True),
		("spine", tuple(SP[1]), tuple(SP[2]), "hips", True),
		("chest", tuple(SP[2]), tuple(SP[3]), "spine", True),
		("neck", tuple(SP[3]), tuple(SP[4]), "chest", True),
		("head", tuple(SP[4]), tuple(SP[5]), "neck", True),
	]
	H0 = s["HEAD"]
	for x, sd in ((1, "L"), (-1, "R")):
		bones.append(("ear." + sd, (0.03 * x, H0.y - 0.01, H0.z + 0.02), (0.045 * x, H0.y - 0.015, H0.z + 0.08), "head", True))
	prev = "hips"
	for i in range(len(T) - 1):
		bones.append(("tail%d" % i, tuple(T[i]), tuple(T[i + 1]), prev, True))
		prev = "tail%d" % i
	FN = ["upperarm", "forearm", "fcannon", "fpaw"]
	HN = ["thigh", "shin", "foot", "hpaw"]
	for x, sd in ((1, "L"), (-1, "R")):
		for names, J, par in ((FN, s["F"], "chest"), (HN, s["H"], "hips")):
			p = par
			for i in range(4):
				bones.append(("%s.%s" % (names[i], sd), tuple(mir(J[i], x)), tuple(mir(J[i + 1], x)), p, True))
				p = "%s.%s" % (names[i], sd)
			# A marker at the toe tip (no weights): tests measure the planted foot there.
			t = mir(J[4], x)
			bones.append(("%stoe.%s" % ("f" if names is FN else "h", sd), tuple(t), tuple(t + V(0, 0.01, 0)), p, True))
			for i, tag in ((2, "C"), (3, "F"), (4, "T")):
				c = mir(J[i], x)
				bones.append(("ik%s_%s.%s" % (tag, "f" if names is FN else "h", sd), tuple(c), tuple(c + V(0, 0.03, 0)), "root", False))
	arm = fb.armature(s["id"].capitalize() + "Rig", bones)
	fb.auto_weights(body, arm)
	for o in parts:
		fb.parent_groups(o, arm)
	for pb in arm.pose.bones:
		pb.rotation_mode = 'QUATERNION'
	for sd in ("L", "R"):
		for grp, up, mid, tip in (("f", "forearm", "fcannon", "fpaw"), ("h", "shin", "foot", "hpaw")):
			c = arm.pose.bones["%s.%s" % (up, sd)].constraints.new('IK')
			c.target = arm
			c.subtarget = "ikC_%s.%s" % (grp, sd)
			c.chain_count = 2
			for bn, tag in ((mid, "F"), (tip, "T")):
				c2 = arm.pose.bones["%s.%s" % (bn, sd)].constraints.new('DAMPED_TRACK')
				c2.target = arm
				c2.subtarget = "ik%s_%s.%s" % (tag, grp, sd)
				c2.track_axis = 'TRACK_Y'
	rig = Rig(arm, s)
	speeds = animate(rig, s)

	if PREVIEW:
		preview(s, body, parts, arm, rig)
	out = os.path.join(opt.get("out", HERE), "%s.glb" % s["id"])
	fb.export(out)
	print("[quad] exported %s: %d tris, parts %d" % (out, sum(len(p.vertices) - 2 for p in body.data.polygons), len(parts)))
	return speeds


# =========================================================================== animation
class Rig:
	"""Keys a pose given as armature-space values: bone rotations (relative to the parent, about
	the armature axes), the hips' offset, and the three control points of each foot."""

	def __init__(self, arm, s):
		self.arm = arm
		self.s = s
		self.M = {b.name: b.matrix_local.to_3x3() for b in arm.data.bones}
		self.rest = {b.name: b.head_local.copy() for b in arm.data.bones}
		self.legs = {}
		for x, sd in ((1, "L"), (-1, "R")):
			for grp, J in (("f", s["F"]), ("h", s["H"])):
				pts = [mir(p, x) for p in J]
				self.legs[grp + sd] = {"T": pts[4], "r1": pts[3] - pts[4], "r2": pts[2] - pts[3], "top": pts[0], "len": (pts[0] - pts[1]).length + (pts[1] - pts[2]).length}

	def action(self, name, frames):
		act = bpy.data.actions.new(name)
		self.arm.animation_data_create()
		self.arm.animation_data.action = act
		self.cur = act
		return act

	def done(self):
		self.cur.use_fake_user = True
		tr = self.arm.animation_data.nla_tracks.new()
		tr.name = self.cur.name
		tr.strips.new(self.cur.name, 0, self.cur)
		self.arm.animation_data.action = None

	def key(self, frame, pose):
		"""pose: {"rot": {bone: (pitch, roll, yaw)}, "hips": Vector offset, "feet": {leg: (tip, a1, a2)}}"""
		frame -= 1  # keys start at frame 0: the exporter samples from 0, and a first key at 1 came out as a held, doubled first frame (a hitch at every loop)
		rots = pose.get("rot", {})
		feet = pose.get("feet", {})
		for pb in self.arm.pose.bones:
			n = pb.name
			q = Matrix.Identity(3)
			if n in rots:
				p, r, y = rots[n]
				R = rz(y) @ rx(p) @ ry(r)
				q = self.M[n].inverted() @ R @ self.M[n]
			pb.rotation_quaternion = q.to_quaternion()
			pb.keyframe_insert("rotation_quaternion", frame=frame)
			loc = Vector((0, 0, 0))
			if n == "hips" and "hips" in pose:
				loc = self.M[n].inverted() @ Vector(pose["hips"])
			elif n.startswith("ik"):
				tag, rest = n[2], n[4:]          # ikC_f.L -> C, f.L
				leg = rest[0] + rest[2]
				L = self.legs[leg]
				tip, a1, a2 = feet.get(leg, (L["T"], 0.0, 0.0))
				tip = Vector(tip)
				fpos = tip + rx(a1) @ L["r1"]
				cpos = fpos + rx(a2) @ L["r2"]
				want = {"T": tip, "F": fpos, "C": cpos}[tag]
				loc = self.M[n].inverted() @ (want - self.rest[n])
			pb.location = loc
			pb.keyframe_insert("location", frame=frame)


def ease(t):
	return t * t * (3 - 2 * t)


def step_foot(L, u, g, y_off=0.0):
	"""One foot through a stride: u 0..1 from its footfall. Returns (tip, a1, a2).
	On the ground for `duty` of the cycle the foot goes back under the body by S * duty (the body
	travels S a cycle), and the lower leg leans with the whole leg like a pendulum."""
	duty, S, lift = g["duty"], g["S"], g["lift"]
	T0 = L["T"] + V(0, y_off, 0)
	half = S * duty * 0.5
	fore = L["top"].y > 0
	flexmax = g["flexF" if fore else "flexH"]

	def lean(tip):
		top = L["top"] + V(0, 0, -g.get("crouch", 0.0))
		return 0.8 * math.degrees(math.atan2(tip.y - top.y, max(0.01, top.z - tip.z)))
	if u < duty:
		k = u / duty
		tip = T0 + V(0, half * (1.0 - 2.0 * k), 0)
		heel = sstep(0.8, 1.0, k)            # the heel peels off before the toe leaves
		return (tip, -34.0 * heel, lean(tip))
	k = (u - duty) / (1.0 - duty)
	# The swing leaves and meets the ground at the ground's own speed (a Hermite curve whose end
	# slopes are the stance's), so the toe neither drags at lift-off nor skids at the footfall.
	m = max(-1.5 * half, -2.0 * half * (1.0 - duty) / duty)
	k2, k3 = k * k, k * k * k
	fwd = (2 * k3 - 3 * k2 + 1) * -half + (k3 - 2 * k2 + k) * m + (-2 * k3 + 3 * k2) * half + (k3 - k2) * m
	tip = T0 + V(0, fwd, lift * math.sin(math.pi * k) ** 0.6)
	flex = math.sin(math.pi * min(1.0, k * 1.2))
	a1 = -34.0 * (1.0 - k) ** 2 - flexmax * 0.7 * flex + 10.0 * sstep(0.8, 0.92, k) * (1 - sstep(0.92, 1.0, k))
	a2 = lean(tip) - flexmax * flex
	return (tip, a1, a2)


def fit_crouch(rig, g):
	"""The least the body must sink for every planted foot to stay within the leg's reach."""
	for c in range(0, 60):
		g["crouch"] = c * 0.004 * rig.s["F"][0].z / 0.19
		worst = 0.0
		for leg, off in PHASES[g["kind"]].items():
			L = rig.legs[leg]
			for i in range(40):
				u = i / 40.0
				if u >= g["duty"]:
					continue
				tip, a1, a2 = step_foot(L, u, g)
				cpos = tip + rx(a1) @ L["r1"] + rx(a2) @ L["r2"]
				top = L["top"] + V(0, 0, -g["crouch"] - abs(g.get("bob", 0.0)))
				worst = max(worst, (cpos - top).length / L["len"])
		if worst <= 0.985:
			return worst
	return worst


PHASES = {
	"walk": {"hL": 0.0, "fL": 0.25, "hR": 0.5, "fR": 0.75},   # lateral sequence: hind, then the fore on the same side
	"trot": {"hL": 0.0, "fR": 0.0, "hR": 0.5, "fL": 0.5},     # diagonal pairs
	"bound": {"hL": 0.0, "hR": 0.07, "fL": 0.45, "fR": 0.55},  # gallop: hinds drive, fores catch
}


REACH = {}


def gait_pose(rig, g, ph):
	kind = g["kind"]
	feet = {}
	for leg, off in PHASES[kind].items():
		feet[leg] = step_foot(rig.legs[leg], (ph - off) % 1.0, g)
		# How far the leg must stretch for this foot (1 = fully straight): over 1 the foot would lift or drag.
		L = rig.legs[leg]
		tip, a1, a2 = feet[leg]
		cpos = tip + rx(a1) @ L["r1"] + rx(a2) @ L["r2"]
		top = L["top"] + V(0, 0, -g.get("crouch", 0.0))
		REACH[g["kind"] + leg[0]] = max(REACH.get(g["kind"] + leg[0], 0.0), (cpos - top).length / L["len"])
	t = ph * math.tau
	rot = {}
	if kind == "bound":
		# Hinds land and drive (0..0.3): the back is rounded, then stretches as the fores reach.
		gather = math.cos(t)                     # +1 hinds under the body, -1 stretched out
		hips = V(0, 0, g["bob"] * (0.5 - 0.5 * math.cos(t - 1.9)) - g.get("crouch", 0.0))
		rot["hips"] = (-9.0 * gather + 4.0, 0, 0)
		rot["spine"] = (10.0 * gather, 0, 0)
		rot["chest"] = (9.0 * gather, 0, 0)
		rot["neck"] = (-12.0 * gather - 12.0, 0, 0)
		rot["head"] = (4.0 * gather + 6.0, 0, 0)
		for i in range(5):
			rot["tail%d" % i] = (10.0 + 6.0 * gather, 0, 0)
	else:
		n = 2.0
		# The body sinks as each foot takes the weight and rises over the planted leg.
		bob = -g["bob"] * math.cos(n * t - 0.9)
		sway = g.get("sway", 0.0) * math.sin(t + (0.6 if kind == "walk" else 0.0))
		hips = V(sway, 0, bob - g.get("crouch", 0.0))
		yaw = 3.5 * math.sin(t + 0.4) if kind == "walk" else 1.5 * math.sin(t)
		rot["hips"] = (1.2 * math.sin(n * t + 0.6), 2.0 * math.sin(t), yaw)
		rot["spine"] = (0, -2.0 * math.sin(t), -yaw * 0.9)
		rot["chest"] = (-1.2 * math.sin(n * t + 0.6), 0, -yaw * 0.6)
		nod = g.get("nod", 2.0)
		rot["neck"] = (nod * math.sin(n * t - 0.3), 0, yaw * 0.4)
		rot["head"] = (-nod * 0.8 * math.sin(n * t - 0.3), 0, yaw * 0.1)
		for i in range(5):
			rot["tail%d" % i] = (0.0, 0, 5.0 * math.sin(t - 0.5 * i))
	return {"rot": rot, "hips": hips, "feet": feet}


def tail_pose(s, curve, sway=0.0, lift=0.0):
	out = {}
	for i in range(len(s["tail"]) - 1):
		out["tail%d" % i] = ((lift if i == 0 else 0.0) + curve, 0, sway * (0.4 + 0.25 * i))
	return out


def planted(rig, shift=None):
	"""Feet where they stand at rest (optionally moved): {leg: (tip, a1, a2)}."""
	out = {}
	for leg, L in rig.legs.items():
		d = (shift or {}).get(leg, (V(0, 0, 0), 0.0, 0.0))
		out[leg] = (L["T"] + d[0], d[1], d[2])
	return out


def animate(rig, s):
	speeds = {}
	hgt = s["F"][0].z      # shoulder joint height: the animal's scale
	cat = s["id"] == "cat"
	for name, g in s["gaits"].items():
		n = int(round(g["T"] * FPS))
		w = fit_crouch(rig, g)
		print("[quad] %s %s: body sinks %.3f m, legs at %.0f%% of their reach" % (s["id"], name, g["crouch"], w * 100))
		rig.action(name, n)
		for f in range(1, n + 2):
			pose = gait_pose(rig, g, (f - 1) / float(n))
			if cat:
				pose["rot"].update(tail_pose(s, 4.0, 6.0 * math.sin((f - 1) / float(n) * math.tau), 8.0))
			rig.key(f, pose)
		rig.done()
		speeds[name] = round(g["S"] / (n / FPS), 4)

	# Idle (5 s): standing square, breathing, weight eased from one side to the other once, a slow
	# look round and an ear flick. Nothing loops fast enough to read as a tic.
	n = 150
	rig.action("Idle", n)
	for f in range(1, n + 2, 3):
		t = (f - 1) / float(n)
		br = math.sin(t * math.tau * 2)
		shift = math.sin(t * math.tau) * 0.012 * hgt / 0.19
		look = 14.0 * sstep(0.2, 0.32, t) * (1 - sstep(0.62, 0.74, t))
		ear = 22.0 * sstep(0.44, 0.46, t) * (1 - sstep(0.47, 0.5, t))
		rot = {"hips": (0, shift * 60, 0), "chest": (0.6 * br, 0, 0), "neck": (0.8 * br, 0, look * 0.4), "head": (-1.0 * br, 0, look * 0.6), "ear.L": (0, 0, ear), "ear.R": (0, 0, -ear * 0.3)}
		if cat:
			rot.update(tail_pose(s, 3.0 + 2.0 * math.sin(t * math.tau), 10.0 * math.sin(t * math.tau), 4.0))
		elif s["id"] == "fox":
			rot.update(tail_pose(s, 0.0, 4.0 * math.sin(t * math.tau), 0.0))
		else:
			fl = 30.0 * sstep(0.8, 0.82, t) * (1 - sstep(0.86, 0.9, t))
			rot.update({"tail0": (fl, 0, 0)})
		rig.key(f, {"rot": rot, "hips": V(shift, 0, 0.002 * br * hgt / 0.19), "feet": planted(rig)})
	rig.done()

	if "Eating" in s["extra"]:
		# Head down to the ground, one forefoot a little forward, small pulls of the head as it crops.
		deer = s["id"] != "fox"
		n = 120
		rig.action("Eating", n)
		for f in range(1, n + 2, 3):
			t = (f - 1) / float(n)
			crop = math.sin(t * math.tau * 4) * (1.0 if 0.1 < t < 0.9 else 0.0)
			step = planted(rig, {"fL": (V(0, 0.1 * hgt, 0), 0.0, 0.0), "fR": (V(0, -0.04 * hgt, 0), 0.0, 0.0)})
			if deer:
				rot = {"chest": (-10, 0, 0), "neck": (-88 + 3 * crop, 0, 6 * math.sin(t * math.tau)), "head": (-20 - 5 * crop, 0, 0), "hips": (-2, 0, 0)}
			else:
				rot = {"chest": (-8, 0, 0), "neck": (-58 + 3 * crop, 0, 5 * math.sin(t * math.tau)), "head": (-28 - 4 * crop, 0, 0), "hips": (-2, 0, 0)}
				rot.update(tail_pose(s, 0.0, 3.0 * math.sin(t * math.tau), 0.0))
			rig.key(f, {"rot": rot, "hips": V(0, 0.01 * hgt, -0.02 * hgt), "feet": step})
		rig.done()

	if "Sit" in s["extra"]:
		k = hgt / 0.185

		def sit(extra=None, feet_extra=None, t=0.0):
			# Haunches on the ground, hind feet flat beside them, forelegs straight under the chest.
			drop = V(0, 0.0, -0.122 * k)
			rot = {"hips": (46, 0, 0), "spine": (-2, 0, 0), "chest": (-14, 0, 0), "neck": (0, 0, 0), "head": (-30, 0, 0)}
			if cat:
				rot.update({"tail0": (-62, 0, 30), "tail1": (0, 0, 38), "tail2": (0, 0, 42), "tail3": (0, 0, 40), "tail4": (6 * math.sin(t * math.tau), 0, 30)})
			else:
				rot.update({"tail0": (-45, 0, 40), "tail1": (0, 0, 35), "tail2": (0, 0, 30), "tail3": (0, 0, 25), "tail4": (0, 0, 20)})
			feet = planted(rig, {
				"hL": (V(0.014 * k, 0.062 * k, 0), 0.0, 68.0), "hR": (V(-0.014 * k, 0.062 * k, 0), 0.0, 68.0),
				"fL": (V(-0.006 * k, -0.058 * k, 0), 0.0, 0.0), "fR": (V(0.006 * k, -0.058 * k, 0), 0.0, 0.0)})
			if extra:
				rot.update(extra)
			if feet_extra:
				feet.update(feet_extra)
			return {"rot": rot, "hips": drop, "feet": feet}
		n = 150
		rig.action("Sit", n)
		for f in range(1, n + 2, 5):
			t = (f - 1) / float(n)
			look = 16.0 * sstep(0.3, 0.42, t) * (1 - sstep(0.7, 0.82, t))
			rig.key(f, sit({"head": (-30, 0, look * 0.6), "neck": (0 + 0.6 * math.sin(t * math.tau * 2), 0, look * 0.4)}, t=t))
		rig.done()
		if cat:
			n = 75
			rig.action("Groom", n)
			LF = rig.legs["fL"]
			for f in range(1, n + 2, 3):
				t = (f - 1) / float(n)
				lick = math.sin(t * math.tau * 3)
				paw = V(0.02, 0.085, 0.2 + 0.006 * lick)   # the forepaw lifted to the mouth
				rig.key(f, sit({"neck": (-30, 0, -6), "head": (-52 + 6 * lick, 0, -8)},
					{"fL": (paw, -95.0, -60.0)}, t))
			rig.done()
			n = 60
			rig.action("Pet", n)
			for f in range(1, n + 2, 3):
				t = (f - 1) / float(n)
				rig.key(f, sit({"neck": (10, 0, 0), "head": (-8 + 4 * math.sin(t * math.tau * 2), 6 * math.sin(t * math.tau), 0),
					"ear.L": (0, 0, 12), "ear.R": (0, 0, -12), "tail0": (-20, 0, 0), "tail3": (15, 0, 0), "tail4": (20, 0, 12 * math.sin(t * math.tau * 2))}, t=t))
			rig.done()

	if "Rest" in s["extra"]:
		# Lying on the chest with the legs folded under, as deer do: "Rest" head up and looking about,
		# "Sleep" the neck laid back along the flank. (fauna/fauna_life.gd sleep; it plays these by name.)
		n = 180
		fold = planted(rig, {
			"fL": (V(0.03, -0.1, 0.012), -104.0, -86.0), "fR": (V(-0.024, -0.07, 0.012), -104.0, -86.0),
			"hL": (V(0.075, 0.26, 0.014), 50.0, 80.0), "hR": (V(-0.05, 0.31, 0.014), 50.0, 80.0)})
		for name in ("Rest", "Sleep"):
			rig.action(name, n)
			for f in range(1, n + 2, 6):
				t = (f - 1) / float(n)
				br = math.sin(t * math.tau * 2)
				rot = {"hips": (3.0, 5.0, 0), "spine": (-1.0, 0, 0)}
				if name == "Rest":
					look = 26.0 * sstep(0.2, 0.3, t) * (1 - sstep(0.55, 0.66, t))
					ear = 24.0 * sstep(0.4, 0.42, t) * (1 - sstep(0.45, 0.48, t))
					rot.update({"chest": (0.7 * br, -4.0, 0), "neck": (-6 + 0.8 * br, 0, look * 0.5), "head": (4 - 0.8 * br, 0, look * 0.6), "ear.L": (0, 0, ear), "ear.R": (0, 0, -ear * 0.4)})
				else:
					rot.update({"chest": (0.7 * br, -4.0, 12), "neck": (-52 + 0.8 * br, 0, 112), "head": (-20, 0, 50), "ear.L": (-24, 0, 10), "ear.R": (-24, 0, -10)})
				rig.key(f, {"rot": rot, "hips": V(0, 0, -0.408 + 0.003 * br), "feet": fold})
			rig.done()

	if "Curl" in s["extra"]:
		# A sleeping fox: curled on the ground, nose under the brush.
		k = hgt / 0.185
		n = 150
		rig.action("Sleep", n)
		for f in range(1, n + 2, 6):
			t = (f - 1) / float(n)
			br = math.sin(t * math.tau * 2)
			rot = {"hips": (3, 0, 14), "spine": (0, 0, -9), "chest": (-4 + 1.0 * br, 0, -17), "neck": (-66, 0, -84), "head": (10, 0, -62),
				"tail0": (-14, 0, 82), "tail1": (0, 0, 52), "tail2": (4, 0, 34), "tail3": (8, 0, 24), "tail4": (10, 0, 16), "ear.L": (-16, 0, 8), "ear.R": (-16, 0, -8)}
			feet = planted(rig, {
				"hL": (V(0.016 * k, 0.05 * k, 0.004), 0.0, 74.0), "hR": (V(0.0, 0.05 * k, 0.004), 0.0, 74.0),
				"fL": (V(0.02 * k, 0.0, 0.006), -20.0, -84.0), "fR": (V(0.02 * k, 0.0, 0.006), -20.0, -84.0)})
			rig.key(f, {"rot": rot, "hips": V(0, 0, (-0.141 + 0.0015 * br) * k), "feet": feet})
		rig.done()

	if cat:
		# Sleep: lying on the chest, legs folded under, chin on the forepaws, tail round the side.
		k = hgt / 0.185
		n = 120
		rig.action("Sleep", n)
		for f in range(1, n + 2, 6):
			t = (f - 1) / float(n)
			br = math.sin(t * math.tau * 2)
			rot = {"hips": (4, 0, 12), "spine": (-2, 0, -20), "chest": (-2 + 1.0 * br, 0, -22), "neck": (-30, 0, -30), "head": (-8, 0, -26),
				"tail0": (-6, 0, 55), "tail1": (0, 0, 50), "tail2": (0, 0, 45), "tail3": (0, 0, 40), "tail4": (0, 0, 30), "ear.L": (0, 0, 8), "ear.R": (0, 0, -8)}
			feet = planted(rig, {
				"hL": (V(0.016 * k, 0.045 * k, 0), 0.0, 66.0), "hR": (V(-0.006 * k, 0.045 * k, 0), 0.0, 66.0),
				"fL": (V(0.0, 0.035 * k, 0.004), 0.0, -78.0), "fR": (V(0.0, 0.035 * k, 0.004), 0.0, -78.0)})
			rig.key(f, {"rot": rot, "hips": V(0, 0, (-0.128 + 0.0015 * br) * k), "feet": feet})
		rig.done()
		# Stretch: forelegs out in front, chest down, rump up, then back.
		n = 75
		rig.action("Stretch", n)
		for f in range(1, n + 2, 3):
			t = (f - 1) / float(n)
			a = sstep(0.0, 0.3, t) * (1 - sstep(0.7, 1.0, t))
			rot = {"hips": (-16 * a, 0, 0), "spine": (-6 * a, 0, 0), "chest": (4 * a, 0, 0), "neck": (22 * a, 0, 0), "head": (6 * a, 0, 0)}
			rot.update(tail_pose(s, 6.0 * a, 0.0, 30.0 * a))
			feet = planted(rig, {"fL": (V(0, 0.07 * a * k, 0), 0.0, 0.0), "fR": (V(0, 0.085 * a * k, 0), 0.0, 0.0)})
			rig.key(f, {"rot": rot, "hips": V(0, -0.012 * a * k, 0.012 * a * k), "feet": feet})
		rig.done()
	return speeds


# =========================================================================== preview
def preview(s, body, parts, arm, rig):
	"""Cycles stills of the poses (not the game's shader: tools/fauna_lineup.tscn shows that)."""
	pv = fb.material("Prev", (1, 1, 1, 1), 0.75)
	nt = pv.node_tree
	at = nt.nodes.new("ShaderNodeVertexColor")
	at.layer_name = "Prev"
	nt.links.new(at.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
	objs = [body] + parts
	keep = {}
	for o in objs:
		keep[o.name] = o.data.materials[0]
		src = o.data.color_attributes.get("Col")
		pa = o.data.color_attributes.new("Prev", 'FLOAT_COLOR', 'POINT')
		for i in range(len(o.data.vertices)):
			c = src.data[i].color if src else (0.5, 0.5, 0.5, 1)
			if keep[o.name].name == "Fur":
				base, stripe, white = lin((0.5, 0.42, 0.32)), lin((0.2, 0.16, 0.12)), lin((0.88, 0.85, 0.78))
				st = sstep(0.25, 0.75, c[1])
				wh = sstep(0.58, 0.82, c[0])
				col = mixc(mixc(base, stripe, st), white, wh)
				col = tuple(k * (0.55 + 0.45 * c[3]) for k in col)
			elif keep[o.name].name == "Eye":
				col = lin((0.12, 0.1, 0.04))
			else:
				col = c[:3]
			pa.data[i].color = (col[0], col[1], col[2], 1)
		o.data.materials[0] = pv
	sp = s["spine"]
	ctr = V(0, (sp[0].y + sp[5].y) * 0.5, sp[1].z * 0.62)
	size = (sp[5].y - sp[0].y) + 0.3 * sp[1].z
	names = [a.name for a in bpy.data.actions]
	shots = opt.get("shots", ",".join(names)).split(",")
	for an in shots:
		if an not in bpy.data.actions:
			continue
		act = bpy.data.actions[an]
		arm.animation_data.action = act
		n = int(act.frame_range[1])
		frames = [1] if an in ("Sit", "Sleep", "Rest", "Idle", "Pet") else [1, 1 + n // 4, 1 + n // 2, 1 + (3 * n) // 4]
		for fi, fr in enumerate(frames):
			bpy.context.scene.frame_set(fr)
			if an in ("Rest", "Sleep"):  # lying down: from the other side and from above too, on the ground
				if not bpy.data.objects.get("Ground"):
					bpy.ops.mesh.primitive_plane_add(size=6)
					bpy.context.object.name = "Ground"
				low = V(0, ctr.y, ctr.z * 0.4)
				fb.preview(os.path.join(PREVIEW, "%s_%s_b.png" % (s["id"], an.lower())), low + V(-size * 1.7, size * 0.7, size * 0.7), low, res=(480, 360), samples=10)
				fb.preview(os.path.join(PREVIEW, "%s_%s_c.png" % (s["id"], an.lower())), low + V(size * 0.9, size * 0.9, size * 1.5), low, res=(480, 360), samples=10)
			fb.preview(os.path.join(PREVIEW, "%s_%s_%d.png" % (s["id"], an.lower(), fi)), ctr + V(size * 1.9, size * 0.5, size * 0.35), ctr, res=(480, 360), samples=10)
	arm.animation_data.action = bpy.data.actions["Idle"]
	bpy.context.scene.frame_set(1)
	fb.preview(os.path.join(PREVIEW, "%s_front.png" % s["id"]), ctr + V(size * 0.9, size * 1.8, size * 0.5), ctr, res=(480, 360), samples=10)
	fb.preview(os.path.join(PREVIEW, "%s_face.png" % s["id"]), s["HEAD"] + V(size * 0.28, size * 0.5, size * 0.1), s["HEAD"], res=(480, 360), samples=10)
	arm.animation_data.action = None
	for o in objs:
		o.data.materials[0] = keep[o.name]
		o.data.color_attributes.remove(o.data.color_attributes["Prev"])
		o.data.color_attributes.active_color = o.data.color_attributes["Col"]
		o.data.color_attributes.render_color_index = 0
	bpy.data.materials.remove(pv)
	for o in ("PrevCam", "PrevSun", "Ground"):
		if bpy.data.objects.get(o):
			bpy.data.objects.remove(bpy.data.objects[o])


SPECS = {"cat": spec_cat, "deer": lambda: spec_deer(False), "stag": lambda: spec_deer(True), "fox": spec_fox}
gaits_path = os.path.join(HERE, "gaits.json")
all_speeds = json.load(open(gaits_path)) if os.path.exists(gaits_path) else {}
for sid in ONLY:
	fb.reset()
	bpy.context.scene.render.fps = int(FPS)  # the exporter times keys by the scene rate (24 by default)
	all_speeds[sid] = build(SPECS[sid]())
json.dump(all_speeds, open(gaits_path, "w"), indent=1, sort_keys=True)
print("[quad] gaits", all_speeds)
