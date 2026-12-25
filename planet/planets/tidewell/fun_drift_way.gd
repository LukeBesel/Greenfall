extends RefCounted
## Finds the way something takes past Lumi over open water (fun_drift.gd): it comes from far off,
## passes him once and is gone again, clear of land, bases and everything that stands in the sea or
## belongs to a chapter. Looking is spread over frames.

const Lane := preload("res://planet/planets/tidewell/mail_lane.gd")
const STEP_M: float = 6.0
const PAD_M: float = 45.0        # round a rocket pad
const HULL_M: float = 9.0        # nothing solid of a base within this
const LONGEST_M: float = 430.0
const STRAIGHT_M: float = 18.0
const BENDS: Array[float] = [0.0, 0.002, -0.002, 0.004, -0.004, 0.007, -0.007, 0.011, -0.011]  # radians a metre
const CLEAR_M: float = 9.0
const BANK_M: float = 15.0        # to the nearest land
const ROUND_TRIES: int = 4       # nearest points a way round corners is looked for from
const ROUND_CELLS: int = 900
const LOOK_USEC: int = 2500  # a frame's share

var fun: Node3D
var radius: float = 1.0
var _shut: Array = []         # [unit direction, metres]
var _known: Dictionary = {}   # cell -> open sea
var _solids: Dictionary = {}  # cell -> what stands near it
var _sea: Node
var _box: PhysicsShapeQueryParameters3D
var _t0: int = 0


func setup(p_fun: Node3D) -> void:
	fun = p_fun
	radius = fun.field.terrain.R
	_sea = fun.world.get_node_or_null("TideOutskirts")
	_shut = kept_free(fun)
	for site: int in 12:
		_shut.append([fun.pad(site).normalized(), PAD_M])


## Places of the chapters no surprise may lie on: landings, islets, listening places.
static func kept_free(p_fun: Node3D) -> Array:
	var out: Array = []
	var centers: PackedVector3Array = p_fun.field.grid.centers
	var mail: Node = p_fun.world.get_node_or_null("MailRun")
	if mail != null and bool(mail.get("ready_")):
		for stop: int in range(1, (mail.get("cfg")["stops"] as Array).size()):
			out.append([(mail.call("dock_xf", stop) as Transform3D).origin.normalized(), 32.0])
		out.append([(mail.get("boat") as Node3D).global_position.normalized(), 18.0])
	var grove: Variant = GameState.flags.get("tw_grove")
	if grove is Dictionary:
		for e: Dictionary in (grove as Dictionary).get("islets", []):
			out.append([centers[int(e["moor"])], 30.0])
			for c: Variant in e["cells"]:
				out.append([centers[int(c)], 16.0])
	var song: Variant = GameState.flags.get("tw_song")
	if song is Dictionary:
		for c: Variant in (song as Dictionary).get("places", []):
			out.append([centers[int(c)], 30.0])
	return out


## Unit directions about STEP_M apart, or nothing. near, best: [from, to] metres from `from` where it
## passes; see_m: how far off it starts and ends.
func find(from: Vector3, near: Array, best: Array, see_m: float) -> PackedVector3Array:
	_t0 = Time.get_ticks_usec()
	var me: Vector3 = from.normalized()
	var frame: Basis = SphereGrid.frame(me)
	var cam: Camera3D = fun.get_viewport().get_camera_3d()
	var ahead: Vector3 = (-cam.global_basis.z).slide(me).normalized() if cam != null else frame.z
	var tries: Array = []
	for k: int in 32:
		var out: Vector3 = (frame.x * cos(TAU * k / 32.0) + frame.z * sin(TAU * k / 32.0)).normalized()
		var m: float = randf_range(best[0], best[1]) if k % 4 != 3 else randf_range(near[0], near[1])
		tries.append([ahead.angle_to(out) + randf() * 0.9, out, m])  # rather where he looks
	tries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var round_: int = 0
	for t: Array in tries:
		var mid: Vector3 = (me * radius + (t[1] as Vector3) * float(t[2])).normalized()
		if not await _free(mid):
			continue
		var on: Vector3 = (t[1] as Vector3).cross(mid).normalized() * (1.0 if randf() < 0.5 else -1.0)
		var arms: Array[PackedVector3Array] = []
		for side: float in [-1.0, 1.0]:
			var arm: PackedVector3Array = await _arm(me, mid, on * side, float(near[0]), see_m)
			if arm.is_empty() and round_ < ROUND_TRIES * 2:
				round_ += 1
				arm = await _round_corners(me, mid, on * side, float(near[0]), see_m)
			if arm.is_empty():
				break
			arms.append(arm)
		if arms.size() < 2:
			continue
		arms[0].reverse()
		arms[0].append(mid)
		arms[0].append_array(arms[1])
		return arms[0]
	return PackedVector3Array()


## From the nearest point one way out of sight, as straight as the sea allows.
func _arm(me: Vector3, mid: Vector3, on: Vector3, near_m: float, see_m: float) -> PackedVector3Array:
	for bend: float in BENDS:
		var out := PackedVector3Array()
		var at: Vector3 = mid
		var look: Vector3 = on.slide(mid).normalized()
		var m: float = 0.0
		while m < LONGEST_M:
			look = look.rotated(at, bend * STEP_M * smoothstep(0.0, STRAIGHT_M * 2.0, m))
			at = (at + look * STEP_M / radius).normalized()
			look = look.slide(at).normalized()
			m += STEP_M
			var far: float = at.angle_to(me) * radius
			if far < near_m * 0.96 or not await _free(at):
				break
			out.append(at)
			if far >= see_m:
				return out
	return PackedVector3Array()


## The same hex by hex where no simple bend gets out: the shortest way on that side of Lumi.
func _round_corners(me: Vector3, mid: Vector3, on: Vector3, near_m: float, see_m: float) -> PackedVector3Array:
	var grid: SphereGrid = fun.field.grid
	var first: int = grid.cell_at_exact(mid)
	var from: Dictionary = {first: -1}
	var line: Array[int] = [first]
	var i: int = 0
	var last: int = -1
	while i < line.size() and i < ROUND_CELLS and last < 0:
		var c: int = line[i]
		i += 1
		for n: int in grid.neighbors(c):
			if from.has(n):
				continue
			var at: Vector3 = grid.centers[n]
			var far: float = at.angle_to(me) * radius
			if far < near_m + 6.0 or (at - mid).dot(on) * radius < -4.0 or not await _free(at):
				continue
			from[n] = c
			line.append(n)
			if far >= see_m:
				last = n
				break
	if last < 0:
		return PackedVector3Array()
	var cells: Array = []
	while last >= 0:
		cells.append(last)
		last = from[last]
	cells.reverse()
	var pts: PackedVector3Array = Lane.line(grid, cells)
	pts.remove_at(0)  # the hex of the nearest point itself
	for k: int in pts.size():  # its corners were taken off: once more along the whole line
		var next: Vector3 = pts[mini(k + 1, pts.size() - 1)]
		for t: float in [0.0, 0.34, 0.67]:
			var at: Vector3 = pts[k].slerp(next, t).normalized() if k < pts.size() - 1 else pts[k]
			if at.angle_to(me) * radius < near_m * 0.96 or not await _free(at):
				return PackedVector3Array()
	return pts


func _free(dir: Vector3) -> bool:
	if Time.get_ticks_usec() - _t0 > LOOK_USEC:
		await fun.get_tree().process_frame
		_t0 = Time.get_ticks_usec()
	return _open(dir, BANK_M) and not _in_the_way(dir)


## Water here and so far all round, nothing of a base there.
func _open(dir: Vector3, round_m: float) -> bool:
	if not _sea_cell(fun.field.grid.cell_at_exact(dir)):
		return false
	var frame: Basis = SphereGrid.frame(dir)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		if not _sea_cell(fun.field.grid.cell_at_exact((dir * radius + (frame.x * cos(a) + frame.z * sin(a)) * round_m).normalized())):
			return false
	return true


func _sea_cell(c: int) -> bool:
	if not _known.has(c):
		var cells: SphereCells = fun.purpose.sm.cells
		_known[c] = fun.field.is_water(c) and (not (cells.has_flag(c, SphereCells.F_HUB) or cells.has_flag(c, SphereCells.F_SITE)) or not _built_on(fun.field.grid.centers[c]))
	return _known[c]


## A base's own water is free where none of its decks, piles and boats stand.
func _built_on(dir: Vector3) -> bool:
	if _box == null:
		_box = PhysicsShapeQueryParameters3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(HULL_M * 2.0, 2.4, HULL_M * 2.0)
		_box.shape = shape
		_box.collision_mask = PhysLayers.SOLID
	_box.transform = Transform3D(SphereGrid.frame(dir), fun.sea_top(dir) + dir * 1.7)  # clear of the sea's bed
	for hit: Dictionary in fun.get_world_3d().direct_space_state.intersect_shape(_box, 8):
		if not str((hit["collider"] as Node).get_parent().name).begins_with("Chunk"):  # the ground: land is looked at apart
			return true
	return false


func _in_the_way(dir: Vector3) -> bool:
	for s: Array in _shut:
		if (s[0] as Vector3).angle_to(dir) * radius < float(s[1]):
			return true
	var c: int = fun.field.grid.cell_at_exact(dir)
	if not _solids.has(c):
		_solids[c] = _sea.call("solid_circles_near", fun.field.grid.centers[c], 50.0) if _sea != null and _sea.has_method("solid_circles_near") else []
	for s: Array in _solids[c]:
		if (s[0] as Vector3).angle_to(dir) * radius < float(s[1]) + CLEAR_M:
			return true
	return false
