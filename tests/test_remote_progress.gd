extends GutTest
## [scope] Remote progress maths (systems/remote_progress.gd) and its caps.

const Ways := preload("res://tests/support/ways.gd")

const FLEET: Array = [{"type": "scoopie", "tier": 1}, {"type": "scoopie", "tier": 0}, {"type": "haulbug", "tier": 0}]

var _keep_cubes: BigNum
var _keep_persist: bool
var _keep_profile: Dictionary
var _keep_saved: float


func before_each() -> void:
	_keep_cubes = GameState.get_currency("cubes")
	_keep_persist = CradleMode.persist
	_keep_profile = CradleMode.profile.duplicate(true)
	CradleMode.persist = false
	RemoteProgress._acc = 0.0
	_keep_saved = GameState.saved_unix


func after_each() -> void:
	GameState.currencies["cubes"] = _keep_cubes
	CradleMode.persist = _keep_persist
	CradleMode.profile = _keep_profile
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	GameState.saved_unix = _keep_saved


func test_remote_is_a_fraction_of_the_full_rate() -> void:
	var full: Dictionary = CrewRate.fleet_work(FLEET, 3600.0)
	var rem: Dictionary = RemoteProgress.compute(FLEET, 3600.0, INF, 0.0, 1.0, 0.25)
	assert_gt(float(full["cubes"]), 0.0)
	assert_almost_eq(float(rem["cubes"]), float(full["cubes"]) * 0.25, 0.001, "a quarter of the rate at home")
	assert_almost_eq(float(rem["units"]), float(full["units"]) * 0.25, 0.001)


## Dec 8 (owner's design: leave each planet at 25%, the crews left behind keep it moving): half
## speed away, was a quarter. Changed on purpose.
func test_default_factor_from_data() -> void:
	assert_almost_eq(RemoteProgress.factor(), 0.5, 0.0001)
	var a: Dictionary = RemoteProgress.compute(FLEET, 600.0)
	var b: Dictionary = RemoteProgress.compute(FLEET, 600.0, INF, 0.0, 1.0, 0.5)
	assert_almost_eq(float(a["cubes"]), float(b["cubes"]), 0.0001)


## Dec 8: a day of play per stay (was 8 h). Changed on purpose.
func test_capped_at_a_day_of_play_elsewhere() -> void:
	assert_almost_eq(RemoteProgress.CAP_S, 24.0 * 3600.0, 0.001)
	var a: Dictionary = RemoteProgress.compute(FLEET, RemoteProgress.CAP_S)
	var b: Dictionary = RemoteProgress.compute(FLEET, RemoteProgress.CAP_S * 20.0)
	assert_almost_eq(float(a["cubes"]), float(b["cubes"]), 0.001, "one stay elsewhere pays for 24 h of play at most")
	assert_almost_eq(float(b["elapsed"]), RemoteProgress.CAP_S, 0.001)


func test_capped_by_junk_left() -> void:
	var r: Dictionary = RemoteProgress.compute(FLEET, RemoteProgress.CAP_S, 40.0)
	assert_almost_eq(float(r["units"]), 40.0, 0.001, "never bales more than is left")
	var none: Dictionary = RemoteProgress.compute(FLEET, RemoteProgress.CAP_S, 0.0)
	assert_eq(float(none["cubes"]), 0.0, "a clean district pays nothing")


func test_saved_mixed_crew_splits_the_last_load_by_pickup_rate() -> void:
	var save := _globe_save([0, 1], {"500": [40.0, 0.0, 1, 40.0]})
	save.orbit.planet_id = "verdance"
	var bots := [
		{"hub": 500, "type": "multibot", "role": "clean", "unit_rate": 1.0, "efficiency": 0.5},
		{"hub": 500, "type": "scoopie", "unit_rate": 3.0, "efficiency": 1.5},
	]
	save.orbit.robots.robots = bots
	var stay := {"away_s": 600.0}
	# [O021] the saved planet's trade multiplier (no far base restored in this save)
	var expected := (10.0 * 0.5 + 30.0 * 1.5) * CrewRate.AVG_VALUE_PER_UNIT * RemoteProgress.away_trade_mult("verdance", [])
	var waiting := RemoteProgress.pending(RemoteProgress.snapshot_from_save(save), stay)
	assert_eq(waiting.units, 40.0)
	assert_eq(waiting.cubes, 0.0)
	assert_almost_eq(waiting.waiting_value, expected, 0.00001)
	bots.reverse()
	bots.append({"hub": 500, "type": "multibot", "role": "haul", "unit_rate": 1.0, "efficiency": 0.5})
	var snap := RemoteProgress.snapshot_from_save(JSON.parse_string(JSON.stringify(save)))
	var paid := RemoteProgress.pending(snap, stay)
	assert_eq(paid.units, 40.0)
	assert_eq(paid.waiting_value, 0.0)
	assert_almost_eq(paid.cubes, expected, 0.00001, "changing hire order and adding a driver preserve the bale values")


func test_returning_verdance_crew_earns_the_sum_of_its_own_bales() -> void:
	var grid := SphereGrid.new()
	grid.generate(5)
	var cells := SphereCells.new(grid.cell_count())
	var cleaner := {"type": "multibot", "role": "clean", "tier": 0}
	var scoop := {"type": "scoopie", "tier": 2}
	var fleet := [cleaner, scoop, {"type": "haulbug"}]
	var seconds := RemoteProgress.min_away_s()
	var work_s := seconds * RemoteProgress.factor()
	var expected := 0.0
	for bot: Dictionary in [cleaner, scoop]:
		var units := CrewRate.unit_rate(bot.type, bot.tier) * work_s
		expected += units * CrewRate.AVG_VALUE_PER_UNIT * Economy.robot_stat(bot.type, "efficiency", bot.tier)
	var hubs := [{"cell": 500, "robots": fleet, "rings": 6}]
	var result := SphereWork.catch_up(grid, cells, null, hubs, seconds, "verdance", RemoteProgress.factor())
	assert_almost_eq(result.cubes, expected, 0.00001)
	fleet.reverse()
	var again := SphereWork.catch_up(grid, cells, null, hubs, seconds, "verdance", RemoteProgress.factor())
	assert_almost_eq(again.cubes, expected, 0.00001, "the same work pays the same after a roster reorder")


func test_no_robots_no_gain() -> void:
	var r: Dictionary = RemoteProgress.compute([], 3600.0)
	assert_eq(float(r["cubes"]) + float(r["waiting_value"]), 0.0)


func test_effective_seconds() -> void:
	assert_almost_eq(RemoteProgress.effective_seconds(1000.0, 300.0, 2.0), 1300.0, 0.001)
	assert_almost_eq(RemoteProgress.effective_seconds(100.0, 300.0, 2.0), 200.0, 0.001, "boost can't exceed time away")
	assert_almost_eq(RemoteProgress.effective_seconds(RemoteProgress.CAP_S, 300.0, 2.0), RemoteProgress.CAP_S, 0.001, "boost can't pass the cap")
	assert_eq(RemoteProgress.effective_seconds(-50.0), 0.0)


func test_care_package_extra_is_capped_below_its_cost() -> void:
	var big: Array = []
	for i: int in 18:
		big.append({"type": "scoopie", "tier": 3})
	big.append({"type": "haulbug", "tier": 3})
	var base: Dictionary = RemoteProgress.compute(big, 3600.0)
	var boosted: Dictionary = RemoteProgress.compute_boosted(big, 3600.0, INF, 300.0)
	var extra: float = float(boosted["cubes"]) - float(base["cubes"])
	assert_gt(extra, 0.0, "a care package helps")
	assert_true(extra <= RemoteProgress.care_cost() * 0.75 + 0.01, "but never pays back more than 75%% of its cost (%.1f)" % extra)


func test_share_and_hex_states() -> void:
	var clean := PackedByteArray([1, 0, 1, 1, 0, 1])
	var levels := PackedByteArray([0, 0, 1, 3, 0, 0])
	# hex 0 base, 1 junk, 2 clean, 3 green, 4 junk, 5 base/blocked -> 2 of 4 land hexes done
	assert_almost_eq(RemoteProgress.district_share(clean, levels), 0.5, 0.0001)
	assert_eq(RemoteProgress.hex_state(1, 0), -1)
	assert_eq(RemoteProgress.hex_state(0, 0), 0)
	assert_eq(RemoteProgress.hex_state(1, 1), 1)
	assert_eq(RemoteProgress.hex_state(1, 4), 2)


func test_snapshot_from_save_is_read_only_and_complete() -> void:
	var n: int = Hex.spiral(3).size()
	var clean := PackedByteArray()
	clean.resize(n)
	clean[0] = 1
	clean[1] = 1
	var lv := PackedByteArray()
	lv.resize(n)
	lv[1] = 2
	var save: Dictionary = {"saved_unix": 1000.0, "current_hub": 2, "flags": {"ledger_act": 3},
		"districts": {"2": {"hub_level": 4, "robots": [{"type": "drip", "tier": 2, "pos": [0, 0, 0]}],
			"field": {"radius": 3, "clean": Marshalls.raw_to_base64(clean)}, "hex_levels": {"levels": Marshalls.raw_to_base64(lv)}}}}
	var before: String = JSON.stringify(save)
	var s: Dictionary = RemoteProgress.snapshot_from_save(save, {"name": "Rime", "index": 3, "type": "ice_moon"})
	assert_eq(JSON.stringify(save), before, "the save dict is not changed")
	assert_eq(int(s["hub_level"]), 4)
	assert_eq(int(s["junk_hexes"]), n - 2)
	assert_eq((s["robots"] as Array).size(), 1)
	assert_false(s.has("ledger_act"), "an old save's Ledger flag is ignored")
	assert_eq(str(s["name"]), "Rime")
	assert_almost_eq(RemoteProgress.junk_left(s), (n - 2) * RemoteProgress.AVG_HEX_UNITS, 0.01)


func test_pending_grows_with_play_time_and_stops_at_cap() -> void:
	RemoteProgress.make_sample()
	var snap: Dictionary = RemoteProgress.sample["snap"]
	var w: Dictionary = (RemoteProgress.sample["world"] as Dictionary).duplicate(true)
	w["away_s"] = 600.0
	var a: Dictionary = RemoteProgress.pending(snap, w)
	RemoteProgress.add_away(w, 600.0)
	var b: Dictionary = RemoteProgress.pending(snap, w)
	RemoteProgress.add_away(w, 30.0 * 3600.0)
	var c: Dictionary = RemoteProgress.pending(snap, w)
	RemoteProgress.add_away(w, 30.0 * 3600.0)
	var d: Dictionary = RemoteProgress.pending(snap, w)
	assert_gt(float(b["units"]), float(a["units"]))
	assert_almost_eq(float(c["units"]), float(d["units"]), 0.001)
	assert_almost_eq(RemoteProgress.away_s(w), RemoteProgress.CAP_S, 0.001)
	RemoteProgress.sample = {}


## Owner item 110: "They work when I am ... on different planets but not when i log off". The
## count is fed by play seconds only: with no tick() nothing moves, whatever the system clock or
## the save's stamp say.
func test_only_play_time_counts_for_the_other_worlds() -> void:
	CradleMode.profile = CradleMode.default_profile()
	var here: Dictionary = CradleMode.current_world()
	RemoteProgress.make_sample()  # one other visited world
	var other: Dictionary = RemoteProgress.sample["world"]
	other.erase("away_s")
	var mine: Dictionary = {"index": 91, "name": "Other", "slot": -1}
	# The sample itself is a picture for screenshots and never counts; a real record does.
	for i: int in 25:
		RemoteProgress.tick(0.1)
	assert_eq(RemoteProgress.away_s(other), 0.0, "the screenshot sample does not count")
	assert_eq(RemoteProgress.away_s(here), 0.0, "the world Lumi stands on never counts as away")
	RemoteProgress.add_away(mine, 2.5)
	assert_almost_eq(RemoteProgress.away_s(mine), 2.5, 0.001)
	# Hours on the wall clock with the game closed or paused (no tick): nothing changes.
	GameState.saved_unix = Time.get_unix_time_from_system() - 86400.0
	assert_almost_eq(RemoteProgress.away_s(mine), 2.5, 0.001)
	assert_eq(float(RemoteProgress.pending({"robots": FLEET, "junk_hexes": 30}, {})["units"]), 0.0, "no play time elsewhere, nothing waiting")
	RemoteProgress.sample = {}


func test_arrival_with_no_crew_pays_nothing_and_clears_the_count() -> void:
	CradleMode.profile = CradleMode.default_profile()
	var w: Dictionary = CradleMode.current_world()
	w["away_s"] = 3600.0
	w["boost_used_s"] = 100.0
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	assert_true(RemoteProgress.arrive(null).is_empty())
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_false(w.has("away_s"), "the count is used up: it can never pay twice")
	assert_false(w.has("boost_used_s"))


func test_care_package_runs_on_play_time() -> void:
	var w: Dictionary = {"index": 77, "name": "Test"}
	var boost_s: float = float(RemoteProgress.care_cfg()["boost_s"])
	GameState.currencies["cubes"] = BigNum.from_float(RemoteProgress.care_cost() * 3.0)
	assert_eq(RemoteProgress.care_block_reason(w), "")
	assert_true(RemoteProgress.send_care(w))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), RemoteProgress.care_cost() * 2.0, 0.01)
	assert_false(RemoteProgress.send_care(w), "one at a time")
	RemoteProgress.add_away(w, 100.0)
	assert_almost_eq(RemoteProgress.boost_left(w), boost_s - 100.0, 0.01)
	assert_almost_eq(RemoteProgress.boost_used(w), 100.0, 0.01)
	RemoteProgress.add_away(w, boost_s)
	assert_eq(RemoteProgress.boost_left(w), 0.0)
	assert_almost_eq(RemoteProgress.boost_used(w), boost_s, 0.01, "the package worked its seconds and no more")
	assert_true(RemoteProgress.send_care(w), "again once it's over")
	GameState.currencies["cubes"] = BigNum.from_float(1.0)
	assert_ne(RemoteProgress.care_block_reason({"index": 78}), "", "needs cubes")


# --- [away] Round planets: the globe save, the estimate, the planet % ---------------------------

## A round planet's save as slice_orbit writes it: the crew in orbit.robots, the HUD planet %'s
## counts and each crew hub's region junk in orbit.crew_regions (OrbitCrews.region_summary).
func _globe_save(pct: Array = [1200, 10000], hubs: Dictionary = {"500": [80000.0, 0.0, 3000, 76000.0], "900": [40000.0, 90.0, 1000, 30000.0]}) -> Dictionary:
	return {"saved_unix": 1000.0, "current_hub": 0,
		"world": {"robots": [{"type": "drip", "tier": 2}]},  # the flat keys of an older save: not read on a globe
		"orbit": {"schema": 1, "planet_id": "ochre",
			"robots": {"v": 1, "robots": [
				{"name": "A", "type": "scoopie", "tier": 1, "hub": 500, "dir": [0, 1, 0]},
				{"name": "B", "type": "haulbug", "tier": 0, "hub": 500, "dir": [0, 1, 0]},
				{"name": "C", "type": "scoopie", "tier": 0, "hub": 900, "dir": [0, 1, 0]}]},
			"crew_regions": {"pct": pct, "hubs": hubs},
			"hub_worlds": {"0": {"hub_level": 3}}}}


func _save_two_worlds(home_save: Dictionary = {}) -> String:
	var keep_dir := SaveManager.dev_dir
	SaveManager._timer = 0.0  # a dev folder turns the autosave on: not in the middle of this test, over slot 0
	SaveManager.dev_dir = "away_sparse_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.profile = CradleMode.from_dict({"current": 2, "worlds": [
		{"index": 0, "slot": 0, "name": "Verdance", "planet": "verdance"},
		{"index": 1, "slot": CradleMode.LEGACY_CHALLENGE_SLOT},
		{"index": 2, "slot": 12, "name": "Ochre", "planet": "ochre"}]})
	var dir := SaveManager.slot_path(0).get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	for w: Dictionary in CradleMode.worlds():
		var save := home_save if w.slot == 0 and not home_save.is_empty() else _globe_save()
		save.orbit.planet_id = w.planet
		assert_true(SaveManager.write_dict(SaveManager.slot_path(w.slot), save))
	return keep_dir


func _restore_save_dir(keep_dir: String) -> void:
	var dir := SaveManager.slot_path(0).get_base_dir()
	for w: Dictionary in CradleMode.worlds():
		DirAccess.remove_absolute(SaveManager.slot_path(w.slot))
	DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(dir.get_base_dir())
	SaveManager.dev_dir = keep_dir
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


func test_partial_second_survives_save_and_counts_once_for_verdance_at_departure() -> void:
	var keep_dir := _save_two_worlds()
	var keep := [SaveManager.slot, GameState.flags, GameState.stats, GameState.world, GameState.districts]
	SaveManager.slot = CradleMode.current_world().slot
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {GameState.current_hub: GameState.world}
	var home: Dictionary = CradleMode.worlds()[0]
	var step := 1.0 / GameState.SIM_HZ
	var minimum := RemoteProgress.min_away_s()
	for i: int in roundi(minimum / step) - 1:
		RemoteProgress.tick(step)
		if i + 1 == int(GameState.SIM_HZ):
			assert_eq(RemoteProgress.away_s(home), 1.0, "ten simulation ticks make a full second")
	RemoteProgress.flush()
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	home = CradleMode.worlds()[0]
	assert_almost_eq(RemoteProgress.away_s(home), minimum - step, 0.000001)
	assert_true(RemoteProgress.landing_claim(home, 0).is_empty())
	var snap := RemoteProgress.snapshot(home)
	assert_eq(RemoteProgress.pending(snap, home).cubes, 0.0, "one tick early earns nothing")
	RemoteProgress.tick(step)  # ascent after the last pad save
	CradleMode.bank()
	assert_eq(RemoteProgress.landing_claim(home, 0).get("seconds"), minimum)
	assert_gt(RemoteProgress.pending(snap, home).cubes, 0.0)
	CradleMode.profile.current = 0
	RemoteProgress.tick(step)
	RemoteProgress.flush()
	RemoteProgress.flush()
	assert_eq(RemoteProgress.away_s(home), minimum)
	assert_eq(RemoteProgress.away_s(CradleMode.worlds()[1]), step, "only the first tick back counts for Ochre")
	SaveManager.slot = keep[0]
	GameState.flags = keep[1]
	GameState.stats = keep[2]
	GameState.world = keep[3]
	GameState.districts = keep[4]
	_restore_save_dir(keep_dir)


func test_sparse_world_list_keeps_local_crew_out_of_remote_rewards_and_telescope() -> void:
	var keep_dir := _save_two_worlds()
	var home: Dictionary = CradleMode.worlds()[0]
	var here := CradleMode.current_world()
	assert_eq(CradleMode.current_index(), 1)
	assert_eq(here.index, 2, "the generated world keeps its original index")
	RemoteProgress.tick(3600.0)
	assert_true(RemoteProgress.landing_claim(here, 0).is_empty(), "playing on Ochre earns no extra landing payout there")
	assert_eq(RemoteProgress.landing_claim(home, 0).get("seconds"), 3600.0)
	var view := autofree(TelescopeView.new()) as TelescopeView
	view._gather()
	var visible := {}
	for entry: Dictionary in view.entries:
		if not entry.world.is_empty():
			visible[entry.world.slot] = [entry.here, entry.visited]
	assert_eq(visible.get(12), [true, false], "Ochre shows You are here")
	assert_eq(visible.get(0), [false, true], "Verdance can be viewed remotely")
	CradleMode.profile.current = 0
	RemoteProgress.tick(3600.0)
	assert_gt(RemoteProgress.estimate_gain(here), 0.0, "Ochre earns work on a real trip to Verdance")
	CradleMode.profile.current = 1
	assert_eq(RemoteProgress.estimate_gain(here), 0.0, "no stale estimate on the way back in")
	assert_eq(RemoteProgress.landing_claim(here, 0).get("seconds"), 3600.0, "only time spent on Verdance counts")
	_restore_save_dir(keep_dir)


func test_globe_snapshot_reads_the_orbit_save() -> void:
	var save: Dictionary = _globe_save()
	var before: String = JSON.stringify(save)
	var s: Dictionary = RemoteProgress.snapshot_from_save(save, {"name": "Ochre", "index": 1, "type": "desert_world"})
	assert_eq(JSON.stringify(save), before, "the save dict is not changed")
	assert_true(bool(s["globe"]))
	assert_false(bool(s["guessed"]))
	assert_eq((s["robots"] as Array).size(), 3, "the globe's crew, not the flat world's")
	assert_eq(str((s["robots"] as Array)[0]["type"]), "scoopie")
	assert_eq(int(s["hub_level"]), 3)
	assert_almost_eq(float(s["share"]), 0.12, 0.0001, "the HUD planet % when it was saved")
	assert_eq((s["hubs"] as Array).size(), 2)
	for h: Dictionary in s["hubs"]:
		if int(h["cell"]) == 500:
			assert_eq((h["robots"] as Array).size(), 2)
			assert_almost_eq(float(h["land_units"]), 80000.0, 0.001)
			assert_eq(int(h["dirty"]), 3000)
	var clean: int = 0
	for i: int in range(1, (s["clean"] as PackedByteArray).size()):
		clean += (s["clean"] as PackedByteArray)[i]
	assert_eq(clean, 4, "the telescope's model: 12% of its 36 hexes")


func test_globe_estimate_is_capped_by_the_junk_left() -> void:
	var s: Dictionary = RemoteProgress.snapshot_from_save(_globe_save([900, 1000], {"500": [50.0, 0.0, 2, 50.0], "900": [0.0, 0.0, 0, 0.0]}))
	var long: Dictionary = RemoteProgress.estimate(s, {"away_s": RemoteProgress.CAP_S})
	assert_almost_eq(float(long["units"]), 50.0, 0.001, "never more than the regions hold")
	assert_almost_eq(float(long["cells"]), 2.0, 0.001)
	assert_almost_eq(float(long["gain"]), 0.002, 0.00001, "2 of 1000 counted cells")
	var none: Dictionary = RemoteProgress.estimate(s, {})
	assert_eq(float(none["gain"]), 0.0, "no play time elsewhere, nothing gained")


func test_whole_cell_preview_follows_partly_cleared_ground_and_the_survey_boundary() -> void:
	var cells := SphereCells.new(6)
	cells.set_junk(0, 0.5)
	cells.set_junk(2, 0.25)
	var list := PackedInt32Array([0, 1, 2, 3, 4, 5])
	var counts := func(c: int) -> bool: return c != 1
	var land := SphereWork.land_summary(cells, list, counts)
	assert_eq(land["dirty"], 5)
	assert_eq(land["runs"].size(), 4, "two runs, including a gap for work outside the survey")
	var save := _globe_save([0, 8757], {"500": [land["land_units"], 0, land["dirty"], land["dirty_units"], land["steps"], land["runs"]]})
	var snap := RemoteProgress.snapshot_from_save(JSON.parse_string(JSON.stringify(save)))
	var hub: Dictionary = snap["hubs"][0]
	assert_eq(hub["cell"], 500)
	var u := SphereWork.UNITS_PER_CELL
	for budget: float in [0.44, 0.46, 1.60, 1.71, 2.75, 4.73, 10.0]:
		var copy := SphereCells.new(6)
		copy.junk = cells.junk.duplicate()
		SphereWork.take_units(copy, null, list, budget * u)
		var actual := 0
		for c: int in list:
			if counts.call(c) and not copy.is_dirty(c):
				actual += 1
		assert_eq(SphereWork.completed_cells(hub, budget * u), actual, "budget %.2f cells" % budget)


func test_unfinished_cells_do_not_add_across_crews_or_change_pay() -> void:
	var hub := {"robots": FLEET, "land_units": 1000.0, "dirty": 10, "dirty_units": 1000.0}
	var seconds := 60.0 / float(CrewRate.fleet_work(FLEET, 1.0)["units"])
	var one := CrewRate.fleet_work(FLEET, seconds)
	var estimate := SphereWork.estimate([hub, hub], seconds)
	assert_gt(2.0 * float(one["units"]), 100.0)
	assert_eq(estimate["cells"], 0.0, "two half-finished cells in an older save count as zero")
	assert_almost_eq(estimate["cubes"], 2.0 * float(one["cubes"]), 0.001)
	hub["runs"] = [0, 61.0]
	estimate = SphereWork.estimate([hub, hub], seconds)
	assert_eq(estimate["cells"], 0.0, "the unfinished first cell at each hub still counts as zero")
	assert_almost_eq(estimate["units"], 2.0 * float(one["units"]), 0.001)


## The two-process campaign_parts trip. Recreate the departure from the
## recorded hub, fleet, time, planet count and remaining junk on return.
func test_campaign_parts_trip_pays_partial_work_without_claiming_a_cell() -> void:
	var cells := SphereCells.new(816)
	var list := PackedInt32Array()
	for c: int in cells.n:
		list.append(c)
	var land := SphereWork.land_summary(cells, list, func(_c: int) -> bool: return true)
	land["cell"] = 143620
	land["robots"] = [{"type": "scoopie", "tier": 0, "role": "clean", "efficiency": 0.6, "unit_rate": 0.441}]
	var truck := {"cell": 99758, "robots": [{"type": "haulbug", "role": "haul"}], "land_units": 100737.0}
	var snap := {"globe": true, "pct_n": 8864, "hubs": [truck, land]}
	var stay := {"away_s": 179.3}
	var preview := RemoteProgress.pending(snap, stay)
	assert_almost_eq(float(preview["waiting_value"]), 17.7910425, 0.000001)
	assert_eq(preview["gain"], 0.0)
	land.erase("runs")  # the original departure used the ten-sample format
	assert_eq(RemoteProgress.pending(snap, stay), preview)
	var real := SphereWork.take_units(cells, null, list, float(preview["units"]))
	assert_eq(real["cells"], 0)
	assert_almost_eq(SphereWork.units_left(cells, list), 51368.46, 0.005)


func _telescope(planet_name: String, snap: Dictionary, stay: Dictionary) -> TelescopeView:
	var view := autofree(TelescopeView.new()) as TelescopeView
	view._left = autofree(Label.new())
	view._right = autofree(Label.new())
	view._care_btn = autofree(Button.new())
	view.entries.append({"name": planet_name, "world": stay})
	view.picked = 0
	view.district = autofree(RemoteDistrict.new()) as RemoteDistrict
	view.district.setup(snap, stay)
	view._refresh_remote()
	return view


func _care_snapshot(rate: float, land: float) -> Dictionary:
	var save := _globe_save([0, 1], {"500": [land, 0.0, 1, land]})
	save.orbit.planet_id = "verdance"
	save.orbit.robots.robots = [
		{"type": "scoopie", "hub": 500, "unit_rate": rate, "efficiency": 1.0},
		{"type": "haulbug", "hub": 500}]
	return RemoteProgress.snapshot_from_save(save)


func test_second_package_cannot_charge_after_the_first_exhausts_the_boost() -> void:
	var snap := _care_snapshot(10.0, 50000.0)
	var stay := {"planet": "verdance", "away_s": 300.0, "boost_used_s": 300.0}
	var once := RemoteProgress.pending(snap, stay, 300.0)
	var twice := RemoteProgress.pending(snap, {"away_s": 600.0, "boost_used_s": 600.0})
	assert_almost_eq(once.units, twice.units, 0.00001)
	assert_almost_eq(once.cubes, twice.cubes, 0.00001)
	GameState.currencies.cubes = BigNum.from_float(RemoteProgress.care_cost())
	var original := stay.duplicate()
	var view := _telescope("Verdance", snap, stay)
	view._hint = autofree(Label.new())
	var reason := view._care_btn.tooltip_text
	assert_ne(reason, "")
	view._on_care()
	assert_eq(view._hint.text, reason)
	assert_eq(stay, original)
	assert_eq(GameState.get_currency("cubes").to_float(), RemoteProgress.care_cost())


func test_care_protects_the_last_pile_but_allows_an_earlier_partial_clear() -> void:
	GameState.currencies.cubes = BigNum.from_float(RemoteProgress.care_cost())
	var stay := {"away_s": 300.0, "boost_used_s": 300.0}
	# This crew will finish within five minutes either way, but a
	# second package gets the last unit cleared sooner.
	var snap := _care_snapshot(1.0, 301.0)
	assert_eq(RemoteProgress.care_block_reason(stay, snap), "")
	assert_false(RemoteProgress.send_care(stay, _care_snapshot(1.0, 300.0)), "already cleared")
	assert_false(RemoteProgress.send_care({"away_s": RemoteProgress.CAP_S}, _care_snapshot(1.0, 1e6)))
	assert_false(RemoteProgress.send_care({"away_s": 0.0}, _care_snapshot(1.0, 10.0)), "cleared before the minimum stay")
	assert_eq(GameState.get_currency("cubes").to_float(), RemoteProgress.care_cost())
	var trial := stay.duplicate()
	var stats := GameState.stats
	GameState.stats = stats.duplicate()
	assert_true(RemoteProgress.send_care(trial, snap))
	GameState.stats = stats
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	RemoteProgress.add_away(trial, 0.1)
	assert_gt(RemoteProgress.pending(snap, trial).units, RemoteProgress.pending(snap, stay, 0.1).units)


func test_telescope_counts_the_whole_verdance_fleet_at_both_zoom_levels() -> void:
	var save := _globe_save()
	save.orbit.planet_id = "verdance"
	var roster: Array = save.orbit.robots.robots
	while roster.size() < 16:
		roster.append({"type": "scoopie", "tier": 1, "hub": 500})
	save.flags = {"fabricator": {"verdance": {"built": true, "cur": "scoopie", "paid": {"cubes": 100}, "t": 0.5}}}
	var snap := RemoteProgress.snapshot_from_save(save)
	var stay := {"planet": "verdance", "away_s": 300.0}
	var earnings := RemoteProgress.pending(snap, stay)
	var view := _telescope("Verdance", snap, stay)
	assert_eq(view.district.bots.size(), RemoteDistrict.MAX_BOTS)
	assert_lt(view.district.bots.size(), roster.size())
	assert_string_contains(TelescopeView._globe_info(view.entries[0], snap), "16 robots")
	assert_string_contains(view._left.text, "16 robots")
	for bot: Dictionary in view.district.bots:
		bot.state = "idle"
	view._refresh_remote()
	assert_string_contains(view._left.text, "16 robots", "the model and unfinished order do not change the crew count")
	assert_eq(RemoteProgress.pending(snap, stay), earnings)


func test_telescope_separates_verdance_land_from_tool_credit_at_both_zoom_levels() -> void:
	var save := _globe_save([8000, 10000], {"500": [40000.0, 0.0, 1000, 30000.0], "900": [40000.0, 90.0, 1000, 30000.0]})
	var keep_dir := _save_two_worlds(save)
	var home: Dictionary = CradleMode.worlds()[0]
	Homeward.state().pct.verdance = 0.68
	var snap := RemoteProgress.snapshot(home)
	var en := {"world": home, "name": "Verdance", "id": "verdance"}
	for detailed: bool in [false, true]:
		var info := TelescopeView._globe_info(en, snap, detailed)
		assert_string_contains(info, "80.00% clean" if detailed else "80% clean")
		assert_string_contains(info, "68.00% restored" if detailed else "68% restored")
		assert_string_contains(info, StoryArc.tool_goal("deep_drill"))
		assert_string_contains(info, "3 robots")
	var map: SystemMap = autofree(SystemMap.new())
	assert_eq(map._progress_label(0, Homeward.clean_share(0)), "80.00% clean  ·  68.00% restored")
	home.away_s = 3600.0
	var away := TelescopeView._globe_info(en, snap, true)
	assert_string_contains(away, "Planet ~", "parked crews still advance the land survey")
	assert_false(away.contains("~68.00%"), "the drill limit is already on record")
	var label := map._progress_label(0, Homeward.clean_share(0))
	assert_true(label.begins_with("~"), "mark the new crew work as an estimate")
	assert_true(label.ends_with("clean  ·  68.00% restored"), "paid credit stays exact")
	Homeward.techs().append("deep_drill")
	var raised := TelescopeView._globe_info(en, snap, true)
	assert_string_contains(raised, "80.00% restored")
	assert_string_contains(raised, StoryArc.tool_goal("tide_pump"))
	assert_false(raised.contains(StoryArc.tool_goal("deep_drill")))
	_restore_save_dir(keep_dir)


func _check_scope_layout(view: TelescopeView, lang: String) -> void:
	var screen := view.get_viewport().get_visible_rect().grow(1.0)
	var seen: Array[Rect2] = []
	for label: Label in [view._title, view._left, view._right, view._hint]:
		var rect := label.get_global_rect()
		assert_true(screen.encloses(rect), lang + " " + label.text)
		assert_eq(label.get_visible_line_count(), label.get_line_count(), lang + " " + label.text)
		for prior: Rect2 in seen:
			assert_false(prior.intersects(rect), lang + " overlapping readings")
		seen.append(rect)
	var previous: Button
	for button: Button in view._bar.get_children():
		var rect := button.get_global_rect()
		assert_true(screen.encloses(rect), lang + " " + button.text)
		for prior: Rect2 in seen:
			assert_false(prior.intersects(rect), lang + " overlap at " + button.text)
		seen.append(rect)
		if previous:
			assert_eq(previous.get_node_or_null(previous.focus_neighbor_right), button)
			assert_eq(button.get_node_or_null(button.focus_neighbor_left), previous)
		previous = button


func test_telescope_readings_and_navigation_fit_at_720p_with_150_percent_interface() -> void:
	var keep_dir := _save_two_worlds(_globe_save([8000, 10000]))
	var locale := TranslationServer.get_locale()
	var home: Dictionary = CradleMode.worlds()[0]
	home.away_s = 3600.0
	home.boost_left_s = 179.0
	Homeward.state().pct.verdance = 0.68
	var screen := SubViewport.new()
	screen.size = Vector2i(853, 480)
	add_child_autofree(screen)
	var view := TelescopeView.new()
	screen.add_child(view)
	view._build()
	view._root.show()
	for lang: String in Settings.SYSTEM_LOCALES:
		TranslationServer.set_locale(lang)
		view._show_system()
		await wait_process_frames(6)
		assert_eq(view._bar.get_child_count(), 6, lang + " five planets and Close")
		var first := view._bar.get_child(0) as Button
		var last := view._bar.get_child(-1) as Button
		assert_gt(last.position.y, first.position.y, lang + " wrap the controls")
		assert_string_contains(view._right.text, StoryArc.tool_goal("deep_drill"))
		_check_scope_layout(view, lang)
		view._zoom_to(view._first.get_index(), true)
		await wait_process_frames(6)
		assert_eq(view._bar.get_child_count(), 4, lang + " remote controls")
		assert_string_contains(view._left.text, "68.00%")
		assert_string_contains(view._left.text, StoryArc.tool_goal("deep_drill"))
		var pay := RemoteProgress.pending(view.district.snap, home)
		assert_string_contains(view._right.text, Currencies.local_amount(pay.cubes + pay.waiting_value, "verdance"))
		_check_scope_layout(view, lang)
	TranslationServer.set_locale(locale)
	_restore_save_dir(keep_dir)


func test_live_telescope_piles_follow_the_same_paid_work_as_the_readout() -> void:
	# Open before the first payable second, leave the view up through a
	# care package and compare it with a fresh look after a long stay.
	var save := _globe_save()
	for bot: Dictionary in save.orbit.robots.robots:
		bot.merge({"unit_rate": 10.0, "efficiency": 1.0})
	var snap := RemoteProgress.snapshot_from_save(save)
	var stay := {"planet": "ochre", "away_s": RemoteProgress.min_away_s() - 1.0, "boost_left_s": 300.0}
	var view := _telescope("Ochre", snap, stay)
	var district := view.district
	district._process(0.5)
	assert_eq(district.live_units(), 0.0, "watching an animation cannot earn an early payout")
	RemoteProgress.add_away(stay, 1.0)
	view._refresh_remote()
	assert_gt(district.live_units(), 0.0, "the view starts without needing to close and reopen")
	RemoteProgress.add_away(stay, 299.0)
	view._refresh_remote()
	var pending := RemoteProgress.pending(snap, stay)
	var money := float(pending.cubes) + float(pending.waiting_value)
	assert_string_contains(view._right.text, Currencies.local_amount(money, "ochre"))
	assert_eq(district.live_units(), float(pending.units), "only the capped boost appears")
	RemoteProgress.add_away(stay, RemoteProgress.CAP_S)
	view._refresh_remote()
	var fresh := autofree(RemoteDistrict.new()) as RemoteDistrict
	fresh.setup(snap, stay)
	assert_eq(district.state, fresh.state)
	assert_eq(district.prog, fresh.prog)
	assert_eq(district.live_units(), fresh.live_units())
	district._process(0.5)
	assert_eq(district.live_units(), 120000.0, "the crew has exhausted its reachable land")


func test_telescope_only_shows_work_that_landing_would_credit() -> void:
	var snap: Dictionary = RemoteProgress.snapshot_from_save(_globe_save())
	var minimum: float = RemoteProgress.min_away_s()
	var w: Dictionary = {"away_s": minimum - 1.0, "boost_used_s": 10.0}
	var early := RemoteProgress.pending(snap, w)
	for key: String in ["units", "cubes", "waiting_value", "gain"]:
		assert_eq(float(early[key]), 0.0, "no %s credited before the minimum" % key)
	assert_eq(RemoteProgress.away_s(w), minimum - 1.0, "the preview preserves the timer")
	var ahead := RemoteProgress.pending(snap, w, 1.0)
	RemoteProgress.add_away(w, 1.0)
	assert_gt(float(ahead["units"]), 0.0)
	assert_eq(RemoteProgress.pending(snap, w), ahead, "the full stay counts at the threshold")


func test_globe_estimate_follows_the_arrival_maths() -> void:
	var s: Dictionary = RemoteProgress.snapshot_from_save(_globe_save([0, 100000], {"500": [1e9, 0.0, 99999, 1e9], "900": [1e9, 0.0, 0, 0.0]}))
	var w: Dictionary = {"away_s": 3600.0}
	var e: Dictionary = RemoteProgress.estimate(s, w)
	var land_500: Dictionary = CrewRate.fleet_work([{"type": "scoopie", "tier": 1}, {"type": "haulbug", "tier": 0}], 3600.0, 1e9, RemoteProgress.factor())
	var land_900: Dictionary = CrewRate.fleet_work([{"type": "scoopie", "tier": 0}], 3600.0, 1e9, RemoteProgress.factor())
	assert_almost_eq(float(e["units"]), float(land_500["units"]) + float(land_900["units"]), 0.01, "each hub's crew on its own region, at factor()")
	var m: float = float(s.get("trade_mult", 1.0))  # [O021] arrive() pays the planet's trade multiplier
	assert_almost_eq(float(e["cubes"]) + float(e["waiting_value"]), (float(land_500["cubes"]) + float(land_900["waiting_value"])) * m, 0.01,
		"hub 900 has no hauler: its bales wait (paid all the same)")
	var capped: Dictionary = RemoteProgress.estimate(s, {"away_s": RemoteProgress.CAP_S * 3.0})
	var at_cap: Dictionary = RemoteProgress.estimate(s, {"away_s": RemoteProgress.CAP_S})
	assert_almost_eq(float(capped["units"]), float(at_cap["units"]), 0.001, "CAP_S of play at most")
	assert_eq(RemoteProgress.pending(s, w), e, "the telescope's pending is the same estimate on a globe")


## The estimate on the save's numbers lands within a cell or two of what catch_up really cleans.
func test_globe_estimate_matches_the_real_catch_up() -> void:
	var g := SphereGrid.new()
	g.generate(5)
	g.radius_m = SphereGrid.radius_for(5, 10.0)
	var cells := SphereCells.new(g.cell_count())
	var hub: int = 300
	var rings: int = 6
	var list: PackedInt32Array = SphereWork.region(g, cells, hub, rings)
	for i: int in list.size():  # Lumi already scooped a few near the hub, some only half
		if i < 6:
			cells.set_junk(list[i], 0.0)
		elif i < 14:
			cells.set_junk(list[i], 0.5)
	var dirty: int = 0
	var du: float = 0.0
	var ok0: int = 0
	for c: int in list:
		if cells.is_dirty(c):
			dirty += 1
			du += cells.junk[c] * SphereWork.UNITS_PER_CELL
		else:
			ok0 += 1
	var fleet: Array = [{"type": "scoopie", "tier": 1}, {"type": "scoopie", "tier": 0}, {"type": "haulbug", "tier": 0}]
	var steps: Array = SphereWork.clean_steps(cells, list, func(_c: int) -> bool: return true)
	assert_eq(steps.size(), SphereWork.STEPS)
	var est: Dictionary = SphereWork.estimate([{"cell": hub, "robots": fleet, "land_units": SphereWork.units_left(cells, list),
		"water_units": 0.0, "dirty": dirty, "dirty_units": du, "steps": steps}], 1800.0, 0.5)
	var plain: float = SphereWork.cells_for_units(float(est["units"]), dirty, du, [])
	var real: Dictionary = SphereWork.catch_up(g, cells, null, [{"cell": hub, "robots": fleet, "rings": rings}], 1800.0, "verdance", 0.5)
	var ok1: int = 0
	for c: int in list:
		ok1 += 0 if cells.is_dirty(c) else 1
	assert_gt(ok1 - ok0, 3, "the crew cleaned whole cells")
	assert_almost_eq(float(est["units"]), float(real["units"]), 0.01)
	assert_almost_eq(float(est["cubes"]), float(real["cubes"]), 0.01)
	assert_almost_eq(float(est["cells"]), float(ok1 - ok0), 1.5, "estimated %.1f cells, cleaned %d" % [float(est["cells"]), ok1 - ok0])
	assert_lt(plain, float(est["cells"]), "without the steps (an older save) the half-scooped cells are missed: %.1f" % plain)
	assert_almost_eq(SphereWork.cells_for_units(1e9, dirty, du, steps), float(dirty), 0.001, "never more than the dirty cells")


## An older globe save without crew_regions: the crew is still read, the regions are guessed from
## its cells (as dirty as the whole planet), and its saved % does not count (saved_pct -1).
func test_older_globe_save_is_guessed_from_its_cells() -> void:
	var save: Dictionary = _globe_save()
	(save["orbit"] as Dictionary).erase("crew_regions")
	var n: int = 2000
	var junk := PackedFloat32Array()
	junk.resize(n)
	junk.fill(1.0)
	var st := PackedByteArray()
	st.resize(n)
	for i: int in 500:  # a quarter clean
		junk[i] = 0.0
		st[i] = 1
	(save["orbit"] as Dictionary)["cells_n"] = n
	(save["orbit"] as Dictionary)["cells"] = {"n": n, "junk": Marshalls.raw_to_base64(junk.to_byte_array()), "state": Marshalls.raw_to_base64(st)}
	var s: Dictionary = RemoteProgress.snapshot_from_save(save)
	assert_true(bool(s["guessed"]))
	assert_eq((s["robots"] as Array).size(), 3)
	assert_almost_eq(float(s["share"]), 0.25, 0.01, "the planet's clean share")
	var e: Dictionary = RemoteProgress.estimate(s, {"away_s": 3600.0})
	assert_gt(float(e["gain"]), 0.0)


## The system map's number: a visited planet's saved % plus its crews' away work, from its save on
## disk, recomputed when the count moves, nothing under min_away_s or on the world Lumi stands on.
func test_estimate_gain_reads_the_planet_save() -> void:
	var keep_dir: String = SaveManager.dev_dir
	SaveManager.dev_dir = "away_test"
	CradleMode.profile = CradleMode.default_profile()
	var w: Dictionary = Homeward.make_planet_world(1)
	var p: String = SaveManager.slot_path(int(w["slot"]))
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	assert_true(SaveManager.write_dict(p, _globe_save()))
	w["away_s"] = 60.0
	assert_eq(RemoteProgress.estimate_gain(w), 0.0, "under min_away_s: landing would pay nothing")
	w["away_s"] = 3600.0
	var g1: float = RemoteProgress.estimate_gain(w)
	assert_gt(g1, 0.0)
	assert_almost_eq(g1, float(RemoteProgress.estimate(RemoteProgress.snapshot(w), w)["gain"]), 0.000001)
	assert_almost_eq(RemoteProgress.saved_pct(w), 0.12, 0.0001)
	assert_almost_eq(Homeward.planet_clean(1), 0.12 + g1, 0.000001, "saved % + the crews' work since")
	assert_true(Homeward.projected(1))
	var en := {"world": w, "name": "Ochre", "id": "ochre"}
	var snap := RemoteProgress.snapshot(w)
	assert_string_contains(TelescopeView._globe_info(en, snap), "~", "the orrery marks live estimates")
	assert_string_contains(TelescopeView._globe_info(en, snap, true), "~", "the close view marks the same estimates")
	CradleMode.profile["current"] = 1
	Homeward.hud_override = 0.2
	assert_false(Homeward.projected(1), "the active world cannot show an old away estimate")
	assert_eq(Homeward.clean_share(1), 0.2)
	assert_string_contains(TelescopeView._globe_info(en, snap, true), "20.00%")
	assert_false(TelescopeView._globe_info(en, snap, true).contains("~"))
	Homeward.hud_override = 0.99999
	var capped := TelescopeView._globe_info(en, snap, true)
	assert_string_contains(capped, "75.00% restored", "limited by the Tide Pump")
	assert_string_contains(capped, StoryArc.tool_goal("tide_pump"))
	Homeward.techs().append_array(["tide_pump", "heat_core"])
	assert_string_contains(TelescopeView._globe_info(en, snap, true), "99.99%", "never rounds up to 100%")
	assert_false(TelescopeView._globe_info(en, snap, true).contains(StoryArc.tool_goal("tide_pump")))
	Homeward.hud_override = -1.0
	CradleMode.profile["current"] = 0
	w["away_s"] = 7200.0
	assert_gt(RemoteProgress.estimate_gain(w), g1, "more play elsewhere, more cleaned")
	DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(p.get_base_dir())
	DirAccess.remove_absolute(p.get_base_dir().get_base_dir())
	SaveManager.dev_dir = keep_dir
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


## The one line on landing: the planet % the robots cleaned and what they earned.
func test_arrival_line_says_the_planet_pct_and_the_cubes() -> void:
	var t: String = RemoteProgress.arrival_text({"cubes": 1240.0, "waiting_value": 0.0, "pct_gain": 0.04}, "Verdance")
	assert_string_contains(t, "4%")
	assert_string_contains(t, "Verdance")
	assert_string_contains(t, Currencies.local_unit(), "the planet's own money, in a sentence")
	assert_false(t.to_lower().contains("while you were away"), "Lumi and WREN were away together")
	var t2: String = RemoteProgress.arrival_text({"cubes": 50.0, "waiting_value": 0.0, "pct_gain": 0.0}, "Verdance")
	assert_false(t2.contains("%"), "no 0% claim when no hex turned clean")


func test_unfinished_landing_retries_only_before_destination_checkpoint() -> void:
	var claim := RemoteProgress.landing_claim({"away_s": 240.0, "boost_used_s": 45.0}, 0)
	var w := {"landing_claim": claim}
	assert_eq(RemoteProgress.landing_claim(w, 0), claim, "during descent the slot still holds its pre-flight balance")
	assert_true(RemoteProgress.landing_claim(w, 1).is_empty(), "a saved payout never repeats")
	RemoteProgress.add_away(w, 180.0)
	var next := RemoteProgress.landing_claim(w, 1)
	assert_eq(next, {"id": 2, "seconds": 180.0, "boost": 0.0, "upto": 180.0})  # [o169] the claim records how far it pays


## A crew left at 15% must not clean on at full speed far past 30%, where it is slower with Lumi there.
func test_a_long_trip_eases_as_the_planet_gets_cleaner() -> void:
	var before := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	var fleet: Array = []
	for i: int in 12:
		fleet.append({"type": "scoopie", "tier": 2, "role": "clean"})
	var snap := {"planet_id": "tidewell", "globe": true, "pct_ok": 1500, "pct_n": 10000, "robots": fleet,
		"hubs": [{"cell": 5, "robots": fleet, "land_units": 8500.0 * SphereWork.UNITS_PER_CELL, "water_units": 0.0,
			"dirty": 8500, "dirty_units": 8500.0 * SphereWork.UNITS_PER_CELL, "steps": [], "runs": []}]}
	Homeward.state()["pct"]["tidewell"] = 0.15
	RemoteProgress._eased.clear()
	Ways.slow_after_fifteen()
	assert_almost_eq(RemoteProgress.eased_seconds(snap, 200.0), 200.0, 0.01, "a short trip is as before")
	var last := 0.0
	for t: float in [600.0, 3600.0, 3601.0, 7200.0, 30000.0, RemoteProgress.CAP_S]:
		var e := RemoteProgress.eased_seconds(snap, t)
		assert_gt(e, last, "more time never gives less")
		assert_lte(e, t)
		assert_gte(e, t * SphereCrew.late_pace_at("tidewell", 1.0) - 0.01)
		last = e
	assert_lt(last, RemoteProgress.CAP_S * 0.9)
	assert_eq(RemoteProgress.eased_seconds(snap, 3601.0), RemoteProgress.eased_seconds(snap.duplicate(), 3601.0), "what is kept of a longer trip gives the same")
	# The map and the goal card ask every second: an hour of asking must not work the whole trip out each time.
	RemoteProgress.eased_seconds(snap, 36000.0)
	var steps: int = (RemoteProgress._eased["tidewell"]["sums"] as PackedFloat64Array).size()
	RemoteProgress.eased_seconds(snap, 36001.0)
	assert_eq((RemoteProgress._eased["tidewell"]["sums"] as PackedFloat64Array).size(), steps)
	assert_true(is_same(RemoteProgress._eased["tidewell"]["snap"], snap))
	Homeward.state()["pct"]["tidewell"] = 0.6
	assert_almost_eq(RemoteProgress.eased_seconds(snap, 7200.0), 7200.0, 0.01, "the robots' own rate already holds the pace")
	Homeward.state()["pct"]["verdance"] = 0.2
	snap["planet_id"] = "verdance"
	assert_almost_eq(RemoteProgress.eased_seconds(snap, 7200.0), 7200.0, 0.01, "Verdance never slows")
	SphereCrew._late_cfg.clear()
	CradleMode.profile = before


## Three hours away paid 566 million Salt on Tidewell when Lumi owned 8.7 million.
func test_a_long_trip_pays_for_the_next_bases_not_for_the_whole_planet() -> void:
	for pid: String in ["ochre", "tidewell", "rime", "anvil"]:
		var built := [1, 1, 1, 1, 1, 1, 1, 0, 0, 0]
		var next := float(Hub.far_cost(6, Homeward.planet_index(pid))["cubes"])
		assert_almost_eq(RemoteProgress.away_pay(next, 0.0, pid, built), next, 1.0, pid + ": a trip pays in full towards the next base")
		var long_trip := RemoteProgress.away_pay(next * 230.0, next * 3.5, pid, built)
		assert_between(long_trip, next * 4.0, next * 20.0, pid)
		var balance := next
		for i: int in 50:
			balance += RemoteProgress.away_pay(next * 0.4, balance, pid, built)
		assert_almost_eq(balance / next, 1.0 + RemoteProgress.away_pay(next * 20.0, next, pid, built) / next, 0.01, pid + ": short trips add up")
	assert_eq(RemoteProgress.away_pay(5e8, 1e7, "verdance", [1, 1, 1]), 5e8, "Verdance as before")
