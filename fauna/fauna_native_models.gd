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
			var pc := Vector3(0.006 * x + 0.03 * x * pow(s, 1.3), y0 + 0.006 - 0.045 * pow(s, 1.6), 0.2 + 0.74 * s)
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
		_loft(b, rings, cols, Vector3.INF, Vector3(0.036 * x, y0 + 0.006 - 0.045, 0.2 + 0.745))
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


# --- Mossback -----------------------------------------------------------------------------------

## [wildlife] Mossback: a low leathery dome with a soft scalloped skirt and a thick lumpy cushion of
## moss on top that hangs down the sides in tongues (the coat tints the moss), a broad blunt head
## with small ear nubs that peeks out under the raised front edge, four stubby legs and a tail nub. Tucked: the dome sits on the ground, a dark gap where the head went in and
## four toes showing under the skirt.
static func mossback(tuck: bool) -> Mesh:
	var b := FaunaMesh.new()
	b.vary = 0.08
	b.vary_scale = 34.0
	var skin := Color(0.5, 0.46, 0.39)
	var shell := Color(0.43, 0.37, 0.29, 0.0)
	var ring_c := Color(0.36, 0.31, 0.25, 0.0)
	var rim := Color(0.52, 0.46, 0.36, 0.0)
	var plastron := Color(0.56, 0.5, 0.4, 0.0)
	var moss := Color(0.98, 0.98, 0.95, 1.0)
	var ry: float = 0.07 if not tuck else 0.02
	var rx: float = 0.158 if not tuck else 0.164
	var rz: float = 0.2 if not tuck else 0.204
	var hh: float = 0.094 if not tuck else 0.1
	var nc: int = 28
	var scallops: float = 7.0
	var phis: Array = [0.2, 0.46, 0.72, 0.96, 1.18, 1.36, 1.48, 1.57]
	var rings: Array = []
	var cols: Array = []
	b.rig(M.BODY)
	for phi: float in phis:
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		var rr: float = pow(sin(phi), 0.7)
		var h: float = cos(phi)
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			var d := Vector3(sin(th), 0, -cos(th))
			var notch: float = 0.026 * pow(maxf(cos(th), 0.0), 5.0) + 0.006 * pow(maxf(-cos(th), 0.0), 4.0)
			var p := Vector3(d.x * rx * rr, ry + hh * h + notch * (1.0 - h), d.z * rz * rr)
			# Moss: thick on top, hanging down the flanks in soft tongues, thin over the head.
			var nz: float = _noise2(th * 3.0 + 1.3, phi * 4.0) + 0.5 * sin(th * 7.0 + 0.4)
			var m: float = smoothstep(0.2, 0.36, h + 0.1 * nz - 0.12 * pow(maxf(cos(th), 0.0), 3.0))
			var lump: float = _noise2(p.x * 42.0 + 2.0, p.z * 38.0) * 0.75 + 0.25 * sin(p.x * 95.0 + p.z * 70.0)  # lumps fixed in the plan, not radial
			var nrm := Vector3(d.x * sin(phi) / rx, cos(phi) / hh, d.z * sin(phi) / rz).normalized()
			p += nrm * m * (0.014 + 0.009 * lump)
			var growth: float = pow(0.5 + 0.5 * cos(phi * 26.0), 4.0) * smoothstep(0.9, 1.3, phi)  # growth rings
			var sc: Color = shell.lerp(ring_c, growth * 0.7).lerp(rim, smoothstep(1.4, 1.57, phi))
			var mc: Color = moss.darkened(0.1 - 0.1 * lump).darkened(0.22 * (1.0 - smoothstep(0.24, 0.5, h + 0.1 * nz)))
			cc.append(sc.lerp(mc, m))
			r.append(p)
		rings.append(r)
		cols.append(cc)
	# Scalloped skirt curling under to a flat plastron.
	for lip: Array in [[1.05, -0.006, 1.0, rim], [1.0, -0.018, 0.5, rim.darkened(0.12)], [0.6, -0.025, 0.0, plastron]]:
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			var notch: float = 0.026 * pow(maxf(cos(th), 0.0), 5.0) + 0.006 * pow(maxf(-cos(th), 0.0), 4.0)
			var sc: float = float(lip[0]) * (1.0 + float(lip[2]) * 0.022 * cos(th * scallops))
			r.append(Vector3(sin(th) * rx * sc, ry + notch * 0.9 + float(lip[1]) - float(lip[2]) * 0.004 * cos(th * scallops), -cos(th) * rz * sc))
			cc.append(lip[3])
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, Vector3(0, ry + hh + 0.02, 0), Vector3(0, ry - 0.026, 0), 0.0)
	if tuck:
		# Head and legs drawn in: a shadowed gap under the front edge, toes under the skirt.
		b.ell(Vector3(0, 0.028, -0.184), Vector3(0.045, 0.02, 0.022), skin.darkened(0.55), 0.0, Vector3.ZERO, 8, 4)
		b.ell(Vector3(0, 0.022, -0.197), Vector3(0.026, 0.015, 0.013), skin.darkened(0.2), 0.0, Vector3.ZERO, 8, 4)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				b.ell(Vector3(0.126 * x, 0.008, 0.124 * z), Vector3(0.022, 0.01, 0.02), skin.darkened(0.15), 0.0, Vector3(0, 40 * x * z, 0), 8, 3)
		return b.commit()
	# Legs: short thick columns on broad round feet, hips hidden under the skirt.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var hip := Vector3(0.096 * x, 0.07, 0.104 * z)
			var foot := Vector3(0.116 * x, 0.015, 0.112 * z)
			var part: int = (M.LEG_FL if x < 0.0 else M.LEG_FR) if z < 0.0 else (M.LEG_BL if x < 0.0 else M.LEG_BR)
			b.rig(part, hip)
			b.limb(hip, foot + Vector3(0, 0.008, 0), 0.031, 0.027, skin, 0.0, 8, false)
			b.ell(foot, Vector3(0.032, 0.016, 0.034), skin.darkened(0.1), 0.0, Vector3.ZERO, 7, 3)
	b.rig(M.BODY)
	b.cone(Vector3(0, 0.058, 0.18), Vector3(0, 0.04, 0.236), 0.019, skin, 0.0, 6)
	# Head: broad and blunt, small ear nubs; pivots at the neck so a head pitch dips it to graze.
	b.rig(M.HEAD, Vector3(0, 0.08, -0.13))
	b.limb(Vector3(0, 0.08, -0.12), Vector3(0, 0.088, -0.2), 0.034, 0.031, skin, 0.0, 8, false)
	b.ell(Vector3(0, 0.094, -0.224), Vector3(0.05, 0.035, 0.045), skin, 0.0, Vector3(-6, 0, 0), 10, 5)
	b.ell(Vector3(0, 0.083, -0.256), Vector3(0.038, 0.024, 0.026), skin.lightened(0.08), 0.0, Vector3.ZERO, 8, 4)
	b.ell(Vector3(0, 0.07, -0.236), Vector3(0.03, 0.014, 0.026), skin.lightened(0.14), 0.0, Vector3.ZERO, 6, 3)  # pale chin
	for x: float in [-1.0, 1.0]:
		_eye(b, Vector3(0.039 * x, 0.102, -0.238), 0.0056, 64.0 * x)
		b.ell(Vector3(0.036 * x, 0.118, -0.206), Vector3(0.011, 0.009, 0.007), skin.darkened(0.1), 0.0, Vector3(0, 30 * x, -25 * x), 6, 3)  # ear nub
	return b.commit()


# --- Sand Skipper -------------------------------------------------------------------------------

## [wildlife] Sand Skipper: a flat lens of a carapace, sand-coloured with soft darker mottling and
## a paler rim, six thin legs splayed out sideways close to the sand (two tripods), two short eye
## stalks at the front with glossy dark eyes. Coat on the carapace and legs.
static func skipper() -> Mesh:
	var b := FaunaMesh.new()
	b.vary = 0.05
	b.vary_scale = 120.0
	var sand := Color(0.97, 0.96, 0.93, 1.0)
	var under := Color(0.88, 0.84, 0.76, 0.3)
	var leg_c := Color(0.86, 0.83, 0.78)
	b.rig(M.BODY)
	# Carapace: rings out from the crown (plan radius fraction, height), over the rim to the belly.
	var prof: Array = [[0.2, 0.0335], [0.45, 0.0325], [0.68, 0.03], [0.86, 0.026], [0.96, 0.021], [1.0, 0.016], [0.95, 0.012], [0.6, 0.01]]
	var rings: Array = []
	var cols: Array = []
	var nc: int = 22
	for i: int in prof.size():
		var rho: float = float(prof[i][0])
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			var notch: float = 1.0 - 0.07 * pow(maxf(cos(th), 0.0), 8.0)  # a shallow notch at the front for the eyes
			var p := Vector3(sin(th) * 0.05 * rho * notch, float(prof[i][1]), -cos(th) * 0.058 * rho * notch + 0.003)
			r.append(p)
			var mot: float = 0.5 + 0.5 * _noise2(p.x * 90.0 + 1.0, p.z * 80.0)
			var c: Color = sand.darkened(0.11 * mot * smoothstep(0.3, 0.6, rho) * (1.0 - smoothstep(0.8, 0.95, rho)))
			c = c.lerp(sand.lightened(0.04), smoothstep(0.85, 1.0, rho) * 0.6)
			cc.append(under if i >= 6 else c)
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, Vector3(0, 0.034, 0.003), Vector3(0, 0.01, 0.003), 0.3)
	# Legs: [hip z, knee dz, foot dz, part left, part right]; tripod A = L1 R2 L3, B = R1 L2 R3.
	var legs: Array = [[-0.03, -0.012, -0.03, M.LEG_FL, M.LEG_FR], [-0.004, 0.0, 0.002, M.FRONT, M.HIND],
		[0.024, 0.014, 0.034, M.LEG_BR, M.LEG_BL]]
	for l: Array in legs:
		for x: float in [-1.0, 1.0]:
			var z: float = float(l[0])
			var hip := Vector3(0.04 * x, 0.016, z)
			var knee := Vector3(0.068 * x, 0.03, z + float(l[1]))
			var foot := Vector3(0.092 * x, 0.002, z + float(l[2]))
			b.rig(int(l[3]) if x < 0.0 else int(l[4]), hip + Vector3(0, 0.015, 0))
			b.limb(hip, knee, 0.0034, 0.0026, leg_c, 0.7, 4, false)
			b.limb(knee - (knee - hip).normalized() * 0.002, foot, 0.0026, 0.0011, leg_c.darkened(0.1), 0.7, 4, false)
	# Eye stalks (HEAD turns them).
	b.rig(M.HEAD, Vector3(0, 0.03, -0.045))
	for x: float in [-1.0, 1.0]:
		var base := Vector3(0.011 * x, 0.027, -0.046)
		var top := Vector3(0.016 * x, 0.05, -0.051)
		b.limb(base, top, 0.0034, 0.0024, sand.darkened(0.04), 1.0, 5, false)
		b.ell(top + Vector3(0, 0.0025, -0.0005), Vector3(0.0034, 0.0042, 0.0034), Color(0.07, 0.055, 0.045), 0.0, Vector3.ZERO, 6, 4, 1.0)
	return b.commit()


# --- Driftbell ----------------------------------------------------------------------------------

## [wildlife] Driftbell: a soft pale bell with six rounded lobes running from crown to rim (from above
## a six-petalled disc), a small rounded crown, a darker inner face, six margin flaps and six
## twisting ribbons trailing under them. Flaps and ribbons are hinged on the rim (front / back on the
## leg parts, sides on the wing parts) so they pulse.
static func driftbell() -> Mesh:
	var b := FaunaMesh.new()
	b.vary = 0.025
	b.vary_scale = 30.0
	var nc: int = 30
	var ribs: float = 6.0
	var outer: Array = [[0.03, 0.15], [0.066, 0.143], [0.1, 0.127], [0.128, 0.102], [0.148, 0.072], [0.158, 0.05], [0.165, 0.03], [0.171, 0.012], [0.178, -0.002]]
	var inner: Array = [[0.172, -0.012], [0.154, -0.004], [0.124, 0.03], [0.07, 0.06]]
	var rings: Array = []
	var cols: Array = []
	var crown := Color(0.86, 0.85, 0.82, 1.0)
	var skin := Color(0.98, 0.98, 0.97, 1.0)
	var inside := Color(0.8, 0.79, 0.77, 1.0)
	var band := Color(0.9, 0.84, 0.74, 1.0)
	b.rig(M.BODY)
	for i: int in outer.size():
		var t: float = float(i) / float(outer.size() - 1)
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			var lobe: float = pow(0.5 + 0.5 * cos(th * ribs), 0.7)
			var amp: float = 0.11 * smoothstep(0.0, 0.3, t) * (1.0 - 0.55 * t)
			var rad: float = float(outer[i][0]) * (1.0 - amp + amp * lobe)
			r.append(Vector3(sin(th) * rad, float(outer[i][1]) - 0.008 * (1.0 - lobe) * smoothstep(0.0, 0.4, t), -cos(th) * rad))
			var c: Color = crown.lerp(skin, smoothstep(0.1, 0.45, t)).darkened(0.24 * (1.0 - lobe) * smoothstep(0.1, 0.5, t))
			c = c.lerp(band, 0.4 * (1.0 - smoothstep(0.0, 0.22, absf(t - 0.7))))  # a soft warm zone above the rim
			cc.append(c.darkened(0.06 * smoothstep(0.85, 1.0, t)))
		rings.append(r)
		cols.append(cc)
	for i: int in inner.size():
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for j: int in nc:
			var th: float = TAU * j / float(nc)
			r.append(Vector3(sin(th) * float(inner[i][0]), float(inner[i][1]), -cos(th) * float(inner[i][0])))
			cc.append(skin.darkened(0.1) if i == 0 else inside)
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, Vector3(0, 0.152, 0), Vector3(0, 0.07, 0), 0.4)
	b.ell(Vector3(0, 0.152, 0), Vector3(0.022, 0.011, 0.022), crown.darkened(0.05), 1.0, Vector3.ZERO, 8, 4, 0.4)
	# Margin flaps and ribbons, one of each per lobe.
	for k: int in 6:
		var th: float = TAU * float(k) / 6.0
		var d := Vector3(sin(th), 0, -cos(th))
		var tg := Vector3(cos(th), 0, sin(th))
		var part: int = M.LEG_FL
		if d.z > 0.5:
			part = M.LEG_BL
		elif d.x > 0.5:
			part = M.WING_R
		elif d.x < -0.5:
			part = M.WING_L
		var hinge: Vector3 = d * 0.168 + Vector3(0, -0.004, 0)
		b.rig(part, hinge)
		_bell_flap(b, th, skin.darkened(0.07))
		_bell_ribbon(b, th, d, tg, k)
	return b.commit()


## One margin flap: a curved slab on the arc th +- 28 deg, carrying the bell's flare down ~4 cm.
static func _bell_flap(b: FaunaMesh, th: float, col: Color) -> void:
	var rings: Array = []
	var cols: Array = []
	var n_st: int = 4
	for i: int in n_st:
		var s: float = float(i) / float(n_st - 1)
		var half: float = deg_to_rad(29.0) * (1.0 - 0.55 * s * s)
		var rad: float = 0.171 + 0.01 * s - 0.004 * s * s
		var y: float = -0.002 - 0.042 * s
		var th_k: float = 0.0012 + 0.003 * (1.0 - s)
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for q: int in 8:
			# 0..3 along the outer face, 4..7 back along the inner face.
			var f: float = -1.0 + 2.0 * float(q if q < 4 else 7 - q) / 3.0
			var a: float = th + half * f
			var rr: float = rad + (th_k if q < 4 else -th_k)
			r.append(Vector3(sin(a) * rr, y, -cos(a) * rr))
			cc.append(col.lerp(Color(0.96, 0.96, 0.95, 1.0), s * 0.6))
		rings.append(r)
		cols.append(cc)
	_loft(b, rings, cols, Vector3.INF, Vector3(sin(th) * 0.178, -0.05, -cos(th) * 0.178), 0.3)


## One trailing ribbon from under a flap: a thin strip that bellies out a little, waves gently,
## turns half over along its length (so it reads as a ribbon, not a tentacle) and trails back,
## paler toward its end.
static func _bell_ribbon(b: FaunaMesh, th: float, d: Vector3, tg: Vector3, k: int) -> void:
	var rings: Array = []
	var cols: Array = []
	var n_st: int = 8
	var length: float = 0.16 + 0.03 * float((k * 7) % 3)
	var turn: float = 2.2 * (1.0 if k % 2 == 0 else -1.0)
	for i: int in n_st:
		var s: float = float(i) / float(n_st - 1) * 0.98
		var c: Vector3 = d * (0.156 + 0.018 * sin(PI * s * 0.8)) + tg * (0.012 * sin(TAU * s * 1.1 + float(k) * 1.7) * s)
		c += Vector3(0, -0.018 - length * s, 0.03 * s * s)
		var w: float = 0.02 * (1.0 - 0.45 * s)
		var tw: float = turn * s
		var wa: Vector3 = tg * cos(tw) + d * sin(tw)
		var ta: Vector3 = d * cos(tw) - tg * sin(tw)
		var r := PackedVector3Array()
		var cc := PackedColorArray()
		for q: int in 4:
			var a: float = TAU * q / 4.0
			r.append(c + wa * cos(a) * w + ta * sin(a) * 0.0016)
			cc.append(Color(0.86, 0.86, 0.85, 1.0).lerp(Color(1, 1, 1, 1), s))
		rings.append(r)
		cols.append(cc)
	var tip: Vector3 = d * 0.156 + Vector3(0, -0.018 - length, 0.03)
	_loft(b, rings, cols, Vector3.INF, tip, 0.2)


# --- Longback -----------------------------------------------------------------------------------

## Body stations: z, half width, height above / below the centre line, centre y. A blunt head with
## a raised crown, a shallow dip behind it, the back highest over the shoulders and tapering away.
const LB_BODY: Array = [[-3.44, 0.3, 0.13, 0.19, -0.34], [-3.3, 0.52, 0.27, 0.36, -0.31], [-3.08, 0.68, 0.39, 0.5, -0.29],
	[-2.78, 0.76, 0.47, 0.6, -0.27], [-2.45, 0.78, 0.47, 0.66, -0.26], [-2.15, 0.79, 0.41, 0.7, -0.25],
	[-1.75, 0.86, 0.53, 0.76, -0.23], [-1.25, 0.92, 0.61, 0.8, -0.22], [-0.6, 0.93, 0.61, 0.8, -0.22],
	[0.1, 0.88, 0.57, 0.76, -0.22], [0.8, 0.77, 0.5, 0.68, -0.23], [1.45, 0.62, 0.42, 0.56, -0.24],
	[2.05, 0.45, 0.34, 0.43, -0.25], [2.62, 0.31, 0.26, 0.3, -0.27]]
const LB_TAIL: Array = [[2.42, 0.34, 0.27, 0.31, -0.27], [2.62, 0.295, 0.24, 0.28, -0.27], [2.9, 0.22, 0.2, 0.22, -0.28],
	[3.15, 0.165, 0.145, 0.16, -0.29], [3.35, 0.12, 0.09, 0.1, -0.3], [3.47, 0.08, 0.05, 0.055, -0.3]]


## [wildlife] Longback: a long low back with a soft keel and two faint shoulder ridges, a row of
## rounded knobs down the spine, pale lichen spots, a broad blunt head with a raised crown, two
## nostril slits on top and small eyes low on the sides, paddle flippers, a slim tail stock and broad
## swept flukes with a notch. Dark slate coat over a paler belly, a wet sheen. Built to read as a
## partial silhouette at the water line: head crown, a dip, then the long knobbed back.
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
	# Knobs down the spine, biggest over the shoulders.
	for k: int in 10:
		var z: float = -1.85 + k * 0.45
		var f: float = lerpf(0.75, 1.0, clampf((z + 1.85) / 0.7, 0.0, 1.0)) * lerpf(1.0, 0.5, clampf((z + 1.1) / 3.3, 0.0, 1.0))
		b.ell(Vector3(0, _lb_top(z) - 0.03 * f, z), Vector3(0.12, 0.075, 0.15) * f, Color(0.9, 0.89, 0.86), 0.82, Vector3.ZERO, 8, 4, 0.2)
	# Pale lichen spots on the back and upper flanks.
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for k: int in 8:
		var z: float = rng.randf_range(-2.6, 1.8)
		var u: float = rng.randf_range(0.06, 0.32) * (1.0 if k % 2 == 0 else -1.0)
		var p: Vector3 = _lb_point(z, u)
		var n: Vector3 = (_lb_point(z, u + 0.01) - _lb_point(z, u - 0.01)).cross(_lb_point(z + 0.05, u) - _lb_point(z - 0.05, u)).normalized()
		if n.y < 0.0:
			n = -n
		var tx: Vector3 = n.cross(Vector3.FORWARD).normalized()
		var tz: Vector3 = tx.cross(n)
		var sz: float = rng.randf_range(0.04, 0.09)
		b.add(FaunaMesh._sphere(6, 3), Transform3D(Basis(tx * sz * 0.8, n * 0.008, tz * sz), p), Color(0.64, 0.63, 0.6), 0.6, 0.0)
	# Nostril slits on the crown of the head; small eyes low on the sides.
	for x: float in [-1.0, 1.0]:
		var zn: float = -2.98
		b.ell(Vector3(0.085 * x, _lb_top(zn) - 0.05, zn), Vector3(0.03, 0.012, 0.07), Color(0.1, 0.1, 0.11), 0.0, Vector3(0, 14 * x, 0), 6, 3, 0.6)
		b.ell(Vector3(0.73 * x, -0.37, -2.74), Vector3(0.05, 0.06, 0.06), Color(0.62, 0.62, 0.6), 0.6, Vector3(0, 80 * x, 0), 8, 4)
		_eye(b, Vector3(0.765 * x, -0.365, -2.75), 0.04, 80.0 * x)
		# Paddle flippers, swept back and drooping.
		b.ell(Vector3(1.0 * x, -0.66, -1.62), Vector3(0.44, 0.05, 0.19), Color(0.9, 0.9, 0.89), 0.9, Vector3(0, -28 * x, -24 * x), 10, 5, 0.25)
	# Tail stock and flukes: HIND, turning about X at the stock (flukes beat or lift).
	b.rig(M.HIND, Vector3(0, -0.27, 2.5))
	rings = []
	cols = []
	for s: Array in LB_TAIL:
		var rc: Array = _lb_ring(s, 20)
		rings.append(rc[0])
		cols.append(rc[1])
	_loft(b, rings, cols, Vector3.INF, Vector3(0, -0.3, 3.53), 0.3)
	var ws: Array = [-0.985, -0.95, -0.89, -0.8, -0.68, -0.54, -0.38, -0.2, -0.07, 0.0, 0.07, 0.2, 0.38, 0.54, 0.68, 0.8, 0.89, 0.95, 0.985]
	rings = []
	cols = []
	for w: float in ws:
		var aw: float = absf(w)
		var z_le: float = 3.12 + 0.56 * pow(aw, 1.6)
		var ch: float = 0.5 * pow(maxf(1.0 - pow(aw, 2.5), 0.0), 0.6) - 0.09 * exp(-pow(aw / 0.09, 2.0))
		var y: float = -0.3 + 0.05 * aw * aw
		var ring: PackedVector3Array = _foil(1.22 * w, y, z_le, ch, maxf(0.085 * ch / 0.5, 0.01), 0.0)
		var cc := PackedColorArray()
		for k: int in 10:
			var up: bool = k > 0 and k < 5
			var c := Color(0.9, 0.9, 0.89, 1.0) if up else Color(0.7, 0.69, 0.66, 0.45)
			cc.append(c.darkened(0.15 * smoothstep(0.85, 1.0, _foil_s(k))))
		rings.append(ring)
		cols.append(cc)
	_loft(b, rings, cols, Vector3(-1.225, -0.25, 3.74), Vector3(1.225, -0.25, 3.74), 0.25)
	return b.commit()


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
