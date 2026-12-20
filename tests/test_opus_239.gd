extends GutTest
## O239 (docs/opus/O239.md): faster equivalents of the two slowest crew suites found, each
## still catching every recorded counterexample. Two inner GUT classes:
##   TestO041Fast  O041 work orders (tests/test_opus_041.gd, opus/O041-6762a034 @ 40635e0)
##   TestF036Fast  F036 east-bank search (tests/test_fable_036.gd, fable/verdance-F036-96cf7d7)
## O239_FULL=1 adds the original seed sets. O239_AS_FIXED=1 (O041 part) turns the base
## cases into the fixed crew so every counterexample assertion must fail.


class TestO041Fast extends GutTest:
	## O239 (docs/opus/O239.md): a faster equivalent of O041's crew-order suite
	## (tests/test_opus_041.gd on opus/O041-6762a034 @ 40635e0, 29 s of test time).
	## It still catches every recorded counterexample:
	##   - defect 1 (orphan claim), minimal case and all six fuzz seeds that hit it
	##     on the base (paint 22; edit 11, 27, 29; reload 23, 31), each stopped at the
	##     first orphan instead of running to 4,000 s;
	##   - defect 2 (sweeper starves paint), paint seed 32, stopped once a stroke
	##     has starved 1,200 s;
	##   - the fix (O041's prototype, copied to tools/opus/o239/o041) on the same
	##     seeds O041 checked, run to the end.
	## The ledger part keeps three of O041's 18 no-fault runs. Every planted cue fault
	## (tools/opus/o239/mutants.gd) that the 18 runs catch, these three catch too
	## (test_fast_ledger_subset_still_catches_every_planted_cue_fault). Two new
	## edge tests catch two faults the 18 runs never caught. O239_FULL=1 also
	## runs O041's 18 seeds.

	const FastFuzz := preload("res://tools/opus/o239/fast_fuzz.gd")
	const Mutants := preload("res://tools/opus/o239/mutants.gd")
	const FixedCrew := preload("res://tools/opus/o239/o041/o041_crew.gd")

	## The smallest set of O041 ledger runs that catches every mutant the full set catches.
	const LEDGER_FAST := [["paint", 5], ["edit", 2], ["reload", 1]]
	const ORPHAN_SEEDS := [["paint", 22], ["edit", 11], ["edit", 27], ["edit", 29], ["reload", 23], ["reload", 31]]
	const FIX_SEEDS := [["edit", 27], ["reload", 23], ["paint", 22]]  # as test_opus_041
	## Mutants the 18 O041 ledger runs catch (mutation_probe.gd, 2026-12-20).
	const CAUGHT_BY_FULL := ["double_cue", "never_done", "reload_forgets_pending", "lumi_steals_cue", "cue_off_by_one"]

	var _g: SphereGrid


	## O239_AS_FIXED=1 runs the "base" cases on O041's fixed crew: every
	## counterexample test must then fail (proof the fast tests still detect them).
	func _base() -> Script:
		return FixedCrew if OS.get_environment("O239_AS_FIXED") == "1" else null


	func before_all() -> void:
		_g = FastFuzz.new_grid()


	func _run(mix: String, s: int, script: Script = null) -> Object:
		var f = FastFuzz.make(_g, s, mix, self, script)
		f.run(4000.0)
		return f


	static func _ledger_verdict(f: Object) -> String:
		var lf: Array[String] = f.ledger_faults()
		if not lf.is_empty():
			return lf[0]
		if f.completions.size() == 0:
			return "no completion"
		if f.cue_total != f.worked():
			return "cues %d != worked %d" % [f.cue_total, f.worked()]
		return ""


	func _ledger_runs(seeds: Array) -> void:
		for p: Array in seeds:
			var f := _run(str(p[0]), int(p[1]))
			assert_eq(_ledger_verdict(f), "", "%s seed %d: one cue per worked patch, ledger clean" % p)
			f.crew.free()


	func test_ledger_fast_subset() -> void:
		_ledger_runs(LEDGER_FAST)


	func test_ledger_full_o041_seeds_when_asked() -> void:
		if OS.get_environment("O239_FULL") != "1":
			pass_test("O239_FULL=1 runs O041's 18 ledger seeds")
			return
		var all: Array = []
		for mix: String in ["paint", "edit", "reload"]:
			for s: int in [1, 2, 3, 4, 5, 6]:
				all.append([mix, s])
		_ledger_runs(all)


	## Guards the subset: a planted fault the full set catches must be caught
	## here too. Each run stops at its first ledger line.
	func test_fast_ledger_subset_still_catches_every_planted_cue_fault() -> void:
		for name: String in CAUGHT_BY_FULL:
			var why := ""
			for p: Array in LEDGER_FAST:
				var f = FastFuzz.make(_g, int(p[1]), str(p[0]), self, Mutants.script_for(name))
				var stopped: bool = f.run_until(4000.0, func(x: Object) -> bool: return not x.ledger_faults().is_empty())
				if not stopped:
					for i: int in int(FastFuzz.LAG_S / FastFuzz.STEP_S) + 4:
						f.tick()
				why = _ledger_verdict(f)
				f.crew.free()
				if why != "":
					break
			assert_ne(why, "", "planted fault %s is caught by the fast ledger runs" % name)


	# --- direct cue edges (O041 test_touching, plus two the fuzz never reaches) ---

	func _crew(script: Script = null) -> SphereCrew:
		var cells := SphereCells.new(_g.cell_count())
		cells.state.fill(0)
		cells.junk.fill(1.0)
		cells.refresh_all()
		var crew: SphereCrew = script.new() if script != null else SphereCrew.new()
		crew.visuals = false
		crew.setup(_g, cells, null, SphereSurface.new(_g.radius_m))
		crew.rings = FastFuzz.RINGS
		crew.hub_cell = FastFuzz.HUB
		crew.depot_cell = FastFuzz.HUB
		crew.hubs = PackedInt32Array([FastFuzz.HUB])
		add_child_autofree(crew)
		return crew


	func _ring_cell(ring: int) -> int:
		var inner := {}
		for c: int in _g.cells_around(FastFuzz.HUB, ring - 1):
			inner[c] = true
		for c: int in _g.cells_around(FastFuzz.HUB, ring):
			if not inner.has(c):
				return c
		return -1


	## O041 test_touching_paint_merges_and_clean_paint_is_silent, unchanged.
	func test_touching_paint_merges_and_clean_paint_is_silent() -> void:
		var crew := _crew()
		var cues: Array[int] = []
		crew.area_finished.connect(func(n: int) -> void: cues.append(n))
		var a := _ring_cell(3)
		var b: int = _g.neighbors(a)[0]
		crew.cells.set_junk(a, 0.0)
		crew.set_zone_cell("clean", a, true)
		crew.set_zone_cell("clean", b, true)
		crew.spawn("scoopie", 3, FastFuzz.HUB, FastFuzz.HUB, "", "clean")
		var t := 0.0
		while t < 900.0 and crew.zones.get("clean", {}).size() > 0:
			crew.tick(0.25)
			t += 0.25
		assert_eq(cues, [2] as Array[int], "one cue for the merged two-tile patch")
		var crew2 := _crew()
		var cues2: Array[int] = []
		crew2.area_finished.connect(func(n: int) -> void: cues2.append(n))
		var c := _ring_cell(4)
		crew2.cells.set_junk(c, 0.0)
		crew2.set_zone_cell("clean", c, true)
		for i: int in 12:
			crew2.tick(0.25)
		assert_false(crew2.zones.has("clean"), "clean-only paint drops out")
		assert_eq(cues2, [] as Array[int], "no cue for paint over clean ground")


	## A tile cleaned by hand before the zone poll, then a save and Continue: the
	## cue still comes once (to_dict's finished_area). Catches drop_finished_on_save.
	func _finished_before_poll_cues(script: Script) -> Array[int]:
		var crew := _crew(script)
		var c := _ring_cell(4)
		crew.set_zone_cell("clean", c, true)
		crew.cells.set_junk(c, 0.0)
		crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
		var cues: Array[int] = []
		crew.area_finished.connect(func(n: int) -> void: cues.append(n))
		for i: int in 12:
			crew.tick(0.25)
		return cues


	## A dirty tile painted, erased, cleaned, then painted again over clean ground:
	## silent. Catches erase_keeps_pending.
	func _erase_then_clean_repaint_cues(script: Script) -> Array[int]:
		var crew := _crew(script)
		var cues: Array[int] = []
		crew.area_finished.connect(func(n: int) -> void: cues.append(n))
		var c := _ring_cell(4)
		crew.set_zone_cell("clean", c, true)
		crew.set_zone_cell("clean", c, false)
		crew.cells.set_junk(c, 0.0)
		crew.set_zone_cell("clean", c, true)
		for i: int in 12:
			crew.tick(0.25)
		return cues


	func test_a_hand_cleaned_tile_saved_before_the_poll_still_cues_once() -> void:
		assert_eq(_finished_before_poll_cues(null), [1] as Array[int])
		assert_ne(_finished_before_poll_cues(Mutants.script_for("drop_finished_on_save")), [1] as Array[int], "the edge test has teeth")


	func test_an_erased_tile_repainted_after_cleaning_is_silent() -> void:
		assert_eq(_erase_then_clean_repaint_cues(null), [] as Array[int])
		assert_ne(_erase_then_clean_repaint_cues(Mutants.script_for("erase_keeps_pending")), [] as Array[int], "the edge test has teeth")


	func test_clean_paint_edge_catches_the_cue_clean_paint_fault() -> void:
		var crew := _crew(Mutants.script_for("cue_clean_paint"))
		var cues: Array[int] = []
		crew.area_finished.connect(func(n: int) -> void: cues.append(n))
		var c := _ring_cell(4)
		crew.cells.set_junk(c, 0.0)
		crew.set_zone_cell("clean", c, true)
		for i: int in 12:
			crew.tick(0.25)
		assert_ne(cues, [] as Array[int], "the clean-paint assertion above would fail on this fault")


	# --- defect 1: orphan claim ---

	## O041 _defect1, unchanged: one cleaner, a two-tile patch by the base and one
	## far tile painted together.
	func _defect1(fixed: bool) -> Dictionary:
		var crew := _crew(FixedCrew if fixed else null)
		var near: int = _g.cells_around(FastFuzz.HUB, 1)[1]
		var near2: int = -1
		for nb: int in _g.neighbors(near):
			if nb != FastFuzz.HUB:
				near2 = nb
				break
		var far := _ring_cell(7)
		for c: int in [near, near2, far]:
			crew.set_zone_cell("clean", c, true)
		var u := crew.spawn("scoopie", 3, FastFuzz.HUB, FastFuzz.HUB, "", "clean")
		var orphan_t := -1.0
		var t := 0.0
		while t < 2400.0 and crew.cells.is_dirty(far):
			crew.tick(0.25)
			t += 0.25
			if orphan_t < 0.0 and crew.is_claimed(far) and int(u["job"]) != far:
				orphan_t = t
		return {"orphan_t": orphan_t, "far_dirty": crew.cells.is_dirty(far), "t": t}


	func test_defect1_far_tile_claimed_by_nobody_on_the_base() -> void:
		var r := _defect1(_base() != null)
		assert_gt(float(r["orphan_t"]), 0.0, "the far tile is claimed while the cleaner works elsewhere")
		assert_true(bool(r["far_dirty"]), "and is never cleaned (40 min)")


	func test_defect1_fixed_far_tile_is_served() -> void:
		var r := _defect1(true)
		assert_eq(float(r["orphan_t"]), -1.0, "no orphan claim")
		assert_false(bool(r["far_dirty"]), "the far tile is cleaned")
		assert_lt(float(r["t"]), 900.0)


	## Every fuzz seed O041 recorded with an orphan, stopped at the orphan. The
	## ledger (L1-L4) must also hold up to that point.
	func test_every_recorded_orphan_seed_still_orphans_on_the_base() -> void:
		for p: Array in ORPHAN_SEEDS:
			var f = FastFuzz.make(_g, int(p[1]), str(p[0]), self, _base())
			f.run_until(4000.0, func(x: Object) -> bool: return x.orphans > 0)
			assert_gt(f.orphans, 0, "%s seed %d orphans on the base (t=%.0f)" % [p[0], p[1], f.t])
			assert_eq(f.ledger_faults(), [] as Array[String], "%s seed %d ledger holds until then" % p)
			f.crew.free()


	func test_orphan_seeds_recover_with_the_fix() -> void:
		for p: Array in FIX_SEEDS:
			var f := _run(str(p[0]), int(p[1]), FixedCrew)
			assert_eq(f.orphans, 0, "%s seed %d no orphan with the fix" % p)
			assert_eq(f.faults, [] as Array[String], "%s seed %d ledger clean, all paint served" % p)
			f.crew.free()


	# --- defect 2: sweeper starves paint (paint seed 32) ---

	func test_defect2_sweeper_bound() -> void:
		var base = FastFuzz.make(_g, 32, "paint", self, _base())
		base.run_until(4000.0, func(x: Object) -> bool: return x.max_starve > 1200.0)
		assert_gt(base.max_starve, 1200.0, "an order starves while a cleaner sweeps (stopped at t=%.0f)" % base.t)
		base.crew.free()
		var fixed := _run("paint", 32, FixedCrew)
		assert_lt(fixed.max_starve, 600.0)
		assert_eq(fixed.faults, [] as Array[String])
		fixed.crew.free()


class TestF036Fast extends GutTest:
	## A faster equivalent of F036's suite (74 s of test time on 6762a034). Same oracle
	## (tools/opus/o239/f036/preempt_search.gd, copied unchanged but for paths), three changes:
	##  - one control run per seed serves both comparisons (on 6762a034 the unchanged crew and
	##    F036's Guarded crew give identical controls on all six seeds: f036_probe.gd);
	##  - seeds 3 and 4 (one each side of the west share) instead of 1-6. All six seeds catch the
	##    recorded counterexample (the crew without the F036 rule: unguarded_crew.gd), so do 3 and 4;
	##  - the loaded return trip on seed 3 only (3 and 4 catch the same two planted faults).
	## The base crew of 6762a034 already holds the F036 rule, so it is run directly; Guarded
	## added nothing on this base. O239_FULL=1 runs seeds 1-6 and both loaded trips.

	const Fixture := preload("res://tools/opus/o239/f036/bank_fixture.gd")
	const Search := preload("res://tools/opus/o239/f036/preempt_search.gd")
	const Unguarded := preload("res://tools/opus/o239/f036/unguarded_crew.gd")
	const LostLoad := preload("res://tools/opus/o239/f036/lost_load_crew.gd")
	const WORLD: Array[String] = ["east_junk", "east_bales", "east_paint", "reload"]
	const STRANDED: Array[String] = ["east_cleaner", "east_driver", "east_loaded"]

	var fx: Fixture
	var _flags: Dictionary
	var _stats: Dictionary
	var _money: Dictionary
	var _income: Array[Vector2]
	var _active: SphereCrew

	func before_all() -> void:
		fx = Fixture.new()
		fx.build(self)

	func after_all() -> void:
		fx.free_all()

	func before_each() -> void:
		_flags = GameState.flags
		_stats = GameState.stats
		_money = GameState.currencies
		_income = GameState._income_log
		_active = SphereCrew.active
		GameState.flags = {}
		GameState.stats = {}
		GameState.currencies = {"cubes": BigNum.zero()}
		GameState._income_log = []

	func after_each() -> void:
		GameState.flags = _flags
		GameState.stats = _stats
		GameState.currencies = _money
		GameState._income_log = _income
		SphereCrew.active = _active

	func _seeds() -> Array:
		return [1, 2, 3, 4, 5, 6] if OS.get_environment("O239_FULL") == "1" else [3, 4]

	## Search.compare with the control played once and handed in.
	func _vs_control(search: Search, p: Dictionary, control: Dictionary, extras: Array) -> Dictionary:
		var loaded := search.play(p, extras)
		var faults: Array[String] = (loaded.faults as Array[String]).duplicate()
		if float(control.done_at) > 0.0 and float(loaded.done_at) > float(control.done_at) * 1.15 + 20.0:
			faults.append("late: %.0f s, control %.0f s" % [loaded.done_at, control.done_at])
		if float(control.done_at) > 0.0 and float(loaded.done_at) > 0.0 and absf(float(loaded.paid) - float(control.paid)) > 0.001:
			faults.append("ledger: paid %.2f, control %.2f" % [loaded.paid, control.paid])
		return {"loaded": loaded, "faults": faults}

	func test_the_rule_names_only_the_east_bank_and_only_while_the_bridge_is_down() -> void:
		var crew := fx.crew(self)
		var route := crew.crossing
		for c: int in fx.bank_cells(true):
			assert_true(route.cut_off(c))
		assert_true(route.cut_off(route.east_end))
		for c: int in fx.bank_cells(false):
			if route.cut_off(c):
				fail_test("west cell %d is called cut off" % c)
		assert_false(route.cut_off(fx.home))
		assert_false(route.cut_off(route.west_end))
		GameState.flags[Bellford.FLAG_FIXED] = true
		assert_false(route.cut_off(route.east_end), "the repair ends it at once, with no restart")
		for c: int in fx.bank_cells(true):
			if route.cut_off(c):
				fail_test("east cell %d stays cut off after the repair" % c)
		crew.free()

	## F036's two seeded comparisons on one control per seed.
	func test_east_work_and_stranded_robots_take_nothing_from_the_west_crew() -> void:
		var search := Search.new(fx, self)
		for sv: int in _seeds():
			var p := search.plan(sv)
			var base_extras: Array = ["west_done"] if sv % 2 == 0 else []
			var control := search.play(p, base_extras)
			assert_gt(float(control.done_at), 0.0, "seed %d: the control finishes" % sv)
			var east := _vs_control(search, p, control, WORLD + base_extras)
			assert_eq(east.faults, [] as Array[String], "seed %d, east work only" % sv)
			var stranded := _vs_control(search, p, control, WORLD + STRANDED + base_extras)
			assert_eq(stranded.faults, [] as Array[String], "seed %d, stranded robots" % sv)
			assert_almost_eq(float(stranded.loaded.paid), float(control.paid), 0.001, "seed %d: same pay as the control" % sv)

	func test_a_stranded_load_is_kept_and_paid_once_after_the_repair() -> void:
		var search := Search.new(fx, self)
		for sv: int in ([3, 4] if OS.get_environment("O239_FULL") == "1" else [3]):
			var r := search.play(search.plan(sv), ["east_loaded", "reload"], 600.0)
			assert_eq(r.faults, [] as Array[String], "seed %d" % sv)
			assert_almost_eq(float(r.repair_paid), float(r.repair_min), 0.001, "seed %d: the stranded load, once" % sv)

	## F036 shortest trace, unchanged but run on the base crew (which holds the rule).
	func test_shortest_trace_one_stranded_driver_and_two_home_bales() -> void:
		var crew := fx.crew(self)
		var west := fx.bank_cells(false)
		var east := fx.bank_cells(true)
		var lost := crew.spawn("haulbug", 0, east[east.size() / 2], fx.home)
		lost["carry"] = [7.0]
		var driver := crew.spawn("haulbug", 0, fx.home, fx.home)
		for i: int in 2:
			var c := west[20 + i * 7]
			crew.bales.append({"id": i + 1, "cell": c, "dir": fx.globe.grid.centers[c], "value": 10.0, "units": 1.0, "claimed": ""})
		crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
		lost = crew.units[0]
		driver = crew.units[1]
		crew.run_far(150.0, 0.5)
		assert_true(crew.bales.is_empty(), "both home bales are collected")
		assert_almost_eq(crew.cashed, 20.0 * Hub.trade_mult(), 0.001)
		assert_eq(lost.carry, [7.0], "the stranded load waits")
		assert_true(crew._skip.is_empty(), "nothing was hidden from the crew")
		assert_eq(driver.log.hauled, 2.0)
		crew.free()

	## Teeth, cheapest witnesses (O239_TEETH=1; not in the default run): the crew without the
	## rule fails seed 4's stranded comparison, and a Continue that empties a stranded load fails
	## the loaded trip on seed 3.
	func test_teeth_the_reduced_seeds_catch_both_planted_faults() -> void:
		if OS.get_environment("O239_TEETH") != "1":
			pass_test("O239_TEETH=1 runs the planted faults")
			return
		var plain := Search.new(fx, self)
		var p := plain.plan(4)
		var control := plain.play(p, ["west_done"])
		var r := _vs_control(Search.new(fx, self, Unguarded), p, control, WORLD + STRANDED + ["west_done"])
		assert_ne(r.faults, [] as Array[String], "the crew without the F036 rule is caught on seed 4")
		var lost := Search.new(fx, self, LostLoad).play(plain.plan(3), ["east_loaded", "reload"], 600.0)
		assert_ne(float(lost.repair_paid), float(lost.repair_min), "an emptied stranded load is caught on seed 3")
