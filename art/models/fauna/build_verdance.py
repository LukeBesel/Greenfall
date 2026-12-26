"""Verdance's own small animals for the MultiMesh path, made with build_small.py's helpers:
tawny owl (perched and in flight), hedgehog (walking and rolled up), a mallard duck
(the brown female, build_small.py makes the drake) and her duckling.

Each goes to art/models/fauna/<id>_parts.glb and is assembled by FaunaModels.sculpted(). Coordinates
are the game's (x right, y up, -z forward), metres, feet at y = 0 (swimmers: the water line).
Colours are sRGB as in build_small.py: art/shaders/fauna.gdshader pulls their saturation down.

Run: blender -b --python art/models/fauna/build_verdance.py -- [--which=tawny_owl,hedgehog] [--preview=DIR] [--out=DIR]
"""
import bpy
import bmesh
import sys
import os
import math
import random
from mathutils import Vector, Matrix, Euler, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(HERE)
if "--" not in sys.argv:
	sys.argv.append("--")
sys.argv.append("--only=")  # build_small.py builds nothing of its own when it is imported
import fauna_blend as fb
import build_small as bs

V, rot_bm, rgba, G = bs.V, bs.rot_bm, bs.rgba, bs.G
opt = bs.opt


class Part(bs.Part):
	"""A part with its own triangle budget (tris; 0: as modelled)."""

	def __init__(self, name, pivot, solids, color, tris=0, **kw):
		super().__init__(name, pivot, solids, color, **kw)
		self.tris = tris


def build(parts, root_name):
	root = fb.link(bpy.data.objects.new(root_name, None))
	mat = fb.material("Mat", (1, 1, 1, 1), 0.7)
	gl = fb.material("Gloss", (0.05, 0.05, 0.05, 1), 0.05)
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
		tris = sum(len(f.vertices) - 2 for f in o.data.polygons)
		if p.tris and tris > p.tris:
			o.modifiers.new("d", 'DECIMATE').ratio = p.tris / tris
			bpy.ops.object.modifier_apply(modifier="d")
		bpy.ops.object.shade_smooth()
		fb.colors(o, lambda co, n: p.color(co, n))
		o.data.transform(Matrix.Translation(-p.pivot))
		o.data.transform(G)
		o.location = G @ p.pivot
		o.parent = root
	print("[verdance] %s: %d tris" % (root_name, sum(sum(len(f.vertices) - 2 for f in o.data.polygons) for o in root.children)))
	return root


def mix(a, b, t):
	t = max(0.0, min(1.0, t))
	return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def sstep(a, b, x):
	t = max(0.0, min(1.0, (x - a) / (b - a)))
	return t * t * (3 - 2 * t)


def shade(c, k):
	return tuple(min(1.0, v * k) for v in c)


def eyes(name, piv, spots, r, col=(0.03, 0.02, 0.015)):
	sol = [fb.ellipsoid(e, V(r, r, r * 0.75), segs=12, rings=8) for e in spots]
	return Part(name, piv, sol, lambda co, n: rgba(col), gloss=True)


def vane(origin, stations, th, camber, x, nz=6):
	"""A wing segment as a grid, so bars can be painted on it: stations (x out, z front, z back)."""
	bm = bmesh.new()
	rows = []
	for side in (1, -1):
		grid = []
		for sx, zf, zb in stations:
			row = []
			for j in range(nz + 1):
				u = j / nz
				edge = min(1.0, 4.0 * min(u, 1 - u) + 0.15)
				y = camber * 4 * u * (1 - u) * (1 - 0.3 * u) + side * th * 0.5 * edge * (1.0 - 0.5 * u)
				row.append(bm.verts.new(origin + V(sx * x, y, zf + (zb - zf) * u)))
			grid.append(row)
		rows.append(grid)
	n = len(stations)
	for g in rows:
		for i in range(n - 1):
			for j in range(nz):
				bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
	a, b = rows
	for i in range(n - 1):
		for j in (0, nz):
			bm.faces.new((a[i][j], a[i + 1][j], b[i + 1][j], b[i][j]))
	for j in range(nz):
		for i in (0, n - 1):
			bm.faces.new((a[i][j], a[i][j + 1], b[i][j + 1], b[i][j]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	return bm


# ------------------------------------------------------------------------------ tawny owl
OWL_BACK, OWL_DARK, OWL_PALE, OWL_DISC = (0.5, 0.4, 0.3), (0.26, 0.195, 0.145), (0.76, 0.67, 0.55), (0.66, 0.58, 0.48)


def owl_head(hc, nb, k=1.0):
	"""A big round head, hardly any neck, two pale facial discs with a dark rim, black eyes."""
	def headc(co, n):
		r = co - hc
		m = noise.noise(co * 55.0)
		c = mix(OWL_BACK, OWL_DARK, sstep(-0.05, 0.4, m))
		if r.y > 0.03 and abs(abs(r.x) - 0.02) < 0.007 and r.z < 0.02:
			c = OWL_PALE  # the two pale crown stripes
		if r.z < -0.028:
			d = min((V(r.x - 0.029 * x, r.y + 0.002, 0)).length for x in (-1, 1))
			if d < 0.034:
				c = mix(OWL_DISC, shade(OWL_DISC, 0.78), sstep(0.016, 0.004, d))
			elif d < 0.043:
				c = OWL_DARK
			if abs(r.x) < 0.009 and r.y > -0.012:
				c = mix(OWL_BACK, OWL_DARK, 0.4)  # the dark wedge between the discs
			elif abs(r.x) < 0.02 and 0.012 < r.y < 0.034:
				c = OWL_PALE  # brows
		return rgba(c)
	head = [fb.ellipsoid(hc, V(0.075, 0.066, 0.064)), fb.capsule(nb, hc + V(0, -0.01, 0.006), 0.066, 0.064, segs=16)]
	for x in (-1, 1):
		d = fb.ellipsoid(hc + V(0.029 * x, -0.002, -0.052), V(0.036, 0.04, 0.014))
		rot_bm(d, (0, -20 * x, 0), hc + V(0.029 * x, -0.002, -0.052))
		head.append(d)
	parts = [Part("HEAD", nb, head, headc, tris=760, voxel=0.0042, smooth=5)]
	bb = hc + V(0, -0.006, -0.062)
	bill = [fb.capsule(bb, bb + V(0, -0.012, -0.011), 0.0075, 0.005, segs=8), fb.capsule(bb + V(0, -0.012, -0.011), bb + V(0, -0.024, -0.009), 0.005, 0.0016, segs=8)]
	parts.append(Part("HEAD2__", nb, bill, lambda co, n: rgba((0.7, 0.64, 0.42)), tris=110))
	parts.append(eyes("HEAD3__", nb, [hc + V(0.029 * x, 0.003, -0.063) for x in (-1, 1)], 0.0125))
	return parts


def owl_belly(co, streak):
	"""Buff with dark streaks running down, each a little crooked."""
	s = math.sin(co.x * 250.0 + 3.0 * noise.noise(V(0, co.y, 3.0) * 16.0)) + 0.9 * noise.noise(V(co.x * 90.0, co.y * 26.0, 0.0))
	return mix(OWL_PALE, OWL_DARK, sstep(-0.1, 0.8, s) * streak)


def owl_parts(flying):
	parts = []
	if not flying:
		bc = V(0, 0.137, 0.012)

		def bodyc(co, n):
			front = sstep(-0.1, -0.45, n.z)
			back = mix(OWL_BACK, OWL_DARK, sstep(0.0, 0.5, noise.noise(co * 48.0)))
			return rgba(mix(back, owl_belly(co, 0.75), front))
		body = [fb.ellipsoid(bc, V(0.08, 0.122, 0.078)), fb.ellipsoid(V(0, 0.182, -0.004), V(0.082, 0.078, 0.07)), fb.ellipsoid(V(0, 0.06, 0.012), V(0.058, 0.052, 0.054))] + [fb.ellipsoid(V(0.03 * x, 0.034, -0.012), V(0.026, 0.03, 0.028)) for x in (-1, 1)]
		rot_bm(body[0], (10, 0, 0), bc)
		parts.append(Part("BODY", bc, body, bodyc, tris=1000, voxel=0.0048, smooth=6))

		def wingc(co, n):
			c = mix(OWL_BACK, OWL_DARK, sstep(0.0, 0.45, noise.noise(co * 45.0)))
			if co.y < 0.115 and math.sin(co.y * 230.0) > 0.35:
				c = OWL_DARK  # barred flight feathers
			if abs(co.x) < 0.075 and co.y > 0.12 and math.sin(co.y * 190.0) > 0.45 and co.z > 0.02:
				c = OWL_PALE  # the row of pale spots along the shoulder
			return rgba(c)
		for x in (-1, 1):
			w = fb.ellipsoid(V(0.064 * x, 0.142, 0.026), V(0.024, 0.108, 0.06))
			rot_bm(w, (15, 0, 3 * x), V(0.064 * x, 0.142, 0.026))
			tip = fb.ellipsoid(V(0.034 * x, 0.06, 0.074), V(0.024, 0.066, 0.016))
			rot_bm(tip, (22, 0, -14 * x), V(0.034 * x, 0.06, 0.074))
			parts.append(Part("BODY%d" % (x + 2), bc, [w, tip], wingc, tris=460, voxel=0.0042, smooth=5))
		tp = V(0, 0.07, 0.055)
		fan = fb.ellipsoid(V(0, 0.02, 0.082), V(0.038, 0.07, 0.01))
		rot_bm(fan, (16, 0, 0), tp)
		parts.append(Part("BODY4", tp, [fan], lambda co, n: rgba(mix(OWL_BACK, OWL_DARK, 0.9 if math.sin(co.y * 260.0) > 0.2 else 0.1)), tris=180))
		for x in (-1, 1):
			leg = [fb.capsule(V(0.029 * x, 0.034, -0.008), V(0.03 * x, 0.012, -0.016), 0.02, 0.013, segs=10)]
			for a in (-24, 6, 30):
				leg.append(fb.capsule(V(0.03 * x, 0.01, -0.014), V(0.03 * x + math.sin(math.radians(a)) * 0.026, 0.003, -0.014 - math.cos(math.radians(a)) * 0.026), 0.007, 0.0035, segs=6))
			parts.append(Part("BODY%d" % (x + 7), bc, leg, lambda co, n: rgba(mix(OWL_PALE, OWL_BACK, 0.35)), tris=170))
		parts += owl_head(V(0, 0.272, -0.026), V(0, 0.225, -0.008))
		return parts
	bc = V(0, 0.0, 0)

	def bodyf(co, n):
		back = mix(OWL_BACK, OWL_DARK, sstep(0.0, 0.5, noise.noise(co * 48.0)))
		return rgba(mix(back, owl_belly(co, 0.7), sstep(0.1, -0.4, n.y)))
	body = [fb.ellipsoid(V(0, 0, 0.01), V(0.066, 0.062, 0.12)), fb.ellipsoid(V(0, 0.004, -0.055), V(0.068, 0.064, 0.07)), fb.ellipsoid(V(0, 0.002, 0.11), V(0.036, 0.03, 0.06))]
	parts.append(Part("BODY", bc, body, bodyf, tris=620, voxel=0.0048, smooth=6))
	tail = vane(V(0, 0.004, 0.12), [(-0.082, 0.05, 0.1), (-0.052, 0.01, 0.128), (-0.018, -0.02, 0.14), (0.018, -0.02, 0.14), (0.052, 0.01, 0.128), (0.082, 0.05, 0.1)], 0.008, 0.004, 1, nz=9)
	parts.append(Part("BODY4", bc, [tail], lambda co, n: rgba(mix(OWL_BACK, OWL_DARK, 0.9 if math.sin(co.z * 150.0) > 0.1 else 0.0))))
	half = 0.47
	for x, sfx in ((-1, "L"), (1, "R")):
		sh = V(0.05 * x, 0.028, -0.05)
		wr = sh + V(0.21 * x, 0, 0)
		arm = [(0.0, -0.012, 0.15), (0.05, -0.02, 0.178), (0.1, -0.024, 0.19), (0.15, -0.024, 0.194), (0.21, -0.018, 0.186)]
		hand = [(-0.004, -0.018, 0.186), (0.05, -0.014, 0.182), (0.085, -0.006, 0.172), (0.115, 0.002, 0.176), (0.145, 0.014, 0.158), (0.172, 0.026, 0.162), (0.2, 0.042, 0.138), (0.222, 0.058, 0.14), (0.243, 0.076, 0.116)]

		def barred(co, n, o=sh):
			d = co - o
			bars = math.sin(d.z * 125.0 + abs(d.x) * 5.0)
			if n.y < -0.1:
				return rgba(mix(OWL_PALE, OWL_BACK, 0.75 if bars > 0.45 and d.z > 0.05 else 0.12))
			c = mix(OWL_BACK, OWL_DARK, sstep(0.0, 0.5, noise.noise(co * 40.0)))
			if d.z > 0.055:
				c = OWL_DARK if bars > 0.1 else mix(OWL_BACK, OWL_PALE, 0.35)
			elif 0.03 < d.z < 0.055 and math.sin(d.x * 160.0) > 0.4:
				c = OWL_PALE
			return rgba(c)
		parts.append(Part("WING_" + sfx, sh, [vane(sh, arm, 0.02, 0.014, x, nz=12)], barred))
		parts.append(Part("WINGTIP_%s__WING_%s" % (sfx, sfx), wr, [vane(wr, hand, 0.013, 0.01, x, nz=12)], barred))
	parts += owl_head(V(0, 0.022, -0.118), V(0, 0.008, -0.07))
	return parts


# ------------------------------------------------------------------------------- hedgehog
HOG_FACE, HOG_FUR, HOG_BASE, HOG_TIP = (0.6, 0.5, 0.4), (0.52, 0.43, 0.34), (0.24, 0.19, 0.15), (0.78, 0.7, 0.57)


def spines(centre, radii, count, length, keep, sweep, seed=3):
	"""Three-sided spines standing out of an ellipsoid, swept back, evenly scattered."""
	rnd = random.Random(seed)
	bm = bmesh.new()
	gold = math.pi * (3 - math.sqrt(5))
	for i in range(count):
		y = 1 - 2 * (i + 0.5) / count
		r = math.sqrt(max(0.0, 1 - y * y))
		d = V(math.cos(gold * i) * r, y, math.sin(gold * i) * r)
		p = centre + V(d.x * radii.x, d.y * radii.y, d.z * radii.z)
		if not keep(p, d):
			continue
		n = V(d.x / radii.x, d.y / radii.y, d.z / radii.z).normalized()
		out = (n + sweep + V(rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)) * 0.3).normalized()
		a = n.orthogonal().normalized()
		b = n.cross(a)
		w = 0.0042
		base = [bm.verts.new(p - n * 0.004 + (a * math.cos(t) + b * math.sin(t)) * w) for t in (0, 2.094, 4.189)]
		tip = bm.verts.new(p + out * length * rnd.uniform(0.8, 1.15))
		for k in range(3):
			bm.faces.new((base[k], base[(k + 1) % 3], tip))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	return bm


def spine_color(centre, radii, length):
	def f(co, n):
		d = co - centre
		out = V(d.x / radii.x, d.y / radii.y, d.z / radii.z).length
		return rgba(HOG_TIP if out > 1.04 else HOG_BASE)
	return f


def hog_parts(rolled):
	parts = []
	if rolled:
		c, r = V(0, 0.068, 0), V(0.088, 0.07, 0.094)
		parts.append(Part("BODY", V(0, 0, 0), [fb.ellipsoid(c, r, segs=20, rings=12)], lambda co, n: rgba(HOG_BASE)))
		face = lambda p, d: d.y > -0.8 and not (d.z < -0.86 and d.y < 0.1)
		parts.append(Part("BODY1", V(0, 0, 0), [spines(c, r, 560, 0.026, face, V(0, 0.1, 0.12))], spine_color(c, r, 0.026)))
		nose = [fb.ellipsoid(V(0, 0.05, -0.09), V(0.026, 0.024, 0.014)), fb.ellipsoid(V(0, 0.044, -0.104), V(0.007, 0.006, 0.005))]
		parts.append(Part("BODY2", V(0, 0, 0), nose, lambda co, n: rgba((0.08, 0.06, 0.055) if co.z < -0.1 else HOG_FACE), tris=200))
		return parts
	c, r = V(0, 0.074, 0.018), V(0.076, 0.066, 0.108)

	def bodyc(co, n):
		return rgba(mix(HOG_FUR, HOG_BASE, sstep(0.05, 0.075, co.y)))
	parts.append(Part("BODY", V(0, 0, 0), [fb.ellipsoid(c, r), fb.ellipsoid(V(0, 0.05, 0.0), V(0.066, 0.034, 0.1))], bodyc, tris=420, voxel=0.0045, smooth=5))
	parts.append(Part("BODY1", V(0, 0, 0), [spines(c, r, 620, 0.026, lambda p, d: p.y > 0.045 and d.z > -0.8, V(0, 0.05, 0.75))], spine_color(c, r, 0.026)))
	hp = V(0, 0.066, -0.07)
	hc = V(0, 0.058, -0.1)

	def headc(co, n):
		q = co - hc
		k = mix(HOG_FACE, shade(HOG_FACE, 0.62), sstep(-0.012, -0.05, q.z) * sstep(-0.006, 0.01, q.y))  # a darker mask down the snout
		return rgba(shade(k, 1.18) if q.y < -0.01 else k)
	head = [fb.ellipsoid(hc, V(0.04, 0.038, 0.042)), fb.capsule(hc + V(0, -0.004, -0.02), hc + V(0, -0.018, -0.062), 0.024, 0.0085, segs=14)]
	parts.append(Part("HEAD", hp, head, headc, tris=420, voxel=0.003, smooth=5))
	parts.append(Part("HEAD2__", hp, [fb.ellipsoid(hc + V(0, -0.017, -0.069), V(0.0075, 0.0068, 0.0065), segs=10, rings=7)], lambda co, n: rgba((0.05, 0.04, 0.04)), gloss=True))
	ears = []
	for x in (-1, 1):
		e = fb.ellipsoid(hc + V(0.028 * x, 0.026, -0.002), V(0.012, 0.013, 0.005), segs=10, rings=7)
		rot_bm(e, (0, -30 * x, -18 * x), hc + V(0.028 * x, 0.026, -0.002))
		ears.append(e)
	parts.append(Part("HEAD4__", hp, ears, lambda co, n: rgba(shade(HOG_FACE, 0.8))))
	parts.append(eyes("HEAD3__", hp, [hc + V(0.0215 * x, 0.007, -0.03) for x in (-1, 1)], 0.0056))
	for x, s in ((-1, "L"), (1, "R")):
		for nm, z in (("LEG_F", -0.05), ("LEG_B", 0.075)):
			top = V(0.04 * x, 0.045, z)
			leg = [fb.capsule(top, V(0.044 * x, 0.012, z), 0.015, 0.01, segs=8), fb.ellipsoid(V(0.045 * x, 0.007, z - 0.01), V(0.011, 0.007, 0.019), segs=8, rings=6)]
			parts.append(Part(nm + s, top, leg, lambda co, n: rgba(shade(HOG_FUR, 0.62)), tris=120))
	return parts


# ------------------------------------------------------------------- mallard duck, duckling
HEN, HEN_DARK, HEN_PALE = (0.6, 0.49, 0.37), (0.29, 0.22, 0.17), (0.78, 0.69, 0.56)


def hen_parts(flying):
	"""The drake's shape (build_small.py) in the duck's plumage: buff, every feather dark in the middle."""
	parts = bs.duck_parts(flying)

	def mottle(co, n):
		k = noise.noise(co * 46.0) + 0.5 * noise.noise(co * 95.0)
		return rgba(mix(HEN if n.y > -0.3 else HEN_PALE, HEN_DARK, sstep(-0.05, 0.4, k) * (0.85 if n.y > -0.2 else 0.35)))

	def headc(co, n, piv=None):
		q = co - hc
		c = mix(HEN_PALE, HEN, 0.4 + 0.5 * noise.noise(co * 80.0))
		if q.y > 0.022 or (abs(q.y - 0.008) < 0.007 and abs(q.x) > 0.018):
			c = HEN_DARK  # cap and the line through the eye
		return rgba(mix(c, HEN, 0.8)) if (co - bc).length < 0.165 and q.y < -0.03 else rgba(c)
	bc = V(0, 0.0 if flying else 0.065, 0)
	hc = bc + (V(0, 0.155, -0.175) if not flying else V(0, 0.05, -0.32))
	out = []
	for p in parts:
		if p.name.startswith("HEAD2"):
			p.color = lambda co, n: rgba(HEN_DARK if co.z > hc.z - 0.075 and n.y > 0.3 else (0.66, 0.47, 0.3))
		elif p.name.startswith("HEAD3"):
			p.color = lambda co, n: rgba((0.03, 0.02, 0.015))
		elif p.name.startswith("HEAD"):
			p.color = headc
		elif p.name == "TAIL":
			p.solids = p.solids[:1]  # no curled drake feathers
			p.color = mottle
		elif p.name in ("BODY1", "BODY3") and not flying:
			def wing(co, n):
				r = co - bc
				return rgba((0.36, 0.41, 0.54)) if abs(r.x) > 0.088 and 0.055 < r.z < 0.09 and r.y < 0.04 else mottle(co, n)
			p.color = wing
		elif not (flying and p.name in ("BODY4", "BODY6")):
			p.color = mottle
		budget = {"BODY": 1100, "HEAD": 800}.get(p.name, 300)
		q = Part(p.name, p.pivot, p.solids, p.color, tris=budget, voxel=p.voxel, smooth=p.smooth, gloss=p.gloss, sub=p.sub)
		out.append(q)
	return out


DUCKL_Y, DUCKL_B = (0.8, 0.7, 0.45), (0.36, 0.28, 0.2)


def duckling_parts():
	parts = []
	bc = V(0, 0.028, 0)

	def down(co, n):
		c = mix(DUCKL_Y, DUCKL_B, sstep(-0.05, 0.45, n.y))
		if n.y > 0.1 and min((co - V(0.026 * x, 0.052, z)).length for x in (-1, 1) for z in (-0.012, 0.036)) < 0.012:
			c = DUCKL_Y  # four yellow spots on the back
		return rgba(shade(c, 1.0 + 0.07 * noise.noise(co * 90.0)))
	body = [fb.ellipsoid(bc, V(0.037, 0.032, 0.055)), fb.ellipsoid(bc + V(0, 0.004, -0.03), V(0.031, 0.031, 0.032)), fb.ellipsoid(bc + V(0, 0.012, 0.052), V(0.014, 0.012, 0.02))]
	parts.append(Part("BODY", bc, body, down, tris=420, voxel=0.0026, smooth=6))
	hp, hc = V(0, 0.048, -0.038), V(0, 0.087, -0.05)

	def headc(co, n):
		q = co - hc
		c = DUCKL_Y
		if q.y > 0.0145 or (n.z > 0.5 and q.y > -0.012) or (abs(q.y - 0.003) < 0.0035 and abs(q.x) > 0.012):
			c = DUCKL_B
		return rgba(c)
	parts.append(Part("HEAD", hp, [fb.ellipsoid(hc, V(0.0235, 0.0235, 0.0265)), fb.capsule(hp, hc, 0.022, 0.019, segs=12)], headc, tris=420, voxel=0.0022, smooth=5))
	parts.append(Part("HEAD2__", hp, [fb.ellipsoid(hc + V(0, -0.006, -0.031), V(0.0088, 0.004, 0.013), segs=10, rings=7)], lambda co, n: rgba((0.42, 0.35, 0.3))))
	parts.append(eyes("HEAD3__", hp, [hc + V(0.0185 * x, 0.0035, -0.0115) for x in (-1, 1)], 0.0046))
	for x in (-1, 1):
		w = fb.ellipsoid(bc + V(0.034 * x, 0.01, 0.002), V(0.007, 0.012, 0.024), segs=10, rings=7)
		parts.append(Part("BODY%d" % (x + 2), bc, [w], lambda co, n: rgba(mix(DUCKL_B, DUCKL_Y, 0.25))))
	return parts


# ----------------------------------------------------------------------------------- main
MODELS = {
	"tawny_owl": {"stand": lambda: owl_parts(False), "fly": lambda: owl_parts(True), "view": 1.0},
	"hedgehog": {"stand": lambda: hog_parts(False), "view": 0.7},
	"hedgehog_tuck": {"stand": lambda: hog_parts(True), "view": 0.7},
	"duck_hen": {"stand": lambda: hen_parts(False), "view": 1.2},
	"duckling": {"stand": duckling_parts, "view": 0.45},
}


def preview(sid, k):
	pv = fb.material("Prev", (1, 1, 1, 1), 0.7)
	vc = pv.node_tree.nodes.new("ShaderNodeVertexColor")
	vc.layer_name = "Col"
	gm = pv.node_tree.nodes.new("ShaderNodeGamma")
	gm.inputs["Gamma"].default_value = 2.2
	pv.node_tree.links.new(vc.outputs["Color"], gm.inputs["Color"])
	pv.node_tree.links.new(gm.outputs["Color"], pv.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
	saved = {o.name: o.data.materials[0] for o in bpy.data.objects if o.type == 'MESH'}
	for nm in saved:
		bpy.data.objects[nm].data.materials[0] = pv
	bpy.ops.mesh.primitive_plane_add(size=6, location=(0, 0, -0.001))
	ground = bpy.context.object
	fly = bpy.data.objects.get("fly")
	if fly:
		fly.location = (0, 0, -20)
	mid = Vector((0, 0, 0.17 * k))
	for tag, at in (("q", (0.62, 0.8, 0.45)), ("side", (1.05, 0.0, 0.25)), ("front", (0.0, 1.05, 0.25)), ("back", (-0.6, -0.75, 0.6))):
		fb.preview(os.path.join(opt["preview"], "v_%s_%s.png" % (sid, tag)), Vector(at) * k + mid * 0.5, mid, res=(400, 340), samples=16)
	if fly:
		fly.location = (0, 0, 0.4)
		stand = bpy.data.objects["stand"]
		stand.location = (0, 0, -20)
		for tag, at in (("flyq", (0.9, 1.0, 0.75)), ("flytop", (0.05, -0.5, 1.5))):
			fb.preview(os.path.join(opt["preview"], "v_%s_%s.png" % (sid, tag)), Vector(at) * k * 1.1 + Vector((0, 0, 0.4)), (0, 0, 0.4), res=(400, 340), samples=16)
		stand.location = fly.location = (0, 0, 0)
	for nm, m in saved.items():
		bpy.data.objects[nm].data.materials[0] = m
	bpy.data.objects.remove(ground)
	for nm in ("PrevCam", "PrevSun"):
		bpy.data.objects.remove(bpy.data.objects[nm])


for sid in opt.get("which", ",".join(MODELS)).split(","):
	fb.reset()
	for pose in ("stand", "fly"):
		if pose in MODELS[sid]:
			build(MODELS[sid][pose](), pose)
	if opt.get("preview"):
		preview(sid, MODELS[sid]["view"])
	out = os.path.join(opt.get("out", HERE), "%s_parts.glb" % sid)
	bpy.ops.object.select_all(action='SELECT')
	bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_colors=True, export_yup=True, export_apply=False, export_animations=False)
	print("[verdance] exported", out)
