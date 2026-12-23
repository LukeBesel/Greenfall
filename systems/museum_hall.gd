class_name MuseumHall
extends RefCounted
## The Museum's building and the way finds are set out in it (systems/museum.gd owns the rules).
## An old works hall put back up: brick outside, plaster inside, a steel front open to the yard and a
## seamed metal roof. Everything that never changes is merged into one mesh per material, so the hall
## is a few dozen draw calls. Each find is baked down to one mesh as well (bake()).
## Hall-local space: the front edge is z 0, the back wall is at -depth, x runs across, y 0 is the yard.

const WIDTH := 17.5          # the full hall, up to eight plinths to a row
const SMALL_WIDTH := 11.5    # one world's few finds, up to four to a row
const ROW_GAP := 2.75
const FIRST_ROW := 2.15      # from the front edge to the first row's centre
const BACK_ROOM := 1.75      # from the last row's centre to the back wall
const AISLE := 1.55          # the first plinth's centre, from the middle of the hall
const PLINTH_GAP := 1.6
const PLINTH := Vector3(1.0, 0.9, 0.9)
const TERRACE_M := 2.1       # a raised hall: the terrace before the door, and its ramp
const RAMP_M := 2.3
const FLOOR := 0.08
const WALL_H := 3.5
const WALL_T := 0.3
const RIDGE := 1.9           # how far the ridge stands over the walls
const SILL := 2.62           # the strip windows along both sides start here
const CASE_D := 0.55         # the wall cases' depth
const CASE_SHELVES: Array[float] = [0.62, 1.22, 1.82]
const CASE_TOP := 2.4

const BRICK := Color(0.62, 0.56, 0.53)
const PLASTER := Color(0.68, 0.73, 0.8)
const STONE := Color(0.46, 0.49, 0.53)
const GRAPHITE := Color("2b2d30")
const CREAM := Color("d9d2c4")
const ORANGE := Color("d9772b")
const BRASS := Color(0.5, 0.465, 0.395)
const INK := Color(0.1, 0.095, 0.09)
const LAMP := Color(1.0, 0.86, 0.68)

static var _mats: Dictionary = {}
static var _plinth_mesh: Mesh


# --- Measures ---------------------------------------------------------------------------------

static func depth(rows: int) -> float:
	return FIRST_ROW + maxf(0.0, rows - 1) * ROW_GAP + BACK_ROOM


## A row of up to four fits the small hall.
static func width(longest_row: int) -> float:
	return SMALL_WIDTH if longest_row <= 4 else WIDTH


## The steel posts either side of the door, and the board that counts, from the middle.
static func post_x(w: float) -> float:
	return 3.7 if w >= WIDTH else 1.95


static func board_x(w: float) -> float:
	return 2.35 - w * 0.5


## Where a row's plinths stand. The aisle from the door stays clear: a row fills from it outwards,
## the first half of its finds on the left and the rest on the right.
static func row_points(row: int, count: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var left: int = ceili(count * 0.5)
	var z: float = -FIRST_ROW - row * ROW_GAP
	for i: int in count:
		var x: float = -AISLE - (left - 1 - i) * PLINTH_GAP if i < left else AISLE + (i - left) * PLINTH_GAP
		out.append(Vector3(x, FLOOR, z))
	return out


## The front face of a side case: x, and the z it runs from and to. side -1 left, 1 right.
static func case_span(w: float, d: float, side: float) -> Vector3:
	return Vector3(side * (w * 0.5 - WALL_T - CASE_D), -1.6, -d + WALL_T + 1.3)


# --- Materials -----------------------------------------------------------------------------------

static func mat(id: String) -> Material:
	if _mats.has(id):
		return _mats[id]
	var m: StandardMaterial3D
	match id:
		"brick": m = AssetLib.pbr_material("brick_wall_02", 0.62, BRICK, true)
		"plaster": m = AssetLib.pbr_material("concrete_wall_008", 0.34, PLASTER, true)
		"floor": m = AssetLib.pbr_material("concrete_floor_worn_001", 0.32, Color(0.66, 0.63, 0.58), true)
		"stone": m = AssetLib.pbr_material("concrete_wall_008", 0.7, STONE, true)
		"roof": m = AssetLib.pbr_material("metal_plate", 0.5, Color(0.46, 0.49, 0.5), true)
		"steel": m = _plain(GRAPHITE, 0.5, 0.35)
		"card": m = _plain(Color(0.47, 0.455, 0.43), 0.85, 0.0)
		"band": m = _plain(ORANGE, 0.6, 0.0)
		"back": m = _plain(Color(0.25, 0.255, 0.26), 0.9, 0.0)
		"brass": m = _plain(BRASS, 0.5, 0.45)
		"lamp":
			m = _plain(LAMP, 0.5, 0.0)
			m.emission_enabled = true
			m.emission = LAMP
			m.emission_energy_multiplier = 1.7
		"glass":  # the show glass and the windows: nearly clear, it is there for its edge and its shine
			m = _plain(Color(0.62, 0.72, 0.75, 0.13), 0.06, 0.0)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic_specular = 0.7
		# What baked finds wear: their colours are in the mesh.
		"v_matte": m = _tinted(0.68, 0.0)
		"v_metal": m = _tinted(0.36, 0.7)
		"v_glow":
			m = _tinted(0.5, 0.0)
			m.emission_enabled = true
			m.emission = Color(0.22, 0.2, 0.17)
		_: m = _plain(Color.WHITE, 0.7, 0.0)
	m.resource_name = "museum_" + id
	_mats[id] = m
	return m


static func _plain(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


static func _tinted(rough: float, metal: float) -> StandardMaterial3D:
	var m := _plain(Color.WHITE, rough, metal)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


# --- The building ----------------------------------------------------------------------------------

## The hall without its finds. Its "Roof" child holds everything over head height, so the camera can
## see in while Lumi is inside. `rows` holds each row's plinth points, `glass` the ones under a
## show glass, `cases` the side walls with one; `up` how far
## the floor stands over the ground, on a stone terrace with a ramp; low: one lamp lights the room.
static func build(w: float, d: float, up: float, rows: Array, glass: Array[Vector3], cases: Array[float], low: bool) -> Node3D:
	var hall := Node3D.new()
	hall.name = "Hall"
	var b := MeshBatch.new()
	_floor(b, w, d)
	_walls(b, w, d)
	_front(b, w)
	if up > 0.0:
		_terrace(b, w, d, up)
	_plinths(b, rows)
	for p: Vector3 in glass:
		_box(b, "glass", Vector3(0.84, 0.62, 0.74), p + Vector3(0, PLINTH.y + 0.31, 0), Vector3.ZERO, false)
	for side: float in cases:
		_case(b, w, d, side)
	b.flush(hall)
	var roof := Node3D.new()
	roof.name = "Roof"
	hall.add_child(roof)
	_roof(b, w, d)
	b.flush(roof)
	_lights(hall, d, low)
	_colliders(hall, w, d, up, cases)
	return hall


static func _box(b: MeshBatch, m: String, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> void:
	b.merge(ProcMesh.box(size), ProcMesh.xf(pos, rot), mat(m), shadow)


static func _floor(b: MeshBatch, w: float, d: float) -> void:
	_box(b, "floor", Vector3(w, 0.6, d), Vector3(0, FLOOR - 0.3, -d * 0.5), Vector3.ZERO, false)
	_box(b, "stone", Vector3(w + 0.5, 0.5, d + 0.5), Vector3(0, FLOOR - 0.29, -d * 0.5 - 0.05), Vector3.ZERO, false)
	# The sill is a slope, not a step: Lumi rolls in.
	_box(b, "stone", Vector3(w - 1.0, 0.3, 1.1), Vector3(0, FLOOR - 0.2, 0.62), Vector3(5.5, 0, 0), false)
	_box(b, "steel", Vector3(w - 1.0, 0.02, 0.08), Vector3(0, FLOOR + 0.005, 0.02), Vector3.ZERO, false)


static func _walls(b: MeshBatch, w: float, d: float) -> void:
	var hw: float = w * 0.5
	# Back wall: brick outside, plaster inside, under a brick gable.
	_box(b, "brick", Vector3(w, WALL_H, WALL_T * 0.6), Vector3(0, WALL_H * 0.5, -d + WALL_T * 0.3))
	_box(b, "plaster", Vector3(w - WALL_T * 2.0, WALL_H - FLOOR, WALL_T * 0.4), Vector3(0, (WALL_H + FLOOR) * 0.5, -d + WALL_T * 0.8), Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (hw - WALL_T * 0.3)
		var xi: float = side * (hw - WALL_T * 0.8)
		_box(b, "brick", Vector3(WALL_T * 0.6, SILL, d), Vector3(x, SILL * 0.5, -d * 0.5))
		_box(b, "plaster", Vector3(WALL_T * 0.4, SILL - FLOOR, d - WALL_T), Vector3(xi, (SILL + FLOOR) * 0.5, -d * 0.5), Vector3.ZERO, false)
		_box(b, "stone", Vector3(WALL_T + 0.1, 0.09, d + 0.04), Vector3(side * (hw - WALL_T * 0.5), SILL, -d * 0.5))
		_box(b, "steel", Vector3(WALL_T, 0.2, d), Vector3(side * (hw - WALL_T * 0.5), WALL_H - 0.1, -d * 0.5))
		# Brick piers with a strip of windows between them.
		var bays: int = maxi(3, roundi(d / 2.7))
		for i: int in bays + 1:
			var z: float = -0.2 - i * (d - 0.4) / bays
			_box(b, "brick", Vector3(WALL_T, WALL_H - SILL, 0.4), Vector3(side * (hw - WALL_T * 0.5), (WALL_H + SILL) * 0.5, z))
			_box(b, "brick", Vector3(0.14, WALL_H - 0.1, 0.5), Vector3(side * (hw + 0.05), (WALL_H - 0.1) * 0.5, z))
			if i == bays:
				continue
			var span: float = (d - 0.4) / bays
			_box(b, "glass", Vector3(0.02, WALL_H - SILL - 0.2, span - 0.4), Vector3(side * (hw - WALL_T * 0.5), (WALL_H + SILL) * 0.5 - 0.06, z - span * 0.5), Vector3.ZERO, false)
			for k: int in 3:
				_box(b, "steel", Vector3(0.05, WALL_H - SILL - 0.2, 0.04), Vector3(side * (hw - WALL_T * 0.5), (WALL_H + SILL) * 0.5 - 0.06, z - 0.2 - (k + 0.5) * (span - 0.4) / 3.0), Vector3.ZERO, false)
	# A course of stone at the foot, where the yard's dirt splashes up.
	_box(b, "stone", Vector3(w + 0.12, 0.36, 0.12), Vector3(0, 0.18, -d - 0.02))
	for side: float in [-1.0, 1.0]:
		_box(b, "stone", Vector3(0.12, 0.36, d), Vector3(side * (hw + 0.02), 0.18, -d * 0.5))
	# A dark rail to hang the records on.
	_box(b, "steel", Vector3(9.4, 0.05, 0.05), Vector3(0, 1.3, -d + WALL_T + 0.02), Vector3.ZERO, false)


## The open front: brick ends, two steel posts and what stands beside the door.
static func _front(b: MeshBatch, w: float) -> void:
	var hw: float = w * 0.5
	for side: float in [-1.0, 1.0]:
		_box(b, "brick", Vector3(1.0, WALL_H, 0.42), Vector3(side * (hw - 0.5), WALL_H * 0.5, -0.2))
		_box(b, "stone", Vector3(1.12, 0.4, 0.54), Vector3(side * (hw - 0.5), 0.2, -0.2))
		_box(b, "stone", Vector3(1.1, 0.12, 0.52), Vector3(side * (hw - 0.5), WALL_H - 0.06, -0.2))
		var px: float = side * post_x(w)
		for f: float in [-1.0, 1.0]:  # an H section: two flanges and a web
			_box(b, "steel", Vector3(0.2, WALL_H - FLOOR, 0.025), Vector3(px, (WALL_H + FLOOR) * 0.5, -0.2 + f * 0.1))
		_box(b, "steel", Vector3(0.025, WALL_H - FLOOR, 0.19), Vector3(px, (WALL_H + FLOOR) * 0.5, -0.2))
		_box(b, "steel", Vector3(0.36, 0.03, 0.36), Vector3(px, FLOOR + 0.015, -0.2), Vector3.ZERO, false)
		# A bench outside each end.
		var bx: float = side * (w * 0.5 - 2.75)
		for k: float in [-0.75, 0.75]:
			_box(b, "stone", Vector3(0.16, 0.4, 0.42), Vector3(bx + k, 0.2, 1.5))
		for k: int in 3:
			b.merge(ProcMesh.box(Vector3(1.9, 0.05, 0.13)), ProcMesh.xf(Vector3(bx, 0.43, 1.36 + k * 0.15)), DecorProps.wood(Color(0.42, 0.3, 0.2)))
	# The board that counts the collection, just inside on the left.
	_box(b, "steel", Vector3(2.0, 1.5, 0.05), Vector3(board_x(w), 1.62, -0.52))
	for k: float in [-0.9, 0.9]:
		_box(b, "steel", Vector3(0.07, 0.9, 0.07), Vector3(board_x(w) + k, 0.5, -0.52))
	_box(b, "band", Vector3(2.0, 0.035, 0.056), Vector3(board_x(w), 2.13, -0.52), Vector3.ZERO, false)


static func _plinth_body() -> Mesh:
	if _plinth_mesh == null:
		var k := KitMesh.Builder.new(5, {}, "restored")
		k.box("paint:#ffffff", Vector3(PLINTH.x, PLINTH.y - 0.1, PLINTH.z), Transform3D(Basis(), Vector3(0, 0.1 + (PLINTH.y - 0.1) * 0.5, 0)), 0.018)
		_plinth_mesh = k.commit()
	return _plinth_mesh


static func _plinths(b: MeshBatch, rows: Array) -> void:
	for pts: Array in rows:
		for p: Vector3 in pts:
			b.merge(_plinth_body(), Transform3D(Basis(), p), mat("plaster"))
			_box(b, "steel", Vector3(PLINTH.x - 0.12, 0.1, PLINTH.z - 0.12), p + Vector3(0, 0.05, 0), Vector3.ZERO, false)
			_box(b, "brass", Vector3(0.74, 0.2, 0.012), p + Vector3(0, 0.66, PLINTH.z * 0.5 + 0.006), Vector3.ZERO, false)


## The stone the hall stands on where the ground is uneven or wet: under the whole floor, a terrace
## with the benches before the door, and a ramp as wide as the hall down to the ground.
static func _terrace(b: MeshBatch, w: float, d: float, up: float) -> void:
	var deep: float = up + 0.6
	_box(b, "stone", Vector3(w + 0.5, deep, d + 0.35 + TERRACE_M), Vector3(0, -deep * 0.5, (TERRACE_M - d - 0.35) * 0.5))
	b.merge(ProcMesh.box(_ramp_size(w, up)), _ramp_xf(up), mat("stone"), false)
	_box(b, "steel", Vector3(w + 0.3, 0.02, 0.08), Vector3(0, 0.005, TERRACE_M - 0.06), Vector3.ZERO, false)


static func _ramp_size(w: float, up: float) -> Vector3:
	return Vector3(w - 0.6, 0.5, Vector2(RAMP_M + 0.5, up * (RAMP_M + 0.5) / RAMP_M).length())


## The ramp's top runs from the terrace's edge to the ground RAMP_M further on, and a little into it.
static func _ramp_xf(up: float) -> Transform3D:
	var tilt := Basis(Vector3.RIGHT, atan2(up, RAMP_M))
	var along: float = (RAMP_M + 0.5) * 0.5
	return Transform3D(tilt, Vector3(0, -up * along / RAMP_M, TERRACE_M + along) - tilt.y * 0.25)


## A long steel and glass case against a side wall, its shelves stepped for small things.
static func _case(b: MeshBatch, w: float, d: float, side: float) -> void:
	var c: Vector3 = case_span(w, d, side)
	var length: float = c.y - c.z
	var zm: float = (c.y + c.z) * 0.5
	var xm: float = c.x + side * CASE_D * 0.5
	_box(b, "steel", Vector3(CASE_D, 0.5, length), Vector3(xm, FLOOR + 0.25, zm))
	_box(b, "back", Vector3(0.03, CASE_TOP - 0.55, length), Vector3(c.x + side * (CASE_D - 0.02), (CASE_TOP + 0.55) * 0.5, zm), Vector3.ZERO, false)
	_box(b, "steel", Vector3(CASE_D, 0.07, length), Vector3(xm, CASE_TOP, zm))
	_box(b, "lamp", Vector3(0.05, 0.02, length - 0.2), Vector3(c.x + side * 0.07, CASE_TOP - 0.045, zm), Vector3.ZERO, false)
	for y: float in CASE_SHELVES:
		_box(b, "card", Vector3(CASE_D - 0.08, 0.025, length - 0.04), Vector3(xm, y - 0.0125, zm), Vector3.ZERO, false)
	var posts: int = maxi(2, roundi(length / 2.4))
	for i: int in posts + 1:
		_box(b, "steel", Vector3(0.04, CASE_TOP - 0.55, 0.04), Vector3(c.x + side * 0.02, (CASE_TOP + 0.55) * 0.5, lerpf(c.y - 0.02, c.z + 0.02, float(i) / posts)), Vector3.ZERO, false)
	_box(b, "glass", Vector3(0.01, CASE_TOP - 0.6, length), Vector3(c.x, (CASE_TOP + 0.58) * 0.5, zm), Vector3.ZERO, false)
	_box(b, "brass", Vector3(0.012, 0.2, 1.7), Vector3(c.x - side * 0.006, 0.4, zm), Vector3.ZERO, false)


static func _roof(b: MeshBatch, w: float, d: float) -> void:
	var half: float = w * 0.5 + 0.45
	var slope: float = atan2(RIDGE, w * 0.5)
	var run: float = half / cos(slope)
	var length: float = d + 1.1
	var zm: float = -d * 0.5 + 0.1
	for side: float in [-1.0, 1.0]:
		var basis := Basis(Vector3.BACK, -side * slope)
		var mid := Vector3(side * half * 0.5, WALL_H + RIDGE - tan(slope) * half * 0.5 + 0.06, zm)
		b.merge(ProcMesh.box(Vector3(run, 0.07, length)), Transform3D(basis, mid), mat("roof"))
		var seams: int = roundi(length / 0.62)
		for i: int in seams + 1:
			b.merge(ProcMesh.box(Vector3(run, 0.045, 0.03)), Transform3D(basis, mid + basis * Vector3(0, 0.055, -length * 0.5 + i * length / seams)), mat("roof"), false)
		# Gutter and downpipe.
		_box(b, "steel", Vector3(0.13, 0.12, length), Vector3(side * (half + 0.02), WALL_H - 0.06, zm))
	_box(b, "steel", Vector3(0.5, 0.06, length + 0.04), Vector3(0, WALL_H + RIDGE + 0.1, zm))
	# Gables: brick at the back, glass between steel bars at the front.
	var tri := PrismMesh.new()
	tri.size = Vector3(w, RIDGE, 0.2)
	b.merge(tri, ProcMesh.xf(Vector3(0, WALL_H + RIDGE * 0.5, -d + 0.12)), mat("brick"))
	var pane := PrismMesh.new()
	pane.size = Vector3(w - 0.3, RIDGE - 0.05, 0.02)
	b.merge(pane, ProcMesh.xf(Vector3(0, WALL_H + RIDGE * 0.5, -0.2)), mat("glass"), false)
	for i: int in 9:
		var x: float = (i - 4) * w / 10.0
		var h: float = RIDGE * (1.0 - absf(x) / (w * 0.5))
		_box(b, "steel", Vector3(0.06, h, 0.08), Vector3(x, WALL_H + h * 0.5, -0.2))
	for side: float in [-1.0, 1.0]:
		var basis := Basis(Vector3.BACK, -side * slope)
		b.merge(ProcMesh.box(Vector3(run, 0.2, 0.1)), Transform3D(basis, Vector3(side * half * 0.5, WALL_H + RIDGE - tan(slope) * half * 0.5 - 0.06, 0.6)), mat("steel"))
	# Trusses over the room.
	var frames: int = maxi(2, roundi(d / 3.2))
	for i: int in frames:
		var z: float = -(i + 0.75) * d / (frames + 0.5)
		_box(b, "steel", Vector3(w - 0.5, 0.12, 0.1), Vector3(0, WALL_H - 0.02, z))
		_box(b, "steel", Vector3(0.08, RIDGE, 0.08), Vector3(0, WALL_H + RIDGE * 0.5, z))
		for side: float in [-1.0, 1.0]:
			_box(b, "steel", Vector3(0.07, 0.95, 0.07), Vector3(side * w * 0.25, WALL_H + 0.46, z))
			_box(b, "steel", Vector3(0.06, 2.4, 0.06), Vector3(side * w * 0.125, WALL_H + 0.5, z), Vector3(0, 0, side * -66.0), false)
	# The lintel the name stands on.
	_box(b, "steel", Vector3(w - 1.9, 0.62, 0.16), Vector3(0, WALL_H - 0.31, -0.02))
	_box(b, "band", Vector3(w - 1.9, 0.04, 0.17), Vector3(0, WALL_H - 0.6, -0.02), Vector3.ZERO, false)
	# Pendants down the aisle, and one lamp over the name.
	for i: int in maxi(2, roundi(d / 3.4)):
		var z: float = -FIRST_ROW - i * 3.4
		if z < -d + 1.0:
			break
		_box(b, "steel", Vector3(0.02, 0.7, 0.02), Vector3(0, WALL_H - 0.3, z), Vector3.ZERO, false)
		b.merge(ProcMesh.cyl(0.07, 0.3, 0.2, 16), ProcMesh.xf(Vector3(0, WALL_H - 0.72, z)), mat("steel"), false)
		b.merge(ProcMesh.cyl(0.22, 0.22, 0.03, 16), ProcMesh.xf(Vector3(0, WALL_H - 0.82, z)), mat("lamp"), false)


static func _lights(hall: Node3D, d: float, low: bool) -> void:
	var spots := PackedFloat32Array([-d * 0.27, -d * 0.75])
	if low:
		spots = PackedFloat32Array([-d * 0.5])
	for z: float in spots:
		var l: OmniLight3D = EggProps.glow(LAMP, 1.5 if low else 1.1, 13.0 if low else 10.0, Vector3(0, 3.1, z))
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 45.0
		l.distance_fade_length = 15.0
		hall.add_child(l)


static func _colliders(hall: Node3D, w: float, d: float, up: float, cases: Array[float]) -> void:
	var hw: float = w * 0.5
	EggProps.collider(hall, Vector3(w, 1.0, d), Vector3(0, FLOOR - 0.5, -d * 0.5))
	var sill := Node3D.new()
	sill.transform = ProcMesh.xf(Vector3(0, FLOOR - 0.2, 0.62), Vector3(5.5, 0, 0))
	hall.add_child(sill)
	EggProps.collider(sill, Vector3(w - 1.0, 0.3, 1.1), Vector3.ZERO)
	if up > 0.0:
		EggProps.collider(hall, Vector3(w + 0.5, up + 0.6, TERRACE_M), Vector3(0, -(up + 0.6) * 0.5, TERRACE_M * 0.5))
		var ramp := Node3D.new()
		ramp.transform = _ramp_xf(up)
		hall.add_child(ramp)
		EggProps.collider(ramp, _ramp_size(w, up), Vector3.ZERO)
	EggProps.collider(hall, Vector3(w, WALL_H, WALL_T), Vector3(0, WALL_H * 0.5, -d + WALL_T * 0.5))
	for side: float in [-1.0, 1.0]:
		EggProps.collider(hall, Vector3(WALL_T, WALL_H, d), Vector3(side * (hw - WALL_T * 0.5), WALL_H * 0.5, -d * 0.5))
		EggProps.collider(hall, Vector3(1.0, WALL_H, 0.42), Vector3(side * (hw - 0.5), WALL_H * 0.5, -0.2))
		EggProps.collider(hall, Vector3(0.24, WALL_H, 0.24), Vector3(side * post_x(w), WALL_H * 0.5, -0.2))
		EggProps.collider(hall, Vector3(1.9, 0.46, 0.46), Vector3(side * (w * 0.5 - 2.75), 0.23, 1.5))
		if not side in cases:
			continue
		var c: Vector3 = case_span(w, d, side)
		EggProps.collider(hall, Vector3(CASE_D, CASE_TOP, c.y - c.z), Vector3(c.x + side * CASE_D * 0.5, CASE_TOP * 0.5, (c.y + c.z) * 0.5))
	EggProps.collider(hall, Vector3(2.0, 2.3, 0.12), Vector3(board_x(w), 1.15, -0.52))


# --- Finds as one mesh -------------------------------------------------------------------------------

## A model with all its parts put together, on the processor's side: at most one surface for each
## finish. A shelf joins several of these (joined) without asking the graphics chip for anything back.
class Baked:
	extends RefCounted
	var surfaces: Array = []  # [Material, its arrays]
	var box := AABB()

	func mesh() -> ArrayMesh:
		var out := ArrayMesh.new()
		for s: Array in surfaces:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
			out.surface_set_material(out.get_surface_count() - 1, s[0])
		return out

	## The transform that stands it on y 0, centred, inside `room`.
	func fitted(room: Vector3, most: float = 1.2) -> Transform3D:
		var by: float = minf(most, minf(room.x / maxf(box.size.x, 0.01), minf(room.y / maxf(box.size.y, 0.01), room.z / maxf(box.size.z, 0.01))))
		var c: Vector3 = box.get_center()
		return Transform3D(Basis().scaled(Vector3.ONE * by), Vector3(-c.x, -box.position.y, -c.z) * by)


## Bakes a model. Plain colours move into the mesh; a textured or special material keeps a surface of
## its own, unless `flat`, where painted metal turns into its paint colour as well (small copies on a
## shelf). Lights, writing and colliders are left out.
static func bake(root: Node3D, flat: bool = false) -> Baked:
	var sets: Dictionary = {}   # finish -> [verts, normals, colours, indices]
	var kept: Dictionary = {}   # Material -> [[arrays, transform], ..]
	_gather(root, Transform3D.IDENTITY, flat, sets, kept)
	return finish(sets, kept)


static func finish(sets: Dictionary, kept: Dictionary = {}) -> Baked:
	var out := Baked.new()
	for id: String in sets:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = sets[id][0]
		a[Mesh.ARRAY_NORMAL] = sets[id][1]
		a[Mesh.ARRAY_COLOR] = sets[id][2]
		a[Mesh.ARRAY_INDEX] = sets[id][3]
		out.surfaces.append([mat(id), a])
	for m: Material in kept:
		out.surfaces.append([m, _join(kept[m])])
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for s: Array in out.surfaces:
		for v: Vector3 in s[1][Mesh.ARRAY_VERTEX]:
			lo = lo.min(v)
			hi = hi.max(v)
	if lo.x <= hi.x:
		out.box = AABB(lo, hi - lo)
	return out


## Several baked finds as one mesh, for a shelf or a wall: [[Baked, transform], ..].
static func joined(parts: Array) -> ArrayMesh:
	var by: Dictionary = {}
	for p: Array in parts:
		for s: Array in (p[0] as Baked).surfaces:
			if not by.has(s[0]):
				by[s[0]] = []
			(by[s[0]] as Array).append([s[1], p[1]])
	var out := ArrayMesh.new()
	for m: Material in by:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _join(by[m]))
		out.surface_set_material(out.get_surface_count() - 1, m)
	return out


static func _join(list: Array) -> Array:
	var st := SurfaceTool.new()
	for p: Array in list:
		st.append_from(MeshData.of(p[0]), 0, p[1])
	return st.commit_to_arrays()


static func _arrays(m: Mesh, s: int) -> Array:
	return (m as PrimitiveMesh).get_mesh_arrays() if m is PrimitiveMesh else MeshData.arrays(m, s)


static func _gather(n: Node, xf: Transform3D, flat: bool, sets: Dictionary, kept: Dictionary) -> void:
	if n is Node3D and not (n as Node3D).visible:
		return
	var mi := n as MeshInstance3D
	if mi and mi.mesh:
		for s: int in MeshData.count(mi.mesh):
			_take(mi, s, xf, flat, sets, kept)
	for c: Node in n.get_children():
		if c is Light3D or c is Label3D or c is CollisionObject3D or c is GPUParticles3D or c is CPUParticles3D:
			continue
		_gather(c, xf * (c as Node3D).transform if c is Node3D else xf, flat, sets, kept)


static func _take(mi: MeshInstance3D, s: int, xf: Transform3D, flat: bool, sets: Dictionary, kept: Dictionary) -> void:
	var m: Material = mi.get_active_material(s)
	var id := "v_matte"
	var col := Color.WHITE
	var tinted := false
	var st := m as StandardMaterial3D
	var sh := m as ShaderMaterial
	var own := false
	if st:
		if st.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and st.albedo_color.a < 0.5:
			return  # beams and haze
		own = st.albedo_texture != null
		col = st.albedo_color
		tinted = st.vertex_color_use_as_albedo
		if st.emission_enabled:
			id = "v_glow"
			col = col.lerp(st.emission, 0.5) * 0.5
		elif st.metallic > 0.5:
			id = "v_metal"
	elif sh:
		var paint: Variant = sh.get_shader_parameter("paint_color")
		own = not flat or not paint is Color
		col = paint if paint is Color else Color.WHITE
	if own:
		if not kept.has(m):
			kept[m] = []
		(kept[m] as Array).append([_arrays(mi.mesh, s), xf])
	else:
		add_to(sets, id, _arrays(mi.mesh, s), xf, col, tinted)


## Adds one surface to a finish. tinted: its own colours count, times `col`. facing: leave out what
## looks away from +z (a picture on a wall is never seen from behind).
static func add_to(sets: Dictionary, id: String, arr: Array, xf: Transform3D, col: Color, tinted: bool, facing: bool = false) -> void:
	if arr.size() <= Mesh.ARRAY_INDEX or arr[Mesh.ARRAY_VERTEX] == null or arr[Mesh.ARRAY_NORMAL] == null:
		return
	if not sets.has(id):
		sets[id] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	var out: Array = sets[id]
	# Whole arrays at a time: the engine turns them, and packs normals to length one when they are used.
	var base: int = (out[0] as PackedVector3Array).size()
	var verts: PackedVector3Array = xf * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var norms: PackedVector3Array = Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	var cols := PackedColorArray()
	col.a = 1.0
	if tinted and arr[Mesh.ARRAY_COLOR] != null:
		cols = arr[Mesh.ARRAY_COLOR]
		if col != Color.WHITE:
			for i: int in cols.size():
				cols[i] *= col
	else:
		cols.resize(verts.size())
		cols.fill(col)
	var from: PackedInt32Array
	if arr[Mesh.ARRAY_INDEX] != null:
		from = arr[Mesh.ARRAY_INDEX]
	else:
		from = PackedInt32Array(range(verts.size()))
	var idx := PackedInt32Array()
	idx.resize(from.size())
	var flip: bool = xf.basis.determinant() < 0.0
	var n: int = 0
	for t: int in range(0, from.size(), 3):
		var a: int = from[t]
		var b: int = from[t + (2 if flip else 1)]
		var c: int = from[t + (1 if flip else 2)]
		if facing and norms[a].z + norms[b].z + norms[c].z <= 0.0:
			continue
		idx[n] = base + a
		idx[n + 1] = base + b
		idx[n + 2] = base + c
		n += 3
	idx.resize(n)
	out[0] = (out[0] as PackedVector3Array) + verts
	out[1] = (out[1] as PackedVector3Array) + norms
	out[2] = (out[2] as PackedColorArray) + cols
	out[3] = (out[3] as PackedInt32Array) + idx
