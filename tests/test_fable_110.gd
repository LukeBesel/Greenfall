extends GutTest
## [F110] One urgent painted order behind Bellford's broken bridge against reachable ordinary work,
## on the real SphereCrew and the real Bellford ground (tools/fable/f110/bridge_probe.gd), and the
## prototype systems/fable/f110/bridge_recall.gd (not wired into the game).
## The sweep (432 runs) is tools/fable/f110/sweep.sh; its tables are in docs/fable/F110.md.

const Probe := preload("res://tools/fable/f110/bridge_probe.gd")
const Recall := preload("res://systems/fable/f110/bridge_recall.gd")

var _rows: Dictionary = {}


## west: -1 ordinary work everywhere on the near bank, 0 nothing else to do, n that many tiles.
func _run(policy: String, west: int, cleaners: int = 3, order_n: int = 4, repair_at: float = 300.0) -> Dictionary:
	var key: String = "%s/%d/%d/%d/%.0f" % [policy, west, cleaners, order_n, repair_at]
	if _rows.has(key):
		return _rows[key]
	var p := Probe.new()
	p.build(self, policy, 11)
	p.repair_at = repair_at
	p.lay_out(order_n, west, cleaners, 1)
	p.run(repair_at + 2400.0)
	var r: Dictionary = p.row()
	r["repairs_seen"] = p.policy.repairs_seen if p.policy else 0
	p.finish()
	_rows[key] = r
	return r


func test_while_the_bridge_is_down_the_crew_does_the_work_it_can_reach() -> void:
	for policy: String in ["head", "recall_all"]:
		var r: Dictionary = _run(policy, -1)
		assert_eq(int(r["broken_east_claims"]), 0, policy + ": nobody holds a tile across the river")
		assert_gt(float(r["broken_work_share"]), 0.85, policy + ": the cleaners work the near bank")
		assert_lt(float(r["broken_idle_share"]), 0.02, policy)
		assert_gt(float(r["order_done_s"]), 0.0, policy + ": and the order is finished after the repair")


func test_finding_a_busy_crew_turns_to_the_order_only_when_its_tiles_are_done() -> void:
	var head: Dictionary = _run("head", -1)
	assert_gt(float(head["first_claim_s"]), 60.0, "FINDING: the repaired bridge tells nobody; the first cleaner turns after its own tile")
	assert_eq(int(head["dropped_at_repair"]), 0)
	var all: Dictionary = _run("recall_all", -1)
	assert_lte(float(all["first_claim_s"]), 1.5, "prototype: on the order within two ticks of the repair")
	assert_lte(float(all["all_on_order_s"]), 1.5, "every cleaner the order needs")
	assert_lt(float(all["order_done_s"]), float(head["order_done_s"]) - 60.0, "and the order is finished sooner")
	assert_eq(int(all["repairs_seen"]), 1)
	assert_eq(int(all["recalls"]), 3, "three cleaners for four open tiles")
	var free: Dictionary = _run("recall_free", -1)
	assert_lte(float(free["first_claim_s"]), 1.5, "the gentler mode turns whoever had not started")
	assert_eq(int(free["interrupted_work"]), 0, "and never takes a cleaner off a tile it is working")
	assert_gt(int(all["interrupted_work"]), 0, "the first mode does, as a new painted order does today")
	assert_lt(float(free["order_done_s"]), float(head["order_done_s"]))


func test_one_tile_calls_one_cleaner() -> void:
	var r: Dictionary = _run("recall_all", -1, 3, 1)
	assert_eq(int(r["recalls"]), 1, "one open tile: one cleaner turns, the nearest")
	assert_lte(int(r["dropped_at_repair"]), 1, "the other two keep their tiles")
	assert_lte(float(r["first_claim_s"]), 1.5)
	assert_gt(float(r["order_done_s"]), 0.0)


func test_an_idle_crew_waits_without_searching_in_a_loop() -> void:
	var head: Dictionary = _run("head", 0)
	var park: Dictionary = _run("recall_all", 0)
	assert_eq(float(head["broken_idle_share"]), 1.0, "nothing to do on the near bank")
	var per_min := func(r: Dictionary) -> float: return float(r["broken_searches"]) / (3.0 * 300.0 / 60.0)
	assert_gt(float(per_min.call(head)), 60.0, "FINDING: each idle cleaner floods the region more than once a second (%.0f searches a minute)" % float(per_min.call(head)))
	assert_lt(float(per_min.call(park)), float(per_min.call(head)) / 6.0, "prototype: a tenth of that (%.0f a minute)" % float(per_min.call(park)))
	assert_lte(float(head["first_claim_s"]), 1.5, "an idle crew is quick already (it is polling)")
	assert_lte(float(park["first_claim_s"]), 1.5, "and just as quick when parked: the repair wakes it")
	assert_almost_eq(float(park["order_done_s"]), float(head["order_done_s"]), 2.0)
	assert_eq(int(park["broken_east_claims"]), 0)


func test_a_parked_cleaner_still_notices_new_work_and_new_paint() -> void:
	var p := Probe.new()
	p.build(self, "recall_all", 11)
	p.repair_at = 100000.0  # the bridge stays down
	p.lay_out(4, 1, 3, 0)
	var hidden: int = p.west_work[0]
	p.crew._skip[hidden] = 120.0  # nobody can see this tile until second 120
	while p.t < 119.0:
		p.tick()
	var cleaners: Array = p.crew.units.filter(func(u: Dictionary) -> bool: return str(u["role"]) == "clean")
	assert_true(cleaners.all(func(u: Dictionary) -> bool: return u.has("f110_until")), "all three are parked")
	assert_gt(p.policy.parked, 20, "and were parked again after each long retry")
	var took: float = -1.0
	while p.t < 140.0 and took < 0.0:
		p.tick()
		if p.crew.is_claimed(hidden):
			took = p.t - 120.0
	assert_between(took, 0.0, p.policy.park_s + 1.0, "near-bank work that appears is taken within one long retry (%.1f s)" % took)
	# New paint wakes everyone on the same tick.
	while p.t < 400.0 and p.crew.cells.is_dirty(hidden):
		p.tick()
	while p.t < 430.0:
		p.tick()
	var east: Array[int] = p.fx.bank_cells(true)
	p.crew.set_zone_cell("clean", east[10], true)
	p.tick()
	p.tick()
	assert_true(cleaners.all(func(u: Dictionary) -> bool: return not u.has("f110_until") or p.crew._t - (float(u["f110_until"]) - p.policy.park_s) < 1.5),
		"every cleaner searched again right after the brush stroke")
	p.finish()


func test_continue_keeps_nothing_and_needs_nothing() -> void:
	# A Continue after the repair: the prototype starts on a fixed bridge and does nothing.
	var p := Probe.new()
	p.build(self, "head", 11)
	p.repair_at = 50.0
	p.lay_out(4, -1, 3, 1)
	while p.t < 60.0:
		p.tick()
	var late: Recall = Recall.new().attach(p.crew) as Recall
	for i: int in 20:
		p.crew.tick(0.5)
		late.after_tick()
	assert_eq(late.repairs_seen, 0)
	assert_eq(late.recalls, 0)
	p.finish()
	# A Continue while the bridge is down (a new object, as after a load), then the repair.
	var q := Probe.new()
	q.build(self, "head", 11)
	q.repair_at = 300.0
	q.lay_out(4, -1, 3, 1)
	while q.t < 200.0:
		q.tick()
	q.policy = Recall.new().attach(q.crew) as Recall
	q.run(2700.0)
	assert_eq(q.policy.repairs_seen, 1)
	assert_lte(q.first_claim_s, 1.5)
	assert_gt(q.order_done_s, 0.0)
	q.finish()
