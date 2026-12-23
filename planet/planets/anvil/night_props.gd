extends RefCounted
## Every model of the night shift chapter (night_shift.gd): the old substation and its board, drums,
## pylons and the cable. What takes current is in night_lamp_props.gd and handed on at the end.
##
## y = 0 is the ground, -Z the front, of the named parts too (a fuse box's -Z points out of its wall);
## "Seat" and "Foot" look at the thing. No colliders. Drawn as you look at them, +Z towards you:
## Lamps.node() and Lamps.part() turn that round.

const Yard := preload("res://planet/planets/anvil/rail_yard_props.gd")
const Lamps := preload("res://planet/planets/anvil/night_lamp_props.gd")

const PICTURES: Array[String] = ["lamp", "pump", "house", "cup", "note"]
const CABLE_R: float = 0.03
const HOOK_Y: Array[float] = [6.75, 7.9, 9.0]    # where the cable lies, pylon kinds 0 to 2
const FLOOR_Y: float = 0.14                      # the substation's floor
const BOARD_Z: float = 1.5                       # the board's place in the hut, from its middle
const SWITCH_OPEN: float = 1.12                  # a knife switch leans this far out (rad)
const DIAL_FROM: float = 128.0                   # the needle at 0, degrees left of straight up
const DIAL_R: float = 0.4
const MAIN_OFF: float = 2.25                     # the main lever's lean from straight up, off and on
const MAIN_ON: float = 0.62
const CORE_R: float = 0.27                       # an empty drum
const DRUM_W: float = 0.6

const _HW: float = 3.0
const _HD: float = 2.5
const _EAVES: float = 3.08
const _RISE: float = 1.38


# --- What the chapter turns ------------------------------------------------------------------

## A knife switch: k 0 open, leaning out, 1 home between its jaws.
static func set_switch(board_: Node3D, i: int, k: float) -> void:
	(board_.get_node("Switch%d/Blade" % i) as Node3D).rotation.x = -SWITCH_OPEN * (1.0 - clampf(k, 0.0, 1.0))


## v: the load, limit: where the red begins, both as parts of the whole dial (0 to 1). A little more than
## 1 leans on the stop.
static func set_needle(board_: Node3D, v: float, limit: float) -> void:
	(board_.get_node("Needle") as Node3D).rotation.z = _dial(clampf(v, 0.0, 1.04))
	var band: MeshInstance3D = board_.get_node("Band") as MeshInstance3D
	limit = clampf(limit, 0.0, 0.98)
	if absf(float(band.get_meta("limit", -1.0)) - limit) < 0.001:
		return
	band.set_meta("limit", limit)
	var b: KitMesh.Builder = Yard.builder(9)
	var last := Vector3.ZERO
	for k: int in 19:
		var a: float = _dial(lerpf(limit, 1.0, k / 18.0))
		var d := Vector3(sin(a), cos(a), 0)
		if k > 0:
			Yard.shape(b, "paint:red", Transform3D.IDENTITY, PackedVector2Array([_flat(last * 0.27), _flat(d * 0.27), _flat(d * 0.33), _flat(last * 0.33)]), 0.0)
		last = d
	band.mesh = Lamps.turned(b).commit()
	band.set_surface_override_material(0, Lamps.mat("paint", "enamel"))


## The board's main breaker: k 1 closed (handle up), 0 fallen open.
static func set_breaker(board_: Node3D, k: float) -> void:
	(board_.get_node("Breaker") as Node3D).rotation.z = 1.75 * (1.0 - clampf(k, 0.0, 1.0))


static func set_lamp(lamp: Node3D, k: float) -> void:
	Lamps.light_up(lamp, k)


## One of the substation's fuse boxes: door 0 shut to 1 open, the fuse in its jaws or not.
static func set_fuse(box_: Node3D, door: float, fuse: bool) -> void:
	(box_.get_node("Door") as Node3D).rotation.y = -2.0 * clampf(door, 0.0, 1.0)
	(box_.get_node("Fuse") as Node3D).visible = fuse


## The big lever on the front: k 0 down and off, 1 up and on.
static func set_main(hut: Node3D, k: float) -> void:
	(hut.get_node("MainLever") as Node3D).rotation.x = -lerpf(MAIN_OFF, MAIN_ON, clampf(k, 0.0, 1.0))


## left: how much of the drum's cable is still on it, 1 to 0. The roll thins, turns by what was drawn off,
## and "End" is where the cable leaves it.
static func set_drum(drum_: Node3D, left: float) -> void:
	left = clampf(left, 0.0, 1.0)
	var full: float = drum_.get_meta("r")
	var metres: float = drum_.get_meta("metres")
	var c: float = (full * full - CORE_R * CORE_R) / metres   # r squared falls by this per metre
	var r: float = sqrt(CORE_R * CORE_R + c * metres * left)
	var roll: Node3D = drum_.get_node("Roll")
	roll.rotation.x = -fposmod(2.0 * (full - r) / c, TAU)
	var wound: Node3D = roll.get_node("Wound")
	wound.visible = left > 0.004
	wound.scale = Vector3(1.0, r / full, r / full)
	var end: Node3D = drum_.get_node("End")
	end.position = roll.position + Vector3(0, cos(0.5), -sin(0.5)) * r


static func _dial(v: float) -> float:
	return deg_to_rad(lerpf(-DIAL_FROM, DIAL_FROM, v))


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y)


# --- The substation --------------------------------------------------------------------------

## The hut: brick, slate roof, open in front where the board stands. "BoardAt" is the board's place (add
## board() to it), "Line" the insulator over the front where a cable ends.
static func substation() -> Node3D:
	var root := Node3D.new()
	root.name = "Substation"
	var b: KitMesh.Builder = Yard.builder(400)
	_walls(b)
	_front(b)
	_roof(b)
	Lamps.node(b, root, "House")
	Lamps.part(root, "Seat", Vector3(0, 0.3, 2.9)).rotation.y = PI
	Lamps.part(root, "Look", Vector3(0, 1.9, BOARD_Z))
	Lamps.part(root, "BoardAt", Vector3(0, FLOOR_Y, BOARD_Z))
	Lamps.part(root, "Line", Vector3(-1.5, 3.72, _HD + 0.42))
	_fuse_box(root, 0, Vector3(2.47, 1.42, _HD), 0.0)
	_fuse_box(root, 1, Vector3(_HW, 1.42, 0.7), 90.0)
	_fuse_box(root, 2, Vector3(-_HW, 1.42, 0.7), -90.0)
	_main_lever(root)
	var lamp: Node3D = Lamps.part(root, "Lamp", Vector3(0, 3.56, _HD + 0.62))
	var l: KitMesh.Builder = Yard.builder(401)
	Lamps.shade(l, Transform3D.IDENTITY, 0.3)
	Lamps.node(l, lamp, "Shade")
	Lamps.light(lamp, Vector3(0, -0.45, 0.35), 9.0, 2.2)
	Lamps.light(lamp, Vector3(0, -0.75, -0.75), 4.0, 0.9)
	set_main(root, 0.0)
	return root


static func _walls(b: KitMesh.Builder) -> void:
	# Footing, plinth of hard dark brick, then the walls
	Yard.box(b, "concrete", Vector3(6.3, 0.4, 5.3), Yard.x(Vector3(0, -0.12, 0)), 0.03)
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "brick", Vector3(0.3, _EAVES + 0.2, 5.0), Yard.x(Vector3(s * (_HW - 0.15), _EAVES * 0.5 - 0.1, 0)), 0.015)
		Yard.box(b, "cobble", Vector3(0.36, 0.42, 5.12), Yard.x(Vector3(s * (_HW - 0.13), 0.24, 0)), 0.02)
		# Piers at the corners, a course of bricks on edge under the eaves
		for z: float in [-_HD + 0.2, _HD - 0.2]:
			Yard.box(b, "brick", Vector3(0.44, _EAVES, 0.44), Yard.x(Vector3(s * (_HW - 0.16), _EAVES * 0.5, z)), 0.015)
		for k: int in 19:
			Yard.box(b, "brick", Vector3(0.12, 0.13, 0.12), Yard.x(Vector3(s * (_HW + 0.03), _EAVES - 0.14, -2.07 + k * 0.23)), 0.0)
	Yard.box(b, "brick", Vector3(5.5, _EAVES + 0.2, 0.3), Yard.x(Vector3(0, _EAVES * 0.5 - 0.1, -_HD + 0.15)), 0.015)
	Yard.box(b, "cobble", Vector3(5.6, 0.42, 0.36), Yard.x(Vector3(0, 0.24, -_HD + 0.13)), 0.02)
	var gable := PackedVector2Array([Vector2(-_HW, 0), Vector2(_HW, 0), Vector2(0, _RISE)])
	for z: float in [_HD - 0.16, -_HD + 0.16]:
		b.add("brick", AnvilHubs.prism(gable, 0.3), Yard.x(Vector3(0, _EAVES, z)))
	# The alcove: limewashed once, a dark back, a floor
	Yard.box(b, "lime", Vector3(3.9, 3.1, 0.08), Yard.x(Vector3(0, 1.6, BOARD_Z - 0.55)), 0.0)
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "lime", Vector3(0.1, 3.1, 1.4), Yard.x(Vector3(s * 1.99, 1.6, BOARD_Z + 0.14)), 0.0)
	Yard.box(b, "lime", Vector3(3.9, 0.08, 1.5), Yard.x(Vector3(0, 3.07, BOARD_Z + 0.1)), 0.0)
	Yard.box(b, "concrete", Vector3(4.0, 0.2, 2.2), Yard.x(Vector3(0, FLOOR_Y - 0.1, BOARD_Z + 0.2)), 0.02)


static func _front(b: KitMesh.Builder) -> void:
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "brick", Vector3(0.98, _EAVES, 0.34), Yard.x(Vector3(s * 2.46, _EAVES * 0.5, _HD - 0.15)), 0.015)
		Yard.box(b, "cobble", Vector3(1.06, 0.42, 0.4), Yard.x(Vector3(s * 2.46, 0.24, _HD - 0.14)), 0.02)
		Yard.box(b, "concrete", Vector3(0.16, 0.5, 0.42), Yard.x(Vector3(s * 1.98, 0.4, _HD - 0.12)), 0.03)
	# A rolled steel beam over the opening, painted once
	for y: float in [3.03, 3.23]:
		Yard.box(b, "paint:oxide", Vector3(4.5, 0.025, 0.2), Yard.x(Vector3(0, y, _HD + 0.02)), 0.008)
	Yard.box(b, "paint:oxide", Vector3(4.5, 0.2, 0.03), Yard.x(Vector3(0, 3.13, _HD + 0.02)), 0.006)
	Yard.rivets(b, "paint:oxide", Vector3(-2.1, 3.13, _HD + 0.036), Vector3(2.1, 3.13, _HD + 0.036), Vector3.BACK, 0.3)
	# The driver's boards, dry feet for whoever works the switches
	for k: int in 5:
		Yard.plank(b, Vector3(2.6, 0.05, 0.19), Yard.x(Vector3(0, 0.275, 2.52 + k * 0.2)))
	for px: float in [-1.1, 0.0, 1.1]:
		Yard.plank(b, Vector3(0.12, 0.22, 1.0), Yard.x(Vector3(px, 0.14, 2.92)), "sleeper", 0.0)
	# Swan neck of the lamp over the opening
	b.tube("paint:black", PackedVector3Array([Vector3(0, 3.45, _HD), Vector3(0, 3.6, _HD + 0.15), Vector3(0, 3.95, _HD + 0.3), Vector3(0, 3.98, _HD + 0.56), Vector3(0, 3.78, _HD + 0.62)]), 0.02, 7, 0.12)
	b.add("paint:black", KitMesh.bevel_cylinder(0.07, 0.03, 0.006, 10), Yard.x(Vector3(0, 3.45, _HD), Vector3(90, 0, 0)))
	# Enamel plate with a bolt of lightning
	var t: Transform3D = Yard.x(Vector3(1.15, 3.55, _HD + 0.02), Vector3(0, 0, -2.0))
	Yard.box(b, "paint:ochre", Vector3(0.42, 0.42, 0.015), t, 0.004)
	Yard.shape(b, "paint:ink", t * Yard.x(Vector3(0, 0, 0.008)), PackedVector2Array([Vector2(0.03, 0.17), Vector2(-0.08, -0.02), Vector2(-0.005, -0.015), Vector2(-0.035, -0.17), Vector2(0.08, 0.035), Vector2(0.005, 0.03)]))
	# The line's end: a bracket with its insulators
	Yard.box(b, "paint:black", Vector3(0.07, 0.07, 0.6), Yard.x(Vector3(-1.5, 3.42, _HD + 0.2)), 0.01)
	pin_insulator(b, Yard.x(Vector3(-1.5, 3.45, _HD + 0.42)), 0.1, 0.24)
	b.tube("rubber", PackedVector3Array([Vector3(-1.5, 3.7, _HD + 0.42), Vector3(-1.62, 3.66, _HD + 0.3), Vector3(-1.75, 3.45, _HD + 0.08), Vector3(-2.2, 3.3, _HD + 0.06), Vector3(-2.46, 3.1, _HD + 0.06), Vector3(-2.46, 2.1, _HD + 0.06)]), 0.026, 7, 0.12)


static func _roof(b: KitMesh.Builder) -> void:
	var half: float = _HW + 0.28
	var slope: float = atan2(_RISE, _HW)
	var run: float = half / cos(slope)
	var long: float = _HD + 0.22
	for s: float in [-1.0, 1.0]:
		var t := Transform3D(Basis(Vector3.BACK, -s * slope), Vector3(0, _EAVES + _RISE + 0.03, 0))
		Yard.box(b, "sleeper", Vector3(run, 0.05, long * 2.0 - 0.06), t * Yard.x(Vector3(s * run * 0.5, 0.0, 0)), 0.0)
		var rows: int = 11
		for r: int in rows:
			var out: float = run - 0.13 - r * (run - 0.16) / (rows - 1)
			var n: int = 14
			for k: int in n:
				var z: float = -long + (k + (0.5 if r % 2 == 0 else 0.98)) * (long * 2.0) / (n + 0.48)
				var slipped: bool = (r * 7 + k * 3 + int(s)) % 41 == 5
				Yard.box(b, "slate", Vector3(0.42, 0.022, 0.352), t * Yard.x(Vector3(s * (out - 0.05 + (0.1 if slipped else 0.0)), 0.052 + 0.004 * (k % 2), z), Vector3(0, 5.0 if slipped else b.rng.randf_range(-0.7, 0.7), -s * 4.0)), 0.0)
		# Barge boards, a gutter on hooks
		for z: float in [-long, long]:
			Yard.plank(b, Vector3(run + 0.04, 0.2, 0.045), t * Yard.x(Vector3(s * run * 0.5, -0.04, z)), "sleeper")
	b.add("rusty", AnvilHubs.ring(0.09, 0.115, -long - 0.02, long + 0.02, 7, 180.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, _EAVES + _RISE + 0.06, 0)))


static func _fuse_box(root: Node3D, i: int, at: Vector3, turn_deg: float) -> void:
	var box_: Node3D = Lamps.part(root, "FuseBox%d" % i, at)
	box_.rotation_degrees.y = turn_deg
	var b: KitMesh.Builder = Yard.builder(402 + i)
	Yard.box(b, "paint:green_old", Vector3(0.62, 0.8, 0.03), Yard.x(Vector3(0, 0, 0.02)), 0.008)
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "paint:green_old", Vector3(0.03, 0.8, 0.2), Yard.x(Vector3(s * 0.295, 0, 0.12)), 0.008)
		Yard.box(b, "paint:green_old", Vector3(0.62, 0.03, 0.2), Yard.x(Vector3(0, s * 0.385, 0.12)), 0.008)
		Yard.box(b, "porcelain", Vector3(0.2, 0.13, 0.08), Yard.x(Vector3(0, s * 0.18, 0.07)), 0.014)
		for q: float in [-1.0, 1.0]:
			Yard.box(b, "copper", Vector3(0.012, 0.09, 0.09), Yard.x(Vector3(q * 0.047, s * 0.18, 0.14)), 0.0)
	b.tube("rubber", PackedVector3Array([Vector3(0.18, -0.36, 0.09), Vector3(0.18, -0.9, 0.06), Vector3(0.18, -1.5, 0.05)]), 0.024, 7)
	Lamps.node(b, box_, "Case", "yard", 120.0)
	var f: KitMesh.Builder = Yard.builder(405)
	f.add("porcelain", KitMesh.bevel_cylinder(0.055, 0.26, 0.012, 14), Yard.x(Vector3(0, -0.13, 0)))
	for s: float in [-1.0, 1.0]:
		f.add("copper", KitMesh.bevel_cylinder(0.043, 0.12, 0.008, 12), Yard.x(Vector3(0, s * 0.18 - 0.06, 0)))
	f.tube("leather", PackedVector3Array([Vector3(0, 0.09, 0.05), Vector3(0, 0.09, 0.12), Vector3(0, -0.09, 0.12), Vector3(0, -0.09, 0.05)]), 0.014, 6, 0.04)
	Lamps.node(f, Lamps.part(box_, "Fuse", Vector3(0, 0, 0.15)), "Cartridge", "yard", Lamps.NEAR_M)
	var d: KitMesh.Builder = Yard.builder(406 + i)
	Yard.box(d, "paint:green_old", Vector3(0.62, 0.8, 0.022), Yard.x(Vector3(0.31, 0, 0)), 0.008)
	Yard.shape(d, "paint:cream", Yard.x(Vector3(0.31, 0.06, 0.012)), PackedVector2Array([Vector2(0.03, 0.17), Vector2(-0.08, -0.02), Vector2(-0.005, -0.015), Vector2(-0.035, -0.17), Vector2(0.08, 0.035), Vector2(0.005, 0.03)]))
	Yard.box(d, "steel", Vector3(0.03, 0.12, 0.03), Yard.x(Vector3(0.57, 0, 0.022)), 0.008)
	Lamps.node(d, Lamps.part(box_, "Door", Vector3(-0.31, 0, 0.235)), "Leaf", "yard", 120.0)
	set_fuse(box_, 0.0, false)


static func _main_lever(root: Node3D) -> void:
	var at := Vector3(-2.46, 1.5, _HD + 0.2)
	var b: KitMesh.Builder = Yard.builder(407)
	Yard.box(b, "slab", Vector3(0.7, 1.2, 0.05), Yard.x(at - Vector3(0, 0, 0.17)), 0.01)
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "paint:iron", Vector3(0.05, 0.3, 0.22), Yard.x(at + Vector3(s * 0.12, 0, -0.05)), 0.015)
	Yard.bar(b, "steel", at - Vector3(0.17, 0, 0), at + Vector3(0.17, 0, 0), 0.03, 10)
	Lamps.node(b, root, "MainCase")
	var a: KitMesh.Builder = Yard.builder(408)
	Yard.box(a, "steel", Vector3(0.05, 0.78, 0.07), Yard.x(Vector3(0, 0.36, 0)), 0.012)
	a.add("paint:red", KitMesh.bevel_cylinder(0.045, 0.26, 0.02, 12), Yard.x(Vector3(0, 0.72, 0)))
	Lamps.node(a, Lamps.part(root, "MainLever", at), "Arm")


# --- The board -------------------------------------------------------------------------------

## The switchboard, 3.5 m wide and 2.72 m tall, stands on its own iron feet. n switches (3 to 5), left to
## right as one stands before it. pictures: what hangs over each (PICTURES), else in their order.
static func board(n: int, pictures: Array[String] = []) -> Node3D:
	var root := Node3D.new()
	root.name = "Board"
	var b: KitMesh.Builder = Yard.builder(460 + n)
	for k: int in 3:
		Yard.box(b, "slab", Vector3(1.13, 1.94, 0.045), Yard.x(Vector3((k - 1) * 1.14, 1.73, -0.0225)), 0.008)
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "paint:black", Vector3(0.06, 2.72, 0.08), Yard.x(Vector3(s * 1.74, 1.36, -0.03)), 0.012)
	for y: float in [0.74, 2.73]:
		Yard.box(b, "paint:black", Vector3(3.54, 0.06, 0.08), Yard.x(Vector3(0, y, -0.03)), 0.012)
	_meter(b, Vector3(0, 2.28, 0))
	Lamps.node(b, root, "Panel", "yard", 160.0)
	var step: float = 0.66 if n > 4 else (0.8 if n == 4 else 0.98)
	for i: int in n:
		var px: float = (i - (n - 1) * 0.5) * step
		_switch(root, i, px)
		var kind: String = pictures[i] if i < pictures.size() else PICTURES[i % PICTURES.size()]
		var sb: KitMesh.Builder = Yard.builder(470 + i)
		picture(sb, kind, Yard.x(Vector3.ZERO, Vector3(0, 0, [-0.8, 0.5, 0.0, 1.2, -0.6][i % 5])))
		Lamps.node(sb, Lamps.part(root, "Sign%d" % i, Vector3(px, 1.585, 0.012)), "Plate", "enamel", 160.0)
		var lb: KitMesh.Builder = Yard.builder(480)
		var out: Transform3D = Yard.x(Vector3.ZERO, Vector3(90, 0, 0))
		lb.add("brassrim", KitMesh.lathe(PackedVector3Array([Vector3(0.062, 0, 1), Vector3(0.062, 0.02, 1), Vector3(0.045, 0.035, 1), Vector3(0.04, 0.03, 0)]), 14), out)
		lb.add("bulb", KitMesh.lathe(PackedVector3Array([Vector3(0.043, 0.02, 0), Vector3(0.036, 0.055, 0), Vector3(0.018, 0.07, 0), Vector3(0, 0.074, 0)]), 12), out)
		Lamps.node(lb, Lamps.part(root, "Lamp%d" % i, Vector3(px, 1.84, 0.0)), "Jewel", "yard", 160.0)
	_breaker(root)
	var needle: Node3D = Lamps.part(root, "Needle", Vector3(0, 2.28, 0.062))
	var h: KitMesh.Builder = Yard.builder(490)
	Yard.shape(h, "paint:ink", Transform3D.IDENTITY, PackedVector2Array([Vector2(-0.012, -0.08), Vector2(0.012, -0.08), Vector2(0.011, 0.2), Vector2(0.0, 0.31), Vector2(-0.011, 0.2)]))
	h.add("brassrim", KitMesh.bevel_cylinder(0.03, 0.016, 0.005, 14), Yard.x(Vector3.ZERO, Vector3(90, 0, 0)))
	Lamps.node(h, needle, "Hand", "enamel", 160.0)
	var band := MeshInstance3D.new()
	band.name = "Band"
	band.position = Lamps.TURN * Vector3(0, 2.28, 0.05)
	band.visibility_range_end = 160.0
	root.add_child(band)
	set_needle(root, 0.0, 0.7)
	for i: int in n:
		set_switch(root, i, 0.0)
	set_breaker(root, 1.0)
	return root


static func _meter(b: KitMesh.Builder, at: Vector3) -> void:
	var out := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at)
	b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(DIAL_R + 0.02, 0, 1), Vector3(DIAL_R + 0.02, 0.06, 1), Vector3(DIAL_R - 0.02, 0.07, 0)]), 40), out)
	b.add("brassrim", KitMesh.lathe(PackedVector3Array([Vector3(DIAL_R + 0.03, 0.05, 1), Vector3(DIAL_R + 0.03, 0.085, 1), Vector3(DIAL_R - 0.01, 0.1, 1), Vector3(DIAL_R - 0.045, 0.085, 1), Vector3(DIAL_R - 0.045, 0.04, 0)]), 40), out)
	b.add("dial", KitMesh.lathe(PackedVector3Array([Vector3(DIAL_R - 0.03, 0.044, 0), Vector3(0, 0.044, 0)]), 40), out)
	var f: Transform3D = Yard.x(at + Vector3(0, 0, 0.044))
	for k: int in 21:
		var a: float = _dial(k / 20.0)
		var d := Vector2(sin(a), cos(a))
		var long: bool = k % 5 == 0
		Yard.brush(b, "paint:ink", f, PackedVector2Array([d * (0.27 if long else 0.3), d * 0.34]), 0.014 if long else 0.007)


static func _switch(root: Node3D, i: int, px: float) -> void:
	var at := Vector3(px, 0.98, 0.0)
	var node_: Node3D = Lamps.part(root, "Switch%d" % i, at)
	var b: KitMesh.Builder = Yard.builder(465)
	for s: float in [-1.0, 1.0]:
		for y: float in [0.0, 0.3]:
			Yard.box(b, "copper", Vector3(0.075, 0.08, 0.02), Yard.x(Vector3(s * 0.085, y, 0.01)), 0.004)
			for q: float in [-1.0, 1.0]:
				Yard.box(b, "copper", Vector3(0.007, 0.06, 0.075), Yard.x(Vector3(s * 0.085 + q * 0.014, y, 0.05)), 0.0)
	Lamps.node(b, node_, "Jaws", "yard", 160.0)
	var a: KitMesh.Builder = Yard.builder(466)
	for s: float in [-1.0, 1.0]:
		Yard.box(a, "copper", Vector3(0.016, 0.37, 0.05), Yard.x(Vector3(s * 0.085, 0.16, 0)), 0.0)
	Yard.box(a, "glaze", Vector3(0.25, 0.045, 0.05), Yard.x(Vector3(0, 0.355, 0)), 0.012)
	Yard.bar(a, "glaze", Vector3(0, 0.355, 0.02), Vector3(0, 0.355, 0.17), 0.03, 10)
	Lamps.node(a, Lamps.part(node_, "Blade", Vector3(0, 0, 0.055)), "Knives", "yard", 160.0)


static func _breaker(root: Node3D) -> void:
	var at := Vector3(1.06, 2.3, 0.0)
	var b: KitMesh.Builder = Yard.builder(467)
	Yard.box(b, "paint:iron", Vector3(0.5, 0.56, 0.14), Yard.x(at + Vector3(0, 0, 0.07)), 0.03)
	Lamps.node(b, root, "BreakerCase", "yard", 160.0)
	var h: KitMesh.Builder = Yard.builder(468)
	h.add("steel", KitMesh.bevel_cylinder(0.07, 0.05, 0.01, 14), Yard.x(Vector3.ZERO, Vector3(90, 0, 0)))
	Yard.box(h, "steel", Vector3(0.05, 0.24, 0.03), Yard.x(Vector3(0, 0.12, 0.04)), 0.008)
	Yard.bar(h, "paint:red", Vector3(0, 0.22, 0.04), Vector3(0, 0.22, 0.18), 0.032, 10)
	Lamps.node(h, Lamps.part(root, "Breaker", at + Vector3(0, -0.02, 0.14)), "Handle", "yard", 160.0)


## An enamel plate, 0.36 m, with what the switch feeds drawn on it: lamp, pump, house, cup, note.
static func picture(b: KitMesh.Builder, kind: String, t: Transform3D) -> void:
	var small: Transform3D = t * Transform3D(Basis.from_scale(Vector3(0.72, 0.72, 1.0)), Vector3.ZERO)
	Yard.plate(b, kind, small)
	var f: Transform3D = small * Yard.x(Vector3(0, 0, 0.005))
	var over: Transform3D = f * Yard.x(Vector3(0, 0, 0.003))
	match kind:
		"lamp":
			Yard.shape(b, "paint:ochre", f, PackedVector2Array([Vector2(-0.06, 0.02), Vector2(0.06, 0.02), Vector2(0.15, -0.17), Vector2(-0.15, -0.17)]))
			Yard.shape(b, "paint:navy", over, PackedVector2Array([Vector2(-0.13, 0.0), Vector2(0.13, 0.0), Vector2(0.09, 0.07), Vector2(0.03, 0.11), Vector2(-0.03, 0.11), Vector2(-0.09, 0.07)]))
			Yard.brush(b, "paint:navy", over, PackedVector2Array([Vector2(0, 0.1), Vector2(0, 0.18)]), 0.026)
		"pump":
			Yard.brush(b, "paint:green", f, PackedVector2Array([Vector2(-0.06, -0.17), Vector2(-0.06, 0.1)]), 0.075)
			Yard.brush(b, "paint:green", over, PackedVector2Array([Vector2(-0.05, 0.05), Vector2(0.06, 0.05), Vector2(0.09, -0.01)]), 0.04)
			Yard.brush(b, "paint:green", over, PackedVector2Array([Vector2(-0.06, 0.12), Vector2(-0.13, 0.09), Vector2(-0.16, -0.06)]), 0.024)
			Yard.shape(b, "paint:sky", f, PackedVector2Array([Vector2(0.09, -0.04), Vector2(0.125, -0.12), Vector2(0.09, -0.155), Vector2(0.055, -0.12)]))
		"house":
			Yard.shape(b, "paint:clayred", f, PackedVector2Array([Vector2(-0.12, -0.16), Vector2(0.12, -0.16), Vector2(0.12, 0.03), Vector2(-0.12, 0.03)]))
			Yard.shape(b, "paint:navy", over, PackedVector2Array([Vector2(-0.16, 0.02), Vector2(0.16, 0.02), Vector2(0, 0.17)]))
			Yard.shape(b, "paint:ochre", over, PackedVector2Array([Vector2(0.015, -0.09), Vector2(0.085, -0.09), Vector2(0.085, -0.02), Vector2(0.015, -0.02)]))
			Yard.shape(b, "paint:navy", over, PackedVector2Array([Vector2(-0.085, -0.16), Vector2(-0.03, -0.16), Vector2(-0.03, -0.04), Vector2(-0.085, -0.04)]))
		"cup":
			Yard.shape(b, "paint:sky", f, PackedVector2Array([Vector2(-0.12, 0.02), Vector2(-0.09, -0.13), Vector2(-0.05, -0.155), Vector2(0.05, -0.155), Vector2(0.08, -0.13), Vector2(0.1, 0.02)]))
			Yard.brush(b, "paint:sky", f, PackedVector2Array([Vector2(0.09, -0.01), Vector2(0.155, -0.02), Vector2(0.14, -0.08), Vector2(0.08, -0.1)]), 0.024)
			for q: float in [-0.055, 0.0, 0.055]:
				Yard.brush(b, "paint:iron", f, PackedVector2Array([Vector2(q, 0.05), Vector2(q + 0.018, 0.085), Vector2(q - 0.01, 0.12), Vector2(q + 0.01, 0.16)]), 0.015)
		"note":
			Lamps.note(b, "paint:navy", f, 0.32, true)


# --- Drums -----------------------------------------------------------------------------------

## `metres` of cable on a wooden drum, on its stand. "Roll" turns about X, see set_drum(). Its origin is
## the ground under the axle.
static func drum(metres: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Drum"
	var full: float = sqrt(CORE_R * CORE_R + maxf(metres, 5.0) * 0.0036 * 1.25 / (PI * DRUM_W))
	var flange: float = full + 0.13
	var axle: float = flange + 0.17
	root.set_meta("metres", maxf(metres, 5.0))
	root.set_meta("r", full)
	var b: KitMesh.Builder = Yard.builder(500)
	for s: float in [-1.0, 1.0]:
		var px: float = s * (DRUM_W * 0.5 + 0.21)
		Yard.plank(b, Vector3(0.13, 0.11, flange * 2.0 + 0.3), Yard.x(Vector3(px, 0.045, 0)), "sleeper", 0.014)
		for q: float in [-1.0, 1.0]:
			var a := Vector3(px, 0.08, q * flange * 0.86)
			var c := Vector3(px, axle - 0.03, q * 0.05)
			Yard.plank(b, Vector3(0.09, a.distance_to(c), 0.11), KitMesh.look_y((a + c) * 0.5, c - a), "sleeper", 0.012)
		Yard.box(b, "dark_steel", Vector3(0.11, 0.17, 0.2), Yard.x(Vector3(px, axle, 0)), 0.02)
	for q: float in [-1.0, 1.0]:
		Yard.plank(b, Vector3(DRUM_W + 0.55, 0.09, 0.11), Yard.x(Vector3(0, 0.12, q * (flange + 0.06))), "sleeper", 0.012)
	Lamps.node(b, root, "Stand", "yard", 220.0)
	var roll: Node3D = Lamps.part(root, "Roll", Vector3(0, axle, 0))
	var r: KitMesh.Builder = Yard.builder(501)
	var side := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		_flange(r, side * Yard.x(Vector3(0, 0, s * (DRUM_W * 0.5 + 0.035))), flange, s)
	r.add("wood", KitMesh.lathe(PackedVector3Array([Vector3(CORE_R, -DRUM_W * 0.5, 0), Vector3(CORE_R, DRUM_W * 0.5, 0)]), 16), Yard.x(Vector3.ZERO, Vector3(0, 0, 90)))
	Yard.bar(r, "steel", Vector3(-DRUM_W * 0.5 - 0.34, 0, 0), Vector3(DRUM_W * 0.5 + 0.34, 0, 0), 0.032, 10)
	Lamps.node(r, roll, "Wood", "yard", 220.0)
	var w: KitMesh.Builder = Yard.builder(502)
	w.add("cable", _wound(full))
	Lamps.node(w, roll, "Wound", "yard", 220.0)
	Lamps.part(root, "End")
	set_drum(root, 1.0)
	return root


## A round of planks in the XY plane of t, seven boards sawn to a circle.
static func _flange(b: KitMesh.Builder, t: Transform3D, r: float, s: float) -> void:
	var n: int = 7
	var w: float = r * 2.0 / n
	for k: int in n:
		var x0: float = -r + k * w + 0.004
		var x1: float = -r + (k + 1) * w - 0.004
		var poly := PackedVector2Array()
		for q: int in 5:
			var px: float = lerpf(x0, x1, q / 4.0)
			poly.append(Vector2(px, sqrt(maxf(r * r - px * px, 0.0004))))
		for q: int in 5:
			var p: Vector2 = poly[4 - q]
			poly.append(Vector2(p.x, -p.y))
		var src: Array = AnvilHubs.prism(poly, 0.055).duplicate()
		var uv: PackedVector2Array = (src[3] as PackedVector2Array).duplicate()
		var off := Vector2(b.rng.randf() * 3.0, b.rng.randf() * 9.0)
		for q: int in uv.size():
			uv[q] += off
		src[3] = uv
		b.add("wood", src, t)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.13, 0, 1), Vector3(0.13, 0.014, 1), Vector3(0.05, 0.02, 0)]), 12), t * Yard.x(Vector3(0, 0, s * 0.028), Vector3(90.0 * s, 0, 0)))


## The cable as it lies on the drum: one layer of real turns, each a thread on.
static func _wound(r: float) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var pitch: float = CABLE_R * 2.0
	var cols: int = roundi(DRUM_W / pitch) * 4
	var sides: int = 26
	for k: int in sides + 1:
		var a: float = TAU * k / sides
		var d := Vector3(0, cos(a), sin(a))
		for i: int in cols + 1:
			var px: float = -DRUM_W * 0.5 + DRUM_W * i / cols
			var u: float = fposmod(px / pitch + float(k) / sides, 1.0) * 2.0 - 1.0
			var up: float = sqrt(maxf(0.0, 1.0 - u * u))
			v.append(Vector3(px, 0, 0) + d * (r - CABLE_R + up * CABLE_R))
			n.append((Vector3(u, 0, 0) + d * (up + 0.25)).normalized())
			c.append(Color(0.0, 0.35 + 0.65 * up, 0.5))
			uv.append(Vector2(px, a))
	for k: int in sides:
		for i: int in cols:
			var q: int = k * (cols + 1) + i
			var m: Vector3 = n[q] + n[q + cols + 2]
			KitMesh._emit_tri(idx, q, q + 1, q + cols + 2, v[q], v[q + 1], v[q + cols + 2], m)
			KitMesh._emit_tri(idx, q, q + cols + 2, q + cols + 1, v[q], v[q + cols + 2], v[q + cols + 1], m)
	return [v, n, c, uv, idx]


# --- Pylons ----------------------------------------------------------------------------------

## kind 0: a tarred pole; 1: a small lattice mast; 2: the tall frame of two poles with the joint "Box".
## "Hook" is where the cable lies, over the top of everything, so that it may leave to any side.
static func pylon(kind: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Pylon%d" % kind
	var b: KitMesh.Builder = Yard.builder(510 + kind)
	match kind:
		0:
			_pole(b, Vector3.ZERO, HOOK_Y[0] - 0.33)
		1:
			_mast(b, HOOK_Y[1] - 0.33)
		_:
			for s: float in [-1.0, 1.0]:
				_pole(b, Vector3(s * 0.8, 0, 0), HOOK_Y[2] - 0.45)
			Yard.plank(b, Vector3(2.3, 0.17, 0.15), Yard.x(Vector3(0, HOOK_Y[2] - 0.41, 0)), "sleeper", 0.014)
			var box_: Node3D = Lamps.part(root, "Box", Vector3(0, 1.45, 0.12))
			var j: KitMesh.Builder = Yard.builder(515)
			Yard.box(j, "paint:iron", Vector3(0.6, 0.5, 0.26), Yard.x(Vector3(0, 0, 0.1)), 0.03)
			Lamps.node(j, box_, "Case")
	pin_insulator(b, Yard.x(Vector3(0, HOOK_Y[clampi(kind, 0, 2)] - 0.33, 0)), 0.12, 0.3)
	Lamps.node(b, root, "Post")
	Lamps.part(root, "Hook", Vector3(0, HOOK_Y[clampi(kind, 0, 2)], 0))
	Lamps.part(root, "Foot", Vector3(0, 0, 1.15)).rotation.y = PI
	return root


static func _pole(b: KitMesh.Builder, at: Vector3, h: float) -> void:
	b.add("pole", KitMesh.lathe(PackedVector3Array([Vector3(0.155, -0.4, 0), Vector3(0.15, 1.2, 0), Vector3(0.105, h - 0.05, 0), Vector3(0.09, h, 1), Vector3(0, h + 0.03, 0)]), 12), Yard.x(at))
	b.add("tar", KitMesh.lathe(PackedVector3Array([Vector3(0.161, -0.4, 0), Vector3(0.158, 1.0, 0), Vector3(0.15, 1.04, 0)]), 12), Yard.x(at))


static func _mast(b: KitMesh.Builder, h: float) -> void:
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		Yard.bar(b, "paint:iron", Vector3(q.x * 0.42, -0.2, q.y * 0.42), Vector3(q.x * 0.12, h, q.y * 0.12), 0.035, 4)


## A porcelain insulator on its iron pin, standing on t: r wide, h high to the groove the cable lies in.
static func pin_insulator(b: KitMesh.Builder, t: Transform3D, r: float, h: float, key: String = "porcelain") -> void:
	Yard.bar(b, "dark_steel", t * Vector3(0, -0.06, 0), t * Vector3(0, h * 0.4, 0), 0.016, 6)
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(r * 0.3, h * 0.2, 0), Vector3(r * 0.95, h * 0.16, 1), Vector3(r, h * 0.24, 0), Vector3(r * 0.5, h * 0.46, 0), Vector3(r * 0.76, h * 0.52, 0), Vector3(r * 0.74, h * 0.6, 0), Vector3(r * 0.42, h * 0.76, 0), Vector3(r * 0.44, h * 0.84, 0), Vector3(r * 0.6, h * 0.95, 0), Vector3(r * 0.4, h, 0), Vector3(0, h, 0)]), 12), t)


# --- The cable -------------------------------------------------------------------------------

## A black cable, 6 cm thick, through `points`; the caller lets it sag. Cheap enough for every frame:
## six sides, no caps, its material on it.
static func cable_mesh(points: PackedVector3Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var count: int = points.size()
	if count < 2:
		return mesh
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	v.resize(count * 6)
	n.resize(count * 6)
	idx.resize((count - 1) * 36)
	var side := Vector3.ZERO
	var w: int = 0
	for i: int in count:
		var along: Vector3 = points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]
		if along.length_squared() < 1e-8:
			along = Vector3.FORWARD
		along = along.normalized()
		side = side - along * side.dot(along)
		if side.length_squared() < 0.01:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		var up: Vector3 = side.cross(along)
		var a: Vector3 = side * 0.5 + up * 0.8660254
		var c: Vector3 = side * -0.5 + up * 0.8660254
		var j: int = i * 6
		n[j] = side
		n[j + 1] = a
		n[j + 2] = c
		n[j + 3] = -side
		n[j + 4] = -a
		n[j + 5] = -c
		for k: int in 6:
			v[j + k] = points[i] + n[j + k] * CABLE_R
			if i < count - 1:
				var q: int = j + (k + 1) % 6
				idx[w] = j + k
				idx[w + 1] = q
				idx[w + 2] = q + 6
				idx[w + 3] = j + k
				idx[w + 4] = q + 6
				idx[w + 5] = j + k + 6
				w += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Lamps.mat("cable", ""))
	return mesh


# --- Handed on -------------------------------------------------------------------------------

static func light_up(thing: Node3D, k: float) -> void:
	Lamps.light_up(thing, k)


static func street_lamp() -> Node3D:
	return Lamps.street_lamp()


static func lamp_string(length: float, n: int) -> Node3D:
	return Lamps.lamp_string(length, n)


static func window_glow(w: float, h: float) -> Node3D:
	return Lamps.window_glow(w, h)


static func pump() -> Node3D:
	return Lamps.pump()


static func run_pump(pump_: Node3D, rad: float, flows: bool) -> void:
	Lamps.run_pump(pump_, rad, flows)


static func dance_hall_sign() -> Node3D:
	return Lamps.dance_hall_sign()
