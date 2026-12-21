extends GutTest
## [scope] Remote progress maths (systems/remote_progress.gd) and its caps.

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


func test_globe_estimate_follows_the_arrival_maths() -> void:
	var s: Dictionary = RemoteProgress.snapshot_from_save(_globe_save([0, 100000], {"500": [1e9, 0.0, 99999, 1e9], "900": [1e9, 0.0, 0, 0.0]}))
	var w: Dictionary = {"away_s": 3600.0}
	var e: Dictionary = RemoteProgress.estimate(s, w)
	var land_500: Dictionary = CrewRate.fleet_work([{"type": "scoopie", "tier": 1}, {"type": "haulbug", "tier": 0}], 3600.0, 1e9, RemoteProgress.factor())
	var land_900: Dictionary = CrewRate.fleet_work([{"type": "scoopie", "tier": 0}], 3600.0, 1e9, RemoteProgress.factor())
	assert_almost_eq(float(e["units"]), float(land_500["units"]) + float(land_900["units"]), 0.01, "each hub's crew on its own region, at factor()")
	assert_almost_eq(float(e["cubes"]) + float(e["waiting_value"]), float(land_500["cubes"]) + float(land_900["waiting_value"]), 0.01,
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
