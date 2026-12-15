extends GutTest
## F080: a working crew saved and reloaded at every change of a crew record, across two save
## generations. Real SphereCrew, real to_dict()/from_dict() through JSON; no game file changed.
## Simulated robots on a bare globe, not a played session.

const Replay := preload("res://tools/fable/f080/interrupt_replay.gd")

var _cur: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_stats = GameState.stats.duplicate(true)
	GameState.currencies["cubes"] = BigNum.from_float(0.0)


func after_each() -> void:
	GameState.currencies = _cur
	GameState.stats = _stats


func _mean(rows: Array, key: String) -> float:
	var t := 0.0
	for r: Dictionary in rows:
		t += float(r[key])
	return t / maxf(rows.size(), 1.0)


func _check_sweep(label: String, gaps: Array, cfg: Dictionary) -> Dictionary:
	var s: Dictionary = Replay.sweep(self, gaps, cfg)
	var base: Dictionary = s.base
	var worst_taken := 0.0
	var sold_min := 0.0
	var sold_max := 0.0
	for r: Dictionary in s.rows:
		worst_taken = minf(worst_taken, r.d_taken)
		sold_min = minf(sold_min, r.d_sold)
		sold_max = maxf(sold_max, r.d_sold)
	gut.p("[f080] %s: %d record changes, %d interruption points, %d runs, %d loads, %d faults" % [
		label, base.transitions.size(), s.points.size(), s.runs, s.loads, s.faults.size()])
	gut.p("[f080] %s: uninterrupted scooped %.2f cubes of junk, sold %.2f; interrupted scooped %+.2f on average (worst %+.2f), sold %+.2f on average (%+.2f to %+.2f)" % [
		label, base.end.taken, base.end.sold, _mean(s.rows, "d_taken"), worst_taken, _mean(s.rows, "d_sold"), sold_min, sold_max])
	gut.p("[f080] %s: largest change of ground junk across a load %.7f cubes (32-bit storage)" % [label, s.ground_rounding])
	for f: String in s.faults.slice(0, 10):
		gut.p("[f080]   FAULT %s" % f)
	assert_eq(s.faults.size(), 0, "%s: nothing created or lost at any load or by the end" % label)
	assert_gt(s.points.size(), 40, "the run has record changes to interrupt")
	assert_gt(float(base.end.sold), 0.0, "bales were pressed, hauled and sold in the run")
	assert_almost_eq(float(base.end.gap), 0.0, 1e-6, "uninterrupted: scooped junk is all accounted for")
	# What an interruption costs: robots restart from idle. Bounded, and never a gain in junk.
	assert_lt(_mean(s.rows, "d_taken"), 0.0, "a reload costs a little scooping time")
	assert_gt(worst_taken, -0.04 * float(base.end.taken), "never more than 4% of the run's scooping for two reloads")
	return s


func test_nothing_is_created_or_lost_at_any_record_change() -> void:
	var s: Dictionary = _check_sweep("2 Scoopies, 1 Haul Bug", [1, 10, 40], {})
	# Every kind of change the crew makes was interrupted, on the step and the step before.
	var kinds: Dictionary = {}
	for r: Dictionary in s.rows:
		for k: String in r.kinds:
			kinds[k] = true
	for must: String in ["idle:0 > go:0", "go:0 > work:0", "work:0 > idle:0", "idle:0 > to_bale:0", "to_bale:0 > idle:1",
			"idle:1 > to_depot:1", "to_depot:1 > idle:0", "bale list", "before bale list", "before to_depot:2 > idle:0"]:
		assert_true(kinds.has(must), "interrupted at: %s" % must)


func test_a_larger_crew_holds_the_same_ledger() -> void:
	_check_sweep("3 Scoopies, 2 Haul Bugs", [3], {"scoopies": 3, "drivers": 2, "seed": 2, "band": 3})


## Going back to the older of two saves gives exactly the run that loaded it once: nothing of the
## abandoned newer generation (wallet, pressed-bale count, bale ids, claims) leaks into it.
func test_loading_the_older_generation_replays_exactly() -> void:
	var base: Dictionary = Replay.baseline(self)
	var points: Dictionary = {}
	for t: Dictionary in base.transitions:
		points[int(t.step)] = true
	var checked := 0
	var differ: Array = []
	for at: int in points:
		if at >= 440:
			continue
		GameState.currencies["cubes"] = BigNum.from_float(0.0)
		GameState.stats["robot_bales"] = 0.0
		var once: Dictionary = Replay.interrupted(self, at, 0)
		GameState.currencies["cubes"] = BigNum.from_float(0.0)
		GameState.stats["robot_bales"] = 0.0
		var back: Dictionary = Replay.interrupted(self, at, 25, {}, true)
		checked += 1
		if Replay.fingerprint(once.end) != Replay.fingerprint(back.end) or once.end.wallet != back.end.wallet or once.end.stat_bales != back.end.stat_bales:
			differ.append(at)
		var faults: Array[String] = Replay.load_faults(back.loads[1].before, back.loads[1].after)
		if not faults.is_empty():
			differ.append("%d: %s" % [at, faults[0]])
	gut.p("[f080] rollback to the older save at %d record changes: %d differ from loading it once" % [checked, differ.size()])
	assert_gt(checked, 30)
	assert_eq(differ, [], "the older generation continues the same way every time")


func test_the_checks_catch_a_duplicated_bale_and_a_lost_worker() -> void:
	var c: Dictionary = Replay.config()
	seed(5)
	var w: Dictionary = Replay.build(self, c)
	Replay.step(w, 130)
	var before: Dictionary = Replay.ledger(w)
	assert_gt(int(before.cargo_count) + int(before.bale_count), 0, "something is in flight at this step")
	var saved: Dictionary = Replay.save(w, 130)
	Replay.drop(w)
	# A reader that brought a carried bale back as a waiting one too, and dropped a robot.
	var bad: Dictionary = saved.duplicate(true)
	(bad.crew.bales as Array).append({"cell": 100, "value": 5.0, "units": 11.0})
	(bad.crew.robots as Array).pop_back()
	w = Replay.restore(self, c, bad)
	var faults: Array[String] = Replay.load_faults(before, Replay.ledger(w))
	Replay.drop(w)
	var text := "\n".join(faults)
	assert_string_contains(text, "workers")
	assert_string_contains(text, "bale_count")
	assert_string_contains(text, "scooped junk and what is held differ")
