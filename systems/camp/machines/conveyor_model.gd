class_name ConveyorModel
extends RefCounted
## The Belt Drive's models (automation/conveyor.gd), made with tools/yard_build
## (machines/conveyor.py and conveyor_belt.py, docs/ART_PIPELINE.md).
##   pad()        the feed pad, gantry and drive, with the picture sign on the gantry
##   turntable()  the roller disc on the node the game turns
##   run()        one belt run of any length: frame slices, end drums, a knuckle where runs meet
##   legs()       a run's legs down to the ground
## A run is joined from the belt file's pieces into one mesh (near, Low and Far) and handed to
## YardModels under its own part name, so it ranges, drops to Low and lights like any other machine.

const PAD: String = "res://assets/yard/conveyor.glb"
const BELT: String = "res://assets/yard/conveyor_belt.glb"
const PATHS: Array[String] = [PAD, BELT]
const NEAR_M: float = 34.0
## The frame slice's length in the file (conveyor_belt.py MODULE). A run takes a whole number of
## slices, each stretched along the belt by 0.67 to 1.5 (the slice has nothing that would show it).
const MODULE: float = 0.5
const LEG_DROP: float = 0.22  # from the belt's surface down to the legs' tops
const SIGN_Y: float = 2.45


## The pad under `parent` at `at` (the hopper spot on the ground), lit: it only stands once built.
static func pad(parent: Node3D, at: Vector3, half: float) -> MeshInstance3D:
	var node := YardModels.machine(parent, PAD, "Pad", NEAR_M)
	node.position = at
	var d: Dictionary = MachineArt.sign_def("belt")
	if bool(d["show"]):  # [v6yard] the picture sign on the gantry: data/machine_art.json
		var k := YardArt.Kit.new()
		MachineArt.put_sign(k, "belt", Vector3(0, SIGN_Y + float(d["size"]) * 0.5, half + 0.1), Vector3.ZERO, true)
		var mark: MeshInstance3D = k.mi(0.15, "Sign")
		mark.visibility_range_end = NEAR_M
		node.add_child(mark)
	YardArt.set_powered(node, true)
	return node


## The roller disc under the node the game turns (its origin 0.1 m above the ground).
static func turntable(pivot: Node3D) -> MeshInstance3D:
	return YardModels.machine(pivot, PAD, "Disc", NEAR_M)


## The frame of one run under `seg` (+X along the belt, the belt's surface at y = 0, origin at the
## middle). `first`: the run starts at the pad (a tail drum); `last`: it ends at its goal (a head
## drum). A run that follows another gets the knuckle that covers the bend.
static func run(seg: Node3D, length: float, first: bool, last: bool) -> MeshInstance3D:
	var key: String = "Run %.3f %d%d" % [length, int(first), int(last)]
	if YardModels.mesh(BELT, key) == null:
		_keep(key, run_rows(length, first, last))
	var node := YardModels.machine(seg, BELT, key, NEAR_M)
	node.name = "Frame"
	return node


## What a run is made of: [piece of the belt file, where], see run().
static func run_rows(length: float, first: bool, last: bool) -> Array:
	var rows: Array = []
	var n: int = slices(length)
	var stretch := Basis.from_scale(Vector3(length / (n * MODULE), 1.0, 1.0))
	for i: int in n:
		var x: float = -length * 0.5 + (i + 0.5) * length / n
		rows.append(["BeltRail", Transform3D(stretch, Vector3(x, 0, 0))])
		rows.append(["BeltBay", Transform3D(Basis.IDENTITY, Vector3(x, 0, 0))])
	if first:
		rows.append(["BeltEnd", Transform3D(Basis(Vector3.UP, PI), Vector3(-length * 0.5, 0, 0))])
	else:
		rows.append(["BeltKnuckle", Transform3D(Basis.IDENTITY, Vector3(-length * 0.5, 0, 0))])
	if last:
		rows.append(["BeltEnd", Transform3D(Basis.IDENTITY, Vector3(length * 0.5, 0, 0))])
	return rows


static func slices(length: float) -> int:
	return maxi(1, roundi(length / MODULE))


## The legs of the run from `a` to `b` (belt surface points in `parent`'s space, the ground at
## y = 0): a pair every 1.3 m or so where the frame is high enough to need one, with a cross tie
## under the frame and a second one half way down the tall ones. Null when the run needs none.
static func legs(parent: Node3D, a: Vector3, b: Vector3) -> MeshInstance3D:
	var rows: Array = leg_rows(a, b)
	if rows.is_empty():
		return null
	var key: String = "Legs %.3v %.3v" % [a, b]
	if YardModels.mesh(BELT, key) == null:
		_keep(key, rows)
	var node := YardModels.machine(parent, BELT, key, NEAR_M)
	node.name = "Legs"
	return node


static func leg_rows(a: Vector3, b: Vector3) -> Array:
	var rows: Array = []
	var d: Vector3 = b - a
	var length: float = d.length()
	var x: Vector3 = d / length
	var z: Vector3 = x.cross(Vector3.UP).normalized()
	var y: Vector3 = z.cross(x)
	var turn := Basis(Vector3.UP, atan2(z.x, z.z))
	var n_legs: int = maxi(1, int(length / 1.3) + 1)
	for k: int in n_legs:
		var p: Vector3 = a.lerp(b, (k + 0.5) / n_legs) - y * LEG_DROP
		if p.y < 0.12:
			continue
		rows.append(["BeltFoot", Transform3D(turn, Vector3(p.x, 0, p.z))])
		rows.append(["BeltPost", Transform3D(turn * Basis.from_scale(Vector3(1.0, p.y, 1.0)), Vector3(p.x, 0, p.z))])
		rows.append(["BeltTie", Transform3D(turn, p - Vector3(0, 0.035, 0))])
		if p.y > 0.45:
			rows.append(["BeltTie", Transform3D(turn, Vector3(p.x, p.y * 0.45, p.z))])
	return rows


## Joins `rows` at each detail level and files the three meshes with the belt file's parts as
## `key`, `key`Low and `key`Far.
static func _keep(key: String, rows: Array) -> void:
	var parts: Dictionary = YardModels._parts(BELT)
	for end: String in ["", "Low", "Far"]:
		var of: Array = []
		for r: Array in rows:
			of.append([str(r[0]) + end, r[1]])
		parts[key + end] = YardModels._join("belt %s%s" % [key, end], BELT, of)
