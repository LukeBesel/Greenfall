"""Tidewell's own animals (fauna/models/tidewell.gd): terns, gulls, oystercatchers, cormorants, pelicans
and flamingos, the shore crab, the sea turtle, the dolphin, the reef fish and the eagle ray. Same parts, axes
and rig names as build_small.py (its helpers are used from there); bodies, necks and wings here are lofted from
measured cross sections, feathers are drawn in the vertex colours.

Game coordinates: x right, y up, -z ahead, metres, feet at y = 0 (sea animals: the water line at y = 0).
Run: blender -b --python art/models/fauna/build_tidewell.py -- [--only=tern,crab] [--preview=DIR] [--views=q,side,top,front]
"""
import os

_small = os.path.join(os.path.dirname(os.path.abspath(__file__)), "build_small.py")
exec(compile(open(_small).read().split("# ----------------------------------------------------------------------------------- main")[0], _small, "exec"), globals())
Euler = __import__("mathutils").Euler


# ----------------------------------------------------------------------------------- solids
def lerp(a, b, t):
	return a + (b - a) * t


def mix(a, b, t):
	t = max(0.0, min(1.0, t))
	return tuple(lerp(a[i], b[i], t) for i in range(3))


def step(a, b, x):
	t = max(0.0, min(1.0, (x - a) / (b - a)))
	return t * t * (3 - 2 * t)


def spline(keys, t):
	"""Catmull-Rom through equally spaced keys (tuples), t 0..1."""
	n = len(keys) - 1
	f = max(0.0, min(1.0, t)) * n
	i = min(int(f), n - 1)
	u = f - i
	p = [keys[max(0, min(n, i + k))] for k in (-1, 0, 1, 2)]
	out = []
	for d in range(len(keys[0])):
		a, b, c, e = (q[d] for q in p)
		out.append(0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - e) * u * u + (3 * b - a - 3 * c + e) * u ** 3))
	return out


def by_z(keys, z):
	"""Smooth values at z of keys (z, a, b, ..) in order of z."""
	if z <= keys[0][0]:
		return list(keys[0][1:])
	for i in range(len(keys) - 1):
		if z <= keys[i + 1][0]:
			u = (z - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
			p = [keys[max(0, min(len(keys) - 1, i + k))] for k in (-1, 0, 1, 2)]
			out = []
			for d in range(1, len(keys[0])):
				m1 = (p[2][d] - p[0][d]) / max(1e-6, p[2][0] - p[0][0]) * (p[2][0] - p[1][0])
				m2 = (p[3][d] - p[1][d]) / max(1e-6, p[3][0] - p[1][0]) * (p[2][0] - p[1][0])
				h = (2 * u ** 3 - 3 * u * u + 1, u ** 3 - 2 * u * u + u, -2 * u ** 3 + 3 * u * u, u ** 3 - u * u)
				out.append(h[0] * p[1][d] + h[1] * m1 + h[2] * p[2][d] + h[3] * m2)
			return out
	return list(keys[-1][1:])


def loft(keys, rings=14, segs=14, n=2.0):
	"""A closed skin through sections (y, z, half width, half height) in the x = 0 plane."""
	bm = bmesh.new()
	rows = []
	pts = [spline(keys, i / rings) for i in range(rings + 1)]
	for i, (y, z, w, h) in enumerate(pts):
		a, b = pts[max(0, i - 1)], pts[min(rings, i + 1)]
		t = Vector((0, b[0] - a[0], b[1] - a[1])).normalized()
		up = Vector((1, 0, 0)).cross(t)
		w, h = max(w, 0.0006), max(h, 0.0006)
		row = []
		for k in range(segs):
			an = 2 * math.pi * k / segs
			c, s = math.cos(an), math.sin(an)
			row.append(bm.verts.new(V(math.copysign(abs(c) ** (2 / n), c) * w, y, z) + up * (math.copysign(abs(s) ** (2 / n), s) * h)))
		rows.append(row)
	for a, b in zip(rows, rows[1:]):
		for k in range(segs):
			bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
	bm.faces.new(rows[0])
	bm.faces.new(rows[-1])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	return bm


def sheet(at, nu, nv, th, edge=0.12):
	"""A thin closed blade: at(u, v) -> Vector, 0..1 each; th its thickness, thinner to the edges."""
	bm = bmesh.new()
	P = [[at(i / nu, j / nv) for j in range(nv + 1)] for i in range(nu + 1)]
	N = []
	for i in range(nu + 1):
		N.append([])
		for j in range(nv + 1):
			du = P[min(nu, i + 1)][j] - P[max(0, i - 1)][j]
			dv = P[i][min(nv, j + 1)] - P[i][max(0, j - 1)]
			c = du.cross(dv)
			N[i].append(c.normalized() if c.length > 1e-10 else V(0, 1, 0))
	sides = []
	for s in (0.5, -0.5):
		g = []
		for i in range(nu + 1):
			g.append([])
			for j in range(nv + 1):
				k = min(1.0, min(j, nv - j) / nv / edge + 0.15) * min(1.0, (nu - i) / nu / 0.1 + 0.2)
				g[i].append(bm.verts.new(P[i][j] + N[i][j] * th * s * k))
		sides.append(g)
	a, b = sides
	for i in range(nu):
		for j in range(nv):
			bm.faces.new((a[i][j], a[i + 1][j], a[i + 1][j + 1], a[i][j + 1]))
			bm.faces.new((b[i][j], b[i][j + 1], b[i + 1][j + 1], b[i + 1][j]))
	rim = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
	for k in range(len(rim)):
		(i, j), (i2, j2) = rim[k], rim[(k + 1) % len(rim)]
		bm.faces.new((a[i][j], b[i][j], b[i2][j2], a[i2][j2]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	return bm


class P2:
	"""One rig part: name, pivot, solids, colour(co, n) -> rgb, triangle budget."""
	def __init__(self, name, pivot, solids, color, tris=400, voxel=None, smooth=5, gloss=False):
		self.name, self.pivot, self.solids, self.color, self.tris, self.voxel, self.smooth, self.gloss = name, Vector(pivot), solids, color, tris, voxel, smooth, gloss


def assemble(parts, root_name):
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
			for m in list(o.modifiers):
				bpy.ops.object.modifier_apply(modifier=m.name)
		tris = sum(len(f.vertices) - 2 for f in o.data.polygons)
		if tris > p.tris:
			d = o.modifiers.new("d", 'DECIMATE')
			d.ratio = p.tris / tris
			bpy.ops.object.modifier_apply(modifier="d")
		total += sum(len(f.vertices) - 2 for f in o.data.polygons)
		bpy.ops.object.shade_smooth()
		def paint(co, n, p=p):
			c = p.color(co, n)  # a fourth number: how much of the species' coat colour it takes
			return tuple(max(0.0, min(1.0, x)) for x in c[:3]) + ((c[3],) if len(c) > 3 else (0.0,))
		fb.colors(o, paint)
		o.data.transform(Matrix.Translation(-p.pivot))
		o.data.transform(G)
		o.location = G @ p.pivot
		o.parent = root
	print("[tidewell] %s: %d triangles" % (root_name, total))
	return root


# ----------------------------------------------------------------------------------- birds
def grain(co, amt=0.05, f=70.0):
	return 1.0 + amt * noise.noise(co * f)


def scale3(c, k):
	return (c[0] * k, c[1] * k, c[2] * k)


class Bird:
	"""b: the body's sections along z before tilting (z, y, half width, half height), its middle at 0;
	tilt raises the front; h: how high that middle stands."""
	def __init__(self, d, flying, still=None):
		self.d, self.flying = d, flying
		self.tilt = math.radians(2 if flying else d["tilt"])
		self.mid = V(0, 0.0 if flying else d["h"], 0)
		self.body = d["body"]

	def put(self, x, y, z):
		c, s = math.cos(self.tilt), math.sin(self.tilt)
		return self.mid + V(x, y * c - z * s, y * s + z * c)

	def back(self, co):
		r = co - self.mid
		c, s = math.cos(self.tilt), math.sin(self.tilt)
		return V(r.x, r.y * c + r.z * s, -r.y * s + r.z * c)

	def keys(self, ks):
		"""Sections given in the body's own frame, tilted with it."""
		return [((q := self.put(0, k[0], k[1])).y, q.z, k[2], k[3]) for k in ks]


def folded_wing(B, side, d):
	"""A closed wing lying on the body: a sleeve round its sections, which run on behind it to the wing's tip."""
	w = d["fold"]  # z of the shoulder, z of the tip, how far it wraps down (deg), tip y
	body = list(B.body)
	end = body[-1]
	tail_run = [k for k in body if k[0] < end[0] * 0.8] + [(w["tip"] * 0.8, w["ty"] * 0.8, 0.016 * w.get("k", 1), 0.02 * w.get("k", 1)), (w["tip"], w["ty"], 0.004, 0.004)]
	tail_run.sort()

	def at(u, v):
		z = lerp(w["z"], w["tip"], u)
		cy, hw, hh = by_z(tail_run, z)
		low = math.radians(lerp(w["low"], 18, step(0.45, 1.0, u)))
		low = lerp(math.radians(20), low, step(-0.02, 0.2, u))
		hi = math.radians(lerp(58, 84, step(0.0, 0.45, u)))
		a = lerp(hi, -low, v)
		puff = 1.0 + 0.09 * (1 - abs(2 * v - 1) ** 3) * step(-0.05, 0.12, u)
		return B.put(side * max(0.0015, hw * math.cos(a) * puff), cy + hh * math.sin(a) * puff, z)

	def col(co, n):
		r = B.back(co)
		u = (r.z - w["z"]) / (w["tip"] - w["z"])
		cy, hw, hh = by_z(tail_run, r.z)
		v = (r.y - cy) / max(hh, 0.004)
		return scale3(w["col"](u, v, r), grain(co, 0.06, 90))
	return P2("BODY%d" % (3 + side), B.mid, [sheet(at, 18, 7, 0.004)], col, 330)


def flying_wing(side, d, root, pose=None):
	"""Two segments (arm, hand) of one planform: lead(t), trail(t) in metres behind the shoulder line, t along the
	span; pose(t, back) places a point instead of the flat wing (the drying cormorant)."""
	w = d["wing"]
	half, wrist = w["half"], w["wrist"]

	def place(t, c):
		z = lerp(w["lead"](t), w["trail"](t), c)
		z = lerp(z, lerp(w["lead"](t), w["trail"](t), 0.7), step(0.9, 1.0, t) * 0.85)  # to a point
		camber = math.sin(min(1.0, c * 1.25) * math.pi * 0.8) * 0.035 * (w["trail"](t) - w["lead"](t)) * 2
		if pose:
			return pose(side, t, z, camber)
		return root + V(side * t * half, camber + 0.03 * half * math.sin(t * math.pi) * 0.6, z)

	def col(co, n):
		q = co - root if not pose else None
		if pose:
			t, z = pose.inv(co, side)
		else:
			t, z = abs(q.x) / half, q.z
		c = (z - w["lead"](t)) / max(1e-4, w["trail"](t) - w["lead"](t))
		up = (n.y > -0.05) if not pose else (n.z < 0.1)
		return scale3((w["top"] if up else w["under"])(t, c), grain(co, 0.05, 60))
	sfx = "L" if side < 0 else "R"
	wp = place(wrist, 0.25)
	a = sheet(lambda u, v: place(lerp(0.0, wrist + 0.03, u), v), w.get("na", 7), 5, 0.012 * half + 0.004)
	h = sheet(lambda u, v: place(lerp(wrist - 0.01, 1.0, u), v), w.get("nh", 16), 4, 0.007 * half + 0.003)
	if pose:
		return [P2("BODY%d" % (6 + side), root, [a, h], col, 900)]
	return [P2("WING_" + sfx, root, [a], col, 220), P2("WINGTIP_%s__WING_%s" % (sfx, sfx), wp, [h], col, 330)]


def web_foot(at, r, size, toes=3):
	"""Three toes with a web between them."""
	sol = []
	for k in range(toes):
		a = math.radians(-30 + 30 * k)
		sol.append(fb.capsule(at, at + V(math.sin(a) * size, -0.001, -math.cos(a) * size), r * 0.7, r * 0.4, segs=6))
	sol.append(fb.capsule(at, at + V(0, 0, size * 0.3), r * 0.6, r * 0.3, segs=6))
	bm = bmesh.new()
	for turn in (1, -1):  # seen from above and from below
		c = bm.verts.new(at + V(0, 0.001, 0))
		fan = [bm.verts.new(at + V(math.sin(math.radians(a)) * size * k, 0.0, -math.cos(math.radians(a)) * size * k)) for a, k in ((-30, 0.95), (-15, 0.8), (0, 0.95), (15, 0.8), (30, 0.95))][::turn]
		for a, b in zip(fan, fan[1:]):
			bm.faces.new((c, b, a))
	return sol + [bm]


def eye_pair(piv, at, r, col=(0.03, 0.025, 0.02), ring=None):
	sol = []
	for x in (-1, 1):
		sol.append(fb.ellipsoid(V(at[0] * x, at[1], at[2]), V(r * 0.7, r, r), segs=10, rings=7))

	def c(co, n):
		if ring and (((co.y - at[1]) ** 2 + (co.z - at[2]) ** 2) ** 0.5) > r * 0.62:
			return ring
		return col
	return P2("HEAD3__", piv, sol, c, 260, gloss=True)


def bird(d, flying, stance=None):
	B = Bird(d, flying)
	parts = [P2("BODY", B.mid, [loft(B.keys([(y, z, hw, hh) for z, y, hw, hh in B.body]), 16, 16)], lambda co, n: scale3(d["coat"](B.back(co), n), grain(co)), 640)]
	# Tail.
	tl = d["tail"]
	root = B.put(0, tl["y"], tl["z"])
	rows = []
	for sgn in ((-1, 1) if tl.get("fork") else (0,)):
		def at(u, v, sgn=sgn):
			w = lerp(tl["w0"], tl["w1"] * (1.25 if flying else 1.0), u)
			x = (v - 0.5) * 2 * w
			back = tl["l"] * u * (1.0 - 0.18 * (abs(v - 0.5) * 2) ** 2)
			if sgn:  # one half of a forked tail, its outer feather the longest
				x = sgn * lerp(0.0, w, v)
				back = u * lerp(tl["l"] * (1 - tl["fork"]), tl["l"], v ** 1.6)
			return B.put(x, tl["y"] - 0.02 * u * tl["l"] - abs(x) * 0.12 + (0.004 if not flying else 0), tl["z"] + back)
		rows.append(sheet(at, 6, 6 if not sgn else 3, 0.005))
	parts.append(P2("TAIL", root, rows, lambda co, n: tl["col"]((B.back(co).z - tl["z"]) / tl["l"], B.back(co).x, n), 170))
	# Neck and head: one skin from inside the breast to the face.
	hk = d["head_fly" if flying else "head"]
	ks = B.keys(hk["keys"]) if hk.get("tilt", True) else [(B.mid.y + k[0], B.mid.z + k[1], k[2], k[3]) for k in hk["keys"]]
	if hk.get("abs"):
		ks = hk["keys"]
	nb = V(0, ks[0][0], ks[0][1])
	face = V(0, ks[-2][0], ks[-2][1])
	n_r = d.get("neck_rings", 14)
	parts.append(P2("HEAD", nb, [loft(ks, n_r, 14)], lambda co, n: scale3((d.get("hood_fly") if flying and d.get("hood_fly") else d["hood"])(co - face, n, co), grain(co, 0.04, 90)), d.get("head_tris", 480)))
	bill, bc = d["bill"](face)
	parts.append(P2("HEAD2__", nb, bill, bc, d.get("bill_tris", 260), gloss=True))
	e = d["eye"]
	parts.append(eye_pair(nb, (e[0], face.y + e[1], face.z + e[2]), e[3], e[4] if len(e) > 4 else (0.03, 0.025, 0.02), e[5] if len(e) > 5 else None))
	# Wings.
	if flying:
		for s in (-1, 1):
			parts += flying_wing(s, d, B.put(s * d["shoulder"][0], d["shoulder"][1], d["shoulder"][2]))
	elif stance:
		for s in (-1, 1):
			parts += flying_wing(s, d, B.put(s * d["shoulder"][0], d["shoulder"][1], d["shoulder"][2]), stance)
	else:
		for s in (-1, 1):
			parts.append(folded_wing(B, s, d))
	# Legs: down when it stands, trailing in flight.
	lg = d["leg"]
	for s, nm in ((-1, "LEG_BL"), (1, "LEG_BR")):
		if flying:
			if not lg.get("trail"):
				continue
			a = B.put(s * lg["x"] * 0.7, lg["fy"], lg["fz"])
			b = a + V(0, -0.01, lg["trail"])
			sol = [fb.capsule(a, b, lg["r"], lg["r"] * 0.8, segs=7), fb.ellipsoid(b + V(0, 0, lg["foot"] * 0.5), V(lg["foot"] * 0.22, lg["r"], lg["foot"] * 0.6), segs=8, rings=6)]
			parts.append(P2("BODY%d" % (8 + s), B.mid, sol, lambda co, n: lg["col"], 90))
			continue
		foot = V(s * lg["x"], lg["r"] * 0.8, lg["z"])
		if lg.get("up") == s:  # tucked up: it sleeps on the other one
			continue
		if lg.get("one"):
			foot.x = 0.0
		hip = V(s * lg["x"] if not lg.get("one") else 0.0, B.mid.y + lg["y"], lg["z"] + lg.get("lean", 0.0))
		knee = hip.lerp(foot, 0.45) + V(0, 0, lg.get("bend", 0.0))
		sol = [fb.capsule(hip, knee, lg["r"] * 1.15, lg["r"], segs=8), fb.capsule(knee, foot, lg["r"], lg["r"] * 0.9, segs=8), fb.ellipsoid(knee, V(1, 1, 1) * lg["r"] * lg.get("knee", 1.3), segs=8, rings=6)]
		sol += web_foot(foot, lg["r"], lg["foot"])
		if lg.get("thigh"):
			sol.append(fb.capsule(hip + V(0, 0.01, 0), hip.lerp(knee, lg["thigh"][0]), lg["thigh"][1], lg["r"] * 1.2, segs=10))
		parts.append(P2(nm, hip, sol, lambda co, n, h=hip, k=knee: lg["thigh"][2] if lg.get("thigh") and co.y > lerp(h.y, k.y, lg["thigh"][0] + 0.05) else (lg["knee_col"] if lg.get("knee_col") and abs(co.y - k.y) < lg["r"] * 2.2 else lg["col"]), 260 if lg.get("one") else 170))
	return parts


def fingers(t, n, deep, t0):
	"""The gaps between the outermost flight feathers."""
	if t < t0:
		return 0.0
	f = (t - t0) / (1 - t0) * n
	return deep * (abs((f % 1.0) - 0.5) * 2) ** 1.5 * step(t0, t0 + 0.2, t)


def scallop(t, n, deep):
	return deep * abs(math.sin(t * math.pi * n))


BLACK, DARK, WHITE = (0.13, 0.13, 0.14), (0.22, 0.21, 0.21), (0.93, 0.93, 0.92)


def straight_bill(length, r, col, tip=None, drop=0.12, hook=False, deep=1.0):
	def f(face):
		a = face + V(0, -r * 0.25, -r * 0.4)
		b = a + V(0, -length * drop, -length)
		ks = [(lerp(a.y, b.y, t) + (r * 0.3 * math.sin(t * math.pi)), lerp(a.z, b.z, t), r * w, r * h * deep) for t, w, h in ((-0.25, 0.8, 0.9), (0, 0.85, 0.95), (0.3, 0.6, 0.75), (0.65, 0.42, 0.6), (0.9, 0.3, 0.42), (1.0, 0.05, 0.1))]
		sol = [loft(ks, 9, 8)]
		if hook:
			sol.append(fb.capsule(b + V(0, r * 0.1, length * 0.09), b + V(0, -r * 0.75, 0.002), r * 0.34, r * 0.12, segs=6))
		return sol, lambda co, n: tip if tip and co.z < lerp(a.z, b.z, 0.72) else col
	return f


# --- The birds of the islands ---------------------------------------------------------------------
GREY, PALE = (0.72, 0.75, 0.79), (0.9, 0.91, 0.92)
TERN_RED = (0.78, 0.3, 0.2)


def tern_wing():
	return {"half": 0.44, "wrist": 0.4, "lead": lambda t: -0.035 * math.sin(min(t / 0.4, 1) * math.pi / 2) + 0.155 * step(0.4, 1.02, t) ** 1.2,
		"trail": lambda t: lerp(0.085, 0.066, t / 0.4) + scallop(t, 9, 0.004) if t < 0.4 else lerp(0.066, 0.158, ((t - 0.4) / 0.6) ** 1.25) + scallop(t, 9, 0.004),
		"top": lambda t, c: mix(GREY, (0.5, 0.52, 0.56), step(0.6, 1.0, t) * step(0.2, 0.8, c)),
		"under": lambda t, c: mix(WHITE, (0.42, 0.43, 0.46), step(0.65, 0.95, t) * step(0.75, 1.0, c))}


TERN = {"tilt": 7, "h": 0.068, "body": [(-0.115, 0.012, 0.004, 0.004), (-0.1, 0.01, 0.024, 0.026), (-0.05, 0.002, 0.038, 0.04), (0.0, 0.0, 0.041, 0.042), (0.055, 0.004, 0.033, 0.033), (0.1, 0.01, 0.018, 0.019), (0.135, 0.014, 0.004, 0.005)],
	"coat": lambda r, n: GREY if n.y > 0.45 and r.z > -0.07 else mix(WHITE, (0.86, 0.87, 0.89), step(0, -0.8, n.y)),
	"tail": {"z": 0.095, "y": 0.013, "l": 0.15, "w0": 0.014, "w1": 0.034, "fork": 0.55, "col": lambda u, x, n: WHITE if abs(x) < 0.022 else (0.66, 0.69, 0.74)},
	"head": {"keys": [(-0.002, -0.07, 0.026, 0.028), (0.022, -0.1, 0.025, 0.027), (0.044, -0.122, 0.0235, 0.024), (0.05, -0.142, 0.022, 0.0215), (0.044, -0.16, 0.0125, 0.013), (0.041, -0.168, 0.005, 0.005)]},
	"head_fly": {"keys": [(0.004, -0.07, 0.027, 0.027), (0.01, -0.1, 0.0255, 0.026), (0.014, -0.125, 0.0235, 0.0235), (0.012, -0.146, 0.021, 0.02), (0.006, -0.163, 0.0125, 0.0125), (0.003, -0.171, 0.005, 0.005)]},
	"hood": lambda f, n, co: BLACK if f.y > 0.0045 - 0.12 * f.z * (1 if f.z < 0 else 0.35) and f.z < 0.052 else WHITE,
	"bill": straight_bill(0.043, 0.0085, TERN_RED, (0.16, 0.12, 0.12), 0.1), "eye": (0.0155, 0.008, 0.0085, 0.0042),
	"fold": {"z": -0.085, "tip": 0.24, "low": 34, "ty": 0.026, "k": 0.8, "col": lambda u, v, r: mix(mix(GREY, scale3(GREY, 0.93), step(0.3, 0.32, (u * 9) % 1.0) * step(0.25, 0.5, u)), (0.4, 0.42, 0.46), step(0.72, 0.9, u))},
	"wing": tern_wing(), "shoulder": (0.03, 0.018, -0.055), "leg": {"x": 0.014, "y": -0.03, "z": 0.0, "r": 0.0038, "foot": 0.022, "col": TERN_RED}}

HOOD = (0.3, 0.22, 0.18)
GULL_RED = (0.6, 0.22, 0.18)
HGULL = {"tilt": 6, "h": 0.115, "body": [(-0.135, 0.016, 0.005, 0.005), (-0.118, 0.012, 0.034, 0.036), (-0.065, 0.002, 0.053, 0.056), (0.0, 0.0, 0.057, 0.058), (0.065, 0.006, 0.046, 0.045), (0.115, 0.014, 0.026, 0.026), (0.155, 0.02, 0.005, 0.006)],
	"coat": TERN["coat"],
	"tail": {"z": 0.12, "y": 0.018, "l": 0.095, "w0": 0.024, "w1": 0.046, "col": lambda u, x, n: WHITE},
	"head": {"keys": [(0.0, -0.075, 0.036, 0.04), (0.035, -0.108, 0.032, 0.036), (0.072, -0.13, 0.031, 0.031), (0.088, -0.152, 0.0305, 0.029), (0.078, -0.177, 0.0175, 0.018), (0.073, -0.186, 0.007, 0.007)]},
	"head_fly": {"keys": [(0.006, -0.08, 0.037, 0.038), (0.014, -0.115, 0.033, 0.034), (0.022, -0.145, 0.031, 0.031), (0.022, -0.17, 0.029, 0.027), (0.012, -0.193, 0.0175, 0.0175), (0.007, -0.203, 0.007, 0.007)]},
	"hood": lambda f, n, co: HOOD if f.z < 0.036 - 0.35 * f.y and f.length < 0.062 else WHITE,
	"bill": straight_bill(0.04, 0.0105, GULL_RED, (0.4, 0.13, 0.12), 0.12, True), "eye": (0.021, 0.01, 0.011, 0.0052, (0.03, 0.025, 0.02), (0.82, 0.8, 0.76)),
	"fold": {"z": -0.1, "tip": 0.245, "low": 40, "ty": 0.03, "col": lambda u, v, r: mix(mix(GREY, scale3(GREY, 0.93), step(0.3, 0.32, (u * 9) % 1.0) * step(0.25, 0.5, u)), BLACK if (u * 22) % 1.0 > 0.16 or u > 0.96 else WHITE, step(0.7, 0.74, u))},
	"wing": {"half": 0.52, "wrist": 0.42, "lead": lambda t: -0.035 * math.sin(min(t / 0.42, 1) * math.pi / 2) + 0.13 * step(0.42, 1.03, t) ** 1.25,
		"trail": lambda t: (lerp(0.115, 0.105, t / 0.42) if t < 0.42 else lerp(0.105, 0.137, ((t - 0.42) / 0.58) ** 1.2)) + scallop(t, 10, 0.005),
		"top": lambda t, c: BLACK if t > 0.93 or (t > 0.55 and c > 0.86) else (WHITE if t > 0.5 and c < 0.45 else GREY),
		"under": lambda t, c: DARK if t > 0.9 or (t > 0.55 and c > 0.4 and c < 0.99) else mix(PALE, (0.78, 0.8, 0.83), c)},
	"shoulder": (0.042, 0.024, -0.062), "leg": {"x": 0.022, "y": -0.045, "z": 0.004, "r": 0.0048, "foot": 0.036, "col": GULL_RED, "trail": 0.06, "fy": -0.03, "fz": 0.09}}

OY_RED = (0.86, 0.38, 0.2)
OYSTER = {"tilt": 4, "h": 0.15, "body": [(-0.13, 0.016, 0.005, 0.005), (-0.112, 0.012, 0.035, 0.038), (-0.06, 0.001, 0.055, 0.06), (0.0, -0.002, 0.059, 0.062), (0.06, 0.004, 0.047, 0.047), (0.105, 0.012, 0.027, 0.028), (0.145, 0.018, 0.005, 0.006)],
	"coat": lambda r, n: BLACK if r.z < -0.065 + r.y * 0.35 or (n.y > 0.4 and r.z < 0.06) else WHITE,
	"tail": {"z": 0.11, "y": 0.016, "l": 0.085, "w0": 0.024, "w1": 0.04, "col": lambda u, x, n: WHITE if u < 0.35 else BLACK},
	"head": {"keys": [(0.0, -0.07, 0.037, 0.042), (0.034, -0.1, 0.031, 0.035), (0.068, -0.12, 0.0275, 0.028), (0.083, -0.142, 0.0275, 0.026), (0.075, -0.164, 0.016, 0.0165), (0.071, -0.172, 0.007, 0.007)]},
	"head_fly": {"keys": [(0.004, -0.075, 0.037, 0.04), (0.01, -0.11, 0.031, 0.033), (0.016, -0.138, 0.028, 0.028), (0.014, -0.162, 0.0265, 0.025), (0.006, -0.184, 0.016, 0.016), (0.001, -0.192, 0.007, 0.007)]},
	"hood": lambda f, n, co: BLACK, "bill": straight_bill(0.085, 0.0098, OY_RED, (0.82, 0.48, 0.25), 0.1, False, 1.15), "eye": (0.019, 0.009, 0.011, 0.0056, (0.5, 0.12, 0.08), OY_RED),
	"fold": {"z": -0.09, "tip": 0.185, "low": 36, "ty": 0.024, "col": lambda u, v, r: WHITE if v < -0.32 and 0.3 < u < 0.62 else mix(BLACK, (0.2, 0.19, 0.19), step(0.35, 0.6, (u * 9) % 1.0) * step(0.2, 0.5, u))},
	"wing": {"half": 0.42, "wrist": 0.42, "lead": lambda t: -0.03 * math.sin(min(t / 0.42, 1) * math.pi / 2) + 0.11 * step(0.42, 1.03, t) ** 1.25,
		"trail": lambda t: (lerp(0.105, 0.1, t / 0.42) if t < 0.42 else lerp(0.1, 0.117, ((t - 0.42) / 0.58) ** 1.2)) + scallop(t, 9, 0.005),
		"top": lambda t, c: WHITE if (t < 0.5 and c > 0.58) or (0.5 <= t < 0.8 and abs(c - 0.55) < 0.15) else BLACK,
		"under": lambda t, c: mix(WHITE, (0.36, 0.36, 0.38), step(0.6, 0.9, t) * step(0.6, 0.95, c))},
	"shoulder": (0.044, 0.024, -0.056), "leg": {"x": 0.022, "y": -0.045, "z": 0.006, "r": 0.0056, "foot": 0.034, "col": (0.8, 0.56, 0.5), "knee": 1.35}}

COR, COR2 = (0.2, 0.2, 0.2), (0.29, 0.26, 0.22)
CORMORANT = {"tilt": 40, "h": 0.215, "body": [(-0.2, 0.0, 0.006, 0.006), (-0.17, 0.0, 0.045, 0.045), (-0.095, -0.004, 0.077, 0.078), (0.0, -0.006, 0.086, 0.086), (0.1, 0.004, 0.071, 0.068), (0.18, 0.014, 0.038, 0.036), (0.23, 0.02, 0.008, 0.008)],
	"coat": lambda r, n: mix(COR, (0.26, 0.25, 0.24), step(0.1, -0.9, n.y)),
	"tail": {"z": 0.18, "y": 0.016, "l": 0.17, "w0": 0.03, "w1": 0.05, "col": lambda u, x, n: scale3(COR, 0.9 + 0.2 * abs(math.sin(x * 260)))},
	"head": {"tilt": False, "keys": [(0.09, -0.09, 0.05, 0.055), (0.165, -0.142, 0.032, 0.038), (0.24, -0.147, 0.0235, 0.026), (0.31, -0.13, 0.022, 0.024), (0.362, -0.142, 0.0275, 0.029), (0.372, -0.172, 0.0265, 0.026), (0.363, -0.205, 0.017, 0.018), (0.36, -0.215, 0.009, 0.01)]},
	"head_fly": {"keys": [(0.0, -0.13, 0.05, 0.052), (0.004, -0.19, 0.032, 0.036), (0.004, -0.26, 0.024, 0.026), (0.012, -0.33, 0.023, 0.025), (0.02, -0.38, 0.027, 0.028), (0.02, -0.41, 0.026, 0.025), (0.012, -0.443, 0.017, 0.018), (0.01, -0.453, 0.009, 0.01)]},
	"neck_rings": 20, "head_tris": 640,
	"hood": lambda f, n, co: (0.74, 0.6, 0.32) if f.z < 0.012 and f.y < -0.006 else ((0.86, 0.85, 0.81) if f.z < 0.034 and -0.034 < f.y < -0.012 else COR),
	"bill": straight_bill(0.078, 0.0135, (0.42, 0.39, 0.34), (0.3, 0.27, 0.24), 0.06, True), "eye": (0.0195, 0.01, 0.012, 0.0058, (0.12, 0.4, 0.36)),
	"fold": {"z": -0.15, "tip": 0.29, "low": 42, "ty": 0.02, "k": 1.4, "col": lambda u, v, r: scale3(COR2, 1.0 - 0.38 * step(0.75, 0.95, (u * 8 + v * 0.5) % 1.0) * step(0.08, 0.2, u) - 0.3 * step(0.68, 0.8, u))},
	"wing": {"half": 0.64, "wrist": 0.45, "lead": lambda t: -0.05 * math.sin(min(t / 0.45, 1) * math.pi / 2) + 0.12 * step(0.45, 1.03, t) ** 1.3,
		"trail": lambda t: (lerp(0.185, 0.175, t / 0.45) if t < 0.45 else lerp(0.175, 0.16, ((t - 0.45) / 0.55) ** 1.2)) + scallop(t, 9, 0.007) - fingers(t, 5, 0.03, 0.7),
		"top": lambda t, c: scale3(COR2, 1.0 - 0.3 * step(0.45, 0.55, c) - 0.16 * step(0.7, 0.95, (t * 19) % 1.0) * step(0.4, 0.6, c)),
		"under": lambda t, c: scale3(COR2, 0.88 - 0.16 * step(0.7, 0.95, (t * 19) % 1.0) * step(0.35, 0.6, c)), "nh": 22, "na": 9},
	"shoulder": (0.062, 0.034, -0.105), "leg": {"x": 0.04, "y": -0.1, "z": 0.03, "r": 0.0105, "foot": 0.075, "col": (0.19, 0.19, 0.19), "trail": 0.05, "fy": -0.02, "fz": 0.17}}


class Drying:
	"""The cormorant's wings held out to dry: out and up to the wrist, then out and down, the feathers hanging."""
	def __init__(self, d):
		self.w = d["wing"]
		B = Bird(d, False)
		self.root = B.put(d["shoulder"][0], d["shoulder"][1], d["shoulder"][2])
		self.half = self.w["half"] * 0.86

	def line(self, t):
		wr = self.w["wrist"]
		k = min(t, wr) / wr
		m = max(0.0, t - wr) / (1 - wr)
		return (self.half * (0.44 * k + 0.44 * m), self.half * (0.2 * k - 0.22 * m * m), 0.05 * k + 0.05 * m)

	def __call__(self, side, t, z, camber):
		x, y, b = self.line(t)
		lean = 0.32 * t
		return V(side * (self.root.x + x + z * lean), self.root.y + y - z * 0.93, self.root.z + b + z * 0.3 + camber * 0.6)

	def inv(self, co, side):
		t = max(0.0, min(1.0, (abs(co.x) - self.root.x) / (0.88 * self.half)))
		for _ in range(5):
			x, y, b = self.line(t)
			z = (self.root.y + y - co.y) / 0.93
			t = max(0.0, min(1.0, t + (abs(co.x) - self.root.x - x - z * 0.32 * t) / (0.88 * self.half + z * 0.32)))
		return t, z


PBODY, PWING = (0.5, 0.47, 0.43), (0.56, 0.54, 0.5)


def pelican_bill(face):
	L = 0.31
	a = face + V(0, 0.002, -0.004)
	b = a + V(0, -0.115, -L)
	top = loft([(lerp(a.y, b.y, t), lerp(a.z, b.z, t), w, h) for t, w, h in ((-0.12, 0.022, 0.016), (0, 0.022, 0.014), (0.3, 0.017, 0.009), (0.65, 0.016, 0.0075), (0.93, 0.013, 0.007), (1.0, 0.003, 0.004))], 10, 8)
	hook = fb.capsule(b + V(0, 0, 0.014), b + V(0, -0.02, 0.0), 0.007, 0.003, segs=6)
	sag = lambda t: 0.03 * max(0.0, math.sin(max(0.0, min(1.0, t * 1.12)) * math.pi)) ** 0.8
	pouch = loft([(lerp(a.y, b.y, t) - 0.012 - sag(t) * 0.75, lerp(a.z, b.z, t) - 0.0, w, 0.007 + sag(t) * 0.8) for t, w in ((-0.1, 0.016), (0.08, 0.021), (0.3, 0.021), (0.6, 0.016), (0.85, 0.011), (0.96, 0.004))], 10, 10)

	def col(co, n):
		t = (a.z - co.z) / L
		y = lerp(a.y, b.y, t)
		if co.y < y - 0.011:
			return mix((0.36, 0.33, 0.29), (0.45, 0.4, 0.33), step(0.0, 0.7, t))
		return mix((0.66, 0.62, 0.55), (0.74, 0.58, 0.42), step(0.5, 0.95, t))
	return [top, hook, pouch], col


PELICAN = {"tilt": 24, "h": 0.31, "body": [(-0.27, 0.01, 0.008, 0.008), (-0.235, 0.01, 0.065, 0.065), (-0.13, 0.0, 0.118, 0.12), (0.0, -0.004, 0.135, 0.132), (0.13, 0.008, 0.112, 0.104), (0.23, 0.026, 0.06, 0.056), (0.3, 0.038, 0.01, 0.01)],
	"coat": lambda r, n: mix(PBODY, (0.36, 0.33, 0.3), step(0.1, -0.8, n.y)),
	"tail": {"z": 0.24, "y": 0.034, "l": 0.12, "w0": 0.05, "w1": 0.09, "col": lambda u, x, n: scale3(PWING, 0.86)},
	"head": {"tilt": False, "keys": [(0.06, -0.165, 0.07, 0.085), (0.155, -0.255, 0.045, 0.055), (0.25, -0.27, 0.034, 0.038), (0.34, -0.235, 0.029, 0.033), (0.425, -0.215, 0.031, 0.034), (0.465, -0.245, 0.038, 0.037), (0.462, -0.292, 0.033, 0.03), (0.45, -0.325, 0.022, 0.021), (0.448, -0.332, 0.012, 0.012)]},
	"head_fly": {"keys": [(0.015, -0.14, 0.1, 0.1), (0.022, -0.2, 0.088, 0.09), (0.038, -0.25, 0.066, 0.074), (0.062, -0.29, 0.047, 0.055), (0.082, -0.325, 0.04, 0.043), (0.088, -0.362, 0.037, 0.036), (0.082, -0.4, 0.031, 0.029), (0.072, -0.432, 0.021, 0.02), (0.07, -0.44, 0.012, 0.012)]},
	"neck_rings": 22, "head_tris": 700, "bill_tris": 420,
	"hood": lambda f, n, co: (0.86, 0.8, 0.64) if f.y > 0.012 and f.z > -0.04 else ((0.88, 0.87, 0.83) if f.length < 0.095 or n.z < -0.35 else (0.4, 0.28, 0.21)),
	"hood_fly": lambda f, n, co: mix(mix((0.88, 0.86, 0.79), (0.86, 0.8, 0.64), step(0.0, 0.5, n.y)), mix((0.62, 0.55, 0.49), (0.4, 0.28, 0.21), step(-0.6, 0.0, n.y)), step(0.07, 0.115, f.z)),
	"bill": pelican_bill, "eye": (0.026, 0.014, 0.024, 0.0075, (0.6, 0.6, 0.5), (0.4, 0.33, 0.3)),
	"fold": {"z": -0.2, "tip": 0.33, "low": 44, "ty": 0.03, "k": 2.4, "col": lambda u, v, r: mix(scale3(PWING, 1.0 - 0.2 * step(0.7, 0.95, (u * 9 + v * 0.4) % 1.0) * step(0.1, 0.25, u)), (0.27, 0.25, 0.24), step(0.7, 0.8, u))},
	"wing": {"half": 1.05, "wrist": 0.46, "lead": lambda t: -0.075 * math.sin(min(t / 0.46, 1) * math.pi / 2) + 0.15 * step(0.46, 1.03, t) ** 1.3,
		"trail": lambda t: (lerp(0.225, 0.205, t / 0.46) if t < 0.46 else lerp(0.205, 0.2, ((t - 0.46) / 0.54) ** 1.2)) + scallop(t, 13, 0.008) - fingers(t, 6, 0.05, 0.72),
		"top": lambda t, c: mix(scale3(PWING, 1.05 - 0.12 * step(0.7, 0.95, (t * 24) % 1.0)), (0.27, 0.25, 0.24), step(0.5, 0.62, c + 0.5 * step(0.5, 0.8, t))),
		"under": lambda t, c: mix((0.6, 0.57, 0.52), (0.36, 0.34, 0.32), step(0.45, 0.6, c + 0.3 * step(0.6, 0.9, t))), "nh": 26, "na": 10},
	"shoulder": (0.095, 0.045, -0.13), "leg": {"x": 0.055, "y": -0.115, "z": 0.0, "r": 0.013, "foot": 0.105, "col": (0.3, 0.29, 0.28), "trail": 0.06, "fy": -0.03, "fz": 0.22}}

PINK, PINK2, ROSE = (0.93, 0.79, 0.76), (0.9, 0.7, 0.67), (0.82, 0.42, 0.42)


def flamingo_bill(face):
	a = face + V(0, -0.004, -0.004)
	ks = [(a.y + y, a.z + z, w, h) for y, z, w, h in ((0.0, 0.012, 0.018, 0.02), (-0.008, -0.014, 0.0165, 0.0195), (-0.026, -0.038, 0.0155, 0.02), (-0.056, -0.052, 0.014, 0.0175), (-0.084, -0.052, 0.0095, 0.012), (-0.099, -0.048, 0.003, 0.004))]
	return [loft(ks, 12, 10)], lambda co, n: (0.16, 0.14, 0.14) if co.y < a.y - 0.058 else (0.88, 0.7, 0.66)


FLAMINGO = {"tilt": 14, "h": 0.8, "body": [(-0.21, 0.02, 0.008, 0.008), (-0.18, 0.016, 0.055, 0.06), (-0.1, 0.002, 0.094, 0.1), (0.0, -0.004, 0.105, 0.108), (0.1, 0.006, 0.084, 0.083), (0.17, 0.018, 0.045, 0.045), (0.22, 0.024, 0.009, 0.01)],
	"coat": lambda r, n: mix(PINK, PINK2, step(0.0, -0.8, n.y)),
	"tail": {"z": 0.17, "y": 0.02, "l": 0.09, "w0": 0.03, "w1": 0.05, "col": lambda u, x, n: PINK},
	"head": {"tilt": False, "keys": [(0.075, -0.13, 0.05, 0.055), (0.1, -0.215, 0.029, 0.034), (0.165, -0.275, 0.0215, 0.024), (0.27, -0.275, 0.019, 0.0205), (0.37, -0.22, 0.018, 0.019), (0.47, -0.185, 0.0175, 0.0185), (0.565, -0.2, 0.019, 0.02), (0.61, -0.245, 0.028, 0.0275), (0.594, -0.288, 0.0235, 0.023), (0.582, -0.302, 0.017, 0.018)]},
	"head_fly": {"keys": [(0.02, -0.14, 0.05, 0.055), (0.03, -0.24, 0.028, 0.032), (0.02, -0.36, 0.0205, 0.022), (0.01, -0.48, 0.019, 0.02), (0.012, -0.6, 0.0185, 0.0195), (0.02, -0.67, 0.021, 0.022), (0.022, -0.715, 0.028, 0.0265), (0.006, -0.757, 0.0225, 0.022), (-0.004, -0.77, 0.016, 0.017)]},
	"neck_rings": 30, "head_tris": 860, "bill_tris": 240,
	"hood": lambda f, n, co: mix(PINK, PINK2, 0.4 + 0.6 * math.sin(co.y * 9)), "bill": flamingo_bill, "eye": (0.0205, 0.009, 0.018, 0.0052, (0.8, 0.72, 0.45)),
	"fold": {"z": -0.16, "tip": 0.25, "low": 46, "ty": 0.02, "k": 1.8, "col": lambda u, v, r: mix(mix(PINK, ROSE, 0.8 * step(0.55, 0.95, v) * step(0.1, 0.3, u) * step(0.85, 0.6, u)), (0.24, 0.2, 0.21), step(0.86, 0.93, u))},
	"wing": {"half": 0.74, "wrist": 0.45, "lead": lambda t: -0.05 * math.sin(min(t / 0.45, 1) * math.pi / 2) + 0.115 * step(0.45, 1.03, t) ** 1.3,
		"trail": lambda t: (lerp(0.19, 0.18, t / 0.45) if t < 0.45 else lerp(0.18, 0.16, ((t - 0.45) / 0.55) ** 1.2)) + scallop(t, 11, 0.007) - fingers(t, 5, 0.03, 0.75),
		"top": lambda t, c: (0.17, 0.15, 0.16) if c > 0.52 or t > 0.78 else mix(PINK, ROSE, step(0.05, 0.45, c)),
		"under": lambda t, c: (0.19, 0.17, 0.18) if c > 0.55 or t > 0.8 else mix(ROSE, PINK2, step(0.0, 0.5, c)), "nh": 22, "na": 9},
	"shoulder": (0.075, 0.04, -0.1), "leg": {"x": 0.032, "y": -0.075, "z": 0.012, "r": 0.0085, "foot": 0.075, "col": (0.86, 0.66, 0.63), "knee": 1.75, "knee_col": (0.78, 0.45, 0.45), "thigh": (0.18, 0.026, PINK), "trail": 0.62, "fy": -0.02, "fz": 0.16}}


def rested(d):
	"""The flamingo asleep: on one leg, the neck laid back over the body, the bill in the feathers."""
	r = dict(d)
	r["tilt"] = 4
	r["head"] = {"tilt": False, "keys": [(0.05, -0.14, 0.05, 0.055), (0.09, -0.23, 0.029, 0.034), (0.165, -0.262, 0.0215, 0.024), (0.235, -0.215, 0.019, 0.0205), (0.24, -0.13, 0.018, 0.019), (0.19, -0.06, 0.018, 0.019), (0.148, -0.01, 0.024, 0.024), (0.126, 0.03, 0.026, 0.024), (0.112, 0.058, 0.02, 0.019), (0.108, 0.066, 0.014, 0.014)]}
	r["bill"] = lambda face: ([fb.capsule(face + V(0, -0.002, 0), face + V(0.0, -0.02, 0.05), 0.014, 0.008, segs=8)], lambda co, n: (0.8, 0.62, 0.58))
	r["eye"] = (0.0195, 0.007, -0.02, 0.003, (0.5, 0.35, 0.33))
	r["hood"] = lambda f, n, co: mix(PINK, PINK2, 0.5)
	r["leg"] = dict(d["leg"], up=1, one=True)
	return r


def feeding(d):
	"""The flamingo with its neck down, the bill turned over in the shallows."""
	r = dict(d)
	r["tilt"] = -4
	r["head"] = {"tilt": False, "keys": [(0.04, -0.13, 0.05, 0.055), (0.035, -0.225, 0.029, 0.034), (-0.03, -0.3, 0.0215, 0.024), (-0.15, -0.335, 0.019, 0.0205), (-0.29, -0.325, 0.018, 0.019), (-0.43, -0.3, 0.0175, 0.0185), (-0.55, -0.3, 0.019, 0.02), (-0.625, -0.315, 0.027, 0.0265), (-0.668, -0.3, 0.0235, 0.023), (-0.684, -0.29, 0.017, 0.018)]}
	r["eye"] = (0.0205, 0.03, -0.008, 0.0052, (0.8, 0.72, 0.45))

	def bill(face):
		a = face
		ks = [(a.y + y, a.z + z, w, h) for y, z, w, h in ((0.01, -0.006, 0.018, 0.02), (-0.018, 0.012, 0.0165, 0.0195), (-0.043, 0.036, 0.0155, 0.02), (-0.06, 0.068, 0.014, 0.0175), (-0.062, 0.094, 0.0095, 0.012), (-0.056, 0.108, 0.003, 0.004))]
		return [loft(ks, 12, 10)], lambda co, n: (0.16, 0.14, 0.14) if co.z > a.z + 0.066 else (0.88, 0.7, 0.66)
	r["bill"] = bill
	return r


SPECIES = {}


def stand_and_fly(d):
	return lambda: (assemble(bird(d, False), "stand"), assemble(bird(d, True), "fly"))


SPECIES["tern"] = stand_and_fly(TERN)
SPECIES["hooded_gull"] = stand_and_fly(HGULL)
SPECIES["oystercatcher"] = stand_and_fly(OYSTER)
SPECIES["cormorant"] = stand_and_fly(CORMORANT)
SPECIES["cormorant_dry"] = lambda: assemble(bird(CORMORANT, False, Drying(CORMORANT)), "stand")
SPECIES["pelican"] = stand_and_fly(PELICAN)
SPECIES["flamingo"] = stand_and_fly(FLAMINGO)
SPECIES["flamingo_rest"] = lambda: assemble(bird(rested(FLAMINGO), False), "stand")
SPECIES["flamingo_feed"] = lambda: assemble(bird(feeding(FLAMINGO), False), "stand")

_sea = os.path.join(HERE, "build_tidewell_sea.py")
if os.path.exists(_sea):
	exec(compile(open(_sea).read(), _sea, "exec"), globals())


# ----------------------------------------------------------------------------------- main
def look_like_the_game():
	"""The game's shader, roughly: colours are sRGB, their saturation taken down (fauna.gdshader)."""
	pv = bpy.data.materials.get("Prev")
	if pv:
		return pv
	pv = fb.material("Prev", (1, 1, 1, 1), 0.75)
	nt = pv.node_tree
	vc = nt.nodes.new("ShaderNodeVertexColor")
	vc.layer_name = "Col"
	gm = nt.nodes.new("ShaderNodeGamma")
	gm.inputs[1].default_value = 2.2
	hs = nt.nodes.new("ShaderNodeHueSaturation")
	hs.inputs["Saturation"].default_value = 0.7
	nt.links.new(vc.outputs["Color"], gm.inputs[0])
	nt.links.new(gm.outputs[0], hs.inputs["Color"])
	nt.links.new(hs.outputs[0], nt.nodes["Principled BSDF"].inputs["Base Color"])
	return pv


VIEW = {"q": (1.0, 1.25, 0.6), "side": (1.75, 0.0, 0.12), "front": (0.12, 1.75, 0.15), "top": (0.15, -0.5, 1.7), "play": (0.9, -1.2, 0.95), "low": (1.1, 1.0, -0.55)}


def shoot(sid):
	pv = look_like_the_game()
	saved = {}
	for o in bpy.data.objects:
		if o.type == 'MESH':
			saved[o.name] = o.data.materials[0]
			o.data.materials[0] = pv
	for pose in ("stand", "fly"):
		if not bpy.data.objects.get(pose):
			continue
		pts = []
		for o in bpy.data.objects:
			if o.type == 'MESH':
				o.hide_render = o.parent is None or o.parent.name != pose
				if not o.hide_render:
					pts += [o.matrix_world @ v.co for v in o.data.vertices]
		bpy.context.view_layer.update()
		lo = Vector([min(p[i] for p in pts) for i in range(3)])
		hi = Vector([max(p[i] for p in pts) for i in range(3)])
		c, k = (lo + hi) / 2, max((hi - lo).length * 1.2, 0.1)
		for v in opt.get("views", "q,side").split(","):
			fb.preview(os.path.join(opt["preview"], "%s_%s_%s.png" % (sid, pose, v)), c + Vector(VIEW[v]) * k, c, (420, 330), 10)
	for o in bpy.data.objects:
		if o.type == 'MESH' and o.name in saved:
			o.data.materials[0] = saved[o.name]
			o.hide_render = False
	for o in ("PrevCam", "PrevSun"):
		bpy.data.objects.remove(bpy.data.objects[o])


for sid in [x for x in opt.get("only", ",".join(SPECIES)).split(",") if x]:
	fb.reset()
	SPECIES[sid]()
	bpy.context.view_layer.update()
	if opt.get("preview"):
		shoot(sid)
	out = os.path.join(HERE, "%s_parts.glb" % sid)
	bpy.ops.object.select_all(action='SELECT')
	bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_colors=True, export_yup=True, export_apply=False, export_animations=False)
	print("[tidewell] exported", out)
