extends SphereCrew
## O054: the production SphereCrew with counters on its search and invalidation
## paths. Behaviour is unchanged: every override calls super and only counts.
## Used by tools/opus/o054/ and tests/test_opus_054.gd. Never part of startup.

var n_free_target := 0       # _free_target calls (claims, hiring probes)
var n_free_target_us := 0    # wall time inside _free_target, including wants()
var n_wants := 0             # cells tested by a search
var n_work_changed := 0      # cells.cell_changed deliveries
var n_invalidate := 0        # _work_changed calls that erased a shared empty-yard answer
var n_rest := 0              # shared "yard empty" answers written
var n_route := 0             # route() calls
var n_route_us := 0
var n_found := 0             # _free_target calls that returned a cell
var n_cleaned := 0           # cell_cleaned emissions


func _init() -> void:
	cell_cleaned.connect(func(_c: int) -> void: n_cleaned += 1)


func reset_counts() -> void:
	n_free_target = 0
	n_free_target_us = 0
	n_wants = 0
	n_work_changed = 0
	n_invalidate = 0
	n_rest = 0
	n_route = 0
	n_route_us = 0
	n_found = 0
	n_cleaned = 0


func counts() -> Dictionary:
	return {"searches": n_free_target, "search_us": n_free_target_us, "wants": n_wants, "found": n_found,
		"cell_changed": n_work_changed, "invalidations": n_invalidate, "empty_written": n_rest,
		"routes": n_route, "route_us": n_route_us, "cleaned": n_cleaned}


func _free_target(from: int, hub: int, lim: float, role: String, zone: Dictionary = {}, avoid: Dictionary = {}, bank_goal: bool = false, assigning: bool = false) -> int:
	n_free_target += 1
	var t0 := Time.get_ticks_usec()
	var c := _target_impl(from, hub, lim, role, zone, avoid, bank_goal, assigning)
	n_free_target_us += Time.get_ticks_usec() - t0
	if c >= 0:
		n_found += 1
	return c


## The production search. fast_search_crew.gd swaps in the candidate.
func _target_impl(from: int, hub: int, lim: float, role: String, zone: Dictionary, avoid: Dictionary, bank_goal: bool, assigning: bool) -> int:
	return super._free_target(from, hub, lim, role, zone, avoid, bank_goal, assigning)


func wants(role: String, c: int) -> bool:
	n_wants += 1
	return super(role, c)


func _work_changed(c: int) -> void:
	n_work_changed += 1
	var before := _empty_marks()
	super(c)
	if _empty_marks() < before:
		n_invalidate += 1


func _rest_search(hub: int, role: String, lim: float) -> void:
	n_rest += 1
	super(hub, role, lim)


func route(from: int, to: int, role: String = "clean") -> PackedInt32Array:
	n_route += 1
	var t0 := Time.get_ticks_usec()
	var p := super(from, to, role)
	n_route_us += Time.get_ticks_usec() - t0
	return p


func _empty_marks() -> int:
	var k := 0
	for hub: Variant in _empty_work:
		k += (_empty_work[hub] as Dictionary).size()
	return k


## Order-stable digest of everything a search or completion can change.
func state_hash() -> int:
	var parts: Array = []
	for u: Dictionary in units:
		parts.append([u.name, u.role, u.hub, u.mode, u.job, u.bale, snappedf(float(u.hopper), 0.0001), unit_cell(u), (u.carry as Array).size(),
			snappedf(float(u.log.cells), 0.5), snappedf(float(u.log.junk), 0.001)])
	var claimed := _claimed.keys()
	claimed.sort()
	var b: Array = []
	for x: Dictionary in bales:
		b.append([x.id, x.cell, snappedf(float(x.value), 0.001), x.claimed])
	return hash([parts, claimed, b, cells.junk, cells.state, snappedf(cashed, 0.001)])
