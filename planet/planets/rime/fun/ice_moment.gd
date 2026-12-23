extends Node3D
## One frozen moment (ice_block.gd stands it in its ice): the scene, and the few seconds it still had to
## go. A moment extends this and overrides the parts under "For the moment". Its floor is y = 0, metres,
## its front +Z. pose(t) alone says how everything lies t seconds after the ice let go, so t = 0 is the
## frozen picture, `length` the one that stays, and a loaded save simply poses the end.
##
## Everything is built from art/kit/kit_mesh.gd. Besides the kit's own keys ("wood:#..", "paint:#..",
## "steel") parts may use "soft#rrggbb" (cloth, bread, snow, paper), "gloss#rrggbb" (enamel, glaze), "metal#rrggbb" and
## "lit#rrggbb" (a flame, a warm wire): one shared material each, the colour lies in the mesh.

const WOOD := "wood:#a9865c"
const STEEL := "metal#c2cbd2"
const WOOD_DARK := "wood:#6d5138"

var id: String = ""
var half := Vector3(1.0, 1.0, 1.0)      # half the ice's size
var length: float = 3.0                 # seconds pose() runs
## What stays solid when the ice is gone: [middle, size] in metres.
var solids: Array[Array] = []
## [second, our sound, the older one, pitch, dB]: each is played once as the moment passes it.
var cues: Array[Array] = []


# --- For the moment --------------------------------------------------------------------------------

func build() -> void:
	pass


func pose(_t: float) -> void:
	pass


# --- What a moment uses ------------------------------------------------------------------------------

## A part of its own (it moves by itself): make fills the bits. The mesh is shared by its name, and made
## later, one a frame (work()).
func part(key: String, make: Callable, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = key.to_pascal_case()
	(parent if parent != null else self).add_child(mi)
	shape(key, make, func(m: Mesh) -> void: mi.mesh = m)
	return mi


func shape(key: String, make: Callable, use: Callable) -> void:
	_jobs.append([key, make, use])


var _jobs: Array[Array] = []


## Makes the next mesh that is still missing. False when there was none left.
func work() -> bool:
	if _jobs.is_empty():
		return false
	var j: Array = _jobs.pop_front()
	(j[2] as Callable).call(KitMesh.cached("rime_moment:%s:%s" % [id, j[0]], func() -> Mesh:
		var b := Bits.new()
		(j[1] as Callable).call(b)
		return b.mesh()))
	return true


func pivot(at: Vector3, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = at
	(parent if parent != null else self).add_child(n)
	return n


## 0 before a, 1 after b, straight between.
static func ramp(t: float, a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


## The same, starting and ending gently.
static func ease_(t: float, a: float, b: float) -> float:
	return smoothstep(0.0, 1.0, ramp(t, a, b))


## The same, starting from rest and gathering speed, as things fall.
static func fall(t: float, a: float, b: float) -> float:
	var k: float = ramp(t, a, b)
	return k * k


## A shake that dies away after `from`: 1 at once, `hz` swings a second, gone in about `life` seconds.
static func ring(t: float, from: float, hz: float, life: float) -> float:
	if t < from or t > from + life * 1.6:
		return 0.0
	return cos((t - from) * hz * TAU) * exp(-(t - from) * 3.6 / life) * (1.0 - ramp(t, from + life, from + life * 1.6))


## Up and down again, once between a and b.
static func hop(t: float, a: float, b: float) -> float:
	var k: float = ramp(t, a, b)
	return 4.0 * k * (1.0 - k)


static func rot(x: float, y: float = 0.0, z: float = 0.0) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(x), deg_to_rad(y), deg_to_rad(z)))


# --- Bits ----------------------------------------------------------------------------------------------

## Collects a part's shapes (KitMesh.Builder with the moment's own colour-in-the-mesh materials).
class Bits:
	extends RefCounted
	var b := KitMesh.Builder.new(11, {}, "restored")

	func add(key: String, prim: Array, t := Transform3D.IDENTITY) -> void:
		var cut: int = key.find("#")
		if cut < 0 or key.contains(":"):
			b.add(key, prim, t)
			return
		var kind: String = key.substr(0, cut)
		var from: int = (b.surf[kind][0] as PackedVector3Array).size() if b.surf.has(kind) else 0
		b.add(kind, prim, t)
		var col := Color.html(key.substr(cut))
		var cols: PackedColorArray = b.surf[kind][2]
		for i: int in range(from, cols.size()):
			var ao: float = lerpf(0.72, 1.0, cols[i].g) if kind != "lit" else 1.0
			cols[i] = Color(col.r * ao, col.g * ao, col.b * ao)
		b.surf[kind][2] = cols

	func box(key: String, size: Vector3, at: Vector3, deg := Vector3.ZERO, bevel: float = -1.0) -> void:
		add(key, KitMesh.bevel_box(size, bevel if bevel >= 0.0 else KitMesh.auto_bevel(size)), KitMesh.xf(at, deg))

	## Stands on `at`.
	func cyl(key: String, r: float, h: float, at: Vector3, deg := Vector3.ZERO, sides: int = 20) -> void:
		add(key, KitMesh.bevel_cylinder(r, h, minf(r, h) * 0.14, sides), KitMesh.xf(at, deg))

	func rod(key: String, from: Vector3, to: Vector3, r: float, sides: int = 10) -> void:
		add(key, KitMesh.bevel_cylinder(r, from.distance_to(to), r * 0.2, sides), KitMesh.look_y(from, to - from))

	func ball(key: String, r: float, at: Vector3, squash := Vector3.ONE, sides: int = 20) -> void:
		add(key, KitMesh.lathe(KitMesh.arc(Vector2.ZERO, r, -90.0, 90.0, 10, 0.0), sides), Transform3D(Basis.from_scale(squash), at))

	## profile: (radius, height) from the bottom up.
	func turned(key: String, profile: Array, at := Vector3.ZERO, deg := Vector3.ZERO, sides: int = 24) -> void:
		var p := PackedVector3Array()
		for q: Vector2 in profile:
			p.append(Vector3(q.x, q.y, 0.0))
		add(key, KitMesh.lathe(p, sides), KitMesh.xf(at, deg))

	func tube(key: String, pts: PackedVector3Array, r: float, sides: int = 8, bend: float = 0.0) -> void:
		add(key, KitMesh.sweep(pts, r, sides, bend))

	## A cloth or a sheet of paper: at(u, v) for u and v from 0 to 1, seen from both sides.
	func sheet(key: String, nu: int, nv: int, at: Callable, t := Transform3D.IDENTITY) -> void:
		add(key, sheet_prim(nu, nv, at), t)

	## A round slice of something, from angle a to b (degrees), standing on y = 0: cake, cheese, pie.
	func pie(key: String, r: float, h: float, a: float, c: float, y: float, cut_key: String = "") -> void:
		var n: int = maxi(3, int((c - a) / 9.0))
		var side := PackedVector2Array()
		for i: int in n + 1:
			var w: float = deg_to_rad(lerpf(a, c, float(i) / n))
			side.append(Vector2(cos(w), sin(w)) * r)
		var o := Vector3(0.0, y, 0.0)
		var up := Vector3(0.0, h, 0.0)
		for i: int in n:
			var p := Vector3(side[i].x, y, side[i].y)
			var q := Vector3(side[i + 1].x, y, side[i + 1].y)
			var np := Vector3(side[i].x, 0, side[i].y).normalized()
			var nq := Vector3(side[i + 1].x, 0, side[i + 1].y).normalized()
			add(key, _quad([p, q, q + up, p + up], [np, nq, nq, np]))
			add(key, _quad([o + up, p + up, q + up, o + up], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]))
		for e: int in 2:
			var s: Vector2 = side[0 if e == 0 else n]
			var p := Vector3(s.x, y, s.y)
			var nn: Vector3 = Vector3(s.y, 0, -s.x).normalized() * (1.0 if e == 0 else -1.0)
			add(cut_key if cut_key != "" else key, _quad([o, p, p + up, o + up], [nn, nn, nn, nn]))

	static func _quad(p: Array, n: Array) -> Array:
		var v := PackedVector3Array(p)
		var idx := PackedInt32Array()
		KitMesh._emit_tri(idx, 0, 1, 2, v[0], v[1], v[2], n[1])
		KitMesh._emit_tri(idx, 0, 2, 3, v[0], v[2], v[3], n[1])
		var c := PackedColorArray()
		c.resize(4)
		c.fill(Color(0, 1, 0.5))
		return [v, PackedVector3Array(n), c, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), idx]

	static func sheet_prim(nu: int, nv: int, at: Callable) -> Array:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for side: int in 2:
			var base: int = v.size()
			for j: int in nv + 1:
				for i: int in nu + 1:
					var u: float = float(i) / nu
					var w: float = float(j) / nv
					var p: Vector3 = at.call(u, w)
					var du: Vector3 = (at.call(minf(u + 0.02, 1.0), w) as Vector3) - (at.call(maxf(u - 0.02, 0.0), w) as Vector3)
					var dv: Vector3 = (at.call(u, minf(w + 0.02, 1.0)) as Vector3) - (at.call(u, maxf(w - 0.02, 0.0)) as Vector3)
					var nn: Vector3 = du.cross(dv).normalized() * (1.0 if side == 0 else -1.0)
					v.append(p + nn * 0.004)
					n.append(nn)
					c.append(Color(0, 1, 0.5))
					uv.append(Vector2(u, w))
			for j: int in nv:
				for i: int in nu:
					var q: int = base + j * (nu + 1) + i
					var nn: Vector3 = n[q]
					KitMesh._emit_tri(idx, q, q + 1, q + nu + 2, v[q], v[q + 1], v[q + nu + 2], nn)
					KitMesh._emit_tri(idx, q, q + nu + 2, q + nu + 1, v[q], v[q + nu + 2], v[q + nu + 1], nn)
		return [v, n, c, uv, idx]

	## A table: a top on four legs. Shared by the ones that need one.
	func table(w: float, d: float, h: float, wood: String, at := Vector3.ZERO) -> void:
		box(wood, Vector3(w, 0.06, d), at + Vector3(0, h - 0.03, 0))
		box(wood, Vector3(w - 0.16, 0.09, d - 0.16), at + Vector3(0, h - 0.1, 0))
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				box(wood, Vector3(0.075, h - 0.05, 0.075), at + Vector3(x * (w * 0.5 - 0.09), (h - 0.05) * 0.5, z * (d * 0.5 - 0.09)))

	## A wooden crate with its boards and battens.
	func crate(w: float, h: float, d: float, wood: String, at := Vector3.ZERO) -> void:
		var n: int = maxi(3, int(h / 0.17))
		for i: int in n:
			var y: float = (i + 0.5) * h / n
			for s: float in [-1.0, 1.0]:
				box(wood, Vector3(w - 0.03, h / n - 0.014, 0.03), at + Vector3(0, y, s * (d * 0.5 - 0.02)))
				box(wood, Vector3(0.03, h / n - 0.014, d - 0.06), at + Vector3(s * (w * 0.5 - 0.03), y, 0))
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				box(wood, Vector3(0.08, h, 0.03), at + Vector3(x * (w * 0.5 - 0.05), h * 0.5, z * (d * 0.5 + 0.005)))
		var m: int = maxi(3, int(d / 0.2))
		for i: int in m:
			box(wood, Vector3(w + 0.02, 0.035, d / m - 0.012), at + Vector3(0, h + 0.012, (i + 0.5) * d / m - d * 0.5))

	func mesh() -> ArrayMesh:
		var m: ArrayMesh = b.commit(ArrayMesh.new())
		for s: int in m.get_surface_count():
			var key: String = m.surface_get_name(s)
			m.surface_set_material(s, look(key) if key in ["soft", "gloss", "metal", "lit"] else KitMat.for_key(key, "restored", true))
		return m

	static var _looks: Dictionary = {}

	static func look(kind: String) -> StandardMaterial3D:
		if _looks.has(kind):
			return _looks[kind]
		var m := StandardMaterial3D.new()
		m.resource_name = "rime_moment_" + kind
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		match kind:
			"soft":
				m.roughness = 0.92
				m.metallic_specular = 0.25
				m.normal_enabled = true
				m.normal_texture = AssetLib.tex("snow_02", "nor_gl")
				m.normal_scale = 0.35
				m.uv1_triplanar = true
				m.uv1_scale = Vector3.ONE * 2.2
			"gloss":
				m.roughness = 0.22
				m.metallic_specular = 0.5
			"metal":
				m.roughness = 0.3
				m.metallic = 0.35
				m.metallic_specular = 0.7
			"lit":
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_looks[kind] = m
		return m
