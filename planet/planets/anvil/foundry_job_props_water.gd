extends RefCounted
## Looks for the jobs of three of Anvil's early bases: bare slag that gets its grass at Slagback Quarry,
## the valves along the pipes at Stillwater Towers, the mooring posts at Barge Cut.
## foundry_job_props.gd owns the root, the mesh and the glow, and calls in here for these kinds.
## y = 0 is the ground, +Z looks at the pad. What lies flat goes on down below the ground, so that
## it does not hang over a slope.

const IRON := "paint:#4a4744"
const IRON_DARK := "paint:#33312f"
const YELLOW := "paint:#e0a52e"
const TIMBER := "paint:#7d5b3f"
const SOIL := "paint:#3d2b20"
const CREAM := "paint:#efe6cf"
const TEAL := "paint:#2f8f86"
const PIPE_OLD := "paint:#5d6a64"
const WATER := "paint:#2f8fb8"
const ROPE := "paint:#d9b36a"
const ROPE_OLD := "paint:#6e6656"
const SLAG: Array[String] = ["paint:#3b3634", "paint:#4a403b", "paint:#2f2b2a"]
const GRASS: Array[String] = ["paint:#5f9a3c", "paint:#6da643", "paint:#548f3a"]
const PETAL: Array[String] = ["paint:#f2c14e", "paint:#efe6cf", "paint:#d96a8a"]


## Adds the spot's look to b. Kinds that are not of this file add nothing.
static func spot(b: KitMesh.Builder, kind: String, index: int, done: bool) -> void:
	match kind:
		"turf":
			_turf(b, index, done)
		"valves":
			_valve(b, done)
		"moorings":
			_mooring(b, index, done)


# --- Slagback Quarry: grass over the slag ------------------------------------------------------

## A strip of bare slag between four pegs and a string; covered, three lengths of grass side by side.
static func _turf(b: KitMesh.Builder, index: int, laid: bool) -> void:
	for x: float in [-1.6, 1.6]:
		for z: float in [-1.25, 1.25]:
			b.rod(TIMBER, Vector3(x, -0.3, z), Vector3(x, 0.55, z), 0.04, 6)
	if not laid:
		for z: float in [-1.25, 1.25]:
			b.rod(YELLOW, Vector3(-1.6, 0.46, z), Vector3(1.6, 0.46, z), 0.014, 5)
		for x: float in [-1.6, 1.6]:
			b.rod(YELLOW, Vector3(x, 0.46, -1.25), Vector3(x, 0.46, 1.25), 0.014, 5)
		for k: int in 20:
			var at := Vector3(-1.2 + (k % 5) * 0.6, 0.0, -0.9 + (k / 5) * 0.6)
			at += Vector3(sin(k * 2.7 + index), 0, cos(k * 1.9 + index)) * 0.13
			b.add(SLAG[(k + index) % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.7 + index).scaled(Vector3(0.4, 0.14 + 0.05 * (k % 3), 0.34)), at))
		return
	for k: int in 3:
		var x: float = (k - 1) * 0.98
		b.box(SOIL, Vector3(0.96, 0.5, 2.3), KitMesh.xf(Vector3(x, -0.19, 0)), 0.03)
		b.box(GRASS[(k + index) % 3], Vector3(0.95, 0.09, 2.28), KitMesh.xf(Vector3(x, 0.09, 0)), 0.04)
	for k: int in 84:
		var at := Vector3(-1.36 + 2.72 * fposmod(k * 0.6180, 1.0), 0.11, -1.06 + 2.12 * fposmod(k * 0.7549 + index * 0.31, 1.0))
		var lean := Vector3(sin(k * 2.3), 0, cos(k * 1.3)) * 0.07
		b.rod(GRASS[k % 3], at, at + lean + Vector3(0, 0.15 + 0.07 * (k % 3), 0), 0.018, 4)
		if k % 9 == index % 9:
			b.add(PETAL[(k / 9 + index) % 3], KitMesh.pebble(k % 4), Transform3D(Basis().scaled(Vector3(0.08, 0.05, 0.08)), at + lean + Vector3(0, 0.3, 0)))


## A length of grass rolled up along X, the soil inside showing at its ends.
static func _roll(b: KitMesh.Builder, at: Vector3, k: int) -> void:
	for ring: Array in [[GRASS[k % 3], 0.25, 1.0], [SOIL, 0.215, 1.02], [GRASS[(k + 1) % 3], 0.14, 1.04], [SOIL, 0.1, 1.06]]:
		var long: float = ring[2]
		b.cyl(ring[0], ring[1], long, KitMesh.xf(at + Vector3(long * 0.5, 0, 0), Vector3(0, 0, 90)), 0.02, 16)
	for x: float in [-0.28, 0.28]:
		b.cyl(ROPE, 0.258, 0.04, KitMesh.xf(at + Vector3(x, 0, 0), Vector3(0, 0, 90)), 0.005, 16)


## The pallet of grass rolls by the winch house.
static func pallet(b: KitMesh.Builder) -> void:
	for z: float in [-0.6, 0.0, 0.6]:
		b.box(TIMBER, Vector3(2.5, 0.3, 0.16), KitMesh.xf(Vector3(0, -0.03, z)), 0.01)
	for k: int in 8:
		b.box(TIMBER, Vector3(0.24, 0.05, 1.6), KitMesh.xf(Vector3(-1.09 + k * 0.311, 0.145, 0)), 0.01)
	for side: int in 2:
		for k: int in 6:
			var row: int = 0 if k < 3 else (1 if k < 5 else 2)
			var z: float = (k - 1) * 0.51 if row == 0 else ((k - 3.5) * 0.51 if row == 1 else 0.0)
			_roll(b, Vector3(-0.58 + side * 1.16, 0.42 + row * 0.44, z), k + side)


## The rolls over Lumi's head: two below, the third on top.
static func rolls(b: KitMesh.Builder, count: int) -> void:
	for k: int in count:
		var z: float = 0.0 if k == 2 or count == 1 else (k - 0.5) * 0.52
		_roll(b, Vector3(0, 0.25 + (0.44 if k == 2 else 0.0), z), k)


# --- Stillwater Towers: the valves along the pipes ---------------------------------------------

static func _wheel(b: KitMesh.Builder, paint: String, c: Vector3, r: float, turn: float) -> void:
	var rim := PackedVector3Array()
	for k: int in 25:
		var a: float = TAU * k / 24.0
		rim.append(c + Vector3(cos(a), sin(a), 0) * r)
	b.tube(paint, rim, 0.055, 8)
	for k: int in 3:
		var a: float = turn + PI * k / 3.0
		b.rod(paint, c - Vector3(cos(a), sin(a), 0) * r, c + Vector3(cos(a), sin(a), 0) * r, 0.032, 6)
	b.cyl(IRON_DARK, 0.1, 0.12, KitMesh.xf(c + Vector3(0, 0, -0.06), Vector3(90, 0, 0)), 0.02, 12)


## A pipe that comes up out of the ground and goes back in, with a handwheel, a gauge and a stone
## trough under its tap: rusty and dry, then bright and running.
static func _valve(b: KitMesh.Builder, open: bool) -> void:
	var pipe: String = TEAL if open else PIPE_OLD
	var band: String = "steel" if open else "rusty"
	b.tube(pipe, PackedVector3Array([Vector3(-1.9, -0.4, 0), Vector3(-1.9, 1.0, 0), Vector3(1.9, 1.0, 0), Vector3(1.9, -0.4, 0)]), 0.36, 18, 0.5)
	for x: float in [-1.9, 1.9]:
		b.cyl("concrete", 0.6, 0.5, KitMesh.xf(Vector3(x, -0.34, 0)), 0.04, 18)
	for x: float in [-0.95, -0.55, 0.55, 0.95]:
		b.cyl(band, 0.46, 0.1, KitMesh.xf(Vector3(x + 0.05, 1.0, 0), Vector3(0, 0, 90)), 0.02, 20)
	b.box(IRON, Vector3(0.95, 0.86, 0.86), KitMesh.xf(Vector3(0, 1.0, 0)), 0.14)
	b.box("concrete", Vector3(0.7, 1.0, 0.7), KitMesh.xf(Vector3(0, 0.1, 0)), 0.04)
	b.rod("steel", Vector3(0, 1.0, 0.4), Vector3(0, 1.0, 0.72), 0.07, 10)
	_wheel(b, YELLOW if open else "paint:#8a4a35", Vector3(0, 1.0, 0.72), 0.5, 0.2 if open else 0.75)
	# The gauge on top, turned to the pad.
	b.rod("steel", Vector3(0.75, 1.3, 0), Vector3(0.75, 1.75, 0), 0.05, 8)
	var dial := Vector3(0.75, 2.0, 0.0)
	b.cyl(IRON_DARK, 0.34, 0.14, KitMesh.xf(dial + Vector3(0, 0, -0.07), Vector3(90, 0, 0)), 0.02, 22)
	b.cyl(CREAM, 0.29, 0.04, KitMesh.xf(dial + Vector3(0, 0, 0.05), Vector3(90, 0, 0)), 0.005, 22)
	for k: int in 7:
		var a: float = deg_to_rad(210.0 - 40.0 * k)
		b.box("paint:#c23a2a" if k < 3 else "paint:#4f9a48", Vector3(0.07, 0.05, 0.02), Transform3D(Basis(Vector3.BACK, a), dial + Vector3(cos(a), sin(a), 0) * 0.22 + Vector3(0, 0, 0.1)), 0.004)
	var needle: float = deg_to_rad(20.0 if open else 205.0)
	b.rod(IRON_DARK, dial + Vector3(0, 0, 0.12), dial + Vector3(cos(needle) * 0.21, sin(needle) * 0.21, 0.12), 0.02, 5)
	# The tap and its trough.
	b.tube(pipe, PackedVector3Array([Vector3(-1.35, 1.0, 0.2), Vector3(-1.35, 1.0, 0.85), Vector3(-1.35, 0.72, 0.85)]), 0.11, 10, 0.16)
	var c := Vector3(-1.35, 0.0, 0.95)
	b.box("concrete", Vector3(1.3, 0.5, 0.9), KitMesh.xf(c + Vector3(0, -0.12, 0)), 0.03)
	for z: float in [-0.4, 0.4]:
		b.box("concrete", Vector3(1.3, 0.34, 0.12), KitMesh.xf(c + Vector3(0, 0.28, z)), 0.02)
	for x: float in [-0.6, 0.6]:
		b.box("concrete", Vector3(0.12, 0.34, 0.9), KitMesh.xf(c + Vector3(x, 0.28, 0)), 0.02)
	if open:
		b.box(WATER, Vector3(1.1, 0.26, 0.7), KitMesh.xf(c + Vector3(0, 0.26, 0)), 0.01)
		b.rod("paint:#8fd0e6", Vector3(-1.35, 0.72, 0.85), Vector3(-1.35, 0.36, 0.85), 0.055, 8)
		b.cyl("paint:#bfe6f0", 0.17, 0.02, KitMesh.xf(Vector3(-1.35, 0.385, 0.85)), 0.004, 14)
	else:
		for k: int in 5:
			b.add(SOIL, KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.6).scaled(Vector3(0.2, 0.05, 0.16)), c + Vector3(-0.4 + k * 0.2, 0.15, 0.14 * sin(k * 2.2))))


# --- Barge Cut: the mooring posts --------------------------------------------------------------

## Two iron posts on one foot. Before: rust, and a rotten end of rope. After: painted, with a new rope
## round both in a figure of eight and the rest of it coiled beside them.
static func _mooring(b: KitMesh.Builder, index: int, tied: bool) -> void:
	b.box("concrete", Vector3(2.4, 0.6, 1.1), KitMesh.xf(Vector3(0, -0.14, 0)), 0.05)
	b.box(IRON_DARK if tied else "rusty", Vector3(2.0, 0.1, 0.8), KitMesh.xf(Vector3(0, 0.2, 0)), 0.02)
	var post := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.3, 0, 1), Vector3(0.24, 0.14, 1), Vector3(0.24, 0.82, 1), Vector3(0.36, 0.92, 1), Vector3(0.36, 1.04, 1), Vector3(0.24, 1.14, 1), Vector3(0, 1.16, 0)])
	for x: float in [-0.62, 0.62]:
		b.add("paint:#2f466b" if tied else "rusty", KitMesh.lathe(post, 20), KitMesh.xf(Vector3(x, 0.24, 0)))
		if tied:
			b.cyl(CREAM, 0.375, 0.1, KitMesh.xf(Vector3(x, 1.17, 0)), 0.02, 20)
	if not tied:
		b.tube(ROPE_OLD, PackedVector3Array([Vector3(-0.62, 0.62, 0.27), Vector3(-0.3, 0.5, 0.36), Vector3(-0.12, 0.3, 0.5), Vector3(0.1, 0.22, 0.62), Vector3(0.3, 0.05, 0.85), Vector3(0.7, 0.05, 1.05)]), 0.055, 7)
		for k: int in 4:
			b.rod(ROPE_OLD, Vector3(0.7, 0.05, 1.05), Vector3(0.95, 0.04 + 0.05 * (k % 2), 0.95 + k * 0.1), 0.018, 5)
		return
	for turn: int in 4:
		var eight := PackedVector3Array()
		for k: int in 33:
			var a: float = TAU * k / 32.0
			var x: float = cos(a)
			eight.append(Vector3(x * 0.95, 0.5 + turn * 0.125 + 0.03 * sin(a), sin(2.0 * a) * 0.36))
		b.tube(ROPE, eight, 0.065, 7)
	var coil := PackedVector3Array()
	for k: int in 97:
		var a: float = TAU * k / 24.0 + index
		coil.append(Vector3(1.75 + cos(a) * (0.46 - 0.012 * (k / 24)), 0.07 + 0.105 * k / 24.0, 0.5 + sin(a) * (0.46 - 0.012 * (k / 24))))
	b.tube(ROPE, coil, 0.06, 7)
	b.tube(ROPE, PackedVector3Array([Vector3(0.95, 0.52, 0.05), Vector3(1.15, 0.3, 0.2), Vector3(1.3, 0.1, 0.35)]), 0.06, 7)
