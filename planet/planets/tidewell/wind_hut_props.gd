extends RefCounted
## What belongs to the banging shutters (wind_shutters.gd) and Grandad's chair (wind_chair.gd): the
## watch huts with their shutters and latches, the chair and the tree beside it.
## y = 0 is the ground. The lee side of a hut, with door and porch, looks along -Z.

const Outskirts := preload("res://planet/planets/tidewell/outskirts_meshes.gd")
const KINDS: Array[String] = ["wheelhouse", "lookout", "office"]
const WALL: Array[String] = ["paint:#e3dcc8", "paint:#7f9682", "paint:#7e97a3"]
const TRIM: Array[String] = ["paint:#9c4030", "paint:#ece4d0", "paint:#ece4d0"]
const LEAF: Array[String] = ["paint:#a8493a", "paint:#3f6a60", "paint:#3f6386"]
const DOOR: Array[String] = ["paint:#9c4030", "paint:#b5653a", "paint:#2f4c68"]
const ROOF: Array[String] = ["paint:#4b5054", "paint:#5d5850", "paint:#8a4f42"]
const TIMBER := "paint:#8f6a47"
const TIMBER_DARK := "paint:#5b4433"
const TAR := "paint:#37322e"
const OAK := "paint:#94683f"
const OAK_LIGHT := "paint:#b08a5c"
const BARK := "paint:#66594b"
const ROPE := "paint:#a08a60"
const WIDE: float = 4.2
const DEEP: float = 3.0
const HIGH: float = 2.35
const FLOOR: float = 0.14
const PORCH: float = 1.35
## A window: low enough for Lumi, who is one metre tall.
const WIN_W: float = 0.8
const WIN_H: float = 0.92
const SILL: float = 0.6
const FAR_M: float = 420.0
const LAND_M: float = 9.0  # no base has a hill higher than this
## Where a chair stands on the porch, its back to the wall.
const CHAIR_AT := Vector3(1.35, 0, -2.02)

static var _wood: ShaderMaterial
static var _glow: GradientTexture2D


static func _done(b: KitMesh.Builder, far_m: float = FAR_M) -> MeshInstance3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	_dress(mesh)
	mesh.visibility_range_end = far_m
	return mesh


## One mesh for all pieces of a kind.
static func _shared(key: String, far_m: float, build: Callable) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = KitMesh.cached("tw_wind_" + key, func() -> Resource:
		var b := KitMesh.Builder.new(5400, {}, "restored")
		build.call(b)
		return b.commit()) as Mesh
	KitMat.apply(mesh, "restored", true)
	_dress(mesh)
	mesh.visibility_range_end = far_m
	return mesh


## The kit's paint is lacquer on plate metal. These things are painted wood: matt, and brown below.
static func _dress(mesh: MeshInstance3D) -> void:
	if _wood == null:
		_wood = KitMat.paint_vc("restored").duplicate() as ShaderMaterial
		_wood.set_shader_parameter("clearcoat_amt", 0.0)
		_wood.set_shader_parameter("paint_roughness", 0.8)
		_wood.set_shader_parameter("base_metallic", 0.0)
		_wood.set_shader_parameter("base_tint", Color(1.5, 1.15, 0.85))
		_wood.set_shader_parameter("rust", 0.0)
		_wood.set_shader_parameter("edge_wear", 0.16)
		_wood.set_shader_parameter("fade", 0.15)
		_wood.set_shader_parameter("streaks", 0.3)
		_wood.set_shader_parameter("grime_height", 0.6)
	for i: int in mesh.mesh.get_surface_count():
		if (mesh.mesh as ArrayMesh).surface_get_name(i) == "paint":
			mesh.set_surface_override_material(i, _wood)


## A lapped board: `long` along X, `high` along Y, thick at its lower edge, its back at z = 0.
static func _board(b: KitMesh.Builder, key: String, long: float, high: float, thick: float, t: Transform3D) -> void:
	b.add(key, KitMesh._prim("tw_board:%.3f,%.3f,%.3f" % [long, high, thick], _board_prim.bind(long, high, thick)), t)


static func _board_prim(long: float, high: float, thick: float) -> Array:
	var x: float = long * 0.5
	var top: float = thick * 0.25
	return _faces([
		[Vector3(-x, 0, thick), Vector3(x, 0, thick), Vector3(x, high, top), Vector3(-x, high, top)],
		[Vector3(-x, 0, 0), Vector3(x, 0, 0), Vector3(x, 0, thick), Vector3(-x, 0, thick)],
		[Vector3(-x, 0, 0), Vector3(-x, 0, thick), Vector3(-x, high, top), Vector3(-x, high, 0)],
		[Vector3(x, 0, thick), Vector3(x, 0, 0), Vector3(x, high, 0), Vector3(x, high, top)],
		[Vector3(-x, high, top), Vector3(x, high, top), Vector3(x, high, 0), Vector3(-x, high, 0)]],
		func(p: Vector3) -> Color: return Color(0.45, 1.0, 0.0) if p.y < 0.001 and p.z > 0.001 else Color(0.05, 0.72, 0.0))


## Kit primitive arrays from flat faces of four corners, counter-clockwise seen from outside. `shade`:
## the vertex colour at a corner (red: worn edge, green: open to the light).
static func _faces(faces: Array, shade: Callable) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for f: Array in faces:
		var base: int = v.size()
		var nrm: Vector3 = ((f[2] as Vector3) - (f[0] as Vector3)).cross((f[3] as Vector3) - (f[1] as Vector3)).normalized()
		for p: Vector3 in f:
			v.append(p)
			n.append(nrm)
			c.append(shade.call(p))
			uv.append(Vector2(p.x, p.y))
		KitMesh._emit_tri(idx, base, base + 1, base + 2, f[0], f[1], f[2], nrm)
		KitMesh._emit_tri(idx, base, base + 2, base + 3, f[0], f[2], f[3], nrm)
	return [v, n, c, uv, idx]


## What Lumi walks on under or over `at`: the planet's ground, or a base's own land on top of it.
static func ground(from: Node3D, terrain: SphereTerrain, at: Vector3) -> Vector3:
	var on: Vector3 = terrain.ground(at.normalized())
	var up: Vector3 = on.normalized()
	var hit: Dictionary = from.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(on + up * LAND_M, on - up, PhysLayers.WORLD))
	return hit["position"] if not hit.is_empty() else on


# --- The hut ----------------------------------------------------------------------------------------

## On a wall's face: +Z out of the wall, the origin on the sill in the middle of a window. `side`: 0
## the windward wall, 1 the wall at +X, 2 the lee wall, 3 the wall at -X; `along`: metres to the right.
static func window_at(side: int, along: float) -> Transform3D:
	return _face(side) * KitMesh.xf(Vector3(along, FLOOR + SILL, 0))


static func _face(side: int) -> Transform3D:
	var turn := Basis(Vector3.UP, side * PI * 0.5)
	return Transform3D(turn, turn * Vector3(0, 0, (DEEP if side % 2 == 0 else WIDE) * 0.5))


## All windows of a hut with `n` loose shutters as [side, along]: the first n are the loose ones, in
## the order of a walk round the hut.
static func windows(n: int) -> Array:
	match n:
		2: return [[0, 0.0], [1, 0.0], [2, 1.3], [3, 0.0]]
		4: return [[2, 1.3], [3, 0.0], [0, 0.0], [1, 0.0]]
	return [[2, 1.3], [3, 0.0], [0, -1.05], [0, 1.05], [1, 0.0]]


## The hut without its shutters and panes (window_at, pane, leaf, latch).
static func hut(kind: int, n: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5410 + kind, {}, "restored")
	# A tarred skirt goes down into the slope, on stout corner posts.
	b.box(TAR, Vector3(WIDE + 0.06, 1.7, DEEP + 0.06), KitMesh.xf(Vector3(0, FLOOR - 0.85, 0)), 0.03)
	b.box(TRIM[kind], Vector3(WIDE + 0.16, 0.07, DEEP + 0.16), KitMesh.xf(Vector3(0, FLOOR + 0.02, 0)), 0.02)
	for side: int in 4:
		var holes: Array[Rect2] = []
		for w: Array in windows(n):
			if w[0] == side:
				holes.append(Rect2(float(w[1]) - WIN_W * 0.5, SILL, WIN_W, WIN_H))
		if side == 2:
			holes.append(Rect2(-0.4, 0.0, 0.92, 1.92))
		_wall(b, _face(side) * KitMesh.xf(Vector3(0, FLOOR, 0)), WIDE if side % 2 == 0 else DEEP, holes, WALL[kind])
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.box(TRIM[kind], Vector3(0.15, HIGH, 0.15), KitMesh.xf(Vector3(x * (WIDE * 0.5 - 0.02), FLOOR + HIGH * 0.5, z * (DEEP * 0.5 - 0.02))), 0.015)
	for w: Array in windows(n):
		_casing(b, window_at(w[0], w[1]), TRIM[kind])
	_door(b, _face(2) * KitMesh.xf(Vector3(0.06, FLOOR, 0)), kind)
	_porch(b, kind)
	match KINDS[kind]:
		"wheelhouse": _wheelhouse(b)
		"lookout": _lookout(b)
		"office": _office(b)
	root.add_child(_done(b))
	root.add_child(_solid(Vector3(WIDE + 0.1, HIGH + 1.6, DEEP + 0.1), Vector3(0, HIGH * 0.5 - 0.4, 0)))
	for x: float in [-1.0, 1.0]:
		root.add_child(_solid(Vector3(0.14, 3.4, 0.14), Vector3(x * 2.0, 0.7, -DEEP * 0.5 - PORCH + 0.12)))
	return root


static func _solid(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	return body


## Weatherboards, course on course, cut round the holes.
static func _wall(b: KitMesh.Builder, t: Transform3D, wide: float, holes: Array[Rect2], key: String) -> void:
	var rows: int = 15
	var step: float = HIGH / rows
	for r: int in rows:
		var y: float = r * step
		var cuts: Array[Vector2] = [Vector2(-wide * 0.5, wide * 0.5)]
		for h: Rect2 in holes:
			if y + step <= h.position.y + 0.02 or y >= h.end.y - 0.02:
				continue
			var next: Array[Vector2] = []
			for c: Vector2 in cuts:
				if h.position.x > c.x and h.end.x < c.y:
					next.append(Vector2(c.x, h.position.x))
					next.append(Vector2(h.end.x, c.y))
				else:
					next.append(c)
			cuts = next
		for c: Vector2 in cuts:
			_board(b, key, c.y - c.x, step + 0.03, 0.035, t * KitMesh.xf(Vector3((c.x + c.y) * 0.5, y, 0)))
	# What one sees behind the boards' ends in a hole: its reveal.
	for h: Rect2 in holes:
		var mid: Vector2 = h.get_center()
		for s: float in [-1.0, 1.0]:
			b.box(TIMBER_DARK, Vector3(0.04, h.size.y, 0.14), t * KitMesh.xf(Vector3(mid.x + s * (h.size.x * 0.5 + 0.01), mid.y, -0.05)), 0.004)
		b.box(TIMBER_DARK, Vector3(h.size.x, 0.04, 0.14), t * KitMesh.xf(Vector3(mid.x, h.end.y + 0.01, -0.05)), 0.004)


## Frame, sill and glazing bars.
static func _casing(b: KitMesh.Builder, t: Transform3D, key: String) -> void:
	for s: float in [-1.0, 1.0]:
		b.box(key, Vector3(0.1, WIN_H + 0.1, 0.05), t * KitMesh.xf(Vector3(s * (WIN_W * 0.5 + 0.05), WIN_H * 0.5, 0.045)), 0.012)
	b.box(key, Vector3(WIN_W + 0.3, 0.12, 0.06), t * KitMesh.xf(Vector3(0, WIN_H + 0.08, 0.05)), 0.014)
	b.box(key, Vector3(WIN_W + 0.36, 0.035, 0.12), t * KitMesh.xf(Vector3(0, WIN_H + 0.155, 0.07), Vector3(8, 0, 0)), 0.01)
	b.box(key, Vector3(WIN_W + 0.32, 0.06, 0.16), t * KitMesh.xf(Vector3(0, -0.03, 0.06), Vector3(5, 0, 0)), 0.014)
	b.box(key, Vector3(0.035, WIN_H, 0.03), t * KitMesh.xf(Vector3(0, WIN_H * 0.5, -0.05)), 0.006)
	b.box(key, Vector3(WIN_W, 0.035, 0.03), t * KitMesh.xf(Vector3(0, WIN_H * 0.56, -0.05)), 0.006)


static func _door(b: KitMesh.Builder, t: Transform3D, kind: int) -> void:
	for k: int in 6:
		b.box(DOOR[kind], Vector3(0.147, 1.88, 0.045), t * KitMesh.xf(Vector3(-0.383 + 0.153 * k, 0.95, -0.03)), 0.01)
	for y: float in [0.35, 1.5]:
		b.box(DOOR[kind], Vector3(0.84, 0.13, 0.03), t * KitMesh.xf(Vector3(0, y, 0.005)), 0.008)
		b.box("dark_steel", Vector3(0.34, 0.045, 0.012), t * KitMesh.xf(Vector3(0.28, y, 0.026)), 0.003)
	b.rod("dark_steel", t * Vector3(-0.36, 0.98, 0.0), t * Vector3(-0.36, 0.98, 0.06), 0.012, 6)
	b.rod("dark_steel", t * Vector3(-0.38, 0.98, 0.06), t * Vector3(-0.24, 0.98, 0.06), 0.013, 6)
	for s: float in [-1.0, 1.0]:
		b.box(TRIM[kind], Vector3(0.11, 1.98, 0.05), t * KitMesh.xf(Vector3(s * 0.51, 0.99, 0.045)), 0.012)
	b.box(TRIM[kind], Vector3(1.22, 0.13, 0.06), t * KitMesh.xf(Vector3(0, 2.02, 0.05)), 0.014)
	b.box(TIMBER_DARK, Vector3(1.15, 0.16, 0.42), t * KitMesh.xf(Vector3(0, -0.1, 0.24)), 0.02)


## A lean-to roof along the lee wall on two braced posts, a lantern under it.
static func _porch(b: KitMesh.Builder, kind: int) -> void:
	var back: float = -DEEP * 0.5
	var front: float = back - PORCH
	var y0: float = FLOOR + HIGH - 0.02
	var drop: float = 0.3
	for x: float in [-2.0, 2.0]:
		b.box(TRIM[kind], Vector3(0.11, y0 - drop + 1.2, 0.11), KitMesh.xf(Vector3(x, (y0 - drop - 1.2) * 0.5, front + 0.12)), 0.014)
		b.rod(TRIM[kind], Vector3(x, y0 - 0.85, front + 0.14), Vector3(x, y0 - 0.32, front + 0.62), 0.032, 6)
		b.rod(TRIM[kind], Vector3(x, y0 - 0.85, front + 0.12), Vector3(x - signf(x) * 0.48, y0 - drop - 0.06, front + 0.12), 0.032, 6)
	b.box(TRIM[kind], Vector3(4.25, 0.13, 0.09), KitMesh.xf(Vector3(0, y0 - drop, front + 0.12)), 0.014)
	var slope: float = Vector2(PORCH + 0.12, drop).length()
	var tilt: float = rad_to_deg(atan2(drop, PORCH + 0.12))
	for k: int in 7:
		b.box(TIMBER_DARK, Vector3(0.06, 0.08, slope), KitMesh.xf(Vector3(-1.98 + 0.66 * k, y0 - drop * 0.5 + 0.06, back - (PORCH + 0.12) * 0.5), Vector3(-tilt, 0, 0)), 0.008)
	_slope(b, ROOF[kind], KitMesh.xf(Vector3(0, y0 - drop + 0.1, front - 0.12)) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), WIDE + 0.5, slope, tilt, 4, kind == 2)
	# The lantern beside the door.
	var at := Vector3(-0.72, 1.86, back - 0.2)
	b.rod("dark_steel", at + Vector3(0, 0.12, 0.2), at + Vector3(0, 0.16, 0), 0.012, 6)
	b.cyl("dark_steel", 0.075, 0.03, KitMesh.xf(at + Vector3(0, 0.08, 0)), 0.01, 10)
	b.cyl("dark_steel", 0.07, 0.03, KitMesh.xf(at + Vector3(0, -0.13, 0)), 0.008, 10)
	for k: int in 4:
		var side := Vector3(cos(TAU * k / 4.0 + 0.8), 0, sin(TAU * k / 4.0 + 0.8)) * 0.058
		b.rod("dark_steel", at + side + Vector3(0, -0.12, 0), at + side + Vector3(0, 0.09, 0), 0.006, 5)


## A roof slope from its eave (t, looking out along +Z) up and back: courses of shingles, or ribbed
## sheets of tin.
static func _slope(b: KitMesh.Builder, key: String, t: Transform3D, wide: float, long: float, tilt: float, rows: int, tin: bool) -> void:
	var up: Transform3D = t * KitMesh.xf(Vector3.ZERO, Vector3(tilt - 90.0, 0, 0))
	b.box(TIMBER_DARK, Vector3(wide, long, 0.04), up * KitMesh.xf(Vector3(0, long * 0.5, -0.02)), 0.008)
	if tin:
		b.box(key, Vector3(wide + 0.06, long + 0.05, 0.025), up * KitMesh.xf(Vector3(0, long * 0.5 - 0.02, 0.012)), 0.006)
		var ribs: int = roundi(wide / 0.2)
		for k: int in ribs + 1:
			b.rod(key, up * Vector3((float(k) / ribs - 0.5) * wide, -0.04, 0.026), up * Vector3((float(k) / ribs - 0.5) * wide, long, 0.026), 0.024, 5)
		return
	var step: float = long / rows
	for r: int in rows:
		var x: float = -wide * 0.5
		while x < wide * 0.5 - 0.02:
			var w: float = minf(snappedf(b.rng.randf_range(0.2, 0.36), 0.02), wide * 0.5 - x)
			if wide * 0.5 - x - w < 0.12:
				w = wide * 0.5 - x
			_board(b, key, w - 0.012, step + 0.06, 0.04, up * KitMesh.xf(Vector3(x + w * 0.5, r * step - 0.03 - 0.02 * b.rng.randf(), 0.0)))
			x += w


## A flat, slightly cambered deck roof with a rail, a searchlight, a cowl vent and a short mast.
static func _wheelhouse(b: KitMesh.Builder) -> void:
	var y: float = FLOOR + HIGH
	b.box(TRIM[0], Vector3(WIDE + 0.5, 0.16, DEEP + 0.5), KitMesh.xf(Vector3(0, y + 0.06, 0)), 0.04)
	b.box(WALL[0], Vector3(WIDE + 0.34, 0.09, DEEP + 0.34), KitMesh.xf(Vector3(0, y + 0.17, 0)), 0.035)
	var deck: float = y + 0.21
	for x: float in [-2.05, -0.68, 0.68, 2.05]:
		for z: float in [-1.45, 1.45]:
			b.rod(TRIM[0], Vector3(x, deck, z), Vector3(x, deck + 0.36, z), 0.02, 6)
	for z: float in [-1.45, 1.45]:
		b.rod(TRIM[0], Vector3(-2.05, deck + 0.36, z), Vector3(2.05, deck + 0.36, z), 0.024, 6)
	for x: float in [-2.05, 2.05]:
		b.rod(TRIM[0], Vector3(x, deck + 0.36, -1.45), Vector3(x, deck + 0.36, 1.45), 0.024, 6)
	# The searchlight on its fork.
	var eye := Vector3(1.15, deck + 0.42, 0.75)
	b.cyl("dark_steel", 0.11, 0.12, KitMesh.xf(Vector3(eye.x, deck, eye.z)), 0.02, 12)
	for s: float in [-1.0, 1.0]:
		b.rod("dark_steel", Vector3(eye.x, deck + 0.12, eye.z), eye + Vector3(s * 0.22, 0, 0), 0.018, 6)
	b.cyl(WALL[0], 0.2, 0.3, KitMesh.xf(eye + Vector3(0, 0, -0.14), Vector3(90, 0, 0)), 0.06, 16)
	b.cyl(TRIM[0], 0.215, 0.05, KitMesh.xf(eye + Vector3(0, 0, 0.13), Vector3(90, 0, 0)), 0.012, 16)
	b.cyl("glass", 0.18, 0.02, KitMesh.xf(eye + Vector3(0, 0, 0.17), Vector3(90, 0, 0)), 0.006, 16)
	# The cowl vent, its mouth out of the wind.
	b.tube(WALL[0], PackedVector3Array([Vector3(-1.3, deck, 0.6), Vector3(-1.3, deck + 0.45, 0.6), Vector3(-1.3, deck + 0.62, 0.36)]), 0.12, 12, 0.6)
	b.cyl(TRIM[0], 0.17, 0.12, KitMesh.xf(Vector3(-1.3, deck + 0.6, 0.4), Vector3(-55, 0, 0)), 0.03, 14)
	b.cyl(TAR, 0.14, 0.01, KitMesh.xf(Vector3(-1.3, deck + 0.6, 0.4), Vector3(-55, 0, 0)) * KitMesh.xf(Vector3(0, 0.118, 0)), 0.002, 14)
	# The mast.
	b.rod(TIMBER, Vector3(0, deck, -0.7), Vector3(0, deck + 1.7, -0.7), 0.05, 8)
	b.rod(TIMBER, Vector3(-0.5, deck + 1.25, -0.7), Vector3(0.5, deck + 1.25, -0.7), 0.03, 6)
	b.cyl("dark_steel", 0.07, 0.03, KitMesh.xf(Vector3(0, deck + 1.7, -0.7)), 0.01, 10)
	b.cyl("trim:warm", 0.055, 0.11, KitMesh.xf(Vector3(0, deck + 1.73, -0.7)), 0.02, 10)
	for s: float in [-1.0, 1.0]:
		b.rod(ROPE, Vector3(s * 0.48, deck + 1.25, -0.7), Vector3(s * 2.0, deck + 0.1, -1.42), 0.01, 5)


static func _gable(b: KitMesh.Builder, kind: int, rise: float, rows: int) -> void:
	var y: float = FLOOR + HIGH
	var reach: float = DEEP * 0.5 + 0.28
	var full: float = rise * reach / (DEEP * 0.5)
	var long: float = Vector2(reach, full).length()
	var tilt: float = rad_to_deg(atan2(full, reach))
	for side: int in 2:
		var turn := Transform3D(Basis(Vector3.UP, PI * side), Vector3.ZERO)
		_slope(b, ROOF[kind], turn * KitMesh.xf(Vector3(0, y + rise - full + 0.06, reach)), WIDE + 0.6, long, tilt, rows, kind == 2)
		for x: float in [-1.0, 1.0]:  # barge boards
			b.box(TRIM[kind], Vector3(0.05, 0.17, long + 0.04), turn * KitMesh.xf(Vector3(x * (WIDE * 0.5 + 0.31), y + rise - full * 0.5 + 0.02, reach * 0.5), Vector3(tilt, 0, 0)), 0.012)
	for x: float in [-1.0, 1.0]:
		b.add(WALL[kind], KitMesh._prim("tw_wind_gable_%.2f" % rise, Outskirts._gable_prim.bind(DEEP, rise, 0.08)), KitMesh.xf(Vector3(x * (WIDE * 0.5 - 0.03), y, 0)))
		b.cyl(TRIM[kind], 0.17, 0.05, KitMesh.xf(Vector3(x * (WIDE * 0.5 - 0.02), y + rise * 0.42, 0), Vector3(0, 0, -90 * x)), 0.014, 16)
		b.cyl("glass", 0.12, 0.06, KitMesh.xf(Vector3(x * (WIDE * 0.5 - 0.02), y + rise * 0.42, 0), Vector3(0, 0, -90 * x)), 0.008, 16)
	b.rod(TRIM[kind], Vector3(-WIDE * 0.5 - 0.34, y + rise + 0.1, 0), Vector3(WIDE * 0.5 + 0.34, y + rise + 0.1, 0), 0.065, 8)


## Pim's Hill: a shingle roof with a stove pipe, and a gull that turns its beak to the wind.
static func _lookout(b: KitMesh.Builder) -> void:
	_gable(b, 1, 1.15, 7)
	var y: float = FLOOR + HIGH + 1.15
	b.rod("dark_steel", Vector3(-1.25, y - 0.65, 0.55), Vector3(-1.25, y + 0.5, 0.55), 0.085, 12)
	b.cyl("dark_steel", 0.15, 0.03, KitMesh.xf(Vector3(-1.25, y + 0.58, 0.55)), 0.008, 12)
	for k: int in 3:
		b.rod("dark_steel", Vector3(-1.25 + cos(TAU * k / 3.0) * 0.07, y + 0.48, 0.55 + sin(TAU * k / 3.0) * 0.07), Vector3(-1.25 + cos(TAU * k / 3.0) * 0.07, y + 0.59, 0.55 + sin(TAU * k / 3.0) * 0.07), 0.01, 5)
	var pole := Vector3(1.2, y + 0.1, 0)
	b.rod("dark_steel", pole, pole + Vector3(0, 0.95, 0), 0.018, 6)
	b.rod("dark_steel", pole + Vector3(-0.22, 0.5, 0), pole + Vector3(0.22, 0.5, 0), 0.01, 5)
	b.rod("dark_steel", pole + Vector3(0, 0.5, -0.22), pole + Vector3(0, 0.5, 0.22), 0.01, 5)
	var bird: Transform3D = KitMesh.xf(pole + Vector3(0, 1.02, 0))
	b.add("paint:#e9e5da", KitMesh.pebble(0), bird * Transform3D(Basis().scaled(Vector3(0.06, 0.075, 0.2))))
	b.add("paint:#e9e5da", KitMesh.pebble(0), bird * Transform3D(Basis().scaled(Vector3(0.045, 0.05, 0.055)), Vector3(0, 0.075, 0.17)))
	b.rod("paint:#d58b2e", bird * Vector3(0, 0.07, 0.2), bird * Vector3(0, 0.055, 0.29), 0.013, 5)
	for s: float in [-1.0, 1.0]:
		b.box("paint:#6d7a82", Vector3(0.02, 0.07, 0.26), bird * KitMesh.xf(Vector3(s * 0.055, 0.025, -0.06), Vector3(-12, 0, 0)), 0.008)
	b.box("paint:#e9e5da", Vector3(0.09, 0.015, 0.12), bird * KitMesh.xf(Vector3(0, 0.02, -0.24), Vector3(-10, 0, 0)), 0.005)


## The ferry dock: a tin roof, a lifebuoy by the window and the bell that called the ferry's passengers.
static func _office(b: KitMesh.Builder) -> void:
	_gable(b, 2, 0.95, 6)
	var ring := PackedVector3Array()
	var hub: Transform3D = _face(0) * KitMesh.xf(Vector3(1.32, FLOOR + 1.2, 0.09))
	for k: int in 25:
		ring.append(hub * Vector3(cos(TAU * k / 24.0) * 0.27, sin(TAU * k / 24.0) * 0.27, 0))
	b.tube("paint:#ece4d0", ring, 0.065, 8, 0.0)
	for k: int in 4:
		var part := PackedVector3Array()
		for q: int in 4:
			var a: float = TAU * k / 4.0 + 0.55 + 0.16 * q
			part.append(hub * Vector3(cos(a) * 0.27, sin(a) * 0.27, 0))
		b.tube("paint:#b8432f", part, 0.069, 8, 0.0)
	b.rod("dark_steel", hub * Vector3(0, 0.3, -0.05), hub * Vector3(0, 0.3, 0.05), 0.014, 5)
	var bell := Vector3(1.98, 1.62, -DEEP * 0.5 - PORCH + 0.12)
	b.rod("dark_steel", bell + Vector3(0, 0.2, 0), bell + Vector3(0, 0.2, -0.24), 0.016, 6)
	var cup := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.115, 0, 0), Vector3(0.12, 0.015, 0), Vector3(0.085, 0.07, 0), Vector3(0.07, 0.15, 0), Vector3(0.035, 0.19, 0), Vector3(0, 0.195, 0)])
	b.add("paint:#b08a3e", KitMesh.lathe(cup, 16), KitMesh.xf(bell + Vector3(0, -0.01, -0.2)))
	b.rod(ROPE, bell + Vector3(0, 0.0, -0.2), bell + Vector3(0, -0.28, -0.2), 0.011, 5)


# --- Window, shutter and latch -----------------------------------------------------------------------

## The glass of a window, dark; its material takes the lamp light (emission_energy_multiplier).
static func pane() -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(WIN_W + 0.02, WIN_H + 0.02)
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad
	mesh.position = Vector3(0, WIN_H * 0.5, -0.07)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.07, 0.1, 0.12)
	mat.roughness = 0.12
	mat.metallic_specular = 0.7
	mat.emission_enabled = true
	mat.emission_texture = soft_dot()
	mat.emission_energy_multiplier = 0.0
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = FAR_M
	return mesh


## Lamp light: bright in the middle, amber towards the frame.
static func soft_dot() -> GradientTexture2D:
	if _glow == null:
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(1.0, 0.78, 0.46), Color(0.95, 0.52, 0.2), Color(0.5, 0.22, 0.07)])
		ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		_glow = GradientTexture2D.new()
		_glow.gradient = ramp
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.55)
		_glow.fill_to = Vector2(1.0, 1.0)
		_glow.width = 64
		_glow.height = 64
	return _glow


## A louvred leaf with its hinge on the Y axis, closed along +X (`hand` 1) or -X (-1), `wide` metres.
static func leaf(kind: int, wide: float, hand: float) -> MeshInstance3D:
	return _shared("leaf_%d_%.2f_%d" % [kind, wide, int(hand)], 200.0, func(b: KitMesh.Builder) -> void:
		var key: String = LEAF[kind]
		var w: float = wide - 0.012
		var h: float = WIN_H - 0.012
		for x: float in [0.035, w - 0.035]:
			b.box(key, Vector3(0.07, h, 0.042), KitMesh.xf(Vector3(hand * x, h * 0.5, 0)), 0.01)
		for y: float in [0.045, h * 0.52, h - 0.045]:
			b.box(key, Vector3(w - 0.13, 0.09, 0.038), KitMesh.xf(Vector3(hand * w * 0.5, y, 0)), 0.008)
		var rows: Array = [[0.09, h * 0.52 - 0.045], [h * 0.52 + 0.045, h - 0.09]]
		for r: Array in rows:
			var n: int = 5
			for k: int in n:
				var y: float = lerpf(r[0], r[1], (k + 0.5) / n)
				b.box(key, Vector3(w - 0.13, 0.043, 0.011), KitMesh.xf(Vector3(hand * w * 0.5, y, 0), Vector3(-24, 0, 0)), 0.003)
		for y: float in [0.13, h - 0.13]:  # strap hinges
			b.box("dark_steel", Vector3(minf(w * 0.55, 0.3), 0.035, 0.01), KitMesh.xf(Vector3(hand * minf(w * 0.55, 0.3) * 0.5, y, 0.026)), 0.003)
			b.rod("dark_steel", Vector3(0, y - 0.035, 0.022), Vector3(0, y + 0.035, 0.022), 0.014, 6))


## The latch: an iron bar on a pivot at the frame. Down (as built) it lies across the shutter.
static func latch(long: float) -> MeshInstance3D:
	return _shared("latch_%.2f" % long, 120.0, func(b: KitMesh.Builder) -> void:
		b.cyl("dark_steel", 0.032, 0.035, KitMesh.xf(Vector3(0, 0, -0.02), Vector3(90, 0, 0)), 0.006, 12)
		b.box("steel", Vector3(long, 0.034, 0.014), KitMesh.xf(Vector3(-long * 0.5, 0, 0.012)), 0.004)
		b.tube("steel", PackedVector3Array([Vector3(-long, 0, 0.012), Vector3(-long - 0.03, 0, 0.02), Vector3(-long - 0.035, 0, 0.055)]), 0.011, 6, 0.3)
		b.cyl("paint:#b08a3e", 0.02, 0.02, KitMesh.xf(Vector3(0, 0, 0.012), Vector3(90, 0, 0)), 0.006, 10))


## A soft gleam for the latch hook; its size is its strength.
static func glint() -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.34
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1.0, 0.93, 0.75, 1.0), Color(1.0, 0.8, 0.45, 0.35), Color(1.0, 0.7, 0.3, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	var dot := GradientTexture2D.new()
	dot.gradient = ramp
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 48
	dot.height = 48
	mat.albedo_texture = dot
	quad.material = mat
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = 60.0
	return mesh


## The lantern's light under the porch.
static func lamp() -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = Vector3(-0.72, 1.8, -DEEP * 0.5 - 0.45)
	light.light_color = Color(1.0, 0.72, 0.4)
	light.omni_range = 7.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	light.distance_fade_length = 20.0
	return light


## What shines in the lantern.
static func flame() -> MeshInstance3D:
	var mesh: MeshInstance3D = _shared("flame", 200.0, func(b: KitMesh.Builder) -> void:
		b.cyl("trim:warm", 0.045, 0.16, KitMesh.xf(Vector3(0, -0.09, 0)), 0.02, 10))
	mesh.position = Vector3(-0.72, 1.86, -DEEP * 0.5 - 0.2)
	return mesh


# --- Grandad's chair and his tree --------------------------------------------------------------------

## A plain old armchair of oak. It looks along -Z. Its last spindle was mended with a lighter wood.
static func chair() -> MeshInstance3D:
	return _shared("chair", 160.0, func(b: KitMesh.Builder) -> void:
		var seat: float = 0.44
		b.box(OAK, Vector3(0.54, 0.045, 0.5), KitMesh.xf(Vector3(0, seat, 0)), 0.02, 2)
		b.box(OAK, Vector3(0.5, 0.03, 0.05), KitMesh.xf(Vector3(0, seat - 0.005, -0.255)), 0.014, 2)
		for x: float in [-1.0, 1.0]:
			_turned(b, Vector3(x * 0.27, 0, -0.27), Vector3(x * 0.2, seat - 0.02, -0.18), 0.024)
			_turned(b, Vector3(x * 0.25, 0, 0.29), Vector3(x * 0.19, seat - 0.02, 0.18), 0.024)
			b.rod(OAK, Vector3(x * 0.245, 0.17, -0.235), Vector3(x * 0.23, 0.17, 0.245), 0.013, 6)
			# The arm: a flat rest on two posts, worn pale by a hand.
			_turned(b, Vector3(x * 0.24, seat + 0.02, -0.16), Vector3(x * 0.285, seat + 0.25, -0.17), 0.017)
			b.box(OAK_LIGHT, Vector3(0.075, 0.026, 0.44), KitMesh.xf(Vector3(x * 0.285, seat + 0.262, 0.02), Vector3(0, x * 3.0, 0)), 0.012, 2)
			b.rod(OAK, Vector3(x * 0.235, seat, 0.215), Vector3(x * 0.27, seat + 0.56, 0.32), 0.02, 8)
		b.rod(OAK, Vector3(-0.235, 0.17, 0.0), Vector3(0.235, 0.17, 0.0), 0.013, 6)
		for k: int in 6:
			var x: float = lerpf(-0.17, 0.17, k / 5.0)
			b.rod(OAK_LIGHT if k == 4 else OAK, Vector3(x, seat, 0.215 + 0.012 * cos(x * 8.0)), Vector3(x * 1.15, seat + 0.55, 0.335), 0.0105, 6)
		b.add(OAK, KitMesh._prim("tw_wind_crest", _crest_prim), KitMesh.xf(Vector3(0, seat + 0.515, 0.345), Vector3(9, 0, 0))))


## The crest rail of the chair: one bowed board, higher in the middle, y = 0 its lower edge.
static func _crest_prim() -> Array:
	var steps: int = 14
	var cuts: Array[PackedVector3Array] = []
	for k: int in steps + 1:
		var a: float = lerpf(-1.0, 1.0, float(k) / steps)
		var x: float = a * 0.31
		var z: float = -0.045 * a * a
		var top: float = 0.15 - 0.05 * a * a - 0.03 * pow(a, 8.0)
		var low: float = 0.012 * a * a
		cuts.append(PackedVector3Array([Vector3(x, low, z - 0.013), Vector3(x, top - 0.012, z - 0.013), Vector3(x, top, z - 0.004),
			Vector3(x, top, z + 0.006), Vector3(x, top - 0.012, z + 0.015), Vector3(x, low, z + 0.015)]))
	var faces: Array = []
	for k: int in steps:
		for q: int in 6:
			var r: int = (q + 1) % 6
			faces.append([cuts[k][r], cuts[k + 1][r], cuts[k + 1][q], cuts[k][q]])
	for q: Array in [[0, 1, 4, 5], [1, 2, 3, 4]]:
		faces.append([cuts[steps][q[0]], cuts[steps][q[1]], cuts[steps][q[2]], cuts[steps][q[3]]])
		faces.append([cuts[0][q[3]], cuts[0][q[2]], cuts[0][q[1]], cuts[0][q[0]]])
	return _faces(faces, func(_p: Vector3) -> Color: return Color(0.1, 1.0, 0.0))


## A turned leg: thick in the middle, with a ring.
static func _turned(b: KitMesh.Builder, from: Vector3, to: Vector3, r: float) -> void:
	var h: float = from.distance_to(to)
	var p := PackedVector3Array([Vector3(0, 0, 0), Vector3(r * 0.7, 0, 0), Vector3(r * 0.75, h * 0.1, 0), Vector3(r * 1.12, h * 0.42, 0), Vector3(r * 0.8, h * 0.62, 0),
		Vector3(r * 1.25, h * 0.68, 0), Vector3(r * 0.8, h * 0.74, 0), Vector3(r * 0.95, h * 0.92, 0), Vector3(r * 0.9, h, 0), Vector3(0, h, 0)])
	b.add(OAK, KitMesh.lathe(p, 8), KitMesh.look_y(from, to - from))


## The tree Grandad planted: it came up to Pim's knee. Three hundred years of wind have laid its
## crown along -Z. A ring of stones is still round its foot.
static func tree() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5441, {}, "restored")
	var foot := Vector3(0, -0.25, 0)
	var limbs: Array[PackedVector3Array] = [
		PackedVector3Array([foot, Vector3(0.05, 0.5, 0.06), Vector3(-0.04, 1.05, -0.12), Vector3(0.06, 1.55, -0.5), Vector3(0.0, 1.95, -1.05)]),
		PackedVector3Array([Vector3(-0.03, 1.0, -0.1), Vector3(-0.34, 1.45, -0.3), Vector3(-0.6, 1.75, -0.8), Vector3(-0.72, 1.92, -1.35)]),
		PackedVector3Array([Vector3(0.03, 1.4, -0.38), Vector3(0.4, 1.72, -0.62), Vector3(0.66, 1.92, -1.1)]),
		PackedVector3Array([Vector3(0.0, 1.95, -1.05), Vector3(0.08, 2.1, -1.6), Vector3(0.02, 2.14, -2.1)]),
		PackedVector3Array([Vector3(-0.02, 1.2, -0.2), Vector3(0.1, 1.75, -0.05), Vector3(0.12, 2.15, -0.35)])]
	var thick: Array[float] = [0.13, 0.065, 0.06, 0.06, 0.05]
	for i: int in limbs.size():
		_limb(b, limbs[i], thick[i])
	for k: int in 5:  # roots
		var a: float = TAU * k / 5.0 + 0.4
		_limb(b, PackedVector3Array([Vector3(0, 0.28, 0), Vector3(cos(a) * 0.17, 0.07, sin(a) * 0.17), Vector3(cos(a) * 0.42, -0.1, sin(a) * 0.42)]), 0.06)
	# The crown: flat cushions of leaves, each lower and longer down the wind.
	var pads: Array = [[Vector3(0.1, 2.1, -0.4), 0.5], [Vector3(0.0, 2.2, -1.0), 0.66], [Vector3(-0.68, 1.95, -1.2), 0.52], [Vector3(0.62, 1.98, -1.05), 0.5], [Vector3(0.05, 2.12, -1.85), 0.58], [Vector3(-0.4, 2.02, -1.8), 0.4], [Vector3(-0.42, 1.9, -0.7), 0.36]]
	for p: Array in pads:
		var r: float = p[1]
		for k: int in 13:
			var a: float = k * 2.399963
			var out: float = sqrt((k + 0.5) / 13.0)
			var at: Vector3 = (p[0] as Vector3) + Vector3(cos(a) * out * r, (1.0 - out * out) * r * 0.32 - 0.1, sin(a) * out * r * 1.25)
			var lean := Basis(Vector3.RIGHT, -0.45) * Basis(Vector3(sin(a), 0, -cos(a)), -0.5 * out)
			KitProps.bush(b, Transform3D(lean.scaled(Vector3(1.0, 0.75, 1.0)), at), 0.3 + 0.06 * sin(k * 2.7))
	root.add_child(_done(b))
	var ring := KitMesh.Builder.new(5442, {}, "restored")
	for k: int in 11:
		var a: float = TAU * k / 11.0
		var s: float = 0.13 + 0.03 * sin(k * 4.3)
		ring.add("concrete", KitMesh.pebble(k % 3), Transform3D(Basis(Vector3.UP, k * 1.9).scaled(Vector3(s * 1.2, s * 0.75, s)), Vector3(cos(a) * 0.68, 0.03, sin(a) * 0.68)))
	var stones: MeshInstance3D = _done(ring, 160.0)
	stones.name = "Stones"
	root.add_child(stones)
	return root


## A branch that thins towards its tip.
static func _limb(b: KitMesh.Builder, pts: PackedVector3Array, r: float) -> void:
	for i: int in pts.size() - 1:
		var a: float = r * lerpf(1.0, 0.35, float(i) / (pts.size() - 1))
		var c: float = r * lerpf(1.0, 0.35, float(i + 1) / (pts.size() - 1))
		var h: float = pts[i].distance_to(pts[i + 1])
		var p := PackedVector3Array([Vector3(0, -a * 0.4, 0), Vector3(a * 0.8, -a * 0.3, 0), Vector3(a, 0, 0), Vector3(c, h, 0), Vector3(c * 0.7, h + c * 0.4, 0), Vector3(0, h + c * 0.5, 0)])
		b.add(BARK, KitMesh.lathe(p, 8), KitMesh.look_y(pts[i], pts[i + 1] - pts[i]))
