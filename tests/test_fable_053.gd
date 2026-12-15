extends GutTest
## [F053] One worker's order as a reversible transaction (systems/fable/f053/order_txn.gd),
## against a real SphereCrew. docs/fable/F053.md.

const OrderTxn := preload("res://systems/fable/f053/order_txn.gd")

var _g5: SphereGrid
var _t5: SphereTerrain


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func _world(lumi_cell: int = 100) -> Dictionary:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g5.centers[lumi_cell])
	crew.focus = lumi
	return {"cells": cells, "surface": surface, "crew": crew, "lumi": lumi}


func _run(crew: SphereCrew, seconds: float, dt: float = 0.1) -> void:
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)


## A cell `rings` out from the hub with a lake all round it: wanted, and out of reach.
func _island(cells: SphereCells, rings: int = 4, pick: int = 50) -> int:
	var at: int = _g5.cells_around(100, rings)[pick]
	for c: int in _g5.neighbors(at):
		cells.set_state(c, 5)
	return at


func _working(crew: SphereCrew, type_id: String = "scoopie", cell: int = -1) -> Dictionary:
	var u: Dictionary = crew.spawn(type_id, 0, cell if cell >= 0 else _g5.cells_around(100, 1)[1])
	for i: int in 400:
		_run(crew, 0.1)
		if int(u["job"]) >= 0 and str(u["mode"]) in ["go", "work"]:
			return u
	return u


# --- The defect, with the crew's own call ------------------------------------------------------

func test_raw_order_to_an_unreachable_cell_loses_the_job_in_hand() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var u: Dictionary = _working(crew)
	var job: int = int(u["job"])
	var far: int = _g5.cell_at(-_g5.centers[100])  # the other side of the planet: no route is found
	assert_gt(job, -1, "the worker took a job by himself")
	assert_true(crew.is_claimed(job))
	assert_true(crew.wants("clean", far))
	assert_eq(crew.route(crew.unit_cell(u), far, "clean").size(), 0)
	crew.order(u, far)
	assert_eq(int(u["job"]), -1, "today: the job in hand is gone")
	assert_eq(str(u["mode"]), "idle")
	assert_false(crew.is_claimed(job), "and its claim with it")
	gut.p("[F053] raw order to a cell with no route: job %d dropped, worker idle '%s'" % [job, str(u["idle"])])


func test_a_route_to_an_island_ends_on_the_shore_instead() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var island: int = _island(w["cells"])
	var u: Dictionary = _working(crew)
	var way: PackedInt32Array = crew.route(crew.unit_cell(u), island, "clean")
	assert_gt(way.size(), 0, "the crew does return a way")
	assert_ne(way[way.size() - 1], island, "but it ends on another cell")
	assert_eq(OrderTxn.check(crew, int(u["slot"]), island), OrderTxn.R_UNREACHABLE)


func test_raw_order_takes_a_claim_from_under_another_worker() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var a: Dictionary = _working(crew)
	var b: Dictionary = _working(crew, "scoopie", _g5.cells_around(100, 1)[4])
	var job: int = int(a["job"])
	assert_ne(int(b["job"]), job)
	crew.order(b, job)
	assert_eq(int(a["job"]), job)
	assert_eq(int(b["job"]), job, "today: two workers on one cell")
	assert_eq((OrderTxn.audit(crew)["double_jobs"] as Array).size(), 1)


# --- The transaction ---------------------------------------------------------------------------

func test_an_unreachable_order_changes_nothing_at_all() -> void:
	var runs: int = 0
	for far_worker: bool in [false, true]:
		for target_kind: String in ["island", "no route"]:
			var w: Dictionary = _world(100 if not far_worker else _g5.cell_at(-_g5.centers[100]))
			var crew: SphereCrew = w["crew"]
			var u: Dictionary = _working(crew)
			var target: int = _island(w["cells"]) if target_kind == "island" else _g5.cell_at(-_g5.centers[100])
			assert_eq(crew.is_near(u), not far_worker, "a real bot, then a far record")
			var job: int = int(u["job"])
			assert_gt(job, -1)
			var before: String = OrderTxn.fingerprint(crew)
			var txn: Dictionary = OrderTxn.place(crew, int(u["slot"]), target)
			assert_false(txn["ok"])
			assert_eq(txn["reason"], OrderTxn.R_UNREACHABLE, target_kind)
			assert_eq(OrderTxn.fingerprint(crew), before, "job, mode, progress, route and claims as they were")
			assert_eq(int(u["job"]), job)
			assert_eq(OrderTxn.undo(crew, txn)["ok"], false, "nothing to undo")
			assert_eq(OrderTxn.fingerprint(crew), before)
			# And he finishes the job he kept.
			var left: float = (w["cells"] as SphereCells).junk[job]
			_run(crew, 25.0)
			assert_lt((w["cells"] as SphereCells).junk[job], left, "the kept job goes on")
			runs += 1
	gut.p("[F053] %d unreachable orders (bot and far record, island and no route): crew unchanged, job kept and worked" % runs)


func test_every_refusal_names_its_reason_and_changes_nothing() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var a: Dictionary = _working(crew)
	var b: Dictionary = _working(crew, "scoopie", _g5.cells_around(100, 1)[4])
	var clean_cell: int = _g5.cells_around(100, 3)[20]
	cells.set_junk(clean_cell, 0.0)
	cells.set_state(clean_cell, 1)
	var before: String = OrderTxn.fingerprint(crew)
	var cases: Dictionary = {
		OrderTxn.R_NO_WORKER: [77, _g5.cells_around(100, 2)[9]],
		OrderTxn.R_OFF_GRID: [int(a["slot"]), -3],
		OrderTxn.R_SAME: [int(a["slot"]), int(a["job"])],
		OrderTxn.R_CLAIMED: [int(b["slot"]), int(a["job"])],
		OrderTxn.R_NO_WORK: [int(a["slot"]), clean_cell],
	}
	for reason: String in cases:
		var txn: Dictionary = OrderTxn.place(crew, int(cases[reason][0]), int(cases[reason][1]))
		assert_false(txn["ok"], reason)
		assert_eq(txn["reason"], reason)
		assert_eq(OrderTxn.fingerprint(crew), before, "%s changed nothing" % reason)
	assert_eq(OrderTxn.place(crew, int(a["slot"]), _g5.cell_count())["reason"], OrderTxn.R_OFF_GRID)
	a["mode"] = "refill"
	assert_eq(OrderTxn.check(crew, int(a["slot"]), _g5.cells_around(100, 2)[9]), OrderTxn.R_BUSY)


func test_a_placed_order_undoes_to_the_job_in_hand_once() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var u: Dictionary = _working(crew)
	var job: int = int(u["job"])
	var target: int = _g5.cells_around(100, 3)[22]
	var txn: Dictionary = OrderTxn.place(crew, int(u["slot"]), target)
	assert_true(txn["ok"], str(txn["reason"]))
	assert_eq(int(u["job"]), target)
	assert_true(crew.is_claimed(target))
	assert_false(crew.is_claimed(job), "the old claim is free while he is away")
	_run(crew, 1.0)
	var back: Dictionary = OrderTxn.undo(crew, txn)
	assert_true(back["ok"])
	assert_eq(back["back_on"], job)
	assert_eq(int(u["job"]), job)
	assert_true(crew.is_claimed(job))
	assert_false(crew.is_claimed(target), "the cancelled target is free again")
	var audit: Dictionary = OrderTxn.audit(crew)
	assert_eq(audit["orphan_claims"], [] as Array[int])
	assert_eq(audit["double_jobs"], [] as Array[int])
	var after: String = OrderTxn.fingerprint(crew)
	assert_eq(OrderTxn.undo(crew, txn)["reason"], OrderTxn.R_ALREADY)
	assert_eq(OrderTxn.fingerprint(crew), after, "a second undo does nothing")
	var left: float = (w["cells"] as SphereCells).junk[job]
	_run(crew, 30.0)
	assert_lt((w["cells"] as SphereCells).junk[job], left, "he went back and worked it")


func test_undo_on_the_spot_keeps_the_progress_already_made() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var u: Dictionary = _working(crew)
	for i: int in 600:
		if str(u["mode"]) == "work" and float(u["work_t"]) > 0.3:
			break
		_run(crew, 0.1)
	assert_eq(str(u["mode"]), "work")
	var job: int = int(u["job"])
	var done_t: float = float(u["work_t"])
	var txn: Dictionary = OrderTxn.place(crew, int(u["slot"]), _g5.cells_around(100, 3)[22])
	assert_true(txn["ok"])
	var back: Dictionary = OrderTxn.undo(crew, txn)
	assert_eq(back["back_on"], job)
	assert_eq(str(u["mode"]), "work", "still on the cell: no walk back, no restart")
	assert_eq(float(u["work_t"]), done_t)


func test_undo_does_not_restore_a_job_that_is_done_or_taken() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	# Done in the meantime.
	var a: Dictionary = _working(crew)
	var job: int = int(a["job"])
	var txn: Dictionary = OrderTxn.place(crew, int(a["slot"]), _g5.cells_around(100, 3)[22])
	assert_true(txn["ok"])
	cells.set_junk(job, 0.0)
	cells.set_state(job, 1)
	var back: Dictionary = OrderTxn.undo(crew, txn)
	assert_true(back["ok"])
	assert_eq(back["back_on"], -1, "left free: the crew's own dispatch finds him work")
	assert_false(crew.is_claimed(job))
	assert_eq(OrderTxn.audit(crew)["orphan_claims"], [] as Array[int])
	# Taken in the meantime.
	var b: Dictionary = _working(crew, "scoopie", _g5.cells_around(100, 1)[4])
	var b_job: int = int(b["job"])
	var txn_b: Dictionary = OrderTxn.place(crew, int(b["slot"]), _g5.cells_around(100, 3)[30])
	assert_true(txn_b["ok"], str(txn_b["reason"]))
	var taken: Dictionary = OrderTxn.place(crew, int(a["slot"]), b_job)
	assert_true(taken["ok"], str(taken["reason"]))
	var back_b: Dictionary = OrderTxn.undo(crew, txn_b)
	assert_eq(back_b["back_on"], -1)
	assert_eq(int(a["job"]), b_job, "the other worker keeps it")
	assert_eq(OrderTxn.audit(crew)["double_jobs"], [] as Array[int])
	# Finished the ordered job before the undo: nothing to pull him off.
	var c: Dictionary = _working(crew, "scoopie", _g5.cells_around(100, 1)[5])
	var txn_c: Dictionary = OrderTxn.place(crew, int(c["slot"]), _g5.cells_around(100, 2)[11])
	assert_true(txn_c["ok"], str(txn_c["reason"]))
	crew._drop_job(c)
	assert_eq(OrderTxn.undo(crew, txn_c)["reason"], OrderTxn.R_SUPERSEDED)
	# Sold.
	var txn_d: Dictionary = OrderTxn.place(crew, int(a["slot"]), _g5.cells_around(100, 3)[33])
	assert_true(txn_d["ok"], str(txn_d["reason"]))
	crew._drop_job(a)
	crew.units.erase(a)
	assert_eq(OrderTxn.undo(crew, txn_d)["reason"], OrderTxn.R_NO_WORKER)


func test_workers_are_told_apart_by_slot_not_by_name_or_dot() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var spot: int = _g5.cells_around(100, 1)[2]
	var twins: Array[Dictionary] = []
	for i: int in 3:
		twins.append(crew.spawn("scoopie", 0, spot, -1, "Pip"))
	assert_eq(str(twins[0]["name"]), str(twins[2]["name"]), "three workers, one name")
	var slots: Array = [int(twins[2]["slot"]), int(twins[0]["slot"]), int(twins[1]["slot"]), int(twins[0]["slot"])]
	# One dot, three clicks: each worker once, in roster order, then round again.
	assert_eq(OrderTxn.pick(slots, 0), int(twins[0]["slot"]))
	assert_eq(OrderTxn.pick(slots, 1), int(twins[1]["slot"]))
	assert_eq(OrderTxn.pick(slots, 2), int(twins[2]["slot"]))
	assert_eq(OrderTxn.pick(slots, 3), int(twins[0]["slot"]))
	assert_eq(OrderTxn.pick(slots, -1), int(twins[2]["slot"]))
	assert_eq(OrderTxn.pick([], 0), -1)
	var t1: int = _g5.cells_around(100, 3)[22]
	var t2: int = _g5.cells_around(100, 3)[30]
	var txn1: Dictionary = OrderTxn.place(crew, int(twins[1]["slot"]), t1)
	var txn2: Dictionary = OrderTxn.place(crew, int(twins[2]["slot"]), t2)
	assert_true(txn1["ok"] and txn2["ok"])
	assert_eq(int(twins[1]["job"]), t1)
	assert_eq(int(twins[2]["job"]), t2)
	assert_eq(int(twins[0]["job"]), -1, "the first twin was not touched")
	# The claim table holds names; a same-named worker must still read as "another worker".
	assert_eq(OrderTxn.check(crew, int(twins[0]["slot"]), t1), OrderTxn.R_CLAIMED)
	assert_true(OrderTxn.undo(crew, txn1)["ok"])
	assert_eq(int(twins[2]["job"]), t2, "undoing one twin's order leaves the other's")
	assert_true(crew.is_claimed(t2))
	assert_false(crew.is_claimed(t1))


func test_random_orders_and_undos_keep_every_claim_owned_once() -> void:
	var placed: int = 0
	var refused: Dictionary = {}
	var undone: int = 0
	var steps: int = 0
	for seed_n: int in 6:
		var r := RandomNumberGenerator.new()
		r.seed = 5300 + seed_n
		var w: Dictionary = _world()
		var crew: SphereCrew = w["crew"]
		var cells: SphereCells = w["cells"]
		var island: int = _island(cells, 4, 10 + seed_n)
		var ring: PackedInt32Array = _g5.cells_around(100, 4)
		for i: int in 5:
			crew.spawn("scoopie", 0, ring[1 + i])
		crew.spawn("scoopie", 0, _g5.cell_at(-_g5.centers[100]))  # a far record
		var open: Array[Dictionary] = []
		for step: int in 120:
			_run(crew, r.randf_range(0.1, 1.5))
			var slot: int = r.randi_range(0, crew.robots().size())  # one past the end: no such worker
			var roll: float = r.randf()
			if roll < 0.55:
				var cell: int = island if r.randf() < 0.15 else ring[r.randi() % ring.size()]
				var before: String = OrderTxn.fingerprint(crew)
				var txn: Dictionary = OrderTxn.place(crew, slot, cell)
				if bool(txn["ok"]):
					placed += 1
					open.append(txn)
				else:
					refused[txn["reason"]] = int(refused.get(txn["reason"], 0)) + 1
					if OrderTxn.fingerprint(crew) != before:
						fail_test("seed %d step %d: a refused order (%s) changed the crew" % [5300 + seed_n, step, txn["reason"]])
						return
			elif not open.is_empty():
				var back: Dictionary = OrderTxn.undo(crew, open.pop_at(r.randi() % open.size()))
				undone += 1 if bool(back["ok"]) else 0
			var audit: Dictionary = OrderTxn.audit(crew)
			if not (audit["orphan_claims"] as Array).is_empty() or not (audit["double_jobs"] as Array).is_empty():
				fail_test("seed %d step %d: %s" % [5300 + seed_n, step, str(audit)])
				return
			steps += 1
	assert_gt(placed, 100)
	assert_gt(undone, 30)
	assert_true(refused.has(OrderTxn.R_UNREACHABLE) and refused.has(OrderTxn.R_CLAIMED) and refused.has(OrderTxn.R_NO_WORKER))
	gut.p("[F053] %d steps: %d placed, %d undone, refused %s; every claim owned once throughout" % [steps, placed, undone, str(refused)])
