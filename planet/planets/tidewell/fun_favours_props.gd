extends RefCounted
## What the islands' favours (fun_favours.gd) are made of: the board with the note, the pennant that
## shows the place from afar, and the things of the first four favours: the sea mark's odd trash, the
## crab's pool, the bottle rail, the sign with its stencils and pots. y = 0 is the ground, +Z the front.
## The other four: fun_favours_props_b.gd.

const Outer := preload("res://planet/planets/tidewell/outer_props.gd")
const WOOD := "wood:#8f6a47"
const WOOD_DARK := "wood:#664a33"
const CREAM := "paint:#f1e8d2"
const RED := "paint:#c8402f"
const BLUE := "paint:#2f5f86"
const YELLOW := "paint:#f2b233"
const ORANGE := "paint:#e06a2c"
const INK := "paint:#23404a"
const ROPE := "paint:#a08a60"
const IRON := "dark_steel"
const BRASS := "paint:#c4933a"

static var _mats: Dictionary = {}


static func board() -> Array:
	var stack := Node3D.new()
	var y: float = 0.0
	stack.add_child(cairn_foot())
	for k: int in ITEMS.size():
		var it: Node3D = item(k)
		it.position.y = FOOT_H + y
		y += float(ITEMS[k][1])
		stack.add_child(it)
	var rail: Node3D = bottle_rail()
	for k: int in 5:
		var bot: Node3D = bottle(k)
		bot.position = bottle_at(k)
		set_water(bot, k / 5.0)
		rail.add_child(bot)
	var sign_: Node3D = sign_board(true, "North Quay")
	for k: int in 3:
		var p: Node3D = print_of(k, k)
		p.transform = field_xf(k, true)
		sign_.add_child(p)
	var out: Array = [[note_board("note"), "board"], [pennant(), "pennant"], [stack, "stack"], [crab_pool(true), "pool"], [rail, "rail"],
		[sign_, "sign"], [stencil_rack([true, true, true]), "rack"], [pots(), "pots"], [stencil(0, 1), "stencil"], [horn(), "horn"]]
	for k: int in ITEMS.size():
		out.append([item(k), str(ITEMS[k][0])])
	return out


static func done(root: Node3D, b: KitMesh.Builder, far_m: float = 170.0) -> Node3D:
	if b.surface_count() > 0:
		var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
		mesh.visibility_range_end = far_m
		root.add_child(mesh)
	return root


static func solid(root: Node3D, size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	root.add_child(body)


# --- The board and the pennant ----------------------------------------------------------------------

## look: "note" (something is asked), "thanks" (done: a drawing hangs there).
static func note_board(look: String) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5700, {}, "restored")
	for x: float in [-0.62, 0.62]:
		b.rod(WOOD_DARK, Vector3(x, -0.3, 0), Vector3(x * 0.97, 1.95, 0), 0.065, 8)
		b.cyl(ROPE, 0.085, 0.1, KitMesh.xf(Vector3(x, 0.72, 0)), 0.03, 10)
	for k: int in 5:
		b.box(WOOD if k % 2 == 0 else "wood:#9c7850", Vector3(1.44 - 0.05 * (k % 2), 0.19, 0.05), KitMesh.xf(Vector3(0.012 * (k % 3), 0.93 + k * 0.2, 0.06), Vector3(0, 0, [0.6, -0.4, 0.3, -0.7, 0.2][k])), 0.012)
		for x: float in [-0.6, 0.6]:
			b.add("steel", KitMesh.bolt(0.018, 0.014), KitMesh.xf(Vector3(x, 0.93 + k * 0.2, 0.085), Vector3(90, 0, 0)))
	# A small roof of driftwood shingles.
	for s: float in [-1.0, 1.0]:
		for k: int in 6:
			b.box(BLUE if (k + int(s)) % 3 else "paint:#3b6f96", Vector3(0.27, 0.035, 0.34), KitMesh.xf(Vector3(-0.68 + k * 0.272, 2.03, 0.04 + s * 0.14), Vector3(s * 34.0, 0, 0.8 * ((k % 3) - 1))), 0.01)
	b.rod(WOOD_DARK, Vector3(-0.84, 2.13, 0.04), Vector3(0.84, 2.13, 0.04), 0.035, 7)
	# A tin can for a lamp-black pencil, a hook with a dead crab line.
	b.cyl("steel", 0.05, 0.12, KitMesh.xf(Vector3(0.52, 0.86, 0.13)), 0.008, 12)
	b.rod(YELLOW, Vector3(0.52, 0.9, 0.13), Vector3(0.55, 1.07, 0.14), 0.01, 6)
	var paper: Transform3D = KitMesh.xf(Vector3(-0.1, 1.36, 0.1), Vector3(-3, 0, -3.5))
	b.box(CREAM, Vector3(0.56, 0.68, 0.008), paper, 0.003)
	b.cyl(RED, 0.028, 0.03, paper * KitMesh.xf(Vector3(0, 0.3, 0.0), Vector3(90, 0, 0)), 0.01, 10)
	if look == "note":
		for k: int in 6:
			b.box(INK, Vector3(0.4 - 0.09 * ((k * 7) % 3), 0.018, 0.004), paper * KitMesh.xf(Vector3(-0.03 * ((k * 7) % 3), 0.19 - k * 0.075, 0.006)), 0.001)
		# The flag is up: somebody asks.
		b.rod("steel", Vector3(0.74, 1.5, 0), Vector3(0.74, 2.28, 0), 0.014, 6)
		b.box(ORANGE, Vector3(0.3, 0.2, 0.014), KitMesh.xf(Vector3(0.89, 2.17, 0), Vector3(0, 0, -5)), 0.004)
	else:
		# A drawing of a robot with very long arms: thank you.
		var ink := func(from: Vector2, to: Vector2, r: float = 0.008) -> void:
			b.rod(INK, paper * Vector3(from.x, from.y, 0.006), paper * Vector3(to.x, to.y, 0.006), r, 5)
		b.box(YELLOW, Vector3(0.15, 0.17, 0.006), paper * KitMesh.xf(Vector3(0, -0.04, 0.005)), 0.002)
		b.box(ORANGE, Vector3(0.19, 0.12, 0.006), paper * KitMesh.xf(Vector3(0.01, 0.12, 0.005), Vector3(0, 0, 6)), 0.002)
		for s: float in [-1.0, 1.0]:
			b.cyl(INK, 0.014, 0.01, paper * KitMesh.xf(Vector3(0.01 + s * 0.045, 0.13, 0.004), Vector3(90, 0, 0)), 0.002, 8)
			ink.call(Vector2(s * 0.08, -0.02), Vector2(s * 0.2, 0.17 + s * 0.02))
			ink.call(Vector2(s * 0.04, -0.12), Vector2(s * 0.05, -0.23))
		b.add(RED, _flat([_heart(0.1)], 0.004), paper * KitMesh.xf(Vector3(0.19, 0.24, 0.004), Vector3(0, 0, -12)))
	return done(root, b)


static func _heart(size: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in 20:
		var a: float = TAU * k / 20.0
		out.append(Vector2(16.0 * pow(sin(a), 3.0), 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * size / 32.0)
	return out


## A tall bamboo with an orange pennant: seen over the heaps.
static func pennant() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5701, {}, "restored")
	for k: int in 6:
		b.cyl("wood:#b79a5e", 0.045 - k * 0.004, 0.86, KitMesh.xf(Vector3(0, k * 0.84, 0), Vector3(0, k * 40.0, 0)), 0.012, 8)
	for k: int in 5:
		b.add("paint:#8f8a7e", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3(0.2, 0.16, 0.18)), Vector3(cos(k * 1.257) * 0.2, 0.05, sin(k * 1.257) * 0.2)))
	done(root, b, 260.0)
	var cloth := MeshInstance3D.new()
	cloth.name = "Cloth"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N: int = 9
	for k: int in N + 1:  # a long pointed cloth with three soft folds in it
		var t: float = float(k) / N
		for s: float in [1.0, -1.0]:
			st.set_uv(Vector2(t, 0.5 - s * 0.5))
			st.add_vertex(Vector3(t * 1.5, s * 0.32 * (1.0 - t * 0.92) - t * 0.16, sin(t * 8.0) * 0.1 * t))
	for k: int in N:
		for i: int in [0, 1, 2, 2, 1, 3]:
			st.add_index(k * 2 + i)
	st.generate_normals()
	cloth.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#d9622a")
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = m
	cloth.position = Vector3(0.03, 4.55, 0)
	cloth.visibility_range_end = 260.0
	root.add_child(cloth)
	return root


# --- The sea mark: odd things on top of each other ---------------------------------------------------

const FOOT_H: float = 0.34
## [name, height as it lies in the stack, weight of its heavy end]. Biggest first here; any order goes.
const ITEMS: Array = [["washer", 0.88, 1.0], ["fridge", 0.72, 0.95], ["drum", 0.6, 0.8], ["tyre", 0.27, 0.6], ["crt", 0.5, 0.7], ["cone", 0.75, 0.35]]


## Old sleepers in a square, wedged with stones.
static func cairn_foot() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5710, {}, "repaired")
	for k: int in 4:
		b.box(WOOD_DARK, Vector3(1.9, 0.17, 0.36), KitMesh.xf(Vector3(0, 0.08, -0.69 + k * 0.46), Vector3(0, [0.5, -1.0, 0.8, -0.4][k], 0)), 0.03)
	for k: int in 3:
		b.box(WOOD, Vector3(0.4, 0.16, 1.86), KitMesh.xf(Vector3(-0.62 + k * 0.62, 0.25, 0), Vector3(0, [1.2, -0.6, -1.4][k], 0)), 0.03)
	for k: int in 11:
		var a: float = TAU * k / 11.0
		b.add("paint:#8f8a7e" if k % 3 else "paint:#a39c8c", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a * 2.0).scaled(Vector3(0.24, 0.17, 0.2) * (0.8 + 0.3 * sin(k * 2.1))), Vector3(cos(a) * 1.13, 0.05, sin(a) * 1.13)))
	return done(root, b, 260.0)


## Thing k lying as it goes on the stack. An iron net weight is chained to its heavy end, at +Z.
static func item(k: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5720 + k, {}, "repaired")
	var h: float = ITEMS[k][1]
	var end: float = 0.45
	match str(ITEMS[k][0]):
		"washer":
			_junk(root, "washer", Vector3(0.78, h, 0.7), Basis.IDENTITY)
		"fridge":
			_junk(root, "fridge", Vector3(1.5, h, 0.82), Basis(Vector3.BACK, PI * 0.5))
			end = 0.47
		"drum":
			_junk(root, "drum_01", Vector3(0.95, h, 0.66), Basis(Vector3.BACK, PI * 0.5))
			end = 0.38
			for s: float in [-1.0, 1.0]:  # chocks, or it would roll
				b.box(WOOD, Vector3(0.7, 0.1, 0.13), KitMesh.xf(Vector3(0, 0.05, s * 0.25), Vector3(s * 24.0, 0, 0)), 0.02)
		"tyre":
			_junk(root, "tyre_01", Vector3(0.95, h, 0.95), Basis.IDENTITY)
			b.box(WOOD, Vector3(0.62, 0.05, 0.62), KitMesh.xf(Vector3(0, h - 0.02, 0), Vector3(0, 20, 0)), 0.01)
			end = 0.52
		"crt":
			_junk(root, "crt", Vector3(0.72, h, 0.62), Basis.IDENTITY)
			end = 0.4
		_:
			b.box("paint:#3a3f42", Vector3(0.62, 0.06, 0.62), KitMesh.xf(Vector3(0, 0.03, 0)), 0.02)
			b.add(ORANGE, KitMesh.lathe(PackedVector3Array([Vector3(0.25, 0.05, 0), Vector3(0.235, 0.09, 0), Vector3(0.17, 0.3, 0)]), 20))
			b.add(CREAM, KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0.3, 0), Vector3(0.115, 0.48, 0)]), 20))
			b.add(ORANGE, KitMesh.lathe(PackedVector3Array([Vector3(0.115, 0.48, 0), Vector3(0.045, 0.73, 0), Vector3(0.03, 0.75, 0), Vector3(0, 0.75, 0)]), 20))
			end = 0.31
	# The weight: a ringed iron pear on two links, painted white so that the heavy end is seen.
	var at := Vector3(0, h * 0.42, end + 0.07)
	b.add(CREAM, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.17, 0), Vector3(0.07, -0.165, 0), Vector3(0.115, -0.11, 0), Vector3(0.11, -0.04, 0), Vector3(0.05, 0.06, 0), Vector3(0.03, 0.08, 0), Vector3(0, 0.085, 0)]), 14), KitMesh.xf(at))
	b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0.117, -0.1, 0), Vector3(0.12, -0.09, 0), Vector3(0.115, -0.05, 0), Vector3(0.11, -0.045, 0)]), 14), KitMesh.xf(at))
	b.rod(IRON, at + Vector3(0, 0.07, 0), Vector3(0, h * 0.78, end - 0.06), 0.016, 6)
	b.rod(ROPE, Vector3(-0.2, h * 0.8, end - 0.08), Vector3(0.2, h * 0.8, end - 0.08), 0.02, 6)
	return done(root, b, 260.0)


## A piece of the game's own trash, turned by `turn` and fitted into size, on y = 0.
static func _junk(root: Node3D, piece: String, size: Vector3, turn: Basis) -> MeshInstance3D:
	var mesh: Mesh = JunkLooks.kit_item(piece, 0)
	if mesh == null:
		return null
	var n := MeshInstance3D.new()
	n.name = "Junk"
	n.mesh = mesh
	var box: AABB = Transform3D(turn, Vector3.ZERO) * mesh.get_aabb()
	var by := Vector3(size.x / box.size.x, size.y / box.size.y, size.z / box.size.z)
	var c: Vector3 = box.get_center()
	n.transform = Transform3D(Basis.from_scale(by) * turn, Vector3(-c.x * by.x, -box.position.y * by.y, -c.z * by.z))
	n.visibility_range_end = 260.0
	root.add_child(n)
	return n


# --- The crab's pool ---------------------------------------------------------------------------------

## A ring of stones with an old tub's worth of sea in it. home: the crab lives there now, so it says so.
static func crab_pool(home: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5730, {}, "restored")
	b.cyl("paint:#c2b18a", 1.32, 0.1, KitMesh.xf(Vector3(0, -0.03, 0)), 0.03, 28)
	for k: int in 19:
		var a: float = TAU * k / 19.0
		if k in [4, 5]:
			continue  # the way in, at the front
		var s: float = 0.85 + 0.3 * sin(k * 2.3)
		b.add(["paint:#8f8a7e", "paint:#a39c8c", "paint:#77736a"][k % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a * 3.0).scaled(Vector3(0.3, 0.25, 0.26) * s), Vector3(cos(a) * 1.36, 0.1, sin(a) * 1.36)))
	for k: int in 7:  # weed and shells between them
		var a: float = 2.6 + k * 0.74
		var p := Vector3(cos(a) * 1.12, 0.06, sin(a) * 1.12)
		for j: int in 4:
			b.rod(["paint:#6b6a2a", "paint:#55602a"][j % 2], p + Vector3(j * 0.03 - 0.05, 0, 0), p + Vector3(j * 0.05 - 0.08, 0.2 + 0.07 * sin(k + j * 2.0), 0.05 * sin(j * 3.0)), 0.014, 5)
		b.add([CREAM, "paint:#d9a08c"][k % 2], KitMesh.lathe(PackedVector3Array([Vector3(0.09, 0, 0), Vector3(0.07, 0.03, 0.4), Vector3(0.03, 0.06, 0), Vector3(0, 0.07, 0)]), 9), KitMesh.xf(Vector3(cos(a + 0.35) * 1.02, 0.07, sin(a + 0.35) * 1.02), Vector3(12, k * 50.0, 0)))
	if home:
		b.rod(WOOD_DARK, Vector3(1.55, -0.2, -0.5), Vector3(1.55, 1.15, -0.5), 0.045, 7)
		var plate: Transform3D = KitMesh.xf(Vector3(1.55, 1.12, -0.44), Vector3(-4, 0, 3))
		b.box(WOOD, Vector3(0.86, 0.66, 0.04), plate, 0.012)
		b.box(CREAM, Vector3(0.78, 0.58, 0.02), plate * KitMesh.xf(Vector3(0, 0, 0.02)), 0.006)
		Outer._picture(b, "crab", plate * Transform3D(Basis.from_scale(Vector3(0.8, 0.8, 1.0)), Vector3(0, -0.02, 0.035)))
	done(root, b, 200.0)
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.2
	disc.bottom_radius = 1.2
	disc.height = 0.02
	disc.radial_segments = 28
	disc.rings = 1
	water.mesh = disc
	water.position.y = 0.09
	water.material_override = water_mat()
	water.visibility_range_end = 120.0
	root.add_child(water)
	return root


static func water_mat() -> StandardMaterial3D:
	if not _mats.has("water"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.5, 0.54, 0.66)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.06
		m.metallic_specular = 0.7
		_mats["water"] = m
	return _mats["water"]


## What the robot has put on to look the part: two shells, a starfish and some weed, for its back.
static func crab_dress() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5731, {}, "restored")
	var shell := PackedVector3Array([Vector3(0.12, 0, 0), Vector3(0.1, 0.045, 0.4), Vector3(0.05, 0.09, 0), Vector3(0, 0.105, 0)])
	b.add(CREAM, KitMesh.lathe(shell, 10), KitMesh.xf(Vector3(-0.13, 0.0, 0.05), Vector3(8, 0, 10)))
	b.add("paint:#d9a08c", KitMesh.lathe(shell, 10), Transform3D(Basis.from_scale(Vector3.ONE * 0.75), Vector3(0.12, 0.0, 0.14)))
	for k: int in 5:
		var a: float = TAU * k / 5.0
		b.add("paint:#e08a3c", KitMesh.pebble(1), Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(0.075, 0.018, 0.032)), Vector3(0.05 + cos(a) * 0.06, 0.02, -0.1 + sin(a) * 0.06)))
	for k: int in 5:
		b.rod("paint:#55602a", Vector3(-0.2 + k * 0.09, 0.0, 0.2), Vector3(-0.22 + k * 0.1, -0.2 - 0.05 * (k % 2), 0.27), 0.014, 5)
	return done(root, b, 90.0)


# --- The bottles ---------------------------------------------------------------------------------------

const RAIL_Y: float = 1.72
const BOTTLES: int = 5
const BOTTLE_GAP: float = 0.62
const GLASS: Array[Color] = [Color(0.25, 0.55, 0.42), Color(0.62, 0.4, 0.16), Color(0.3, 0.5, 0.68), Color(0.42, 0.6, 0.3), Color(0.66, 0.6, 0.5)]


static func bottle_at(k: int) -> Vector3:
	return Vector3((k - 2) * BOTTLE_GAP, RAIL_Y - 0.12, 0.0)


static func bottle_rail() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5740, {}, "restored")
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.38, 0.38]:
			b.rod(WOOD_DARK, Vector3(s * 1.72, -0.15, z), Vector3(s * 1.62, RAIL_Y + 0.14, -z * 0.12), 0.055, 8)
		b.rod(WOOD, Vector3(s * 1.7, 0.55, -0.27), Vector3(s * 1.7, 0.55, 0.27), 0.035, 7)
		b.cyl(ROPE, 0.1, 0.13, KitMesh.xf(Vector3(s * 1.625, RAIL_Y - 0.02, 0)), 0.03, 10)
	b.rod(WOOD, Vector3(-1.95, RAIL_Y + 0.02, 0), Vector3(1.95, RAIL_Y + 0.02, 0), 0.06, 9)
	for k: int in BOTTLES:
		b.cyl(ROPE, 0.072, 0.07, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3((k - 2) * BOTTLE_GAP + 0.035, RAIL_Y + 0.02, 0)), 0.02, 10)
	# The wind's paddle at the end: it turns a drum of wooden hammers. Its own node, "Paddle".
	b.rod(IRON, Vector3(1.95, RAIL_Y + 0.02, 0), Vector3(2.12, RAIL_Y + 0.02, 0), 0.02, 6)
	done(root, b, 200.0)
	var paddle := Node3D.new()
	paddle.name = "Paddle"
	paddle.position = Vector3(2.14, RAIL_Y + 0.02, 0)
	root.add_child(paddle)
	var p := KitMesh.Builder.new(5741, {}, "restored")
	for k: int in 4:
		var t := Transform3D(Basis(Vector3.RIGHT, TAU * k / 4.0), Vector3.ZERO)
		p.rod(WOOD, t * Vector3.ZERO, t * Vector3(0, 0.34, 0), 0.014, 5)
		p.box([RED, CREAM][k % 2], Vector3(0.02, 0.2, 0.17), t * KitMesh.xf(Vector3(0, 0.33, 0), Vector3(0, 24, 0)), 0.005)
	p.cyl(BRASS, 0.05, 0.07, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.035, 0, 0)), 0.015, 10)
	done(paddle, p, 120.0)
	# A wooden cup on a bucket: for pouring.
	return root


## Hangs from its neck: y = 0 is the cord at the rail. The water inside is the node "Water".
static func bottle(k: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5745 + k, {}, "restored")
	b.rod(ROPE, Vector3(-0.03, 0.12, 0), Vector3(-0.04, -0.13, 0), 0.008, 5)
	b.rod(ROPE, Vector3(0.03, 0.12, 0), Vector3(0.04, -0.13, 0), 0.008, 5)
	b.cyl(ROPE, 0.05, 0.035, KitMesh.xf(Vector3(0, -0.15, 0)), 0.01, 10)
	done(root, b, 90.0)
	var wide: float = [0.13, 0.12, 0.14, 0.115, 0.125][k]
	var water := MeshInstance3D.new()
	water.name = "Water"
	var fill := CylinderMesh.new()
	fill.top_radius = wide - 0.014
	fill.bottom_radius = wide - 0.018
	fill.height = 1.0
	fill.radial_segments = 18
	fill.rings = 1
	water.mesh = fill
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.16, 0.44, 0.62)
	wm.roughness = 0.15
	water.material_override = wm
	water.visibility_range_end = 90.0
	root.add_child(water)
	var skin := MeshInstance3D.new()
	var prim: Array = KitMesh.lathe(PackedVector3Array([Vector3(0, -0.84, 0), Vector3(wide - 0.02, -0.84, 0), Vector3(wide, -0.82, 0), Vector3(wide, -0.4, 0), Vector3(wide * 0.86, -0.33, 0), Vector3(0.048, -0.24, 0), Vector3(0.042, -0.12, 0), Vector3(0.055, -0.11, 0), Vector3(0.055, -0.085, 0), Vector3(0.036, -0.085, 0)]), 20)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = prim[0]
	arr[Mesh.ARRAY_NORMAL] = prim[1]
	arr[Mesh.ARRAY_INDEX] = prim[4]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	skin.mesh = mesh
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(GLASS[k], 0.42)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.04
	g.metallic_specular = 0.8
	g.rim_enabled = true
	g.rim = 0.35
	skin.material_override = g
	skin.visibility_range_end = 120.0
	root.add_child(skin)
	return root


## full 0 to 1.
static func set_water(bot: Node3D, full: float) -> void:
	var water: Node3D = bot.get_node("Water") as Node3D
	var h: float = maxf(0.4 * full, 0.012)
	water.scale = Vector3(1, h, 1)
	water.position.y = -0.825 + h * 0.5


## The harbour's old call: a brass horn on a post with a crank and a paper roll.
static func horn() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5750, {}, "restored")
	b.rod(WOOD_DARK, Vector3(0, -0.2, 0), Vector3(0, 0.95, 0), 0.08, 9)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		b.rod(WOOD, Vector3(cos(a) * 0.38, 0, sin(a) * 0.38), Vector3(0, 0.42, 0), 0.035, 6)
	b.box(BLUE, Vector3(0.5, 0.36, 0.36), KitMesh.xf(Vector3(0, 1.12, 0)), 0.04)
	b.box(CREAM, Vector3(0.36, 0.2, 0.02), KitMesh.xf(Vector3(0, 1.12, 0.185)), 0.006)
	for k: int in 5:  # five holes in the paper roll, high and low as the call goes
		b.cyl(INK, 0.017, 0.012, KitMesh.xf(Vector3(-0.13 + k * 0.065, 1.07 + [0.04, 0.09, 0.065, 0.04, 0.012][k], 0.19), Vector3(90, 0, 0)), 0.003, 8)
	b.cyl(WOOD, 0.045, 0.42, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.21, 1.34, 0.02)), 0.01, 10)
	b.rod("steel", Vector3(0.25, 1.1, 0), Vector3(0.35, 1.1, 0), 0.018, 6)
	b.rod("steel", Vector3(0.35, 1.1, 0), Vector3(0.35, 0.95, 0.05), 0.016, 6)
	b.rod(RED, Vector3(0.33, 0.95, 0.05), Vector3(0.44, 0.95, 0.05), 0.026, 7)
	var t: Transform3D = KitMesh.xf(Vector3(-0.05, 1.28, 0.0), Vector3(52, 0, 0))
	b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0.035, 0, 0), Vector3(0.045, 0.24, 0), Vector3(0.08, 0.42, 0), Vector3(0.16, 0.56, 0), Vector3(0.27, 0.63, 0.5), Vector3(0.275, 0.64, 0.8), Vector3(0.25, 0.625, 0), Vector3(0.13, 0.53, 0), Vector3(0.05, 0.4, 0), Vector3(0, 0.36, 0)]), 22), t)
	return done(root, b, 170.0)


# --- The sign -------------------------------------------------------------------------------------------

const SHAPES: Array[String] = ["whale", "boat", "tern"]
const PAINTS: Array[String] = ["#c8402f", "#2f5f86", "#f2b233", "#f4efe2"]
const SIGN_W: float = 3.5
const FIELD_W: float = 1.0
const SIGN_UP_Y: float = 2.05
const SIGN_LOW_Y: float = 0.84


## The picture's outline, about 0.8 wide round its middle, one or more pieces.
static func shape(k: int) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	match k:
		0:
			out.append(PackedVector2Array([Vector2(-0.4, 0.02), Vector2(-0.385, 0.1), Vector2(-0.33, 0.165), Vector2(-0.24, 0.2), Vector2(-0.12, 0.2), Vector2(0.0, 0.165), Vector2(0.12, 0.1), Vector2(0.22, 0.045),
				Vector2(0.29, 0.05), Vector2(0.31, 0.13), Vector2(0.27, 0.23), Vector2(0.36, 0.2), Vector2(0.4, 0.25), Vector2(0.43, 0.2), Vector2(0.5, 0.19), Vector2(0.43, 0.11), Vector2(0.38, 0.0),
				Vector2(0.29, -0.09), Vector2(0.15, -0.15), Vector2(-0.02, -0.18), Vector2(-0.06, -0.27), Vector2(-0.15, -0.29), Vector2(-0.14, -0.19), Vector2(-0.28, -0.16), Vector2(-0.37, -0.08)]))
			for s: float in [-1.0, 1.0]:  # the spout
				out.append(PackedVector2Array([Vector2(-0.225, 0.24), Vector2(-0.195, 0.24), Vector2(-0.195 + s * 0.05, 0.33), Vector2(-0.19 + s * 0.13, 0.35), Vector2(-0.2 + s * 0.14, 0.315), Vector2(-0.215 + s * 0.075, 0.3)]))
		1:
			out.append(PackedVector2Array([Vector2(-0.42, -0.1), Vector2(-0.3, -0.27), Vector2(0.26, -0.27), Vector2(0.43, -0.08), Vector2(0.2, -0.115), Vector2(-0.2, -0.12)]))
			out.append(PackedVector2Array([Vector2(-0.035, -0.07), Vector2(0.0, -0.07), Vector2(0.0, 0.36), Vector2(-0.035, 0.36)]))
			out.append(PackedVector2Array([Vector2(0.03, -0.05), Vector2(0.34, -0.05), Vector2(0.27, 0.08), Vector2(0.16, 0.22), Vector2(0.03, 0.34)]))
			out.append(PackedVector2Array([Vector2(-0.065, -0.05), Vector2(-0.3, -0.05), Vector2(-0.2, 0.09), Vector2(-0.065, 0.24)]))
		_:
			out.append(PackedVector2Array([Vector2(-0.45, 0.02), Vector2(-0.34, 0.075), Vector2(-0.27, 0.075), Vector2(-0.16, 0.05), Vector2(-0.12, 0.17), Vector2(-0.02, 0.3), Vector2(0.14, 0.38), Vector2(0.07, 0.24), Vector2(0.04, 0.07),
				Vector2(0.2, 0.045), Vector2(0.43, 0.1), Vector2(0.26, 0.0), Vector2(0.42, -0.06), Vector2(0.16, -0.06), Vector2(0.02, -0.075), Vector2(0.06, -0.2), Vector2(0.17, -0.31), Vector2(0.0, -0.25), Vector2(-0.11, -0.14), Vector2(-0.15, -0.05), Vector2(-0.27, -0.01), Vector2(-0.33, 0.02)]))
	return out


## Outlines as a flat plate thick metres deep, its front at z = thick.
static func _flat(pieces: Array, thick: float) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for p: PackedVector2Array in pieces:
		var base: int = v.size()
		for q: Vector2 in p:
			v.append(Vector3(q.x, q.y, thick))
			n.append(Vector3.BACK)
			c.append(Color(0, 1, 0.5))
			uv.append(q)
		var tris: PackedInt32Array = Geometry2D.triangulate_polygon(p)
		for i: int in range(0, tris.size(), 3):
			KitMesh._emit_tri(idx, base + tris[i], base + tris[i + 1], base + tris[i + 2], v[base + tris[i]], v[base + tris[i + 1]], v[base + tris[i + 2]], Vector3.BACK)
		var clock: float = 1.0 if Geometry2D.is_polygon_clockwise(p) else -1.0
		for i: int in p.size():
			var a: Vector2 = p[i]
			var d: Vector2 = p[(i + 1) % p.size()]
			var side := Vector3(a.y - d.y, d.x - a.x, 0).normalized() * clock
			var at: int = v.size()
			v.append_array([Vector3(a.x, a.y, 0), Vector3(d.x, d.y, 0), Vector3(d.x, d.y, thick), Vector3(a.x, a.y, thick)])
			for j: int in 4:
				n.append(side)
				c.append(Color(0.4, 1, 0.5))
				uv.append(Vector2(j, 0))
			KitMesh._emit_tri(idx, at, at + 1, at + 2, v[at], v[at + 1], v[at + 2], side)
			KitMesh._emit_tri(idx, at, at + 2, at + 3, v[at], v[at + 2], v[at + 3], side)
	return [v, n, c, uv, idx]


## Field k's middle on the board, front side. up: the sign hangs on its posts.
static func field_xf(k: int, up: bool) -> Transform3D:
	return sign_xf(up) * KitMesh.xf(Vector3((k - 1) * (FIELD_W + 0.1), 0.1, 0.045))


static func sign_xf(up: bool) -> Transform3D:
	return KitMesh.xf(Vector3(0, SIGN_UP_Y, 0.1)) if up else KitMesh.xf(Vector3(0, SIGN_LOW_Y, 0.36), Vector3(-34, 0, 0))


## Two posts with a cross beam. The board itself ("Plank") leans on trestles until it is hung up.
static func sign_board(up: bool, name_: String) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5760, {}, "restored")
	for s: float in [-1.0, 1.0]:
		b.rod(WOOD_DARK, Vector3(s * 1.5, -0.3, 0), Vector3(s * 1.5, 2.85, 0), 0.085, 9)
		b.cyl(CREAM, 0.1, 0.09, KitMesh.xf(Vector3(s * 1.5, 2.84, 0)), 0.03, 10)
		b.rod(WOOD, Vector3(s * 1.5, 2.2, 0), Vector3(s * 0.95, 2.72, 0), 0.04, 7)
	b.box(WOOD, Vector3(3.5, 0.13, 0.13), KitMesh.xf(Vector3(0, 2.74, 0)), 0.02)
	if not up:
		for s: float in [-1.0, 1.0]:  # trestles
			for z: float in [0.12, 0.72]:
				b.rod(WOOD, Vector3(s * 1.2, 0, z + (0.12 if z > 0.4 else -0.1)), Vector3(s * 1.2, 0.52 if z > 0.4 else 0.92, z), 0.03, 6)
			b.rod(WOOD, Vector3(s * 1.2, 0.3, 0.1), Vector3(s * 1.2, 0.3, 0.78), 0.022, 6)
	done(root, b, 260.0)
	var plank := Node3D.new()
	plank.name = "Plank"
	plank.transform = sign_xf(up)
	root.add_child(plank)
	var p := KitMesh.Builder.new(5761, {}, "restored")
	for k: int in 5:
		p.box("wood:#6f9aa0" if k % 2 == 0 else "wood:#779fa3", Vector3(SIGN_W, 0.236, 0.05), KitMesh.xf(Vector3(0.01 * ((k * 3) % 2), -0.48 + k * 0.24, 0)), 0.012)
	for s: float in [-1.0, 1.0]:
		p.box("wood:#e4dcc6", Vector3(0.09, 1.26, 0.075), KitMesh.xf(Vector3(s * (SIGN_W * 0.5 - 0.02), 0, 0.005)), 0.015)
		p.box("wood:#e4dcc6", Vector3(SIGN_W, 0.075, 0.075), KitMesh.xf(Vector3(0, s * 0.61, 0.005)), 0.015)
		p.box("wood:#e4dcc6", Vector3(0.03, 0.84, 0.06), KitMesh.xf(Vector3(s * (FIELD_W + 0.1) * 0.5, 0.13, 0.005)), 0.006)
	p.box("wood:#e4dcc6", Vector3(SIGN_W - 0.12, 0.03, 0.06), KitMesh.xf(Vector3(0, -0.31, 0.005)), 0.006)
	done(plank, p, 260.0)
	var text := Label3D.new()
	text.text = name_
	text.font_size = 96
	text.pixel_size = 0.0021
	text.outline_size = 0
	text.modulate = Color("#f4efe2")
	text.shaded = true
	text.double_sided = false
	text.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	text.position = Vector3(0, -0.45, 0.042)
	text.visibility_range_end = 120.0
	plank.add_child(text)
	return root


## A stencil's print: paint on wood, a little uneven at the rim.
static func print_of(shape_: int, paint: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5762, {}, "restored")
	b.add("wood:" + PAINTS[paint], _flat(shape(shape_), 0.006), KitMesh.xf(Vector3(0, -0.01, -0.018)))
	if shape_ == 0:
		b.cyl(INK, 0.018, 0.004, KitMesh.xf(Vector3(-0.3, 0.05, -0.012), Vector3(90, 0, 0)), 0.001, 8)
	return done(root, b, 260.0)


## A tin plate with the picture cut out of it. paint < 0: dry; else the rim of the hole is wet with it.
static func stencil(shape_: int, paint: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5765 + shape_, {}, "repaired")
	var cut: Array = []
	for half: float in [-1.0, 1.0]:  # cut in halves: a plate with a hole in it has no single outline
		var mid: float = [-0.21, -0.018, -0.02][shape_]
		var left: Array = [PackedVector2Array([Vector2(mid, -0.44), Vector2(half * 0.56, -0.44), Vector2(half * 0.56, 0.44), Vector2(mid, 0.44)])]
		for piece: PackedVector2Array in shape(shape_):
			var next: Array = []
			for p: PackedVector2Array in left:
				for q: PackedVector2Array in Geometry2D.clip_polygons(p, piece):
					if not Geometry2D.is_polygon_clockwise(q):
						next.append(q)
			left = next
		cut.append_array(left)
	b.add("steel", _flat(cut, 0.012), Transform3D.IDENTITY)
	if paint >= 0:
		b.add("paint:" + PAINTS[paint], _flat(shape(shape_).map(func(p: PackedVector2Array) -> PackedVector2Array: return _grown(p, 1.09)), 0.003), KitMesh.xf(Vector3(0, 0, -0.004)))
	b.rod(WOOD, Vector3(-0.2, 0.47, 0.01), Vector3(0.2, 0.47, 0.01), 0.026, 7)
	for s: float in [-1.0, 1.0]:
		b.rod(IRON, Vector3(s * 0.17, 0.42, 0.01), Vector3(s * 0.17, 0.47, 0.01), 0.012, 5)
	return done(root, b, 120.0)


static func _grown(p: PackedVector2Array, by: float) -> PackedVector2Array:
	var mid := Vector2.ZERO
	for q: Vector2 in p:
		mid += q / p.size()
	return PackedVector2Array(Array(p).map(func(q: Vector2) -> Vector2: return mid + (q - mid) * by))


static func rack_xf(k: int) -> Transform3D:
	return KitMesh.xf(Vector3((k - 1) * 1.2, 0.82, 0.1), Vector3(-14, 0, 0))


## The stencils stand in a rack; there[k]: this one is not in Lumi's hands.
static func stencil_rack(there: Array) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5770, {}, "restored")
	b.box(WOOD, Vector3(3.7, 0.07, 0.42), KitMesh.xf(Vector3(0, 0.33, 0.12)), 0.015)
	b.box(WOOD, Vector3(3.7, 0.09, 0.05), KitMesh.xf(Vector3(0, 0.41, 0.3)), 0.012)
	b.box(WOOD_DARK, Vector3(3.7, 0.08, 0.06), KitMesh.xf(Vector3(0, 1.05, -0.03)), 0.012)
	for x: float in [-1.75, -0.6, 0.6, 1.75]:
		b.rod(WOOD_DARK, Vector3(x, -0.1, -0.08), Vector3(x, 1.12, -0.08), 0.04, 7)
		b.rod(WOOD_DARK, Vector3(x, -0.05, 0.3), Vector3(x, 0.32, 0.26), 0.03, 6)
	done(root, b)
	for k: int in 3:
		if there[k]:
			var s: Node3D = stencil(k, -1)
			s.transform = rack_xf(k)
			root.add_child(s)
	return root


static func pot_at(k: int) -> Vector3:
	return Vector3((k - 1.5) * 0.92, 0.0, 0.0)


## Four pots of boat paint on a plank, each with drips of its own.
static func pots() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5775, {}, "restored")
	b.box(WOOD, Vector3(3.6, 0.06, 0.5), KitMesh.xf(Vector3(0, 0.36, 0)), 0.015)
	for x: float in [-1.6, 0.0, 1.6]:
		b.box(WOOD_DARK, Vector3(0.09, 0.36, 0.42), KitMesh.xf(Vector3(x, 0.17, 0)), 0.015)
	for k: int in 4:
		var at: Vector3 = pot_at(k) + Vector3(0, 0.39, 0)
		var col: String = "paint:" + PAINTS[k]
		b.cyl("steel", 0.17, 0.27, KitMesh.xf(at), 0.012, 20)
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.165, 0.26, 0), Vector3(0.182, 0.27, 0.5), Vector3(0.182, 0.29, 0.5), Vector3(0.15, 0.29, 0)]), 20), KitMesh.xf(at))
		b.cyl(col, 0.155, 0.012, KitMesh.xf(at + Vector3(0, 0.272, 0)), 0.002, 20)
		b.cyl(col, 0.173, 0.13, KitMesh.xf(at + Vector3(0, 0.06, 0)), 0.004, 20)
		for j: int in 3:
			var a: float = 0.7 + j * 0.8 + k
			var from := at + Vector3(cos(a) * 0.178, 0.285, sin(a) * 0.178)
			b.rod(col, from, from - Vector3(0, 0.08 + 0.05 * ((j + k) % 3), 0), 0.013, 6)
		b.rod(WOOD, at + Vector3(0.03, 0.2, 0.02), at + Vector3(0.15, 0.52, -0.05), 0.016, 6)
		b.add(col, KitMesh.pebble(k % 4), Transform3D(Basis.from_scale(Vector3(0.09, 0.012, 0.07)), Vector3(at.x + 0.24, 0.395, 0.12)))
	return done(root, b)
