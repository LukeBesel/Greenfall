"""Ochre's own animals (data/planets/ochre/fauna.json): the dune gazelle as a skinned quadruped
(build_quad.py's skeleton, gaits and exporter with this file's proportions, coat and a lying "Rest"), and
the jerboa, sandgrouse, tortoise and kite as sculpted parts (build_small.py's Part and solids).

Run: blender -b --python art/models/fauna/build_ochre.py -- [--only=gazelle,jerboa,sandgrouse,tortoise,kite] [--preview=DIR]
Then: godot --headless --path . --import   and   godot --headless --path . -s tools/bake_fauna.gd -- ochre
Small animals are authored in game coordinates (x right, y up, -z forward), the gazelle in
build_quad's (+y forward, z up). Colours are muted, eyes small and dark, no painted glints.
"""
import bpy
import bmesh
import sys
import os
import math
import json
from mathutils import Vector, Matrix, Euler, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(HERE)
import fauna_blend as fb

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opt = {a.split("=")[0].lstrip("-"): (a.split("=", 1)[1] if "=" in a else "1") for a in args}
ONLY = [x for x in opt.get("only", "gazelle,jerboa,sandgrouse,tortoise,kite").split(",") if x]


def borrow(name, until):
	"""The helpers of a sibling builder, without the builds at the end of its file."""
	src = open(os.path.join(HERE, name)).read()
	ns = {"__file__": os.path.join(HERE, name), "__name__": name[:-3]}
	exec(compile(src[:src.index(until)], name, "exec"), ns)
	return ns


S = borrow("build_small.py", "# ----------------------------------------------------------------------------------- main")
Q = borrow("build_quad.py", "SPECS = {")
Part, rot_bm, G = S["Part"], S["rot_bm"], S["G"]
mixc, sstep, fbm, asis = Q["mixc"], Q["sstep"], Q["fbm"], Q["asis"]


def V(x, y, z):
	return Vector((x, y, z))


def rgba(c, a=0.0):
	return (c[0], c[1], c[2], a)


def var(co, c, s, amt=0.06):
	k = 1.0 + amt * noise.noise(co * s)
	return tuple(max(0.0, min(1.0, v * k)) for v in c)


def build_small(parts, root_name):
	"""build_small.build with each part's own triangle budget (part.tris)."""
	root = fb.link(bpy.data.objects.new(root_name, None))
	mat = fb.material("Mat", (1, 1, 1, 1), 0.7)
	gl = fb.material("Gloss", (0.05, 0.05, 0.05, 1), 0.05)
	total = 0
	for p in parts:
		bm = bmesh.new()
		for s in p.solids:
			fb.merge_bm(bm, s)
		o = fb.mesh_obj(p.name, bm, gl if p.gloss else mat)
		fb.activate(o)
		if p.voxel:
			r = o.modifiers.new("r", 'REMESH')
			r.mode = 'VOXEL'
			r.voxel_size = p.voxel
			sm = o.modifiers.new("s", 'SMOOTH')
			sm.factor = 0.7
			sm.iterations = p.smooth
		if p.sub:
			o.modifiers.new("ss", 'SUBSURF').levels = p.sub
		for m in list(o.modifiers):
			bpy.ops.object.modifier_apply(modifier=m.name)
		if getattr(p, "shape", None):
			o.data.update()
			for v, q in [(v, p.shape(v.co.copy(), v.normal.copy())) for v in o.data.vertices]:
				v.co = q
			o.data.update()
		tris = sum(len(f.vertices) - 2 for f in o.data.polygons)
		want = getattr(p, "tris", 300)
		if tris > want:
			o.modifiers.new("d", 'DECIMATE').ratio = want / tris
			bpy.ops.object.modifier_apply(modifier="d")
		total += sum(len(f.vertices) - 2 for f in o.data.polygons)
		bpy.ops.object.shade_smooth()
		fb.colors(o, lambda co, n: p.color(co, n))
		o.data.transform(Matrix.Translation(-p.pivot))
		o.data.transform(G)
		o.location = G @ p.pivot
		o.parent = root
	print("[ochre] %s: %d triangles" % (root_name, total))
	return root


def part(name, pivot, solids, color, tris, **kw):
	shape = kw.pop("shape", None)
	p = Part(name, pivot, solids, color, **kw)
	p.tris, p.shape = tris, shape
	return p


def eye(name, piv, ec, r):
	return part(name, piv, [fb.ellipsoid(ec, V(r * 0.75, r, r), segs=10, rings=7)], lambda co, n: (0.03, 0.022, 0.016, 0), 110, gloss=True)


# ----------------------------------------------------------------------------------- gazelle
def spec_gazelle():
	"""A dorcas gazelle: 62 cm at the withers, thin long legs, a slender upright neck, ringed horns
	that sweep back and turn in, a dark band between the sandy flank and the white belly."""
	s = {"id": "gazelle", "mat": "FurBaked", "voxel": 0.0085, "tris": 6500}
	s["F"] = [V(0.064, 0.262, 0.5), V(0.062, 0.208, 0.4), V(0.055, 0.232, 0.224), V(0.055, 0.229, 0.056), V(0.055, 0.255, 0.004)]
	s["H"] = [V(0.062, -0.238, 0.545), V(0.068, -0.165, 0.412), V(0.057, -0.298, 0.276), V(0.057, -0.276, 0.06), V(0.057, -0.25, 0.004)]
	s["Fr"] = [(0.04, 0.029), (0.0235, 0.0145), (0.0112, 0.0105), (0.0118, 0.0135)]
	s["Hr"] = [(0.056, 0.032), (0.028, 0.0145), (0.0122, 0.011), (0.0118, 0.0135)]
	s["spine"] = [V(0, -0.245, 0.578), V(0, -0.04, 0.57), V(0, 0.16, 0.564), V(0, 0.27, 0.578), V(0, 0.385, 0.785), V(0, 0.55, 0.778)]
	s["tail"] = [V(0, -0.345, 0.59), V(0, -0.375, 0.55), V(0, -0.39, 0.5), V(0, -0.395, 0.455)]
	s["tail_r"] = [0.015, 0.0125, 0.0115, 0.006]
	HEAD = V(0, 0.42, 0.83)
	s["HEAD"] = HEAD
	P = []
	P.append(fb.ellipsoid((0, 0.17, 0.502), (0.086, 0.155, 0.124)))
	P.append(fb.capsule((0, -0.16, 0.522), (0, 0.12, 0.512), 0.083, 0.09))
	P.append(fb.ellipsoid((0, -0.03, 0.512), (0.088, 0.24, 0.104)))          # one long line from shoulder to croup
	P.append(fb.ellipsoid((0, -0.09, 0.503), (0.076, 0.15, 0.078)))
	P.append(fb.ellipsoid((0, -0.255, 0.543), (0.084, 0.105, 0.098)))
	P.append(fb.ellipsoid((0, 0.24, 0.582), (0.043, 0.08, 0.044)))
	P.append(fb.capsule((0, 0.255, 0.545), (0, 0.33, 0.68), 0.066, 0.045))
	P.append(fb.capsule((0, 0.33, 0.68), (0, 0.4, 0.8), 0.045, 0.037))
	P.append(fb.ellipsoid(HEAD, (0.04, 0.054, 0.042)))
	P.append(fb.capsule(HEAD + V(0, 0.03, -0.01), HEAD + V(0, 0.122, -0.052), 0.031, 0.0185))
	P.append(fb.ellipsoid(HEAD + V(0, 0.05, -0.036), (0.019, 0.047, 0.014)))
	for x in (-1, 1):
		P.append(fb.ellipsoid(HEAD + V(0.024 * x, 0.015, -0.014), (0.016, 0.031, 0.023)))
		P.append(fb.ellipsoid(HEAD + V(0.026 * x, 0.025, 0.016), (0.012, 0.018, 0.009)))
		P.append(fb.ellipsoid(V(0.064 * x, 0.25, 0.505), (0.036, 0.066, 0.1), rot=(22, 0, 0)))
		P.append(fb.ellipsoid(V(0.061 * x, -0.222, 0.49), (0.047, 0.088, 0.118), rot=(-25, 0, 0)))
		P.append(fb.ellipsoid(V(0.057 * x, -0.298, 0.276), (0.0145, 0.0225, 0.0225)))
		P.append(fb.ellipsoid(V(0.055 * x, 0.232, 0.224), (0.0155, 0.0165, 0.02)))
	s["solids"] = P
	s["paw"] = None
	sand, dark, white = (0.62, 0.475, 0.335), (0.3, 0.215, 0.155), (0.86, 0.82, 0.74)

	def face(parts):
		for x in (-1, 1):
			ec = HEAD + V(0.0305 * x, 0.031, 0.005)
			e = fb.mesh_obj("Eye%d" % x, fb.ellipsoid(ec, (0.0085, 0.0115, 0.0098), segs=14, rings=9), fb.material("Gloss"))
			fb.colors(e, lambda co, n: asis((0.05, 0.035, 0.025)) + (1,))
			fb.bind_rigid(e, "head")
			parts.append(e)
			eb = HEAD + V(0.031 * x, -0.03, 0.024)
			ear = fb.mesh_obj("Ear%d" % x, Q["ear_bm"](eb, eb + V(0.052 * x, -0.03, 0.09), 0.043, 0.24), fb.material("FurBaked"))
			Q["bmesh_turn"](ear, eb, -40 * x)

			def earc(co, n, x=x, eb=eb):
				inner = sstep(0.1, 0.6, n.y * 0.77 + n.x * x * 0.64)
				c = mixc((0.56, 0.44, 0.32), (0.76, 0.69, 0.6), inner)
				return asis(mixc(c, dark, sstep(0.07, 0.1, co.z - eb.z) * 0.5)) + (1,)
			fb.colors(ear, earc)
			fb.bind_rigid(ear, "ear.L" if x > 0 else "ear.R")
			parts.append(ear)
			# Horns, 24 cm: up and back, out a little, the tips turning in and forward.
			h = [HEAD + V(0.016 * x, 0.002, 0.034)]
			for d in ((0.005, -0.026, 0.05), (0.01, -0.036, 0.05), (0.009, -0.026, 0.05), (0.0, -0.004, 0.045), (-0.008, 0.01, 0.034)):
				h.append(h[-1] + V(d[0] * x, d[1], d[2]))
			rr = [0.0105, 0.0098, 0.0086, 0.0068, 0.0048, 0.0018]
			bm = bmesh.new()
			for i in range(5):
				# Two or three rings to a segment: slightly thicker knots on the horn.
				for k in range(3):
					a, b = h[i].lerp(h[i + 1], k / 3.0), h[i].lerp(h[i + 1], (k + 1) / 3.0)
					ra, rb = rr[i] + (rr[i + 1] - rr[i]) * k / 3.0, rr[i] + (rr[i + 1] - rr[i]) * (k + 1) / 3.0
					bump = 1.13 if i < 3 else 1.0
					c = bmesh.new()
					bmesh.ops.create_cone(c, cap_ends=True, segments=8, radius1=ra * bump, radius2=rb * 0.96, depth=(b - a).length * 1.04)
					q = V(0, 0, 1).rotation_difference((b - a).normalized())
					bmesh.ops.transform(c, matrix=Matrix.Translation((a + b) * 0.5) @ q.to_matrix().to_4x4(), verts=c.verts)
					fb.merge_bm(bm, c)
			hn = fb.mesh_obj("Horn%d" % x, bm, fb.material("FurBaked"))
			fb.colors(hn, lambda co, n, z0=h[0].z: asis(mixc((0.24, 0.195, 0.16), (0.38, 0.32, 0.265), (co.z - z0) / 0.2)) + (1,))
			fb.bind_rigid(hn, "head")
			Q["activate_smooth"](hn)
			parts.append(hn)
		nose = fb.mesh_obj("Nose", fb.ellipsoid(HEAD + V(0, 0.1355, -0.05), (0.013, 0.008, 0.0095), segs=12, rings=8), fb.material("Gloss"))
		fb.colors(nose, lambda co, n: asis((0.09, 0.07, 0.065)) + (1,))
		fb.bind_rigid(nose, "head")
		parts.append(nose)
		return []
	s["face"] = face

	def coat(co, n):
		x, y, z = co.x, co.y, co.z
		c = mixc(sand, (0.54, 0.405, 0.285), sstep(0.3, 0.95, n.z) * 0.5)
		rel = co - HEAD
		torso = y < 0.3 and z > 0.36
		if torso:
			# The belly line: a clean edge that rises to the thigh, with the dark band just above it.
			line = 0.468 + 0.03 * sstep(0.02, -0.2, y) + 0.004 * fbm(co, 18.0)
			band = sstep(line - 0.006, line + 0.004, z) * sstep(line + 0.05, line + 0.034, z) * sstep(0.215, 0.17, y) * sstep(-0.2, -0.14, y)
			c = mixc(c, dark, band * 0.8)
			c = mixc(c, white, sstep(line + 0.004, line - 0.006, z) * sstep(0.27, 0.2, y) * sstep(-0.25, -0.2, y))
			c = mixc(c, white, sstep(0.032, 0.018, abs(x)) * sstep(0.0, -0.6, n.z))
		leg = sstep(0.4, 0.33, z)
		if leg > 0:
			inner = sstep(0.1, 0.7, -n.x * (1 if x > 0 else -1))
			c = mixc(c, mixc((0.66, 0.53, 0.4), white, inner * 0.8), leg)
		rump = sstep(0.115, 0.075, (V(x * 0.8, y, z) - V(0, -0.352, 0.52)).length) * sstep(0.1, -0.35, n.y)
		c = mixc(c, white, rump)
		if y < -0.335 and abs(x) < 0.022 and z < 0.6:
			c = mixc((0.46, 0.34, 0.24), (0.13, 0.1, 0.085), sstep(0.57, 0.52, z))      # the tail
		if y > 0.36 and z > 0.7:
			# Face: a pale stripe from the brow to the muzzle over a dark one from the eye down.
			fwd = rel.y
			lift = rel.z + 0.44 * max(0.0, fwd - 0.02)
			c = mixc(c, (0.52, 0.35, 0.24), sstep(0.016, 0.006, abs(x)) * sstep(0.0, 0.03, fwd))
			c = mixc(c, white, sstep(0.01, 0.017, abs(x)) * sstep(0.0, 0.01, lift) * sstep(0.0, 0.02, fwd) * 0.85)
			c = mixc(c, dark, sstep(0.009, 0.003, abs(lift + 0.006)) * sstep(0.03, 0.045, fwd) * sstep(0.115, 0.09, fwd) * sstep(0.008, 0.014, abs(x)) * 0.85)
			c = mixc(c, white, sstep(-0.018, -0.028, lift) * sstep(-0.01, 0.02, fwd))
		elif y > 0.24 and z > 0.5:
			c = mixc(c, white, sstep(0.034, 0.016, abs(x)) * sstep(0.1, 0.6, n.y - n.z * 0.3) * 0.8)   # throat
		if z < 0.03:
			c = mixc(c, (0.1, 0.085, 0.075), sstep(0.032, 0.02, z))
		c = tuple(k * (0.96 + 0.08 * fbm(co, 16.0)) for k in c)
		occ = 0.8 + 0.2 * max(0.0, min(1.0, n.z * 0.7 + 0.6))
		return asis(tuple(k * occ for k in c)) + (1,)
	s["color"] = coat
	s["gaits"] = {
		"Walk": {"kind": "walk", "T": 0.94, "S": 0.54, "duty": 0.62, "lift": 0.065, "bob": 0.01, "sway": 0.006, "flexF": 70, "flexH": 40, "nod": 5},
		"Gallop": {"kind": "bound", "T": 0.42, "S": 2.3, "duty": 0.3, "lift": 0.15, "bob": 0.12, "flexF": 110, "flexH": 60},
	}
	s["extra"] = ["Idle"]
	return s


def animate_gazelle(rig, s):
	speeds = Q_ANIMATE(rig, s)
	# Eating (5 s): one forefoot ahead, the muzzle at the ground, small pulls, a step of the head aside.
	n = 150
	rig.action("Eating", n)
	for f in range(1, n + 2, 3):
		t = (f - 1) / float(n)
		crop = math.sin(t * math.tau * 5) * (1.0 if 0.1 < t < 0.9 else 0.0)
		side = 9.0 * math.sin(t * math.tau)
		feet = Q["planted"](rig, {"fL": (V(0, 0.1, 0), 0.0, -8.0), "fR": (V(0, -0.05, 0), 0.0, 4.0)})
		rot = {"hips": (-7, 0, 0), "chest": (-15, 0, 0), "neck": (-84 + 2.5 * crop, 0, side), "head": (12 - 5 * crop, 0, side * 0.4), "ear.L": (0, 0, 8 * crop)}
		rig.key(f, {"rot": rot, "hips": V(0, 0.015, -0.03), "feet": feet})
	rig.done()
	# Rest (6 s): lying on the chest in the heat, legs folded under, head up; a slow look round, an ear flick.
	n = 180
	rig.action("Rest", n)
	for f in range(1, n + 2, 4):
		t = (f - 1) / float(n)
		br = math.sin(t * math.tau * 3)
		look = 30.0 * (sstep(0.12, 0.24, t) * (1 - sstep(0.42, 0.52, t)) - 0.8 * sstep(0.6, 0.7, t) * (1 - sstep(0.88, 0.97, t)))
		ear = 26.0 * sstep(0.3, 0.315, t) * (1 - sstep(0.33, 0.36, t))
		rot = {"hips": (-1, 3, 0), "chest": (2 + 0.5 * br, 0, 0), "neck": (4 + 0.6 * br, 0, look * 0.4), "head": (-6 - 0.6 * br, 0, look * 0.6),
			"ear.L": (0, 0, ear), "ear.R": (0, 0, -ear * 0.4), "tail0": (-12, 0, 0)}
		feet = Q["planted"](rig, {
			"hL": (V(0.03, 0.2, 0.012), 50.0, 84.0), "hR": (V(-0.012, 0.17, 0.012), 50.0, 84.0),
			"fL": (V(-0.004, -0.115, 0.012), -40.0, -84.0), "fR": (V(0.004, -0.1, 0.012), -40.0, -84.0)})
		rig.key(f, {"rot": rot, "hips": V(0, 0, -0.372 + 0.0015 * br), "feet": feet})
	rig.done()
	return speeds


Q_ANIMATE = Q["animate"]


def build_gazelle():
	fb.reset()
	bpy.context.scene.render.fps = 30
	Q["PREVIEW"] = opt.get("preview", "")
	Q["opt"].setdefault("shots", "Idle,Rest,Walk,Gallop,Eating")
	Q["animate"] = animate_gazelle
	speeds = Q["build"](spec_gazelle())
	path = os.path.join(HERE, "gaits.json")
	allg = json.load(open(path))
	allg["gazelle"] = speeds
	with open(path, "w") as f:
		json.dump(allg, f, indent=1, sort_keys=True)


# ----------------------------------------------------------------------------------- jerboa
def jerboa_parts():
	"""A great jerboa sitting up on its long hind feet: an egg of a body, a blunt head, tall ears,
	tiny hands held to the chest and a tail longer than itself with a black and white brush.
	Hind legs and tail are "FRONT" parts: in a leap the shader swings the feet back and the tail up."""
	sand, back, white = (0.75, 0.655, 0.53), (0.61, 0.515, 0.4), (0.92, 0.89, 0.83)
	parts = []

	def furc(co, n):
		c = mixc(sand, back, sstep(0.1, 0.8, n.y))
		c = mixc(c, white, sstep(-0.05, -0.45, n.y - 0.35 * n.z * -1.0) if n.z < 0.2 else sstep(-0.35, -0.7, n.y))
		return rgba(var(co, c, 90.0), 1.0)
	b1 = fb.ellipsoid(V(0, 0.098, 0.022), V(0.049, 0.05, 0.064))
	rot_bm(b1, (22, 0, 0), V(0, 0.098, 0.022))
	body = [b1, fb.ellipsoid(V(0, 0.125, -0.03), V(0.036, 0.039, 0.042))]
	parts.append(part("BODY", V(0, 0, 0), body, furc, 620, voxel=0.004, smooth=7))
	hp = V(0, 0.142, -0.045)
	c = V(0, 0.166, -0.066)
	head = [fb.ellipsoid(c, V(0.033, 0.031, 0.036)), fb.ellipsoid(c + V(0, -0.009, -0.028), V(0.019, 0.017, 0.02)), fb.capsule(hp + V(0, -0.012, 0.012), c, 0.03, 0.028, segs=12)]

	def headc(co, n):
		r = co - c
		k = mixc(sand, back, sstep(0.2, 0.8, n.y) * 0.8)
		k = mixc(k, white, sstep(-0.008, -0.02, r.y) * sstep(0.016, -0.006, r.z))
		k = mixc(k, white, sstep(0.016, 0.008, (V(abs(r.x), r.y, r.z) - V(0.027, 0.012, 0.012)).length) * 0.8)  # the pale spot behind the eye
		return rgba(var(co, k, 90.0), 1.0)
	parts.append(part("HEAD", hp, head, headc, 480, voxel=0.0032, smooth=5))
	ears = []
	for x in (-1, 1):
		eb = c + V(0.017 * x, 0.022, 0.012)
		e = fb.capsule(eb, eb + V(0.015 * x, 0.06, 0.018), 0.0118, 0.0082, segs=10)
		bmesh.ops.scale(e, vec=(1.0, 1.0, 0.34), space=Matrix.Translation(-eb), verts=e.verts)
		rot_bm(e, (14, 0, 0), eb)
		ears.append(e)

	def earc(co, n):
		k = mixc((0.63, 0.53, 0.42), (0.74, 0.62, 0.53), sstep(0.2, -0.5, n.z))
		return rgba(mixc(k, (0.45, 0.37, 0.29), sstep(0.07, 0.09, co.y - c.y) * 0.6), 0.6)
	parts.append(part("HEAD2__", hp, ears, earc, 260))
	parts.append(part("HEAD3__", hp, [fb.ellipsoid(c + V(0, -0.006, -0.0475), V(0.0055, 0.0045, 0.0035), segs=8, rings=5)], lambda co, n: (0.4, 0.29, 0.25, 0), 60))
	for x in (-1, 1):
		parts.append(eye("HEAD%d__" % (5 + x), hp, c + V(0.0265 * x, 0.004, -0.0145), 0.0088))
		# Thigh, shin back to the hock, and the long foot under it all.
		hip, knee = V(0.036 * x, 0.082, 0.032), V(0.047 * x, 0.062, -0.012)
		hock, ball, toe = V(0.043 * x, 0.05, 0.058), V(0.039 * x, 0.009, 0.0), V(0.041 * x, 0.006, -0.04)
		th = fb.ellipsoid(V(0.041 * x, 0.076, 0.014), V(0.02, 0.029, 0.04))
		rot_bm(th, (-24, 0, 0), V(0.041 * x, 0.076, 0.014))
		leg = [th, fb.capsule(knee, hock, 0.012, 0.0075, segs=10), fb.capsule(hock, ball, 0.0068, 0.0065, segs=8), fb.capsule(ball, toe, 0.0078, 0.0055, segs=8)]
		for k in (-1, 1):
			leg.append(fb.capsule(ball + V(0.003 * k, 0, -0.008), toe + V(0.007 * k, 0, 0.004), 0.005, 0.0035, segs=6))

		def legc(co, n):
			k = mixc(sand, back, sstep(0.2, 0.8, n.y) * 0.6)
			return rgba(var(co, mixc(k, (0.86, 0.79, 0.69), sstep(0.056, 0.036, co.y)), 90.0), 1.0)
		parts.append(part("FRONT%d" % (x + 2), hip, leg, legc, 330, voxel=0.0032, smooth=3))
		arm = [fb.capsule(V(0.02 * x, 0.122, -0.052), V(0.019 * x, 0.1, -0.07), 0.0085, 0.0055, segs=8), fb.capsule(V(0.019 * x, 0.1, -0.07), V(0.01 * x, 0.108, -0.084), 0.0052, 0.004, segs=8)]
		parts.append(part("HIND%d" % (x + 2), V(0.02 * x, 0.12, -0.052), arm, lambda co, n: rgba((0.88, 0.82, 0.73), 0.5), 110))
	tp = V(0, 0.072, 0.076)
	t = [tp, V(0, 0.034, 0.12), V(0, 0.02, 0.178), V(0, 0.034, 0.236), V(0, 0.072, 0.286), V(0, 0.112, 0.312)]
	q = [tp + V(0, 0.01, -0.02)] + t + [t[-1] + V(0, 0.03, 0.01)]
	way = []        # one smooth curve through them
	for i in range(1, len(q) - 2):
		for k in range(4):
			u = k / 4.0
			way.append(0.5 * (2 * q[i] + (q[i + 1] - q[i - 1]) * u + (2 * q[i - 1] - 5 * q[i] + 4 * q[i + 1] - q[i + 2]) * u * u + (3 * q[i] - q[i - 1] - 3 * q[i + 1] + q[i + 2]) * u ** 3))
	way.append(t[-1])
	tail = [fb.capsule(way[i], way[i + 1], 0.0076 - 0.0028 * min(1.0, i / 8.0), 0.0076 - 0.0028 * min(1.0, (i + 1) / 8.0), segs=8) for i in range(len(way) - 1)]
	br = fb.ellipsoid(t[4].lerp(t[5], 0.62), V(0.0165, 0.041, 0.0085))
	rot_bm(br, (33, 0, 0), t[4].lerp(t[5], 0.62))
	tail.append(br)

	def tailc(co, n):
		up = (co - t[4]).dot((t[5] - t[4]).normalized())
		k = mixc(sand, white, sstep(0.0, -0.6, n.y) * 0.6)
		k = mixc(k, (0.13, 0.105, 0.09), sstep(-0.014, -0.004, up) if co.z > 0.26 else 0.0)
		return rgba(mixc(k, (0.93, 0.91, 0.87), sstep(0.03, 0.036, up) if co.z > 0.26 else 0.0), 0.3)
	parts.append(part("FRONT5", tp, tail, tailc, 420, voxel=0.0034, smooth=2))
	return parts


def slab(outline, th, x, cut=0.045):
	"""A thin feathered sheet from its outline (local x out, z back), cut into even cells for its markings."""
	bm = bmesh.new()
	f = bm.faces.new([bm.verts.new(V(px * x, 0, pz)) for px, pz in outline])
	for axis in (0, 2):
		lo, hi = min(v.co[axis] for v in bm.verts), max(v.co[axis] for v in bm.verts)
		n = int((hi - lo) / cut)
		for k in range(1, n + 1):
			at, no = V(0, 0, 0), V(0, 0, 0)
			at[axis], no[axis] = lo + (hi - lo) * k / (n + 1.0), 1.0
			bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=at, plane_no=no)
	bmesh.ops.triangulate(bm, faces=bm.faces[:])
	ext = bmesh.ops.extrude_face_region(bm, geom=bm.faces[:])
	bmesh.ops.translate(bm, vec=V(0, -th, 0), verts=[e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	return bm


def moved(bm, v):
	bmesh.ops.translate(bm, vec=v, verts=bm.verts)
	return bm


# ----------------------------------------------------------------------------------- sandgrouse
def sandgrouse_parts(flying):
	"""A plump, short-legged ground bird the size of a pigeon, 34 cm: a small head on a deep breast,
	sand and buff above with darker barring, a thin dark line across the breast and a dark belly.
	In the air: long pointed wings, dark behind, pale in front."""
	back, buff, head_c = (0.6, 0.485, 0.345), (0.725, 0.615, 0.465), (0.69, 0.575, 0.425)
	line, belly, tip, pale = (0.3, 0.215, 0.16), (0.25, 0.185, 0.145), (0.255, 0.21, 0.175), (0.8, 0.71, 0.56)
	up = 0.0 if not flying else -0.026
	tilt = 9 if not flying else 0
	bc = V(0, 0.076 + up, 0.0)
	parts = []

	def bars(co, base, amt):
		w = math.sin(co.z * 330.0 + 1.6 * noise.noise(co * 60.0) + abs(co.x) * 60.0)
		c = mixc(base, line, sstep(0.35, 0.95, w) * 0.5 * amt)
		return mixc(c, pale, sstep(0.5, 1.0, -w) * 0.5 * amt)

	def bodyc(co, n):
		r = co - bc
		c = mixc(buff, bars(co, back, 1.0), sstep(0.05, 0.45, n.y) * sstep(-0.085, -0.05, r.z))
		low = -r.z - 0.4 * r.y         # forward and down
		c = mixc(c, line, sstep(0.0055, 0.002, abs(low - 0.043)) * sstep(0.45, 0.15, n.y) * 0.85)
		c = mixc(c, belly, sstep(0.012, 0.0, low) * sstep(0.05, -0.3, n.y))
		return rgba(var(co, c, 60.0))
	body = [fb.ellipsoid(bc + V(0, 0, 0.012), V(0.052, 0.051, 0.088)), fb.ellipsoid(bc + V(0, 0.004, -0.04), V(0.047, 0.048, 0.052))]
	for b in body:
		rot_bm(b, (tilt, 0, 0), bc)
	nb = bc + (V(0, 0.03, -0.066) if not flying else V(0, 0.012, -0.08))
	hc = nb + (V(0, 0.049, -0.021) if not flying else V(0, 0.012, -0.045))
	body.append(fb.capsule(bc + V(0, 0.012, -0.045), nb.lerp(hc, 0.35), 0.042, 0.0245, segs=14))
	parts.append(part("BODY", bc, body, bodyc, 900, voxel=0.0045, smooth=7))

	def headc(co, n):
		r = co - hc
		c = mixc(head_c, back, sstep(0.35, 0.85, n.y) * 0.8)
		c = mixc(c, pale, sstep(0.012, 0.006, abs(r.y + 0.008)) * sstep(0.01, -0.012, r.z) * 0.5)
		return rgba(var(co, mixc(c, buff, sstep(-0.012, -0.03, r.y)), 90.0))
	parts.append(part("HEAD", nb, [fb.capsule(nb + V(0, -0.004, 0.006), hc, 0.0265, 0.0195, segs=14), fb.ellipsoid(hc, V(0.0205, 0.02, 0.0265))], headc, 420, voxel=0.0032, smooth=5))
	parts.append(part("HEAD2__", nb, [fb.capsule(hc + V(0, -0.003, -0.023), hc + V(0, -0.0065, -0.0375), 0.0058, 0.0016, segs=8)], lambda co, n: rgba((0.42, 0.4, 0.37)), 70, gloss=True))
	for x in (-1, 1):
		parts.append(eye("HEAD%d__" % (5 + x), nb, hc + V(0.0172 * x, 0.0035, -0.0095), 0.0042))
	tp = bc + V(0, 0.002, 0.085)
	tail = fb.ellipsoid(bc + V(0, 0.002, 0.13), V(0.0235 if not flying else 0.032, 0.0065, 0.062))
	parts.append(part("TAIL", tp, [tail], lambda co, n: rgba(mixc((0.56, 0.45, 0.32), line, 0.6 if math.sin(co.z * 430) > 0.3 else 0.0)), 190))
	if flying:
		for x, sfx in ((-1, "L"), (1, "R")):
			sh = bc + V(0.03 * x, 0.026, -0.035)
			wr = sh + V(0.135 * x, -0.0022, -0.012)
			arm = [(-0.01, -0.015), (0.06, -0.034), (0.12, -0.05), (0.15, -0.046), (0.155, 0.045), (0.125, 0.052), (0.095, 0.05), (0.06, 0.06), (0.03, 0.058), (-0.01, 0.066)]
			hand = [(-0.012, -0.036), (0.03, -0.036), (0.08, -0.018), (0.13, 0.012), (0.18, 0.05), (0.184, 0.058), (0.15, 0.056), (0.115, 0.053), (0.075, 0.057), (0.035, 0.056), (-0.012, 0.06)]

			def armc(co, n, sh=sh):
				d = co - sh
				if n.y > -0.2:
					return rgba(mixc(bars(co, (0.68, 0.57, 0.42), 0.6), tip, sstep(0.018, 0.036, d.z)))
				return rgba(mixc((0.66, 0.57, 0.45), (0.36, 0.3, 0.25), sstep(0.01, 0.035, d.z)))

			def handc(co, n, wr=wr):
				d = co - wr
				k = sstep(0.0, 0.03, d.z + 0.25 * abs(d.x))
				return rgba(mixc((0.62, 0.51, 0.38), tip, k) if n.y > -0.2 else mixc((0.6, 0.52, 0.42), (0.34, 0.285, 0.24), k))
			parts.append(part("WING_" + sfx, sh, [moved(slab(arm, 0.007, x, 0.03), sh)], armc, 260))
			parts.append(part("WINGTIP_%s__WING_%s" % (sfx, sfx), wr, [moved(slab(hand, 0.0045, x, 0.03), wr)], handc, 260))
		return parts
	for x in (-1, 1):
		wing = fb.ellipsoid(bc + V(0.0405 * x, 0.006, 0.026), V(0.0155, 0.035, 0.082))
		rot_bm(wing, (tilt * 0.6, 3 * x, 0), bc)
		prim = fb.ellipsoid(bc + V(0.0215 * x, 0.0, 0.108), V(0.0095, 0.0105, 0.06))

		def wingc(co, n):
			r = co - bc
			c = bars(co, back, 1.0)
			c = mixc(c, pale, sstep(0.006, 0.002, abs(r.y + 0.012 - 0.12 * (r.z - 0.03))) * sstep(0.1, 0.08, r.z) * 0.7)
			return rgba(mixc(c, tip, sstep(0.085, 0.1, r.z)))
		parts.append(part("BODY%d" % (x + 2), bc, [wing, prim], wingc, 330, voxel=0.0036, smooth=4))
		hip, foot = V(0.018 * x, 0.042, 0.004), V(0.018 * x, 0.006, 0.0)
		leg = [fb.capsule(hip, foot, 0.0085, 0.0055, segs=8)]
		for k in (-26, 0, 26):
			a = math.radians(k)
			leg.append(fb.capsule(foot, foot + V(math.sin(a) * 0.02, -0.003, -math.cos(a) * 0.022), 0.0042, 0.0028, segs=6))
		parts.append(part("LEG_BL" if x < 0 else "LEG_BR", hip, leg, lambda co, n: rgba(mixc((0.62, 0.54, 0.43), buff, sstep(0.015, 0.03, co.y))), 150))
	return parts


# ----------------------------------------------------------------------------------- tortoise
def tortoise_parts(tucked):
	"""A desert tortoise: a high, long dome of worn, ringed plates, thick scaled legs like a small
	elephant's, a blunt head on a wrinkled neck. Tucked: head in, forelegs folded across the front."""
	drop = -0.03 if tucked else 0.0
	sc = V(0, 0.098 + drop, 0.0)
	R = V(0.128, 0.118, 0.17)
	horn, groove, centre = (0.5, 0.42, 0.3), (0.25, 0.2, 0.15), (0.66, 0.56, 0.4)
	skin = (0.47, 0.41, 0.325)
	# Plate centres on the dome (x, z as shares of its half width and length): five down the back,
	# four each side, and the rim.
	plates = [(0.0, z) for z in (-0.74, -0.38, 0.0, 0.38, 0.74)] + [(x, z) for x in (-0.68, 0.68) for z in (-0.52, -0.17, 0.19, 0.53)]
	pts = []
	for px, pz in plates:
		h = math.sqrt(max(0.0, 1.0 - px * px - pz * pz))
		pts.append(V(px * R.x, h * R.y, pz * R.z))

	def plate(co):
		r = co - sc
		d = sorted((V(r.x, max(r.y, 0.0), r.z) - q).length for q in pts)
		return d[0], d[1] - d[0]

	def shape(co, n):
		r = co - sc
		if r.y < 0.026:
			# The rim flares out a little and its lower edge is notched by the marginal plates.
			a = math.atan2(r.x / R.x, r.z / R.z)
			k = sstep(-0.03, 0.018, r.y) * (0.0055 + 0.0015 * math.cos(a * 22.0))
			return co + V(r.x, 0, r.z).normalized() * k
		d, edge = plate(co)
		return co + n * (0.0075 * sstep(0.0, 0.03, edge) - 0.004)

	def shellc(co, n):
		r = co - sc
		if n.y < -0.35 or r.y < -0.03:
			return rgba(var(co, (0.6, 0.52, 0.38), 40.0))
		if r.y < 0.02:
			a = math.atan2(r.x / R.x, r.z / R.z)
			return rgba(var(co, mixc(horn, groove, 0.75 * sstep(0.88, 0.98, abs(math.cos(a * 11.0)))), 40.0, 0.12))
		d, edge = plate(co)
		ring = 0.5 + 0.5 * math.sin(edge * 520.0)
		c = mixc(horn, centre, sstep(0.045, 0.012, d) * 0.75)
		c = mixc(c, groove, ring * 0.16 * sstep(0.05, 0.0, edge))
		c = mixc(c, groove, sstep(0.0085, 0.002, edge) * 0.9)
		return rgba(var(co, c, 30.0, 0.14))
	parts = []
	dome = fb.ellipsoid(sc, R, segs=40, rings=28)
	for v in dome.verts:       # flat below, steep at the sides
		r = v.co - sc
		if r.y < 0:
			v.co.y = sc.y + r.y * 0.36
		v.co.x = sc.x + r.x * (1.0 + 0.1 * (1 - abs(r.z) / R.z) * (1 if r.y < 0.06 else 0.4))
	parts.append(part("BODY", V(0, 0, 0), [dome], shellc, 1500, voxel=0.0058, smooth=3, shape=shape))

	def skinc(co, n):
		k = noise.noise(co * 130.0)
		return rgba(var(co, mixc(skin, (0.33, 0.28, 0.22), sstep(0.05, 0.4, k) * 0.6), 40.0, 0.1))
	if tucked:
		for x in (-1, 1):
			a = fb.ellipsoid(V(0.05 * x, 0.05, -0.142), V(0.052, 0.033, 0.024))
			rot_bm(a, (0, -24 * x, 6 * x), V(0.05 * x, 0.05, -0.142))
			b = fb.ellipsoid(V(0.07 * x, 0.04, 0.132), V(0.034, 0.026, 0.024))
			parts.append(part("BODY%d" % (x + 2), V(0, 0, 0), [a, b], skinc, 260, sub=1))
		parts.append(part("BODY7", V(0, 0, 0), [fb.ellipsoid(V(0, 0.072, -0.146), V(0.022, 0.019, 0.018))], skinc, 90))
		return parts
	for x in (-1, 1):
		for z, nm in ((-0.096, "LEG_FL" if x < 0 else "LEG_FR"), (0.1, "LEG_BL" if x < 0 else "LEG_BR")):
			f = z < 0
			hip = V(0.082 * x, 0.088, z)
			foot = V(0.105 * x, 0.02, z - (0.026 if f else -0.012))
			leg = [fb.capsule(hip, foot, 0.029, 0.025, segs=12), fb.ellipsoid(foot + V(0.002 * x, -0.007, -0.006), V(0.028, 0.0135, 0.031))]

			def legc(co, n, foot=foot):
				if co.y < 0.015 and (co - foot).z < -0.018:
					return rgba((0.3, 0.26, 0.21))      # claws
				return skinc(co, n)
			parts.append(part(nm, hip, leg, legc, 260, voxel=0.0055, smooth=3))
	tl = V(0, 0.07, 0.16)
	parts.append(part("TAIL", tl, [fb.capsule(tl, V(0, 0.045, 0.186), 0.013, 0.004, segs=8)], skinc, 60))
	hp = V(0, 0.092, -0.125)
	c = V(0, 0.122, -0.214)
	head = [fb.capsule(hp, c + V(0, -0.006, 0.02), 0.026, 0.021, segs=12), fb.ellipsoid(c, V(0.025, 0.0225, 0.033)), fb.ellipsoid(c + V(0, -0.004, -0.02), V(0.018, 0.0165, 0.018))]

	def headc(co, n):
		k = skinc(co, n)
		r = co - c
		if r.z < 0.02:
			k = rgba(mixc(k[:3], (0.56, 0.49, 0.39), 0.6))
			if abs(r.y + 0.0075 + r.z * 0.1) < 0.0017 and r.z < -0.006:
				k = rgba((0.27, 0.22, 0.18))
		elif math.sin(r.z * 420.0) > 0.4:
			k = rgba(tuple(v * 0.86 for v in k[:3]))   # neck folds
		return k
	parts.append(part("HEAD", hp, head, headc, 620, voxel=0.0034, smooth=4))
	for x in (-1, 1):
		parts.append(eye("HEAD%d__" % (5 + x), hp, c + V(0.0208 * x, 0.006, -0.0145), 0.0046))
	return parts


# ----------------------------------------------------------------------------------- kite
def kite_parts():
	"""A black kite in the glide, 1.55 m across: long wings bent at the wrist, five spread fingers,
	a shallow fork in the long tail. Seen from below: pale windows by the wrist, barred tail."""
	brown, dark, pale, under = (0.41, 0.325, 0.25), (0.2, 0.165, 0.14), (0.66, 0.58, 0.47), (0.44, 0.34, 0.255)
	bc = V(0, 0.06, 0)
	parts = []

	def bodyc(co, n):
		c = mixc(under, brown, sstep(-0.2, 0.3, n.y))
		return rgba(var(co, mixc(c, dark, 0.3 if math.sin(co.x * 300 + noise.noise(co * 40) * 3) > 0.6 else 0.0), 40.0, 0.1))
	body = [fb.ellipsoid(bc + V(0, 0, -0.03), V(0.056, 0.055, 0.11)), fb.ellipsoid(bc + V(0, 0.002, 0.08), V(0.036, 0.034, 0.12))]
	parts.append(part("BODY", bc, body, bodyc, 520, voxel=0.007, smooth=6))

	half = 0.775
	for x, sfx in ((-1, "L"), (1, "R")):
		sh = bc + V(0.042 * x, 0.022, -0.055)
		wr = sh + V(0.345 * x, 0.005, -0.05)
		arm = [(-0.01, -0.03), (0.12, -0.052), (0.25, -0.078), (0.345, -0.092), (0.375, -0.07), (0.38, 0.12), (0.34, 0.135), (0.3, 0.128), (0.26, 0.142), (0.21, 0.135), (0.16, 0.15), (0.11, 0.142), (0.06, 0.152), (-0.01, 0.14)]

		def armc(co, n, sh=sh):
			d = co - sh
			if n.y > -0.1:
				c = mixc((0.5, 0.41, 0.31), brown, sstep(-0.02, 0.05, d.z))
				return rgba(var(co, mixc(c, dark, sstep(0.07, 0.12, d.z) * 0.8), 40.0, 0.12))
			c = mixc(under, (0.34, 0.28, 0.225), sstep(0.03, 0.07, d.z))
			return rgba(var(co, c, 40.0, 0.12))
		parts.append(part("WING_" + sfx, sh, [moved(slab(arm, 0.011, x), sh)], armc, 420))
		# The hand: a palm and five fingers, each its own long feather.
		hand = [slab([(0.0, -0.04), (0.06, -0.044), (0.15, -0.026), (0.2, 0.0), (0.2, 0.1), (0.13, 0.142), (0.08, 0.15), (0.035, 0.165), (0.0, 0.168)], 0.008, x)]
		for k, (ang, ln, z0) in enumerate(((-4, 0.2, -0.008), (8, 0.235, 0.012), (20, 0.23, 0.034), (32, 0.205, 0.056), (45, 0.17, 0.076))):
			w = 0.0165
			fgr = slab([(0.0, -w), (ln * 0.6, -w * 0.75), (ln * 0.93, -w * 0.3), (ln, w * 0.4), (ln * 0.85, w * 0.95), (0.0, w)], 0.004, x)
			bmesh.ops.transform(fgr, matrix=Matrix.Rotation(math.radians(-ang * x), 4, 'Y'), verts=fgr.verts)
			hand.append(moved(fgr, V(0.155 * x, 0.001 * k, z0)))
		hm = [moved(h, wr) for h in hand]

		def handc(co, n, wr=wr):
			d = co - wr
			t = abs(d.x)
			if n.y > -0.1:
				return rgba(mixc(brown, dark, sstep(0.03, 0.12, t + max(0.0, d.z) * 0.6)))
			win = sstep(0.03, 0.06, t) * sstep(0.19, 0.13, t) * sstep(-0.01, 0.02, d.z)
			return rgba(var(co, mixc(mixc(under, dark, sstep(0.12, 0.2, t)), pale, win * 0.8), 60.0, 0.12))
		parts.append(part("WINGTIP_%s__WING_%s" % (sfx, sfx), wr, hm, handc, 420))
	tp = bc + V(0, 0.002, 0.16)
	tail = slab([(-0.03, -0.02), (0.03, -0.02), (0.062, 0.13), (0.098, 0.265), (0.082, 0.272), (0.045, 0.248), (0.0, 0.235), (-0.045, 0.248), (-0.082, 0.272), (-0.098, 0.265), (-0.062, 0.13)], 0.007, 1)

	def tailc(co, n):
		c = (0.46, 0.355, 0.26)
		return rgba(mixc(c, dark, 0.5 if math.sin((co.z - tp.z) * 210) > 0.45 and n.y < 0 else (0.35 if n.y > 0 else 0.0)))
	parts.append(part("TAIL", tp, [moved(tail, tp)], tailc, 260))
	nb = bc + V(0, 0.01, -0.115)
	hc = nb + V(0, 0.008, -0.062)
	parts.append(part("HEAD", nb, [fb.capsule(nb + V(0, 0, 0.02), hc, 0.04, 0.029, segs=12), fb.ellipsoid(hc, V(0.03, 0.028, 0.036))],
		lambda co, n: rgba(mixc((0.56, 0.49, 0.41), brown, sstep(-0.05, 0.03, co.z - hc.z))), 260, voxel=0.005, smooth=4))
	beak = [fb.capsule(hc + V(0, -0.002, -0.028), hc + V(0, -0.009, -0.05), 0.0105, 0.006, segs=8), fb.capsule(hc + V(0, -0.009, -0.05), hc + V(0, -0.021, -0.053), 0.006, 0.0015, segs=6)]
	parts.append(part("HEAD2__", nb, beak, lambda co, n: rgba((0.55, 0.47, 0.25) if co.z > hc.z - 0.036 else (0.12, 0.11, 0.105)), 110, gloss=True))
	for x in (-1, 1):
		parts.append(eye("HEAD%d__" % (5 + x), nb, hc + V(0.0245 * x, 0.007, -0.0145), 0.0058))
	return parts


# ----------------------------------------------------------------------------------- main
def export(sid, poses):
	fb.reset()
	for nm, fn in poses:
		build_small(fn(), nm)
	bpy.ops.object.select_all(action='SELECT')
	out = os.path.join(HERE, "%s_parts.glb" % sid)
	bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_colors=True, export_yup=True, export_apply=False, export_animations=False)
	print("[ochre] exported", out)


for sid in ONLY:
	if sid == "gazelle":
		build_gazelle()
	elif sid == "jerboa":
		export("jerboa", [("stand", jerboa_parts)])
	elif sid == "sandgrouse":
		export("sandgrouse", [("stand", lambda: sandgrouse_parts(False)), ("fly", lambda: sandgrouse_parts(True))])
	elif sid == "tortoise":
		export("tortoise", [("stand", lambda: tortoise_parts(False))])
		export("tortoise_tuck", [("stand", lambda: tortoise_parts(True))])
	elif sid == "kite":
		export("kite", [("fly", kite_parts)])
