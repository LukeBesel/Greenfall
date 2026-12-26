"""Anvil's own small animals: kestrel, jackdaw, works bat, lantern moth and brown hare. Same method as
build_small.py (its helpers are used as they are): parts named after the rig, each with its origin
at its pivot, written to art/models/fauna/<id>_parts.glb and assembled by FaunaModels.sculpted().

Run: blender -b --python art/models/fauna/build_anvil.py -- [--only=kestrel,...] [--preview=DIR]
then: godot --headless --path . -s tools/bake_fauna.gd -- anvil
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(HERE)
_src = open(os.path.join(HERE, "build_small.py")).read().split("# ----------------------------------------------------------------------------------- main")[0]
_src = _src.replace('"WINGTIP_L": 320, "WINGTIP_R": 320', '"WINGTIP_L": 460, "WINGTIP_R": 460').replace('"WING_L": 260, "WING_R": 260', '"WING_L": 460, "WING_R": 460')
_src = _src.replace('"BODY": 1100', '"BODY": 760').replace('"HEAD": 900', '"HEAD": 560').replace('"HIND": 300', '"HIND": 260')
exec(compile(_src, os.path.join(HERE, "build_small.py"), "exec"))

KESTREL = {"len": 0.115, "wide": 0.042, "deep": 0.043, "up": 50, "legh": 0.03, "tail": 0.165, "tail_w": 0.019, "head": 0.026, "neck": 0.0, "bill": 0.013,
	"half": 0.375, "wrist": 0.42, "eye_r": 0.0062, "fold": 0.125}
JACKDAW = {"len": 0.125, "wide": 0.048, "deep": 0.052, "up": 30, "legh": 0.045, "tail": 0.115, "tail_w": 0.024, "head": 0.029, "neck": 0.008, "bill": 0.03,
	"half": 0.35, "wrist": 0.44, "eye_r": 0.0052, "fold": 0.13}


def blade(pts, x, th, lift=0.0, cuts=1):
	"""A thin leaf in the wing's plane from (x, z) outline points; lift bends it up toward the tip."""
	from mathutils.geometry import tessellate_polygon
	flat = bmesh.new()
	vs = [flat.verts.new(V(px * x, 0, pz)) for px, pz in pts]
	for t in tessellate_polygon([[v.co for v in vs]]):
		if (vs[t[1]].co - vs[t[0]].co).cross(vs[t[2]].co - vs[t[0]].co).length > 1e-9:
			flat.faces.new([vs[i] for i in t])
	for f in flat.faces:
		f.normal_update()
		if f.normal.y < 0.0:
			f.normal_flip()
	bmesh.ops.subdivide_edges(flat, edges=flat.edges[:], cuts=cuts, use_grid_fill=True)
	bmesh.ops.triangulate(flat, faces=flat.faces[:])
	bm = bmesh.new()   # the upper face, the lower one the other way round, and a rim between
	flat.verts.ensure_lookup_table()
	flat.verts.index_update()
	up = [bm.verts.new(v.co + V(0, th * 0.5 + lift * v.co.x * v.co.x, 0)) for v in flat.verts]
	lo = [bm.verts.new(v.co + V(0, -th * 0.5 + lift * v.co.x * v.co.x, 0)) for v in flat.verts]
	for f in flat.faces:
		i = [v.index for v in f.verts]
		bm.faces.new([up[k] for k in i])
		bm.faces.new([lo[k] for k in reversed(i)])
		for loop in f.loops:
			if len(loop.edge.link_faces) == 1:
				m, n = loop.vert.index, loop.link_loop_next.vert.index
				bm.faces.new((up[n], up[m], lo[m], lo[n]))
	flat.free()
	return bm


def moved(bm, by):
	bmesh.ops.translate(bm, vec=by, verts=bm.verts[:])
	return bm


def var(c, co, k=0.08, f=70.0):
	v = 1.0 + k * noise.noise(co * f)
	return (c[0] * v, c[1] * v, c[2] * v)


# ----------------------------------------------------------------------------------- birds
def own_bird(p, flying, col, arm, hand, fan):
	"""A bird along its own axis: `up` degrees from level when it sits, level in the air. col has a colour
	function per part: body, fold, tail, head, bill, leg, eye, arm, hand (co relative to that part's pivot)."""
	A = 0.0 if flying else math.radians(p["up"])
	u = V(0, math.sin(A), -math.cos(A))      # tail to head
	v = V(0, math.cos(A), math.sin(A))       # belly to back
	L, W, D = p["len"], p["wide"], p["deep"]
	c = V(0, 0, 0)
	if not flying:
		c = V(0, p["legh"] + D * 0.62 * math.cos(A) + L * 0.36 * math.sin(A), 0)

	def at(x, up, fwd):
		return c + V(x, 0, 0) + v * up + u * fwd

	def egg(x, up, fwd, rx_, rup, rfwd, segs=20):
		e = fb.ellipsoid(V(0, 0, 0), V(rx_, rup, rfwd), segs=segs, rings=12)
		rot_bm(e, (math.degrees(A), 0, 0), V(0, 0, 0))
		return moved(e, at(x, up, fwd))

	def rel(co):
		d = co - c
		return V(d.x, d.dot(v), d.dot(u))    # across, toward the back, toward the head
	parts = []
	body = [egg(0, 0, L * 0.16, W, D, L * 0.42), egg(0, -D * 0.04, -L * 0.18, W * 0.86, D * 0.84, L * 0.5), egg(0, D * 0.12, -L * 0.52, W * 0.5, D * 0.42, L * 0.3),
		egg(0, D * 0.2, L * 0.42, W * 0.78, D * 0.78, L * 0.26)]
	parts.append(Part("BODY", c, body, lambda co, n: col["body"](rel(co), n.dot(v), co), voxel=0.0042, smooth=7))
	# Tail: a flat fan or a closed blade in line with the back.
	tp = at(0, D * 0.12, -L * 0.6)
	tb = blade(fan if flying else [(0.0, -0.01), (0.012, -0.01), (p["tail_w"], p["tail"] * 0.75), (p["tail_w"] * 0.86, p["tail"]), (0.0, p["tail"] * 1.02), (-p["tail_w"] * 0.86, p["tail"]), (-p["tail_w"], p["tail"] * 0.75), (-0.012, -0.01)], 1.0, 0.005, cuts=2)
	rot_bm(tb, (math.degrees(A), 0, 0), V(0, 0, 0))
	parts.append(Part("TAIL", tp, [moved(tb, tp)], lambda co, n: col["tail"]((co - tp).length, n.dot(v), co)))
	if not flying:
		for x in (-1, 1):
			# The folded wing: a long leaf over the flank, its tip lying along the tail.
			w = [egg(W * 0.8 * x, D * 0.12, L * 0.1, W * 0.3, D * 0.66, L * 0.36), egg(W * 0.68 * x, D * 0.26, -L * 0.3, W * 0.24, D * 0.46, L * 0.5), egg(W * 0.36 * x, D * 0.34, -L * 0.5 - p["fold"] * 0.35, W * 0.2, D * 0.16, p["fold"] * 0.55)]
			parts.append(Part("BODY%d" % (x + 2), c, w, lambda co, n: col["fold"](rel(co), n.dot(v), co), voxel=0.0034, smooth=5))
			hip = at(W * 0.42 * x, -D * 0.6, -L * 0.1)
			foot = V(W * 0.44 * x, 0.004, hip.z - 0.004)
			leg = [fb.capsule(hip, foot, 0.0052, 0.0034, segs=7)]
			for k in range(3):
				a = math.radians(-26 + 26 * k)
				leg.append(fb.capsule(foot, foot + V(math.sin(a) * 0.02, -0.002, -math.cos(a) * 0.024), 0.0026, 0.0015, segs=5))
			leg.append(fb.capsule(foot, foot + V(0, -0.002, 0.014), 0.0024, 0.0015, segs=5))
			parts.append(Part("LEG_BL" if x < 0 else "LEG_BR", hip, leg, lambda co, n: col["leg"](co, n)))
	else:
		half = p["half"]
		for x, sfx in ((-1, "L"), (1, "R")):
			sh = at(W * 0.55 * x, D * 0.42, L * 0.3)
			wr = sh + V(half * p["wrist"] * x, 0.004, -0.012)
			parts.append(Part("WING_" + sfx, sh, [moved(blade(arm, x, 0.007, cuts=2), sh)], lambda co, n, o=sh: col["arm"](V(abs(co.x - o.x), 0, co.z - o.z), n.y, co)))
			parts.append(Part("WINGTIP_%s__WING_%s" % (sfx, sfx), wr, [moved(blade(hand, x, 0.004, cuts=1), wr)], lambda co, n, o=wr: col["hand"](V(abs(co.x - o.x), 0, co.z - o.z), n.y, co)))
	# Head: carried level whatever the body does.
	hr = p["head"]
	nb = at(0, D * 0.2, L * 0.46)
	hc = nb + (V(0, hr * 0.15 - 0.002, -hr * 1.15 - p["neck"]) if flying else V(0, hr * 0.92 + p["neck"], -hr * 0.62))
	parts.append(Part("HEAD", nb, [fb.capsule(nb, hc, W * 0.7, hr * 0.86, segs=14), fb.ellipsoid(hc, V(hr * 0.93, hr * 0.95, hr * 1.08))], lambda co, n: col["head"]((co - hc) / hr, n.y, co), voxel=0.003, smooth=5))
	bb = hc + V(0, -hr * 0.1, -hr * 0.86)
	bill = [fb.capsule(bb, bb + V(0, -p["bill"] * 0.16, -p["bill"]), hr * 0.32, 0.0016, segs=9)]
	if p is KESTREL:   # hooked
		bill = [fb.capsule(bb, bb + V(0, -0.001, -0.008), hr * 0.3, hr * 0.2, segs=9), fb.capsule(bb + V(0, 0, -0.008), bb + V(0, -0.009, -0.0125), hr * 0.19, 0.0014, segs=8)]
	parts.append(Part("HEAD2__", nb, bill, lambda co, n: col["bill"]((co - bb).length, n.y, co), gloss=True))
	for x in (-1, 1):
		ec = hc + V(hr * 0.76 * x, hr * 0.2, -hr * 0.42)
		r = p["eye_r"]
		parts.append(Part("HEAD%d__" % (5 + x), nb, [fb.ellipsoid(ec, V(r * 0.7, r, r), segs=12, rings=8)], lambda co, n, ec=ec: col["eye"](((co - ec) * (1.0 / r)), n.y, co), gloss=True))
	return parts


def kestrel_parts(flying):
	back, spot, cream, streak = (0.64, 0.44, 0.32), (0.26, 0.19, 0.16), (0.87, 0.79, 0.66), (0.5, 0.38, 0.29)
	grey, prim, band, pale = (0.62, 0.64, 0.68), (0.23, 0.19, 0.18), (0.12, 0.11, 0.11), (0.88, 0.82, 0.72)

	def spots(co, t=0.3, f=85.0):
		return noise.noise(co * f) > t

	def body(q, up, co):
		if up > 0.05 and q.y > -0.004:
			return rgba(spot if spots(co) else back)
		if spots(V(co.x * 1.5, co.y * 0.5, co.z), 0.34, 100.0) and q.z < 0.05:
			return rgba(streak)
		return rgba(cream)

	def fold(q, up, co):
		if q.z < -0.055:
			return rgba(prim)
		return rgba(spot if spots(co, 0.27) else back)

	def tail(d, up, co):
		if KESTREL["tail"] * 0.8 < d < KESTREL["tail"] * 0.97:
			return rgba(band)
		return rgba(pale) if d >= KESTREL["tail"] * 0.97 else rgba(grey, 1.0)

	def head(q, up, co):
		if abs(q.x) > 0.5 and -0.75 < q.y < 0.1 and -0.75 < q.z < -0.3:
			return rgba((0.3, 0.29, 0.31))             # the falcon's tear mark
		if q.y < -0.2 and q.z < 0.35:
			return rgba(pale)
		return rgba(back if q.y < -0.9 else grey, 0.0 if q.y < -0.9 else 1.0)

	def arm_c(q, up, co):
		if up < -0.2:
			return rgba(streak if spots(co, 0.33) else pale)
		if q.z > 0.052:
			return rgba(prim)
		return rgba(spot if spots(co, 0.3) else back)

	def hand_c(q, up, co):
		if up < -0.2:
			return rgba((0.6, 0.53, 0.46) if math.sin(q.z * 210.0) > 0.25 or q.x > 0.195 else pale)
		return rgba(back if q.x < 0.04 and q.z < 0.03 else prim)
	return own_bird(KESTREL, flying, {"body": body, "fold": fold, "tail": tail, "head": head, "arm": arm_c, "hand": hand_c,
		"bill": lambda d, up, co: rgba((0.74, 0.62, 0.3) if d < 0.006 else (0.24, 0.24, 0.27)), "leg": lambda co, n: rgba((0.78, 0.64, 0.3)), "eye": lambda q, up, co: rgba((0.03, 0.025, 0.02))},
		[(0.0, -0.014), (0.07, -0.03), (0.16, -0.026), (0.176, 0.0), (0.172, 0.062), (0.12, 0.078), (0.06, 0.086), (0.0, 0.08)],
		[(-0.016, -0.012), (0.03, -0.018), (0.09, -0.004), (0.15, 0.028), (0.2, 0.068), (0.219, 0.094), (0.214, 0.1), (0.186, 0.09), (0.178, 0.098), (0.15, 0.084), (0.142, 0.092), (0.112, 0.078), (0.104, 0.085), (0.07, 0.074), (0.03, 0.076), (-0.016, 0.07)],
		[(0.012, -0.01), (0.034, 0.08), (0.05, 0.14), (0.043, 0.157), (0.024, 0.166), (0.0, 0.169), (-0.024, 0.166), (-0.043, 0.157), (-0.05, 0.14), (-0.034, 0.08), (-0.012, -0.01)])


def jackdaw_parts(flying):
	black, slate, nape, prim = (0.17, 0.17, 0.2), (0.25, 0.25, 0.28), (0.5, 0.5, 0.54), (0.12, 0.12, 0.15)

	def head(q, up, co):
		if q.y > 0.2 and q.z < 0.35:
			return rgba((0.13, 0.13, 0.17))            # the dark cap
		if q.z < -0.35:
			return rgba((0.14, 0.14, 0.17))
		return rgba(var(nape, co, 0.08))
	return own_bird(JACKDAW, flying, {"body": lambda q, up, co: rgba(var(black if up > 0.0 else slate, co, 0.12)), "fold": lambda q, up, co: rgba(prim if q.z < -0.06 else var(black, co, 0.1)),
		"tail": lambda d, up, co: rgba(prim), "head": head, "arm": lambda q, up, co: rgba(var(slate if up < -0.2 or q.z > 0.075 else black, co, 0.1)), "hand": lambda q, up, co: rgba(prim),
		"bill": lambda d, up, co: rgba((0.1, 0.1, 0.11)), "leg": lambda co, n: rgba((0.12, 0.12, 0.12)),
		"eye": lambda q, up, co: rgba((0.05, 0.05, 0.05) if math.hypot(q.y, q.z) < 0.45 else (0.78, 0.8, 0.82))},
		[(0.0, -0.014), (0.08, -0.03), (0.155, -0.026), (0.172, 0.0), (0.17, 0.092), (0.12, 0.106), (0.06, 0.11), (0.0, 0.1)],
		[(-0.016, -0.012), (0.04, -0.016), (0.1, -0.002), (0.15, 0.024), (0.19, 0.056), (0.19, 0.064), (0.15, 0.05), (0.184, 0.084), (0.18, 0.092), (0.138, 0.07), (0.162, 0.11), (0.156, 0.116), (0.116, 0.084), (0.13, 0.12), (0.122, 0.124), (0.09, 0.096), (0.05, 0.11), (0.0, 0.106), (-0.016, 0.1)],
		[(0.014, -0.01), (0.036, 0.07), (0.05, 0.1), (0.04, 0.113), (0.0, 0.118), (-0.04, 0.113), (-0.05, 0.1), (-0.036, 0.07), (-0.014, -0.01)])


# ----------------------------------------------------------------------------------- bat
def bat_parts():
	"""A noctule: 8 cm of brown fur between wings of 42 cm, scalloped between the fingers."""
	fur, belly, skin_c, bone = (0.4, 0.29, 0.21), (0.5, 0.39, 0.3), (0.2, 0.165, 0.15), (0.33, 0.26, 0.22)
	parts = []
	bc = V(0, 0.0, 0)
	parts.append(Part("BODY", bc, [fb.ellipsoid(V(0, 0, 0.002), V(0.019, 0.017, 0.032)), fb.ellipsoid(V(0, 0.002, -0.02), V(0.02, 0.018, 0.02))],
		lambda co, n: rgba(var(belly if n.y < -0.3 else fur, co, 0.12, 120.0)), voxel=0.0026, smooth=5))
	hp = V(0, 0.004, -0.034)
	hc = V(0, 0.007, -0.047)
	parts.append(Part("HEAD", hp, [fb.ellipsoid(hc, V(0.0135, 0.0125, 0.0145)), fb.ellipsoid(hc + V(0, -0.004, -0.013), V(0.0075, 0.006, 0.008))],
		lambda co, n: rgba(skin_c if co.z < hc.z - 0.014 else fur), voxel=0.002, smooth=4))
	ears = []
	for x in (-1, 1):
		e = fb.ellipsoid(hc + V(0.0095 * x, 0.015, 0.002), V(0.0062, 0.0105, 0.0026), segs=10, rings=6)
		rot_bm(e, (-12, 0, -16 * x), hc)
		ears.append(e)
	parts.append(Part("HEAD2__", hp, ears, lambda co, n: rgba(skin_c)))
	tailm = blade([(0.012, 0.0), (0.026, 0.03), (0.0, 0.055), (-0.026, 0.03), (-0.012, 0.0)], 1.0, 0.002)
	parts.append(Part("TAIL", V(0, 0, 0.026), [moved(tailm, V(0, -0.002, 0.022))], lambda co, n: rgba(skin_c)))
	for x, sfx in ((-1, "L"), (1, "R")):
		sh = V(0.012 * x, 0.004, -0.014)
		wr = sh + V(0.082 * x, 0, -0.024)
		# From the shoulder along the forearm to the wrist, back down the fifth finger, in to the ankle.
		arm = [(0.0, -0.004), (0.04, -0.012), (0.082, -0.026), (0.086, 0.02), (0.088, 0.06), (0.066, 0.044), (0.042, 0.042), (0.018, 0.056), (0.0, 0.05)]
		hand = [(0.0, -0.003), (0.035, -0.006), (0.075, 0.006), (0.112, 0.036), (0.117, 0.044), (0.092, 0.042), (0.07, 0.066), (0.047, 0.056), (0.026, 0.062), (0.006, 0.084), (0.003, 0.04)]
		ab = moved(blade(arm, x, 0.0022), sh)
		hb = moved(blade(hand, x, 0.002), wr)
		for a, c in (((0.0, 0.0), (0.082, -0.024)),):
			fb.merge_bm(ab, fb.capsule(sh + V(a[0] * x, 0.001, a[1]), sh + V(c[0] * x, 0.001, c[1]), 0.0036, 0.0026, segs=5))
		for tx, tz in ((0.112, 0.036), (0.07, 0.062), (0.006, 0.08)):
			fb.merge_bm(hb, fb.capsule(wr + V(0, 0.0008, 0), wr + V(tx * x, 0.0008, tz), 0.0022, 0.0009, segs=4))

		def wc(co, n, wr=wr, sh=sh):
			d = min(seg2(co, wr, wr + V(q * x, 0, r)) for q, r in ((0.112, 0.036), (0.07, 0.062), (0.006, 0.08)))
			d = min(d, seg2(co, sh, wr))
			return rgba(bone if d < 0.0042 else var(skin_c, co, 0.15, 60.0))
		parts.append(Part("WING_" + sfx, sh, [ab], wc))
		parts.append(Part("WINGTIP_%s__WING_%s" % (sfx, sfx), wr, [hb], wc))
	return parts


def seg2(p, a, b):
	ab = b - a
	t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
	return (p - (a + ab * t)).length


# ----------------------------------------------------------------------------------- moth
def moth_parts():
	"""A pale silk moth, 13 cm across: broad fore wings with a brown edge and a small eye, a furred body."""
	cream, edge, line, furc = (0.88, 0.83, 0.72), (0.6, 0.48, 0.37), (0.7, 0.58, 0.46), (0.9, 0.87, 0.79)
	parts = [Part("BODY", V(0, 0, 0), [fb.ellipsoid(V(0, 0, -0.008), V(0.0085, 0.0085, 0.012)), fb.ellipsoid(V(0, -0.001, 0.012), V(0.0072, 0.0068, 0.018))],
		lambda co, n: rgba(furc if co.z < 0.004 or math.sin(co.z * 900) > -0.2 else line), voxel=0.0018, smooth=3)]
	hd = V(0, 0.001, -0.021)
	head = [fb.ellipsoid(hd, V(0.0055, 0.005, 0.005), segs=10, rings=7)]
	for x in (-1, 1):
		tip = hd + V(0.017 * x, 0.004, -0.02)
		m = (hd + tip) * 0.5 + V(0.002 * x, 0.0, -0.002)
		head.append(fb.ellipsoid(m, V(0.0022, 0.0008, 0.0125), rot=(0, -40 * x, 0), segs=8, rings=6))   # combed feelers
	parts.append(Part("HEAD", hd, head, lambda co, n: rgba(furc if (co - hd).length < 0.007 else edge)))
	for x, sfx in ((-1, "L"), (1, "R")):
		sh = V(0.004 * x, 0.004, -0.008)
		fore = [(0.0, -0.004), (0.02, -0.014), (0.044, -0.023), (0.06, -0.022), (0.066, -0.015), (0.062, 0.0), (0.056, 0.012), (0.034, 0.011), (0.014, 0.01), (0.0, 0.006)]
		hind = [(0.0, 0.004), (0.018, 0.007), (0.038, 0.011), (0.048, 0.022), (0.044, 0.036), (0.03, 0.043), (0.014, 0.037), (0.004, 0.024)]
		fw = moved(blade(fore, x, 0.0011, cuts=3), sh)
		fb.merge_bm(fw, moved(blade(hind, x, 0.001, cuts=3), sh + V(0, -0.0016, 0)))
		for bmw in (fw,):
			bmesh.ops.triangulate(bmw, faces=bmw.faces[:])

		def wc(co, n, sh=sh):
			d = co - sh
			ax = abs(d.x)
			if (V(ax, 0, d.z) - V(0.038, 0, -0.008)).length < 0.0055 or (V(ax, 0, d.z) - V(0.026, 0, 0.022)).length < 0.005:
				return rgba((0.36, 0.28, 0.25))
			rim = ax - (0.056 - 0.25 * abs(d.z + 0.006)) if d.z < 0.012 else math.hypot(ax - 0.022, d.z - 0.018) - 0.019
			if rim > 0.0:
				return rgba(edge)
			if d.z < -0.012 - ax * 0.12:
				return rgba(line)
			return rgba(var(cream, co, 0.05, 90.0))
		parts.append(Part("WING_" + sfx, sh, [fw], wc))
	return parts


# ----------------------------------------------------------------------------------- hare
def hare_parts():
	"""A brown hare, up on its forelegs: 52 cm long, big thighs, long black-tipped ears, amber eye."""
	fur, dark, belly, tip = (0.7, 0.57, 0.43), (0.5, 0.4, 0.31), (0.88, 0.85, 0.78), (0.13, 0.11, 0.1)
	parts = []

	def furc(co, n):
		if n.y < -0.5 and co.y > 0.04:
			return rgba(belly, 0.1)
		k = max(0.0, min(1.0, (n.y - 0.1) / 0.8))
		c = tuple(fur[i] + (dark[i] - fur[i]) * k * 0.8 for i in range(3))
		return rgba(var(c, co, 0.22, 55.0), 1.0)
	body = [fb.ellipsoid(V(0, 0.15, 0.085), V(0.078, 0.095, 0.13)), fb.ellipsoid(V(0, 0.165, -0.03), V(0.07, 0.08, 0.115)), fb.ellipsoid(V(0, 0.168, -0.1), V(0.06, 0.08, 0.07))]
	parts.append(Part("BODY", V(0, 0, 0), body, furc, voxel=0.006, smooth=8))
	parts.append(Part("TAIL", V(0, 0.125, 0.2), [fb.ellipsoid(V(0, 0.125, 0.222), V(0.026, 0.024, 0.036))], lambda co, n: rgba(tip if n.y > 0.35 else (0.92, 0.9, 0.86)), voxel=0.004, smooth=3))
	for x in (-1, 1):
		hip = V(0.066 * x, 0.15, 0.11)
		hind = [fb.ellipsoid(V(0.066 * x, 0.12, 0.115), V(0.038, 0.082, 0.09)), fb.capsule(V(0.068 * x, 0.075, 0.17), V(0.07 * x, 0.026, 0.15), 0.024, 0.018), fb.capsule(V(0.07 * x, 0.018, 0.155), V(0.07 * x, 0.013, 0.03), 0.017, 0.015)]
		rot_bm(hind[0], (-18, 0, 0), V(0.066 * x, 0.12, 0.115))
		parts.append(Part("HIND%d" % (x + 2), hip, hind, furc, voxel=0.005, smooth=5))
		front = [fb.capsule(V(0.036 * x, 0.14, -0.115), V(0.034 * x, 0.075, -0.13), 0.034, 0.019), fb.capsule(V(0.034 * x, 0.075, -0.13), V(0.034 * x, 0.018, -0.136), 0.0175, 0.0145), fb.ellipsoid(V(0.034 * x, 0.013, -0.148), V(0.0165, 0.013, 0.026))]
		parts.append(Part("FRONT%d" % (x + 2), V(0.036 * x, 0.14, -0.115), front, lambda co, n: rgba(var(fur, co, 0.1, 55.0), 1.0), voxel=0.0042, smooth=4))
	hp = V(0, 0.205, -0.115)
	c = V(0, 0.256, -0.158)
	head = [fb.capsule(hp, c + V(0, -0.012, 0.012), 0.058, 0.042, segs=14), fb.ellipsoid(c, V(0.041, 0.043, 0.052)), fb.capsule(c + V(0, -0.008, -0.03), c + V(0, -0.022, -0.058), 0.033, 0.0225, segs=12)]

	def headc(co, n):
		r = co - c
		if r.y < -0.026 and -0.07 < r.z < 0.0:
			return rgba((0.82, 0.77, 0.68), 0.2)
		for x in (-1, 1):
			if 0.013 < (co - (c + V(0.0345 * x, 0.01, -0.016))).length < 0.019:
				return rgba((0.84, 0.77, 0.66), 0.4)   # the pale ring round the eye
		return rgba(var(dark if n.y > 0.5 else fur, co, 0.12, 70.0), 1.0)
	parts.append(Part("HEAD", hp, head, headc, voxel=0.0042, smooth=6))
	ears = []
	for x in (-1, 1):
		ec = c + V(0.026 * x, 0.09, 0.044)
		e = fb.ellipsoid(ec, V(0.0185, 0.07, 0.0085), segs=14, rings=12)
		rot_bm(e, (24, 0, -10 * x), ec)
		ears.append(e)

	def earc(co, n):
		if co.y > c.y + 0.122:
			return rgba(tip)
		if n.z < -0.35:
			return rgba((0.76, 0.66, 0.58))
		return rgba(fur, 1.0)
	parts.append(Part("HEAD2__", hp, ears, earc))
	parts.append(Part("HEAD3__", hp, [fb.ellipsoid(c + V(0, -0.016, -0.079), V(0.0085, 0.006, 0.0045), segs=10, rings=6)], lambda co, n: rgba((0.36, 0.28, 0.25))))
	for x in (-1, 1):
		parts.append(glossy_eye("HEAD%d__" % (5 + x), hp, c + V(0.0365 * x, 0.01, -0.016), 0.0122, x))
	return parts


# ----------------------------------------------------------------------------------- main
SETS = {"kestrel": {"stand": lambda: kestrel_parts(False), "fly": lambda: kestrel_parts(True)},
	"jackdaw": {"stand": lambda: jackdaw_parts(False), "fly": lambda: jackdaw_parts(True)},
	"works_bat": {"stand": bat_parts}, "lantern_moth": {"stand": moth_parts}, "anvil_hare": {"stand": hare_parts}}
SIZE = {"kestrel": 0.9, "jackdaw": 0.95, "works_bat": 0.38, "lantern_moth": 0.16, "anvil_hare": 0.62}
for sid in opt.get("only", ",".join(SETS)).split(","):
	fb.reset()
	for pose, made in SETS[sid].items():
		build(made(), pose)
	print("[anvil] %s: %d triangles" % (sid, sum(sum(len(f.vertices) - 2 for f in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')))
	bpy.ops.object.select_all(action='SELECT')
	bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "%s_parts.glb" % sid), export_format='GLB', export_colors=True, export_yup=True, export_apply=False, export_animations=False)
	if opt.get("preview"):
		pv = fb.material("Prev", (1, 1, 1, 1), 0.7)
		vc = pv.node_tree.nodes.new("ShaderNodeVertexColor")
		vc.layer_name = "Col"
		gm = pv.node_tree.nodes.new("ShaderNodeGamma")
		gm.inputs[1].default_value = 2.2
		pv.node_tree.links.new(vc.outputs["Color"], gm.inputs["Color"])
		pv.node_tree.links.new(gm.outputs["Color"], pv.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
		for o in bpy.data.objects:
			if o.type == 'MESH':
				o.data.materials[0] = pv
		k = SIZE[sid]
		fly = bpy.data.objects.get("fly")
		if fly:
			fly.location = (0, 0, 10)
		h = 0.0 if "stand" in SETS[sid] and sid in ("works_bat", "lantern_moth") else 0.2 * k
		fb.preview(os.path.join(opt["preview"], sid + "_a.png"), (1.1 * k, 1.3 * k, 0.6 * k), (0, 0, h))
		fb.preview(os.path.join(opt["preview"], sid + "_b.png"), (1.7 * k, 0.0, 0.1 * k + h), (0, 0, h))
		top = 10.0 if fly else 0.0
		fb.preview(os.path.join(opt["preview"], sid + "_c.png"), (0.3 * k, 0.5 * k, top + 1.7 * k), (0, 0, top))
