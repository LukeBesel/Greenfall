extends GutTest
## The things beside the story can all be earned (QA pass, 23 Dec 2026): curiosities count on every
## planet, flights for the whole journey, and nothing waits for a drop or a flag no live code gives.

var _flags: Dictionary
var _stats: Dictionary
var _profile: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_profile = CradleMode.profile.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	CradleMode.profile = _profile


func _value(id: String) -> float:
	return Achievements.value_of(Achievements.def(id)["cond"])


func test_curiosity_achievements_agree_with_the_collection() -> void:
	GameState.flags = {"museum_eggs": ["camera", "cairn"], "eggs_found": ["mural"], "egg_mural": true}
	GameState.stats = {"eggs_found": 1.0}
	assert_eq(Codex.curiosities_found(), 3)
	assert_eq(_value("curio_5"), 3.0, "the ones found on another planet count, as on the Curiosities page")
	assert_eq(_value("wild_curio_all"), 1.0)
	for pair: Array in [["curio_all", "verdance"], ["wild_curio_all", "wild"]]:
		assert_eq(int(Achievements.def(pair[0])["cond"]["target"]), Achievements.curiosities(pair[1]).size(), "%s means every one" % pair[0])


func test_flights_and_grounds_add_up_over_the_journey() -> void:
	Homeward.state()["flights"] = 6
	GameState.stats = {"planet_flights": 1.0}
	Homeward.mirror_stats()
	assert_true(Achievements.met(Achievements.def("trail_planet_flights_5")), "five flights to five different planets")
	assert_eq(int(Homeward.sanitize(Homeward.state())["flights"]), 6, "kept in the profile")
	GameState.stats["planets_visited"] = 3.0
	assert_false(Achievements.met(Achievements.def("biome_3")))
	GameState.stats["planets_visited"] = 4.0
	assert_true(Achievements.met(Achievements.def("biome_3")), "each planet has its own list, so the lists never reached three")


func test_the_last_radio_song_comes_with_the_homecoming() -> void:
	Homeward.state()["done"] = true
	Homeward.mirror_stats()
	assert_eq(Radio.cond_value(Radio.song("homecoming")["cond"]), 1.0)


func test_every_robot_part_can_be_had() -> void:
	var given: Dictionary = {}
	for t: Dictionary in Contracts.track():
		if str(t["kind"]) == "builder":
			given[str(t["id"])] = int(t["n"])
	for p: Dictionary in RobotBuilder.all_parts():
		var id: String = str(p["id"])
		match RobotBuilder.source_kind(id):
			"request":
				assert_eq(int(p["source"]["requests"]), int(given.get(id, -1)), "%s: the count it names is the one that gives it" % id)
			"drop":
				assert_eq(id, "bobble_plant", "no robot drops parts on the round world; this one comes with the Locker")


func test_swarm_sync_speeds_up_every_robot_model() -> void:
	var before: Dictionary = {}
	GameState.flags.erase("research")
	for id: String in Economy.robots:
		before[id] = Economy.robot_stat(id, "speed")
	GameState.flags["research"] = {"done": ["swarm_sync"]}
	for id: String in Economy.robots:
		assert_almost_eq(Economy.robot_stat(id, "speed"), float(before[id]) * 1.15, 0.001, "\"Every one moves faster\": %s" % id)
	assert_eq(Research.effect_lines("swarm_sync"), ["+15% speed for all robots"] as Array[String], "one line, not one a model")


func test_lake_research_clears_murky_water() -> void:
	GameState.flags.erase("research")
	assert_eq(SphereWater.clearness(1.0), 0.0)
	assert_eq(SphereWater.clearness(0.0), 1.0)
	GameState.flags["research"] = {"done": ["water_testing", "silt_filters", "irrigation"]}
	assert_almost_eq(SphereWater.clearness(1.0), 0.36, 0.001, "a dirty lake looks clearer")
	assert_eq(SphereWater.clearness(0.0), 1.0, "a clean one stays as clear as it gets")


func test_nothing_asks_for_the_robot_nursery() -> void:
	# The nursery opens with the first planted seed and retires a flat-world Robot: a globe has neither,
	# so the goal stood on the card for good and held back every goal after it.
	assert_true(AutoGrow.on())
	assert_false(Homeward.goal_hidden("builder_full"))
	assert_true(Homeward.goal_hidden("extras_retire"))
	var shown: Array = Achievements.shown_defs().map(func(a: Dictionary) -> String: return str(a["id"]))
	assert_does_not_have(shown, "extras_retire_1")
	assert_does_not_have(shown, "extras_visits_5")


func test_no_skimmer_is_asked_for_once_the_planet_is_clean() -> void:
	var g := Goals.new()
	autofree(g)
	GameState.flags["goals_done"] = []
	g.load_chain()
	var k: int = g.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("skimmer_1")
	assert_gt(k, -1)
	(Homeward.state()["pct"] as Dictionary)["verdance"] = 0.99
	assert_false(g.is_done(k))
	(Homeward.state()["pct"] as Dictionary)["verdance"] = 1.0
	assert_true(g.is_done(k), "no lake holds trash any more")


func test_the_list_fits_steam_and_old_saves_keep_what_they_earned() -> void:
	var sent: Array = Achievements.shown_defs().filter(Achievements.on_steam)
	assert_lte(sent.size(), 100, "Steam's limit for a new game")
	var was: int = Achievements.unlocked_count()
	GameState.flags["achievements"] = {"biome_1": 5.0, "hub_2": 6.0}
	assert_true(Achievements.is_unlocked("biome_1"), "a retired one stays in the save")
	assert_eq(Achievements.unlocked_count(), 2, "and still counts toward the total")
	assert_eq(Achievements.shown_unlocked_count(), 0)
	assert_gte(was, 0)
	GameState.flags["achievements"] = {}
	GameState.flags["biomes_visited"] = ["a"]
	assert_does_not_have(Achievements.check_all(1.0), "biome_1", "nobody earns a retired one")


func test_rats_come_out_at_night_in_a_clean_town() -> void:
	var ctxs: Array = []
	for h: int in 80:
		ctxs.append({"hex": h, "level": 5, "hub": false, "water": false, "shore": false, "clean": true, "removed": 1.0, "edge": false, "area": 1.0, "near_level": 5})
	var rats := func(night: bool, regs: Array) -> int:
		var n: int = 0
		for e: Dictionary in FaunaRules.plan(ctxs, regs, night, 4471):
			n += int(e["n"]) if e["sp"] == "rat" else 0
		return n
	assert_eq(rats.call(false, ["city"]), 0, "not by day")
	assert_between(rats.call(true, ["city"]), 1, 2, "a few after dark")
	assert_eq(rats.call(true, ["wild"]), 0, "only in town")


func test_anvil_has_its_own_animals() -> void:
	var tags: Array = FaunaRules.planet_regions("anvil", 0)
	var ids: Array = FaunaRules.defs().filter(func(d: Dictionary) -> bool: return FaunaRules.in_region(d, tags)).map(func(d: Dictionary) -> String: return str(d["id"]))
	assert_eq(ids, ["pigeon", "lizard", "jackdaw", "lantern_moth", "works_bat", "slag_toad", "anvil_hare", "kestrel", "anvil_goat"])


func test_the_ark_bridge_offers_no_new_world_yet() -> void:
	assert_false(CradleMode.seeding_open())
	var bridge := ArkBridge.new()
	add_child_autofree(bridge)
	bridge._rebuild()
	var says: Array = bridge.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	assert_does_not_have(says, tr("SEED A NEW WORLD"))
	assert_has(says, tr("WORLDS"))
