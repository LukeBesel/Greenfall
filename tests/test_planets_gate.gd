extends GutTest
## The cleanup threshold stays independent of workshop repairs. New Verdance
## globes need both before fitting the Orbital drive. Old saves and visited
## planets retain their routes.

const Ways := preload("res://tests/support/ways.gd")

var _profile: Dictionary
var _flags: Dictionary
var _cubes: Variant
var _parts: Variant
var _orbit: Dictionary
var _stats: Dictionary
var _persist: bool


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	_cubes = GameState.get_currency("cubes")
	_parts = GameState.get_currency("parts")
	_orbit = GameState.orbit
	_stats = GameState.stats.duplicate(true)
	_persist = CradleMode.persist
	GameState.orbit = {}
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.hud_override = -1.0


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.flags = _flags
	GameState.currencies["cubes"] = _cubes
	GameState.currencies["parts"] = _parts
	GameState.orbit = _orbit
	GameState.stats = _stats
	CradleMode.persist = _persist
	Homeward.hud_override = -1.0


func test_every_planet_is_open() -> void:
	for k: int in Homeward.planets().size():
		assert_true(Homeward.planet_open(k), "%s is open" % Homeward.planet_name(k))
	assert_false(Homeward.next_closed(), "nothing ends the game early on Verdance")
	assert_eq(Homeward.hidden_builds(), [], "the telescope is offered again")


func test_the_globe_uses_its_own_terrain_and_keeps_tidewell_water_travel() -> void:
	var grid := SphereGrid.for_hex_size(3)
	var field := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	var world := Node3D.new()
	add_child_autofree(world)
	OchreEnv.apply(world, field, PlanetEnvs.entry("ochre"))
	assert_null(world.get_node_or_null("OchreEnv"), "no second pit inside the planet")
	RimeEnv.apply(world, field, PlanetEnvs.entry("rime"))
	assert_null(world.get_node_or_null("RimeEnv"), "the spherical Rime sky stays in charge")
	AnvilEnv.apply(world, field, PlanetEnvs.entry("anvil"))
	assert_null(world.get_node_or_null("AnvilEnv"), "no district range limit on approach")
	for planet: String in ["ochre", "tidewell", "rime", "anvil"]:
		var shader: Dictionary = SkyDirector.load_planet_sky(planet).get("shader", {})
		var key := "tide_on" if planet == "tidewell" else planet + "_on"
		assert_gt(float(shader.get(key, 0.0)), 0.0, planet + " has a dedicated globe sky")
	assert_false(world.has_meta("hover_water"))
	TidewellEnv.apply(world, field, PlanetEnvs.entry("tidewell"))
	assert_null(world.get_node_or_null("TidewellEnv"), "the district's ocean cannot take over the landing animation")
	assert_true(world.has_meta("hover_water"), "the pilot still crosses Tidewell's ocean")


func test_each_planet_but_the_last_has_a_departure_threshold() -> void:
	var n: int = Homeward.planets().size()
	for k: int in range(0, n - 1):
		assert_almost_eq(Homeward.leave_pct(k), [0.15, 0.25, 0.25, 0.10][k], 0.0001, "%s has its own threshold" % Homeward.planet_name(k))
		var lv: Dictionary = Homeward.planet_def(k).get("leave", {})
		assert_ne(str(lv.get("toast", "")), "", "%s has WREN's line for the moment" % Homeward.planet_name(k))
	assert_eq(Homeward.leave_pct(n - 1), 0.0, "the last planet opens nothing")


func test_verdance_gate_follows_the_hud_percent() -> void:
	assert_eq(Homeward.current_planet(), 0)
	Homeward.hud_override = 0.14
	assert_false(Homeward.leave_ready(0))
	assert_false(Homeward.system_open(), "the system map stays shut below 15%")
	assert_false(StoryArc.leave_open(0), "no exit beat yet")
	var why: String = Homeward.drive_blocker()
	assert_string_contains(why, "15%", "the drive says what to do")
	assert_string_contains(why, "Verdance")
	assert_string_contains(why, "14%", "and how far along it is")
	Homeward.hud_override = 0.15
	assert_true(Homeward.leave_ready(0))
	assert_true(Homeward.system_open(), "15% opens the system map and the drive")
	assert_true(StoryArc.leave_open(0), "WREN's leave line plays")
	assert_eq(Homeward.progress_blocker(Homeward.drive_def(5)), "")


func test_verdance_survey_readings_reach_15_percent_on_the_departure_cell() -> void:
	var expected := {1280: "14.66", 1308: "14.98", 1309: "15.00"}
	for cleared: int in expected:
		var counts := Vector2i(cleared, 8726)
		var share := float(cleared) / counts.y
		Homeward.hud_override = share
		var ready := cleared >= 1309
		assert_eq(Homeward.leave_ready(0), ready)
		assert_eq(HUD.fmt_small_pct(share * 100.0), expected[cleared])
		assert_eq(TelescopeView._percent_number(share, true, false), expected[cleared])
		assert_eq(TelescopeView._percent_number(share, false, false), "15" if ready else "14")
		var target := Homeward.leave_pct(0)
		assert_eq(Objectives.survey_progress(counts, target, false)[1], "%s%% / 15%%" % expected[cleared])
		assert_eq(Objectives.survey_progress(counts, target, true)[1], "%s%%  ·  %d / 1309" % [expected[cleared], cleared])
		assert_eq(Homeward.leave_text(0), Homeward.planet_name(0) + " · " + tr("Clean %d%% of base areas (%d%% now)") % [15, 15 if ready else 14])


func test_departure_blocker_never_reports_15_percent_before_the_gate_opens() -> void:
	Homeward.state()["pct"]["verdance"] = 0.1499995
	Homeward.hud_override = 0.14
	assert_false(Homeward.leave_ready(0))
	assert_eq(Homeward.departure_blocker(0), Homeward.planet_name(0) + " · " + tr("Clean %d%% of base areas (%d%% now)") % [15, 14])


func test_six_bases_alone_no_longer_open_the_way() -> void:
	Homeward.hud_override = 0.14
	Homeward.mark_beat(StoryArc.exit_beat(0))
	assert_false(Homeward.charted(1, [0.14, 0.0, 0.0, 0.0, 0.0]), "an old exit beat does not chart Ochre below 15%")


func _workshops() -> void:
	GameState.flags = {"verdance_repair_route": true, "rocket_tier": 3}
	GameState.orbit["rocket_owned"] = true
	for e: Dictionary in HubPlan.entries("verdance"):
		var site := int(e["site"])
		if not e.has("piece"):
			continue
		HubPlan.state(site)["woken"] = true
		GameState.flags["rocket_piece_" + str(e["piece"]["id"])] = true
	GameState.currencies["cubes"] = BigNum.from_float(1.0e9)
	GameState.currencies["parts"] = BigNum.from_float(1.0e9)


func test_first_flight_waits_for_the_workshops_even_if_cleanup_finishes_first() -> void:
	_workshops()
	Homeward.hud_override = 0.15
	Homeward.state()["answered"] = true
	HubPlan.state(5)["woken"] = true
	HubPlan.state(7)["woken"] = false
	assert_true(Homeward.leave_ready(0), "the percentage itself is high enough")
	assert_eq(HubPlan.woken_count("verdance"), 5, "the optional depot cannot replace Gantry")
	assert_string_contains(Homeward.drive_blocker(), "Gantry Works")
	assert_false(StoryArc.leave_open(0))
	assert_false(Homeward.system_open())
	assert_false(Homeward.discovered(1))
	assert_true(Homeward.spot(1), "the telescope can still spot a locked destination")
	assert_false(Homeward.spot(1), "spotting cannot be redeemed twice")
	assert_string_contains(SystemMap.launch_blocker(null, 1), "Gantry Works")
	assert_false(Homeward.buy_drive())
	assert_false(Homeward.first_launch_allowed(1))
	assert_false(Homeward.travel_to_planet(1, null))
	assert_eq(CradleMode.worlds().size(), 1)
	HubPlan.state(7)["woken"] = true
	GameState.flags["rocket_frame_bent"] = true
	assert_string_contains(Homeward.drive_blocker(), "Gantry Works")
	GameState.flags.erase("rocket_frame_bent")
	GameState.flags.erase("rocket_piece_cell")
	assert_string_contains(Homeward.drive_blocker(), "Fairground")
	GameState.flags["rocket_piece_cell"] = true
	assert_true(StoryArc.leave_open(0))
	assert_true(Homeward.system_open())
	assert_string_contains(SystemMap.launch_blocker(null, 1), "drive")
	assert_false(Homeward.first_launch_allowed(1))
	assert_true(Homeward.buy_drive())
	assert_true(Homeward.first_launch_allowed(1))
	assert_eq(SystemMap.launch_blocker(null, 1), "")


func test_first_flight_waits_for_cleanup_and_visited_planets_stay_open_both_ways() -> void:
	_workshops()
	Homeward.hud_override = 0.14
	assert_false(StoryArc.leave_open(0))
	assert_string_contains(Homeward.drive_blocker(), "15%")
	assert_false(Homeward.first_launch_allowed(1))
	Homeward.hud_override = 0.15
	assert_true(Homeward.buy_drive())
	CradleMode.worlds().append({"index": 1, "planet": "ochre", "slot": 1})
	CradleMode.profile["current"] = 1
	Homeward.hud_override = 0.0
	GameState.orbit.clear()
	assert_true(Homeward.system_open())
	assert_eq(SystemMap.launch_blocker(null, 0), "", "no cleanup is needed to fly straight back")
	assert_ne(SystemMap.launch_blocker(null, 2), "", "this does not open the next new planet")
	CradleMode.profile["current"] = 0
	assert_true(Homeward.unlocked(1), "a visited planet retains its route even after a stale save")
	assert_eq(SystemMap.launch_blocker(null, 1), "")


func test_landing_owns_the_ship_before_touchdown_and_does_not_move_a_saved_ship() -> void:
	GameState.flags = {}
	assert_false(OrbitSites.prepare_arrival())
	assert_false(GameState.orbit.has("rocket_owned"), "no free ship on Verdance")
	Homeward.state()["drive"] = 5
	CradleMode.worlds().append({"index": 1, "planet": "ochre", "slot": 1})
	CradleMode.profile["current"] = 1
	GameState.flags["arrived_from_rocket"] = true
	assert_true(OrbitSites.prepare_arrival())
	assert_false(GameState.flags.has("arrived_from_rocket"))
	assert_eq(SliceOrbit.kept_keys(GameState.orbit), {"rocket_owned": true, "rocket_site": 0})
	GameState.orbit["rocket_site"] = 3
	var pilot := {"at": [1, 0, 0, 0.1], "fwd": [0, 1, 0], "cargo": {"parts": 3}}
	GameState.orbit["lumi"] = pilot.duplicate(true)
	assert_false(OrbitSites.prepare_arrival())
	assert_eq(GameState.orbit["rocket_site"], 3, "Continue leaves a local hop at its saved destination")
	assert_eq(GameState.orbit["lumi"], pilot, "Continue restores Lumi on the same pad")
	GameState.orbit.clear()
	assert_false(OrbitSites.prepare_arrival(), "recover an interrupted arrival without replaying it")
	assert_true(Hub.rocket_built())
	CradleMode.profile["current"] = 0
	GameState.flags["arrived_from_rocket"] = true
	GameState.orbit["rocket_site"] = 4
	GameState.orbit["lumi"] = pilot.duplicate(true)
	assert_true(OrbitSites.prepare_arrival())
	assert_eq(GameState.orbit["rocket_site"], 0, "coming back from Ochre lands at Landing Yard")
	assert_eq(GameState.orbit["lumi"], {"cargo": {"parts": 3}}, "load the landing yard without losing the saved cargo")


func test_previous_partial_save_can_depart_without_losing_cleanup() -> void:
	Homeward.state()["pct"]["verdance"] = 0.181
	Homeward.hud_override = 0.14
	assert_true(Homeward.leave_ready(0))
	assert_true(Homeward.discovered(1))
	assert_false(Homeward.discovered(2))
	assert_almost_eq(Homeward.stored_pct(0), 0.181, 0.00001)
	assert_string_contains(SystemMap.launch_blocker(null, 1), "drive")


func test_drive_costs_the_planets_own_money() -> void:
	Homeward.hud_override = 0.3
	GameState.currencies["cubes"] = BigNum.from_float(10.0)
	GameState.currencies["parts"] = BigNum.from_float(10000.0)
	var why: String = Homeward.drive_blocker()
	assert_string_contains(why, Currencies.local_unit(), "the price names this planet's money")
	GameState.currencies["cubes"] = BigNum.from_float(1.0e9)
	assert_eq(Homeward.drive_blocker(), "", "15% and the price: the drive can be built")


func test_ochre_needs_the_drive_and_verdance_at_fifteen_percent() -> void:
	Homeward.hud_override = 0.1
	assert_false(Homeward.discovered(1), "Ochre is not on the map before Verdance's 15%")
	Homeward.hud_override = 0.15
	assert_true(Homeward.discovered(1), "Ochre shows once Verdance is 15% clean")
	assert_string_contains(SystemMap.launch_blocker(null, 1), "drive", "the drive still has to be built")
	Homeward.state()["drive"] = 5
	assert_eq(SystemMap.launch_blocker(null, 1), "", "drive built and Verdance at 15%: fly")
	assert_false(Homeward.discovered(2), "Tidewell waits for Ochre's own 15%")


func test_the_chain_runs_planet_by_planet() -> void:
	Homeward.state()["drive"] = 6
	var pcts: Array = [0.15, 0.25, 0.1, 0.0, 0.0]
	assert_false(Homeward.charted(2, pcts), "Ochre at 25% still waits for its story")
	Homeward.mark_beat(Homeward.leave_story_beat(1))  # Ochre's story has come to its way onward
	assert_true(Homeward.charted(2, pcts), "Ochre at 25% charts Tidewell")
	assert_false(Homeward.charted(3, pcts), "Tidewell at 10% does not chart Rime")
	pcts[2] = Homeward.leave_pct(2)
	Ways.told()
	assert_true(Homeward.charted(3, pcts))
	assert_false(Homeward.charted(4, pcts), "Rime not visited yet")
	pcts[3] = Homeward.leave_pct(3)
	assert_true(Homeward.charted(4, pcts), "Rime clean enough charts Anvil")
	assert_eq(int(Homeward.planet_def(3).get("nav", 0)), 6, "Rime needs the Mk VI")
	var d6: Dictionary = Homeward.drive_def(6)
	assert_eq(int((d6.get("requires_planet_pct", []) as Array)[0]), 2, "the Mk VI is built on Tidewell")


func test_homeward_rocket_waits_for_every_planet_fully_clean() -> void:
	var d7: Dictionary = Homeward.drive_def(7)
	assert_almost_eq(float(d7.get("requires_system", 0.0)), 1.0, 0.0001, "the owner's call: the ending needs all five at 100%")


func test_other_planet_goals_are_back_in_the_chain() -> void:
	var g := Goals.new()
	autofree(g)
	g.load_chain()
	var ids: Array = g.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	assert_true("home_drive_5" in ids)
	assert_true("home_land_1" in ids, "flying to another planet is a goal again")


func test_launch_with_no_world_is_refused_not_a_crash() -> void:
	Homeward.hud_override = 0.3
	Homeward.state()["drive"] = 5
	assert_false(HomewardDirector._launch(null, Homeward.PLANET_BASE - 1), "no world, no launch")


func test_leave_lines_are_translated() -> void:
	var texts: Array = []
	for k: int in Homeward.planets().size():
		var t: String = str((Homeward.planet_def(k).get("leave", {}) as Dictionary).get("toast", ""))
		if t != "":
			texts.append(t)
	texts.append("Clean %d%% of %s (%d%% now)")
	texts.append("Clean %d%% of base areas (%d%% now)")
	texts.append("Clean %d%% of base areas")
	texts.append("%s · Goal %d%% clean")
	texts.append("Base areas")
	var was: String = TranslationServer.get_locale()
	for loc: String in ["de", "fr", "es", "pt_BR", "zh_CN", "ja"]:
		TranslationServer.set_locale(loc)
		for t: Variant in texts:
			assert_ne(TranslationServer.translate(str(t)), str(t), "%s has a %s translation" % [t, loc])
	TranslationServer.set_locale(was)


## The arrival card on a later planet lists that planet's own kit in its own money (it said
## "just Lumi. Heirlooms add to it." from the old Seed Mission while four robots stood at the pad).
func test_arrival_card_lists_the_planets_own_kit() -> void:
	for k: int in range(1, Homeward.planets().size()):
		var a: Dictionary = Homeward.arrival_kit(k)
		var t: String = WorldBanner.kit_text(k)
		var pid: String = str(Homeward.planet_def(k).get("id", ""))
		assert_false("just Lumi" in t, "%s: the kit is listed ('%s')" % [pid, t])
		if float(a.get("cubes", 0)) > 0.0:
			assert_true(Currencies.local_name(pid).to_lower() in t.to_lower(), "%s: the money is named %s ('%s')" % [pid, Currencies.local_name(pid), t])
		var bots: int = (a.get("robots", []) as Array).size()
		if bots > 0:
			assert_true(str(bots) in t, "%s: %d robots waiting ('%s')" % [pid, bots, t])
	var was: String = TranslationServer.get_locale()
	for loc: String in ["de", "fr", "es", "pt_BR", "zh_CN", "ja"]:
		TranslationServer.set_locale(loc)
		assert_ne(TranslationServer.translate("PLANET %d OF %d"), "PLANET %d OF %d", "the card's header has a %s translation" % loc)
	TranslationServer.set_locale(was)


## [rush] The drive can be bought in the seconds between 15% and WREN's call. A player who flies to Ochre
## there has not seen Verdance's ending: it used to be marked as over, and nobody ever saw it.
func test_the_ending_waits_for_a_player_who_flies_on_before_it() -> void:
	_workshops()
	Homeward.hud_override = 0.15
	assert_true(Homeward.buy_drive())
	EndingWatch.leaving()  # OrbitSites.launch_planet, before the pad save
	var verdance: Dictionary = GameState.flags.duplicate(true)
	assert_true(bool(verdance.get(EndingWatch.WAITS, false)), "Verdance's own save remembers that the film is still to come")
	assert_true(Homeward.travel_to_planet(1, null))
	assert_ne(Homeward.current_planet(), 0)
	CradleMode.profile["current"] = 0
	GameState.flags = verdance
	Homeward.mark_beat(StoryArc.exit_beat(0))
	assert_eq(EndingWatch.owed(), "film")
	assert_false(EndingWatch.stale(), "home again, the film plays")
	GameState.flags.erase(EndingWatch.WAITS)
	assert_true(EndingWatch.stale(), "a save that flew on before there was an ending is still past it")


func test_the_ending_does_not_wait_twice() -> void:
	_workshops()
	Homeward.hud_override = 0.15
	assert_true(EndingWatch.unseen())
	GameState.flags[VerdanceEnding.STEP] = "done"
	assert_false(EndingWatch.unseen(), "a player who saw it owes nothing")
