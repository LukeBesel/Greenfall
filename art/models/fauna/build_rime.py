"""Rime's own small animals: the emperor penguin (adult and grey chick), the snow hare (crouched and
sitting up) and the ptarmigan (standing, fluffed up asleep, flying). Same method as build_small.py, whose helpers
it uses: smooth voxel-remeshed parts named after their rig part, origin at the pivot, vertex colours.

White animals on snow: never pure white. The lit side is a warm off-white a step darker than snow,
flanks and undersides go blue-grey, and each has something dark (ear tips, tail, back).

Run: blender -b --python art/models/fauna/build_rime.py -- [--only=penguin,snow_hare,...]
Then: godot --headless --path . --import, and tools/bake_fauna.gd -- rime.
"""
import bpy
import bmesh
import sys
import os
import math
from mathutils import Vector, Matrix, Euler, noise
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
_args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
sys.argv = [sys.argv[0], "--", "--only="]  # build_small builds nothing of its own on import
import fauna_blend as fb
import build_small as bs

V, Part, G, rot_bm = bs.V, bs.Part, bs.G, bs.rot_bm
HERE = os.path.dirname(os.path.abspath(__file__))


def mix(a, b, t):
	t = max(0.0, min(1.0, t))
	return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def ss(a, b, x):
	t = max(0.0, min(1.0, (x - a) / (b - a)))
	return t * t * (3 - 2 * t)


def fbm(p, s):
	return noise.noise(p * s) * 0.65 + noise.noise(p * s * 2.3) * 0.35


def col(c, a=0.0):
	return (c[0], c[1], c[2], a)


def skin_of(parts, keys):
	"""One smooth skin over all the furred parts together: (tree, its vertex normals by triangle)."""
	bm = bmesh.new()
	for p in parts:
		if p.name.rstrip("_").rstrip("0123456789") in keys and not p.gloss and p.voxel:
			for s in p.solids:
				fb.merge_bm(bm, s.copy())
	o = fb.mesh_obj("skin", bm)
	fb.activate(o)
	m = o.modifiers.new("r", 'REMESH')
	m.mode = 'VOXEL'
	m.voxel_size = 0.006
	m = o.modifiers.new("s", 'SMOOTH')
	m.factor = 0.7
	m.iterations = 26
	for m in list(o.modifiers):
		bpy.ops.object.modifier_apply(modifier=m.name)
	b2 = bmesh.new()
	b2.from_mesh(o.data)
	bmesh.ops.triangulate(b2, faces=b2.faces[:])
	b2.normal_update()
	vs = [v.co.copy() for v in b2.verts]
	ns = [v.normal.copy() for v in b2.verts]
	fs = [[v.index for v in f.verts] for f in b2.faces]
	b2.free()
	bpy.data.objects.remove(o)
	return BVHTree.FromPolygons(vs, fs), vs, ns, fs


def skin_normal(skin, co, n):
	"""The normal of the joined skin at co, eased back to the part's own where the two lie apart."""
	tree, vs, ns, fs = skin
	at, _, i, d = tree.find_nearest(co)
	if at is None:
		return n
	a, b, c = fs[i]
	m = barycentric_transform(at, vs[a], vs[b], vs[c], ns[a], ns[b], ns[c]).normalized()
	w = ss(0.024, 0.010, d)
	return n.lerp(m, w * 0.8).normalized() if m.length > 0.5 else n


def build(parts, pose, budgets, skin_keys=()):
	"""bs.build with a triangle budget per part and an optional downy surface."""
	root = fb.link(bpy.data.objects.new(pose, None))
	mat = fb.material("Mat", (1, 1, 1, 1), 0.7)
	gl = fb.material("Gloss", (0.05, 0.05, 0.05, 1), 0.05)
	total = 0
	skin = skin_of(parts, skin_keys) if skin_keys else None  # before the parts use their solids up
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
		down = getattr(p, "down", 0.0)
		if skin and "HIND" in skin_keys and p.voxel:  # a hare's coat: a soft, slightly tufted outline
			down = 0.0011 if p.name == "HEAD" else 0.0022
		if down:  # clumps of down: the outline is soft, not a balloon
			o.data.update()
			for v in o.data.vertices:
				v.co += v.normal * down * (noise.noise(v.co * 48.0) + 0.6 * noise.noise(v.co * 95.0))
		key = p.name.split("__")[0]
		budget = budgets.get(key, 300)
		tris = sum(len(f.vertices) - 2 for f in o.data.polygons)
		if tris > budget:
			d = o.modifiers.new("d", 'DECIMATE')
			d.ratio = budget / tris
			bpy.ops.object.modifier_apply(modifier="d")
		cuts = getattr(p, "cuts", [])
		if cuts:  # an edge loop on each side of a colour border keeps it a clean line
			b2 = bmesh.new()
			b2.from_mesh(o.data)
			for at, nrm in cuts:
				bmesh.ops.bisect_plane(b2, geom=b2.verts[:] + b2.edges[:] + b2.faces[:], plane_co=at, plane_no=nrm, dist=0.0004)
			bmesh.ops.triangulate(b2, faces=b2.faces[:])
			b2.to_mesh(o.data)
			b2.free()
		bpy.ops.object.shade_smooth()
		total += sum(len(f.vertices) - 2 for f in o.data.polygons)
		joined = skin and p.voxel and p.name.rstrip("_").rstrip("0123456789") in skin_keys
		if joined:  # parts that meet share one skin's light: no seam at neck, thigh or shoulder
			nn = [skin_normal(skin, v.co, v.normal.copy()) for v in o.data.vertices]
			cs = [p.color(v.co.copy(), nn[i]) for i, v in enumerate(o.data.vertices)]
			it = iter(cs)
			fb.colors(o, lambda co, n: next(it))
		else:
			fb.colors(o, lambda co, n: p.color(co, n))
		o.data.transform(Matrix.Translation(-p.pivot))
		o.data.transform(G)
		if joined:
			o.data.use_auto_smooth = True
			o.data.normals_split_custom_set_from_vertices([(G.to_3x3() @ n).normalized() for n in nn])
		o.location = G @ p.pivot
		o.parent = root
	print("[rime] %s: %d tris" % (pose, total))
	return root


def eyes(piv, c, off, r):
	"""Two small dark wet eyes, no painted glint."""
	sol = [fb.ellipsoid(c + V(off.x * x, off.y, off.z), V(r * 0.7, r, r), segs=10, rings=7) for x in (-1, 1)]
	return Part("HEAD3__", piv, sol, lambda co, n: (0.03, 0.025, 0.022, 0), gloss=True)


# ----------------------------------------------------------------------------------- penguin
# An emperor: a long spindle on two short feet, the breast carried forward, a small head on a thick
# neck, a slim bill curving down. 0.95 m tall here (the living bird: 1.1 m).
P_BLACK, P_BACK, P_WHITE = (0.10, 0.105, 0.125), (0.33, 0.375, 0.44), (0.92, 0.915, 0.89)
P_CREAM, P_GOLD, P_FOOT = (0.93, 0.87, 0.70), (0.87, 0.68, 0.33), (0.13, 0.125, 0.135)


def penguin_parts():
	parts = []
	body = [
		fb.ellipsoid(V(0, 0.250, -0.006), V(0.150, 0.200, 0.147)),             # belly, low and full
		fb.ellipsoid(V(0, 0.375, -0.016), V(0.143, 0.270, 0.134), rot=(3, 0, 0)),  # breast, carried forward
		fb.ellipsoid(V(0, 0.540, -0.006), V(0.112, 0.150, 0.102)),             # shoulders
		fb.capsule(V(0, 0.58, 0.0), V(0, 0.668, -0.002), 0.090, 0.078, segs=20),  # neck, going into the head part's
		fb.ellipsoid(V(0, 0.10, 0.055), V(0.088, 0.085, 0.09)),                # rump
		fb.ellipsoid(V(0, 0.055, 0.135), V(0.042, 0.016, 0.07), rot=(26, 0, 0)),  # stub tail, touching the ground
	]
	for x in (-1, 1):
		body.append(fb.ellipsoid(V(0.062 * x, 0.075, -0.005), V(0.056, 0.055, 0.066)))  # feathered thighs

	def side(co):
		"""0 on the white front .. 1 on the dark back; the border runs down the flank."""
		y = co.y
		edge = 0.030 + 0.012 * math.sin(y * 9.0)
		return (co.z - edge + 0.02) + max(0.0, abs(co.x) - 0.118) * 0.4

	def bodyc(co, n):
		b = side(co)
		back = mix(P_BACK, (0.26, 0.30, 0.36), 0.5 + 0.9 * fbm(co, 26.0))
		white = mix(P_WHITE, (0.74, 0.79, 0.86), ss(0.30, 0.06, co.y) * 0.65)
		white = mix(white, P_CREAM, ss(0.50, 0.64, co.y) * 0.9)
		c = mix(white, back, ss(-0.004, 0.008, b))
		band = ss(-0.010, 0.0, b) * ss(0.026, 0.012, b)  # the black line between front and back
		c = mix(c, P_BLACK, band * ss(0.12, 0.3, co.y))
		if co.y < 0.10 and n.y < 0.0:
			c = mix(c, (0.5, 0.55, 0.62), 0.6)
		return col(c)
	parts.append(Part("BODY", V(0, 0, 0), body, bodyc, voxel=0.0075, smooth=9))
	# Feet: broad, three toes, dark; they swing from the thigh as it waddles.
	for x, nm in ((-1, "LEG_BL"), (1, "LEG_BR")):
		hip = V(0.062 * x, 0.085, 0.0)
		f = [fb.capsule(V(0.062 * x, 0.06, 0.012), V(0.064 * x, 0.02, 0.0), 0.026, 0.024, segs=10)]
		for k in (-1, 0, 1):
			a = math.radians(20 * k + 9 * x)
			tip = V(0.064 * x + math.sin(a) * 0.085, 0.010, -0.012 - math.cos(a) * 0.085)
			f.append(fb.capsule(V(0.064 * x, 0.016, -0.005), tip, 0.019, 0.0105, segs=8))
		parts.append(Part(nm, hip, f, lambda co, n: col(P_FOOT if co.y < 0.045 else (0.2, 0.2, 0.22)), voxel=0.0055, smooth=3))
	# Flippers: long, thin, hanging close to the flank with a slight bend back.
	for x, nm in ((-1, "WING_L"), (1, "WING_R")):
		sh = V(0.103 * x, 0.60, 0.0)
		a, b, c = V(0.112 * x, 0.585, 0.0), V(0.150 * x, 0.425, 0.008), V(0.153 * x, 0.245, 0.034)
		w = []
		for i in range(26):
			t = i / 25.0
			m = a.lerp(b, t * 2) if t < 0.5 else b.lerp(c, t * 2 - 1)
			wd = 0.028 + 0.019 * math.sin(math.pi * min(1.0, t * 0.95 + 0.08)) - 0.012 * t
			w.append(fb.ellipsoid(m, V(0.0105 - 0.003 * t, 0.026, wd), rot=(-8 - 8 * t, 0, 0), segs=12, rings=8))

		def flc(co, n, x=x):
			if n.x * x < -0.25:
				return col((0.80, 0.83, 0.86))  # pale lining
			return col(mix((0.25, 0.29, 0.345), P_BLACK, ss(0.028, 0.04, abs(co.z - 0.015)) * 0.6))
		parts.append(Part(nm, sh, w, flc, voxel=0.0048, smooth=4))
	# Head and neck: black hood, a gold patch behind the ear that fades down into the cream breast.
	nb = V(0, 0.66, 0.0)
	hc = V(0, 0.845, -0.018)
	head = [
		fb.capsule(V(0, 0.655, 0.0), V(0, 0.80, -0.008), 0.0715, 0.0605, segs=20),
		fb.ellipsoid(hc, V(0.0585, 0.0565, 0.069)),
		fb.ellipsoid(hc + V(0, -0.006, -0.055), V(0.031, 0.029, 0.034)),
	]

	def headc(co, n):
		r = co - hc
		front = ss(0.02, -0.03, co.z)
		c = P_BLACK
		neck = mix(P_CREAM, (0.92, 0.80, 0.52), ss(0.69, 0.755, co.y))
		hood = co.y + 0.45 * co.z - 0.7485        # the hood ends in a line across the throat
		c = mix(neck, P_BLACK, ss(-0.004, 0.004, hood))
		c = mix(c, P_BACK, ss(0.022, 0.034, co.z) * ss(0.80, 0.74, co.y))     # nape joins the back
		ear = (V(abs(co.x) * 0.7, co.y, co.z) - V(0.040, 0.792, 0.013))
		e = (ear.y / 0.052) ** 2 + (ear.z / 0.023) ** 2
		c = mix(c, P_GOLD, ss(1.15, 0.75, e) * ss(0.028, 0.040, abs(co.x)))
		return col(c)
	h = Part("HEAD", nb, head, headc, voxel=0.0046, smooth=6)
	slope = V(0, 1.0, 0.45)
	h.cuts = [(V(0, y, 0), slope) for y in (0.738, 0.748, 0.760)] + [(V(0, 0, z), V(0, 0, 1)) for z in (-0.012, 0.0, 0.020, 0.034)]
	parts.append(h)
	b0 = hc + V(0, -0.006, -0.072)
	bill = [fb.capsule(b0, b0 + V(0, -0.004, -0.045), 0.0135, 0.0085, segs=10), fb.capsule(b0 + V(0, -0.004, -0.045), b0 + V(0, -0.016, -0.08), 0.0085, 0.0035, segs=10)]

	def billc(co, n):
		if n.y < 0.05 and abs(n.x) > 0.3 and co.z > b0.z - 0.062:
			return col((0.72, 0.45, 0.36))  # the stripe along the lower bill
		return col((0.11, 0.105, 0.115))
	parts.append(Part("HEAD2__", nb, bill, billc, gloss=True))
	parts.append(eyes(nb, hc, V(0.049, 0.008, -0.030), 0.0078))
	return parts, {"BODY": 1300, "HEAD": 800, "LEG_BL": 180, "LEG_BR": 180, "WING_L": 160, "WING_R": 160, "HEAD2": 100, "HEAD3": 140}


def chick_parts():
	"""The chick: a pear of grey down, a black cap, a white face like spectacles. Half its parent's height."""
	down, pale, dark = (0.60, 0.62, 0.655), (0.735, 0.75, 0.775), (0.46, 0.485, 0.53)
	parts = []
	body = [fb.ellipsoid(V(0, 0.155, 0.004), V(0.122, 0.135, 0.120)), fb.ellipsoid(V(0, 0.245, -0.006), V(0.096, 0.115, 0.092)),
		fb.ellipsoid(V(0, 0.06, 0.092), V(0.03, 0.018, 0.035))]
	for x in (-1, 1):
		body.append(fb.ellipsoid(V(0.05 * x, 0.052, -0.004), V(0.046, 0.04, 0.05)))

	def bodyc(co, n):
		c = mix(down, pale, ss(0.02, -0.09, co.z) * ss(0.04, 0.16, co.y))
		c = mix(c, dark, ss(0.12, 0.03, co.y) * 0.8)
		return col(mix(c, dark, max(0.0, fbm(co, 40.0)) * 0.55))
	b = Part("BODY", V(0, 0, 0), body, bodyc, voxel=0.0055, smooth=7)
	b.down = 0.0055
	parts.append(b)
	for x, nm in ((-1, "LEG_BL"), (1, "LEG_BR")):
		hip = V(0.046 * x, 0.055, 0.0)
		f = [fb.capsule(V(0.046 * x, 0.045, 0.004), V(0.047 * x, 0.015, 0.0), 0.02, 0.018, segs=8)]
		for k in (-1, 0, 1):
			a = math.radians(22 * k + 9 * x)
			f.append(fb.capsule(V(0.047 * x, 0.012, -0.004), V(0.047 * x + math.sin(a) * 0.058, 0.008, -0.01 - math.cos(a) * 0.058), 0.0135, 0.008, segs=8))
		parts.append(Part(nm, hip, f, lambda co, n: col(P_FOOT), voxel=0.0045, smooth=3))
	for x, nm in ((-1, "WING_L"), (1, "WING_R")):
		sh = V(0.080 * x, 0.285, 0.0)
		w = [fb.ellipsoid(V(0.086 * x, 0.285, 0.0).lerp(V(0.128 * x, 0.140, 0.014), i / 12.0), V(0.0125, 0.02, 0.026 - 0.0008 * i), segs=10, rings=7) for i in range(13)]
		p = Part(nm, sh, w, lambda co, n: col(mix(down, dark, 0.55)), voxel=0.0045, smooth=4)
		p.down = 0.002
		parts.append(p)
	nb = V(0, 0.315, 0.0)
	hc = V(0, 0.402, -0.012)
	head = [fb.capsule(V(0, 0.315, 0.0), V(0, 0.375, -0.004), 0.064, 0.057, segs=16), fb.ellipsoid(hc, V(0.0595, 0.055, 0.062)), fb.ellipsoid(hc + V(0, -0.008, -0.046), V(0.026, 0.022, 0.024))]

	def headc(co, n):
		r = co - hc
		face = 1.0 - ((V(abs(r.x), r.y, 0) - V(0.030, -0.004, 0)).length / 0.040)
		c = (0.115, 0.115, 0.13)                                              # cap and nape
		c = mix(c, (0.93, 0.93, 0.92), ss(-0.05, 0.15, face) * ss(0.018, -0.004, r.z))
		c = mix(c, (0.93, 0.93, 0.92), ss(0.0, -0.02, r.y) * ss(0.030, 0.006, r.z))   # cheeks and chin
		c = mix(c, (0.115, 0.115, 0.13), ss(0.013, 0.006, abs(r.x)) * ss(0.004, 0.018, r.y))  # the cap's point to the bill
		c = mix(c, down, ss(-0.040, -0.058, r.y))
		return col(c)
	h = Part("HEAD", nb, head, headc, voxel=0.0042, smooth=6)
	h.down = 0.0016
	parts.append(h)
	b0 = hc + V(0, -0.006, -0.058)
	parts.append(Part("HEAD2__", nb, [fb.capsule(b0, b0 + V(0, -0.008, -0.034), 0.0105, 0.0035, segs=9)], lambda co, n: col((0.12, 0.115, 0.12)), gloss=True))
	parts.append(eyes(nb, hc, V(0.0445, 0.004, -0.034), 0.0078))
	return parts, {"BODY": 1100, "HEAD": 900, "LEG_BL": 130, "LEG_BR": 130, "WING_L": 130, "WING_R": 130, "HEAD2": 90, "HEAD3": 140}


# ----------------------------------------------------------------------------------- snow hare
H_TOP, H_SIDE, H_UNDER, H_WARM = (0.875, 0.87, 0.86), (0.74, 0.785, 0.845), (0.56, 0.62, 0.71), (0.66, 0.61, 0.55)


def harec(co, n, warm=0.0):
	c = mix(H_SIDE, H_TOP, ss(-0.1, 0.65, n.y))
	c = mix(c, H_UNDER, ss(-0.05, -0.6, n.y))
	c = mix(c, H_WARM, warm)
	c = mix(c, H_UNDER, ss(0.0, 0.5, fbm(co, 34.0)) * 0.45)             # the coat lies in tufts
	return mix(c, H_WARM, ss(0.05, 0.5, fbm(co + Vector((3, 1, 2)), 17.0)) * 0.30)


def hare_head(parts, hp, c, pitch, ears_deg):
	"""A hare's big blunt head turned `pitch` degrees nose down about its centre, ears laid `ears_deg` back."""
	head = [fb.ellipsoid(c, V(0.050, 0.053, 0.062)), fb.ellipsoid(c + V(0, -0.013, -0.040), V(0.035, 0.034, 0.038))]
	head += [fb.ellipsoid(c + V(0.020 * x, -0.018, -0.020), V(0.032, 0.031, 0.038)) for x in (-1, 1)]
	for h in head:
		rot_bm(h, (pitch, 0, 0), c)
	neck = [fb.capsule(hp, c + V(0, -0.015, 0.016), 0.060, 0.047, segs=16)]
	back = Euler((math.radians(pitch), 0, 0)).to_matrix()

	def headc(co, n):
		r = back.inverted() @ (co - c)
		c0 = harec(co, n, 0.55 * ss(0.012, 0.045, r.y) * ss(0.05, -0.01, r.z) + 0.4 * ss(-0.040, -0.068, r.z) * ss(-0.03, 0.0, r.y))
		ring = (V(abs(r.x), r.y, r.z) - V(0.044, 0.010, -0.018)).length
		return col(mix(c0, (0.93, 0.93, 0.92), ss(0.026, 0.014, ring) * 0.8))
	parts.append(Part("HEAD", hp, head + neck, headc, voxel=0.0036, smooth=6))
	ears = []
	base = {}
	for x in (-1, 1):
		e0 = c + back @ V(0.017 * x, 0.038, 0.022)
		ec = e0 + V(0, 0.070, 0)
		e = fb.ellipsoid(ec, V(0.0195, 0.078, 0.0085), segs=14, rings=12)
		for v in e.verts:  # hollow in front: the ear is a scoop, not a paddle
			if v.co.z < ec.z:
				v.co.z += 0.0065 * (1 - min(1, abs(v.co.x - ec.x) / 0.0195))
		rot_bm(e, (ears_deg, 0, -11 * x), e0)
		base[x] = e0
		ears.append(e)

	def earc(co, n):
		e0 = base[1 if co.x > 0 else -1]
		up = (co - e0).length
		c0 = harec(co, n)
		if n.z < -0.35:
			c0 = mix(c0, (0.62, 0.53, 0.50), 0.7)
		return col(mix(c0, (0.10, 0.095, 0.10), ss(0.100, 0.118, up)))         # black tips, winter and summer
	parts.append(Part("HEAD2__", hp, ears, earc))
	eo = V(0.0440, 0.010, -0.018)
	ev = [fb.ellipsoid(c + back @ V(eo.x * x, eo.y, eo.z), V(0.0075, 0.0105, 0.0105), segs=10, rings=7) for x in (-1, 1)]
	parts.append(Part("HEAD3__", hp, ev, lambda co, n: (0.05, 0.035, 0.025, 0), gloss=True))
	nose = [fb.ellipsoid(c + back @ V(0, -0.006, -0.0765), V(0.0085, 0.006, 0.005), segs=8, rings=6)]
	parts.append(Part("HEAD4__", hp, nose, lambda co, n: (0.30, 0.25, 0.25, 0)))


HARE_BUDGET = {"BODY": 800, "HEAD": 700, "HEAD2": 260, "HEAD3": 130, "HEAD4": 50, "TAIL": 80, "HIND1": 260, "HIND3": 260, "FRONT1": 120, "FRONT3": 120}


def snow_hare_parts():
	"""Crouched: 48 cm of white hare, back arched over long hind legs, ears half laid back."""
	parts = []
	body = [fb.ellipsoid(V(0, 0.128, 0.055), V(0.090, 0.108, 0.125), rot=(8, 0, 0)), fb.ellipsoid(V(0, 0.122, -0.035), V(0.080, 0.092, 0.125)),
		fb.ellipsoid(V(0, 0.120, -0.100), V(0.066, 0.076, 0.075)), fb.ellipsoid(V(0, 0.085, 0.0), V(0.078, 0.062, 0.14))]
	parts.append(Part("BODY", V(0, 0, 0), body, lambda co, n: col(harec(co, n, 0.38 * ss(0.62, 0.95, n.y) * ss(0.1, -0.02, co.z))), voxel=0.0052, smooth=8))
	parts.append(Part("TAIL", V(0, 0.12, 0.185), [fb.ellipsoid(V(0, 0.098, 0.180), V(0.021, 0.031, 0.016), rot=(-18, 0, 0))], lambda co, n: col((0.93, 0.93, 0.93)), voxel=0.0045, smooth=3))
	for x in (-1, 1):
		hind = [fb.ellipsoid(V(0.062 * x, 0.090, 0.085), V(0.034, 0.072, 0.082), rot=(14, 0, 0)), fb.ellipsoid(V(0.068 * x, 0.045, 0.110), V(0.024, 0.036, 0.045)), fb.ellipsoid(V(0.070 * x, 0.016, 0.050), V(0.021, 0.016, 0.080))]
		parts.append(Part("HIND%d" % (x + 2), V(0.066 * x, 0.12, 0.115), hind, lambda co, n: col(harec(co, n)), voxel=0.0048, smooth=5))
		front = [fb.capsule(V(0.037 * x, 0.085, -0.110), V(0.036 * x, 0.022, -0.122), 0.027, 0.0155), fb.ellipsoid(V(0.036 * x, 0.013, -0.138), V(0.016, 0.013, 0.026))]
		parts.append(Part("FRONT%d" % (x + 2), V(0.036 * x, 0.10, -0.115), front, lambda co, n: col(harec(co, n)), voxel=0.0042, smooth=4))
	hare_head(parts, V(0, 0.150, -0.115), V(0, 0.198, -0.170), 10, 42)
	return parts, HARE_BUDGET


def snow_hare_sit_parts():
	"""Up on its haunches to look round: back straight, forepaws held at the chest, ears high."""
	parts = []
	body = [fb.ellipsoid(V(0, 0.098, 0.045), V(0.094, 0.096, 0.108)), fb.capsule(V(0, 0.110, 0.034), V(0, 0.262, -0.024), 0.096, 0.060, segs=20),
		fb.capsule(V(0, 0.250, -0.018), V(0, 0.325, -0.024), 0.062, 0.046, segs=18)]
	parts.append(Part("BODY", V(0, 0, 0), body, lambda co, n: col(harec(co, n, 0.38 * ss(0.3, 0.9, n.z) * ss(0.12, 0.22, co.y) * ss(0.31, 0.24, co.y))), voxel=0.0052, smooth=8))
	parts.append(Part("TAIL", V(0, 0.05, 0.14), [fb.ellipsoid(V(0, 0.040, 0.144), V(0.021, 0.030, 0.016), rot=(-22, 0, 0))], lambda co, n: col((0.93, 0.93, 0.93)), voxel=0.0045, smooth=3))
	for x in (-1, 1):
		hind = [fb.ellipsoid(V(0.070 * x, 0.075, 0.035), V(0.033, 0.066, 0.078), rot=(-8, 0, 0)), fb.ellipsoid(V(0.074 * x, 0.016, -0.015), V(0.021, 0.016, 0.080))]
		parts.append(Part("HIND%d" % (x + 2), V(0.07 * x, 0.1, 0.05), hind, lambda co, n: col(harec(co, n)), voxel=0.0048, smooth=5))
		front = [fb.capsule(V(0.042 * x, 0.250, -0.052), V(0.036 * x, 0.195, -0.086), 0.023, 0.0155), fb.capsule(V(0.036 * x, 0.195, -0.086), V(0.024 * x, 0.172, -0.104), 0.0155, 0.013)]
		parts.append(Part("FRONT%d" % (x + 2), V(0.038 * x, 0.28, -0.05), front, lambda co, n: col(harec(co, n)), voxel=0.0042, smooth=4))
	hare_head(parts, V(0, 0.290, -0.022), V(0, 0.365, -0.040), 6, 14)
	return parts, HARE_BUDGET


# ----------------------------------------------------------------------------------- ptarmigan
T_TOP, T_SIDE, T_UNDER, T_FLECK, T_DARK = (0.885, 0.88, 0.865), (0.75, 0.79, 0.85), (0.57, 0.63, 0.71), (0.50, 0.43, 0.35), (0.13, 0.125, 0.13)


def ptc(co, n, fleck=0.0):
	c = mix(T_SIDE, T_TOP, ss(-0.1, 0.6, n.y))
	c = mix(c, T_UNDER, ss(-0.05, -0.65, n.y))
	bar = ss(0.10, 0.34, noise.noise(Vector((co.x * 60.0, co.y * 60.0, co.z * 95.0))))  # the last of its summer feathers
	return mix(c, T_FLECK, bar * fleck)


def ptarmigan_head(parts, nb, hc):
	head = [fb.capsule(nb, hc, 0.041, 0.029, segs=14), fb.ellipsoid(hc, V(0.0285, 0.0285, 0.034))]
	parts.append(Part("HEAD", nb, head, lambda co, n: col(ptc(co, n, 0.85 * ss(-0.02, 0.012, co.y - hc.y))), voxel=0.0032, smooth=6))
	b0 = hc + V(0, -0.003, -0.030)
	parts.append(Part("HEAD2__", nb, [fb.capsule(b0, b0 + V(0, -0.006, -0.016), 0.0078, 0.0028, segs=9)], lambda co, n: col((0.12, 0.115, 0.12)), gloss=True))
	parts.append(eyes(nb, hc, V(0.0245, 0.004, -0.013), 0.0052))
	comb = [fb.ellipsoid(hc + V(0.0215 * x, 0.0165, -0.012), V(0.0035, 0.0035, 0.0095), segs=8, rings=6) for x in (-1, 1)]
	parts.append(Part("HEAD4__", nb, comb, lambda co, n: col((0.60, 0.27, 0.23))))


T_BUDGET = {"BODY": 800, "HEAD": 600, "HEAD2": 80, "HEAD3": 130, "HEAD4": 90, "TAIL": 160, "LEG_BL": 110, "LEG_BR": 110, "BODY1": 200, "BODY3": 200,
	"WING_L": 220, "WING_R": 220, "WINGTIP_L": 280, "WINGTIP_R": 280}


def ptarmigan_parts(pose):
	parts = []
	fly, puff = pose == "fly", pose == "puff"
	by = 0.0 if fly else (0.082 if puff else 0.104)
	bc = V(0, by, 0)
	k = 1.16 if puff else 1.0
	body = [fb.ellipsoid(bc + V(0, 0, -0.028), V(0.068 * k, 0.070 * k, 0.078)), fb.ellipsoid(bc + V(0, 0.004, 0.035), V(0.066 * k, 0.064 * k, 0.092)), fb.ellipsoid(bc + V(0, -0.008, 0.004), V(0.070 * k, 0.058 * k, 0.095)),
		fb.ellipsoid(bc + V(0, 0.002, 0.090), V(0.044 * k, 0.036 * k, 0.075), rot=(-4, 0, 0))]
	if not fly and not puff:
		for b in body:
			rot_bm(b, (-10, 0, 0), bc)
	b = Part("BODY", bc, body, lambda co, n: col(ptc(co, n, 0.8 * ss(0.45, 0.85, n.y) * ss(0.09, 0.02, co.z))), voxel=0.0048, smooth=8)
	b.down = 0.003 if puff else 0.0
	parts.append(b)
	# Short dark tail, white over the top.
	tp = bc + V(0, -0.002, 0.095)
	fan = fb.ellipsoid(bc + V(0, -0.004, 0.150), V(0.032 if not fly else 0.048, 0.0065, 0.044))
	top = fb.ellipsoid(bc + V(0, 0.006, 0.135), V(0.030, 0.012, 0.045))
	parts.append(Part("TAIL", tp, [fan, top], lambda co, n: col(T_DARK if co.z > bc.z + 0.168 or n.y < -0.1 or abs(co.x) > 0.026 else T_TOP), voxel=0.0036, smooth=3))
	if not fly:
		for x in (-1, 1):
			w = fb.ellipsoid(bc + V(0.056 * x * k, 0.006, 0.034), V(0.017, 0.040, 0.088))
			rot_bm(w, (-6, 0, 0), bc)
			parts.append(Part("BODY%d" % (x + 2), bc, [w], lambda co, n: col(mix(ptc(co, n, 0.25), T_SIDE, 0.35 * ss(0.05, 0.1, co.z))), voxel=0.0036, smooth=4))
		if not puff:
			for x, nm in ((-1, "LEG_BL"), (1, "LEG_BR")):  # feathered to the toes
				hip = V(0.028 * x, 0.062, 0.006)
				f = [fb.capsule(hip, V(0.029 * x, 0.018, 0.0), 0.0215, 0.0150, segs=9), fb.ellipsoid(V(0.029 * x, 0.010, -0.014), V(0.0145, 0.010, 0.026), segs=10, rings=7)]
				parts.append(Part(nm, hip, f, lambda co, n: col(mix(T_UNDER, T_SIDE, 0.6)), voxel=0.0035, smooth=3))
		nb = bc + (V(0, 0.040, -0.062) if not puff else V(0, 0.042, -0.052))
		ptarmigan_head(parts, nb, nb + (V(0, 0.060, -0.020) if not puff else V(0, 0.036, -0.020)))
	else:
		# Short round grouse wings: separate primaries at the tip, scalloped behind, thin at the edges.
		half = 0.31
		for x, sfx in ((-1, "L"), (1, "R")):
			sh, wr = bc + V(0.045 * x, 0.030, -0.030), bc + V((0.045 + half * 0.46) * x, 0.030, -0.030)

			def sheet(u0, u1, org, lead, trail, x=x):
				"""A thin wing panel from span u0 to u1; lead(u), trail(u): its edges (z, metres)."""
				bm = bmesh.new()
				nu, nv = 14, 5
				rows = {}
				for face in (1, -1):
					for i in range(nu + 1):
						u = u0 + (u1 - u0) * i / nu
						for j in range(nv + 1):
							t = j / nv
							th = 0.0065 * (1 - u) ** 0.5 * math.sin(math.pi * min(1.0, 0.12 + t * 0.88)) ** 0.7 + 0.0008
							camber = 0.012 * math.sin(math.pi * t) * (1 - 0.6 * u)
							rows[face, i, j] = bm.verts.new(V(sh.x + half * u * x, sh.y + camber + face * th, sh.z + lead(u) + (trail(u) - lead(u)) * t))
				for face in (1, -1):
					for i in range(nu):
						for j in range(nv):
							bm.faces.new([rows[face, i, j], rows[face, i + 1, j], rows[face, i + 1, j + 1], rows[face, i, j + 1]])
				bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
				bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
				return bm
			lead = lambda u: -0.012 - 0.018 * math.sin(math.pi * min(1.0, u * 1.1)) + 0.085 * max(0.0, u - 0.55) ** 1.5 * 2.2
			trail = lambda u: 0.098 + 0.012 * math.sin(math.pi * u) - 0.090 * max(0.0, u - 0.5) ** 1.6 * 1.6 - 0.011 * abs(math.sin(u * 9.0 * math.pi)) * ss(0.35, 0.9, u)

			def wcol(co, n):
				u = abs(co.x - sh.x) / half
				c = mix((0.86, 0.865, 0.87), (0.70, 0.75, 0.82), ss(0.02, 0.075, co.z - sh.z) * 0.8)
				if n.y < -0.1:
					c = (0.68, 0.73, 0.80)
				return col(mix(c, (0.40, 0.41, 0.44), ss(0.86, 0.98, u) * 0.6))
			parts.append(Part("WING_" + sfx, sh, [sheet(0.0, 0.47, sh, lead, trail)], wcol))
			parts.append(Part("WINGTIP_%s__WING_%s" % (sfx, sfx), wr, [sheet(0.45, 1.0, sh, lead, trail)], wcol))
		nb = bc + V(0, 0.016, -0.075)
		ptarmigan_head(parts, nb, nb + V(0, 0.018, -0.062))
	return parts, T_BUDGET


# ----------------------------------------------------------------------------------- main
JOBS = {
	"penguin": [(penguin_parts, "stand")], "penguin_chick": [(chick_parts, "stand")],
	"snow_hare": [(snow_hare_parts, "stand")], "snow_hare_sit": [(snow_hare_sit_parts, "stand")],
	"ptarmigan": [(lambda: ptarmigan_parts("stand"), "stand"), (lambda: ptarmigan_parts("fly"), "fly")],
	"ptarmigan_sit": [(lambda: ptarmigan_parts("puff"), "stand")],
}
only = [a.split("=", 1)[1].split(",") for a in _args if a.startswith("--only=")]
for sid in (only[0] if only else JOBS):
	fb.reset()
	print("[rime] ", sid)
	for fn, pose in JOBS[sid]:
		parts, budgets = fn()
		build(parts, pose, budgets, ("BODY", "HEAD", "HIND", "FRONT", "TAIL") if "hare" in sid else ("BODY", "HEAD") if "ptarmigan" in sid else ())
	bpy.ops.object.select_all(action='SELECT')
	bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "%s_parts.glb" % sid), export_format='GLB', export_colors=True, export_yup=True, export_apply=False, export_animations=False)
