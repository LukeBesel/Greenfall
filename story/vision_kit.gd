class_name VisionKit
extends RefCounted
## Parts for the visions on the old TVs (story/vision_scenes.gd): smooth bodies built from rings,
## fern crowns, kelp, ground, light shafts. All made in code when a vision is tuned in and freed
## with it; nothing here is loaded before that.

const BEAST := "res://art/shaders/vision_beast.gdshader"
const GROUND := "res://art/shaders/vision_ground.gdshader"
const SKY := "res://art/shaders/vision_sky.gdshader"
const SURFACE := "res://art/shaders/vision_surface.gdshader"
const SHAFT := "res://art/shaders/vision_shaft.gdshader"
const FROND := "res://art/shaders/vision_frond.gdshader"
const RIVER := "res://art/shaders/vision_river.gdshader"
const PUFF := "res://art/shaders/vision_puff.gdshader"


## A growing pile of triangles with everything the vision shaders read.
class Soup:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()

	func vert(p: Vector3, nrm: Vector3, col: Color, a: Vector2 = Vector2.ZERO, b: Vector2 = Vector2.ZERO) -> int:
		v.append(p)
		n.append(nrm)
		c.append(col)
		uv.append(a)
		uv2.append(b)
		return v.size() - 1

	func tri(a: int, b: int, d: int) -> void:
		idx.append(a)
		idx.append(b)
		idx.append(d)

	func mesh() -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

	## A smooth closed limb through rings of [centre, half width, half height (up), half height (down)].
	## `side` is the ring's width axis; belly paints the underside pale.
	func loft(rings: Array, side: Vector3, segs: int, limb: Vector2 = Vector2.ZERO, pivot: Vector2 = Vector2.ZERO, belly: float = 1.0, tone: Color = Color(0, 0, 1), painted: bool = false) -> void:
		var pts: Array[Vector3] = _through(rings)
		var count: int = pts.size()
		var first: int = v.size()
		var last_up := Vector3.ZERO
		for i: int in count:
			var r: Array = _ring(rings, float(i) / float(count - 1))
			var a: Vector3 = pts[maxi(i - 1, 0)]
			var b: Vector3 = pts[mini(i + 1, count - 1)]
			var along: Vector3 = (b - a).normalized()
			var up: Vector3 = along.cross(side).normalized()
			if (last_up.dot(up) < 0.0) if i > 0 else (up.y < -0.2 or (absf(up.y) <= 0.2 and up.z < 0.0)):
				up = -up  # the same way round all along, or the skin twists shut
			last_up = up
			for k: int in segs:
				var t: float = TAU * float(k) / float(segs)
				var cs: float = cos(t)
				var sn: float = sin(t)
				var hy: float = float(r[1]) if sn >= 0.0 else float(r[2])
				var off: Vector3 = side * cs * float(r[0]) + up * sn * hy
				var nr: Vector3 = (side * cs * hy + up * sn * float(r[0])).normalized()
				var col := tone
				if not painted:
					col = Color(smoothstep(-0.1, -0.75, sn) * belly, tone.g, tone.b * lerpf(0.72, 1.0, smoothstep(-0.8, 0.4, sn)))
				vert(pts[i] + off, nr, col, pivot, limb)
		for i: int in count - 1:
			for k: int in segs:
				var p0: int = first + i * segs + k
				var p1: int = first + i * segs + (k + 1) % segs
				_quad(p0, p1, p1 + segs, p0 + segs)
		for e: int in 2:  # rounded shut at both ends
			var at: int = 0 if e == 0 else count - 1
			var out: Vector3 = (pts[at] - pts[1 if e == 0 else count - 2]).normalized()
			var tip: int = vert(pts[at] + out * minf(float(_ring(rings, float(e))[0]), 0.5) * 0.5, out, c[first + at * segs], pivot, limb)
			for k: int in segs:
				var q0: int = first + at * segs + k
				var q1: int = first + at * segs + (k + 1) % segs
				_face(q0, q1, tip, out)

	func _quad(a: int, b: int, d: int, e: int) -> void:
		_face(a, b, d, n[a] + n[b] + n[d])
		_face(a, d, e, n[a] + n[d] + n[e])

	## Wound so that the front looks along `out`.
	func _face(a: int, b: int, d: int, out: Vector3) -> void:
		if (v[d] - v[a]).cross(v[b] - v[a]).dot(out) < 0.0:
			tri(a, d, b)
		else:
			tri(a, b, d)

	const SUB: int = 4

	func _through(rings: Array) -> Array[Vector3]:
		var out: Array[Vector3] = []
		var last: int = rings.size() - 1
		for i: int in last:
			for k: int in SUB:
				var t: float = float(k) / SUB
				var a: Vector3 = rings[maxi(i - 1, 0)][0]
				var b: Vector3 = rings[i][0]
				var d: Vector3 = rings[i + 1][0]
				var e: Vector3 = rings[mini(i + 2, last)][0]
				out.append(b.cubic_interpolate(d, a, e, t))
		out.append(rings[last][0])
		return out

	func _ring(rings: Array, u: float) -> Array:
		var last: int = rings.size() - 1
		var x: float = clampf(u, 0.0, 1.0) * last
		var i: int = mini(int(x), last - 1)
		var t: float = x - i
		var out: Array = []
		for k: int in 3:
			var a: float = _r(rings[maxi(i - 1, 0)], k)
			var b: float = _r(rings[i], k)
			var d: float = _r(rings[i + 1], k)
			var e: float = _r(rings[mini(i + 2, last)], k)
			out.append(maxf(cubic_interpolate(b, d, a, e, t), 0.004))
		return out

	func _r(ring: Array, k: int) -> float:
		return float(ring[mini(k + 1, ring.size() - 1)])

	## A flat, tapering fin from its root to its tip: stations of [centre, chord half length, thickness].
	func fin(stations: Array, belly: float, segs: int = 10) -> void:
		var first: int = v.size()
		var pts: Array[Vector3] = _through(stations)
		for i: int in pts.size():
			var r: Array = _ring(stations, float(i) / float(pts.size() - 1))
			for k: int in segs:
				var t: float = TAU * float(k) / float(segs)
				var z: float = cos(t) * float(r[0])
				var y: float = sin(t) * float(r[1]) * (0.55 + 0.45 * cos(t))
				var nn := Vector3(0, sin(t), cos(t) * float(r[1]) / maxf(float(r[0]), 0.01)).normalized()
				vert(pts[i] + Vector3(0, y, z), nn, Color(belly if sin(t) < -0.05 else 0.0, 0.25 * float(i) / pts.size(), 1.0))
		for i: int in pts.size() - 1:
			for k: int in segs:
				var p0: int = first + i * segs + k
				var p1: int = first + i * segs + (k + 1) % segs
				_quad(p0, p1, p1 + segs, p0 + segs)
		var tip: int = vert(pts[-1], (pts[-1] - pts[-2]).normalized(), Color(0, 0.3, 1))
		for k: int in segs:
			var q: int = first + (pts.size() - 1) * segs
			_face(q + k, q + (k + 1) % segs, tip, n[tip])


# --- Creatures -----------------------------------------------------------------------------

## A drifting giant of the warm sea, 20 m from brow to tail: a long calm body, two broad
## front fins it leans on like wings, two small ones behind, and a level tail.
static func drifter() -> ArrayMesh:
	var s := Soup.new()
	s.loft([
		[Vector3(0, 0.0, 10.0), 0.25, 0.2, 0.25],
		[Vector3(0, 0.05, 9.2), 1.05, 0.75, 0.8],
		[Vector3(0, 0.15, 7.4), 1.65, 1.25, 1.25],
		[Vector3(0, 0.2, 4.6), 2.05, 1.7, 1.65],
		[Vector3(0, 0.15, 1.2), 2.1, 1.75, 1.7],
		[Vector3(0, 0.0, -2.2), 1.6, 1.35, 1.2],
		[Vector3(0, -0.05, -5.4), 0.95, 0.85, 0.7],
		[Vector3(0, 0.0, -8.2), 0.45, 0.45, 0.4],
		[Vector3(0, 0.05, -10.2), 0.2, 0.18, 0.18],
	], Vector3.RIGHT, 22)
	for sd: float in [-1.0, 1.0]:
		s.fin([
			[Vector3(1.3 * sd, -0.45, 4.3), 1.7, 0.42],
			[Vector3(3.2 * sd, -0.6, 3.7), 1.65, 0.3],
			[Vector3(5.6 * sd, -0.7, 2.5), 1.35, 0.2],
			[Vector3(7.7 * sd, -0.72, 0.9), 0.9, 0.12],
			[Vector3(9.1 * sd, -0.7, -0.8), 0.3, 0.05],
		], 0.12)
		s.fin([
			[Vector3(0.8 * sd, -0.3, -3.6), 0.75, 0.2],
			[Vector3(1.9 * sd, -0.45, -4.3), 0.6, 0.12],
			[Vector3(2.9 * sd, -0.5, -5.2), 0.2, 0.04],
		], 0.4)
		s.fin([
			[Vector3(0.1 * sd, 0.05, -9.6), 0.75, 0.16],
			[Vector3(1.5 * sd, 0.08, -10.5), 0.62, 0.1],
			[Vector3(3.0 * sd, 0.1, -11.7), 0.18, 0.03],
		], 0.6)
	return s.mesh()


## One of the herd under the ferns, 5 m at the shoulder: high in front, a sloping back, a long
## neck carried forward, four column legs that bend at the knee.
static func grazer(young: bool = false) -> ArrayMesh:
	var s := Soup.new()
	var nk: float = 0.82 if young else 1.0
	s.loft([
		[Vector3(0, 2.3, -7.6), 0.05, 0.06, 0.06],
		[Vector3(0, 2.55, -6.0), 0.14, 0.17, 0.17],
		[Vector3(0, 3.0, -4.2), 0.32, 0.36, 0.36],
		[Vector3(0, 3.5, -2.7), 0.8, 0.75, 0.75],
		[Vector3(0, 3.75, -1.2), 1.12, 1.05, 1.15],
		[Vector3(0, 4.05, 0.4), 1.18, 1.15, 1.35],
		[Vector3(0, 4.5, 1.9), 0.98, 1.05, 1.2],
		[Vector3(0, 5.15, 3.0), 0.6, 0.72, 0.8],
		[Vector3(0, 6.1 * nk, 4.0), 0.36, 0.45, 0.48],
		[Vector3(0, 7.2 * nk, 4.75), 0.27, 0.33, 0.34],
		[Vector3(0, 8.1 * nk, 5.35), 0.27, 0.3, 0.3],
		[Vector3(0, 8.35 * nk, 5.95), 0.3, 0.32, 0.34],
		[Vector3(0, 8.2 * nk, 6.6), 0.24, 0.22, 0.26],
		[Vector3(0, 8.0 * nk, 7.1), 0.14, 0.12, 0.15],
	], Vector3.RIGHT, 18)
	# A soft mane along the top of the neck, down to the shoulders.
	s.loft([
		[Vector3(0, 8.45 * nk, 5.6), 0.04, 0.1, 0.1],
		[Vector3(0, 8.25 * nk, 5.1), 0.07, 0.3, 0.2],
		[Vector3(0, 7.35 * nk, 4.45), 0.09, 0.42, 0.2],
		[Vector3(0, 6.3 * nk, 3.6), 0.1, 0.5, 0.2],
		[Vector3(0, 5.6, 2.6), 0.1, 0.42, 0.2],
		[Vector3(0, 5.2, 1.4), 0.07, 0.2, 0.2],
		[Vector3(0, 5.0, 0.6), 0.03, 0.05, 0.1],
	], Vector3.RIGHT, 8, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0, 0.8, 1))
	var legs: Array = [[-0.72, 1.55, 4.2, 1], [0.72, 1.55, 4.2, 2], [-0.7, -1.65, 3.5, 3], [0.7, -1.65, 3.5, 4]]
	for l: Array in legs:
		var x: float = l[0]
		var z: float = l[1]
		var h: float = l[2]
		var sg: float = signf(x)
		var knee: float = h * 0.46
		s.loft([
			[Vector3(x * 0.8, h + 0.1, z), 0.42, 0.62, 0.62],
			[Vector3(x, h * 0.8, z), 0.43, 0.56, 0.56],
			[Vector3(x + 0.04 * sg, h * 0.62, z + 0.03), 0.31, 0.38, 0.38],
			[Vector3(x + 0.05 * sg, knee, z + 0.05), 0.25, 0.28, 0.28],
			[Vector3(x + 0.05 * sg, h * 0.22, z), 0.2, 0.22, 0.22],
			[Vector3(x + 0.05 * sg, 0.22, z + 0.02), 0.24, 0.27, 0.27],
			[Vector3(x + 0.05 * sg, 0.02, z + 0.08), 0.3, 0.36, 0.36],
		], Vector3.RIGHT, 12, Vector2(float(l[3]), knee), Vector2(h, z), 0.0)
	return s.mesh()


## A small sea fish for a shoal: 40 cm, pale below.
static func small_fish() -> ArrayMesh:
	var s := Soup.new()
	s.loft([
		[Vector3(0, 0, 0.2), 0.012, 0.015, 0.015],
		[Vector3(0, 0, 0.12), 0.03, 0.05, 0.05],
		[Vector3(0, 0, 0.0), 0.036, 0.07, 0.065],
		[Vector3(0, 0, -0.12), 0.016, 0.03, 0.03],
		[Vector3(0, 0, -0.16), 0.008, 0.02, 0.02],
		[Vector3(0, 0, -0.24), 0.004, 0.08, 0.08],
	], Vector3.RIGHT, 6)
	return s.mesh()


## Painted fur and cloth come out paler in Forward+ and Mobile than in Compatibility: the tone to lay
## over them there (white, so nothing, in Compatibility).
static func tone(c: Color) -> Color:
	return Color.WHITE if RenderingServer.get_current_rendering_method() == "gl_compatibility" else c


## A Settler seen from afar: a coat or a dress, arms, legs, a head with hair. No face: they are
## only ever shapes against the lamps. kind: 0 trousers, 1 long skirt, 2 child, 3 sitting.
static func settler(kind: int, coat: Color, low: Color, hair: Color, arms_up: float = 0.0) -> ArrayMesh:
	var s := Soup.new()
	var skin := Color(0.42, 0.29, 0.21)
	var k: float = 0.66 if kind == 2 else 1.0
	var hip: float = 0.9 * k
	var R := Vector3.RIGHT
	s.loft([[Vector3(0, hip - 0.06 * k, 0), 0.165 * k, 0.11 * k], [Vector3(0, hip + 0.12 * k, 0), 0.15 * k, 0.105 * k], [Vector3(0, hip + 0.34 * k, 0.01), 0.18 * k, 0.12 * k],
		[Vector3(0, hip + 0.5 * k, 0), 0.19 * k, 0.105 * k], [Vector3(0, hip + 0.58 * k, 0), 0.08 * k, 0.07 * k]], R, 10, Vector2.ZERO, Vector2.ZERO, 0.0, coat, true)
	s.loft([[Vector3(0, hip + 0.54 * k, 0), 0.05, 0.05], [Vector3(0, hip + 0.62 * k, 0.01), 0.045, 0.05]], R, 8, Vector2.ZERO, Vector2.ZERO, 0.0, skin, true)
	var hy: float = hip + 0.72 * k
	s.loft([[Vector3(0, hy - 0.1, 0.02), 0.045, 0.05], [Vector3(0, hy - 0.03, 0.015), 0.074, 0.09], [Vector3(0, hy + 0.05, 0.0), 0.078, 0.095], [Vector3(0, hy + 0.115, -0.005), 0.05, 0.06]], R, 10, Vector2.ZERO, Vector2.ZERO, 0.0, skin, true)
	s.loft([[Vector3(0, hy - 0.07 - (0.1 if kind == 1 else 0.0), -0.05), 0.07, 0.05], [Vector3(0, hy + 0.0, -0.035), 0.088, 0.08], [Vector3(0, hy + 0.08, -0.015), 0.088, 0.1], [Vector3(0, hy + 0.135, -0.01), 0.055, 0.065]], R, 10, Vector2.ZERO, Vector2.ZERO, 0.0, hair, true)
	for sd: float in [-1.0, 1.0]:
		var id: float = 1.0 if sd < 0.0 else 2.0
		if kind == 3:  # thighs along the bench, shins down to the street
			var seat: float = hip - 0.02
			s.loft([[Vector3(0.09 * sd, seat, -0.06), 0.1, 0.1], [Vector3(0.1 * sd, seat + 0.01, 0.2), 0.085, 0.085], [Vector3(0.105 * sd, seat, 0.42), 0.066, 0.068]], R, 8, Vector2.ZERO, Vector2.ZERO, 0.0, low, true)
			s.loft([[Vector3(0.105 * sd, seat + 0.03, 0.42), 0.064, 0.062], [Vector3(0.105 * sd, seat - 0.2, 0.4), 0.058, 0.062], [Vector3(0.105 * sd, seat - 0.4, 0.38), 0.045, 0.048]], R, 8, Vector2.ZERO, Vector2.ZERO, 0.0, low, true)
			s.loft([[Vector3(0.105 * sd, seat - 0.42, 0.35), 0.045, 0.045], [Vector3(0.105 * sd, seat - 0.44, 0.52), 0.048, 0.035]], R, 8, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.09, 0.07, 0.06), true)
		elif kind != 1:
			s.loft([[Vector3(0.085 * sd * k, hip + 0.02, 0), 0.085 * k, 0.095 * k], [Vector3(0.09 * sd * k, hip * 0.55, 0.005), 0.062 * k, 0.07 * k], [Vector3(0.09 * sd * k, 0.09, 0), 0.047 * k, 0.05 * k]], R, 8, Vector2(id, hip * 0.52), Vector2(hip, 0), 0.0, low, true)
		if kind != 3:
			s.loft([[Vector3(0.09 * sd * k, 0.09, -0.02), 0.045 * k, 0.05 * k], [Vector3(0.09 * sd * k, 0.035, 0.04), 0.048 * k, 0.1 * k]], R, 8, Vector2(id, hip * 0.52), Vector2(hip, 0), 0.0, Color(0.09, 0.07, 0.06), true)
		var sh := Vector3(0.2 * sd * k, hip + 0.48 * k, 0)
		var lift: float = arms_up if sd > 0.0 else arms_up * 0.35
		var el: Vector3 = sh + Vector3(0.05 * sd, -0.27 + 0.3 * lift, 0.03 + 0.16 * lift) * k
		var hd: Vector3 = el + Vector3(0.0, -0.24 + 0.46 * lift, 0.07 + 0.08 * lift) * k
		var aid: float = 3.0 if sd > 0.0 else 4.0
		var al := Vector2(aid, -1.0) if arms_up <= 0.0 else Vector2.ZERO
		s.loft([[sh, 0.055 * k, 0.06 * k], [el, 0.042 * k, 0.046 * k], [hd, 0.032 * k, 0.034 * k]], R, 7, al, Vector2(sh.y, 0), 0.0, coat, true)
		s.loft([[hd, 0.034 * k, 0.03 * k], [hd + (hd - el).normalized() * 0.09 * k, 0.026 * k, 0.03 * k]], R, 6, al, Vector2(sh.y, 0), 0.0, skin, true)
	if kind == 1:
		s.loft([[Vector3(0, hip + 0.14, 0), 0.15, 0.105], [Vector3(0, hip - 0.12, 0), 0.2, 0.16], [Vector3(0, hip * 0.5, 0.0), 0.25, 0.22], [Vector3(0, 0.26, 0.0), 0.3, 0.27]], R, 12, Vector2.ZERO, Vector2.ZERO, 0.0, low, true)
	return s.mesh()


# --- Plants --------------------------------------------------------------------------------

## A tree-fern crown: arching fronds, each a double comb of leaflets.
static func fern_crown(fronds: int, length: float, seed_v: int, leaflets: int = 22, droop: float = 1.0) -> ArrayMesh:
	var s := Soup.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for f: int in fronds:
		var yaw: float = TAU * (float(f) + rng.randf_range(-0.3, 0.3)) / fronds
		var len_: float = length * rng.randf_range(0.82, 1.1)
		var rise: float = rng.randf_range(0.35, 0.95) if f % 3 != 0 else rng.randf_range(0.0, 0.3)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var side := Vector3(-out.z, 0, out.x)
		var ph: float = rng.randf()
		var prev := Vector3.ZERO
		for i: int in range(1, leaflets + 1):
			var u: float = float(i) / leaflets
			var p: Vector3 = out * len_ * (u * 0.98 - 0.12 * u * u) + Vector3.UP * len_ * (rise * u - (0.62 * droop + rise * 0.55) * u * u)
			var along: Vector3 = (p - prev).normalized()
			var up: Vector3 = side.cross(along).normalized()
			if up.y < 0.0:
				up = -up
			var w: float = len_ * 0.27 * pow(sin(PI * clampf(u * 0.86 + 0.13, 0.0, 1.0)), 0.8)
			var wd: float = len_ / leaflets * 0.56
			var stem_c := Color(u * u * 0.5, 0.6, ph, 0.0)
			var a0: int = s.vert(prev - side * 0.018, up, stem_c)
			var a1: int = s.vert(prev + side * 0.018, up, stem_c)
			var a2: int = s.vert(p, up, stem_c)
			s.tri(a0, a1, a2)
			for sd: float in [-1.0, 1.0]:
				var lean: Vector3 = (side * sd * 0.9 + along * 0.42).normalized()
				var tip: Vector3 = p + lean * w - up * w * 0.2
				var mid: Vector3 = p + lean * w * 0.5 + up * w * 0.05
				var nn: Vector3 = (up + lean * 0.25).normalized()
				var c0 := Color(u * u * 0.5, lerpf(0.45, 1.0, u), ph, 1.0)
				var c1 := Color(u * u * 0.5 + 0.12, 1.0, ph, 1.0)
				var b0: int = s.vert(p - along * wd * 0.6, nn, c0)
				var b1: int = s.vert(p + along * wd * 0.6, nn, c0)
				var b2: int = s.vert(mid - along * wd, nn, c1)
				var b3: int = s.vert(mid + along * wd * 0.8, nn, c1)
				var b4: int = s.vert(tip, nn, c1)
				s.tri(b0, b1, b2)
				s.tri(b1, b3, b2)
				s.tri(b2, b3, b4)
			prev = p
	return s.mesh()


## The scaly trunk under it (1 m tall, scaled by the instance), wider at the foot.
static func fern_trunk() -> ArrayMesh:
	var s := Soup.new()
	var rings: int = 15
	for i: int in rings:
		var u: float = float(i) / (rings - 1)
		for k: int in 9:
			var a: float = TAU * k / 8.0
			var r: float = lerpf(1.35, 0.8, pow(u, 0.5)) * (1.0 + 0.12 * sin(a * 3.0 + i * 2.1)) * (1.09 if i % 2 == 0 else 0.93)
			s.vert(Vector3(cos(a) * r, u, sin(a) * r), Vector3(cos(a), 0.0, sin(a)), Color(u * u * 0.06, 0.55 + 0.4 * float(i % 2), 0.4, 0.0))
	for i: int in rings - 1:
		for k: int in 8:
			var p: int = i * 9 + k
			s._quad(p, p + 1, p + 10, p + 9)
	return s.mesh()


## A strand of kelp, h metres tall, with long blades.
static func kelp(h: float, seed_v: int) -> ArrayMesh:
	var s := Soup.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var n: int = int(h * 3.6)
	var prev := Vector3.ZERO
	var last_c := Color(0, 0.8, 0, 0.35)
	for i: int in range(1, n + 1):
		var u: float = float(i) / n
		var p := Vector3(sin(u * 5.0 + seed_v) * 0.25 * u, h * u, cos(u * 4.0 + seed_v) * 0.25 * u)
		var sc := Color(u * u * 2.2, 0.8, u, 0.35)
		for q: int in 2:
			var sd: Vector3 = Vector3.RIGHT if q == 0 else Vector3.BACK
			var o: Vector3 = Vector3.BACK if q == 0 else Vector3.RIGHT
			var k0: int = s.vert(prev - sd * 0.03, o, last_c)
			var k1: int = s.vert(prev + sd * 0.03, o, last_c)
			var k2: int = s.vert(p + sd * 0.03, o, sc)
			var k3: int = s.vert(p - sd * 0.03, o, sc)
			s.tri(k0, k1, k2)
			s.tri(k0, k2, k3)
		var a: float = i * 2.4 + rng.randf()
		var out := Vector3(cos(a), 0, sin(a))
		var sidev := Vector3(-out.z, 0.0, out.x)
		var bl: float = rng.randf_range(0.6, 1.15) * lerpf(1.0, 0.55, u)
		var wv: float = rng.randf_range(0.035, 0.065)
		var last: Array[int] = []
		for j: int in 5:
			var t: float = float(j) / 4.0
			var c: Vector3 = p + out * bl * t + Vector3.UP * (0.4 * sin(t * PI) - 0.35 * t * t) * bl
			var w: float = wv * sin(PI * (0.12 + t * 0.86)) * 1.3
			var cc := Color(u * u * 2.2 + t * 0.25, lerpf(0.55, 1.0, t), u + t * 0.1, 1.0)
			var nrm: Vector3 = (Vector3.UP + out * 0.4 * t).normalized()
			var l0: int = s.vert(c - sidev * w, nrm, cc)
			var l1: int = s.vert(c + sidev * w, nrm, cc)
			if not last.is_empty():
				s.tri(last[0], last[1], l1)
				s.tri(last[0], l1, l0)
			last = [l0, l1]
		prev = p
		last_c = sc
	return s.mesh()


# --- Ground, light, sky -----------------------------------------------------------------------

## A square of ground, n by n quads, heights from `height` (x, z).
static func ground(size: float, n: int, height: Callable, at: Vector2 = Vector2.ZERO) -> ArrayMesh:
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var idx := PackedInt32Array()
	var st: float = size / n
	var w: int = n + 1
	v.resize(w * w)
	nr.resize(w * w)
	for j: int in w:
		for i: int in w:
			var x: float = at.x - size * 0.5 + i * st
			var z: float = at.y - size * 0.5 + j * st
			v[j * w + i] = Vector3(x, float(height.call(x, z)), z)
	for j: int in w:
		for i: int in w:
			var a: float = v[j * w + maxi(i - 1, 0)].y
			var b: float = v[j * w + mini(i + 1, n)].y
			var c: float = v[maxi(j - 1, 0) * w + i].y
			var d: float = v[mini(j + 1, n) * w + i].y
			nr[j * w + i] = Vector3(a - b, 2.0 * st, c - d).normalized()
	idx.resize(n * n * 6)
	var k: int = 0
	for j: int in n:
		for i: int in n:
			var p: int = j * w + i
			for q: int in [p, p + 1, p + w, p + 1, p + w + 1, p + w]:
				idx[k] = q
				k += 1
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func mat(path: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path) as Shader
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


static func node(mesh: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func many(mesh: Mesh, material: Material, xfs: Array[Transform3D], custom: PackedColorArray = PackedColorArray(), shadow: bool = false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom.is_empty()
	mm.use_colors = mm.use_custom_data  # Compatibility reads the vertex colours as black with custom data alone
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if not custom.is_empty():
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, custom[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if material:
		mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func dome(m: ShaderMaterial) -> MeshInstance3D:
	var sp := SphereMesh.new()
	sp.radius = 1500.0
	sp.height = 3000.0
	sp.radial_segments = 32
	sp.rings = 16
	var mi := node(sp, m)
	mi.name = "Sky"
	mi.extra_cull_margin = 1000.0
	return mi


## An upright or flat card of light or mist.
static func card(size: Vector2, m: Material, xf: Transform3D) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var mi := node(q, m)
	mi.transform = xf
	return mi
