extends GutTest
## O232 (Opus 5.5, base 6762a034): first-clean salvage after a finder search when two crews
## (two ordinary cleaners, or a cleaner and Lumi) reach the same searched block in the same tick.
##
## Codex decision (OPUS_REPLY @ 81878d35, O106): the finder and Lumi may each pay their distinct
## reward once per block; the finder leaves the junk for Lumi; other cleaners never pay Parts.
##
## Rig copied from opus/O106-6762a034 tests/test_opus_106.gd (7e605789): real SphereCrew (finder
## and scoopie loops, claims, orders, to_dict/from_dict), real SliceOrbit.on_hex_clean wired as
## planet/orbit/orbit_crews.gd wires crew.cell_cleaned (by_lumi false), real HexSalvage.
## Fixture: headless crew world of tests/test_crew_v6.gd (level-5 grid, terrain seed 7, field seed
## 17, field = null so robots use the far work_cell path), Lumi's clear = the became_clean branch of
## SliceOrbit.collect_piece (junk -> 0, on_hex_clean(c, false, rep, true)). dt 0.1 s, deterministic.
##
## Independent ledgers: finder = 2 per block in crew.searched (far_restored() == 0),
## Lumi = report["parts"] of Lumi's calls, crew = report["parts"] of the crew's calls,
## Lumi salvage expected = floor of the running sum of HexSalvage.per_hex() over Lumi's first clears.

const HUB := 100
const FINDER_YIELD := 2.0
const SEARCH_S := 15.0

var _g: SphereGrid
var _t: SphereTerrain
var _saved: Array = []
var _crew_reports: Array[Dictionary] = []
var _lumi_paid := 0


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
	_lumi_paid = 0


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
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = autofree(Node3D.new())
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.cells = cells
	orbit.globe.field = SphereField.new(_g, _t, cells, 17)
	crew.cell_cleaned.connect(func(c: int) -> void:
		var rep := {"bonus": 0.0, "parts": 0, "cell": c}
		orbit.on_hex_clean(c, true, rep)
		_crew_reports.append(rep))
	return {"cells": cells, "crew": crew, "orbit": orbit, "lumi": lumi}


func _step(crew: SphereCrew, dt: float) -> void:
	for u: Dictionary in crew.robots():
		if u["bot"] != null:
			(u["bot"] as SphereBot).step(dt)
	crew.tick(dt)


func _run(crew: SphereCrew, seconds: float, dt: float = 0.1, each: Callable = Callable()) -> void:
	for i: int in int(seconds / dt):
		_step(crew, dt)
		if each.is_valid() and each.call(float(i + 1) * dt) == true:
			return


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _lumi_clears(w: Dictionary, c: int) -> Dictionary:
	(w.cells as SphereCells).set_junk(c, 0.0)
	var rep := {"bonus": 0.0, "parts": 0}
	(w.orbit as SliceOrbit).on_hex_clean(c, false, rep, true)
	_lumi_paid += int(rep.parts)
	return rep


func _crew_parts() -> int:
	var n := 0
	for r: Dictionary in _crew_reports:
		n += int(r.parts)
	return n


func _reports_for(c: int) -> int:
	return _crew_reports.filter(func(x: Dictionary) -> bool: return int(x.cell) == c).size()


func _target(crew: SphereCrew, skip: Array = []) -> int:
	for c: int in _g.cells_around(HUB, 3):
		if c != HUB and c not in skip and crew.cells.is_dirty(c) and crew.wants("find", c):
			return c
	return -1


## The finder searches block c to completion (no cleaner near). Returns the finder.
func _search(w: Dictionary, c: int) -> Dictionary:
	var crew: SphereCrew = w.crew
	var f := crew.spawn("finder", 0, HUB, HUB)
	crew.order(f, c)
	assert_eq(int(f.job), c)
	_run(crew, 120.0, 0.1, func(_t: float) -> bool: return crew.searched.has(c))
	assert_true(crew.searched.has(c), "fixture: the finder searched block %d" % c)
	assert_true(crew.cells.is_dirty(c), "the finder leaves the junk")
	return f


func _ledger(crew: SphereCrew, label: String) -> void:
	assert_eq(_crew_parts(), 0, "%s: ordinary cleaners never add Parts" % label)
	assert_almost_eq(_parts(), FINDER_YIELD * crew.searched.size() + _lumi_paid, 0.001,
		"%s: wallet == finder (%d searched) + Lumi (%d)" % [label, crew.searched.size(), _lumi_paid])


## Two idle cleaners both ordered onto the searched block in the same tick: the second order is
## refused (claim), one clean report, crews pay nothing, finder paid once, Lumi nothing (not hers).
func test_two_cleaners_ordered_in_one_tick_after_a_search() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var c := _target(crew)
	_search(w, c)
	var a := crew.spawn("scoopie", 0, HUB, HUB)
	var b := crew.spawn("scoopie", 0, HUB, HUB)
	crew.order(a, c)
	crew.order(b, c)
	assert_eq(int(a.job), c)
	assert_ne(int(b.job), c, "a held block refuses a second cleaner")
	var done := {"t": -1.0}
	_run(crew, 600.0, 0.1, func(t: float) -> bool:
		if float(done.t) < 0.0 and not crew.cells.is_dirty(c):
			done.t = t
		return float(done.t) >= 0.0 and t > float(done.t) + 10.0)
	assert_false(crew.cells.is_dirty(c))
	assert_eq(_reports_for(c), 1)
	assert_eq(float(GameState.stats.hexes_cleaned), float(_crew_reports.size()))
	assert_almost_eq(float(GameState.orbit.get("salvage_acc", 0.0)), 0.0, 0.0001, "Lumi's salvage untouched")
	_ledger(crew, "ordered pair")


## Worst case beyond the claims: two robots both work the same searched block and both take the
## final bite in the same tick (forced jobs). Production clean path work_cell must report once.
func test_forced_double_arrival_final_bite_in_one_tick() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var c := _target(crew)
	_search(w, c)
	(w.cells as SphereCells).set_junk(c, 0.3)  # nearly clean, still dirty
	assert_true(crew.cells.is_dirty(c))
	crew.work_cell(c, 0.0)
	crew.work_cell(c, 0.0)  # the second robot's bite, same tick
	assert_eq(_reports_for(c), 1, "one clean report for two final bites")
	assert_eq(float(GameState.stats.hexes_cleaned), 1.0)
	assert_gte(float((w.cells as SphereCells).junk[c]), 0.0)
	# Lumi arrives later in the same tick: the block is already paid as cleaned; no salvage.
	var rep := _lumi_clears(w, c)
	assert_eq(int(rep.parts), 0, "a crew's first clean consumes 'first'; Lumi gets nothing later")
	assert_eq(float(GameState.stats.hexes_cleaned), 1.0)
	_ledger(crew, "forced pair")


## A cleaner's final bite and Lumi's clear in the same tick after a search, both orders.
## Decision: finder once + Lumi once when Lumi is first; finder only when the crew is first.
func test_cleaner_and_lumi_same_tick_after_search(lumi_first: bool = use_parameters([true, false])) -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var c := _target(crew)
	_search(w, c)
	var rep := {}
	if lumi_first:
		rep = _lumi_clears(w, c)
		crew.work_cell(c, 0.0)
	else:
		crew.work_cell(c, 0.0)
		rep = _lumi_clears(w, c)
	assert_eq(int(rep.parts), 1 if lumi_first else 0)
	assert_eq(_reports_for(c), 0 if lumi_first else 1)
	assert_eq(float(GameState.stats.hexes_cleaned), 1.0)
	var finder_c := FINDER_YIELD
	assert_almost_eq(_parts(), finder_c + (1.0 if lumi_first else 0.0), 0.001)
	_ledger(crew, "lumi_first=%s" % lumi_first)


## Fractional salvage (hubs woken = 1 -> 1.5 Parts per Lumi first clear, data/parts.json) over
## several searched blocks, each raced by a crew bite in the same tick in alternating order, with a
## save/restore of orbit + crew between blocks. Lumi's salvage = floor of her own first clears only.
func test_fractional_salvage_over_raced_searched_blocks_with_saves() -> void:
	GameState.stats["hubs_woken"] = 1.0
	var per := HexSalvage.per_hex()
	gut.p("O232 per_hex with 1 hub woken = %.3f" % per)
	var w := _world()
	var crew: SphereCrew = w.crew
	var done: Array = []
	var lumi_firsts := 0
	for k: int in 6:
		var c := _target(crew, done)
		if c < 0:
			break
		done.append(c)
		var f: Dictionary = crew.spawn("finder", 0, HUB, HUB) if k == 0 else crew.robots().filter(func(u: Dictionary) -> bool: return u.role == "find")[0]
		crew.order(f, c)
		_run(crew, 120.0, 0.1, func(_t: float) -> bool: return crew.searched.has(c))
		assert_true(crew.searched.has(c))
		if k % 2 == 0:
			_lumi_clears(w, c)
			crew.work_cell(c, 0.0)
			lumi_firsts += 1
		else:
			crew.work_cell(c, 0.0)
			_lumi_clears(w, c)
		# Save and Continue (orbit dict + crew) between blocks.
		var orbit_snap: Dictionary = JSON.parse_string(JSON.stringify(GameState.orbit))
		var crew_snap: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
		GameState.orbit = orbit_snap
		crew.from_dict(crew_snap)
	var expect_lumi := int(floor(per * lumi_firsts + 0.000001))
	gut.p("O232 fractional: %d blocks, Lumi first on %d, Lumi paid %d (expected %d), acc %.3f, finder %d searched" % [done.size(), lumi_firsts, _lumi_paid, expect_lumi, float(GameState.orbit.get("salvage_acc", 0.0)), crew.searched.size()])
	assert_eq(_lumi_paid, expect_lumi)
	assert_almost_eq(float(GameState.orbit.get("salvage_acc", 0.0)), per * lumi_firsts - expect_lumi, 0.0001)
	_ledger(crew, "fractional")


## A whole yard: 1 finder + 6 cleaners for 300 s. Every tick: no two cleaners hold the same block
## (claims are the only thing that stops a same-tick double arrival), each block reported once,
## Lumi clears every searched block the crew has not reached the moment it is searched.
func test_yard_no_two_cleaners_share_a_block_and_ledgers_hold() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	crew.spawn("finder", 0, HUB, HUB)
	for i: int in 6:
		crew.spawn("scoopie", 0, HUB, HUB)
	var shared := {"n": 0, "ticks": 0}
	var lumi_done := {}
	var seen_searched := {}
	_run(crew, 300.0, 0.1, func(_t: float) -> void:
		shared.ticks += 1
		var jobs := {}
		for u: Dictionary in crew.robots():
			if u.role == "clean" and int(u.job) >= 0 and str(u.mode) in ["go", "work"]:
				if jobs.has(int(u.job)):
					shared.n += 1
				jobs[int(u.job)] = true
		for s: Variant in crew.searched:
			var c := int(s)
			if seen_searched.has(c):
				continue
			seen_searched[c] = true
			# Lumi arrives the same tick the search ends, unless a cleaner already holds the block.
			if crew.cells.is_dirty(c) and not crew.is_claimed(c):
				_lumi_clears(w, c)
				lumi_done[c] = true)
	var per_block := {}
	for r: Dictionary in _crew_reports:
		per_block[int(r.cell)] = int(per_block.get(int(r.cell), 0)) + 1
	var dup := per_block.values().filter(func(n: int) -> bool: return n > 1).size()
	var searched_then_crew := 0
	for c: Variant in per_block:
		if crew.searched.has(int(c)):
			searched_then_crew += 1
	gut.p("O232 yard 1 finder + 6 cleaners, 300 s: searched %d, Lumi cleared %d of them (paid %d), crew cleaned %d (%d of them searched first: Lumi's salvage for those is gone), shared-job ticks %d/%d" % [crew.searched.size(), lumi_done.size(), _lumi_paid, per_block.size(), searched_then_crew, shared.n, shared.ticks])
	assert_eq(int(shared.n), 0, "no two cleaners ever hold the same block")
	assert_eq(dup, 0, "no block reported twice")
	for c: Variant in lumi_done:
		assert_false(per_block.has(int(c)), "a block Lumi cleared is never reported by the crew")
	assert_eq(_lumi_paid, lumi_done.size(), "Lumi salvage 1 per own first clear (no hubs woken)")
	_ledger(crew, "yard")
