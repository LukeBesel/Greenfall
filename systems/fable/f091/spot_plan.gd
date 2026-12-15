extends RefCounted
## [F091] EasterEggs.plan_spots_cells (story/eggs.gd), cut into steps a loader can stop between.
##
## The game's planner is one call: for every curiosity it draws up to 120 random spots and tests
## each (ground, buildings, spacing, reachable on foot). On Verdance's home base that one call is
## the longest stretch of the load that cannot hand the frame back. This class does the same work
## with the same random draws in the same order, but keeps its place between calls:
##
##     var sp := SpotPlan.new()      # preload("res://systems/fable/f091/spot_plan.gd")
##     sp.start(frame, field, cells, ids, defs, avoid, seed_v)
##     while not sp.step(4000):      # at most ~4 ms of attempts, then return
##         await BuildBudget.pause("eggs:plan")
##     var plan := sp.out            # equal to plan_spots_cells(...) entry for entry
##
## step(0) runs to the end in one go (what a test or a tool wants). The smallest unit is one
## attempt (one random spot and its tests), about 0.1 to 3 ms on Verdance; a slow reach test
## cannot be cut further from here.
##
## The result does not depend on where the steps fall: nothing but this object's own fields
## carries over, and no draw is made outside an attempt. tests/test_fable_091.gd checks that
## against the game's planner on real Verdance regions, with stops after every attempt.

const ATTEMPTS: int = 120

var out: Array[Dictionary] = []
var done: bool = false
var attempts: int = 0      # attempts made so far (for reports)
var steps: int = 0         # calls to step() that did work
var longest_us: int = 0    # the longest single attempt

var _frame: Node3D
var _f: SphereField
var _ids: Array[String] = []
var _defs: Dictionary = {}
var _r := RandomNumberGenerator.new()
var _used: Array[Vector3] = []
var _lms: Array[Vector3] = []
var _hexes: Array[int] = []
var _tr: TargetReach
var _egg: int = 0
var _part: int = 0
var _attempt: int = 0
var _parts_n: int = 0     # parts of the current egg, the final one included
var _has_final: bool = false
var _min_r: float = 15.0
var _open: bool = false   # the current egg's fields are set


func start(frame: Node3D, f: SphereField, cells: PackedInt32Array, ids: Array[String], all_defs: Dictionary,
		avoid: Array[Vector3], seed_v: int) -> void:
	_frame = frame
	_f = f
	_ids = ids
	_defs = all_defs
	_r.seed = seed_v
	_used = avoid.duplicate()
	out = []
	done = false
	attempts = 0
	steps = 0
	longest_us = 0
	_egg = 0
	_part = 0
	_attempt = 0
	_open = false
	_hexes = []
	for c: int in cells:
		if f.hex_hub[c] == 0 and not f.is_water(c):
			_hexes.append(c)
	if _hexes.is_empty():
		done = true
		return
	_lms = []
	for lm: Dictionary in f.landmarks:
		_lms.append(frame.to_local(lm["pos"]))
	_tr = TargetReach.for_field(f)


## Works for about `budget_us` microseconds (0: to the end). True when the plan is complete.
func step(budget_us: int = 0) -> bool:
	if done:
		return true
	steps += 1
	var t0: int = Time.get_ticks_usec()
	while _egg < _ids.size():
		if not _open:
			var d: Dictionary = _defs[_ids[_egg]]
			_has_final = d.has("final")
			_parts_n = int(d.get("parts", 1)) + (1 if _has_final else 0)
			_min_r = maxf(15.0, float(d.get("min_spawn_dist", 0.0)))
			_part = 0
			_attempt = 0
			_open = true
		while _part < _parts_n:
			var placed: bool = false
			while _attempt < ATTEMPTS:
				var a0: int = Time.get_ticks_usec()
				placed = _try(_attempt)
				_attempt += 1
				attempts += 1
				var now: int = Time.get_ticks_usec()
				longest_us = maxi(longest_us, now - a0)
				if placed:
					break
				if budget_us > 0 and now - t0 >= budget_us:
					return false
			_part += 1
			_attempt = 0
			if budget_us > 0 and Time.get_ticks_usec() - t0 >= budget_us and not (_part >= _parts_n and _egg + 1 >= _ids.size()):
				return false
		_egg += 1
		_open = false
	done = true
	return true


## One attempt for the current part, exactly as the game's loop body. True when it placed it.
func _try(attempt: int) -> bool:
	var f: SphereField = _f
	var hid: int = _hexes[_r.randi() % _hexes.size()]
	var c: Vector3 = _frame.to_local(f.hex_center(hid))
	var p: Vector3 = c + Vector3(_r.randf_range(-1, 1), 0, _r.randf_range(-1, 1)) * f.hex_size * 0.6
	var wp: Vector3 = f.terrain.ground(_frame.to_global(p).normalized())
	if f.hex_at(wp) != hid or Vector2(p.x, p.z).length() < _min_r or f.ground_height(hid, wp) > 0.05:
		return false
	if f.keep_out.is_valid() and bool(f.keep_out.call(wp.normalized())):
		return false
	var min_d: float = 9.0 if attempt < 70 else 5.0
	for u: Vector3 in _used:
		if Vector2(u.x - p.x, u.z - p.z).length() < min_d:
			return false
	for u: Vector3 in _lms:
		if Vector2(u.x - p.x, u.z - p.z).length() < min_d:
			return false
	if _tr and _tr.reach(wp) != "":
		return false
	var best: Vector3 = _frame.to_local(wp)
	_used.append(best)
	var yaw: float = atan2(-best.x, -best.z) + _r.randf_range(-0.35, 0.35)
	var n_parts: int = _parts_n - (1 if _has_final else 0)
	out.append({"id": _ids[_egg], "part": _part, "final": _has_final and _part == n_parts, "pos": best, "yaw": yaw, "hex": hid})
	return true
