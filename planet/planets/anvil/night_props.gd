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
const DIAL_R: float = 0.38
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
	(box_.get_node("Door") as Node3D).rotation.y = -2.0 * clampf(door, 0.0, 1.0) * float(box_.get_meta("hinge"))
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
	_around(b)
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
			Yard.box(b, "clay", Vector3(0.12, 0.13, 0.12), Yard.x(Vector3(s * (_HW + 0.03), _EAVES - 0.14, -2.07 + k * 0.23)), 0.0)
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
		Yard.plank(b, Vector3(2.6, 0.05, 0.19), Yard.x(Vector3(0, 0.275, 2.52 + k * 0.2)), "wood")
	for px: float in [-1.1, 0.0, 1.1]:
		Yard.plank(b, Vector3(0.12, 0.22, 1.0), Yard.x(Vector3(px, 0.14, 2.92)), "beam", 0.0)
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
		Yard.box(b, "beam", Vector3(run, 0.05, long * 2.0 - 0.06), t * Yard.x(Vector3(s * run * 0.5, 0.0, 0)), 0.0)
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
			Yard.plank(b, Vector3(run + 0.04, 0.2, 0.045), t * Yard.x(Vector3(s * run * 0.5, -0.04, z)), "beam")
		# Where slates are gone: tin, nailed and tarred
		var tin: Transform3D = t * Yard.x(Vector3(s * (1.25 if s > 0.0 else 2.2), 0.078, 1.05 if s > 0.0 else -0.9), Vector3(0, 6.0 * s, -s * 2.0))
		Yard.box(b, "tar", Vector3(0.94, 0.012, 0.8), tin * Yard.x(Vector3(0, -0.004, 0)), 0.0)
		Yard.box(b, "paint:slate", Vector3(0.86, 0.016, 0.72), tin, 0.0)
		for q: float in [-1.0, 1.0]:
			Yard.rivets(b, "steel", tin * Vector3(-0.38, 0.008, q * 0.31), tin * Vector3(0.38, 0.008, q * 0.31), t.basis.y, 0.15, 0.014)
	var top: float = _EAVES + _RISE
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.2, 0.0, 1), Vector3(0.14, 0.12, 0), Vector3(0.13, 0.42, 0), Vector3(0.15, 0.44, 1), Vector3(0.09, 0.45, 1), Vector3(0.09, 0.52, 0), Vector3(0.24, 0.53, 1), Vector3(0.2, 0.6, 0), Vector3(0.05, 0.68, 0), Vector3(0, 0.69, 0)]), 14), Yard.x(Vector3(0, top, -1.2)))
	b.add("rusty", AnvilHubs.ring(0.09, 0.115, -long - 0.02, long + 0.02, 7, 180.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, _EAVES + _RISE + 0.06, 0)))


## What collected round it in ninety years: barred windows, a back door, pipes, fire buckets, repairs.
static func _around(b: KitMesh.Builder) -> void:
	for s: float in [-1.0, 1.0]:
		var t: Transform3D = Yard.x(Vector3(s * _HW, 1.75, -1.15), Vector3(0, 90.0 * s, 0))
		Yard.box(b, "paint:ink", Vector3(0.82, 0.92, 0.02), t, 0.0)
		Yard.box(b, "glass", Vector3(0.8, 0.9, 0.01), t * Yard.x(Vector3(0, 0, 0.02)), 0.0)
		for q: float in [-1.0, 1.0]:
			Yard.plank(b, Vector3(0.07, 0.96, 0.06), t * Yard.x(Vector3(q * 0.4, 0, 0.02)), "wood", 0.0)
			Yard.plank(b, Vector3(0.86, 0.07, 0.06), t * Yard.x(Vector3(0, q * 0.45, 0.02)), "wood", 0.0)
		for k: int in 5:
			Yard.bar(b, "dark_steel", t * Vector3(-0.28 + k * 0.14, -0.47, 0.07), t * Vector3(-0.28 + k * 0.14, 0.47, 0.07), 0.011, 5)
		for y: float in [-0.25, 0.25]:
			Yard.box(b, "dark_steel", Vector3(0.84, 0.035, 0.012), t * Yard.x(Vector3(0, y, 0.075)), 0.0)
		Yard.box(b, "concrete", Vector3(1.0, 0.08, 0.16), t * Yard.x(Vector3(0, -0.53, 0.04), Vector3(6, 0, 0)), 0.012)
		for k: int in 9:  # bricks on end over it
			var u: float = (k - 4) / 4.0
			Yard.box(b, "clay", Vector3(0.095, 0.24, 0.05), t * Yard.x(Vector3(u * 0.45, 0.63 - 0.04 * u * u, 0.012), Vector3(0, 0, -u * 9.0)), 0.006)
		# Gutter in its hooks, a downpipe at the back
		b.add("dark_steel", AnvilHubs.ring(0.062, 0.072, -_HD - 0.24, _HD + 0.24, 7, 180.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI), Vector3(s * (_HW + 0.35), _EAVES - 0.06, 0)))
		for z: float in [-2.0, -0.7, 0.7, 2.0]:
			b.tube("paint:black", PackedVector3Array([Vector3(s * (_HW + 0.2), _EAVES + 0.0, z), Vector3(s * (_HW + 0.35), _EAVES - 0.14, z), Vector3(s * (_HW + 0.43), _EAVES - 0.05, z)]), 0.008, 4)
		b.tube("dark_steel", PackedVector3Array([Vector3(s * (_HW + 0.35), _EAVES - 0.1, -2.25), Vector3(s * (_HW + 0.35), _EAVES - 0.3, -2.25), Vector3(s * (_HW + 0.12), _EAVES - 0.52, -2.25), Vector3(s * (_HW + 0.12), 0.3, -2.25), Vector3(s * (_HW + 0.24), 0.12, -2.25)]), 0.042, 8, 0.1)
		for y: float in [0.9, 1.9]:
			b.add("dark_steel", AnvilHubs.ring(0.04, 0.054, -0.025, 0.025, 8), Yard.x(Vector3(s * (_HW + 0.12), y, -2.25)))
	# Back door: planks on strap hinges
	for k: int in 6:
		Yard.plank(b, Vector3(0.165, 2.05, 0.04), Yard.x(Vector3(-0.42 + k * 0.168, 1.16, -_HD - 0.02)), "wood" if k != 4 else "beam", 0.006)
	for y: float in [0.5, 1.85]:
		Yard.box(b, "dark_steel", Vector3(0.8, 0.07, 0.012), Yard.x(Vector3(-0.1, y, -_HD - 0.047)), 0.0)
	for q: float in [-0.56, 0.56]:
		Yard.plank(b, Vector3(0.11, 2.2, 0.08), Yard.x(Vector3(q, 1.2, -_HD - 0.02)), "beam", 0.01)
	Yard.plank(b, Vector3(1.3, 0.13, 0.1), Yard.x(Vector3(0, 2.27, -_HD - 0.02)), "beam", 0.01)
	Yard.box(b, "concrete", Vector3(1.4, 0.16, 0.5), Yard.x(Vector3(0, 0.02, -_HD - 0.3)), 0.02)
	b.tube("steel", PackedVector3Array([Vector3(0.38, 1.0, -_HD - 0.04), Vector3(0.38, 1.0, -_HD - 0.1), Vector3(0.38, 1.25, -_HD - 0.1), Vector3(0.38, 1.25, -_HD - 0.04)]), 0.013, 6, 0.03)
	# Vents under the ridge, front and back
	for z: float in [_HD - 0.005, -_HD + 0.005]:
		var t: Transform3D = Yard.x(Vector3(0, _EAVES + 0.98, z), Vector3(0, 0.0 if z > 0.0 else 180.0, 0))
		b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0, 1), Vector3(0.17, 0.035, 1), Vector3(0.24, 0.035, 1), Vector3(0.24, 0, 1)]), 18), t * Yard.x(Vector3.ZERO, Vector3(90, 0, 0)))
		b.add("paint:ink", AnvilHubs.prism(Yard.oval(Vector2.ZERO, Vector2(0.17, 0.17), 0, 337.5, 15), 0.02), t)
		for k: int in 4:
			var y: float = -0.105 + k * 0.07
			Yard.box(b, "paint:oxide", Vector3(2.0 * sqrt(0.0289 - y * y), 0.05, 0.012), t * Yard.x(Vector3(0, y, 0.02), Vector3(35, 0, 0)), 0.0)
	# Sand against fire: two buckets on a rail
	Yard.plank(b, Vector3(0.04, 0.1, 0.8), Yard.x(Vector3(_HW + 0.03, 1.55, 1.75)), "wood")
	for z: float in [1.56, 1.95]:
		var t: Transform3D = Yard.x(Vector3(_HW + 0.2, 1.02, z), Vector3(0, 0, -3))
		b.add("paint:red", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.095, 0, 1), Vector3(0.145, 0.27, 0), Vector3(0.153, 0.28, 1), Vector3(0.14, 0.28, 1), Vector3(0.13, 0.2, 0)]), 14), t)
		b.add("soil", KitMesh.lathe(PackedVector3Array([Vector3(0.132, 0.2, 0), Vector3(0.06, 0.24, 0), Vector3(0, 0.245, 0)]), 10), t)
		b.tube("steel", PackedVector3Array([t * Vector3(0, 0.27, -0.145), t * Vector3(-0.04, 0.44, -0.08), t * Vector3(-0.05, 0.5, 0), t * Vector3(-0.04, 0.44, 0.08), t * Vector3(0, 0.27, 0.145)]), 0.006, 4)
		b.tube("steel", PackedVector3Array([Vector3(_HW + 0.03, 1.55, z), Vector3(_HW + 0.16, 1.52, z), Vector3(_HW + 0.18, 1.58, z)]), 0.01, 5)
	# Newer bricks where shells of frost came off
	for w: Array in [[Yard.x(Vector3(-1.05, 3.5, _HD - 0.004)), 4, 5], [Yard.x(Vector3(-_HW - 0.001, 2.35, 1.6), Vector3(0, -90, 0)), 6, 4], [Yard.x(Vector3(1.6, 1.3, -_HD), Vector3(0, 180, 0)), 7, 5]]:
		for r: int in int(w[1]):
			var n: int = int(w[2]) - absi(r - 2) % 3
			for k: int in n:
				Yard.box(b, "clay", Vector3(0.2, 0.062, 0.02), (w[0] as Transform3D) * Yard.x(Vector3((k - n * 0.5 + (0.5 if r % 2 == 0 else 0.0)) * 0.212, r * 0.074, 0.002)), 0.0)
	# The trench for the cables, its iron lids; one is a door from somewhere else
	for k: int in 2:
		Yard.box(b, "tread" if k != 1 else "paint:green_old", Vector3(0.62, 0.03, 0.42), Yard.x(Vector3(-2.45 - (0.02 if k == 1 else 0.0), 0.055, 2.9 + k * 0.44), Vector3(0, 2.0 if k == 1 else 0.0, 0)), 0.0)
		for q: float in [-0.12, 0.12]:
			b.add("steel", KitMesh.bolt(0.02, 0.015), Yard.x(Vector3(-2.45 + q, 0.07, 2.9 + k * 0.44)))


static func _fuse_box(root: Node3D, i: int, at: Vector3, turn_deg: float) -> void:
	var box_: Node3D = Lamps.part(root, "FuseBox%d" % i, at)
	box_.rotation_degrees.y = turn_deg
	var h: float = -1.0 if i == 0 else 1.0  # hinged on the left; the one in front the other way, clear of the board
	box_.set_meta("hinge", h)
	var b: KitMesh.Builder = Yard.builder(402 + i)
	Yard.box(b, "paint:green_old", Vector3(0.62, 0.8, 0.03), Yard.x(Vector3(0, 0, 0.02)), 0.008)
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "paint:green_old", Vector3(0.03, 0.8, 0.2), Yard.x(Vector3(s * 0.295, 0, 0.12)), 0.008)
		Yard.box(b, "paint:green_old", Vector3(0.62, 0.03, 0.2), Yard.x(Vector3(0, s * 0.385, 0.12)), 0.008)
		Yard.box(b, "porcelain", Vector3(0.2, 0.13, 0.08), Yard.x(Vector3(0, s * 0.18, 0.07)), 0.014)
		for q: float in [-1.0, 1.0]:
			Yard.box(b, "copper", Vector3(0.012, 0.09, 0.09), Yard.x(Vector3(q * 0.047, s * 0.18, 0.14)), 0.0)
	b.tube("dark_steel", PackedVector3Array([Vector3(0.18, -0.38, 0.1), Vector3(0.18, -0.55, 0.06), Vector3(0.18, -1.5, 0.05)]), 0.027, 7, 0.06)
	for y: float in [-0.62, -1.1]:
		Yard.box(b, "steel", Vector3(0.1, 0.03, 0.05), Yard.x(Vector3(0.18, y, 0.055)), 0.0)
	b.add("brassrim", KitMesh.lathe(PackedVector3Array([Vector3(0.042, 0, 1), Vector3(0.042, 0.04, 1), Vector3(0.03, 0.05, 1)]), 8), Yard.x(Vector3(0.18, -0.44, 0.095)))
	for s: float in [-1.0, 1.0]:  # inside: tails from the jaws to the pipe
		b.tube("rubber", PackedVector3Array([Vector3(0.04, s * 0.22, 0.12), Vector3(0.17, s * 0.22, 0.12), Vector3(0.18 + s * 0.02, s * 0.08, 0.07), Vector3(0.18 + s * 0.02, -0.37, 0.07)]), 0.013, 5, 0.05)
		for q: float in [-1.0, 1.0]:
			b.add("steel", KitMesh.bolt(0.016, 0.014), Yard.x(Vector3(s * 0.25, q * 0.33, 0.035), Vector3(90, 0, 0)))
	Yard.box(b, "paint:green_old", Vector3(0.68, 0.02, 0.27), Yard.x(Vector3(0, 0.415, 0.13), Vector3(7, 0, 0)), 0.0)
	Lamps.node(b, box_, "Case", "yard", 120.0)
	var f: KitMesh.Builder = Yard.builder(405)
	f.add("porcelain", KitMesh.bevel_cylinder(0.055, 0.26, 0.012, 14), Yard.x(Vector3(0, -0.13, 0)))
	for s: float in [-1.0, 1.0]:
		f.add("copper", KitMesh.bevel_cylinder(0.043, 0.12, 0.008, 12), Yard.x(Vector3(0, s * 0.18 - 0.06, 0)))
	f.tube("leather", PackedVector3Array([Vector3(0, 0.09, 0.05), Vector3(0, 0.09, 0.12), Vector3(0, -0.09, 0.12), Vector3(0, -0.09, 0.05)]), 0.014, 6, 0.04)
	Lamps.node(f, Lamps.part(box_, "Fuse", Vector3(0, 0, 0.15)), "Cartridge", "yard", Lamps.NEAR_M)
	var d: KitMesh.Builder = Yard.builder(406 + i)
	Yard.box(d, "paint:green_old", Vector3(0.62, 0.8, 0.022), Yard.x(Vector3(h * 0.31, 0, 0)), 0.008)
	Yard.shape(d, "paint:cream", Yard.x(Vector3(h * 0.31, 0.06, 0.012)), PackedVector2Array([Vector2(0.03, 0.17), Vector2(-0.08, -0.02), Vector2(-0.005, -0.015), Vector2(-0.035, -0.17), Vector2(0.08, 0.035), Vector2(0.005, 0.03)]))
	Yard.box(d, "steel", Vector3(0.03, 0.12, 0.03), Yard.x(Vector3(h * 0.57, 0, 0.022)), 0.008)
	for y: float in [-0.28, 0.28]:
		Yard.box(d, "dark_steel", Vector3(0.24, 0.045, 0.01), Yard.x(Vector3(h * 0.12, y, 0.015)), 0.0)
		Yard.bar(d, "dark_steel", Vector3(0, y - 0.05, 0.005), Vector3(0, y + 0.05, 0.005), 0.016, 6)
	Lamps.node(d, Lamps.part(box_, "Door", Vector3(h * -0.31, 0, 0.235)), "Leaf", "yard", 120.0)
	set_fuse(box_, 0.0, false)


## The lever's slate on the left pier: a brass arc it runs along, a dark lamp drawn below, a lit one above.
static func _main_lever(root: Node3D) -> void:
	var at := Vector3(-2.46, 1.5, _HD + 0.2)
	var b: KitMesh.Builder = Yard.builder(407)
	var back: Transform3D = Yard.x(at - Vector3(0, 0, 0.15))
	Yard.box(b, "slab", Vector3(0.72, 1.5, 0.05), back, 0.01)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		b.add("brassrim", KitMesh.bolt(0.026, 0.02), back * Yard.x(Vector3(q.x * 0.3, q.y * 0.69, 0.025), Vector3(90, 0, 0)))
	for s: float in [-1.0, 1.0]:
		# Cheeks that carry the axle, and the arc beside the arm with its stops
		b.add("paint:iron", AnvilHubs.prism(PackedVector2Array([Vector2(-0.12, -0.19), Vector2(-0.12, 0.19), Vector2(0.03, 0.06), Vector2(0.05, 0.0), Vector2(0.03, -0.06)]), 0.035), Yard.x(at + Vector3(s * 0.12, 0, 0), Vector3(0, -90, 0)))
		b.add("copper", AnvilHubs.ring(0.05, 0.07, -0.02, 0.02, 12), Yard.x(at + Vector3(s * 0.155, 0, 0), Vector3(0, 0, 90)))
		var f: Transform3D = back * Yard.x(Vector3(s * 0.23, 0, 0.026))
		for up: float in [-1.0, 1.0]:
			# Copper jaws where the arm's knives end up
			Yard.box(b, "copper", Vector3(0.09, 0.12, 0.06), f * Yard.x(Vector3(-s * 0.13, up * 0.36, 0.03)), 0.008)
			Yard.box(b, "porcelain", Vector3(0.16, 0.18, 0.03), f * Yard.x(Vector3(-s * 0.13, up * 0.36, 0.01)), 0.01)
	var e: Transform3D = back * Yard.x(Vector3(0, 0, 0.026))
	for up: float in [-1.0, 1.0]:
		Yard.box(b, "paint:enamel", Vector3(0.24, 0.2, 0.01), e * Yard.x(Vector3(0, up * 0.59, 0.004)), 0.0)
		var c := Vector2(0, up * 0.59)
		var g: Transform3D = e * Yard.x(Vector3(0, 0, 0.007))
		Yard.shape(b, "paint:ochre" if up > 0.0 else "paint:iron", g, Yard.oval(c, Vector2(0.042, 0.042), 0, 360, 12))
		if up > 0.0:
			for k: int in 7:
				var d := Vector2(cos(k * TAU / 7.0 + 0.2), sin(k * TAU / 7.0 + 0.2))
				Yard.brush(b, "paint:ochre", g, PackedVector2Array([c + d * 0.056, c + d * 0.084]), 0.013)
	Yard.bar(b, "steel", at - Vector3(0.19, 0, 0), at + Vector3(0.19, 0, 0), 0.03, 10)
	b.tube("dark_steel", PackedVector3Array([at + Vector3(0.22, -0.72, -0.12), at + Vector3(0.22, -1.0, -0.16), at + Vector3(0.1, -1.5, -0.16)]), 0.034, 8, 0.1)
	Lamps.node(b, root, "MainCase")
	var a: KitMesh.Builder = Yard.builder(408)
	a.add("paint:iron", KitMesh.bevel_cylinder(0.075, 0.17, 0.015, 14), Yard.x(Vector3(0.085, 0, 0), Vector3(0, 0, 90)))
	Yard.box(a, "steel", Vector3(0.05, 0.62, 0.07), Yard.x(Vector3(0, 0.34, 0)), 0.014)
	for s: float in [-1.0, 1.0]:
		Yard.box(a, "copper", Vector3(0.014, 0.36, 0.06), Yard.x(Vector3(s * 0.05, 0.2, 0)), 0.0)
	a.add("brassrim", KitMesh.lathe(PackedVector3Array([Vector3(0.03, 0.62, 1), Vector3(0.056, 0.63, 1), Vector3(0.056, 0.66, 1), Vector3(0.03, 0.67, 0)]), 12))
	a.add("paint:red", KitMesh.lathe(PackedVector3Array([Vector3(0.032, 0.66, 0), Vector3(0.047, 0.74, 0), Vector3(0.05, 0.86, 0), Vector3(0.04, 0.95, 0), Vector3(0.056, 0.98, 1), Vector3(0.04, 1.02, 0), Vector3(0, 1.03, 0)]), 12))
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
	_board_iron(b, n)
	_meter(b, Vector3(0, 2.3, 0))
	Lamps.node(b, root, "Panel", "yard", 160.0)
	var step: float = _step(n)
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
		Lamps.node(lb, Lamps.part(root, "Lamp%d" % i, Vector3(px, 1.825, 0.0)), "Jewel", "yard", 160.0)
	_breaker(root)
	var needle: Node3D = Lamps.part(root, "Needle", Vector3(0, 2.3, 0.062))
	var h: KitMesh.Builder = Yard.builder(490)
	Yard.shape(h, "paint:ink", Transform3D.IDENTITY, PackedVector2Array([Vector2(-0.012, -0.08), Vector2(0.012, -0.08), Vector2(0.011, 0.2), Vector2(0.0, 0.31), Vector2(-0.011, 0.2)]))
	h.add("brassrim", KitMesh.bevel_cylinder(0.03, 0.016, 0.005, 14), Yard.x(Vector3.ZERO, Vector3(90, 0, 0)))
	Lamps.node(h, needle, "Hand", "enamel", 160.0)
	var band := MeshInstance3D.new()
	band.name = "Band"
	band.position = Lamps.TURN * Vector3(0, 2.3, 0.05)
	band.visibility_range_end = 160.0
	root.add_child(band)
	set_needle(root, 0.0, 0.7)
	for i: int in n:
		set_switch(root, i, 0.0)
	set_breaker(root, 1.0)
	return root


## Between the middles of two switches.
static func _step(n: int) -> float:
	return 0.66 if n > 4 else (0.8 if n == 4 else 0.98)


## What is on the slate for good: bolts, the copper rail and its drops, the small dial and the gap where
## another was, feet, and the cables down into the trench.
static func _board_iron(b: KitMesh.Builder, n: int) -> void:
	for k: int in 3:
		for q: Vector2 in [Vector2(-1, 0.84), Vector2(1, 0.84), Vector2(-1, 2.62), Vector2(1, 2.62)]:
			b.add("brassrim", KitMesh.bolt(0.02, 0.016), Yard.x(Vector3((k - 1) * 1.14 + q.x * 0.5, q.y, 0), Vector3(90, 0, 0)))
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "paint:black", Vector3(0.12, 0.03, 0.62), Yard.x(Vector3(s * 1.74, 0.015, -0.16)), 0.008)
		Yard.bar(b, "paint:black", Vector3(s * 1.74, 0.03, -0.44), Vector3(s * 1.74, 1.5, -0.06), 0.02, 6)
	# Copper rail on porcelain, a drop to each switch
	var step: float = _step(n)
	var reach: float = (n - 1) * 0.5 * step + 0.22
	Yard.box(b, "copper", Vector3(reach * 2.0 + 0.1, 0.03, 0.012), Yard.x(Vector3(0.05, 1.375, 0.04)), 0.0)
	for i: int in n:
		var px: float = (i - (n - 1) * 0.5) * step
		for q: float in [-0.085, 0.085]:
			Yard.box(b, "copper", Vector3(0.022, 0.1, 0.01), Yard.x(Vector3(px + q, 1.335, 0.03)), 0.0)
			b.tube("rubber", PackedVector3Array([Vector3(px + q, 0.94, 0.01), Vector3(px + q, 0.86, 0.035), Vector3(px + q, 0.7, 0.03), Vector3(px * 0.96 + q * 0.7, 0.4, -0.1), Vector3(px * 0.9 + q * 0.5, 0.0, -0.16)]), 0.017, 5, 0.06)
		b.add("porcelain", KitMesh.lathe(PackedVector3Array([Vector3(0.026, 0, 0), Vector3(0.018, 0.015, 0), Vector3(0.026, 0.034, 0)]), 8), Yard.x(Vector3(px + 0.2, 1.375, 0), Vector3(90, 0, 0)))
	Yard.plank(b, Vector3(3.3, 0.1, 0.06), Yard.x(Vector3(0, 0.36, -0.14)), "beam", 0.008)
	# A small dial, and a tin lid over the hole where its twin was, somebody's tally chalked beside it
	var out := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.32, 2.36, 0))
	b.add("brassrim", KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0, 1), Vector3(0.17, 0.05, 1), Vector3(0.145, 0.06, 1), Vector3(0.135, 0.03, 0)]), 24), out)
	b.add("dial", KitMesh.lathe(PackedVector3Array([Vector3(0.14, 0.032, 0), Vector3(0, 0.032, 0)]), 20), out)
	var f: Transform3D = Yard.x(Vector3(-1.32, 2.36, 0.032))
	for k: int in 9:
		var a: float = deg_to_rad(-70.0 + k * 17.5)
		Yard.brush(b, "paint:ink", f, PackedVector2Array([Vector2(sin(a), cos(a)) * 0.095, Vector2(sin(a), cos(a)) * 0.12]), 0.006)
	Yard.brush(b, "paint:ink", f, PackedVector2Array([Vector2(0.02, -0.03), Vector2(-0.075, 0.085)]), 0.009)
	b.add("tinware", KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0, 1), Vector3(0.165, 0.012, 1), Vector3(0, 0.014, 0)]), 20), Yard.x(Vector3(-0.8, 2.36, 0), Vector3(90, 0, 0)))
	for k: int in 4:
		var a: float = TAU * (k + 0.4) / 4.0
		b.add("steel", KitMesh.bolt(0.012, 0.01), Yard.x(Vector3(-0.8 + cos(a) * 0.14, 2.36 + sin(a) * 0.14, 0.012), Vector3(90, 0, 0)))
	var chalk: Transform3D = Yard.x(Vector3(-1.06, 2.02, 0.001))
	for k: int in 4:
		Yard.brush(b, "paint:cream", chalk, PackedVector2Array([Vector2(-0.07 + k * 0.035, 0.05), Vector2(-0.075 + k * 0.036, -0.05)]), 0.008)
	Yard.brush(b, "paint:cream", chalk, PackedVector2Array([Vector2(-0.1, -0.03), Vector2(0.06, 0.035)]), 0.008)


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
		Yard.brush(b, "paint:ink", f, PackedVector2Array([d * (0.27 if long else 0.3), d * 0.33]), 0.014 if long else 0.007)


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
	Yard.box(a, "ebonite", Vector3(0.25, 0.045, 0.05), Yard.x(Vector3(0, 0.355, 0)), 0.012)
	Yard.bar(a, "ebonite", Vector3(0, 0.355, 0.02), Vector3(0, 0.355, 0.17), 0.03, 10)
	Lamps.node(a, Lamps.part(node_, "Blade", Vector3(0, 0, 0.055)), "Knives", "yard", 160.0)


static func _breaker(root: Node3D) -> void:
	var at := Vector3(1.06, 2.3, 0.0)
	var b: KitMesh.Builder = Yard.builder(467)
	Yard.box(b, "paint:green_old", Vector3(0.62, 0.58, 0.13), Yard.x(at + Vector3(0, 0, 0.065)), 0.03)
	Yard.box(b, "paint:green_old", Vector3(0.66, 0.05, 0.15), Yard.x(at + Vector3(0, 0.28, 0.075)), 0.015)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		b.add("steel", KitMesh.bolt(0.018, 0.016), Yard.x(at + Vector3(q.x * 0.26, q.y * 0.22, 0.13), Vector3(90, 0, 0)))
	# The handle's way: green where it holds, red where it has fallen
	var f: Transform3D = Yard.x(at + Vector3(0, -0.06, 0.131))
	Yard.brush(b, "paint:cream", f, Yard.oval(Vector2.ZERO, Vector2(0.19, 0.19), 100.0, -20.0, 12), 0.05)
	Yard.brush(b, "paint:leaf", f * Yard.x(Vector3(0, 0, 0.002)), Yard.oval(Vector2.ZERO, Vector2(0.19, 0.19), 104.0, 72.0, 4), 0.056)
	Yard.brush(b, "paint:red", f * Yard.x(Vector3(0, 0, 0.002)), Yard.oval(Vector2.ZERO, Vector2(0.19, 0.19), 12.0, -24.0, 4), 0.056)
	Lamps.node(b, root, "BreakerCase", "enamel", 160.0)
	var h: KitMesh.Builder = Yard.builder(468)
	h.add("steel", KitMesh.bevel_cylinder(0.07, 0.05, 0.01, 14), Yard.x(Vector3.ZERO, Vector3(90, 0, 0)))
	Yard.box(h, "steel", Vector3(0.05, 0.22, 0.03), Yard.x(Vector3(0, 0.1, 0.04)), 0.008)
	h.add("paint:red", KitMesh.lathe(PackedVector3Array([Vector3(0.026, 0, 0), Vector3(0.036, 0.05, 0), Vector3(0.042, 0.12, 0), Vector3(0.03, 0.155, 0), Vector3(0, 0.165, 0)]), 12), Yard.x(Vector3(0, 0.19, 0.04), Vector3(90, 0, 0)))
	Lamps.node(h, Lamps.part(root, "Breaker", at + Vector3(0, -0.06, 0.14)), "Handle", "enamel", 160.0)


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
		Yard.plank(b, Vector3(0.13, 0.11, flange * 2.0 + 0.3), Yard.x(Vector3(px, 0.045, 0)), "beam", 0.014)
		for q: float in [-1.0, 1.0]:
			var a := Vector3(px, 0.08, q * flange * 0.86)
			var c := Vector3(px, axle - 0.03, q * 0.05)
			Yard.plank(b, Vector3(0.09, a.distance_to(c), 0.11), KitMesh.look_y((a + c) * 0.5, c - a), "beam", 0.012)
		Yard.box(b, "dark_steel", Vector3(0.11, 0.17, 0.2), Yard.x(Vector3(px, axle, 0)), 0.02)
	for q: float in [-1.0, 1.0]:
		Yard.plank(b, Vector3(DRUM_W + 0.55, 0.09, 0.11), Yard.x(Vector3(0, 0.12, q * (flange + 0.06))), "beam", 0.012)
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
		var a0: float = acos(clampf(-1.0 + k * w / r + 0.006, -1.0, 1.0))
		var a1: float = acos(clampf(-1.0 + (k + 1) * w / r - 0.006, -1.0, 1.0))
		var poly := PackedVector2Array()
		for q: int in 5:
			var a: float = lerpf(a0, a1, q / 4.0)
			poly.append(Vector2(cos(a), sin(a)) * r)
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
	kind = clampi(kind, 0, 2)
	var top: float = HOOK_Y[kind]
	match kind:
		0:
			_pole(b, Vector3.ZERO, top - 0.33)
			_arm(b, top - 1.0, 0.95, [-0.8, -0.4, 0.42, 0.8] as Array[float], 0.12)
			_climb(b, Vector3.ZERO, 1.3, top - 1.5)
			_old_wire(b, Vector3(0.8, top - 0.7, 0.12), 1.0)
			_old_wire(b, Vector3(-0.4, top - 0.7, 0.12), 0.6)
			# A tin number, and the tar brush's last strokes over a splint of new wood
			Yard.box(b, "paint:enamel", Vector3(0.17, 0.22, 0.008), Yard.x(Vector3(0, 1.95, 0.146)), 0.0)
			Yard.brush(b, "paint:ink", Yard.x(Vector3(0, 1.95, 0.151)), PackedVector2Array([Vector2(-0.035, 0.05), Vector2(0.0, 0.07), Vector2(0.0, -0.07)]), 0.02)
			Yard.plank(b, Vector3(0.1, 1.5, 0.07), Yard.x(Vector3(-0.155, 0.95, 0.02)), "wood", 0.012)
			for y: float in [0.4, 0.95, 1.5]:
				b.add("rusty", AnvilHubs.ring(0.15, 0.163, -0.025, 0.025, 12), Transform3D(Basis.from_scale(Vector3(1.32, 1, 1)), Vector3(-0.035, y, 0)))
		1:
			_mast(b, top - 0.33)
			_arm(b, top - 1.25, 0.85, [-0.7, 0.7] as Array[float], 0.17, "paint:iron")
			_old_wire(b, Vector3(-0.7, top - 0.95, 0.17), 0.8)
		_:
			for s: float in [-1.0, 1.0]:
				_pole(b, Vector3(s * 0.8, 0, 0), top - 0.45)
				_climb(b, Vector3(s * 0.8, 0, 0), 1.3 if s > 0.0 else 4.6, top - 1.2)
				# Braces crossed between the poles, bolted through
				for y: float in [2.3, 5.0]:
					var a := Vector3(-s * 0.84, y, s * 0.13)
					var c := Vector3(s * 0.84, y + 2.3, s * 0.13)
					Yard.plank(b, Vector3(0.12, a.distance_to(c) + 0.1, 0.05), Transform3D(Basis(Vector3.BACK, -atan2(c.x - a.x, c.y - a.y)), (a + c) * 0.5), "beam", 0.008)
					for q: Vector3 in [a, c]:
						b.add("steel", KitMesh.bolt(0.03, 0.03), Yard.x(q + Vector3(0, 0, s * 0.026), Vector3(90.0 * s, 0, 0)))
			Yard.plank(b, Vector3(2.5, 0.17, 0.15), Yard.x(Vector3(0, top - 0.415, 0)), "beam", 0.014)
			for z: float in [-0.14, 0.14]:
				Yard.plank(b, Vector3(2.7, 0.14, 0.09), Yard.x(Vector3(0, top - 1.15, z)), "beam", 0.012)
			for px: float in [-1.2, -0.4, 0.4, 1.2]:
				pin_insulator(b, Yard.x(Vector3(px, top - 1.08, 0.14)), 0.075, 0.2, "glaze" if px > 0.0 else "porcelain")
			_old_wire(b, Vector3(1.2, top - 0.89, 0.14), 1.2)
			_joint_box(b, root)
	if kind != 2:
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.115, -0.1, 1), Vector3(0.115, 0.0, 1), Vector3(0.05, 0.05, 0), Vector3(0, 0.05, 0)]), 10), Yard.x(Vector3(0, top - 0.34, 0)))
	pin_insulator(b, Yard.x(Vector3(0, top - 0.33, 0)), 0.13, 0.3)
	Lamps.node(b, root, "Post")
	Lamps.part(root, "Hook", Vector3(0, top, 0))
	Lamps.part(root, "Foot", Vector3(0, 0, 1.15)).rotation.y = PI
	return root


static func _pole(b: KitMesh.Builder, at: Vector3, h: float) -> void:
	b.add("pole", KitMesh.lathe(PackedVector3Array([Vector3(0.155, -0.4, 0), Vector3(0.15, 1.2, 0), Vector3(0.105, h - 0.05, 0), Vector3(0.09, h, 1), Vector3(0, h + 0.03, 0)]), 12), Yard.x(at))
	b.add("tar", KitMesh.lathe(PackedVector3Array([Vector3(0.161, -0.4, 0), Vector3(0.158, 1.0, 0), Vector3(0.151, 1.04, 0)]), 12), Yard.x(at))
	for k: int in 7:  # it ran
		var a: float = k * 0.9 + 0.3
		var d := Vector3(cos(a), 0, sin(a)) * 0.147
		b.add("tar", KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3(0.03, 0.09 + 0.05 * (k % 3), 0.03)), at + d + Vector3(0, 1.05, 0)))


## A crossarm bolted in front of a post, z from its middle, insulators on it, two iron stays below.
static func _arm(b: KitMesh.Builder, y: float, half: float, at: Array[float], z: float, key: String = "beam") -> void:
	if key == "beam":
		Yard.plank(b, Vector3(half * 2.0, 0.12, 0.1), Yard.x(Vector3(0, y, z)), key, 0.012)
	else:
		Yard.box(b, key, Vector3(half * 2.0, 0.09, 0.012), Yard.x(Vector3(0, y, z + 0.04)), 0.0)
		Yard.box(b, key, Vector3(half * 2.0, 0.012, 0.09), Yard.x(Vector3(0, y + 0.045, z)), 0.0)
	for s: float in [-1.0, 1.0]:
		Yard.bar(b, "dark_steel", Vector3(s * half * 0.62, y - 0.04, z + 0.055), Vector3(0, y - 0.6, z), 0.014, 5)
	b.add("steel", KitMesh.bolt(0.03, 0.03), Yard.x(Vector3(0, y, z + 0.05), Vector3(90, 0, 0)))
	for px: float in at:
		pin_insulator(b, Yard.x(Vector3(px, y + 0.06, z)), 0.075, 0.2, "glaze" if px > 0.5 else "porcelain")


## Climbing irons left and right, from y0 up.
static func _climb(b: KitMesh.Builder, at: Vector3, y0: float, y1: float) -> void:
	var n: int = int((y1 - y0) / 0.42)
	for k: int in n:
		var s: float = 1.0 if k % 2 == 0 else -1.0
		var y: float = y0 + k * 0.42
		b.tube("dark_steel", PackedVector3Array([at + Vector3(s * 0.08, y, 0), at + Vector3(s * 0.27, y, 0), at + Vector3(s * 0.275, y + 0.05, 0)]), 0.012, 4)


## What is left of the lines that came down: a stub of copper wire curling from its insulator.
static func _old_wire(b: KitMesh.Builder, at: Vector3, l: float) -> void:
	var pts := PackedVector3Array()
	for k: int in 15:
		var u: float = k / 14.0
		var a: float = u * u * 7.0
		pts.append(at + Vector3(sin(a) * 0.12 * u, -l * u * u + 0.02, 0.06 + l * 0.42 * u + cos(a) * 0.1 * u))
	b.tube("copper", pts, 0.007, 4)


## Four angle irons drawn together at the top, laced crosswise, on concrete feet.
static func _mast(b: KitMesh.Builder, h: float) -> void:
	var wide := func(y: float) -> float: return lerpf(0.44, 0.1, pow(clampf(y / h, 0.0, 1.0), 0.85))
	var ys: Array[float] = [0.0, 1.25, 2.45, 3.55, 4.55, 5.45, 6.25, 6.95, h]
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var c0: float = wide.call(0.0)
		b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(0.17, -0.3, 0), Vector3(0.14, 0.09, 1), Vector3(0.1, 0.12, 1), Vector3(0, 0.12, 0)]), 8), Yard.x(Vector3(q.x * c0, 0, q.y * c0)))
		for k: int in ys.size() - 1:
			var w0: float = wide.call(ys[k])
			var w1: float = wide.call(ys[k + 1])
			var a := Vector3(q.x * w0, ys[k], q.y * w0)
			var c := Vector3(q.x * w1, ys[k + 1], q.y * w1)
			var up: Vector3 = (c - a).normalized()
			for flat: int in 2:
				var side := Vector3(-q.x, 0, 0) if flat == 0 else Vector3(0, 0, -q.y)
				var z: Vector3 = side.cross(up).normalized()
				Yard.box(b, "paint:iron", Vector3(0.065, a.distance_to(c), 0.009), Transform3D(Basis(up.cross(z), up, z), (a + c) * 0.5 + side * 0.032), 0.0)
	for face: int in 4:
		var turn := Basis(Vector3.UP, face * PI * 0.5)
		for k: int in ys.size() - 1:
			var w0: float = wide.call(ys[k])
			var w1: float = wide.call(ys[k + 1])
			for s: float in [-1.0, 1.0]:
				var a := Vector3(-s * w0, ys[k] + 0.05, w0 + 0.004 * s)
				var c := Vector3(s * w1, ys[k + 1] - 0.03, w1 + 0.004 * s)
				if k == 0 and face == 1 and s > 0.0:
					# One bar was lost: a plank wired in its place
					Yard.plank(b, Vector3(0.09, a.distance_to(c), 0.03), Transform3D(turn * Basis(Vector3.BACK, -atan2(c.x - a.x, c.y - a.y)), turn * ((a + c) * 0.5 + Vector3(0, 0, 0.02))), "wood", 0.0)
					continue
				Yard.box(b, "paint:iron" if (k + face) % 5 != 2 else "paint:black", Vector3(0.04, a.distance_to(c), 0.007), Transform3D(turn * Basis(Vector3.BACK, -atan2(c.x - a.x, c.y - a.y)), turn * ((a + c) * 0.5)), 0.0)
			if k > 0:
				Yard.box(b, "paint:iron", Vector3(w0 * 2.0, 0.045, 0.008), Transform3D(turn, turn * Vector3(0, ys[k], w0 + 0.006)), 0.0)
				for s: float in ([-1.0, 1.0] if face % 2 == 0 else []):
					b.add("steel", KitMesh.bolt(0.014, 0.014), Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), turn * Vector3(s * (w0 - 0.03), ys[k], w0 + 0.01)), -1.0, 0.0)
	Yard.box(b, "paint:iron", Vector3(0.28, 0.02, 0.28), Yard.x(Vector3(0, h - 0.01, 0)), 0.0)
	Yard.box(b, "paint:ochre", Vector3(0.3, 0.3, 0.008), Yard.x(Vector3(0, 2.42, wide.call(2.45) + 0.02)), 0.0)
	Yard.shape(b, "paint:ink", Yard.x(Vector3(0, 2.42, wide.call(2.45) + 0.025)), PackedVector2Array([Vector2(0.02, 0.12), Vector2(-0.06, -0.015), Vector2(-0.004, -0.01), Vector2(-0.025, -0.12), Vector2(0.06, 0.025), Vector2(0.004, 0.02)]))


## Between the frame's poles at chest height: an iron box where two cables are joined. "Box/Lid" turns
## about X (0 shut, about -1.9 open), "Box/In" and "Box/Out" are its two mouths.
static func _joint_box(b: KitMesh.Builder, root: Node3D) -> void:
	for y: float in [1.12, 1.62]:
		Yard.plank(b, Vector3(1.9, 0.13, 0.06), Yard.x(Vector3(0, y, 0.17)), "wood", 0.01)
	var at := Vector3(0, 1.38, 0.2)
	var box_: Node3D = Lamps.part(root, "Box", at)
	var j: KitMesh.Builder = Yard.builder(515)
	Yard.box(j, "paint:iron", Vector3(0.7, 0.46, 0.04), Yard.x(Vector3(0, 0, 0.02)), 0.012)
	for s: float in [-1.0, 1.0]:
		Yard.box(j, "paint:iron", Vector3(0.04, 0.46, 0.24), Yard.x(Vector3(s * 0.33, 0, 0.14)), 0.012)
		Yard.box(j, "paint:iron", Vector3(0.7, 0.04, 0.24), Yard.x(Vector3(0, s * 0.21, 0.14)), 0.012)
		var out := Yard.x(Vector3(s * 0.35, -0.04, 0.14), Vector3(0, 0, -90.0 * s))
		j.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.075, 0, 1), Vector3(0.075, 0.04, 1), Vector3(0.055, 0.05, 0), Vector3(0.05, 0.12, 0), Vector3(0.058, 0.13, 1), Vector3(0.034, 0.14, 1)]), 12), out)
		Yard.box(j, "copper", Vector3(0.05, 0.1, 0.05), Yard.x(Vector3(s * 0.12, -0.04, 0.12)), 0.008)
		Lamps.part(box_, "In" if s < 0.0 else "Out", Vector3(s * 0.49, -0.04, 0.14))
	Yard.box(j, "porcelain", Vector3(0.46, 0.16, 0.05), Yard.x(Vector3(0, -0.04, 0.06)), 0.012)
	Yard.box(j, "copper", Vector3(0.3, 0.035, 0.02), Yard.x(Vector3(0, -0.04, 0.15)), 0.0)
	Lamps.node(j, box_, "Case")
	var l: KitMesh.Builder = Yard.builder(516)
	Yard.box(l, "paint:green_old", Vector3(0.72, 0.48, 0.03), Yard.x(Vector3(0, -0.24, 0)), 0.01)
	Yard.shape(l, "paint:cream", Yard.x(Vector3(-0.16, -0.24, 0.016)), Yard.oval(Vector2.ZERO, Vector2(0.075, 0.075), 0, 360, 14))
	Yard.shape(l, "paint:cream", Yard.x(Vector3(0.16, -0.24, 0.016)), Yard.oval(Vector2.ZERO, Vector2(0.075, 0.075), 0, 360, 14))
	Yard.brush(l, "paint:cream", Yard.x(Vector3(0, -0.24, 0.016)), PackedVector2Array([Vector2(-0.12, 0), Vector2(0.12, 0)]), 0.03)
	for s: float in [-1.0, 1.0]:
		Yard.bar(l, "steel", Vector3(s * 0.22 - 0.06, 0, 0), Vector3(s * 0.22 + 0.06, 0, 0), 0.018, 6)
	Yard.bar(l, "steel", Vector3(-0.07, -0.45, 0.03), Vector3(0.07, -0.45, 0.03), 0.014, 6)
	Lamps.node(l, Lamps.part(box_, "Lid", Vector3(0, 0.24, 0.275)), "Leaf")


## A porcelain insulator on its iron pin, standing on t: r wide, h high to the groove the cable lies in.
static func pin_insulator(b: KitMesh.Builder, t: Transform3D, r: float, h: float, key: String = "porcelain") -> void:
	Yard.bar(b, "dark_steel", t * Vector3(0, -0.06, 0), t * Vector3(0, h * 0.4, 0), 0.016, 6)
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(r * 0.3, h * 0.2, 0), Vector3(r * 0.95, h * 0.16, 1), Vector3(r, h * 0.24, 0), Vector3(r * 0.5, h * 0.46, 0), Vector3(r * 0.76, h * 0.52, 0), Vector3(r * 0.74, h * 0.6, 0), Vector3(r * 0.42, h * 0.76, 0), Vector3(r * 0.44, h * 0.84, 0), Vector3(r * 0.6, h * 0.95, 0), Vector3(r * 0.4, h, 0), Vector3(0, h, 0)]), 10), t)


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
