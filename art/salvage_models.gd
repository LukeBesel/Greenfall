extends RefCounted
## The same finds on the landing deck, on town streets and in the scoop.
## One indexed surface per model, a shared material for every finish. Detail
## 2 is for the handful of deck finds, 1 for field batches, 0 for their LOD.
const Ink := preload("res://art/salvage_decals.gd")
const ITEMS := ["wave_radio", "mix_tapes", "wire_reel", "arc_cell", "can_press", "fern_jug", "happy_tube", "bot_bin"]
const STREET_ITEMS := ["returns_sack", "maps_carton", "bottle_carrier", "net_float", "spent_bottles", "wash_pail", "boot_pair"]
const PAINT := 0
const IRON := 1
const RUBBER := 2
const COPPER := 3
const PHOSPHOR := 4
const AMBER := 5
const GLASS := 6
const WOOD := 7
const LEAF := 8
const CANVAS := 9
const DETERGENT := 10
const FRONT := Vector3(90, 0, 0)
const TOP := Vector3(-90, 0, 0)
const BLANK := Vector2(-1, -1)
const TEAL := Color("248d86")
const STEEL := Color("847f73")
const BLACK := Color("25292f")
const DARK := Color("46352e")
const BONE := Color("d2c4a6")
const OXIDE := Color("a34829")
const ORANGE := Color("df6327")
const GOLD := Color("e1a032")
const BLUE := Color("3febed")
const WIRE := Color("d5723b")
const MOSS := Color("638033")
const LIME := Color("9cb447")

static var _cache: Dictionary = {}
static var _material: ShaderMaterial
var _grade: int
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _i := PackedInt32Array()
var _uv := PackedVector2Array()
var _wear := PackedVector2Array()
var _c := PackedColorArray()


static func has_item(item: String) -> bool:
	return ITEMS.has(item) or STREET_ITEMS.has(item)


func mesh(item: String, grade: int) -> ArrayMesh:
	var id := item + str(grade)
	if _cache.has(id):
		return _cache[id]
	_grade = grade
	match item:
		"wave_radio": _radio()
		"mix_tapes": _tapes()
		"wire_reel": _reel()
		"arc_cell": _cell()
		"can_press": _press()
		"fern_jug": _jug()
		"happy_tube": _tube()
		"bot_bin": _bin()
		"returns_sack": _returns_sack()
		"maps_carton": _maps_carton()
		"bottle_carrier": _bottle_carrier()
		"net_float": _net_float()
		"spent_bottles": _spent_bottles()
		"wash_pail": _wash_pail()
		"boot_pair": _boot_pair()
	assert(not _v.is_empty())
	# The mouth aims at the object's pivot. Protruding plugs, handles and
	# spouts must not move that pivot off the centre of the footprint.
	var bounds := AABB(_v[0], Vector3.ZERO)
	for vertex: Vector3 in _v:
		bounds = bounds.expand(vertex)
	var center := bounds.get_center()
	center.y = bounds.position.y
	for i: int in _v.size():
		_v[i] -= center
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _wear
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://art/shaders/salvage_models.gdshader")
		_material.set_shader_parameter("transfers", Ink.sheet())
		_material.set_shader_parameter("patina", AssetLib.tex("rusty_metal_02", "arm"))
		_material.set_shader_parameter("corrosion", AssetLib.tex("rusty_metal_02", "diff"))
	m.surface_set_material(0, _material)
	_cache[id] = m
	return m


static func _print_uv(label: int, p: Vector2) -> Vector2:
	if label < 0:
		return BLANK
	return (Vector2(label % 4, floori(label * 0.25)) + Vector2.ONE * 0.016 + p * 0.968) / Vector2(4, 3)


func _vert(p: Vector3, n: Vector3, tint: Color, finish: int, uv := BLANK, edge: float = 0.0) -> void:
	_v.append(p)
	_n.append(n)
	_c.append(Color(tint, finish / 255.0))
	_uv.append(uv)
	_wear.append(Vector2(edge, maxf(p.y, 0.0)))


func _part(v: PackedVector3Array, n: PackedVector3Array, ids: PackedInt32Array, xf: Transform3D,
		tint: Color, finish: int, label: int = -1, radius: float = 1.0, wear := PackedColorArray()) -> void:
	var base := _v.size()
	for idx: int in ids:
		_i.append(base + idx)
	for k: int in v.size():
		var uv := BLANK
		if label >= 0 and n[k].y > 0.99:
			uv = _print_uv(label, Vector2(v[k].x, v[k].z) * (0.5 / radius) + Vector2.ONE * 0.5)
		_vert(xf * v[k], xf.basis * n[k], tint, finish, uv, wear[k].r if not wear.is_empty() else 0.0)


func _box(p: Vector3, size: Vector3, tint: Color, finish: int = PAINT, bevel: float = 0.0, rot := Vector3.ZERO) -> void:
	var xf := KitMesh.xf(p, rot)
	if _grade == 2 and bevel > 0.0:
		var convex := KitMesh.bevel_box(size, bevel)
		_part(convex[0], convex[1], convex[4], xf, tint, finish, -1, 1.0, convex[2])
	else:
		var a := MeshData.arrays(ProcMesh.box(size), 0)
		_part(a[0], a[1], a[Mesh.ARRAY_INDEX], xf, tint, finish)


func _drum(p: Vector3, radius: float, height: float, tint: Color, finish: int = IRON, rot := Vector3.ZERO,
		label: int = -1, sides: int = 16, top: float = -1.0) -> void:
	var cylinder := ProcMesh.cyl(radius if top < 0.0 else top, radius, height, sides if _grade == 2 else 8 if _grade == 1 else 5)
	cylinder.rings = 0
	var a := MeshData.arrays(cylinder, 0)
	_part(a[0], a[1], a[Mesh.ARRAY_INDEX], KitMesh.xf(p, rot), tint, finish, label, radius)


func _hose(pts: PackedVector3Array, r: float, tint: Color, finish: int = RUBBER) -> void:
	# A triangular wire is enough for centimetre-wide bucket handles.
	var sides := 6 if _grade == 2 else 3 if r <= 0.006 else 4
	var a := KitMesh.sweep(pts, r, sides)
	_part(a[0], a[1], a[4], Transform3D.IDENTITY, tint, finish)


func _label(p: Vector3, w: float, h: float, label: int, tint: Color, rot := Vector3.ZERO, finish: int = PAINT) -> void:
	var b := KitMesh.xf(p, rot)
	var start := _v.size()
	for xy: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		var q := Vector3((xy.x - 0.5) * w, (0.5 - xy.y) * h, 0)
		_vert(b * q, b.basis.z, tint, finish, _print_uv(label, xy))
	for k: int in [0, 1, 2, 2, 3, 0]:
		_i.append(start + k)


func _coil(center: Vector3, radius: float, rise: float, count: int, rough: float = 0.0) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var steps: int = 12 if _grade == 2 else 6
	for k: int in count * steps + 1:
		var t: float = k * TAU / steps
		var r := radius + rough * 0.017 * sin(t * 2.8)
		pts.append(center + Vector3(r * cos(t), k * rise / steps + rough * 0.03 * sin(t * 1.25), r * sin(t)))
	return pts


func _radio() -> void:
	# Pressed turquoise case. The copper lip is proud of the speaker baffle.
	_box(Vector3(0, 0.26, -0.012), Vector3(1, 0.52, 0.276), TEAL, PAINT, 0.046)
	if _grade:
		_box(Vector3(0, 0.26, 0.122), Vector3(0.994, 0.505, 0.056), OXIDE, PAINT, 0.024)
		_box(Vector3(0, 0.26, 0.146), Vector3(0.955, 0.469, 0.035), TEAL, PAINT, 0.016)
	for x: float in [-0.303, 0.303]:
		if _grade:
			_drum(Vector3(x, 0.212, 0.164), 0.164, 0.05, WIRE, COPPER, FRONT, -1, 24)
		_drum(Vector3(x, 0.212, 0.179 if _grade else 0.128), 0.149, 0.041, BLACK, RUBBER, FRONT, Ink.SPEAKER, 24)
		if _grade == 2:
			_drum(Vector3(x, 0.212, 0.199), 0.038, 0.024, STEEL, IRON, FRONT)
			_drum(Vector3(x, 0.427, 0.181), 0.041, 0.055, BLACK, RUBBER, FRONT)
			_drum(Vector3(x, 0.427, 0.211), 0.032, 0.012, BONE, IRON, FRONT)
			_box(Vector3(x, 0.446, 0.22), Vector3(0.005, 0.021, 0.005), DARK, RUBBER, 0.0, Vector3(0, 0, -15))
	if not _grade:
		return
	_hose(PackedVector3Array([Vector3(-0.34, 0.49, 0), Vector3(-0.34, 0.653, -0.02),
		Vector3(-0.3, 0.69, -0.025), Vector3(0.3, 0.69, -0.025), Vector3(0.34, 0.65, -0.02),
		Vector3(0.34, 0.49, 0)]), 0.024, BLACK)
	_hose(PackedVector3Array([Vector3(-0.392, 0.49, -0.09), Vector3(-0.541, 0.845, -0.144)]), 0.009, STEEL, IRON)
	_box(Vector3(0, 0.228, 0.173), Vector3(0.251, 0.203, 0.052), BLACK, RUBBER, 0.014)
	_label(Vector3(0, 0.227, 0.201), 0.218, 0.148, Ink.TAPE, OXIDE)
	_label(Vector3(0, 0.424, 0.166), 0.43, 0.077, Ink.DIAL, BLACK)
	if _grade < 2:
		return
	_box(Vector3(0, 0.691, -0.025), Vector3(0.452, 0.063, 0.069), DARK, RUBBER, 0.022)
	_drum(Vector3(-0.54, 0.845, -0.144), 0.014, 0.025, OXIDE, IRON)
	for x: float in [-0.34, 0.34]:
		_box(Vector3(x, 0.521, 0), Vector3(0.076, 0.053, 0.066), STEEL, IRON)
		for dy: float in [0.063, 0.459]:
			_drum(Vector3(x * 1.31, dy, 0.165), 0.012, 0.01, BONE, IRON, FRONT, -1, 6)
	for i: int in 6:
		_box(Vector3(-0.126 + i * 0.05, 0.532, 0.05), Vector3(0.041, 0.043, 0.062), ORANGE if i == 0 else BONE, PAINT)
	_label(Vector3(0, 0.284, -0.153), 0.69, 0.26, Ink.VENTS, TEAL, Vector3(0, 180, 0))
	_label(Vector3(-0.49, 0.27, 0.001) + Vector3.LEFT * 0.013, 0.151, 0.108, Ink.TAG, TEAL, Vector3(0, -90, -7))
	_label(Vector3(0.35, 0.522, -0.072), 0.113, 0.045, Ink.TAG, TEAL, TOP)


func _tapes() -> void:
	# Two overlapping translucent amber shells, one with a trailing loop.
	var n: int = 2 if _grade else 1
	for j: int in n:
		var angle: float = -19.0 if j == 0 else 11.0
		var p := Vector3(-0.055 + j * 0.14, 0.055 + j * 0.11, j * 0.08)
		var b := Basis(Vector3.UP, deg_to_rad(angle))
		_box(p, Vector3(0.84, 0.11, 0.523), Color("bb681a") if j else Color("814025"), AMBER, 0.024, Vector3(0, angle, 0))
		_label(p + Vector3.UP * 0.057, 0.815, 0.5, Ink.TAPE, GOLD, Vector3(-90, angle, 0), AMBER)
		if _grade == 2:
			for side: float in [-1, 1]:
				var spool := p + b * Vector3(0.183 * side, 0.057, 0)
				_drum(spool, 0.048, 0.011, BONE, PAINT)
				_drum(spool + Vector3.UP * 0.006, 0.031, 0.01, DARK, RUBBER, Vector3.ZERO, -1, 6)
			for i: int in 5:
				_box(p + b * Vector3(0.083 * (i - 2), 0.0, 0.26), Vector3(0.041, 0.035, 0.006), BLACK, RUBBER, 0.0, Vector3(0, angle, 0))
	if _grade:
		_hose(PackedVector3Array([Vector3(-0.33, 0.06, 0.075), Vector3(-0.48, 0.01, 0.22),
			Vector3(-0.48, 0.012, 0.365), Vector3(-0.28, 0.042, 0.45), Vector3(-0.11, 0.01, 0.31),
			Vector3(-0.16, 0.046, 0.19)]), 0.012, DARK)


func _reel() -> void:
	_drum(Vector3(0, 0.335, 0), 0.259, 0.525, WIRE, COPPER)
	for y: float in [0.048, 0.62]:
		_drum(Vector3(0, y, 0), 0.376, 0.096, Color("ad7547"), WOOD, Vector3.ZERO, Ink.WOOD, 22)
	if not _grade:
		return
	_drum(Vector3(0, 0.67, 0), 0.105, 0.02, DARK, RUBBER)
	_hose(_coil(Vector3(0, 0.133, 0), 0.268, 0.046 if _grade == 2 else 0.19, 9 if _grade == 2 else 2, 0.73), 0.025, Color("e6884e"), COPPER)
	_hose(PackedVector3Array([Vector3(0.16, 0.32, 0.19), Vector3(0.34, 0.36, 0.195),
		Vector3(0.45, 0.15, 0.11), Vector3(0.46, 0.021, 0.21), Vector3(0.396, 0.021, 0.38),
		Vector3(0.185, 0.044, 0.41)]), 0.022, BLACK)
	_box(Vector3(0.132, 0.052, 0.412), Vector3(0.145, 0.104, 0.114), DARK, RUBBER, 0.02)
	if _grade == 2:
		_hose(_coil(Vector3(0, 0.116, 0), 0.288, 0.109, 4, 1.14), 0.014, OXIDE, COPPER)
		_hose(_coil(Vector3(0, 0.491, 0), 0.279, -0.14, 3, 1.35), 0.013, WIRE, COPPER)
		for z: float in [0.385, 0.443]:
			_box(Vector3(0.02, 0.055, z), Vector3(0.094, 0.017, 0.014), GOLD, IRON)


func _cell() -> void:
	_drum(Vector3(0, 0.452, 0), 0.232, 0.67, BLACK if _grade else Color("397276"), IRON)
	for y: float in [0.103, 0.808]:
		_drum(Vector3(0, y, 0), 0.309, 0.206, BONE, PAINT, Vector3.ZERO, Ink.BOLT)
		if _grade:
			_drum(Vector3(0, y + (0.076 if y < 0.5 else -0.076), 0), 0.315, 0.065, ORANGE, PAINT)
	_drum(Vector3(0, 0.94, 0), 0.135, 0.06, STEEL, IRON)
	if not _grade:
		return
	for k: int in 10:
		var angle: float = 36 * k
		var b := Basis(Vector3.UP, deg_to_rad(angle))
		var rot := Vector3(0, angle, 0)
		_box(b * Vector3(0, 0.452, 0.231), Vector3(0.082, 0.393, 0.022), BLUE, PHOSPHOR, 0.0, rot)
		if _grade == 2:
			_box(b * Vector3(0.073, 0.452, 0.222), Vector3(0.026, 0.533, 0.043), STEEL, IRON, 0.0, rot)
			for y: float in [0.081, 0.84]:
				_box(b * Vector3(0, y, 0.305), Vector3(0.081, 0.048, 0.014), OXIDE, IRON, 0.0, rot)
	if _grade == 2:
		_drum(Vector3(0, 0.452, 0), 0.257, 0.028, DARK, IRON)
		_drum(Vector3(0, 0.979, 0), 0.11, 0.026, BLUE, PHOSPHOR)
		_label(Vector3(0, 0.84, 0.315), 0.117, 0.094, Ink.TAG, BONE)


func _press() -> void:
	_box(Vector3(0, 0.071, 0), Vector3(0.79, 0.142, 0.55), OXIDE, IRON, 0.032)
	_box(Vector3(0, 0.51, -0.19), Vector3(0.5, 0.86, 0.14), GOLD, PAINT, 0.032)
	_box(Vector3(0, 0.94, 0), Vector3(0.704, 0.166, 0.515), GOLD, PAINT, 0.042)
	_drum(Vector3(0, 0.244, 0.077), 0.117, 0.205, Color("ba4026"), PAINT, Vector3(0, 0, 4))
	if not _grade:
		return
	_box(Vector3(0, 0.378, 0.046), Vector3(0.573, 0.097, 0.39), STEEL, IRON, 0.023)
	_drum(Vector3(0, 0.649, 0.054), 0.082, 0.46, BLACK, IRON)
	_hose(_coil(Vector3(0, 0.444, 0.055), 0.137, 0.09 if _grade == 2 else 0.187, 5 if _grade == 2 else 2), 0.03, STEEL, IRON)
	_hose(PackedVector3Array([Vector3(0.267, 0.902, 0.12), Vector3(0.44, 0.93, 0.12),
		Vector3(0.65, 0.611, 0.198)]), 0.029, OXIDE, IRON)
	_label(Vector3(0, 0.943, 0.26), 0.57, 0.079, Ink.CAUTION, GOLD)
	_label(Vector3(0, 0.377, 0.243), 0.48, 0.06, Ink.CAUTION, STEEL)
	_label(Vector3(0, 0.232, 0.198), 0.145, 0.148, Ink.SODA, OXIDE, Vector3(0, 0, 5))
	if _grade == 2:
		for sign_x: float in [-1, 1]:
			_drum(Vector3(sign_x * 0.236, 0.499, 0.058), 0.029, 0.74, STEEL, IRON)
			_drum(Vector3(sign_x * 0.293, 0.069, 0.27), 0.031, 0.027, DARK, IRON, FRONT, -1, 6)
			_box(Vector3(sign_x * 0.315, 0.937, 0.018), Vector3(0.043, 0.173, 0.426), OXIDE)
		_box(Vector3(0.66, 0.602, 0.202), Vector3(0.108, 0.164, 0.094), Color("b7341f"), RUBBER, 0.036, Vector3(0, 0, 35))
		for y: float in [0.156, 0.317]:
			_drum(Vector3(0, y, 0.077), 0.125, 0.017, STEEL, IRON, Vector3(0, 0, -6))
		_drum(Vector3(0, 0.23, 0.066), 0.125, 0.022, Color("962815"), IRON, Vector3(6, 0, 19))
		_label(Vector3(-0.132, 1.026, 0.019), 0.162, 0.132, Ink.BOLT, GOLD, TOP)


# A folded leaf with two differently lit halves. Both sides are visible above the split jug.
func _blade(start: Vector3, tip: Vector3, width: Vector3, tint: Color) -> void:
	var center := start.lerp(tip, 0.45)
	for side: float in [-1, 1]:
		var edge := center + width * side - Vector3.UP * width.length() * 0.28
		var n := (edge - start).cross(tip - start).normalized()
		if n.y < 0.0:
			n = -n
		var base := _v.size()
		for p: Vector3 in [start, edge, tip]:
			_vert(p, n, tint, LEAF)
		for i: int in [0, 1, 2, 2, 1, 0]:
			_i.append(base + i)


func _jug() -> void:
	var aqua := Color("6bb1a6")
	var rim := Color("a6d7c5")
	_drum(Vector3(0, 0.143, 0), 0.292, 0.286, aqua, GLASS, Vector3.ZERO, -1, 18)
	_drum(Vector3(0, 0.294, 0), 0.263, 0.047, DARK, RUBBER)
	if _grade:
		# Back of the bottle and the torn-off shoulder. The open front
		# exposes the soil and young fronds without a transparent draw pass.
		var shell := KitMesh.lathe(PackedVector3Array([Vector3(0.29, 0.265, 0), Vector3(0.29, 0.534, 0),
			Vector3(0.255, 0.636, 0), Vector3(0.115, 0.736, 0)]), 12 if _grade == 2 else 6, 205.0)
		_part(shell[0], shell[1], shell[4], KitMesh.xf(Vector3.ZERO, Vector3(0, 192.5, 0)), aqua, GLASS)
		_drum(Vector3(0, 0.759, 0), 0.119, 0.081, rim, GLASS)
		_hose(PackedVector3Array([Vector3(0.079, 0.735, -0.028), Vector3(0.221, 0.736, -0.026),
			Vector3(0.3, 0.637, -0.027), Vector3(0.28, 0.513, -0.028)]), 0.033, aqua, GLASS)
		if _grade == 2:
			# A subtle aqua back wall visible through the torn-out front.
			# Reverse just the interior triangles to retain one opaque surface.
			var inside: PackedInt32Array = shell[4].duplicate()
			inside.reverse()
			var normals: PackedVector3Array = shell[1].duplicate()
			for i: int in normals.size():
				normals[i] = -normals[i]
			_part(shell[0], normals, inside, KitMesh.xf(Vector3.ZERO, Vector3(0, 192.5, 0)), Color("487779"), GLASS)
			_drum(Vector3(0, 0.795, 0), 0.133, 0.035, TEAL, GLASS)
			_drum(Vector3(0, 0.815, 0), 0.094, 0.007, DARK, RUBBER)
			_drum(Vector3(0, 0.033, 0), 0.304, 0.045, rim, GLASS)
			_drum(Vector3(0, 0.283, 0), 0.296, 0.027, rim, GLASS)
			_hose(PackedVector3Array([Vector3(-0.11, 0.741, 0.026), Vector3(-0.25, 0.634, 0.055),
				Vector3(-0.28, 0.51, 0.064), Vector3(-0.281, 0.344, 0.063), Vector3(-0.249, 0.281, 0.15)]), 0.012, rim, GLASS)
			_hose(PackedVector3Array([Vector3(0.11, 0.738, 0.026), Vector3(0.246, 0.634, 0.055),
				Vector3(0.28, 0.516, 0.064), Vector3(0.281, 0.394, 0.063), Vector3(0.241, 0.281, 0.156)]), 0.01, rim, GLASS)
			_label(Vector3(-0.02, 0.169, 0.295), 0.193, 0.117, Ink.TAG, aqua, Vector3(0, 0, -7))
	var stems: int = 10 if _grade == 2 else 6 if _grade else 3
	for k: int in stems:
		var axis := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(k * 137.5))
		var sideways := axis.cross(Vector3.UP)
		var root := Vector3(0, 0.308, 0.116) + axis * 0.07
		var tip := root + axis * (0.231 + 0.051 * (k % 3)) + Vector3.UP * (0.267 + 0.09 * (k % 5))
		var color := LIME if k % 3 == 0 else MOSS
		if _grade < 2:
			_blade(root, tip, sideways * 0.105, color)
			continue
		var bend := root.lerp(tip, 0.52) + Vector3.UP * 0.093
		_hose(PackedVector3Array([root, bend, tip]), 0.009, MOSS)
		for j: int in 5:
			var q: float = 0.19 + j * 0.153
			var a := root.lerp(bend, q * 2.0) if q < 0.5 else bend.lerp(tip, (q - 0.5) * 2.0)
			for side: float in [-1, 1]:
				var edge := a + sideways * side * (0.141 - j * 0.016) + axis * 0.084 + Vector3.UP * (0.081 - j * 0.018)
				_blade(a, edge, axis * 0.039 + Vector3.UP * 0.01, color.lightened(j * 0.044))
		_blade(bend.lerp(tip, 0.86), tip + axis * 0.097, sideways * 0.042, LIME)


func _tube() -> void:
	var walnut := Color("855035")
	_box(Vector3(0, 0.343, 0.02), Vector3(0.887, 0.686, 0.543), walnut, PAINT, 0.08)
	if _grade:
		_box(Vector3(0, 0.336, -0.269), Vector3(0.49, 0.423, 0.218), DARK, RUBBER, 0.071)
		_box(Vector3(-0.067, 0.346, 0.302), Vector3(0.648, 0.546, 0.11), Color("ce9962"), WOOD, 0.049)
		_box(Vector3(-0.067, 0.346, 0.358), Vector3(0.601, 0.499, 0.048), BLACK, RUBBER, 0.022)
	_label(Vector3(-0.067, 0.346, 0.384 if _grade else 0.295), 0.547, 0.439, Ink.SMILE, BLACK, Vector3.ZERO, PHOSPHOR)
	if not _grade:
		return
	for side: float in [-1, 1]:
		_hose(PackedVector3Array([Vector3(0.074, 0.665, -0.073),
			Vector3(0.074 + side * 0.249, 1.048 + 0.069 * side, -0.1)]), 0.014, STEEL, IRON)
		_drum(Vector3(0.333, 0.425 + 0.076 * side, 0.302), 0.051, 0.054, BONE, IRON, FRONT)
		_box(Vector3(0.333, 0.425 + 0.076 * side, 0.331), Vector3(0.016, 0.084, 0.011), BLACK, RUBBER, 0.0, Vector3(0, 0, 24 * side))
	_label(Vector3(0.333, 0.191, 0.294), 0.112, 0.161, Ink.VENTS, walnut, Vector3(0, 0, 90))
	if _grade == 2:
		_drum(Vector3(0.074, 0.687, -0.073), 0.093, 0.062, DARK)
		for side: float in [-1, 1]:
			_drum(Vector3(0.074 + side * 0.249, 1.048 + 0.069 * side, -0.1), 0.022, 0.044, OXIDE, PAINT, Vector3.ZERO, -1, 8)
		_label(Vector3(0.446, 0.337, 0), 0.295, 0.267, Ink.VENTS, walnut, Vector3(0, 90, 0))
		_label(Vector3(0, 0.362, -0.381), 0.251, 0.118, Ink.TAG, DARK, Vector3(0, 180, 2))
		for k: int in 15:
			var p := Vector3(-0.348 + (k % 6) * 0.064, 0.689, 0.024 + sin(k * 4.31) * 0.128)
			var moss := MOSS if k % 4 else LIME
			_drum(p, 0.083, 0.039 + 0.031 * absf(sin(k)), moss, LEAF, Vector3(6, 0, -7), -1, 6, 0.042)
			_blade(p, p + Vector3(0.056 * cos(k), 0.114, 0.08), Vector3.RIGHT * 0.04, LIME)
		_hose(PackedVector3Array([Vector3(-0.21, 0.698, 0.063), Vector3(-0.374, 0.704, 0.182),
			Vector3(-0.446, 0.601, 0.199), Vector3(-0.46, 0.434, 0.227)]), 0.012, MOSS, LEAF)
		for j: int in 4:
			var a := Vector3(-0.45, 0.611 - j * 0.052, 0.205)
			_blade(a, a + Vector3(-0.03, -0.108, -0.1 if j % 2 else 0.08), Vector3.BACK * 0.05, LIME)


func _bin() -> void:
	_box(Vector3(0, 0.148, 0), Vector3(0.944, 0.296, 0.63), BONE, PAINT, 0.037)
	_label(Vector3(0, 0.145, 0.318), 0.231, 0.235, Ink.RECYCLE, BONE)
	if _grade:
		_box(Vector3(0, 0.318, 0), Vector3(1, 0.067, 0.684), ORANGE, PAINT, 0.024)
		_box(Vector3(0, 0.352, 0), Vector3(0.907, 0.008, 0.597), DARK, RUBBER)
	# A tilted pair of old optic pods above the lip.
	for x: float in [-0.131, 0.098]:
		_drum(Vector3(x, 0.429 if _grade else 0.34, 0.071), 0.128, 0.205, STEEL, IRON, FRONT)
		if _grade:
			_drum(Vector3(x, 0.43, 0.177), 0.083, 0.039, BLACK, RUBBER, FRONT)
			_drum(Vector3(x, 0.431, 0.202), 0.046, 0.018, BLUE, PHOSPHOR, FRONT)
	if not _grade:
		return
	_box(Vector3(0.121, 0.508, -0.183), Vector3(0.35, 0.361, 0.025), TEAL, PAINT, 0.0, Vector3(-9, 0, -14))
	_label(Vector3(0.122, 0.511, -0.166), 0.332, 0.328, Ink.BOARD, TEAL, Vector3(-9, 0, -14))
	_drum(Vector3(-0.312, 0.443, -0.093), 0.087, 0.264, GOLD, PAINT, Vector3(6, 0, 22))
	if _grade < 2:
		return
	for side: float in [-1, 1]:
		_box(Vector3(side * 0.357, 0.158, 0.313), Vector3(0.069, 0.275, 0.047), STEEL, IRON)
		_drum(Vector3(side * 0.357, 0.209, 0.341), 0.016, 0.012, DARK, IRON, FRONT, -1, 6)
		_box(Vector3(side * 0.477, 0.224, 0), Vector3(0.014, 0.075, 0.236), BLACK, RUBBER)
	_label(Vector3(-0.216, 0.167, 0.318), 0.145, 0.096, Ink.TAG, BONE, Vector3(0, 0, 8))
	var hub := Vector3(0.313, 0.452, 0.073)
	_drum(hub, 0.116, 0.061, WIRE, COPPER, FRONT)
	_drum(hub + Vector3.BACK * 0.032, 0.055, 0.018, BLACK, RUBBER, FRONT)
	for k: int in 10:
		var angle: float = k * 36.0
		_box(hub + Vector3.UP.rotated(Vector3.BACK, deg_to_rad(angle)) * 0.126,
			Vector3(0.041, 0.045, 0.048), WIRE, COPPER, 0.0, Vector3(0, 0, angle))
	_hose(PackedVector3Array([Vector3(-0.352, 0.381, 0.155), Vector3(-0.414, 0.58, -0.003),
		Vector3(-0.345, 0.688, -0.133), Vector3(-0.21, 0.677, -0.132), Vector3(-0.135, 0.583, -0.125),
		Vector3(-0.117, 0.356, -0.128)]), 0.022, OXIDE, COPPER)


# Soft plastic and paper. One surface and one pickup including the contents.
# Keep the lids below the bent rims so the vessels have a dark interior.
func _panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color,
		finish: int = RUBBER, label: int = -1, folded: bool = false) -> void:
	var first := _v.size()
	var normal := (c - a).cross(b - d).normalized()
	_vert(a, normal, tint, finish, _print_uv(label, Vector2.ZERO))
	_vert(b, normal, tint, finish, _print_uv(label, Vector2.RIGHT))
	_vert(c, normal, tint, finish, _print_uv(label, Vector2.ONE))
	_vert(d, normal, tint, finish, _print_uv(label, Vector2.DOWN))
	for j: int in [0, 1, 2, 2, 3, 0]:
		_i.append(first + j)
	if folded:
		_panel(a, d, c, b, tint.darkened(0.13), finish)


func _lining(ring: PackedVector3Array, depth: float, tint: Color = DARK) -> void:
	var first := _v.size()
	var center := Vector3.ZERO
	for pt: Vector3 in ring:
		center += pt
		_vert(pt, Vector3.UP, tint, RUBBER)
	_vert(center / ring.size() - Vector3.UP * depth, Vector3.UP, BLACK, RUBBER)
	for j: int in ring.size():
		_i.append(first + (j + 1) % ring.size())
		_i.append(first + j)
		_i.append(first + ring.size())


func _lid(ring: PackedVector3Array, tint: Color, finish: int, underside: bool = false) -> void:
	var first := _v.size()
	var normal := (ring[1] - ring[0]).cross(ring[2] - ring[0]).normalized()
	for pt: Vector3 in ring:
		_vert(pt, -normal if underside else normal, tint, finish)
	for j: int in range(1, ring.size() - 1):
		_i.append(first)
		_i.append(first + (j if underside else j + 1))
		_i.append(first + (j + 1 if underside else j))


func _bottle(p: Vector3, tilt: Vector3, r: float, h: float, shell: Color, cap: Color, sides: int,
		finish: int = AMBER, label: int = Ink.TAG) -> void:
	var frame := KitMesh.xf(p, tilt)
	var steps := [Vector2(0, 1), Vector2(0.64, 1), Vector2(0.84, 0.44), Vector2(1, 0.44)]
	if not _grade:
		steps.remove_at(2)
		sides = 3
	var below := PackedVector3Array()
	for k: int in steps.size():
		var row := PackedVector3Array()
		var profile: Vector2 = steps[k]
		for j: int in sides:
			var a := j * TAU / sides
			row.append(frame * Vector3(r * sin(a) * profile.y, h * profile.x, r * cos(a) * profile.y))
		if k > 0:
			var center := frame * Vector3(0, h * profile.x, 0)
			for j: int in sides:
				var next := (j + 1) % sides
				var stamp := label if _grade and k == 1 and j == sides - 1 else -1
				var shade := cap if k == 3 else shell
				if finish == GLASS and stamp >= 0:
					# One small paper label between the shoulder and steel strap.
					var a := row[j].lerp(below[j], 0.09)
					var b := row[next].lerp(below[next], 0.09)
					var c := row[next].lerp(below[next], 0.42)
					var d := row[j].lerp(below[j], 0.42)
					_panel(row[j], row[next], b, a, shade, finish)
					_panel(a, b, c, d, BONE, RUBBER, stamp)
					_panel(d, c, below[next], below[j], shade, finish)
				else:
					_panel(row[j], row[next], below[next], below[j], shade, finish, stamp)
				# Smooth the spun plastic all round. The creases are the rings only.
				if _grade:
					var rise := frame.basis.y * (0.55 if k == 2 else 0.0)
					_n[-4] = ((row[j] - center).normalized() + rise).normalized()
					_n[-3] = ((row[next] - center).normalized() + rise).normalized()
					_n[-2] = _n[-3]
					_n[-1] = _n[-4]
		below = row
	_lid(below, cap, finish)


func _bottle_carrier() -> void:
	# Three deposit bottles in a narrow steel caddy. The necks and raised
	# bail must survive the far band, where the labels are subpixel.
	_bottle(Vector3(-0.098, 0.023, 0.004), Vector3(-1, 12, 3), 0.046, 0.261, Color("485e35"), Color("43502a"), 7, GLASS, -1)
	_bottle(Vector3(0, 0.025, 0), Vector3(2, 32, -2), 0.048, 0.304, Color("256564"), Color("34504b"), 7, GLASS)
	_bottle(Vector3(0.101, 0.023, -0.004), Vector3(-3, 15, -3), 0.044, 0.227, Color("784322"), Color("683718"), 7, GLASS, -1)
	_box(Vector3(0, 0.016, 0), Vector3(0.314, 0.032, 0.122), STEEL, IRON)
	# Include the wood grip's height in the distant top strip.
	var height := 0.361 if _grade else 0.373
	var bail := PackedVector3Array([Vector3(-0.153, 0.022, -0.025), Vector3(-0.151, height, -0.039),
		Vector3(0.153, height, -0.039), Vector3(0.153, 0.022, -0.025)])
	if not _grade:
		for i: int in 3:
			var w: Vector3 = [Vector3.RIGHT, Vector3.DOWN, Vector3.LEFT][i]
			w *= 0.013
			_panel(bail[i], bail[i + 1], bail[i + 1] + w, bail[i] + w, STEEL, IRON, -1, true)
		return
	_hose(bail, 0.006, STEEL, IRON)
	_box(Vector3(0, 0.361, -0.039), Vector3(0.134, 0.024, 0.022), Color("b97a39"), WOOD)
	var collar := [Vector3(-0.153, 0.116, 0.056), Vector3(0.153, 0.116, 0.056),
		Vector3(0.153, 0.116, -0.056), Vector3(-0.153, 0.116, -0.056)]
	for j: int in 4:
		var a: Vector3 = collar[j]
		var b: Vector3 = collar[(j + 1) % 4]
		_panel(a, b, b - Vector3.UP * 0.028, a - Vector3.UP * 0.028, STEEL, IRON, -1, true)


func _wash_pail() -> void:
	# A dent in the lip, salt streaks on the moulded rim, a wire handle
	# fallen against the outside. The brush leans against the opposite side.
	var sides := 10 if _grade else 6
	var foot := PackedVector3Array()
	var shell := PackedVector3Array()
	var rim := PackedVector3Array()
	for j: int in sides:
		var a := TAU * j / sides
		var radial := Vector3(sin(a), 0, cos(a))
		foot.append(radial * 0.107)
		shell.append(radial * (0.115 if j == 2 else 0.136) + Vector3.UP * 0.228)
		rim.append(shell[j] + radial * 0.008 + Vector3.UP * (0.012 if j == 2 else 0.021))
	for j: int in sides:
		var n := (j + 1) % sides
		_panel(shell[j], shell[n], foot[n], foot[j], Color("487e8b"), AMBER)
		_n[-4] = foot[j].normalized()
		_n[-3] = foot[n].normalized()
		_n[-2] = _n[-3]
		_n[-1] = _n[-4]
		_panel(rim[j], rim[n], shell[n], shell[j], Color("8ab4b8"), AMBER)
		if _grade:
			var edge := Vector3.UP * 0.047
			_panel(shell[j], shell[n], rim[n] - edge, rim[j] - edge, Color("376573"), AMBER)
			_panel(rim[j] - edge, rim[n] - edge, shell[n] - edge, shell[j] - edge, Color("2d5053"), AMBER)
	_lid(foot, Color("39606d"), RUBBER, true)
	_lining(rim, 0.163)
	var angle := Vector3(6, -12, -26)
	var brush := KitMesh.xf(Vector3(0.024, 0.263, -0.037), angle)
	var stick := Vector3(0.044, 0.256, 0.033) if _grade else Vector3(0.058, 0.279, 0.033)
	_box(brush.origin, stick, Color("c49765"), WOOD, 0, angle)
	if not _grade:
		return
	_box(brush * Vector3(0, 0.088, 0), Vector3(0.077, 0.094, 0.036), Color("ba7944"), WOOD, 0, angle)
	_box(brush * Vector3(0, 0.088, 0.038), Vector3(0.073, 0.091, 0.052), BONE, RUBBER, 0, angle)
	_hose(PackedVector3Array([Vector3(-0.134, 0.211, 0), Vector3(-0.147, 0.106, 0.108),
		Vector3(-0.082, 0.063, 0.142), Vector3(0.082, 0.063, 0.142),
		Vector3(0.147, 0.106, 0.108), Vector3(0.134, 0.211, 0)]), 0.005, STEEL, IRON)
	_box(Vector3(0, 0.063, 0.142), Vector3(0.104, 0.021, 0.021), DARK, RUBBER)
	for side: float in [-1, 1]:
		_box(Vector3(0.132 * side, 0.212, 0), Vector3(0.025, 0.029, 0.025), STEEL, IRON)


func _boot_pair() -> void:
	# Splayed rubber boots. One shaft has folded down. Each ring stores the
	# width, rise, length and toe offset above the same pair of worn soles.
	var rings := [
		Vector4(0.057, 0, 0.142, 0.073), Vector4(0.059, 0.025, 0.143, 0.073),
		Vector4(0.056, 0.058, 0.133, 0.067), Vector4(0.047, 0.12, 0.067, 0.003),
		Vector4(0.054, 0.23, 0.065, -0.008), Vector4(0.06, 0.327, 0.069, -0.008),
		Vector4(0.062, 0.357, 0.07, -0.008)]
	var colours := [BLACK, Color("715536"), Color("32463a"), Color("2b5146"),
		Color("386256"), Color("416c5a"), Color("bd914d")]
	var sides := 7 if _grade else 4
	for side: int in [-1, 1]:
		var frame := KitMesh.xf(Vector3(side * 0.077, 0, side * 0.032), Vector3(0, side * 14, 0))
		var below := PackedVector3Array()
		for k: int in rings.size():
			if not _grade and k in [1, 4, 5]:
				continue
			var band := PackedVector3Array()
			var p: Vector4 = rings[k]
			if k > 3 and side == 1:
				p.y = 0.12 + (p.y - 0.12) * 0.61
				p.x *= 1.09
			for j: int in sides:
				var a := TAU * (j + 0.5) / sides
				var x := sin(a) * p.x
				var z := cos(a) * p.z + p.w
				var y := p.y
				if k >= 4:
					x += side * (0.012 if k == 4 else 0.006)
					y += 0.009 * sin(a + side)
				band.append(frame * Vector3(x, y, z))
			if k == 0:
				_lid(band, BLACK, RUBBER, true)
			else:
				var tint: Color = colours[k] if _grade or k != 6 else colours[5]
				for j: int in sides:
					var n := (j + 1) % sides
					_panel(band[j], band[n], below[n], below[j], tint, RUBBER)
					var normal := (band[n] - band[j - 1]).cross(band[j] - below[j]).normalized()
					var next := (band[(n + 1) % sides] - band[j]).cross(band[n] - below[n]).normalized()
					_n[-4] = normal
					_n[-3] = next
					_n[-2] = next
					_n[-1] = normal
			below = band
		_lining(below, 0.093, Color("171c1c"))


func _returns_sack() -> void:
	var rim := PackedVector3Array([
		Vector3(-0.116, 0.237, 0.15), Vector3(0.108, 0.219, 0.137), Vector3(0.187, 0.304, 0.095),
		Vector3(0.167, 0.296, -0.112), Vector3(0.112, 0.23, -0.151), Vector3(-0.095, 0.269, -0.14),
		Vector3(-0.196, 0.289, -0.093), Vector3(-0.183, 0.28, 0.105)])
	var foot := PackedVector3Array()
	var hem := PackedVector3Array()
	var fold := PackedVector3Array()
	for j: int in rim.size():
		var q := rim[j] * Vector3(1, 0, 1)
		foot.append(q * (0.92 if _grade else 1.1))
		hem.append(q * 1.18 + Vector3.UP * (0.072 + 0.012 * sin(j * 2.7)))
		fold.append(q * 1.11 + Vector3.UP * (rim[j].y - 0.031))
	for j: int in rim.size():
		var next := (j + 1) % rim.size()
		if _grade:
			_panel(hem[j], hem[next], foot[next], foot[j], OXIDE, CANVAS)
			if j == 0:
				# Keep the return mark square on the wide, stretched panel.
				var a := fold[j].lerp(fold[next], 0.24)
				var b := fold[j].lerp(fold[next], 0.76)
				var c := hem[j].lerp(hem[next], 0.76)
				var d := hem[j].lerp(hem[next], 0.24)
				_panel(fold[j], a, d, hem[j], WIRE, CANVAS)
				_panel(a, b, c, d, BONE, AMBER, Ink.RECYCLE)
				_panel(b, fold[next], hem[next], c, WIRE, CANVAS)
			else:
				_panel(fold[j], fold[next], hem[next], hem[j], ORANGE, CANVAS)
			_panel(rim[j], rim[next], fold[next], fold[j], GOLD, CANVAS)
		else:
			_panel(rim[j], rim[next], foot[next], foot[j], WIRE if j % 4 == 0 else ORANGE, CANVAS)
	_lining(rim, 0.095)
	if _grade:
		_lid(foot, OXIDE, CANVAS, true)
		# The carrier's handles have been twisted and pulled to opposite sides.
		for side: int in [2, 6]:
			var a := rim[side]
			var b := rim[side + 1]
			var last := a
			var span := (b - a) * 0.21
			for j: int in range(1, 5):
				var t := j * 0.25
				var rise := sin(PI * t)
				var point := a.lerp(b, t) + Vector3(0.054 if side == 2 else -0.037, 0.093, 0.026) * rise
				var width := (b - a) * (0.21 * cos(PI * t)) + Vector3(0.007, -0.029, 0) * rise
				_panel(last, point, point + width, last + span, GOLD, CANVAS, -1, true)
				last = point
				span = width
		_bottle(Vector3(0.019, 0.141, 0.065), Vector3(3, -10, -6), 0.054, 0.219, Color("71953d"), BONE, 4)
	_bottle(Vector3(-0.066, 0.15, -0.033), Vector3(-6, 16, 11), 0.09, 0.364, BONE, Color("bc3925"), 6, DETERGENT)
	_bottle(Vector3(0.085, 0.143, -0.031), Vector3(-13, 6, -14), 0.068, 0.287, TEAL, GOLD, 6)


func _map_roll(p: Vector3, rot: Vector3, tint: Color, r: float, h: float) -> void:
	var xf := KitMesh.xf(p, rot)
	var sides := 6 if _grade else 4
	var rim := PackedVector3Array()
	var bottom := PackedVector3Array()
	for j: int in sides:
		var xz := Vector3(sin(j * TAU / sides), 0, cos(j * TAU / sides)) * r
		rim.append(xf * (xz + Vector3.UP * h))
		bottom.append(xf * xz)
	var c := xf * (Vector3.UP * h)
	for j: int in sides:
		var next := (j + 1) % sides
		_panel(rim[j], rim[next], bottom[next], bottom[j], tint)
		if _grade:
			_panel(rim[next], rim[j], rim[j].lerp(c, 0.4), rim[next].lerp(c, 0.4), BONE)
			var a := bottom[j].lerp(rim[j], 0.68)
			var b := bottom[next].lerp(rim[next], 0.68)
			var out := (b - a).cross(xf.basis.y).normalized() * 0.0006
			_panel(a + out, b + out, b + out - xf.basis.y * 0.019, a + out - xf.basis.y * 0.019, OXIDE)
	if _grade:
		for j: int in sides:
			rim[j] = rim[j].lerp(c, 0.4)
	_lid(rim, DARK, RUBBER)


# Cream pages inside cloth bindings with gold foil across the cover.
func _book(p: Vector3, sz: Vector3, rot: Vector3, tint: Color) -> void:
	_box(p, sz, tint, RUBBER, 0.0, rot)
	if not _grade:
		return
	var xf := KitMesh.xf(p, rot)
	var a := xf * Vector3(-sz.x * 0.43, sz.y * 0.5 + 0.0008, -sz.z * 0.43)
	var b := xf * Vector3(sz.x * 0.5 + 0.0008, sz.y * 0.5 + 0.0008, -sz.z * 0.43)
	var c := xf.basis.z * sz.z * 0.86
	_panel(a, b, b + c, a + c, BONE)
	_panel(b + c, b, b - xf.basis.y * sz.y, b + c - xf.basis.y * sz.y, BONE)
	var edge := xf * Vector3(-sz.x * 0.43, sz.y * 0.36, sz.z * 0.5 + 0.0008)
	var end := edge + xf.basis.x * sz.x * 0.86
	_panel(edge, end, end - xf.basis.y * 0.009, edge - xf.basis.y * 0.009, GOLD)


func _maps_carton() -> void:
	var kraft := Color("b27a49")
	var rim := PackedVector3Array([Vector3(-0.177, 0.198, 0.133), Vector3(0.176, 0.18, 0.133),
		Vector3(0.176, 0.19, -0.132), Vector3(-0.177, 0.203, -0.132)])
	var ends := PackedVector3Array([Vector3(-0.173, 0.148, 0.23), Vector3(0.249, 0.253, 0.124),
		Vector3(0.176, 0.301, -0.173), Vector3(-0.26, 0.147, -0.132)])
	var tips := PackedVector3Array([Vector3(0.153, 0.17, 0.24), Vector3(0.266, 0.228, -0.122),
		Vector3(-0.156, 0.274, -0.209), Vector3(-0.276, 0.18, 0.12)])
	var foot := PackedVector3Array()
	for top: Vector3 in rim:
		foot.append(Vector3(top.x, 0, top.z))
	for j: int in 4:
		var next := (j + 1) % 4
		_panel(rim[j], rim[next], foot[next], foot[j], kraft)
		if j == 0 and _grade:
			# The front flap tore to the fold. One half has curled back.
			var rip := rim[j].lerp(rim[next], 0.65)
			var left := ends[j].lerp(tips[j], 0.62)
			var right := ends[j].lerp(tips[j], 0.69) + Vector3(0.0, 0.044, -0.019)
			_panel(ends[j], left, rip, rim[j], kraft.lightened(0.13), RUBBER, -1, true)
			_panel(right, tips[j], rim[next], rip, kraft.lightened(0.21), RUBBER, -1, true)
		else:
			_panel(ends[j], tips[j], rim[next], rim[j], kraft.lightened(0.13), RUBBER, -1, true)
	_lid(foot, DARK, RUBBER, true)
	_lining(rim, 0.08)
	_book(Vector3(0.027, 0.243, -0.076), Vector3(0.194, 0.249, 0.051), Vector3(-7, -6, -14), Color("275576"))
	_map_roll(Vector3(-0.091, 0.143, -0.034), Vector3(-9, 0, 19), BONE, 0.043, 0.302)
	if not _grade:
		return
	_book(Vector3(0.045, 0.217, 0.042), Vector3(0.158, 0.183, 0.049), Vector3(14, 8, 9), OXIDE)
	_map_roll(Vector3(-0.091, 0.146, 0.056), Vector3(13, 7, 9), Color("548e9a"), 0.038, 0.233)
	_label(Vector3(-0.032, 0.083, 0.134), 0.132, 0.062, Ink.TAG, kraft, Vector3(0, 0, -4), RUBBER)
	_label(Vector3(0.016, 0.107, -0.133), 0.094, 0.092, Ink.RECYCLE, kraft, Vector3(0, 180, 0), RUBBER)
	for j: int in [1, 3]:
		var dir := 1.0 if j == 1 else -1.0
		var start := rim[j].lerp(rim[(j + 1) % 4], 0.42) + Vector3.RIGHT * 0.001 * dir
		var finish := start + Vector3.FORWARD * 0.051 * dir
		_panel(start, finish, finish - Vector3.UP * 0.126, start - Vector3.UP * 0.118, Color("cb9959"))
		var edge := ends[j].lerp(tips[j], 0.4) + Vector3.DOWN * 0.001
		_panel(edge, edge + Vector3.FORWARD * 0.05 * dir, finish, start, Color("cb9959"))


func _spent_bottles() -> void:
	# Two empties rolled heel to neck, with the paper seals facing up.
	var sides := 6 if _grade else 4
	var profile := [Vector2(0, 1), Vector2(0.044, 1), Vector2(0.128, 1), Vector2(0.174, 1),
		Vector2(0.226, 0.39), Vector2(0.272, 0.34), Vector2(0.278, 0.46), Vector2(0.295, 0.41)]
	if not _grade:
		profile = [profile[0], profile[3], profile[4], profile[7]]
	for green: bool in [false, true]:
		var r := 0.068 if green else 0.070
		var heel := Vector3(0.154, r, 0.063) if green else Vector3(-0.155, r, -0.071)
		var frame := KitMesh.xf(heel, Vector3(0, 6, 90) if green else Vector3(0, -3, -90))
		var glass := Color("307858") if green else Color("a45520")
		var crown := GOLD if green else Color("cb4431")
		var below := PackedVector3Array()
		for k: int in profile.size():
			var step: Vector2 = profile[k]
			var row := PackedVector3Array()
			for j: int in sides:
				var a := (j + (0.5 if _grade else 0.0)) * TAU / sides
				# The fluted skirt catches light beneath a flat crown.
				var radius := r * (0.39 if k == 6 and j % 2 else step.y)
				row.append(frame * Vector3(radius * sin(a), step.x, radius * cos(a)))
			if k == 0:
				_lid(row, glass.darkened(0.18), GLASS, true)
			else:
				var paper := _grade > 0 and k == 2
				var tint := (BONE if green else OXIDE) if paper else (crown if k >= 6 else glass)
				var finish := RUBBER if paper else (IRON if k >= 6 else GLASS)
				var center := frame * Vector3(0, step.x, 0)
				for j: int in sides:
					var next := (j + 1) % sides
					_panel(row[j], row[next], below[next], below[j], tint, finish)
					if paper:
						var half := j - (0 if green else 3)
						if half == 0 or half == 1:
							var print_id := Ink.RECYCLE if green else Ink.SODA
							for corner: int in 4:
								var u := 1 if corner in [1, 2] else 0
								_uv[-4 + corner] = _print_uv(print_id, Vector2((half + u) * 0.5, int(corner >= 2)))
					if k <= (3 if _grade else 1):
						_n[-4] = (row[j] - center).normalized()
						_n[-3] = (row[next] - center).normalized()
						_n[-2] = _n[-3]
						_n[-1] = _n[-4]
			below = row
		_lid(below, crown, IRON)


func _net_float() -> void:
	# Sea glass darkens towards the foot. Stagger successive rings by
	# half a facet so the diamond net can follow the glass edges exactly.
	var sides := 6
	var profile := [Vector2(0.047, 0.0), Vector2(0.117, 0.042), Vector2(0.15, 0.128),
		Vector2(0.111, 0.219), Vector2(0.035, 0.255)]
	var glass := [Color("123c39"), Color("166354"), Color("278579"), Color("61ac98"), Color("94c3a6")]
	var centre := Vector3.UP * 0.128
	var base := _v.size()
	for k: int in profile.size():
		var step: Vector2 = profile[k]
		for j: int in sides:
			var a := (j + 0.5 * k) * TAU / sides + (0.0 if _grade else PI / 12.0)
			var radius := step.x if _grade or k != 2 else 0.16
			var p := Vector3(sin(a) * radius, step.y, cos(a) * radius)
			var tint: Color = glass[k]
			_vert(p, (p - centre).normalized(), tint.lightened(0.055 * maxf(0.0, sin(a * 3.0 + k))), GLASS)
	for k: int in 4:
		var lo := base + k * sides
		var hi := lo + sides
		for j: int in sides:
			var next := (j + 1) % sides
			_i.append_array([lo + j, hi + j, lo + next, lo + next, hi + j, hi + next])
			if not _grade:
				continue
			for end: int in [lo + j, lo + next]:
				var a := _v[end] + _n[end] * 0.003
				a.y = maxf(a.y, 0.006)
				var b := _v[hi + j] + _n[hi + j] * 0.003
				var width := (b - a).cross(a.lerp(b, 0.5) - centre).normalized() * 0.006
				_panel(a - width, b - width, b + width, a + width, Color("d9b778") if end == lo + j else Color("9f7346"), WOOD)
			if k == 1 and j % 2 == 0:
				var knot := _v[hi + j] + _n[hi + j] * 0.006
				var side := Vector3.UP.cross(_n[hi + j]) * 0.014
				var rise := Vector3.UP * 0.012
				_panel(knot + rise, knot + side, knot - rise, knot - side, Color("80502e"), WOOD)
	_lid(_v.slice(base + 4 * sides, base + 5 * sides), glass[4], GLASS)
	if _grade:
		_lid(_v.slice(base, base + sides), glass[0], GLASS, true)
		# The hauling eye is tied around the stopper and the shoulder knot.
		var line := KitMesh.sweep(PackedVector3Array([Vector3(0.016, 0.26, 0.0),
			Vector3(0.075, 0.283, 0.014), Vector3(0.10, 0.216, 0.041)]), 0.009, 3)
		_part(line[0], line[1], line[4], Transform3D.IDENTITY, Color("ba8b54"), WOOD)
	var cork := PackedVector3Array()
	var cuts := 5 if _grade else 4
	for j: int in cuts:
		var a := j * TAU / cuts
		cork.append(Vector3(0.026 * sin(a), 0.293, 0.026 * cos(a)))
	for j: int in cuts:
		var a := cork[j]
		var b := cork[(j + 1) % cuts]
		_panel(a, b, b - Vector3.UP * 0.04, a - Vector3.UP * 0.04, Color("ac6936"), WOOD)
	_lid(cork, Color("e2aa67"), WOOD)
