extends GutTest
## O048: change a robot's goal at the exact tick it is mid-haul, mid-search or mid-work and check
## cargo, Parts, reservations and goals with independent ledgers (tools/opus/o048/goal_probe.gd).
## Production code is unchanged; these are far-record crews on a seeded grid (fixtures, not a
## played game). "Mid-charge" and "mid-repair" have no robot state on 6762a034: see docs/opus/O048.md.

const Probe := preload("res://tools/opus/o048/goal_probe.gd")
const Measure := preload("res://tools/opus/o048/measure.gd")

var _g: SphereGrid


func before_all() -> void:
	_g = Probe.new_grid()


func _probe(team: Array, run_seed: int = 5) -> Probe:
	var p := Probe.new()
	add_child_autofree(p.build(_g, run_seed, team))
	return p


## Steps until some robot is in `state`; returns it ({} after `limit` s).
func _until(p: Probe, state: String, limit: float = 900.0) -> Dictionary:
	while p.t < limit:
		var u := p._pick(state, RandomNumberGenerator.new())
		if not u.is_empty():
			return u
		p.step_once()
	return {}


func _steps(p: Probe, seconds: float) -> void:
	var end := p.t + seconds
	while p.t < end:
		p.step_once()


func _named(p: Probe, n: String) -> Dictionary:
	for u: Dictionary in p.crew.units:
		if str(u.name) == n:
			return u
	return {}


func _carry_value(u: Dictionary) -> float:
	var v := 0.0
	for x: float in u.carry:
		v += x
	return v


func _no_faults(p: Probe, what: String) -> void:
	assert_eq(p.faults, [] as Array[String], what + ": ledgers V/U/R hold")


const HAULERS := [["scoopie", 3, "clean"], ["scoopie", 3, "clean"], ["haulbug", 0, "haul"]]


func test_lumi_takes_the_bale_a_hauler_is_driving_to() -> void:
	var p := _probe(HAULERS)
	var u := _until(p, "to_bale")
	assert_false(u.is_empty(), "a Haul Bug sets off for a bale")
	var id := int(u.bale)
	p._apply(u, {"goal": "lumi_bale", "r": 1})
	assert_eq(p.crew._bale_index(id), -1, "the bale is gone")
	assert_true(int(u.bale) != id, "the driver no longer holds it")
	assert_true(str(u.mode) != "to_bale" or int(u.bale) >= 0, "it is not driving to nothing")
	var paid := p.paid_raw
	_steps(p, 400.0)
	assert_gt(p.paid_raw, paid, "hauling goes on")
	_no_faults(p, "lumi takes the target bale")


func test_a_loaded_fork_survives_a_save_mid_haul_and_sells_once() -> void:
	var p := _probe(HAULERS)
	var u := _until(p, "to_depot")
	assert_false(u.is_empty(), "a loaded Haul Bug heads for the scale")
	var who := str(u.name)
	var load_v := _carry_value(u)
	var paid := p.paid_raw
	p._apply(u, {"goal": "reload", "r": 1})
	var back := _named(p, who)
	assert_almost_eq(_carry_value(back), load_v, 1e-4, "the load is restored on the fork")
	while p.t < 900.0 and not (back.carry as Array).is_empty():
		p.step_once()
	assert_true((back.carry as Array).is_empty(), "the restored load is delivered")
	assert_true(p.paid_raw - paid >= load_v - 1e-4, "and paid")
	_no_faults(p, "reload mid-haul")


func test_a_loaded_fork_moved_to_another_yard_sells_there_once() -> void:
	var p := _probe(HAULERS)
	var u := _until(p, "to_depot")
	assert_false(u.is_empty(), "a loaded Haul Bug heads for the scale")
	var load_v := _carry_value(u)
	var at_hub2 := [0.0]
	p.crew.hub_bale_cashed.connect(func(h: int, v: float) -> void:
		if h == p.hub2:
			at_hub2[0] += v / Hub.trade_mult())
	p._apply(u, {"goal": "transfer", "r": 1})
	assert_eq(int(u.hub), p.hub2)
	assert_almost_eq(_carry_value(u), load_v, 1e-4, "the transfer keeps the cargo")
	while p.t < 1500.0 and not (u.carry as Array).is_empty():
		p.step_once()
	assert_true((u.carry as Array).is_empty(), "delivered at the new yard")
	assert_true(at_hub2[0] >= load_v - 1e-4, "sold at the new yard's scale")
	_no_faults(p, "transfer mid-haul")


func test_a_call_mid_work_keeps_the_hopper_and_the_partial_hex() -> void:
	var p := _probe([["scoopie", 0, "clean"], ["haulbug", 0, "haul"]])
	var u := _until(p, "work")
	assert_false(u.is_empty(), "a cleaner is part way through a hex")
	var cell := int(u.job)
	var hopper := float(u.hopper)
	var left := p.crew.junk_left(cell)
	p._apply(u, {"goal": "paint_far", "r": 7})
	p.step_once()
	assert_true(int(u.job) != cell, "the call takes it off its hex at once")
	assert_false(p.crew.is_claimed(cell), "and frees the claim")
	assert_true(float(u.hopper) >= hopper, "the hopper is kept")
	assert_almost_eq(p.crew.junk_left(cell), left, 1e-4, "the partial hex keeps its progress")
	# Nothing returns to the half-done hex on purpose: it waits for the nearest-first search
	# (docs/opus/O048.md, observation 2). Its progress must never be lost meanwhile.
	var lowest := left
	var t0 := p.t
	while p.t < t0 + 1500.0 and p.crew.cells.is_dirty(cell):
		p.step_once()
		var now := p.crew.junk_left(cell)
		if now > lowest + 1e-4:
			fail_test("progress on the interrupted hex was lost at t=%.2f: %.4f -> %.4f" % [p.t, lowest, now])
			break
		lowest = minf(lowest, now)
	assert_true(lowest <= left + 1e-4, "progress on the interrupted hex is kept")
	gut.p("[o048] interrupted hex %d: %s after %.1f s" % [cell, "finished" if not p.crew.cells.is_dirty(cell) else "still waiting", p.t - t0])
	_no_faults(p, "call mid-work")


func test_parts_are_paid_once_per_searched_hex_through_goal_changes() -> void:
	var p := _probe([["scoopie", 1, "clean"], ["finder", 0, ""], ["haulbug", 0, "haul"]], 11)
	var paid := [0.0]
	var start: float = GameState.get_currency("parts").to_float()
	var searched0: int = p.crew.searched.size()
	for goal: String in ["lumi_job", "reload", "paint_here", "transfer", "count"]:
		var u := _until(p, "find", p.t + 600.0)
		assert_false(u.is_empty(), "the finder is mid-search before " + goal)
		p._apply(u, {"goal": goal, "r": 3})
		_steps(p, 40.0)
	var per: float = 2.0 * (1 + mini(5, Hub.far_restored()))
	var got: float = GameState.get_currency("parts").to_float() - start
	paid[0] = (p.crew.searched.size() - searched0) * per
	assert_gt(p.crew.searched.size(), searched0, "the finder finished searches")
	assert_almost_eq(got, paid[0], 1e-3, "Parts == hexes searched x yield (no double pay)")
	_no_faults(p, "finder goal changes")


func test_the_ledgers_catch_injected_faults() -> void:
	var p := _probe(HAULERS)
	var u := _until(p, "to_depot")
	(u.carry as Array).pop_back()  # a bale vanishes off the fork
	p.step_once()
	assert_true(p.fault_kinds.has("V"), "V sees lost cargo")
	var sc: Dictionary = p.crew.units[0]
	sc["hopper"] = float(sc["hopper"]) + 5.0  # junk from nowhere
	p.step_once()
	assert_true(p.fault_kinds.has("U"), "U sees duplicated junk")
	var c: int = _g.cells_around(Probe.HUB, 3)[-1]
	p.crew._claimed[c] = "ghost"
	_steps(p, 3.0)
	assert_true(p.fault_kinds.has("orphan_claim"), "R sees an orphan hex claim")
	if not p.crew.bales.is_empty():
		p.crew.bales[0].claimed = "ghost"
		_steps(p, 3.0)
		assert_true(p.fault_kinds.has("stale_bale_claim"), "R sees a stale bale claim")


func test_seeded_goal_changes_hold_every_ledger() -> void:
	for s: int in [3, 9, 27]:
		var p := Measure.one(_g, s, 16, 600.0, 900.0, self, Probe.STATES, Probe.GOALS)
		assert_gt(p.applied.size(), 3, "seed %d applied changes" % s)
		_no_faults(p, "seed %d" % s)
		assert_lt(p.max_goal_starve, 120.0, "seed %d: no painted goal waits on a free cleaner for long" % s)
		p.crew.queue_free()
		await get_tree().process_frame
