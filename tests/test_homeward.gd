extends GutTest
## [home] Homeward (systems/homeward.gd, data/homeward.json) and the binary suns
## (systems/solar_system.gd): planet restoration math, the system %, charts and drive gates,
## relics and Heirloom picks, fixed planet worlds in the profile, the finale redirect rule and the
## companion sun's geometry. The profile is kept in memory (not written).
## [end] This is the campaign across the five planets, so every test here runs with the planets
## opened (--open-planets). The release ends on Verdance while they are closed: no system map, no
## drive, no tech cap, the real finale. Those rules are tests/test_one_planet_ending.gd.

const Ways := preload("res://tests/support/ways.gd")

var _keep: Array
var _profile: Dictionary


func before_each() -> void:
	_keep = [GameState.currencies.duplicate(), GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world,
		GameState.districts, GameState.current_hub, SaveManager.slot, Economy.planet.get("name", "Verdance")]
	_profile = CradleMode.profile.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	DevHooks.args["open-planets"] = true  # [end] the five-planet campaign


func after_each() -> void:
	DevHooks.args.erase("open-planets")
	Homeward.hud_override = -1.0
	CradleMode.profile = _profile
	GameState.currencies = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.world = _keep[3]
	GameState.districts = _keep[4]
	GameState.current_hub = _keep[5]
	SaveManager.slot = _keep[6]
	Economy.planet["name"] = _keep[7]


func test_five_fixed_planets_in_order() -> void:
	var ids: Array = []
	for d: Dictionary in Homeward.planets():
		ids.append(str(d["id"]))
	assert_eq(ids, ["verdance", "ochre", "tidewell", "rime", "anvil"])
	assert_eq(int(Homeward.planet_def(0)["seed"]), WorldGen.VERDANCE_SEED, "Verdance keeps its seed")
	for k: int in range(1, 5):
		var d: Dictionary = Homeward.planet_def(k)
		assert_false(WorldGen.world_type(str(d["type"])).is_empty(), "%s uses a real world type" % d["id"])
		assert_false(Homeward.relic_def(str(d["relic"])).is_empty(), "%s has a relic" % d["id"])
		assert_true(SolarSystem.cfg().get("planets", {}).has(str(d["id"])), "%s is in the solar system file" % d["id"])


func test_last_cell_counts_for_discovery_chart_and_departure_across_saves() -> void:
	var below := 1313.0 / 8757.0
	Homeward.hud_override = below
	Homeward.store_current(below)
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	assert_false(Homeward.leave_ready(0))
	assert_false(Homeward.charted(1, Homeward.pct_list()))
	assert_false(Homeward.discovered(1))
	Homeward.hud_override = 1314.0 / 8757.0
	assert_true(Homeward.leave_ready(0))
	assert_true(Homeward.charted(1, Homeward.pct_list()))
	assert_true(Homeward.discovered(1))


func test_a_way_that_was_open_before_the_story_rule_stays_open() -> void:
	CradleMode.profile = CradleMode.from_dict({"homeward": {"pct": {"verdance": 0.3, "ochre": 0.15}, "drive": 5, "whole_cells": true}})
	assert_true(Homeward.leave_ready(1), "charted under the old rule, not flown to yet")
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	assert_eq(Objectives.way_label(), "", "the card asks for nothing more")
	assert_eq(SystemMap.launch_blocker(null, 2), "")
	CradleMode.profile = CradleMode.from_dict({"homeward": {"pct": {"verdance": 0.3, "ochre": 0.14}, "drive": 5, "whole_cells": true}})
	Homeward.state()["pct"]["ochre"] = Homeward.leave_pct(1) + 0.01
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	assert_false(Homeward.leave_ready(1), "the rule was there first: a reload does not go round it")
	Homeward.mark_beat(Homeward.leave_story_beat(1))
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	assert_true(Homeward.leave_ready(1), "and the story point is kept")


func test_legacy_chart_without_visit_and_earned_tool_survive_once() -> void:
	CradleMode.profile = CradleMode.from_dict({"homeward": {"drive": 5, "pct": {"verdance": 1313.0 / 8757.0, "ochre": 0.24995}}})
	assert_eq(Homeward.world_of(1), -1)
	assert_true(Homeward.unlocked(1), "an existing chart survives without a destination slot")
	assert_true(Homeward.has_tech("deep_drill"))
	CradleMode.profile = CradleMode.from_dict(CradleMode.to_dict())
	assert_true(Homeward.unlocked(1))
	assert_eq(Homeward.techs().count("deep_drill"), 1)
	CradleMode.profile = CradleMode.from_dict({"homeward": {"drive": 5, "seen": ["ochre"], "pct": {"verdance": 0.1498}}})
	assert_true(Homeward.discovered(1))
	assert_false(Homeward.unlocked(1), "a sighting alone never opens the route")


func test_restoration_respects_missing_tools_and_recovers_uncredited_work() -> void:
	Homeward.hud_override = 1.0
	assert_eq(Homeward.clean_share(0), Homeward.cap_for(0))
	assert_false(Homeward.projected(0))
	Homeward.techs().append_array(["deep_drill", "tide_pump", "heat_core", "cryo_beacon"])
	assert_eq(Homeward.clean_share(0), 1.0)
	Homeward.state()["pct"]["verdance"] = 1.0
	Homeward.techs().clear()
	assert_eq(Homeward.clean_share(0), 1.0, "earned restoration stays credited")


func test_planet_pct_weights_and_cap() -> void:
	var d: Dictionary = Homeward.planet_def(1)  # Ochre: 110 thriving, 1 base
	assert_almost_eq(Homeward.planet_pct(d, 0, 0, 0.0), 0.0, 0.0001)
	assert_almost_eq(Homeward.planet_pct(d, 55, 0, 0.0), 0.25, 0.0001, "half the thriving target = half of 0.5")
	assert_almost_eq(Homeward.planet_pct(d, 110, 1, 0.6), 1.0, 0.0001)
	assert_almost_eq(Homeward.planet_pct(d, 999, 9, 1.0), 1.0, 0.0001, "capped at 100%")
	assert_almost_eq(Homeward.system_pct_of([1.0, 1.0, 0.5, 0.0, 0.0]), 0.5, 0.0001)


func test_store_never_drops_and_restoring_gives_relic_and_pick() -> void:
	CradleMode.profile["worlds"].append({"index": 1, "planet": "ochre", "seed": 51207, "name": "Ochre", "type": "desert_world", "slot": 1})
	CradleMode.profile["current"] = 1
	assert_eq(Homeward.current_planet(), 1)
	assert_eq(Homeward.store_current(0.4), [] as Array[int])
	Homeward.store_current(0.2)
	assert_almost_eq(Homeward.stored_pct(1), 0.4, 0.0001, "never drops")
	assert_eq(Homeward.store_current(1.0), [] as Array[int], "[pace2] capped until later-planet tech")
	assert_almost_eq(Homeward.stored_pct(1), Homeward.cap_for(1), 0.0001)
	Homeward.techs().append_array(["tide_pump", "heat_core"])
	assert_eq(Homeward.store_current(1.0), [1] as Array[int])
	assert_true("ochre_glass" in Homeward.relics())
	assert_eq(Homeward.picks(), 1)
	assert_eq(Homeward.store_current(1.0), [] as Array[int], "only once")
	assert_eq(int(GameState.stats["planets_restored"]), 1)


## [away] Owner's design (Dec 8): the planet % that matters is the HUD's (SiteManager
## .planet_fraction), on Verdance too; it was the Bloom Core charge there. Changed on purpose.
func test_stored_pct_is_the_hud_planet_fraction() -> void:
	GameState.flags["core_charge"] = 0.9
	GameState.flags["cradle_returned"] = true
	Homeward.hud_override = 0.3
	assert_almost_eq(Homeward.measure_current(), 0.3, 0.0001, "the HUD's %, not the Bloom Core charge")
	Homeward.store_current(Homeward.measure_current())
	assert_almost_eq(Homeward.stored_pct(0), 0.3, 0.0001)
	Homeward.hud_override = 0.2
	Homeward.store_current(Homeward.measure_current())
	assert_almost_eq(Homeward.stored_pct(0), 0.3, 0.0001, "never drops")
	Homeward.hud_override = 0.95
	Homeward.store_current(Homeward.measure_current())
	assert_almost_eq(Homeward.stored_pct(0), Homeward.cap_for(0), 0.0001, "the needs_tech cap holds on the new number")
	Homeward.hud_override = -1.0
	assert_almost_eq(Homeward.measure_current(), Homeward.stored_pct(0), 0.0001, "no globe up: nothing new measured")


## [away] planet_clean: live HUD % where Lumi is, saved % + the crews' away work elsewhere, 0 unvisited.
func test_planet_clean_live_here_stored_elsewhere_zero_unvisited() -> void:
	Homeward.hud_override = 0.27
	(Homeward.state()["pct"] as Dictionary)["verdance"] = 0.4  # e.g. an older save's Bloom Core value
	assert_almost_eq(Homeward.planet_clean(0), 0.27, 0.0001, "here: the HUD's % as it is now")
	assert_eq(Homeward.planet_clean(1), 0.0, "Ochre not visited yet")
	var w: Dictionary = Homeward.make_planet_world(1)
	w["slot"] = 9876  # no save on disk: its stored %, nothing estimated
	(Homeward.state()["pct"] as Dictionary)["ochre"] = 0.31
	w["away_s"] = 4000.0
	assert_almost_eq(Homeward.planet_clean(1), 0.31, 0.0001)
	assert_eq(Homeward.planet_clean(-1), 0.0)
	assert_eq(Homeward.planet_clean(99), 0.0)


func test_reach_needs_drive_and_chart() -> void:
	var pcts: Array = [1.0, 0.0, 0.0, 0.0, 0.0]
	assert_ne(Homeward.reach_blocker(1, 0, pcts), "", "no drive")
	assert_eq(Homeward.reach_blocker(1, 5, pcts), "", "Mk V reaches Ochre")
	assert_ne(Homeward.reach_blocker(2, 5, pcts), "", "Tidewell needs Ochre's chart")
	pcts[1] = Homeward.leave_pct(1)  # [planets] Ochre clean enough charts Tidewell
	assert_ne(Homeward.reach_blocker(2, 5, pcts), "", "once its story has come that far too")
	Homeward.mark_beat(Homeward.leave_story_beat(1))  # Ochre's story has come to its way onward
	assert_eq(Homeward.reach_blocker(2, 5, pcts), "")
	pcts[2] = 0.6
	Homeward.mark_beat(Homeward.leave_story_beat(2))
	assert_ne(Homeward.reach_blocker(3, 5, pcts), "", "Rime needs Mk VI")
	assert_eq(Homeward.reach_blocker(3, 6, pcts), "")


func test_tidewell_chart_guides_the_player_to_the_rime_drive() -> void:
	Ways.told()
	var pcts := [1.0, Homeward.leave_pct(1), Homeward.leave_pct(2), 0.0, 0.0]
	assert_true(Homeward.charted(3, pcts))
	assert_ne(Homeward.reach_blocker(3, 5, pcts), "")
	assert_eq(Homeward.reach_blocker(3, 6, pcts), "")
	var goal: Dictionary = PlanetSteps.goals([], "tidewell").front()
	assert_eq(goal.get("key"), "drive_tier")
	assert_eq(goal.get("target"), Homeward.planet_def(3).get("nav"))
	for full in [true, false]:
		assert_true(Objectives.task_title(goal, full).contains(Homeward.planet_name(3)))
	var reason := Objectives.goal_reason(goal)
	assert_true(reason.contains("Other planets"))
	assert_true(reason.contains("Build the drive"))
	Homeward.state().drive = 5
	Homeward.state().seen = ["ochre", "tidewell", "rime"]
	Homeward.make_planet_world(1)
	Homeward.make_planet_world(2)
	CradleMode.profile.current = 2
	var stops: OrbitSites = autofree(OrbitSites.new())
	var saved := Homeward.hud_override
	Homeward.hud_override = Homeward.leave_pct(2)
	GameState.currencies = {"cubes": BigNum.from_float(1200000), "parts": BigNum.from_float(499)}
	assert_false(stops._prefer_planets(goal), "one Part short keeps local trips first")
	GameState.currencies["parts"] = BigNum.from_float(500)
	assert_true(stops._prefer_planets(goal), "the drive is ready on Rime's map page")
	Homeward.state().drive = 6
	assert_false(stops._prefer_planets(goal), "a past purchase no longer directs the player")
	Homeward.hud_override = saved


## [planets] Verdance's way out is 15% of it clean (the HUD %), the Mk V is the buy
## after that, the Mk VI is built on Tidewell at its 15%, and the Homeward rocket needs every planet
## fully clean (the owner's call) as well as the home meters.
func test_drive_gates_and_costs() -> void:
	var pct: Dictionary = Homeward.state()["pct"]
	Homeward.hud_override = 0.1
	assert_ne(Homeward.drive_blocker(), "", "Mk V waits for 15% of Verdance")
	assert_false(Homeward.system_open())
	GameState.world["hub_level"] = 5
	for k: int in range(1, 7):
		GameState.districts[k] = {"hub_level": 2}
	assert_false(Homeward.system_open(), "six stations and a tall base alone don't open the way any more")
	GameState.districts = {0: GameState.world}
	GameState.world["hub_level"] = 1
	Homeward.hud_override = 0.15
	assert_true(Homeward.system_open(), "15% opens the system map")
	assert_string_contains(Homeward.drive_blocker(), Currencies.local_unit(), "then it is the price, in this planet's money")
	GameState.add_currency("cubes", BigNum.from_float(5.0e6))
	assert_eq(Homeward.drive_blocker(), tr("You still need %s.") % L10nFmt.amount("parts", 300))
	GameState.add_currency("parts", BigNum.from_float(299))
	assert_eq(Homeward.drive_blocker(), tr("You still need %s.") % L10nFmt.amount("parts", 1))
	GameState.add_currency("parts", BigNum.from_float(701))
	assert_eq(Homeward.drive_blocker(), "")
	assert_true(Homeward.buy_drive())
	assert_eq(Homeward.drive(), 5)
	Homeward.hud_override = -1.0
	assert_ne(Homeward.drive_blocker(), "", "Mk VI waits for Tidewell's share")
	pct["ochre"] = 0.9
	assert_ne(Homeward.drive_blocker(), "", "Ochre's progress does not build Tidewell's drive")
	pct["tidewell"] = Homeward.leave_pct(2)
	Homeward.mark_beat(Homeward.leave_story_beat(2))
	assert_eq(Homeward.drive_blocker(), "")
	assert_true(Homeward.relics().is_empty())
	assert_true(Homeward.buy_drive())
	assert_eq(Homeward.drive(), 6)
	GameState.add_currency("cubes", BigNum.from_float(1.0e7))
	GameState.add_currency("parts", BigNum.from_float(3000))
	for k: int in Homeward.planets().size():
		Homeward.mark_beat(StoryArc.exit_beat(k))
	assert_true(StoryArc.full())
	assert_lt(Homeward.system_pct(), 1.0)
	assert_string_contains(Homeward.drive_blocker(true), "Restore every planet", "the ending waits for all five fully clean")
	for d: Dictionary in Homeward.planets():
		pct[str(d["id"])] = 1.0
	assert_ne(Homeward.drive_blocker(false), "", "only at the Homeward complex")
	assert_eq(Homeward.drive_blocker(true), "")


func test_planet_world_keeps_its_type_and_seed() -> void:
	var w: Dictionary = Homeward.make_planet_world(3)
	assert_eq(str(w["name"]), "Rime")
	assert_eq(int(w["seed"]), int(Homeward.planet_def(3)["seed"]))
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	assert_eq(Homeward.current_planet(), 3)
	assert_eq(Homeward.world_of(3), CradleMode.worlds().size() - 1)
	assert_almost_eq(float(CradleMode.planet_mix().get("frost_lat", 0.0)), float(WorldGen.world_type("ice_moon")["mix"]["frost_lat"]), 0.0001,
		"the fixed type's mix, not the index cycle")
	assert_eq(CradleMode.modifiers(), Homeward.planet_def(3)["mods"])


func test_profile_keeps_homeward_through_from_dict() -> void:
	Homeward.state()["drive"] = 6
	Homeward.relics().append("rime_core")
	var p: Dictionary = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	assert_eq(int(p["homeward"]["drive"]), 6)
	assert_eq(p["homeward"]["relics"], ["rime_core"])


func test_picks_buy_heirlooms_without_starseeds() -> void:
	assert_ne(CradleMode.buy_block_reason("green_thumb"), "", "no Starseeds, no picks")
	Homeward.state()["picks"] = 1
	assert_eq(CradleMode.buy_block_reason("green_thumb"), "")
	assert_true(CradleMode.buy("green_thumb"))
	assert_eq(CradleMode.heirloom_level("green_thumb"), 1)
	assert_eq(Homeward.picks(), 0)
	assert_almost_eq(CradleMode.starseeds(), 0.0, 0.0001)


func test_finale_redirect_rule() -> void:
	Homeward.state()["answered"] = true
	assert_true(Homeward.redirect_finale(null, false), "before the ending the Cradle finale never plays")
	Homeward.state()["done"] = true
	assert_true(Homeward.redirect_finale(null, false), "after the true ending the old finale stays away; a planet has its own film at 100%")


func test_binary_suns_scale_with_distance() -> void:
	var v: Dictionary = SolarSystem.suns_for("verdance", Vector3(0, 1, -1).normalized())
	var o: Dictionary = SolarSystem.suns_for("ochre", Vector3(0, 1, -1).normalized())
	var r: Dictionary = SolarSystem.suns_for("rime", Vector3(0, 1, -1).normalized())
	assert_gt(float(o["a"]["size"]), float(v["a"]["size"]), "Ochre is closest: bigger suns")
	assert_lt(float(r["a"]["size"]), float(v["a"]["size"]), "Rime is farthest: small suns")
	assert_lt(float(r["a"]["energy"]), float(v["a"]["energy"]))
	assert_lt(float(v["b"]["size"]), float(v["a"]["size"]), "the companion is smaller")
	for d: Dictionary in [v, o, r]:
		var sep: float = rad_to_deg((d["a"]["dir"] as Vector3).angle_to(d["b"]["dir"]))
		assert_gt(sep, 3.0, "two distinct suns")
		assert_lt(sep, 25.0, "close enough to rise and set together")
	var vs: float = rad_to_deg((v["a"]["dir"] as Vector3).angle_to(v["b"]["dir"]))
	assert_almost_eq(vs, float(SolarSystem.planet("verdance")["sep_deg"]), 0.5)


func test_rocket_targets_are_out_of_hub_range() -> void:
	assert_lt(Homeward.PLANET_BASE - 4, Homeward.PLANET_BASE + 1)
	assert_lt(Homeward.HOME, Homeward.PLANET_BASE - Homeward.planets().size())
	assert_false(HomewardDirector.travel(null, 3), "ordinary hub hops are untouched")


func test_score_track_waits_for_the_ending() -> void:
	GameState.stats["ark_waves"] = 2.0
	GameState.flags["cradle_returned"] = true
	assert_gt(CradleMode.bank(), 0)
	assert_almost_eq(float(CradleMode.profile.get("starseeds_total", 0.0)), 0.0, 0.0001, "no score during the campaign: planet picks instead")
	Homeward.state()["done"] = true
	GameState.stats["ark_waves"] = 4.0
	assert_gt(CradleMode.bank(), 0)
	assert_gt(float(CradleMode.profile.get("starseeds_total", 0.0)), 0.0, "post-game: the score track runs")


## [planets] Leaving each planet at its own clean threshold opens every next planet in turn, no planet at 100%.
func test_leave_each_planet_at_its_own_threshold() -> void:
	var pct: Dictionary = Homeward.state()["pct"]
	GameState.add_currency("cubes", BigNum.from_float(1.0e8))
	GameState.add_currency("parts", BigNum.from_float(1.0e5))
	var ids: Array = []
	for d: Dictionary in Homeward.planets():
		ids.append(str(d["id"]))
	for k: int in range(1, ids.size()):
		assert_ne(Homeward.reach_blocker(k, 7, Homeward.pct_list()), "", "%s shut before %s's threshold" % [ids[k], ids[k - 1]])
		pct[ids[k - 1]] = Homeward.leave_pct(k - 1)
		Homeward.mark_beat(Homeward.leave_story_beat(k - 1))
		while Homeward.drive() < int(Homeward.planet_def(k).get("nav", 0)):
			assert_eq(Homeward.drive_blocker(), "", "drive for %s: %s" % [ids[k], Homeward.drive_blocker()])
			assert_true(Homeward.buy_drive())
		assert_eq(Homeward.reach_blocker(k, Homeward.drive(), Homeward.pct_list()), "", "%s reachable" % ids[k])
	assert_true(Homeward.relics().is_empty())
	assert_ne(Homeward.drive_blocker(true), "", "Mk VII Homeward needs every planet fully clean")


## [pace2] 100% needs tools from later planets: Verdance stops at its cap until Ochre's Deep Drill,
## a tech is found at 25% of its planet, and the Dust Flats research says where to get it.
func test_later_planet_tech_caps_and_unlocks() -> void:
	assert_almost_eq(Homeward.cap_for(0), 0.68, 0.001, "Verdance capped at about two thirds")
	assert_eq(Homeward.blocking_tech(0), "deep_drill")
	assert_eq(Homeward.cap_for(4), 1.0, "the last planet has no later tech to wait for")
	for k: int in Homeward.planets().size():
		assert_gt(Homeward.cap_for(k), float(Homeward.cfg()["chart_at"]), "%d can always reach its chart" % k)
	assert_false(Research.can_start("dune_charts"))
	assert_string_contains(Research.reason("dune_charts"), "Ochre")
	assert_eq(Research.status("dune_charts"), "locked")
	var pct: Dictionary = Homeward.state()["pct"]
	pct["ochre"] = 0.3
	assert_eq(Homeward.grant_techs(1), ["deep_drill"] as Array[String])
	assert_true(Homeward.has_tech("deep_drill"))
	assert_almost_eq(Homeward.cap_for(0), 0.8, 0.001, "the next cap: the Tide Pump")
	assert_eq(Homeward.grant_techs(1), [] as Array[String], "granted once")
	for t: Dictionary in Homeward.tech_defs():
		if not Homeward.has_tech(str(t["id"])):
			Homeward.techs().append(str(t["id"]))
	for k2: int in Homeward.planets().size():
		assert_eq(Homeward.cap_for(k2), 1.0, "every tech found: 100% possible")
	var again: Dictionary = Homeward.sanitize(Homeward.state())
	assert_eq((again["techs"] as Array).size(), Homeward.tech_defs().size(), "techs survive a save")


func test_verdance_maps_follow_the_rocket_to_rime_before_anvil_at_ninety_percent() -> void:
	Ways.told()
	Homeward.state().drive = 5
	Homeward.hud_override = 1.0
	for k: int in [1, 2]:
		Homeward.make_planet_world(k)
		Homeward.state().pct[Homeward.planet_def(k).id] = 0.25
		Homeward.grant_techs(k)
	assert_eq(Homeward.blocking_tech(0), "cryo_beacon")
	assert_true(Homeward.discovered(3))
	assert_false(Homeward.discovered(4))
	var map: GlobeView = autofree(GlobeView.new())
	var system: SystemMap = autofree(SystemMap.new())
	for stage: int in 3:
		if stage == 1:
			Homeward.state().drive = 6
			Homeward.make_planet_world(3)
			Homeward.state().pct.rime = 0.24999
			assert_true(Homeward.grant_techs(3).is_empty())
		elif stage == 2:
			Homeward.state().pct.rime = 0.25
			assert_eq(Homeward.grant_techs(3), ["cryo_beacon"] as Array[String])
			assert_true(Homeward.unlocked(4))
		var source := 4 if stage == 2 else 3
		var title := tr("Build the Mk VI drive") if stage == 0 else StoryArc.tool_goal("cryo_beacon" if stage == 1 else "heat_core")
		assert_eq(Homeward.cap_for(0), 0.97 if stage == 2 else 0.9, "Rime's own tool already helps Verdance")
		assert_eq(StoryArc.local_tool_goal(source), title)
		assert_eq(Objectives._return_trip().text, title)
		var panel: VBoxContainer = autofree(VBoxContainer.new())
		system._arc_rows(panel, 0, true)
		var hint := (panel.get_child(1) as Label).text
		assert_string_contains(hint, title)
		assert_string_contains(hint, Homeward.planet_name(source))
		assert_string_contains(map._restoration_note({"n": 8726, "frac": 1.0, "pct": 100}), hint)


func test_loading_old_progress_recovers_earned_tools_once_without_replaying_rewards() -> void:
	var legacy: Dictionary = {
		"drive": 6, "pct": {"verdance": 0.68, "ochre": 1.0, "tidewell": 0.2498, "rime": 0.25},
		"picks": 2, "relics": ["ochre_glass"], "techs": ["heat_core"]
	}
	CradleMode.profile = CradleMode.from_dict({"homeward": legacy})
	assert_true(Homeward.has_tech("deep_drill"), "a completed Ochre cannot raise its best again")
	assert_true(Homeward.has_tech("cryo_beacon"), "Rime reached the tool threshold exactly")
	assert_false(Homeward.has_tech("tide_pump"), "Tidewell is just below the threshold")
	assert_true(Homeward.has_tech("heat_core"), "an existing tool survives missing progress records")
	assert_almost_eq(Homeward.cap_for(0), 0.8, 0.001, "the recovered drill lets Verdance advance")
	assert_eq(Homeward.picks(), 2)
	assert_eq(Homeward.relics(), ["ochre_glass"])
	assert_eq(legacy["techs"], ["heat_core"], "the source profile was not mutated")
	var first: Dictionary = Homeward.state().duplicate(true)
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	assert_eq(Homeward.state(), first, "a second load grants nothing twice")
	assert_eq(Homeward.grant_techs(1), [] as Array[String], "no duplicate notification on return")


func test_tool_recovery_ignores_closed_worlds_until_they_reopen() -> void:
	DevHooks.args.erase("open-planets")
	var closing: bool = DevHooks.has("close-planets")
	DevHooks.args["close-planets"] = true
	var held: Dictionary = Homeward.sanitize({"pct": {"ochre": 1.0}, "techs": ["heat_core"]})
	if not closing:
		DevHooks.args.erase("close-planets")
	DevHooks.args["open-planets"] = true
	assert_eq(held["techs"], ["heat_core"], "keep existing tools without unlocking closed ones")
	assert_eq(Homeward.sanitize(held)["techs"], ["heat_core", "deep_drill"])


class LandingWorld extends Node3D:
	var launching := false
	var patch: Node3D
	var wren: Wren
	var orbit := SliceOrbit.new()
	var interactables := Interactables.new()


func _returning_director() -> HomewardDirector:
	var yard: LandingWorld = add_child_autofree(LandingWorld.new())
	yard.add_child(yard.orbit)
	yard.add_child(yard.interactables)
	var sites: OrbitSites = autofree(OrbitSites.new())
	yard.orbit.sites = sites
	sites.sm = autofree(SiteManager.new())
	sites.sm.planet_id = "verdance"
	sites.purpose = HubPurpose.new()
	sites.purpose.planet = "verdance"
	yard.add_child(sites.purpose)
	sites.purpose.set_process(false)
	sites.purpose._build_ui()
	yard.wren = Wren.new()
	yard.wren.world = yard
	yard.add_child(yard.wren)
	yard.wren.set_process(false)
	var show := HomewardDirector.new()
	show.world = yard
	yard.add_child(show)
	show.set_process(false)
	GameState.flags["signal_tower"] = 2
	Homeward.mark_beat(StoryArc.exit_beat(0))
	return show


func test_older_full_survey_recovers_the_lights_only_when_the_ground_and_tools_are_ready() -> void:
	CradleMode.profile["homeward"] = Homeward.sanitize({"pct": {"verdance": 1.0}, "picks": 2})
	var show := _returning_director()
	var sm := OrbitSites.of(show.world).sm
	sm.cells = SphereCells.new(2)
	sm._region_of = {0: 0, 1: 0}
	sm.built = PackedByteArray([1])
	sm.cells.set_junk(0, 0.0)
	sm.cells.set_junk(1, 0.0)
	show.record_survey(sm.planet_fraction())
	assert_false(Homeward.beat_done(Homeward.GREEN_LOG), "a full save from a closed release still needs the tools")
	for k: int in range(1, 5):
		Homeward.state()["pct"][Homeward.planet_def(k)["id"]] = 0.25
		Homeward.grant_techs(k)
	sm.cells.set_state(1, 0)
	sm.cells.set_junk(1, 0.2)
	show.record_survey(1.0)
	assert_false(Homeward.beat_done(Homeward.GREEN_LOG), "a stored high cannot substitute for the live survey")
	sm.cells.set_junk(1, 0.0)
	show.map = autofree(SystemMap.new())
	show.map.is_open = true
	show.record_survey(sm.planet_fraction())
	show.record_survey(sm.planet_fraction())
	assert_eq(Codex.unlocked_list().count("homeward:verdance_lights"), 1)
	assert_eq(show._queue, ["restored:0"] as Array[String])
	assert_false(Homeward.beat_done(Homeward.GREEN_SHOWN))
	assert_eq(Homeward.picks(), 2)
	assert_true(Homeward.relics().is_empty())
	assert_true(Homeward.store_current(1.0).is_empty())


func test_last_block_on_a_long_trip_lands_once_with_later_tools_and_milestones() -> void:
	var show := _returning_director()
	var sm := OrbitSites.of(show.world).sm
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = SphereGrid.for_hex_size(3, 10.0)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.site_manager = sm
	sm.grid = globe.grid
	sm.cells = globe.cells
	sm.built = PackedByteArray([1])
	var last := int(sm.grid.neighbors(100)[0])
	for c: int in sm.grid.cells_around(100, 2):
		sm._region_of[c] = 0
		if c != last:
			sm.cells.set_junk(c, 0.0)
	sm.cells.set_junk(last, 0.25)
	var crews: OrbitCrews = autofree(OrbitCrews.new())
	crews.setup(globe)
	crews.crew = autofree(SphereCrew.new())
	var prior := SphereCrew.active
	crews.crew.visuals = false
	crews.crew.setup(sm.grid, sm.cells, null, SphereSurface.new(sm.grid.radius_m))
	SphereCrew.active = prior
	crews.crew.hub_cell = 100
	crews.crew.depot_cell = 100
	crews.crew.rings = 2
	crews.crew.spawn("scoopie", 0, 100)
	crews.crew.spawn("haulbug", 0, 100)
	assert_eq(sm.live_counts().x + 1, sm.live_counts().y)
	Homeward.store_current(sm.planet_fraction())
	assert_eq(Homeward.stored_pct(0), Homeward.cap_for(0))
	for k: int in range(1, 5):
		Homeward.make_planet_world(k)
		CradleMode.profile["current"] = k
		Homeward.store_current(0.25)
	Homeward.store_current(1.0)  # Anvil is the first restored world.
	assert_eq(Homeward.cap_for(0), 1.0)
	assert_false(Homeward.restored(0))
	assert_false(Achievements.met(Achievements.def("home_planets_2")))
	CradleMode.worlds()[0]["away_s"] = 1800.0
	CradleMode.profile["current"] = 0
	var orbit := GameState.orbit
	GameState.orbit = {}
	var work := RemoteProgress.arrive(crews)
	var paid := GameState.get_currency("cubes").to_float()
	assert_gt(paid, 0.0)
	assert_eq(work.cleaned_land, PackedInt32Array([last]))
	assert_eq(sm.live_counts().x, sm.live_counts().y)
	assert_true(RemoteProgress.arrive(crews).is_empty())
	assert_eq(GameState.get_currency("cubes").to_float(), paid)
	GameState.orbit = orbit
	show.world.launching = true
	show.record_survey(sm.planet_fraction())
	assert_true(Homeward.restored(0))
	assert_true(Codex.is_unlocked("homeward:verdance_lights"))
	assert_false(Homeward.beat_done(Homeward.GREEN_SHOWN), "the flight still owns the screen")
	assert_true(Achievements.met(Achievements.def("home_planets_2")))
	assert_false(Achievements.met(Achievements.def("home_planets_5")))
	assert_eq(Homeward.picks(), 1)
	for k: int in [1, 2, 3]:
		CradleMode.profile["current"] = k
		Homeward.store_current(1.0)
	CradleMode.profile["current"] = 0
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	Homeward.mirror_stats()
	assert_true(Achievements.met(Achievements.def("home_planets_5")))
	assert_eq(Homeward.picks(), 4)
	assert_eq(Homeward.relics().size(), 4)


func test_map_then_takeoff_during_a_transparent_renewal_keeps_the_ship_until_the_leaf_opens() -> void:
	Homeward.state()["drive"] = 6
	Homeward.store_current(0.15)
	Homeward.mark_beat(Homeward.ORBIT_LOG)
	Homeward.store_current(1.0)
	assert_eq(Homeward.stored_pct(0), 0.68)
	for k: int in range(1, 5):
		Homeward.make_planet_world(k)
		CradleMode.profile.current = k
		Homeward.store_current(0.25)
	Homeward.store_current(1.0)
	assert_false(Homeward.restored(0), "earning the last tool elsewhere waits for the survey at home")
	CradleMode.profile.current = 0
	var show := _returning_director()
	var town := OrbitSites.of(show.world).purpose
	var sm := OrbitSites.of(show.world).sm
	sm.cells = SphereCells.new(2)
	sm._region_of = {0: 0, 1: 0}
	sm.built = PackedByteArray([1])
	for i: int in 2:
		sm.cells.set_junk(i, 0.0)
		sm.cells.set_state(i, PlanetData.State.PLANTED if i == 0 else PlanetData.State.GROWING)
	assert_eq(sm.live_counts(), Vector2i(2, 2))
	var chart: SystemMap = autofree(SystemMap.new())
	show.map = chart
	var pad := Settings.last_input_pad
	Settings.last_input_pad = false
	show.record_survey(sm.planet_fraction())
	var letter := tr(str(Homeward.cfg().docs[Homeward.GREEN_LOG].title))
	assert_eq(town.title_reason, (tr("Codex  [%s]") % Settings.glyph("open_juno")) + "  ·  " + letter)
	Settings.last_input_pad = pad
	assert_eq(town.title_node().modulate.a, 0.0)
	assert_true(Homeward.restored(0))
	assert_true(Achievements.met(Achievements.def("home_planets_2")))
	assert_false(Homeward.beat_done(Homeward.GREEN_SHOWN))
	chart.is_open = true
	EventBus.ui_modal_changed.emit(true)
	show._pump()
	assert_null(town.title_node())
	assert_false(Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE))
	chart.is_open = false
	EventBus.ui_modal_changed.emit(false)
	show._pump()
	assert_not_null(town.title_node())
	show.world.launching = true
	town.dismiss_title()
	CradleMode.profile.current = 4
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	var away := _returning_director()
	away._restore_records()
	assert_true(away._queue.is_empty())
	var pending: Control = autofree(chart._planet_heading(0))
	assert_false(pending.get_node("VerdanceEmblem").restored)
	CradleMode.profile.current = 0
	var back := _returning_director()
	back._restore_records()
	var motion := Settings.reduced_motion
	Settings.reduced_motion = true
	Settings.last_input_pad = true
	back._pump()
	var on_pad := tr("Codex  [%s]") % Settings.glyph("open_juno")
	Settings.last_input_pad = pad
	var title := OrbitSites.of(back.world).purpose.title_node()
	assert_not_null(title)
	if not title:
		Settings.reduced_motion = motion
		return
	await wait_until(func() -> bool: return Homeward.beat_done(Homeward.GREEN_SHOWN), 3.0)
	Settings.reduced_motion = motion
	assert_eq(title.modulate.a, 1.0)
	assert_eq((title.get_child(3) as Label).text, on_pad + "  ·  " + letter, "a retry uses the current input device")
	var seen: Control = autofree(chart._planet_heading(0))
	assert_true(seen.get_node("VerdanceEmblem").restored)
	assert_true(back._queue.is_empty())
	assert_eq(Homeward.state().beats.count(HomewardDirector.RENEWAL_VOICE_DUE), 1)
	assert_eq(Codex.unlocked_list().count("homeward:" + Homeward.GREEN_LOG), 1)
	assert_eq(Codex.unlocked_list().count("homeward:" + Homeward.ORBIT_LOG), 1)
	assert_eq(Homeward.picks(), 1)
	assert_eq(Homeward.relics().size(), 1)


func test_wren_finishes_an_interrupted_renewal_without_repeating_the_title() -> void:
	var show := _returning_director()
	var town := OrbitSites.of(show.world).purpose
	Homeward.state()["pct"] = {"verdance": 1.0}
	Homeward.mark_beat(Homeward.GREEN_LOG)
	show._restore_records()
	show._pump()
	show._pump()
	assert_not_null(town.title_node())
	await wait_until(func() -> bool: return Homeward.beat_done(Homeward.GREEN_SHOWN), 3.0)
	assert_true(Homeward.beat_done(Homeward.GREEN_SHOWN))
	assert_true(Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE))
	assert_eq(show.world.wren.queued(), 0, "the title still holds the subtitle bar")
	town.dismiss_title()
	show._pump()
	assert_eq(show.world.wren.queued(), 1)
	# Quit between queuing the line and WREN's turn. Continue from the profile.
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	var back := _returning_director()
	var voice := back.world.wren as Wren
	var heard: Array[String] = []
	voice.line_out.connect(func(text: String, _stage: int) -> void: heard.append(text))
	back._restore_records()
	back._pump()
	back._pump()
	assert_null(OrbitSites.of(back.world).purpose.title_node())
	assert_eq(voice.queued(), 1)
	back.world.launching = true
	voice._process(1.0)
	assert_true(heard.is_empty(), "a new flight took the bar before her turn")
	assert_true(Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE))
	back.world.launching = false
	back._pump()
	voice._process(1.0)
	assert_eq(heard, [tr("I left one light on for you, Lumi. You lit up a whole planet.")] as Array[String])
	assert_false(Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE))
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	back._restore_records()
	back._pump()
	assert_eq(voice.queued(), 0, "the heard line stays out of later visits")
	assert_null(OrbitSites.of(back.world).purpose.title_node())


func test_verdance_report_waits_for_a_local_mast_across_continue() -> void:
	_last_survey(0)
	Homeward.state()["pct"]["anvil"] = 0.25  # Verdance is not the fifth world.
	CradleMode.profile["wren_relay"] = 3
	var show := _returning_director()
	GameState.flags["signal_tower"] = 0
	show.record_survey(1.0)
	await wait_until(func() -> bool: return Homeward.beat_done(Homeward.GREEN_SHOWN), 3.0)
	assert_true(Homeward.beat_done(Homeward.GREEN_SHOWN))
	assert_true(Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE))
	assert_false(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE))
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	show.world.free()
	var back := _returning_director()
	GameState.flags["signal_tower"] = 0
	var voice := back.world.wren as Wren
	var heard: Array[String] = []
	voice.line_out.connect(func(text: String, _stage: int) -> void: heard.append(text))
	back._restore_records()
	back._pump()
	assert_null(OrbitSites.of(back.world).purpose.title_node())
	assert_eq(voice.queued(), 0, "a distant relay still needs a local mast")
	GameState.flags["signal_tower"] = 1
	back._pump()
	voice._process(1.0)
	assert_eq(heard, [tr("I left one light on for you, Lumi. You lit up a whole planet.")] as Array[String])
	assert_false(Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE))
	back._pump()
	assert_eq(voice.queued(), 0)


func test_verdance_report_survives_a_full_radio_and_continue_mid_sentence() -> void:
	var enabled := Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	Homeward.state()["pct"] = {"verdance": 1.0}
	Homeward.mark_beat(Homeward.GREEN_LOG)
	Homeward.mark_beat(Homeward.GREEN_SHOWN)
	Homeward.mark_beat(HomewardDirector.RENEWAL_VOICE_DUE)
	var show := _returning_director()
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	show.world.wren.line_out.connect(bar.show_line)
	for i: int in Subtitles.PACE_MAX:
		bar._starts.append(bar._clock)
	show._pump()
	show.world.wren._process(1.0)
	assert_false(bar.is_busy("wren"), "wait until the report can actually start")
	assert_true(Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE))
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	show._pump()
	show.world.wren._process(1.0)
	assert_ne(bar.current_text(), "")
	assert_true(Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE), "still reading")
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	show.world.free()
	bar.free()
	var back := _returning_director()
	bar = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	back.world.wren.line_out.connect(bar.show_line)
	back._restore_records()
	back._pump()
	back.world.wren._process(1.0)
	assert_null(OrbitSites.of(back.world).purpose.title_node())
	assert_true(bar.is_busy("wren"), "Continue brings back only the unfinished message")
	for tick: int in 160:
		if not bar.is_busy("wren"):
			break
		assert_true(Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE))
		bar._process(0.2)
	assert_false(bar.is_busy("wren"))
	assert_false(Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE))
	back._pump()
	assert_eq(back.world.wren.queued(), 0)
	Settings.subtitles_enabled = enabled


func _last_survey(k: int) -> void:
	Homeward.state()["drive"] = 6
	for i: int in Homeward.planets().size():
		if i > 0:
			Homeward.make_planet_world(i)
		Homeward.state()["pct"][Homeward.planet_def(i).id] = 0.9999 if i == k else 1.0
		Homeward.grant_techs(i)
		Homeward.mark_beat(StoryArc.exit_beat(i))
	CradleMode.profile["current"] = k


func test_fifth_world_celebrates_the_five_crews_after_a_quick_homeward_build() -> void:
	_last_survey(0)
	var show := _returning_director()
	var sites := OrbitSites.of(show.world)
	var voice := show.world.wren as Wren
	var heard: Array[String] = []
	voice.line_out.connect(func(text: String, _stage: int) -> void: heard.append(text))
	show.record_survey(1.0)
	await wait_until(func() -> bool: return Homeward.beat_done(Homeward.GREEN_SHOWN), 3.0)
	assert_true(Homeward.beat_done(Homeward.GREEN_SHOWN))
	assert_eq(voice.queued(), 0, "the leaf gets the screen first")
	sites.purpose.dismiss_title()
	sites.sm.nearest = 0
	assert_true(Homeward.buy_drive(Homeward.at_home_site(show.world)))
	assert_eq(Objectives.home_route(true).id, "home_last_seed")
	show._pump()
	voice._process(1.0)
	show._process(10.0)
	voice._process(20.0)
	assert_eq(heard, [tr("I left one light on for you, Lumi. You lit up five whole worlds.")] as Array[String])
	assert_eq(voice.queued(), 0, "no obsolete instructions to build the rocket")
	assert_false(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE))


func test_final_survey_behind_the_map_waits_for_the_letter_and_survives_continue() -> void:
	_last_survey(4)
	var show := _returning_director()
	show.map = autofree(SystemMap.new())
	show.map.is_open = true
	assert_gt(Homeward.system_pct(), 0.9999)
	assert_false(Homeward.all_restored(), "one short survey can hide inside a rounded average")
	show.record_survey(0.9999)
	assert_false(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE))
	show.record_survey(1.0)
	assert_true(Homeward.all_restored())
	assert_true(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE))
	assert_eq(show.world.wren.queued(), 0)
	show.map.is_open = false
	show._opening_letter = true
	show._pump()
	show._pump()
	assert_true(Codex.is_unlocked("homeward:anvil_restored"))
	assert_eq(show.world.wren.queued(), 0, "no single-world speech over the fifth letter")
	var picks := Homeward.picks()
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	var back := _returning_director()
	var voice := back.world.wren as Wren
	var heard: Array[String] = []
	voice.line_out.connect(func(text: String, _stage: int) -> void: heard.append(text))
	back._restore_records()
	assert_true(Codex.is_unlocked("homeward:anvil_restored"))
	GameState.flags["signal_tower"] = 0
	back._pump()
	assert_eq(voice.queued(), 0, "wait for a working radio")
	GameState.flags["signal_tower"] = 2
	back._pump()
	assert_eq(voice.queued(), 1)
	back.world.launching = true
	voice._process(1.0)
	assert_true(heard.is_empty())
	assert_true(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE))
	back.world.launching = false
	back._pump()
	voice._process(1.0)
	assert_eq(heard, [tr("I left one light on for you, Lumi. You lit up five whole worlds.")] as Array[String])
	assert_eq(Objectives.home_route(false).id, "home_return")
	# Older completed profiles, like a save after this transmission, have
	# full credit and no pending voice. They owe no replay or further pick.
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	back._restore_records()
	back.record_survey(1.0)
	assert_false(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE))
	assert_eq(voice.queued(), 0)
	assert_eq(Homeward.picks(), picks)


func test_planting_the_last_seed_while_the_report_waits_leaves_only_the_invitation() -> void:
	_last_survey(4)
	Homeward.store_current(1.0)
	CradleMode.profile["current"] = 0
	var show := _returning_director()
	OrbitSites.of(show.world).sm.nearest = 0
	assert_true(Homeward.buy_drive(Homeward.at_home_site(show.world)))
	show._build_bed(show.world, Transform3D.IDENTITY)
	var voice := show.world.wren as Wren
	var heard: Array[String] = []
	voice.line_out.connect(func(text: String, _stage: int) -> void: heard.append(text))
	show._pump()
	assert_eq(voice.queued(), 1)
	show._use_bed()
	voice._process(1.0)
	show._pump()
	voice._process(20.0)
	assert_true(HomewardDirector.home_ready(show.world))
	assert_eq(Objectives.home_route(true).id, "home_launch")
	assert_eq(heard, [tr("The last seed is in. I kept the light on for you, Lumi. Come home.")] as Array[String])
	assert_false(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE))


func test_homeward_drive_and_seed_bed_on_the_walkable_globe() -> void:
	var w := LandingWorld.new()
	add_child_autofree(w)
	w.add_child(w.orbit)
	w.add_child(w.interactables)
	var sites := OrbitSites.new()
	w.orbit.sites = sites
	w.add_child(sites)
	sites.set_process(false)
	sites.sm = SiteManager.new()
	sites.add_child(sites.sm)
	sites.sm.set_process(false)
	var yard := SitePrefab.new()
	sites.sm.add_child(yard)
	yard.transform = Transform3D(Basis(Vector3.RIGHT, 1.1), Vector3(0, 800, 1600))
	yard.set_anchor("rocket_pad", Vector3(0, 0, -6.5))
	sites.sm.prefabs = [yard]
	var director := HomewardDirector.new()
	director.world = w
	w.add_child(director)
	director.set_process(false)
	Homeward.state()["drive"] = 6
	for d: Dictionary in Homeward.planets():
		Homeward.state()["pct"][d["id"]] = 1.0
	# All scrap may already be gone. The five worlds supply the final drive.
	assert_true(Homeward.drive_def(7)["cost"].is_empty())
	sites.sm.nearest = 1
	assert_false(Homeward.buy_drive(Homeward.at_home_site(w)))
	sites.sm.nearest = 0
	assert_true(Homeward.buy_drive(Homeward.at_home_site(w)))
	# Re-enter with the ship built before SiteManager updates its nearest site.
	sites.sm.nearest = -1
	director._build_home_site()
	director._build_home_site()
	assert_eq(w.interactables.count(), 1)
	sites.sm.nearest = 0
	var pos: Vector3 = yard.anchor_xf("rocket_pad") * HomewardDirector.YARD_BED_OFFSET
	assert_false(HomewardDirector.home_ready(w))
	var sprout := director._bed.get_node("Sprout") as Node3D
	assert_false(sprout.visible)
	assert_string_contains(w.interactables.prompt(pos), "plant the last seed")
	assert_true(w.interactables.try_use(pos))
	assert_true(sprout.visible, "the seed grows in this bed")
	assert_true(HomewardDirector.home_ready(w))
	assert_string_contains(w.interactables.prompt(pos), "launch home")
	assert_eq(int(GameState.stats.get("last_seed", 0)), 1)
	# Rebuild the bed during the growth animation, as on an immediate Continue.
	director._bed.free()
	director._bed = null
	director._build_home_site()
	var grown := director._bed.get_node("Sprout") as Node3D
	assert_true(grown.visible)
	assert_eq(grown.scale, Vector3.ONE)
	assert_lt((grown.get_node("Leaf0") as Node3D).rotation.z, 0.7, "the seedling is already open")
	assert_eq(int(GameState.stats.get("last_seed", 0)), 1, "no second planting")


func test_offworld_letters_survive_a_map_held_completion_and_do_not_repay_it() -> void:
	Homeward.make_planet_world(4)
	CradleMode.profile["current"] = 1
	var show: HomewardDirector = autofree(HomewardDirector.new())
	var yard: LandingWorld = autofree(LandingWorld.new())
	autofree(yard.orbit)
	autofree(yard.interactables)
	show.world = yard
	show.map = autofree(SystemMap.new())
	show.map.is_open = true
	show.record_survey(0.499999)
	show._restore_records()
	assert_false(Codex.is_unlocked("homeward:anvil_half"))
	show.record_survey(0.5)
	assert_has(show._queue, "half")
	show.record_survey(1.0)
	assert_has(show._queue, "restored:4")
	assert_false(Homeward.beat_done("anvil_restored"))
	assert_false(Codex.is_unlocked("homeward:anvil_restored"))
	# Only the profile reached disk before this scene was closed.
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	CradleMode.profile["current"] = 0
	GameState.flags.clear()
	var again: HomewardDirector = autofree(HomewardDirector.new())
	again._restore_records()
	again._restore_records()
	assert_eq(Codex.unlocked_list().count("homeward:anvil_half"), 1)
	assert_eq(Codex.unlocked_list().count("homeward:anvil_restored"), 1)
	assert_false(Codex.is_unlocked("homeward:anvil_arrive"))
	assert_false(Codex.is_unlocked("homeward:verdance_first_orbit"))
	assert_true(again._queue.is_empty())
	assert_eq(Homeward.picks(), 1)
	assert_eq(Homeward.relics().count("anvil_ingot"), 1)


func test_a_completed_older_celebration_restores_its_letter_without_replaying() -> void:
	var show: HomewardDirector = autofree(HomewardDirector.new())
	var key := "homeward:" + Homeward.GREEN_LOG
	Homeward.state()["beats"] = [Homeward.GREEN_SHOWN]
	Homeward.state()["pct"] = {"verdance": 0.999999}
	show._restore_records()
	assert_false(Codex.is_unlocked(key))
	Homeward.state()["pct"]["verdance"] = 1.0
	show._restore_records()
	show._restore_records()
	assert_true(Codex.is_unlocked(key))
	assert_eq(Codex.unlocked_list().count(key), 1)
	assert_true(show._queue.is_empty())
	assert_eq(Homeward.state()["beats"], [Homeward.GREEN_SHOWN])


func test_the_inhabited_skyline_survives_a_return_without_replaying_the_lights() -> void:
	var sm: SiteManager = autofree(SiteManager.new())
	sm.nearest = 0
	var site: VerdanceSite = add_child_autofree(VerdanceSite.new())
	var grid := SphereGrid.for_freq(8)
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	for key: Vector2i in site.layout.blocks.keys():
		if key != Vector2i.RIGHT:
			site.layout.blocks.erase(key)
	var cells := SphereCells.new(grid.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	Homeward.state()["pct"] = {"verdance": 1.0}
	Homeward.mark_beat(Homeward.GREEN_LOG)
	var town := TownLife.attach(site, grid, cells, 0, sm)
	town._process(0.1)
	var east := Vector2i.ONE * TownLife.HALF + Vector2i.RIGHT
	var before := town._img.get_pixelv(east)
	assert_almost_eq(before.r, TownLife.LIT[2], 0.005, "a pending first celebration waits")
	Homeward.mark_beat(Homeward.GREEN_SHOWN)
	CradleMode.profile["homeward"] = Homeward.sanitize(Homeward.state())
	var returned := TownLife.attach(site, grid, cells, 0, sm)
	returned._process(0.1)
	assert_gt(returned._img.get_pixelv(east).r, before.r)
	assert_eq(returned._wave, -1.0)
	assert_eq(BuildingDetail.material().get_shader_parameter("life_night"), 0.0, "daylight stays daylight")
	sm.planet_id = "ochre"
	var other := TownLife.attach(site, grid, cells, 0, sm)
	other._process(0.1)
	assert_eq(other._img.get_pixelv(east), before)


class RenewalPilot extends Patch:
	var pulses := 0

	func rumble(_weak: float, _strong: float, _secs: float) -> void:
		pulses += 1


func test_juno_acknowledges_the_last_light_without_taking_the_controls() -> void:
	var yard: LandingWorld = add_child_autofree(LandingWorld.new())
	yard.add_child(yard.orbit)
	yard.add_child(yard.interactables)
	var pilot: RenewalPilot = autofree(RenewalPilot.new())
	yard.patch = pilot
	var companion := GlimDirector.new()
	companion.name = "GlimDirector"
	yard.add_child(companion)
	companion.set_process(false)
	companion.bot = autofree(GlimBot.new())
	var show: HomewardDirector = autofree(HomewardDirector.new())
	show.world = yard
	var motion := Settings.reduced_motion
	var pad := Settings.last_input_pad
	Settings.last_input_pad = true
	Settings.reduced_motion = true
	show._renewal_cheer()
	assert_eq(companion.bot._joy, 0.0)
	assert_eq(pilot.pulses, 0)
	Settings.reduced_motion = false
	show._renewal_cheer()
	assert_eq(companion.bot._joy, 1.0)
	assert_eq(pilot.pulses, 1)
	Settings.last_input_pad = false
	show._renewal_cheer()
	assert_eq(pilot.pulses, 1, "keyboard play leaves the controller still")
	Settings.reduced_motion = motion
	Settings.last_input_pad = pad


func test_the_sprout_phrase_takes_the_last_blocks_reward_turn() -> void:
	var show: HomewardDirector = autofree(HomewardDirector.new())
	var yard: LandingWorld = add_child_autofree(LandingWorld.new())
	yard.add_child(yard.orbit)
	yard.add_child(yard.interactables)
	show.world = yard
	Homeward.state()["pct"] = {"verdance": 1.0}
	Homeward.mark_beat(Homeward.GREEN_LOG)
	var previous := [Audio.music_enabled, Settings.music_volume, Audio._turn_wait, Audio._turn_free_s, Audio._sting_last]
	Audio.music_enabled = true
	Settings.music_volume = 0.8
	Audio._turn_wait = {}
	Audio._turn_free_s = -100.0
	Audio._sting_last = {}
	if Tunes.director():  # a title screen of a test before this one leaves its song playing
		Tunes.director().call("_fade_all", 0.0)
	Audio.tunes_hush(false)
	Audio.music_sting("hex_clean")
	assert_eq(Audio._turn_wait.get("sting"), "hex_clean")
	show._restored_beat(0)
	Audio.play_turn("chime")
	assert_eq(Audio._turn_wait.get("sting"), "first_sprout", "the final block, title and goal share one cue")
	Audio.music_enabled = previous[0]
	Settings.music_volume = previous[1]
	Audio._turn_wait = previous[2]
	Audio._turn_free_s = previous[3]
	Audio._sting_last = previous[4]


func test_verdance_keeps_the_flight_and_full_recovery_separate_across_continue() -> void:
	var show: HomewardDirector = autofree(HomewardDirector.new())
	Homeward.store_current(0.15)
	assert_true(Homeward.leave_ready(0))
	assert_false(Homeward.beat_done(Homeward.GREEN_LOG))
	assert_false(Homeward.restored(0))
	Homeward.mark_beat(Homeward.ORBIT_LOG)
	show._restore_records()
	assert_true(Codex.is_unlocked("homeward:verdance_first_orbit"))
	assert_false(Codex.is_unlocked("homeward:verdance_lights"))
	assert_true(show._queue.is_empty())
	assert_true(Homeward.store_current(1.0).is_empty(), "later technology is still missing")
	assert_false(Homeward.beat_done(Homeward.GREEN_LOG))
	for k: int in range(1, 5):
		var planet: String = Homeward.planet_def(k)["id"]
		Homeward.state()["pct"][planet] = 0.249999
		assert_true(Homeward.grant_techs(k).is_empty())
		assert_true(Homeward.store_current(1.0).is_empty(), "%s's tool still gates the final light" % planet)
		Homeward.state()["pct"][planet] = 0.25
		assert_eq(Homeward.grant_techs(k).size(), 1)
	Homeward.store_current(0.999999)
	assert_false(Homeward.restored(0))
	assert_false(Homeward.beat_done(Homeward.GREEN_LOG))
	var before := Homeward.picks()
	assert_eq(Homeward.store_current(1.0), [0] as Array[int])
	# A flight or restart could have started between earning the event and
	# actually seeing it. Load the saved profile as if the scene had gone.
	CradleMode.profile["homeward"] = Homeward.sanitize(Homeward.state())
	GameState.flags.clear()
	show._restore_records()
	show._restore_records()
	assert_true(Codex.is_unlocked("homeward:verdance_first_orbit"))
	assert_true(Codex.is_unlocked("homeward:verdance_lights"))
	assert_eq(show._queue, ["restored:0"] as Array[String])
	assert_false(Homeward.beat_done(Homeward.GREEN_SHOWN))
	# During Continue the landing animation, then the arrival title,
	# both own the screen. Only one fanfare should follow them.
	var yard: LandingWorld = add_child_autofree(LandingWorld.new())
	yard.add_child(yard.orbit)
	yard.add_child(yard.interactables)
	yard.orbit.sites = OrbitSites.new()
	yard.add_child(yard.orbit.sites)
	yard.orbit.sites.set_process(false)
	var town := HubPurpose.new()
	town.planet = "verdance"
	yard.add_child(town)
	town.set_process(false)
	yard.orbit.sites.purpose = town
	town._build_ui()
	show.world = yard
	yard.launching = true
	show._pump()
	assert_false(Homeward.beat_done(Homeward.GREEN_SHOWN))
	assert_null(town.title_node())
	yard.launching = false
	yard.orbit.sites.hop = HubHop.new()
	yard.add_child(yard.orbit.sites.hop)
	yard.orbit.sites.hop.set_process(false)
	yard.orbit.sites.hop.flying = true
	show._pump()
	assert_false(Homeward.beat_done(Homeward.GREEN_SHOWN), "a local shuttle owns the camera too")
	assert_null(town.title_node())
	yard.orbit.sites.hop.flying = false
	town.show_title(0)
	var arrival := town.title_node()
	assert_not_null(arrival)
	show._pump()
	assert_eq(town.title_node(), arrival)
	assert_false(Homeward.beat_done(Homeward.GREEN_SHOWN))
	town.dismiss_title()
	# The final crew can finish while Lumi is beyond the streamed town.
	# The lighting owner may already have been freed with its buildings.
	var sm: SiteManager = autofree(SiteManager.new())
	yard.orbit.sites.sm = sm
	sm.nearest = 2
	sm.power[2] = SitePower.SiteLights.new()
	sm.power[2].free()
	var music := Audio.music_enabled
	Audio.music_enabled = false
	Audio.game_t += 1.0
	show._pump()
	Audio.music_enabled = music
	assert_eq(Audio._last_play.get("chime"), Audio.game_t, "a soft reward remains with music off")
	await wait_until(func() -> bool: return Homeward.beat_done(Homeward.GREEN_SHOWN), 3.0)
	assert_true(Homeward.beat_done(Homeward.GREEN_SHOWN))
	assert_false(sm.power.has(2), "outside town, no attempt to light a stale building")
	var celebration := town.title_node()
	assert_not_null(celebration)
	assert_ne(celebration, arrival)
	if celebration != null:
		assert_eq((celebration.get_child(2) as Label).text, tr("100% restored"))
	show._restore_records()
	show._pump()
	assert_eq(town.title_node(), celebration)
	CradleMode.profile["homeward"] = Homeward.sanitize(Homeward.state())
	show._restore_records()
	assert_true(show._queue.is_empty())
	assert_true(Homeward.store_current(1.0).is_empty())
	assert_eq(Homeward.picks(), before, "no duplicate pay or extra relic on the starting planet")


func test_departure_is_kept_when_a_new_footprint_covers_the_deciding_cell(same_frame = use_parameters([true, false])) -> void:
	var show := _returning_director()
	var sm := OrbitSites.of(show.world).sm
	sm.globe = autofree(OrbitPlanet.new())
	sm.cells = SphereCells.new(100)
	sm.built = PackedByteArray([1])
	for i: int in 100:
		sm._region_of[i] = 0
		sm.cells.set_junk(i, 0.0 if i < 14 else 0.8)
	show._watch_departure()
	show._process(0.01)
	assert_eq(Homeward.stored_pct(0), 0.0)
	sm.cells.set_junk(14, 0.0)
	if not same_frame:
		show._process(0.01)
	sm.before_footprints.emit()
	sm._clear_cell(14)
	assert_eq(sm.live_counts(), Vector2i(14, 99))
	assert_eq(Homeward.stored_pct(0), 0.15)
	Homeward.hud_override = sm.planet_fraction()
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	assert_true(Homeward.leave_ready(0))
	assert_eq(Goals.planet_pct(show.world), 0.15)
	var objectives: Objectives = autofree(Objectives.new())
	objectives.world = show.world
	var gate := {"type": "planet_pct", "id": "exit", "target": 0.15}
	assert_eq(objectives.progress(true, gate), [1.0, "15.00% / 15%"])
	gate.target = 0.17
	assert_eq(objectives.progress(true, gate)[1], "14.14%  ·  14 / 17")
	assert_lt(sm.planet_fraction(), 0.15)
	sm.cells.set_junk(15, 0.0)
	assert_eq(Goals.planet_pct(show.world), 15.0 / 99.0)


func test_crew_after_boarding_cannot_open_departure() -> void:
	var show := _returning_director()
	var sm := OrbitSites.of(show.world).sm
	sm.cells = SphereCells.new(1)
	sm.built = PackedByteArray([1])
	sm._region_of[0] = 0
	sm.cells.set_junk(0, 0.0)
	show.world.launching = true
	show._watch_departure()
	show._process(0.01)
	sm.before_footprints.emit()
	assert_eq(Homeward.stored_pct(0), 0.0)


## A later planet can wait for its story too, as Verdance does for its bases and the rocket's repair.
func test_ochres_way_onward_needs_its_share_and_its_story() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	Homeward.state()["drive"] = 7
	Homeward.state()["pct"]["ochre"] = 0.3
	assert_false(Homeward.leave_ready(1), "clean enough, the story isn't there yet")
	assert_false(Homeward.charted(2, Homeward.pct_list()))
	assert_string_contains(Homeward.departure_blocker(1), tr("Clean enough. Follow the card to find the way on."))
	assert_string_contains(Objectives.way_label(), "25%", "the card names both parts")
	assert_string_contains(Objectives.way_label(), "30%")
	Homeward.mark_beat(Homeward.leave_story_beat(1))
	assert_true(Homeward.leave_ready(1))
	assert_true(Homeward.charted(2, Homeward.pct_list()))
	Homeward.state()["pct"]["ochre"] = 0.1
	assert_false(Homeward.leave_ready(1), "the story alone is not enough")
	assert_eq(Homeward.leave_text(1), Homeward.planet_name(1) + " · " + tr("Clean %d%% of base areas (%d%% now)") % [25, 10])


func test_a_way_that_was_open_before_stays_open() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	Homeward.state()["pct"]["ochre"] = 0.16
	Homeward.mark_beat(StoryArc.exit_beat(1))
	assert_true(Homeward.leave_ready(1))
	assert_true(Homeward.charted(2, Homeward.pct_list()))
	assert_eq(Objectives.way_label(), "")


## A planet left before the rule, its card already on the last step: its crews reach the share while Lumi is
## away. Its save tells how far its story is, so the way opens there and then, as it did before the rule.
func test_a_story_told_before_the_rule_counts_while_lumi_is_away() -> void:
	for k: int in [1, 2, 3]:
		CradleMode.profile = CradleMode.from_dict({"homeward": {"pct": {}, "drive": 7, "whole_cells": true}})
		var pid := str(Homeward.planet_def(k)["id"])
		var w: Dictionary
		for j: int in range(1, k + 1):  # he flew on from planet to planet, and is back on Verdance
			w = Homeward.make_planet_world(j)
		var ids: Array = Chapters.story_ids(pid)
		var last: int = ids.find(str(Homeward.leave_def(k)["story"]))
		assert_gt(last, 0)
		var need: int = roundi(Homeward.leave_pct(k) * 100.0)
		for row: Array in [[last, [], need, true], [last - 1, [], need, false], [last, [], need - 1, false], [last - 1, [ids[last - 1]], need, true]]:
			var flags := {"route_ids": ids, "objective_step": float(row[0]), "route_done": row[1]}  # numbers as JSON brings them back
			RemoteProgress.sample = {"world": w, "snap": RemoteProgress.globe_snapshot({"flags": flags},
				{"planet_id": pid, "robots": {}, "crew_regions": {"pct": [row[2], 100], "hubs": {}}}, w)}
			assert_eq(Homeward.leave_ready(k), row[3], "%s at step %d of %d, %d%%" % [pid, row[0], last, row[2]])
			assert_eq(Homeward.charted(k + 1, Homeward.pct_list()), row[3])
			assert_eq(SystemMap.launch_blocker(null, k + 1) == "", row[3])
		# An older order of the steps: the landing would go back to those never done.
		RemoteProgress.sample["snap"] = RemoteProgress.globe_snapshot({"flags": {"route_ids": [ids[0], ids[last]], "objective_step": 1.0}},
			{"planet_id": pid, "robots": {}, "crew_regions": {"pct": [need, 100], "hubs": {}}}, w)
		assert_false(Homeward.leave_ready(k), "%s: chapters added since are still to come" % pid)
	RemoteProgress.sample = {}


## Robots of a later planet slow down past 15%. Unexplained, that looks like a fault.
func test_wren_says_once_why_a_later_planets_robots_slow_down() -> void:
	Ways.slow_after_fifteen()
	Homeward.make_planet_world(1)
	Homeward.make_planet_world(2)
	CradleMode.profile["current"] = 2
	var show := _returning_director()
	var wren := show.world.wren as Wren
	GameState.flags["signal_tower"] = 0
	show._late_word(2, 0.25)
	assert_does_not_have(show._queue, "late", "WREN is silent until the tower stands")
	GameState.flags["signal_tower"] = 1
	show._late_word(2, 0.15)
	assert_does_not_have(show._queue, "late")
	show._late_word(0, 0.5)
	assert_does_not_have(show._queue, "late", "Verdance's crews never slow")
	show._late_word(2, 0.95)
	assert_does_not_have(show._queue, "late", "too late to matter")
	show._late_word(2, 0.25)
	show._late_word(2, 0.26)
	assert_eq(show._queue.count("late"), 1)
	show._pump()
	assert_true(Homeward.beat_done("tidewell_late"))
	assert_eq(wren.queued(), 1)
	show._late_word(2, 0.4)
	assert_does_not_have(show._queue, "late", "once per planet")
	SphereCrew._late_cfg.clear()

