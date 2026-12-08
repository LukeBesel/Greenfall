class_name FaunaNativeModels
extends RefCounted
## [wildlife] Verdance's own animals (data/fauna.json "native": true), built like FaunaModels: soft
## procedural meshes carrying the vertex-shader rig of art/shaders/fauna.gdshader (CUSTOM0 = pivot +
## part id, UV.x = coat mask, UV.y = gloss, vertex colour). Animals face -Z. FaunaModels.mesh()
## dispatches these ids here; what each expects from its INSTANCE_CUSTOM (Fauna.pack_custom):
##   glasswing_fly  Large glider, span ~1.85 m, body centre y ~0.1. Wings are two-segment wing parts
##                  (WING_L/R + WINGTIP_L/R) so gait/phase flap them like the birds' (keep gait low:
##                  it glides). The two tail streamers are FLEX (9): a ripple runs down them with
##                  phase, as big as gait. tail adds the wings' glide dihedral.
##   mossback       Small grazer under a mossy dome, ~0.5 m nose to tail, feet at y = 0. Four stubby
##                  legs (LEG_*) walk with gait/phase; HEAD pivots at the neck, head pitch ~0.5 dips
##                  the snout to the ground. Coat tints the moss.
##   mossback_tuck  The same shell pulled down onto the ground, head and legs drawn in: all BODY.
##   skipper        Sand Skipper, ~0.19 m across the legs, feet at y = 0. Six legs in two tripods
##                  (LEG_FL, HIND, LEG_BR swing together; LEG_FR, FRONT, LEG_BL against them), so a
##                  fast phase with gait ~0.6 scuttles. HEAD carries the two eye stalks.
##   driftbell      Pale bell ~0.36 m across: rim at y = 0, crown at y ~0.16, ribbons hang to ~-0.24.
##                  The bell is rigid; its six margin flaps and the ribbons under them are LEG_FL /
##                  LEG_BL (front / back) and WING_L / WING_R (sides), hinged on the rim, so all of
##                  them flare out as sin(phase) rises and close as it falls: advance phase ~1.5 rad/s
##                  with gait ~0.3 for a slow pulse (a matching squash of the instance scale helps).
##   longback       Sea creature ~7.3 m long, flukes ~2.45 m across. y = 0 is the water line when it
##                  surfaces: only the head crown, the ridged back and its knobs (to y ~0.49) stand above it. The tail
##                  stock and flukes are HIND (12), pivot (0, -0.27, 2.5), turning about X by
##                  sin(phase) * gait: a slow fluke beat, or with phase held at 3*PI/2 the flukes
##                  lift by gait radians (~0.6 lifts them clear of the water for a dive).

const M = preload("res://fauna/fauna_mesh.gd")

## Every id this file builds (FaunaModels.IDS lists them too, for prewarm).
const IDS: Array[String] = ["glasswing_fly", "mossback", "mossback_tuck", "skipper", "driftbell", "longback"]

const EYE := Color(0.035, 0.03, 0.028)


static func mesh(id: String) -> Mesh:
	match id:
		"glasswing_fly":
			return glasswing()
		"mossback":
			return mossback(false)
		"mossback_tuck":
			return mossback(true)
		"skipper":
			return skipper()
		"driftbell":
			return driftbell()
		"longback":
			return longback()
	return null


# --- Helpers ----------------------------------------------------------------------------------

## Closed loft through rings of points (the same count each, wound the same way), smooth normals,
## per-vertex colours (cols: one PackedColorArray per ring, alpha = coat mask). pole0 / pole1 (not
## INF) close the first / last ring with a fan to that point.
static func _loft(b: FaunaMesh, rings: Array, cols: Array, pole0: Vector3 = Vector3.INF, pole1: Vector3 = Vector3.INF, gloss: float = 0.0) -> void:
	var nr: int = rings.size()
	var nc: int = (rings[0] as PackedVector3Array).size()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var vote: float = 0.0
	for i: int in nr:
		var ri: PackedVector3Array = rings[i]
		var ra: PackedVector3Array = rings[maxi(i - 1, 0)]
		var rb: PackedVector3Array = rings[mini(i + 1, nr - 1)]
		var ci: PackedColorArray = cols[i]
		var ctr := Vector3.ZERO
		for p: Vector3 in ri:
			ctr += p
		ctr /= float(nc)
		for j: int in nc:
			var du: Vector3 = rb[j] - ra[j]
			var dv: Vector3 = ri[(j + 1) % nc] - ri[(j + nc - 1) % nc]
			var nn: Vector3 = du.cross(dv)
			if nn.length_squared() < 1e-16:
				nn = ri[j] - ctr
			nn = nn.normalized()
			vote += signf(nn.dot(ri[j] - ctr))
			v.append(ri[j])
			n.append(nn)
			c.append(ci[j])
	if vote < 0.0:
		for k: int in n.size():
			n[k] = -n[k]
	var idx := PackedInt32Array()
	for i: int in nr - 1:
		for j: int in nc:
			var a: int = i * nc + j
			var a2: int = i * nc + (j + 1) % nc
			var d: int = (i + 1) * nc + j
			var d2: int = (i + 1) * nc + (j + 1) % nc
			idx.append_array(_tri(v, n, a, a2, d))
			idx.append_array(_tri(v, n, a2, d2, d))
	for e: int in 2:
		var pole: Vector3 = pole0 if e == 0 else pole1
		if pole == Vector3.INF:
			continue
		var row: int = 0 if e == 0 else nr - 1
		var pn := Vector3.ZERO
		for j: int in nc:
			pn += n[row * nc + j]
		var pi: int = v.size()
		v.append(pole)
		n.append(pn.normalized())
		c.append((cols[row] as PackedColorArray)[0])
		for j: int in nc:
			idx.append_array(_tri(v, n, pi, row * nc + j, row * nc + (j + 1) % nc))
	_emit(b, v, n, c, idx, gloss)


## Godot's front faces wind clockwise: orient each triangle against its vertex normals.
static func _tri(v: PackedVector3Array, n: PackedVector3Array, a: int, b: int, c: int) -> PackedInt32Array:
	var fn: Vector3 = (v[b] - v[a]).cross(v[c] - v[a])
	if fn.dot(n[a] + n[b] + n[c]) > 0.0:
		return PackedInt32Array([a, c, b])
	return PackedInt32Array([a, b, c])


static func _emit(b: FaunaMesh, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array, gloss: float) -> void:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	b.add(m, Transform3D.IDENTITY, Color.WHITE, 0.0, gloss)


## A small dark eye: glossy, no painted catchlight (the specular gives the glint).
static func _eye(b: FaunaMesh, c: Vector3, r: float, yaw: float) -> void:
	b.ell(c, Vector3(r * 0.8, r, r * 0.9), EYE, 0.0, Vector3(0, yaw, 0), 7, 4, 1.0)


## Thin airfoil-like section (10 points) in the YZ plane at x: leading edge at z_le, chord along +z,
## thickness t, centre height y. Point k: 0 = leading edge, 5 = trailing edge, 1..4 upper, 6..9 lower.
static func _foil(x: float, y: float, z_le: float, chord: float, t: float, camber: float = 0.0) -> PackedVector3Array:
	var r := PackedVector3Array()
	for k: int in 10:
		var th: float = TAU * k / 10.0
		var s: float = (1.0 - cos(th)) * 0.5
		var prof: float = sqrt(s) * (1.0 - s) / 0.385
		var up: bool = k > 0 and k < 5
		var off: float = t * prof * (0.6 if up else -0.4) if k != 0 and k != 5 else 0.0
		r.append(Vector3(x, y + off + camber * 4.0 * s * (1.0 - s), z_le + s * chord))
	return r


## Chord position (0 leading edge .. 1 trailing edge) of point k of _foil(), and whether it is on top.
static func _foil_s(k: int) -> float:
	return (1.0 - cos(TAU * k / 10.0)) * 0.5


static func _noise2(a: float, b2: float) -> float:
	return (sin(a * 1.0 + sin(b2 * 1.7) * 1.3) * 0.6 + sin(a * 2.3 - b2 * 1.1 + 0.7) * 0.4)


# --- Glasswing ----------------------------------------------------------------------------------

## [wildlife] Glasswing: Verdance's large glider. A slender spindle body, a small round head with a
## fine dark bill, very long narrow wings (aspect ~15) whose inner half is a pale panel crossed by
## thin veins so the wing reads as faintly see-through against the sky, darker hands and a dark spar
## along the leading edge, and two long tail streamers ending in small vanes. Coat on the back,
## spars and hands; the panels stay pale.
static func glasswing() -> Mesh:
	var b := FaunaMesh.new()
	b.vary = 0.03
	b.vary_scale = 24.0
	var y0: float = 0.1
	var top := Color(0.93, 0.93, 0.92, 1.0)
	var pale := Color(0.88, 0.87, 0.83, 0.2)
	# Body: z, half width, half height, centre y offset.
	var st: Array = [[-0.16, 0.024, 0.026, 0.008], [-0.12, 0.034, 0.035, 0.006], [-0.07, 0.046, 0.044, 0.002],
		[0.0, 0.05, 0.046, 0.0], [0.07, 0.042, 0.038, 0.002], [0.13, 0.031, 0.027, 0.004],
		[0.18, 0.02, 0.016, 0.006], [0.225, 0.01, 0.008, 0.007]]
	b.rig(M.BODY)
	var rings: Array = []
	var cols: Array = []
	for s: Array in st:
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in 14:
			var a: float = TAU * j / 14.0
			r.append(Vector3(cos(a) * float(s[1]), y0 + float(s[3]) + sin(a) * float(s[2]), float(s[0])))
			var c: Color = pale.lerp(top, smoothstep(-0.4, 0.35, sin(a)))
			if sin(a) > 0.9:
				c = c.darkened(0.12)  # darker line down the back
			cc.append(c)
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, Vector3.INF, Vector3(0, y0 + 0.007, 0.245))
	# Short tail fan the streamers leave from.
	b.ell(Vector3(0, y0 + 0.006, 0.215), Vector3(0.028, 0.006, 0.045), Color(0.8, 0.8, 0.8), 1.0, Vector3.ZERO, 10, 4)
	# Head (HEAD pivots at the neck): round crown, pale throat, a fine dark bill.
	b.rig(M.HEAD, Vector3(0, y0 + 0.008, -0.14))
	var hs: Array = [[-0.11, 0.026, 0.028, 0.008], [-0.15, 0.025, 0.026, 0.01], [-0.18, 0.029, 0.029, 0.014],
		[-0.212, 0.029, 0.028, 0.014], [-0.24, 0.022, 0.021, 0.01], [-0.258, 0.012, 0.011, 0.004],
		[-0.29, 0.0065, 0.0062, 0.001], [-0.32, 0.003, 0.003, -0.002]]
	rings = []
	cols = []
	var bill := Color(0.24, 0.23, 0.22, 0.0)
	for s: Array in hs:
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in 12:
			var a: float = TAU * j / 12.0
			r.append(Vector3(cos(a) * float(s[1]), y0 + float(s[3]) + sin(a) * float(s[2]), float(s[0])))
			var c: Color = pale.lerp(top, smoothstep(-0.2, 0.5, sin(a)))
			cc.append(bill if float(s[0]) < -0.252 else c)
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, Vector3.INF, Vector3(0, y0 - 0.003, -0.332))
	for x: float in [-1.0, 1.0]:
		_eye(b, Vector3(0.024 * x, y0 + 0.02, -0.226), 0.0062, 58.0 * x)
	# Wings.
	for x: float in [-1.0, 1.0]:
		var sh := Vector3(0.03 * x, y0 + 0.016, -0.03)
		var wr: Vector3 = _gw_point(x, 0.42, 0.18)
		b.rig(M.WING_L if x < 0.0 else M.WING_R, sh)
		_glass_wing(b, x, 0.0, 0.42)
		b.rig(M.WINGTIP_L if x < 0.0 else M.WINGTIP_R, wr, sh)
		_glass_wing(b, x, 0.42, 1.0)
	# Streamers (FLEX: a ripple runs down them with phase).
	b.rig(M.FLEX, Vector3(0, y0 + 0.006, 0.2))
	for x: float in [-1.0, 1.0]:
		rings = []
		cols = []
		var n_st: int = 12
		for i: int in n_st:
			var s: float = float(i) / float(n_st - 1) * 0.985
			var pc := Vector3(0.006 * x + 0.03 * x * pow(s, 1.3), y0 + 0.006 - 0.05 * pow(s, 1.6), 0.2 + 0.86 * s)
			var w: float = lerpf(0.0065, 0.0035, minf(s / 0.8, 1.0))
			if s > 0.8:
				w += 0.011 * sin(PI * clampf((s - 0.8) / 0.2, 0.0, 1.0)) * (1.0 - 0.35 * smoothstep(0.9, 1.0, s))
			var r := PackedVector3Array()
			var cc := PackedColorArray()
			for j: int in 6:
				var a: float = TAU * j / 6.0
				r.append(pc + Vector3(cos(a) * w, sin(a) * 0.0022, 0))
				cc.append(Color(0.72, 0.72, 0.71, 1.0).lerp(Color(0.42, 0.42, 0.42, 1.0), smoothstep(0.75, 0.95, s)))
			rings.append(r)
			cols.append(cc)
		_loft(b, rings, cols, Vector3.INF, Vector3(0.036 * x, y0 + 0.006 - 0.05, 0.2 + 0.865))
	return b.commit()


## A point on the glasswing's wing at span fraction w (0 root .. 1 tip) and chord fraction s.
static func _gw_point(x: float, w: float, s: float) -> Vector3:
	var p: Array = _gw_plan(w)
	return Vector3(x * float(p[0]), float(p[1]), float(p[2]) + s * float(p[3]))


## Planform at span fraction w: [|x|, y, leading edge z, chord].
static func _gw_plan(w: float) -> Array:
	var ax: float = 0.02 + w * 0.915
	var z_le: float = -0.078 + 0.1 * pow(maxf(w - 0.3, 0.0) / 0.7, 1.7)
	var chord: float = 0.19 * (1.0 - 0.2 * w) * sqrt(maxf(1.0 - pow(w, 2.4), 0.0))
	var y: float = 0.116 + 0.04 * w + 0.02 * w * w
	return [ax, y, z_le, chord]


## One segment of a glasswing wing from span fraction w0 to w1. Inner panel pale with thin veins
## across it (extra stations at each vein keep the lines crisp), dark spar on the leading edge,
## the hand darkening to the tip.
static func _glass_wing(b: FaunaMesh, x: float, w0: float, w1: float) -> void:
	var veins: Array = [0.1, 0.18, 0.26, 0.34, 0.47, 0.55]
	var ws: Array = []
	if w0 < 0.01:
		ws = [0.0, 0.035, 0.065]
	else:
		ws = [w0 - 0.012, w0 + 0.02]
	for vw: float in veins:
		if vw > w0 + 0.025 and vw < w1 - 0.02:
			ws.append_array([vw - 0.008, vw, vw + 0.008])
	if w1 >= 0.99:
		ws.append_array([0.62, 0.68, 0.74, 0.8, 0.85, 0.895, 0.93, 0.96, 0.98])
	else:
		ws.append(w1 + 0.004)
	var coat := Color(0.86, 0.86, 0.85, 1.0)
	var spar := Color(0.58, 0.58, 0.57, 1.0)
	var glass := Color(0.94, 0.95, 0.94, 0.3)
	var vein := Color(0.66, 0.67, 0.65, 0.8)
	var tipc := Color(0.5, 0.5, 0.5, 1.0)
	var amber := Color(0.97, 0.74, 0.42, 0.12)
	var rings: Array = []
	var cols: Array = []
	for w: float in ws:
		var p: Array = _gw_plan(w)
		var ch: float = float(p[3])
		var t: float = maxf(ch * 0.11, 0.003)
		var shrink: float = 0.86 if w1 >= 0.99 and w < w0 + 0.004 else 1.0  # hand root tucked inside the arm
		var ring: PackedVector3Array = _foil(x * float(p[0]), float(p[1]), float(p[2]) + ch * (1.0 - shrink) * 0.5, ch * shrink, t * shrink, ch * 0.03)
		var is_vein: bool = false
		for vw: float in veins:
			if absf(w - vw) < 0.001:
				is_vein = true
		var panel: float = smoothstep(0.03, 0.07, w) * (1.0 - smoothstep(0.57, 0.66, w))
		var cc := PackedColorArray()
		for k: int in 10:
			var s: float = _foil_s(k)
			var sp: float = 1.0 - smoothstep(0.08, 0.3, s)
			var te: float = smoothstep(0.88, 0.99, s)
			var c: Color = coat.lerp(tipc, smoothstep(0.66, 1.0, w))
			var g: float = panel * (1.0 - sp) * (1.0 - te * 0.6)
			c = c.lerp(vein if is_vein else glass, g)
			# A warm amber band across the inner wing, to catch a low sun.
			c = c.lerp(amber if not is_vein else vein.lerp(amber, 0.4), g * smoothstep(0.04, 0.12, w) * (1.0 - smoothstep(0.24, 0.4, w)) * 0.6)
			c = c.lerp(spar, sp * (1.0 - smoothstep(0.7, 1.0, w)) * 0.85)
			cc.append(c)
		rings.append(ring)
		cols.append(cc)
	var root: Vector3 = (rings[0] as PackedVector3Array)[0].lerp((rings[0] as PackedVector3Array)[5], 0.4)
	var tip := Vector3.INF
	if w1 >= 0.99:
		var pt: Array = _gw_plan(0.995)
		tip = Vector3(x * (float(pt[0]) + 0.004), float(pt[1]), float(pt[2]) + float(pt[3]) * 0.5)
	else:
		tip = (rings[-1] as PackedVector3Array)[0].lerp((rings[-1] as PackedVector3Array)[5], 0.4)
	_loft(b, rings, cols, root, tip)


# --- Shared small details -----------------------------------------------------------------------

## A small leaf: from base along dir (unit), side across it (unit), cupped (edges up) and drooping
## a little toward its tip. 4 stations of a flat diamond section, ~32 triangles.
static func _leaf(b: FaunaMesh, base: Vector3, dir: Vector3, side: Vector3, length: float, width: float, col: Color, gloss: float = 0.45) -> void:
	var up: Vector3 = side.cross(dir).normalized()
	if up.y < 0.0:
		up = -up
	var rings: Array = []
	var cols: Array = []
	for s: float in [0.14, 0.5, 0.82]:
		var c: Vector3 = base + dir * length * s - up * length * 0.22 * s * s
		var w: float = width * 0.5 * sin(PI * pow(s, 0.75))
		var t: float = maxf(width * 0.05, 0.0005)
		var r := PackedVector3Array([c - side * w + up * w * 0.35, c + up * t, c + side * w + up * w * 0.35, c - up * t])
		var cc := PackedColorArray()
		for q: int in 4:
			var lc: Color = col.lightened(0.12 * s) if q != 1 else col.darkened(0.08)  # a darker midrib
			cc.append(Color(lc.r, lc.g, lc.b, 0.0))
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, base, base + dir * length - up * length * 0.24, gloss)


## A sprout: a short stem with a pair of leaves opening at its top (the Mossback grows them).
static func _sprout(b: FaunaMesh, at: Vector3, n: Vector3, h: float, yaw: float, leaf: Color) -> void:
	var top: Vector3 = at + (n + Vector3.UP * 1.5).normalized() * h
	b.limb(at - n * 0.004, top, h * 0.07, h * 0.05, leaf.darkened(0.18), 0.0, 4, false)
	var side := Vector3(cos(yaw), 0, sin(yaw))
	var fwd: Vector3 = side.cross(Vector3.UP)
	for sgn: float in [-1.0, 1.0]:
		var d: Vector3 = (side * sgn * 0.85 + Vector3.UP * 0.55).normalized()
		_leaf(b, top, d, fwd, h * 0.95, h * 0.62, leaf, 0.45)


# --- Mossback -----------------------------------------------------------------------------------

const MB_NC: int = 24
## The ring of plates below the moss: [phi from, phi to, plates around, plate offset (turns)]. Each
## plate is a soft pillow whose right edge lies over the next one's left edge, like shingles, and
## whose lower edge scallops up between plates.
const MB_TIERS: Array = [[0.8, 1.56, 6.0, 0.5]]


## The mossback's smooth dome before plates and moss: polar angle phi from the top (pi/2 = the rim),
## bearing th (0 = front, -Z). The front edge is raised into a hood the face looks out from.
static func _mb_dome(phi: float, th: float, tuck: bool) -> Vector3:
	var rx: float = 0.166 if not tuck else 0.172
	var rz: float = 0.19 if not tuck else 0.196
	var y0: float = 0.052 if not tuck else 0.028
	var hh: float = 0.162 if not tuck else 0.152
	var s: float = pow(maxf(sin(minf(phi, PI * 0.5)), 0.0), 0.86)
	var front: float = pow(maxf(cos(th), 0.0), 4.0)
	var lift: float = (0.046 if not tuck else 0.014) * front * smoothstep(0.7, 1.5, phi)
	return Vector3(sin(th) * rx * s, y0 + hh * cos(phi) + lift, -cos(th) * rz * s)


static func _mb_normal(phi: float, th: float, tuck: bool) -> Vector3:
	var a: Vector3 = _mb_dome(phi + 0.02, th, tuck) - _mb_dome(phi - 0.02, th, tuck)
	var c: Vector3 = _mb_dome(maxf(phi, 0.05), th + 0.02, tuck) - _mb_dome(maxf(phi, 0.05), th - 0.02, tuck)
	var n: Vector3 = c.cross(a).normalized()
	return n if n.dot(_mb_dome(phi, th, tuck) - Vector3(0, 0.08, 0)) > 0.0 else -n


## Shell point with its plate relief: [point, plate (1 centre .. 0 groove), v (0 under the lip
## above .. 1 at this plate's own lower edge)].
static func _mb_shell(phi: float, th: float, tuck: bool) -> Array:
	var p: Vector3 = _mb_dome(phi, th, tuck)
	var n: Vector3 = _mb_normal(phi, th, tuck)
	for t: Array in MB_TIERS:
		if phi >= float(t[0]) - 0.001 and phi <= float(t[1]) + 0.001:
			var v: float = clampf((phi - float(t[0])) / (float(t[1]) - float(t[0])), 0.0, 1.0)
			var f: float = fposmod(th / TAU * float(t[2]) + float(t[3]), 1.0)
			var pil: float = sin(PI * f)
			var d: float = -0.003 + 0.006 * v + 0.009 * pil * pow(sin(PI * minf(v * 0.85 + 0.15, 1.0)), 0.5) + 0.006 * f * v - 0.004 * pow(1.0 - pil, 3.0)
			p += n * d
			p.y += 0.005 * pow(1.0 - pil, 2.0) * v * v * v  # the lower edge scallops up between plates
			return [p, pil, v, f]
	return [p, 1.0, 0.5, 0.5]


## Where the moss cushion ends (polar angle) at bearing th: it hangs down in soft tongues, shorter
## over the face.
static func _mb_moss_edge(th: float) -> float:
	var tongue: float = pow(0.5 + 0.5 * sin(th * 5.0 + 0.8), 2.0) * 0.7 + 0.3 * (0.5 + 0.5 * _noise2(th * 3.0, 1.7))
	return minf(0.97 + 0.17 * tongue - 0.17 * pow(maxf(cos(th), 0.0), 3.0), 1.145)


## A point on the moss at fraction q of the way from the crown to its edge (q 0..1), and its
## thickness there. [point, normal, lump].
static func _mb_moss(q: float, th: float, tuck: bool) -> Array:
	var phi: float = _mb_moss_edge(th) * q
	var sh: Array = _mb_shell(phi, th, tuck)
	var p: Vector3 = sh[0]
	var n: Vector3 = _mb_normal(phi, th, tuck)
	var lump: float = _noise2(p.x * 30.0 + 2.0, p.z * 27.0) * 0.6 + 0.4 * sin(p.x * 72.0 + 1.3) * sin(p.z * 64.0 + 0.4)
	var t: float = (0.014 + 0.012 * lump) * (1.0 - 0.8 * smoothstep(0.6, 1.0, q)) + 0.005
	return [p + n * t, n, lump]


## [wildlife] Mossback: a small calm grazer under a high round shell of overlapping soft plates
## (two shingled tiers) wearing a thick cushion of moss that hangs down in tongues (the coat tints the
## moss). Sprouts and two tiny pale flowers grow out of the moss. A small round face with two calm
## dark eyes and two soft nubs looks out from under the hood of the front plate; four stubby legs
## stand half hidden under the rim. Tucked: the shell sinks onto the ground, face and legs drawn in,
## a mossy mound with its sprouts still up.
static func mossback(tuck: bool) -> Mesh:
	var b := FaunaMesh.new()
	b.vary = 0.06
	b.vary_scale = 30.0
	var skin := Color(0.62, 0.57, 0.5)
	var pale := Color(0.87, 0.81, 0.71)
	var plate := Color(0.5, 0.46, 0.4, 0.0)
	var plate_hi := Color(0.66, 0.61, 0.53, 0.0)
	var groove := Color(0.26, 0.23, 0.2, 0.0)
	var shade := Color(0.36, 0.32, 0.27, 0.0)
	var under := Color(0.54, 0.5, 0.43, 0.0)
	var moss := Color(0.98, 0.98, 0.94, 1.0)
	var leaf := Color(0.53, 0.7, 0.27)
	var nc: int = MB_NC
	b.rig(M.BODY)
	# Shell: from under the moss down over the two plate tiers, curling under to a flat belly plate.
	var rings: Array = []
	var cols: Array = []
	var phis: Array = [0.6]
	for t: Array in MB_TIERS:
		for v: float in [0.0, 0.32, 0.62, 0.86, 1.0]:
			phis.append(lerpf(float(t[0]), float(t[1]), v))
	for phi: float in phis:
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			var sh: Array = _mb_shell(phi, th, tuck)
			r.append(sh[0])
			var pil: float = sh[1]
			var v: float = sh[2]
			var f: float = sh[3]
			var c: Color = plate.lerp(plate_hi, pil * 0.7 * smoothstep(0.2, 1.0, v))
			c = c.lerp(groove, (1.0 - smoothstep(0.0, 0.3, f)) * 0.75)  # the tucked edge, in the next plate's shadow
			c = c.lerp(shade, (1.0 - smoothstep(0.0, 0.35, v)) * 0.6)
			cc.append(c)
		rings.append(r)
		cols.append(cc)
	var last: PackedVector3Array = rings[-1]
	for lip: Array in [[0.97, -0.012, under.darkened(0.15)], [0.62, -0.02, under]]:
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var p: Vector3 = last[j]
			r.append(Vector3(p.x * float(lip[0]), p.y + float(lip[1]), p.z * float(lip[0])))
			cc.append(lip[2])
		rings.append(r)
		cols.append(cc)
	var belly_y: float = (rings[-1] as PackedVector3Array)[nc / 4].y
	_loft(b, rings, cols, Vector3.INF, Vector3(0, belly_y - 0.004, 0), 0.3)  # its top is under the moss
	# Moss cushion over the crown, its edge tucked in under itself.
	rings = []
	cols = []
	for q: float in [0.16, 0.37, 0.57, 0.75, 0.89, 1.0]:
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			var mo: Array = _mb_moss(q, th, tuck)
			var p: Vector3 = mo[0]
			var n: Vector3 = mo[1]
			var lump: float = mo[2]
			r.append(p)
			var c: Color = moss.darkened(0.24 - 0.24 * lump).darkened(0.25 * smoothstep(0.78, 1.0, q))
			c = c.lerp(Color(1.0, 1.0, 0.74, 1.0), smoothstep(0.3, 0.85, lump) * 0.75 * (1.0 - 0.5 * q))  # sunny tufts
			c = c.lerp(Color(0.72, 0.8, 0.9, 1.0), smoothstep(0.45, 0.95, -lump) * 0.45)  # cool damp hollows
			cc.append(c)
		rings.append(r)
		cols.append(cc)
	var crown: Array = _mb_moss(0.0, 0.0, tuck)
	_loft(b, rings, cols, crown[0], Vector3.INF, 0.0)
	# Sprouts and two pale flowers growing out of the moss: [q, bearing, height, leaf yaw].
	for s: Array in [[0.12, 2.3, 0.05, 0.3], [0.52, -0.95, 0.04, 1.4], [0.62, 3.7, 0.03, -0.6]]:
		var mo: Array = _mb_moss(float(s[0]), float(s[1]), tuck)
		_sprout(b, mo[0], mo[1], float(s[2]), float(s[3]), leaf)
	for f: Array in [[0.4, 1.05, Color(0.98, 0.95, 0.85)], [0.7, -2.4, Color(0.97, 0.86, 0.88)]]:
		var mo: Array = _mb_moss(float(f[0]), float(f[1]), tuck)
		var head: Vector3 = (mo[0] as Vector3) + ((mo[1] as Vector3) + Vector3.UP).normalized() * 0.006
		b.ell(head, Vector3(0.0085, 0.0045, 0.0085), f[2], 0.0, Vector3.ZERO, 6, 2, 0.2)
		b.ell(head + Vector3(0, 0.003, 0), Vector3(0.003, 0.002, 0.003), Color(0.95, 0.76, 0.32), 0.0, Vector3.ZERO, 4, 1)
	if tuck:
		# Face and legs drawn in: a shadowed gap under the hood, the tip of the face, four toes.
		b.ell(Vector3(0, 0.028, -0.18), Vector3(0.05, 0.022, 0.024), skin.darkened(0.6), 0.0, Vector3.ZERO, 8, 3)
		b.ell(Vector3(0, 0.022, -0.194), Vector3(0.028, 0.016, 0.014), pale.darkened(0.1), 0.0, Vector3.ZERO, 6, 3, 0.15)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				b.ell(Vector3(0.13 * x, 0.009, 0.13 * z), Vector3(0.022, 0.01, 0.02), skin.darkened(0.12), 0.0, Vector3(0, 40 * x * z, 0), 6, 2)
		return b.commit()
	# Legs: short thick columns on round feet, the tops hidden under the rim.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var hip := Vector3(0.094 * x, 0.056, 0.098 * z)
			var foot := Vector3(0.112 * x, 0.015, 0.11 * z)
			var part: int = (M.LEG_FL if x < 0.0 else M.LEG_FR) if z < 0.0 else (M.LEG_BL if x < 0.0 else M.LEG_BR)
			b.rig(part, hip)
			b.limb(hip, foot + Vector3(0, 0.008, 0), 0.033, 0.031, skin, 0.0, 5, false)
			b.ell(foot, Vector3(0.035, 0.015, 0.037), skin.darkened(0.08), 0.0, Vector3.ZERO, 5, 2)
	b.rig(M.BODY)
	b.cone(Vector3(0, 0.05, 0.17), Vector3(0, 0.034, 0.222), 0.02, skin, 0.0, 5)
	# Face: small and round under the hood, a pale muzzle, two calm dark eyes, two soft nubs. HEAD
	# pivots behind it, so a head pitch of ~0.7 brings the muzzle to the ground to graze.
	b.rig(M.HEAD, Vector3(0, 0.072, -0.13))
	b.ell(Vector3(0, 0.06, -0.198), Vector3(0.062, 0.043, 0.052), skin, 0.0, Vector3(-8, 0, 0), 8, 4, 0.15)
	b.ell(Vector3(0, 0.043, -0.234), Vector3(0.044, 0.021, 0.024), pale, 0.0, Vector3.ZERO, 7, 3, 0.15)
	for x: float in [-1.0, 1.0]:
		var ec := Vector3(0.032 * x, 0.066, -0.238)
		var yaw: float = 34.0 * x
		b.ell(ec, Vector3(0.0082, 0.0066, 0.0055), EYE, 0.0, Vector3(0, yaw, 0), 6, 2, 1.0)
		var fwd: Vector3 = Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0)) * Vector3(0, 0, -1)
		b.ell(ec + fwd * 0.0045 + Vector3(0.0018 * x, 0.0025, 0), Vector3(0.0018, 0.0018, 0.0011), Color(1, 1, 1), 0.0, Vector3(0, yaw, 0), 4, 2, 1.0)
		b.ell(Vector3(0.016 * x, 0.096, -0.226), Vector3(0.0085, 0.011, 0.0085), skin.lightened(0.08), 0.0, Vector3(-35, 0, -15 * x), 5, 2, 0.15)
	return b.commit()


# --- Sand Skipper -------------------------------------------------------------------------------

## Skipper shell profile, crown to belly: [plan radius fraction, height].
const SK_PROF: Array = [[0.22, 0.0505], [0.45, 0.0487], [0.66, 0.0447], [0.82, 0.039], [0.93, 0.0315], [0.99, 0.0245],
	[1.0, 0.019], [0.96, 0.0142], [0.78, 0.0112], [0.42, 0.01]]
const SK_HW: float = 0.054
const SK_HL: float = 0.045


## A point on the skipper's shell top at plan radius fraction rho (0..1) and bearing th.
static func _sk_point(rho: float, th: float) -> Vector3:
	var y: float = 0.051
	if rho > 0.0:
		y = float(SK_PROF[0][1])
		for i: int in 6:
			var a: Array = SK_PROF[i]
			var c: Array = SK_PROF[i + 1]
			if rho >= float(a[0]) and rho <= float(c[0]):
				y = lerpf(float(a[1]), float(c[1]), (rho - float(a[0])) / (float(c[0]) - float(a[0])))
		if rho < float(SK_PROF[0][0]):
			y = lerpf(0.051, float(SK_PROF[0][1]), rho / float(SK_PROF[0][0]))
	return Vector3(sin(th) * SK_HW * rho, y, -cos(th) * SK_HL * rho)


## [wildlife] Sand Skipper: a small friendly shore critter. A smooth round pebble of a shell, pale
## sand with a darker rim band and a faint speckle, six short jointed legs arching out from under
## the rim (two tripods), two tiny pincers in front and two short eye stalks with glossy dark eyes.
## Coat on the shell, legs and pincers.
static func skipper() -> Mesh:
	var b := FaunaMesh.new()
	b.vary = 0.03
	b.vary_scale = 150.0
	var sand := Color(1.0, 0.99, 0.96, 1.0)
	var rim := Color(0.64, 0.54, 0.44, 1.0)
	var under := Color(0.96, 0.92, 0.85, 0.4)
	var leg_c := Color(0.98, 0.9, 0.8, 0.75)
	var tip_c := Color(0.55, 0.45, 0.37, 0.5)
	b.rig(M.BODY)
	var rings: Array = []
	var cols: Array = []
	var nc: int = 26
	for i: int in SK_PROF.size():
		var rho: float = float(SK_PROF[i][0])
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			var p := Vector3(sin(th) * SK_HW * rho, float(SK_PROF[i][1]), -cos(th) * SK_HL * rho)
			r.append(p)
			var c: Color = sand.darkened(0.06 * (0.5 + 0.5 * _noise2(p.x * 120.0 + 1.0, p.z * 110.0)))
			c = c.lerp(rim, smoothstep(0.84, 0.97, rho) * (1.0 if i <= 6 else 0.6))
			cc.append(under if i >= 8 else c)
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, Vector3(0, 0.051, 0), Vector3(0, 0.0095, 0), 0.35)
	# A faint speckle: a few small darker flecks lying on the shell.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for k: int in 7:
		var rho: float = rng.randf_range(0.25, 0.8)
		var th: float = rng.randf_range(0.0, TAU)
		var p: Vector3 = _sk_point(rho, th)
		var n: Vector3 = (_sk_point(rho + 0.03, th) - _sk_point(rho - 0.03, th)).cross(_sk_point(rho, th + 0.05) - _sk_point(rho, th - 0.05)).normalized()
		if n.y < 0.0:
			n = -n
		var tx: Vector3 = n.cross(Vector3.FORWARD).normalized()
		var tz: Vector3 = tx.cross(n)
		var sz: float = rng.randf_range(0.0016, 0.0026)
		b.add(FaunaMesh._sphere(5, 2), Transform3D(Basis(tx * sz, n * 0.0005, tz * sz * 0.85), p), Color(0.84, 0.75, 0.65), 1.0, 0.3)
	# Legs: [hip z, foot z, part left, part right]; tripod A = L1 R2 L3, B = R1 L2 R3. Each arches out
	# from under the rim to a knee just above it and down to a fine dark tip.
	var legs: Array = [[-0.02, -0.044, M.LEG_FL, M.LEG_FR], [0.0, 0.004, M.FRONT, M.HIND], [0.02, 0.046, M.LEG_BR, M.LEG_BL]]
	for l: Array in legs:
		for x: float in [-1.0, 1.0]:
			var z: float = float(l[0])
			var zf: float = float(l[1])
			var hip := Vector3(0.042 * x, 0.015, z)
			var knee := Vector3(0.063 * x, 0.025, lerpf(z, zf, 0.6))
			var foot := Vector3(0.0755 * x, 0.0016, zf)
			b.rig(int(l[2]) if x < 0.0 else int(l[3]), hip + Vector3(0, 0.015, 0))
			b.limb(hip, knee, 0.0056, 0.0047, leg_c, 0.75, 5, false)
			b.ell(knee, Vector3(0.0052, 0.0052, 0.0052), leg_c, 0.75, Vector3.ZERO, 5, 2)
			b.limb(knee, foot, 0.0046, 0.0014, leg_c.lerp(tip_c, 0.35), 0.6, 5, false)
	# Two tiny pincers held in front: a short arm, a round claw, two small fingers.
	var claw_c := Color(0.99, 0.88, 0.78, 0.7)
	for x: float in [-1.0, 1.0]:
		var sh := Vector3(0.022 * x, 0.016, -0.032)
		var wr := Vector3(0.03 * x, 0.016, -0.05)
		b.limb(sh, wr, 0.0048, 0.0042, leg_c, 0.75, 5, false)
		var cl := Vector3(0.031 * x, 0.018, -0.058)
		b.ell(cl, Vector3(0.0082, 0.0066, 0.0095), claw_c, 0.7, Vector3(0, -18 * x, 0), 6, 3, 0.3)
		b.cone(cl + Vector3(-0.0015 * x, 0.003, -0.007), Vector3(0.0275 * x, 0.02, -0.0735), 0.003, claw_c.lerp(tip_c, 0.5), 0.5, 4)
		b.cone(cl + Vector3(0.0024 * x, -0.002, -0.007), Vector3(0.0325 * x, 0.0155, -0.0725), 0.003, claw_c.lerp(tip_c, 0.5), 0.5, 4)
	# Two short eye stalks (HEAD turns them), glossy dark eyes with a glint.
	b.rig(M.HEAD, Vector3(0, 0.038, -0.03))
	for x: float in [-1.0, 1.0]:
		var base := Vector3(0.012 * x, 0.042, -0.029)
		var top := Vector3(0.016 * x, 0.058, -0.034)
		b.limb(base, top, 0.0033, 0.0027, sand.darkened(0.03), 1.0, 5, false)
		var ec: Vector3 = top + Vector3(0, 0.0042, -0.0005)
		b.ell(ec, Vector3(0.0052, 0.006, 0.0052), EYE, 0.0, Vector3.ZERO, 6, 3, 1.0)
		b.ell(ec + Vector3(0.0016 * x, 0.0024, -0.0042), Vector3(0.0014, 0.0014, 0.0009), Color(1, 1, 1), 0.0, Vector3.ZERO, 4, 2, 1.0)
	return b.commit()


# --- Driftbell ----------------------------------------------------------------------------------

## Driftbell bell profile, top knob to rim: [radius, height, lobe depth, kind] (kind 0 knob,
## 1 crown, 2 bell, 3 rim band).
const DB_OUTER: Array = [[0.016, 0.178, 0.0, 0], [0.024, 0.168, 0.0, 0], [0.044, 0.164, 0.4, 1], [0.062, 0.173, 1.0, 1],
	[0.077, 0.165, 1.0, 1], [0.073, 0.154, 0.6, 1], [0.118, 0.143, 0.6, 2], [0.152, 0.113, 0.85, 2], [0.168, 0.075, 1.0, 2],
	[0.168, 0.04, 0.9, 2], [0.157, 0.016, 0.6, 2], [0.165, 0.003, 0.3, 3], [0.172, -0.004, 0.2, 3]]


## [wildlife] Driftbell: a pale floating lantern. A rounded bell with six soft ribbed lobes, a
## scalloped crown round a small knob on top, a narrow waist and below it a lighter, glossier rim of
## six rounded flaps that reads as faintly see-through, a warm glow inside, and four broad ribbons
## that trail down and curl at their ends. Flaps and ribbons are hinged on the rim (front / back on
## the leg parts, sides on the wing parts) so they pulse.
static func driftbell() -> Mesh:
	var b := FaunaMesh.new()
	b.vary = 0.02
	b.vary_scale = 30.0
	var nc: int = 24
	var crown := Color(0.99, 0.88, 0.74, 0.6)
	var skin := Color(1.0, 1.0, 0.99, 1.0)
	var rib := Color(0.86, 0.81, 0.75, 1.0)
	var band := Color(1.0, 1.0, 0.99, 0.45)
	var inside := Color(0.97, 0.82, 0.66, 0.3)
	var rings: Array = []
	var cols: Array = []
	b.rig(M.BODY)
	for i: int in DB_OUTER.size():
		var o: Array = DB_OUTER[i]
		var kind: int = int(o[3])
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			var lobe: float = pow(0.5 + 0.5 * cos(th * 6.0), 0.7)
			var rad: float = float(o[0])
			var y: float = float(o[1])
			var c: Color = skin
			if kind == 1:
				var sc: float = pow(0.5 + 0.5 * cos(th * 6.0 + PI), 0.6)  # crown scallops sit between the lobes
				rad *= 1.0 - 0.13 * float(o[2]) + 0.13 * float(o[2]) * sc
				y += 0.005 * sc * float(o[2])
				c = crown.lerp(skin, 0.3 * (1.0 - sc))
			elif kind == 0:
				c = crown.darkened(0.04)
			else:
				var amp: float = 0.075 * float(o[2])
				rad *= 1.0 - amp + amp * lobe
				y -= 0.005 * (1.0 - lobe) * float(o[2])
				c = skin.lerp(rib, pow(1.0 - lobe, 2.0) * 0.8)
				if i == 10:
					c = c.lerp(rib, 0.35)  # a soft line round the waist
				if kind == 3:
					c = band
			r.append(Vector3(sin(th) * rad, y, -cos(th) * rad))
			cc.append(c)
		rings.append(r)
		cols.append(cc)
	for inn: Array in [[0.158, -0.008], [0.118, 0.03]]:
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			r.append(Vector3(sin(th) * float(inn[0]), float(inn[1]), -cos(th) * float(inn[0])))
			cc.append(band.darkened(0.06) if inn[1] < 0.0 else inside)
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, Vector3(0, 0.181, 0), Vector3(0, 0.064, 0), 0.45)
	# Rim flaps (one per lobe) and four broad ribbons on the diagonals.
	for k: int in 6:
		var th: float = TAU * float(k) / 6.0
		b.rig(_db_part(Vector3(sin(th), 0, -cos(th))), Vector3(sin(th), 0, -cos(th)) * 0.168 + Vector3(0, -0.004, 0))
		_bell_flap(b, th, band)
	for k: int in 4:
		var th: float = TAU * (float(k) + 0.5) / 4.0
		var d := Vector3(sin(th), 0, -cos(th))
		b.rig(_db_part(d), d * 0.168 + Vector3(0, -0.004, 0))
		_bell_ribbon(b, th, d, Vector3(cos(th), 0, sin(th)), k)
	return b.commit()


## Which rig part pulses a flap or ribbon hanging toward d: front / back legs, side wings.
static func _db_part(d: Vector3) -> int:
	if d.z < -0.5:
		return M.LEG_FL
	if d.z > 0.5:
		return M.LEG_BL
	return M.WING_R if d.x > 0.0 else M.WING_L


## One rim flap: a rounded lobe on the arc th +- 30 deg carrying the bell's flare down ~4 cm,
## lighter and glossier toward its edge.
static func _bell_flap(b: FaunaMesh, th: float, col: Color) -> void:
	var rings: Array = []
	var cols: Array = []
	for s: float in [0.0, 0.25, 0.5, 0.75, 0.94]:
		var half: float = deg_to_rad(30.5) * sqrt(maxf(1.0 - s * s, 0.0))
		var rad: float = 0.171 + 0.012 * s - 0.004 * s * s
		var y: float = -0.002 - 0.044 * s
		var th_k: float = 0.0012 + 0.0028 * (1.0 - s)
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for q: int in 6:
			# 0..2 along the outer face, 3..5 back along the inner face.
			var f: float = -1.0 + float(q if q < 3 else 5 - q)
			var a: float = th + half * f
			var rr: float = rad + (th_k if q < 3 else -th_k)
			r.append(Vector3(sin(a) * rr, y, -cos(a) * rr))
			cc.append(col.darkened(0.06 * (1.0 - s)).lerp(Color(1, 1, 1, 0.3), s * 0.5))
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, Vector3.INF, Vector3(sin(th) * 0.183, -0.047, -cos(th) * 0.183), 0.6)


## One broad ribbon from inside the rim: it hangs down, bellies out a little, turns a quarter over
## and curls up and outward at its end like a shaving. Paler toward its end.
static func _bell_ribbon(b: FaunaMesh, th: float, d: Vector3, tg: Vector3, k: int) -> void:
	var rings: Array = []
	var cols: Array = []
	var n_st: int = 11
	var length: float = [0.25, 0.31, 0.27, 0.33][k % 4]
	var turn: float = 1.1 * (1.0 if k % 2 == 0 else -1.0)
	var c: Vector3 = d * 0.085 + Vector3(0, 0.01, 0)
	var beta: float = [0.5, -0.9, 1.1, -0.4][k % 4]  # each curls its own way
	var cd: Vector3 = d * cos(beta) + tg * sin(beta)
	var ds: float = length / float(n_st - 1)
	for i: int in n_st:
		var s: float = float(i) / float(n_st - 1)
		var a: float = 2.9 * pow(smoothstep(0.35, 1.0, s), 1.6)  # the curl: down, then out and up
		var dir: Vector3 = (Vector3.DOWN * cos(a) + cd * sin(a) + d * 0.16 * (1.0 - s)).normalized()
		var w: float = 0.036 * (1.0 - 0.45 * s) * (1.0 - smoothstep(0.86, 1.0, s) * 0.6)
		var tw: float = turn * s
		var side: Vector3 = (cd.cross(Vector3.UP)).normalized()
		var wa: Vector3 = side * cos(tw) + side.cross(dir).normalized() * sin(tw)
		var ta: Vector3 = wa.cross(dir).normalized()
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		var sway: Vector3 = side * 0.012 * sin(TAU * s * 0.9 + float(k) * 1.9) * s
		# A flat section: two faces and thin edges.
		for q: Array in [[-1.0, 0.0], [-0.55, 1.0], [0.55, 1.0], [1.0, 0.0], [0.55, -1.0], [-0.55, -1.0]]:
			r.append(c + sway + wa * float(q[0]) * w + ta * float(q[1]) * 0.0011)
			cc.append(Color(0.99, 0.97, 0.94, 0.9).lerp(Color(1, 1, 1, 0.6), s) if q[1] != 0.0 else Color(0.97, 0.9, 0.84, 0.9))
		rings.append(r)
		cols.append(cc)
		c += dir * ds
	var last: PackedVector3Array = rings[-1]
	_loft(b, rings, cols, Vector3.INF, (last[0] + last[3]) * 0.5, 0.5)


# --- Longback -----------------------------------------------------------------------------------

## Body stations: z, half width, height above / below the centre line, centre y. A blunt head with
## a raised crown, a shallow dip behind it, then a long low broad back tapering away.
const LB_BODY: Array = [[-3.44, 0.3, 0.13, 0.19, -0.34], [-3.3, 0.52, 0.27, 0.36, -0.31], [-3.08, 0.68, 0.39, 0.5, -0.29],
	[-2.78, 0.76, 0.47, 0.6, -0.27], [-2.45, 0.79, 0.46, 0.66, -0.26], [-2.15, 0.83, 0.41, 0.7, -0.25],
	[-1.75, 0.93, 0.49, 0.76, -0.23], [-1.25, 1.0, 0.54, 0.8, -0.22], [-0.6, 1.02, 0.55, 0.8, -0.22],
	[0.1, 0.97, 0.52, 0.76, -0.22], [0.8, 0.85, 0.46, 0.68, -0.23], [1.45, 0.68, 0.39, 0.56, -0.24],
	[2.05, 0.48, 0.32, 0.43, -0.25], [2.62, 0.32, 0.26, 0.3, -0.27]]
const LB_TAIL: Array = [[2.42, 0.35, 0.27, 0.31, -0.27], [2.62, 0.3, 0.24, 0.28, -0.27], [2.9, 0.22, 0.2, 0.22, -0.28],
	[3.15, 0.165, 0.145, 0.16, -0.29], [3.35, 0.12, 0.09, 0.1, -0.3], [3.47, 0.08, 0.05, 0.055, -0.3]]
## Plates on the back: [z, x, half width, half length, thickness]. A row down the spine, highest
## over the shoulders, and a few smaller ones on each shoulder ridge.
const LB_PLATES: Array = [[-2.0, 0.0, 0.42, 0.34, 0.05], [-1.44, 0.0, 0.6, 0.42, 0.062], [-0.8, 0.0, 0.68, 0.45, 0.066],
	[-0.14, 0.0, 0.67, 0.45, 0.064], [0.5, 0.0, 0.6, 0.42, 0.058], [1.08, 0.0, 0.48, 0.37, 0.05], [1.58, 0.0, 0.35, 0.31, 0.042],
	[1.98, 0.0, 0.23, 0.24, 0.034]]


## [wildlife] Longback: one big calm animal of the open sea, kin to the mossback. A long, low,
## broad back carrying a row of soft rounded plates that overlap like shingles down the spine and a
## few smaller ones on each shoulder, flecked with moss and pale barnacles; a broad blunt head with a
## raised crown, two nostril slits on top and small eyes low on the sides, paddle flippers, a slim
## tail stock and broad rounded flukes with a soft notch. Dark slate coat over a paler belly, a wet
## sheen. Built to read as a partial silhouette at the water line: head crown, a dip, then the long
## plated back.
static func longback() -> Mesh:
	var b := FaunaMesh.new()
	b.vary = 0.1
	b.vary_scale = 2.8
	b.rig(M.BODY)
	var rings: Array = []
	var cols: Array = []
	for s: Array in LB_BODY:
		var rc: Array = _lb_ring(s, 32)
		rings.append(rc[0])
		cols.append(rc[1])
	_loft(b, rings, cols, Vector3(0, -0.34, -3.5), Vector3(0, -0.27, 2.68), 0.3)
	for k: int in LB_PLATES.size():
		var p: Array = LB_PLATES[k]
		_lb_plate(b, float(p[0]), float(p[1]), float(p[2]), float(p[3]), float(p[4]), 14, float(k) * 1.7)
	# Nostril slits on the crown of the head; small eyes low on the sides.
	for x: float in [-1.0, 1.0]:
		var zn: float = -2.98
		b.ell(Vector3(0.085 * x, _lb_top(zn) - 0.05, zn), Vector3(0.03, 0.012, 0.07), Color(0.1, 0.1, 0.11), 0.0, Vector3(0, 14 * x, 0), 6, 2, 0.6)
		b.ell(Vector3(0.73 * x, -0.37, -2.74), Vector3(0.05, 0.06, 0.06), Color(0.62, 0.62, 0.6), 0.6, Vector3(0, 80 * x, 0), 7, 3)
		_eye(b, Vector3(0.765 * x, -0.365, -2.75), 0.04, 80.0 * x)
		# Paddle flippers, swept back and drooping.
		b.ell(Vector3(1.06 * x, -0.66, -1.62), Vector3(0.46, 0.05, 0.2), Color(0.9, 0.9, 0.89), 0.9, Vector3(0, -28 * x, -24 * x), 10, 5, 0.25)
	# Tail stock and flukes: HIND, turning about X at the stock (flukes beat or lift).
	b.rig(M.HIND, Vector3(0, -0.27, 2.5))
	rings = []
	cols = []
	for s: Array in LB_TAIL:
		var rc: Array = _lb_ring(s, 20)
		rings.append(rc[0])
		cols.append(rc[1])
	_loft(b, rings, cols, Vector3.INF, Vector3(0, -0.3, 3.53), 0.3)
	# Broad rounded flukes: round tips, a convex trailing edge on each lobe, a soft notch.
	var ws: Array = [-0.985, -0.94, -0.87, -0.77, -0.64, -0.5, -0.34, -0.18, -0.06, 0.0, 0.06, 0.18, 0.34, 0.5, 0.64, 0.77, 0.87, 0.94, 0.985]
	rings = []
	cols = []
	for w: float in ws:
		var aw: float = absf(w)
		var z_le: float = 3.1 + 0.42 * pow(aw, 1.8)
		var ch: float = 0.64 * pow(maxf(1.0 - pow(aw, 3.0), 0.0), 0.5) - 0.1 * exp(-pow(aw / 0.09, 2.0))
		var y: float = -0.3 + 0.04 * aw * aw
		var ring: PackedVector3Array = _foil(LB_FLUKE * w, y, z_le + (0.64 - ch) * 0.25 * aw, ch, maxf(0.085 * ch / 0.5, 0.012), 0.0)
		var cc := PackedColorArray()
		for k: int in 10:
			var up: bool = k > 0 and k < 5
			var c := Color(0.9, 0.9, 0.89, 1.0) if up else Color(0.7, 0.69, 0.66, 0.45)
			cc.append(c.darkened(0.15 * smoothstep(0.85, 1.0, _foil_s(k))))
		rings.append(ring)
		cols.append(cc)
	var r0: PackedVector3Array = rings[0]
	var r1: PackedVector3Array = rings[-1]
	_loft(b, rings, cols, (r0[0] + r0[5]) * 0.5 - Vector3(0.014, 0, 0), (r1[0] + r1[5]) * 0.5 + Vector3(0.014, 0, 0), 0.25)
	return b.commit()


const LB_FLUKE: float = 1.42  # half span of the flukes


## One soft plate lying on the back: centre (z0, x0), half width a, half length c, thickness t. Its
## rear edge stands a little proud so the row overlaps like shingles; the edge tucks into the skin.
## Faint moss and pale barnacle flecks in the vertex colours, a wet sheen.
static func _lb_plate(b: FaunaMesh, z0: float, x0: float, a: float, c: float, t: float, nc: int, seed: float) -> void:
	var rings: Array = []
	var cols: Array = []
	var base := Color(0.88, 0.87, 0.84, 0.9)
	var edge := Color(0.66, 0.65, 0.63, 0.95)
	var moss := Color(0.56, 0.6, 0.36, 0.3)
	var barn := Color(0.88, 0.86, 0.8, 0.25)
	for f: float in [1.0, 0.92, 0.72, 0.46, 0.2]:
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			var lz: float = -cos(th) * c * f
			var x: float = x0 + sin(th) * a * f
			var z: float = z0 + lz
			var h: float = -0.025 if f > 0.99 else t * (0.3 + 0.7 * sqrt(maxf(1.0 - f * f, 0.0))) + 0.035 * (lz / c) * f
			r.append(Vector3(x, _lb_surface_y(z, x) + h, z))
			var col: Color = base.lerp(edge, smoothstep(0.75, 0.95, f))
			col = col.lerp(moss, smoothstep(0.3, 0.8, _noise2(x * 7.0 + seed, z * 6.0 - seed)) * 0.8)
			col = col.lerp(barn, smoothstep(0.5, 0.8, _noise2(z * 13.0 + seed * 2.0, x * 15.0)) * 0.9)
			cc.append(col)
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, Vector3.INF, Vector3(x0, _lb_surface_y(z0, x0) + t + 0.004, z0 + c * 0.1), 0.35)


## Height of the back's skin at (z, x) (the upper half of the section).
static func _lb_surface_y(z: float, x: float) -> float:
	var s: Array = _lb_station(z)
	var ax: float = minf(absf(x), float(s[1]) * 0.98)
	var lo: float = -0.72
	var hi: float = 0.0
	for k: int in 14:
		var mid: float = (lo + hi) * 0.5
		if _lb_eval(s, mid).x > ax:
			lo = mid
		else:
			hi = mid
	return _lb_eval(s, (lo + hi) * 0.5).y


## Height of the spine (keel crest) at z.
static func _lb_top(z: float) -> float:
	var s: Array = _lb_station(z)
	return float(s[4]) + float(s[2]) + 0.055


## Body station interpolated at z.
static func _lb_station(z: float) -> Array:
	for i: int in LB_BODY.size() - 1:
		var a: Array = LB_BODY[i]
		var c: Array = LB_BODY[i + 1]
		if z <= float(c[0]) or i == LB_BODY.size() - 2:
			var t: float = clampf((z - float(a[0])) / (float(c[0]) - float(a[0])), 0.0, 1.0)
			var out: Array = []
			for q: int in 5:
				out.append(lerpf(float(a[q]), float(c[q]), t))
			return out
	return LB_BODY[0]


## A point on the body at z, around-parameter u (-1..1, 0 = top of the back, +-1 = belly).
static func _lb_point(z: float, u: float) -> Vector3:
	return _lb_eval(_lb_station(z), u)


static func _lb_eval(s: Array, u: float) -> Vector3:
	var w: float = float(s[1])
	var a: float = PI * 0.5 + PI * (0.55 * u + 0.45 * u * u * u)
	var ca: float = cos(a)
	var sa: float = sin(a)
	var e: float = 2.0 / (2.4 if sa > 0.0 else 2.0)
	var x: float = w * signf(ca) * pow(absf(ca), e)
	var y: float = float(s[4]) + (float(s[2]) if sa > 0.0 else float(s[3])) * signf(sa) * pow(absf(sa), e)
	if sa > 0.0:
		var up: float = pow(sa, 1.5)
		y += up * (0.055 * exp(-pow(x / 0.16, 2.0)) + 0.022 * exp(-pow((absf(x) - 0.52 * w) / 0.11, 2.0)))
	return Vector3(x, y, float(s[0]))


## One body ring: a squarish-topped section with a soft keel and two shoulder ridges, coat above,
## pale below. Points crowd toward the top, where the silhouette and the ridges are.
static func _lb_ring(s: Array, nc: int) -> Array:
	var r := PackedVector3Array()
	var cc := PackedColorArray()
	var top := Color(0.94, 0.94, 0.94, 1.0)
	var belly := Color(0.74, 0.73, 0.7, 0.32)
	for k: int in nc:
		var u: float = -1.0 + 2.0 * float(k) / float(nc)
		var p: Vector3 = _lb_eval(s, u)
		r.append(p)
		var sa: float = sin(PI * 0.5 + PI * (0.55 * u + 0.45 * u * u * u))
		cc.append(belly.lerp(top, smoothstep(-0.55, 0.15, sa)))
	return [r, cc]
