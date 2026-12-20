extends GutTest
## O108 (docs/opus/O108.md): the same hub's active and away income boundary at fractional
## timestamps, every money source reconciled against an independent ledger.
##
## Real production calls: SphereCrew (tick, to_dict/from_dict, cash -> GameState.add_crew_sale),
## GameState._physics_process (the 0.1 s sim clock and EventBus.sim_tick), RemoteProgress
## (tick, credit_elapsed, visited_worlds with saves on disk, landing_claim, arrive),
## SphereWork.catch_up, GameState.add_away_cubes. Stand-ins: OrbitCrews (no loaded globe), the
## Telescope's one-line sim_tick handler and the frame loop (tools/opus/o108/boundary_replay.gd).
##
## test_now_*: behaviour on 6762a034, measured and pinned. test_contract_*: Lucas's 15 Dec rule
## (short stays add up) - pending on 6762a034, run once the O021 patch is in
## (RemoteProgress.away_trade_mult exists).

const Replay := preload("res://tools/opus/o108/boundary_replay.gd")
const SEEDS: Array = [108, 1081, 10801]
const STEP := 1.0 / 10.0  # GameState.SIM_HZ

var _keep: Array
var _keep_dir: String


func before_each() -> void:
	_keep = [GameState.currencies, GameState.stats, GameState.flags, JunkCube.planet_radius, SphereCrew.active,
		GameState._income_log, CradleMode.profile, CradleMode.persist, SaveManager.slot, GameState._sim_accum]
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []
	GameState._sim_accum = 0.0
	CradleMode.persist = false
	RemoteProgress._acc = 0.0
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()
	_keep_dir = SaveManager.dev_dir
	SaveManager.dev_dir = "o108_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.profile = CradleMode.from_dict({"current": 0, "worlds": [
		{"index": 0, "slot": 0, "name": "Verdance", "planet": "verdance"},
		{"index": 1, "slot": 12, "name": "Ochre", "planet": "ochre"}]})
	DirAccess.make_dir_recursive_absolute(SaveManager.slot_path(0).get_base_dir())
	for w: Dictionary in CradleMode.worlds():  # visited_worlds() needs a save on disk
		assert_true(SaveManager.write_dict(SaveManager.slot_path(int(w.slot)), {"saved_unix": 1.0, "current_hub": 0}))


func after_each() -> void:
	for w: Dictionary in CradleMode.worlds():
		DirAccess.remove_absolute(SaveManager.slot_path(int(w.slot)))
	var dir := SaveManager.slot_path(0).get_base_dir()
	DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(dir.get_base_dir())
	SaveManager.dev_dir = _keep_dir
	GameState.currencies = _keep[0]
	GameState.stats = _keep[1]
	GameState.flags = _keep[2]
	JunkCube.planet_radius = _keep[3]
	SphereCrew.active = _keep[4]
	GameState._income_log = _keep[5]
	CradleMode.profile = _keep[6]
	CradleMode.persist = _keep[7]
	SaveManager.slot = _keep[8]
	GameState._sim_accum = _keep[9]
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


## Fresh state for one seed: the same two-world profile, wallet, stats and clocks.
func _fresh() -> void:
	GameState.stats = {}
	GameState.flags = {}
	GameState._sim_accum = 0.0
	RemoteProgress._acc = 0.0
	for w: Dictionary in CradleMode.worlds():
		for k: String in ["away_s", "boost_left_s", "boost_used_s", "landing_claim"]:
			w.erase(k)
	CradleMode.profile["current"] = 0


func _a() -> Dictionary:
	return CradleMode.worlds()[0]


func _b() -> Dictionary:
	return CradleMode.worlds()[1]


func _patched() -> bool:
	for m: Dictionary in (load("res://systems/remote_progress.gd") as Script).get_script_method_list():
		if str(m["name"]) == "away_trade_mult":
			return true
	return false


## Sim seconds: every 0.1 s step lands on exactly one side. A's away count is the sim time
## emitted while B was current, B's the time emitted while A was current, whatever the frame
## lengths, the fraction of a second at each switch or how short the stay was.
func test_now_every_sim_step_is_credited_to_exactly_one_side_at_fractional_switches() -> void:
	for s: int in SEEDS:
		_fresh()
		var r := Replay.new(self, s)
		var b_total := 0.0
		for trip: int in 12:
			r.play(r.rng.randf_range(0.01, 3.0))
			r.depart()
			# A stay from a single frame to past the minimum, never on a whole second.
			var stay: float = [0.013, 0.1, 0.55, 1.05, 119.95, 120.05, 131.37][trip % 7]
			r.play(stay)
			var a_before := RemoteProgress.away_s(_a())
			RemoteProgress.credit_elapsed()
			var a_now := RemoteProgress.away_s(_a())
			r.come_back()
			assert_true(a_now >= a_before)
		RemoteProgress.credit_elapsed()
		b_total = RemoteProgress.away_s(_b())
		assert_almost_eq(b_total, r.sim_on_a, 1e-6, "seed %d: B got exactly the sim time emitted on A" % s)
		assert_almost_eq(r.sim_on_a + r.sim_on_b, r.steps * STEP, 1e-6, "seed %d: no step counted twice" % s)
		assert_lt(r.wall_s - (r.sim_on_a + r.sim_on_b), STEP, "seed %d: only the sub-step remainder is unemitted" % s)
		gut.p("O108 seed %d: wall %.3f s, sim on A %.3f, sim on B %.3f, steps %d, B credited %.6f" % [s, r.wall_s, r.sim_on_a, r.sim_on_b, r.steps, b_total])
		r.close()


## Base 6762a034: A's away time is paid for stays of 120 s or more and erased for shorter ones
## (the O021 finding, now through the real tick path). Ledger: paid + erased == sim time on B.
func test_now_short_stays_are_erased_and_long_ones_paid_once_through_the_tick_path() -> void:
	if _patched():
		pending("O021 patch present: covered by test_contract_short_stays_add_up_through_the_tick_path")
		return
	for s: int in SEEDS:
		_fresh()
		var r := Replay.new(self, s)
		var erased := 0.0
		var expected_paid := 0.0
		for stay: float in [0.013, 119.95, 120.05, 0.55, 131.37, 60.0, 60.0]:
			r.play(r.rng.randf_range(0.2, 2.0))
			r.depart()
			var on_b0 := r.steps_on_b
			r.play(stay)
			RemoteProgress.credit_elapsed()
			var stay_sim := (r.steps_on_b - on_b0) * STEP
			var res := r.come_back()
			if stay_sim >= RemoteProgress.min_away_s() - 1e-6:
				expected_paid += stay_sim
				assert_false(res.is_empty(), "seed %d: a %.3f s stay pays" % [s, stay_sim])
				assert_almost_eq(float(res["elapsed"]), stay_sim, 1e-6)
			else:
				erased += stay_sim
				assert_true(res.is_empty(), "seed %d: a %.3f s stay pays nothing on 6762a034" % [s, stay_sim])
			assert_false(_a().has("away_s"), "the count is cleared on landing either way")
		assert_almost_eq(r.away_paid_s + erased, r.sim_on_b, 1e-6, "seed %d: paid + erased == every second away" % s)
		assert_almost_eq(r.away_paid_s, expected_paid, 1e-6)
		gut.p("O108 seed %d base: away %.3f s, paid %.3f s, erased %.3f s (%.1f%%), landings %d paid %d" % [
			s, r.sim_on_b, r.away_paid_s, erased, 100.0 * erased / r.sim_on_b, r.landings, r.landings_paid])
		r.close()


## Lucas, 15 Dec: short stays add up. With the O021 patch every second away is paid once or still
## waiting, never erased and never paid twice, through the real tick path and crew rebuilds.
func test_contract_short_stays_add_up_through_the_tick_path() -> void:
	if not _patched():
		pending("needs the O021 patch (RemoteProgress.away_trade_mult); 6762a034 erases short stays")
		return
	for s: int in SEEDS:
		_fresh()
		var r := Replay.new(self, s)
		for stay: float in [0.013, 119.95, 120.05, 0.55, 131.37, 60.0, 60.0, 0.1, 0.1]:
			r.play(r.rng.randf_range(0.2, 2.0))
			r.depart()
			r.play(stay)
			r.come_back()
		var waiting := RemoteProgress.away_s(_a())
		assert_almost_eq(r.away_paid_s + waiting, r.sim_on_b, 1e-6, "seed %d: paid + waiting == every second away" % s)
		assert_lt(waiting, RemoteProgress.min_away_s(), "at most one minimum waits")
		r.close()


## Money from every source against the junk ledger, with the crew rebuilt from its save at every
## departure and landing, in-transit cargo crossing the boundary, and stays straddling 120 s.
## Units taken from the ground = hoppers + bales lying + bales on forks + units sold at play
## (wallet minus away pay, / trade_mult / unit value) + units arrive() paid for + 5% crumbs.
func test_now_every_source_reconciles_with_the_ground_across_the_boundary() -> void:
	for s: int in SEEDS:
		_fresh()
		var r := Replay.new(self, s)
		r.play(90.0)  # work under way: full hoppers, bales lying, a Haul Bug on the road
		var worst := 0.0
		for stay: float in [125.3, 0.05, 240.7, 119.9, 130.0]:
			r.play(r.rng.randf_range(0.05, 4.0))
			var h := r.held()
			r.depart()
			r.play(stay)
			r.come_back()
			var h2 := r.held()
			assert_almost_eq(float(h2["hopper"]) + float(h2["lying"]) + float(h2["forks"]),
				float(h["hopper"]) + float(h["lying"]) + float(h["forks"]), 0.001, "seed %d: cargo in transit crosses the trip unchanged" % s)
			r.play(r.rng.randf_range(5.0, 30.0))
			var g := r.gap_all()
			worst = maxf(worst, absf(g))
			assert_gt(g, -0.01, "seed %d: nothing paid twice (gap %.3f)" % [s, g])
			assert_lt(g, r.written_off() + 0.01, "seed %d: nothing lost beyond the 5%% crumbs (gap %.3f, crumbs %.3f)" % [s, g, r.written_off()])
		var w := r.wallet()
		assert_almost_eq(float(w["remote"]), r.away_cubes, 0.0001, "seed %d: away pay reached the wallet once" % s)
		assert_almost_eq(float(w["active"]), r.crew.cashed, 0.01, "seed %d: crew sales reached the wallet once" % s)
		gut.p("O108 seed %d money: wallet %.4f = crew sales %.4f + away %.4f (%d of %d landings paid, %.1f s); ground taken %.2f, gap %.3f, crumbs %.3f" % [
			s, w["total"], w["active"], w["remote"], r.landings_paid, r.landings, r.away_paid_s, r.taken(), r.gap_all(), r.written_off()])
		r.close()


## A save and Continue at the switch (process restart: RemoteProgress._acc and the profile come
## from disk). The partial second of the switch is credited once; reloading the slot from before
## the landing pays the landing again on the restored ground, and only once on the saved ground.
func test_now_save_and_reload_at_the_switch_credits_the_fraction_once() -> void:
	_fresh()
	var r := Replay.new(self, 108)
	r.play(10.0)
	r.depart()
	r.play(130.0)
	while RemoteProgress._acc < 0.25:  # leave a fraction of a second in RemoteProgress._acc
		r.play(0.03)
	var acc := RemoteProgress._acc
	assert_lt(acc, 1.0)
	RemoteProgress.flush()  # the save on B
	var saved_profile: Dictionary = JSON.parse_string(JSON.stringify(CradleMode.to_dict()))
	var a_s := RemoteProgress.away_s(_a())
	assert_almost_eq(a_s, r.sim_on_b, 1e-6, "flush credited the fraction")
	# Quit and Continue: a new process.
	RemoteProgress._acc = 0.0
	CradleMode.profile = CradleMode.from_dict(saved_profile)
	assert_almost_eq(RemoteProgress.away_s(_a()), a_s, 1e-9, "the fraction survived the save")
	# Fly home: the landing pays; then a crash before the slot save and Continue on A.
	var cells_before: PackedFloat32Array = r.crew.cells.junk.duplicate()
	var flags_before: Dictionary = GameState.flags.duplicate(true)
	var res := r.come_back()
	assert_false(res.is_empty())
	assert_almost_eq(float(res["elapsed"]), a_s, 1e-6)
	var paid1 := float(GameState.stats.get("remote_cubes", 0.0))
	var profile_after: Dictionary = JSON.parse_string(JSON.stringify(CradleMode.to_dict()))
	# The slot was not written after landing: its cells and flags are the old ones.
	r.crew.cells.junk = cells_before.duplicate()
	GameState.flags = flags_before
	CradleMode.profile = CradleMode.from_dict(profile_after)
	var again := RemoteProgress.arrive(r.crews)
	assert_almost_eq(float(again.get("elapsed", 0.0)), a_s, 1e-6, "the unsaved landing is claimed again on the restored ground")
	# Now the slot is saved; a second Continue pays nothing.
	var flags_saved: Dictionary = GameState.flags.duplicate(true)
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	GameState.flags = flags_saved
	assert_true(RemoteProgress.arrive(r.crews).is_empty(), "a saved landing never pays twice")
	gut.p("O108 reload at switch: away %.3f s, paid %.4f then %.4f on restored ground" % [a_s, paid1, float(again["cubes"]) + float(again["waiting_value"])])
	r.close()


## Measured: the departure cinematic. orbit_sites.launch_planet saves, sets launching, flies
## hop.depart_with (~6.9 s) and only then calls travel_to_planet. SphereCrew.tick returns while
## launching, the sim clock runs, and A is still current: those seconds are neither worked on A
## nor counted away for A. Pinned here so a change shows up.
func test_now_launch_freeze_is_neither_active_nor_away_for_the_departing_hub() -> void:
	_fresh()
	var r := Replay.new(self, 1081)
	r.play(5.0)
	r.freeze(6.85)
	r.depart()
	r.play(200.0)
	RemoteProgress.credit_elapsed()
	var away := RemoteProgress.away_s(_a())
	var lost := r.wall_s - r.crew_s - away - GameState._sim_accum
	assert_almost_eq(away, r.sim_on_b, 1e-6)
	assert_almost_eq(lost, r.frozen_s, STEP + 1e-6, "the freeze is the only time A's crew neither worked nor was counted away")
	gut.p("O108 launch freeze: wall %.3f s, crew on A %.3f, away %.3f, unaccounted %.3f (freeze %.2f)" % [r.wall_s, r.crew_s, away, lost, r.frozen_s])
	r.close()


## Measured: a far record working a materialized cell (SphereCrew.work_cell) keeps a fractional
## work target in SphereCrew._left while SphereField.reduce_to removes whole pieces, so the pieces
## on the ground are a little ahead of or behind what went into the hopper. to_dict does not save
## _left; a new scene (every departure and landing, every Continue) starts with the pieces as the
## account. Pieces ahead of the account (overshoot): units left the ground and never reach a
## hopper (lost). Pieces behind it (lag): units already in the hopper are still on the ground and
## will be scooped and sold again (paid twice). Bounded by one piece per cell in progress.
func test_now_work_target_on_a_materialized_cell_is_not_saved() -> void:
	_fresh()
	var r := Replay.new(self, 108)
	var field := SphereField.new(r.crew.grid, SphereTerrain.new(r.crew.grid, 4471), r.crew.cells)
	r.crew.field = field
	var lost := 0.0
	var twice := 0.0
	var worst := 0.0
	var n := 0
	for c: int in r.region:
		if n >= 40:
			break
		field.materialize(c)
		if field.materialized[c] == 0 or field.hex_clean[c] == 1:
			continue
		n += 1
		var start := r.crew.junk_left(c)
		var target := start * 0.63
		r.crew.work_cell(c, target)
		var account := r.crew.junk_left(c)
		var real := r.crew._real_left(c)
		assert_almost_eq(account, target, 1e-5, "the crew's account is its target")
		var units := (account - real) * SphereWork.UNITS_PER_CELL
		if units > 0.0:
			lost += units
		else:
			twice -= units
		worst = maxf(worst, absf(units))
	assert_gt(n, 0)
	assert_lt(worst, SphereWork.UNITS_PER_CELL * 0.05, "never more than a piece")
	var accounts: Dictionary = {}
	for c: Variant in r.crew._left:
		accounts[c] = r.crew.junk_left(int(c))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(r.crew.to_dict()))
	r.crew._left = {}  # a new scene
	r.crew.from_dict(saved)
	var drift := 0.0
	for c: Variant in accounts:
		drift += absf(r.crew.junk_left(int(c)) - float(accounts[c])) * SphereWork.UNITS_PER_CELL
	if saved.has("work_left"):
		assert_almost_eq(drift, 0.0, 1e-6, "[O108 patch] the account survives the save: nothing lost, nothing repeated")
	else:
		assert_almost_eq(drift, lost + twice, 1e-4, "6762a034: the save moves the account to the pieces by exactly the difference")
	gut.p("O108 work target: account drift across the save %.3f units (patched: %s)" % [drift, str(saved.has("work_left"))])
	gut.p("O108 work target: %d materialized cells worked to 63%%: on a save %.3f units lost (pieces ahead) and %.3f units to be scooped twice (pieces behind), worst %.3f (%.2f%% of a cell)" % [
		n, lost, twice, worst, 100.0 * worst / SphereWork.UNITS_PER_CELL])
	r.close()
