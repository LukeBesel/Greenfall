extends GutTest
## O106 (Opus 5.5, base 6762a034): the dedicated Parts Finder, ordinary cleaners and Lumi race
## for the very same junk block. Real SphereCrew (finder + scoopie work loops, claims, save
## round-trip) and real SliceOrbit.on_hex_clean (the crew's cell_cleaned wiring of
## planet/orbit/orbit_crews.gd, by_lumi defaulted false) and real HexSalvage.
## Fixture parts: the crew runs on the headless test world of tests/test_crew_v6.gd (field = null,
## visuals off, so robots use the far "work_cell" path, not visible pieces), and Lumi's clear of a
## block is the two production steps of SliceOrbit.collect_piece's became_clean branch
## (cells junk -> 0 as OrbitPlanet.write_cell does, then on_hex_clean(hid, false, report, true)).
## Ledgers are independent of the wallet: finder = 2 Parts per newly searched block (no far bases
## woken), Lumi = HexSalvage report["parts"], crew = report["parts"] of the crew's own calls.

const HUB := 100
const FINDER_YIELD := 2.0  # 2 x (1 + far_restored()), far_restored() == 0 in this fixture
const SEARCH_S := 15.0  # sphere_crew.gd _work: a block is searched after 15 s at work_rate 1

var _g: SphereGrid
var _t: SphereTerrain
var _saved: Array = []
var _crew_reports: Array[Dictionary] = []


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_saved = [GameState.currencies, GameState.orbit, GameState.stats.duplicate(true), GameState.flags, PlanetCfg.current]
	GameState.currencies = {}
	GameState.orbit = {"hexes_paid": {}}
	GameState.stats = {"hexes_cleaned": 0.0, "hubs_woken": 0.0}
	PlanetCfg.current = "verdance"
	_crew_reports.clear()


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.orbit = _saved[1]
	GameState.stats = _saved[2]
	GameState.flags = _saved[3]
	PlanetCfg.current = _saved[4]


func _world() -> Dictionary:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[HUB])
	crew.focus = lumi
	# The payout side: a real SliceOrbit over the same cells.
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = autofree(Node3D.new())
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.cells = cells
	orbit.globe.field = SphereField.new(_g, _t, cells, 17)
	# orbit_crews.gd: crew.cell_cleaned -> so.on_hex_clean(c, not near, work_log(c)) (by_lumi false).
	crew.cell_cleaned.connect(func(c: int) -> void:
		var rep := {"bonus": 0.0, "parts": 0, "cell": c}
		orbit.on_hex_clean(c, true, rep)
		_crew_reports.append(rep))
	return {"cells": cells, "crew": crew, "orbit": orbit, "lumi": lumi}


func _run(crew: SphereCrew, seconds: float, dt: float = 0.1, each: Callable = Callable()) -> void:
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)
		if each.is_valid() and each.call(float(i + 1) * dt) == true:
			return


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


## Lumi clears block c (SliceOrbit.collect_piece's became_clean branch). Returns the report.
func _lumi_clears(w: Dictionary, c: int) -> Dictionary:
	(w.cells as SphereCells).set_junk(c, 0.0)
	var rep := {"bonus": 0.0, "parts": 0}
	(w.orbit as SliceOrbit).on_hex_clean(c, false, rep, true)
	return rep


func _crew_parts() -> int:
	var n := 0
	for r: Dictionary in _crew_reports:
		n += int(r.parts)
	return n


## The nearest dirty block to the hub that both a finder and a cleaner can be ordered to.
func _target(crew: SphereCrew) -> int:
	for c: int in _g.cells_around(HUB, 3):
		if c != HUB and crew.cells.is_dirty(c) and crew.wants("find", c):
			return c
	return -1


## Order the finder first (it never claims), then the cleaner onto the same block after `delay`.
## Returns the finder, the cleaner and the target block.
func _race(w: Dictionary, delay: float) -> Dictionary:
	var crew: SphereCrew = w.crew
	var f := crew.spawn("finder", 0, HUB, HUB)
	var s := crew.spawn("scoopie", 0, HUB, HUB)
	var c := _target(crew)
	crew.order(f, c)
	assert_eq(int(f.job), c, "the finder takes the order")
	assert_false(crew.is_claimed(c), "a finder never claims a block")
	if delay > 0.0:
		# Park the cleaner: it may not pick c by itself before the order.
		s["mode"] = "idle"
		crew._claimed[c] = "hold"  # keeps the cleaner's own search off c until the order
		_run(crew, delay)
		crew.release(c)
	crew.order(s, c)
	return {"f": f, "s": s, "c": c}


## Race the finder against an ordinary cleaner over one block, at several head starts.
## Whoever wins, Parts come only from the finder, junk only goes into the cleaner's hopper.
func test_finder_and_cleaner_race_for_one_block(delay: float = use_parameters([0.0, 4.0, 10.0, 14.0, 15.5, 20.0])) -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var r := _race(w, delay)
	var c: int = r.c
	assert_eq(int(r.s.job), c, "the cleaner is ordered onto the same block")
	var finder_cleaned := 0.0
	var trace: Array[String] = []
	var junk_before := (w.cells as SphereCells).junk.duplicate()
	var finder_job_was := c
	var st := {"swc": -1}
	var ends := {"t": -1.0}
	_run(crew, 900.0, 0.1, func(t: float) -> bool:
		if int(st.swc) < 0 and not crew.cells.is_dirty(c):
			st.swc = 1 if crew.searched.has(c) else 0
			trace.append("t=%.1f block clean (searched=%s, finder mode=%s job=%d work_t=%.1f)" % [t + delay, crew.searched.has(c), r.f.mode, int(r.f.job), float(r.f.work_t)])
			ends.t = t
		return ends.t >= 0.0 and t > ends.t + 20.0)
	# Exclusive ownership: every Part came from a finder search, none from the crew.
	assert_eq(_crew_parts(), 0, "ordinary cleaners never add Parts")
	assert_almost_eq(_parts(), FINDER_YIELD * crew.searched.size(), 0.001,
		"wallet == finder ledger (searched %d) %s" % [crew.searched.size(), trace])
	assert_almost_eq(float(GameState.orbit.get("salvage_acc", 0.0)), 0.0, 0.001, "Lumi's salvage never moved")
	# The block went to the cleaner (it is clean, the crew reported it once).
	assert_false(crew.cells.is_dirty(c), "the cleaner finished the block")
	var reported := _crew_reports.filter(func(x: Dictionary) -> bool: return int(x.cell) == c)
	assert_eq(reported.size(), 1, "one clean report for the block")
	# The finder's part of the outcome: either it searched c before the clean, or it got nothing for c.
	if int(st.swc) == 1:
		assert_true(crew.searched.has(c))
	else:
		assert_false(crew.searched.has(c), "a block cleaned before its search is never paid later")
	gut.p("O106 race delay=%.1f s: block %d %s; searched=%d parts=%.0f crew_reports=%d" % [delay, c, trace, crew.searched.size(), _parts(), _crew_reports.size()])
	# No unintended clearing: the finder never removes junk. Every changed block was cleaned by the
	# cleaner (it reported it), or still being worked by it at the end (its claim).
	for i: int in junk_before.size():
		if (w.cells as SphereCells).junk[i] < junk_before[i] - 0.0001:
			var by_crew := _crew_reports.any(func(x: Dictionary) -> bool: return int(x.cell) == i) or crew.is_claimed(i) or crew._touched.has(i)
			assert_true(by_crew, "block %d lost junk without a cleaner" % i)


## A block the cleaner holds is never the finder's: neither an order nor its own search takes it.
func test_finder_skips_a_block_a_cleaner_already_holds() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var s := crew.spawn("scoopie", 0, HUB, HUB)
	var c := _target(crew)
	crew.order(s, c)
	assert_true(crew.is_claimed(c))
	var f := crew.spawn("finder", 0, HUB, HUB)
	crew.order(f, c)
	assert_ne(int(f.job), c, "an order onto a held block is refused")
	_run(crew, 60.0)
	assert_false(crew.searched.has(c), "the finder's own search skips held blocks")
	assert_eq(_crew_parts(), 0)
	assert_almost_eq(_parts(), FINDER_YIELD * crew.searched.size(), 0.001)


## One finder and four cleaners, 4 minutes: the finder's ledger equals the wallet, crews add
## nothing, and every block the finder searched that no cleaner touched keeps all its junk.
func test_one_finder_and_four_cleaners_share_a_yard() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	crew.spawn("finder", 0, HUB, HUB)
	for i: int in 4:
		crew.spawn("scoopie", 0, HUB, HUB)
	var junk_before := (w.cells as SphereCells).junk.duplicate()
	_run(crew, 240.0)
	var cleaned := _crew_reports.size()
	var searched_then_cleaned := 0
	for rep: Dictionary in _crew_reports:
		if crew.searched.has(int(rep.cell)):
			searched_then_cleaned += 1
	gut.p("O106 yard 1 finder + 4 scoopies, 240 s: cleaned %d, searched %d (of the cleaned: %d searched first), parts %.0f" % [cleaned, crew.searched.size(), searched_then_cleaned, _parts()])
	assert_gt(cleaned, 0)
	assert_gt(crew.searched.size(), 0)
	assert_eq(_crew_parts(), 0)
	assert_almost_eq(_parts(), FINDER_YIELD * crew.searched.size(), 0.001)
	for cell: int in crew.searched:
		var cleaned_by_crew := _crew_reports.any(func(x: Dictionary) -> bool: return int(x.cell) == cell)
		if not cleaned_by_crew and not crew._touched.has(cell):
			assert_almost_eq(float((w.cells as SphereCells).junk[cell]), float(junk_before[cell]), 0.0001, "searched block %d keeps its junk" % cell)


## Lumi clears the block the finder is searching: Lumi's salvage pays once, the finder gets nothing
## for it and moves on; its search clock restarts on the next block.
func test_lumi_clears_mid_search() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var f := crew.spawn("finder", 0, HUB, HUB)
	var c := _target(crew)
	crew.order(f, c)
	_run(crew, 60.0, 0.1, func(_t: float) -> void:
		if str(f.mode) == "work" and int(f.job) == c and float(f.work_t) >= 10.0 and crew.cells.is_dirty(c):
			var rep := _lumi_clears(w, c)
			assert_eq(int(rep.parts), 1, "Lumi's first clean pays HexSalvage (1 Part)"))
	assert_false(crew.searched.has(c), "the finder is not paid for a block Lumi cleared first")
	assert_eq(_crew_parts(), 0)
	assert_almost_eq(_parts(), 1.0 + FINDER_YIELD * crew.searched.size(), 0.001)


## The finder finishes first, then Lumi clears the same block: both pay (2 + 1 Parts from one block).
## Recorded as current behaviour, not asserted as right or wrong (product question in the report).
func test_finder_then_lumi_on_one_block_pays_both() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var f := crew.spawn("finder", 0, HUB, HUB)
	var c := _target(crew)
	crew.order(f, c)
	_run(crew, 40.0, 0.1, func(_t: float) -> void:
		if crew.searched.has(c) and crew.cells.is_dirty(c):
			_lumi_clears(w, c))
	assert_true(crew.searched.has(c))
	assert_false(crew.cells.is_dirty(c))
	assert_almost_eq(float(GameState.orbit.get("salvage_acc", 0.0)), 0.0, 0.001)
	assert_almost_eq(_parts(), 1.0 + FINDER_YIELD * crew.searched.size(), 0.001)
	gut.p("O106 finder-then-Lumi: block %d paid finder %.0f + Lumi 1" % [c, FINDER_YIELD])


## A crew clean and Lumi's clean of one block in the same frame: only the first one is "first";
## the crew never gets Lumi's Parts and Lumi never gets them twice.
func test_crew_and_lumi_finish_one_block_in_the_same_frame(lumi_first: bool = use_parameters([true, false])) -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var c := _target(crew)
	var lumi_rep := {}
	if lumi_first:
		lumi_rep = _lumi_clears(w, c)
		crew.work_cell(c, 0.0)  # the crew's last step on the same block, same frame
	else:
		crew.work_cell(c, 0.0)
		lumi_rep = _lumi_clears(w, c)  # production cannot flip it again (field transition guard); worst case
	var paid := int(lumi_rep.parts) + _crew_parts()
	assert_eq(_crew_parts(), 0, "the crew report never carries Parts")
	assert_eq(int(lumi_rep.parts), 1 if lumi_first else 0, "Lumi's salvage only on Lumi's own first clean")
	assert_almost_eq(_parts(), float(paid), 0.001)
	assert_eq(_crew_reports.size(), 0 if lumi_first else 1, "a block clean already never reports again")
	assert_eq(float(GameState.stats.hexes_cleaned), 1.0, "counted once")


## A save taken right after the finder's search, restored into a fresh crew: no second payment.
func test_save_between_search_and_clean_never_pays_twice() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var r := _race(w, 0.0)
	var c: int = r.c
	var snap := {}
	_run(crew, 40.0, 0.1, func(_t: float) -> void:
		if snap.is_empty() and crew.searched.has(c):
			snap["crew"] = JSON.parse_string(JSON.stringify(crew.to_dict()))
			snap["parts"] = _parts())
	if snap.is_empty():
		pass_test("cleaner finished first; nothing to snapshot (covered by the race test)")
		return
	var w2 := _world()
	var crew2: SphereCrew = w2.crew
	crew2.from_dict(snap["crew"])
	var parts_before := _parts()
	_run(crew2, 30.0)
	assert_true(crew2.searched.has(c))
	var new_searches := crew2.searched.size() - (snap["crew"]["searched"] as Array).size()
	assert_almost_eq(_parts() - parts_before, FINDER_YIELD * new_searches, 0.001, "the restored finder never re-pays block %d" % c)


## The other outcome of the race: a nearly clean block (the cleaner needs a few seconds) so the
## cleaner wins against the 15 s search. The finder must get nothing for it, ever.
func test_cleaner_wins_the_race_on_a_nearly_clean_block(left: float = use_parameters([0.08, 0.15, 0.3])) -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var c := _target(crew)
	(w.cells as SphereCells).set_junk(c, left)
	var f := crew.spawn("finder", 0, HUB, HUB)
	var s := crew.spawn("scoopie", 0, HUB, HUB)
	crew.order(f, c)
	crew.order(s, c)
	assert_eq(int(f.job), c)
	assert_eq(int(s.job), c)
	var st := {"clean_t": -1.0, "searched_at_clean": false, "finder_paid_c": false}
	_run(crew, 300.0, 0.1, func(t: float) -> bool:
		if float(st.clean_t) < 0.0 and not crew.cells.is_dirty(c):
			st.clean_t = t
			st.searched_at_clean = crew.searched.has(c)
		return float(st.clean_t) >= 0.0 and t > float(st.clean_t) + 40.0)
	gut.p("O106 nearly clean (junk %.2f): block %d clean at t=%.1f, searched first=%s, searched total %d, parts %.0f" % [left, c, float(st.clean_t), st.searched_at_clean, crew.searched.size(), _parts()])
	assert_gt(float(st.clean_t), 0.0, "the cleaner finished the block")
	assert_eq(crew.searched.has(c), bool(st.searched_at_clean), "never searched (paid) after the clean")
	assert_eq(_crew_parts(), 0)
	assert_almost_eq(_parts(), FINDER_YIELD * crew.searched.size(), 0.001)
	assert_almost_eq(float(GameState.orbit.get("salvage_acc", 0.0)), 0.0, 0.001)
