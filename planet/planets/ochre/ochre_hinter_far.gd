class_name OchreHinterFar
extends KitMesh.Builder
## [ochre-land] The cheap far version of a prop of the land between Ochre's bases. It is a kit
## builder that takes the very same build calls as the full mesh (OchreHinterProps._build) and
## keeps only what reads from a distance: every box is a plain box (a thin sheet one quad), every
## cylinder a prism, thin rods and decals are dropped, anything else (mounds, boulders, lathes) is
## melted onto a coarse grid. Everything lands in ONE surface with its colour per vertex, so a far
## prop is one draw call with a few dozen to a few hundred triangles, the same outline and the
## same colours. The random numbers are drawn exactly as the full builder draws them, so sheets
## missing or things fallen in the full mesh are missing or fallen here too.
##   var b := OchreHinterFar.new(seed, palette, state); OchreHinterProps._build(kind, b, ruined)
##   b.far_mesh(max_triangles) -> ArrayMesh

const MIN_PART_M: float = 0.2     # nothing smaller than this is seen from where the far mesh shows
const THIN_ROD_M: float = 0.032   # rods thinner than this are dropped (lattice diagonals, rungs)
const ROD_FATTEN: float = 1.7     # kept rods are drawn this much thicker so they do not flicker
const SHEET_M: float = 0.07       # a box thinner than this is one two-sided quad
## Flat colours of the kit's textured materials, by state (looked up from renders of the full
## meshes at the distance the far ones take over).
const FLAT: Dictionary = {
	"steel": [Color(0.4, 0.33, 0.28), Color(0.5, 0.5, 0.51)],
	"dark_steel": [Color(0.2, 0.16, 0.14), Color(0.2, 0.2, 0.22)],
	"rusty": [Color(0.6, 0.47, 0.33), Color(0.5, 0.36, 0.25)],  # the kit's rust is pale and dusty in Ochre's light
	"concrete": [Color(0.5, 0.45, 0.39), Color(0.58, 0.56, 0.52)],
	"rubber": [Color(0.09, 0.085, 0.085), Color(0.09, 0.09, 0.095)],
	"sand": [Color(0.17, 0.083, 0.052), Color(0.17, 0.083, 0.052)],
	"rust_flat": [Color(0.3, 0.19, 0.13), Color(0.3, 0.19, 0.13)],
	"rock": [Color(0.55, 0.4, 0.3), Color(0.55, 0.4, 0.3)],
	"spoil": [Color(0.19, 0.125, 0.095), Color(0.19, 0.125, 0.095)],
}
const RUST := Color(0.36, 0.21, 0.13)

static var _mat: StandardMaterial3D

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()
var _parts: Array = []  # [first index, index count, weight]


## One material for every far prop: the colour is in the vertices, both sides drawn (sheets are
## single quads).
static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.92
		_mat.metallic_specular = 0.2
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat


func _flat(key: String) -> Color:
	var broken: bool = state == "broken"
	var own: Array = OchreHinterKit.own_route(key)
	if not own.is_empty():
		var o: Color = own[1]
		if own[0] == "tin":
			o = o.lerp(Color(0.36, 0.25, 0.18), 0.3 if broken else 0.08)
		o.a = 1.0
		return o
	if key.begins_with("wood:"):
		return Color.html(key.substr(5)).darkened(0.25)
	if key.begins_with("paint:") or key == "hazard" or key.begins_with("trim:"):
		var col: Color = _route(key)[1]
		if key == "hazard":
			col = col.lerp(Color(0.1, 0.1, 0.1), 0.38)  # the stripes, mixed
		col = col.lerp(RUST, 0.42 if broken else 0.14).darkened(0.12 if broken else 0.05)
		col.a = 1.0
		return col
	var pair: Array = FLAT.get(key, FLAT["steel"])
	return pair[0] if broken else pair[1]


func _begin_part() -> int:
	return _i.size()


func _end_part(first: int, weight: float) -> void:
	if _i.size() > first:
		_parts.append([first, _i.size() - first, weight])


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var nrm: Vector3 = (b - a).cross(d - a).normalized() * -1.0
	var base: int = _v.size()
	for p: Vector3 in [a, b, c, d]:
		_v.append(p)
		_n.append(nrm)
		_c.append(col)
	for k: int in [0, 1, 2, 0, 2, 3]:
		_i.append(base + k)


func _plain_box(key: String, size: Vector3, t: Transform3D) -> void:
	var ext: Array[float] = [size.x, size.y, size.z]
	ext.sort()
	if ext[2] * t.basis.get_scale().x < MIN_PART_M:
		return
	var col: Color = _flat(key)
	var h: Vector3 = size * 0.5
	var first: int = _begin_part()
	if ext[0] < SHEET_M and ext[1] > 0.3:
		# A sheet: one quad through its middle.
		var ax: int = 0 if size.x == ext[0] else (1 if size.y == ext[0] else 2)
		var u := Vector3(0, h.y, 0) if ax == 0 else Vector3(h.x, 0, 0)
		var w := Vector3(0, 0, h.z) if ax != 2 else Vector3(0, h.y, 0)
		_quad(t * (-u - w), t * (u - w), t * (u + w), t * (-u + w), col)
	else:
		var x := Vector3(h.x, 0, 0)
		var y := Vector3(0, h.y, 0)
		var z := Vector3(0, 0, h.z)
		_quad(t * (-x - y + z), t * (x - y + z), t * (x + y + z), t * (-x + y + z), col)
		_quad(t * (x - y - z), t * (-x - y - z), t * (-x + y - z), t * (x + y - z), col)
		_quad(t * (x - y + z), t * (x - y - z), t * (x + y - z), t * (x + y + z), col)
		_quad(t * (-x - y - z), t * (-x - y + z), t * (-x + y + z), t * (-x + y - z), col)
		_quad(t * (-x + y + z), t * (x + y + z), t * (x + y - z), t * (-x + y - z), col)
		if ext[2] > 1.2:  # the underside of something big may be seen (a roof, a raised deck)
			_quad(t * (-x - y - z), t * (x - y - z), t * (x - y + z), t * (-x - y + z), col)
	_end_part(first, ext[2] * ext[1])


## A prism from a (bottom middle) along `up` (length l), `sides` faces, capped on top.
func _prism(key: String, t: Transform3D, radius: float, l: float, sides: int, cap: bool) -> void:
	var col: Color = _flat(key)
	var first: int = _begin_part()
	var base: int = _v.size()
	for k: int in sides:
		var a: float = TAU * k / sides
		var dir := Vector3(cos(a), 0, sin(a))
		for y: float in [0.0, l]:
			_v.append(t * (dir * radius + Vector3(0, y, 0)))
			_n.append((t.basis * dir).normalized())
			_c.append(col)
	for k: int in sides:
		var k1: int = (k + 1) % sides
		for idx: int in [k * 2, k1 * 2 + 1, k * 2 + 1, k * 2, k1 * 2, k1 * 2 + 1]:
			_i.append(base + idx)
	if cap:
		for end: int in 2:
			var c0: int = _v.size()
			for k: int in sides:
				var a2: float = TAU * k / sides
				_v.append(t * Vector3(cos(a2) * radius, l * end, sin(a2) * radius))
				_n.append((t.basis * Vector3(0, 1.0 if end == 1 else -1.0, 0)).normalized())
				_c.append(col)
			for k: int in range(1, sides - 1):
				for idx2: int in ([0, k, k + 1] if end == 1 else [0, k + 1, k]):
					_i.append(c0 + idx2)
	_end_part(first, maxf(l, radius * 2.0) * radius * 2.0)


# --- The builder's calls -----------------------------------------------------------------------

func box(key: String, size: Vector3, t: Transform3D = Transform3D.IDENTITY, _bevel: float = -1.0, _seg: int = 1) -> void:
	rng.randf()  # the full builder draws one number a part
	_plain_box(key, size, t)


func cyl(key: String, radius: float, height: float, t: Transform3D = Transform3D.IDENTITY, _bevel: float = -1.0, _sides: int = 16) -> void:
	rng.randf()
	if maxf(radius * 2.0, height) < MIN_PART_M:
		return
	_prism(key, t, radius, height, 6 if radius > 0.25 else 4, radius > 0.25)


func rod(key: String, a: Vector3, b: Vector3, radius: float, _sides: int = 8) -> void:
	var d: Vector3 = b - a
	var l: float = d.length()
	if l < 0.0001:
		return
	rng.randf()
	if radius < THIN_ROD_M or l < MIN_PART_M * 2.0:
		return
	_prism(key, KitMesh.look_y(a, d), radius * ROD_FATTEN, l, 3, false)


func tube(key: String, pts: PackedVector3Array, radius: float, _sides: int = 8, _bend: float = 0.0) -> void:
	rng.randf()
	if radius < THIN_ROD_M:
		return
	for k: int in pts.size() - 1:
		var d: Vector3 = pts[k + 1] - pts[k]
		if d.length() > 0.01:
			_prism(key, KitMesh.look_y(pts[k], d), radius * 1.3, d.length(), 3, false)


func decal(_name: String, _size: Vector2, _t: Transform3D) -> void:
	pass


## Any other shape (a lathe, a boulder, a mound): its points melted onto a coarse grid.
func add(key: String, prim: Array, t: Transform3D = Transform3D.IDENTITY, seed_: float = -1.0, _ao_bottom: float = 1.0) -> void:
	if seed_ < 0.0:
		rng.randf()
	var pv: PackedVector3Array = t * (prim[0] as PackedVector3Array)
	var pn: PackedVector3Array = prim[1]
	var pi: PackedInt32Array = prim[4]
	if pv.is_empty() or pi.is_empty():
		return
	var box_ := AABB(pv[0], Vector3.ZERO)
	for p: Vector3 in pv:
		box_ = box_.expand(p)
	var ext: Array[float] = [box_.size.x, box_.size.y, box_.size.z]
	ext.sort()
	if ext[2] < MIN_PART_M or ext[1] < 0.05:
		return
	var col: Color = _flat(key)
	var first: int = _begin_part()
	if pi.size() <= 36 or key == "strata" or key == "spoil":  # already cheap (a ribbon, a quad, a rock made with few sides)
		var base: int = _v.size()
		var nb: Basis = t.basis.inverse().transposed()
		var beds: bool = key == "strata"
		for k: int in pv.size():
			_v.append(pv[k])
			_n.append((nb * pn[k]).normalized())
			_c.append(col if not beds else OchreHinterKit.bed_colour(pv[k].y).darkened(0.38))
		for idx: int in pi:
			_i.append(base + idx)
		_end_part(first, ext[2] * ext[1])
		return
	var cells: int = 4 if pi.size() > 900 else 3
	var cell: Vector3 = Vector3(maxf(box_.size.x, 0.001), maxf(box_.size.y, 0.001), maxf(box_.size.z, 0.001)) / float(cells)
	var nbasis: Basis = t.basis.inverse().transposed()
	var slot: Dictionary = {}       # grid cell -> index of its point
	var of := PackedInt32Array()
	of.resize(pv.size())
	var sum_p: Array[Vector3] = []
	var sum_n: Array[Vector3] = []
	var count := PackedInt32Array()
	for k: int in pv.size():
		var q: Vector3 = (pv[k] - box_.position) / cell
		var id: int = mini(int(q.x), cells - 1) + mini(int(q.y), cells - 1) * 8 + mini(int(q.z), cells - 1) * 64
		if not slot.has(id):
			slot[id] = sum_p.size()
			sum_p.append(Vector3.ZERO)
			sum_n.append(Vector3.ZERO)
			count.append(0)
		var s: int = slot[id]
		of[k] = s
		sum_p[s] += pv[k]
		sum_n[s] += nbasis * pn[k]
		count[s] += 1
	var base2: int = _v.size()
	for s2: int in sum_p.size():
		_v.append(sum_p[s2] / float(count[s2]))
		_n.append(sum_n[s2].normalized() if sum_n[s2].length() > 0.001 else Vector3.UP)
		_c.append(col)
	var seen: Dictionary = {}
	@warning_ignore("integer_division")
	for f: int in pi.size() / 3:
		var a: int = of[pi[f * 3]]
		var b: int = of[pi[f * 3 + 1]]
		var c: int = of[pi[f * 3 + 2]]
		if a == b or b == c or a == c:
			continue
		var tri: Array[int] = [a, b, c]
		tri.sort()
		var tk: int = tri[0] + tri[1] * 1024 + tri[2] * 1048576
		if seen.has(tk):
			continue
		seen[tk] = true
		_i.append(base2 + a)
		_i.append(base2 + b)
		_i.append(base2 + c)
	_end_part(first, ext[2] * ext[1])


## The far mesh: one surface, at most `budget` triangles (the smallest parts go first).
func far_mesh(budget: int = 320) -> ArrayMesh:
	var idx: PackedInt32Array = _i
	@warning_ignore("integer_division")
	if _i.size() / 3 > budget:
		var order_: Array = _parts.duplicate()
		order_.sort_custom(func(p: Array, q: Array) -> bool: return float(p[2]) > float(q[2]))
		idx = PackedInt32Array()
		for part: Array in order_:
			if (idx.size() + int(part[1])) / 3.0 > budget:
				continue
			idx.append_array(_i.slice(int(part[0]), int(part[0]) + int(part[1])))
	var m := ArrayMesh.new()
	if idx.is_empty():
		return m
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, material())
	return m
