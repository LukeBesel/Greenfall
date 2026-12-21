extends GutTest
## [planets] Moving on (8 Dec 2026): every planet is open, and a planet opens the next one when its
## HUD planet % (Homeward.planet_clean) reaches its leave.pct, 25%. The drive is the one buy before
## the first trip (Mk V on Verdance) and the far trips (Mk VI on Tidewell). The Homeward rocket,
## the real ending, waits for every planet fully clean.

var _profile: Dictionary
var _flags: Dictionary
var _cubes: Variant
var _parts: Variant


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	_cubes = GameState.get_currency("cubes")
	_parts = GameState.get_currency("parts")
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.hud_override = -1.0


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.flags = _flags
	GameState.currencies["cubes"] = _cubes
	GameState.currencies["parts"] = _parts
	Homeward.hud_override = -1.0


func test_every_planet_is_open() -> void:
	for k: int in Homeward.planets().size():
		assert_true(Homeward.planet_open(k), "%s is open" % Homeward.planet_name(k))
	assert_false(Homeward.next_closed(), "nothing ends the game early on Verdance")
	assert_eq(Homeward.hidden_builds(), [], "the telescope is offered again")


func test_each_planet_but_the_last_leaves_at_a_quarter() -> void:
	var n: int = Homeward.planets().size()
	for k: int in range(0, n - 1):
		assert_almost_eq(Homeward.leave_pct(k), 0.25, 0.0001, "%s opens the next at 25%%" % Homeward.planet_name(k))
		var lv: Dictionary = Homeward.planet_def(k).get("leave", {})
		assert_ne(str(lv.get("toast", "")), "", "%s has WREN's line for the moment" % Homeward.planet_name(k))
	assert_eq(Homeward.leave_pct(n - 1), 0.0, "the last planet opens nothing")


func test_verdance_gate_follows_the_hud_percent() -> void:
	assert_eq(Homeward.current_planet(), 0)
	Homeward.hud_override = 0.24
	assert_false(Homeward.leave_ready(0))
	assert_false(Homeward.system_open(), "the system map stays shut below 25%")
	assert_false(StoryArc.leave_open(0), "no exit beat yet")
	var why: String = Homeward.drive_blocker()
	assert_string_contains(why, "25%", "the drive says what to do")
	assert_string_contains(why, "Verdance")
	assert_string_contains(why, "24%", "and how far along it is")
	Homeward.hud_override = 0.25
	assert_true(Homeward.leave_ready(0))
	assert_true(Homeward.system_open(), "25% opens the system map and the drive")
	assert_true(StoryArc.leave_open(0), "WREN's leave line plays")
	assert_eq(Homeward.progress_blocker(Homeward.drive_def(5)), "")


func test_six_bases_alone_no_longer_open_the_way() -> void:
	Homeward.hud_override = 0.15
	Homeward.mark_beat(StoryArc.exit_beat(0))
	assert_false(Homeward.charted(1, [0.15, 0.0, 0.0, 0.0, 0.0]), "an old exit beat does not chart Ochre below 25%")


func test_drive_costs_the_planets_own_money() -> void:
	Homeward.hud_override = 0.3
	GameState.currencies["cubes"] = BigNum.from_float(10.0)
	GameState.currencies["parts"] = BigNum.from_float(10000.0)
	var why: String = Homeward.drive_blocker()
	assert_string_contains(why, Currencies.local_unit(), "the price names this planet's money")
	GameState.currencies["cubes"] = BigNum.from_float(1.0e9)
	assert_eq(Homeward.drive_blocker(), "", "25% and the price: the drive can be built")


func test_ochre_needs_the_drive_and_verdance_at_a_quarter() -> void:
	Homeward.hud_override = 0.1
	assert_false(Homeward.discovered(1), "Ochre is not on the map before Verdance's 25%")
	Homeward.hud_override = 0.25
	assert_true(Homeward.discovered(1), "Ochre shows once Verdance is a quarter clean")
	assert_string_contains(SystemMap.launch_blocker(null, 1), "drive", "the drive still has to be built")
	Homeward.state()["drive"] = 5
	assert_eq(SystemMap.launch_blocker(null, 1), "", "drive built and Verdance at 25%: fly")
	assert_false(Homeward.discovered(2), "Tidewell waits for Ochre's own 25%")


func test_the_chain_runs_planet_by_planet() -> void:
	Homeward.state()["drive"] = 6
	var pcts: Array = [0.25, 0.25, 0.1, 0.0, 0.0]
	assert_true(Homeward.charted(2, pcts), "Ochre at 25% charts Tidewell")
	assert_false(Homeward.charted(3, pcts), "Tidewell at 10% does not chart Rime")
	pcts[2] = 0.3
	assert_true(Homeward.charted(3, pcts))
	assert_false(Homeward.charted(4, pcts), "Rime not visited yet")
	pcts[3] = 0.25
	assert_true(Homeward.charted(4, pcts), "Rime at 25% charts Anvil")
	assert_eq(int(Homeward.planet_def(3).get("nav", 0)), 6, "Rime needs the Mk VI")
	var d6: Dictionary = Homeward.drive_def(6)
	assert_eq((d6.get("requires_planet_pct", []) as Array)[0], 2, "the Mk VI is built on Tidewell")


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
