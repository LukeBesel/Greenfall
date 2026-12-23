extends "res://planet/late/ochre/palm_house_geo.gd"
## [late works] The Hanging Gardens' mesh maker: the Palm House's, with the parts a foundry needs. A box
## carries the size of its own faces in UV2, so the iron shader can set rivets along the edges.
## paint.a says what a part is: 0 riveted iron, 0.25 plain iron, 0.5 chequer plate to walk on, 1 hazard stripes.

const PLAIN := 0.25
const PLATE := 0.5
const STRIPES := 1.0

static var _faces: Dictionary = {}
static var _plains: Dictionary = {}

var lean := false   ## Low quality: no cut edges at all


func dye(c_: Color, kind: float = 0.0) -> void:
	paint = Color(c_.r, c_.g, c_.b, kind)


func box(size: Vector3, t: Transform3D, bevel: float = -1.0) -> void:
	var b: float = bevel if bevel >= 0.0 else clampf(minf(size.x, minf(size.y, size.z)) * 0.14, 0.006, 0.05)
	# Thin parts get plain edges: a small cut edge is never seen.
	var fine: bool = minf(size.x, minf(size.y, size.z)) < 0.65 or lean
	var p: Array = _plain(size) if fine else chamfer(size, b)
	var from: int = uv2.size()
	prim(p, t)
	if block != Vector2.ZERO:
		return
	var key: String = "%.3f,%.3f,%.3f,%.3f" % [size.x, size.y, size.z, 0.0 if fine else b]
	if not _faces.has(key):
		var f := PackedVector2Array()
		for q: Vector3 in (p[1] as PackedVector3Array):
			var a: Vector3 = q.abs()
			f.append(Vector2(size.x, size.z) if a.y > maxf(a.x, a.z) else (Vector2(size.z, size.y) if a.x > a.z else Vector2(size.x, size.y)))
		_faces[key] = f
	uv2.resize(from)
	uv2.append_array(_faces[key])


static func _plain(size: Vector3) -> Array:
	var key: String = "%.3f,%.3f,%.3f" % [size.x, size.y, size.z]
	if _plains.has(key):
		return _plains[key]
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pc := PackedColorArray()
	var pu := PackedVector2Array()
	var pi := PackedInt32Array()
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var w: int = (axis + 2) % 3
		for sg: float in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[axis] = sg
			var base: int = pv.size()
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[axis] = sg * size[axis] * 0.5
				p[u] = q.x * size[u] * 0.5
				p[w] = q.y * size[w] * 0.5
				pv.append(p)
				pn.append(nn)
				pc.append(Color(0.35, lerpf(0.72, 1.0, clampf(p.y / minf(size.y, 1.0) + 0.5, 0.0, 1.0)), 0.5, 1.0))
				pu.append(Vector2(p.x, p.z) if axis == 1 else (Vector2(p.z, p.y) if axis == 0 else Vector2(p.x, p.y)))
			KitMesh._emit_tri(pi, base, base + 1, base + 2, pv[base], pv[base + 1], pv[base + 2], nn)
			KitMesh._emit_tri(pi, base, base + 2, base + 3, pv[base], pv[base + 2], pv[base + 3], nn)
	_plains[key] = [pv, pn, pc, pu, pi]
	return _plains[key]


## A box from its corners.
func slab(a: Vector3, b: Vector3, bevel: float = -1.0) -> void:
	box((b - a).abs(), Transform3D(Basis.IDENTITY, (a + b) * 0.5), bevel)


## A bar of w by h between two points, upright.
func beam(a: Vector3, b: Vector3, w: float, h: float) -> void:
	box(Vector3(w, h, a.distance_to(b)), along(a, b))


static func along(a: Vector3, b: Vector3) -> Transform3D:
	var z: Vector3 = (b - a).normalized()
	var x: Vector3 = (Vector3.UP if absf(z.y) < 0.98 else Vector3.BACK).cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5)


## A rolled girder: web and two flanges.
func girder(a: Vector3, b: Vector3, w: float, h: float) -> void:
	var t: Transform3D = along(a, b)
	var l: float = a.distance_to(b)
	box(Vector3(w * 0.3, h - 0.1, l - 0.02), t)
	for s: float in [-1.0, 1.0]:
		box(Vector3(w, 0.11, l), t * Transform3D(Basis.IDENTITY, Vector3(0, s * (h * 0.5 - 0.055), 0)))


func turned(profile: Array, sides: int, t: Transform3D, arc: float = 360.0) -> void:
	var p := PackedVector3Array()
	for q: Vector2 in profile:
		p.append(Vector3(q.x, q.y, 0))
	prim(KitMesh.lathe(p, sides, arc), t)


## A heavy chain hanging from a down to b.
func chain(a: Vector3, b: Vector3, size: float = 0.2) -> void:
	var l: float = a.distance_to(b)
	var n: int = maxi(1, roundi(l / (size * 1.5)))
	var t: Transform3D = KitMesh.look_y(a, b - a)
	var bar: float = size * 0.26
	for i: int in n:
		var c: Transform3D = t * Transform3D(Basis(Vector3.UP, PI * 0.5 * (i % 2)), Vector3(0, (i + 0.5) * l / n, 0))
		var half: float = l / n * 0.5 + bar * 0.6
		var ring := PackedVector3Array()
		for k: int in 7:
			var q: float = TAU * k / 6.0 + PI / 6.0
			ring.append(Vector3(cos(q) * size * 0.46, signf(sin(q)) * (half - size * 0.3) * float(absf(sin(q)) > 0.1) + sin(q) * size * 0.3, 0))
		for k: int in 6:
			rod(c * ring[k], c * ring[k + 1], bar * 0.5, 3)
