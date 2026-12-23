extends GutTest
## Post-game (systems/bloom.gd, data/bloom.json): Verdance Bloom milestones from Thriving
## districts / planet fraction, rewards paid once, and the endless Seed Ark waves.

var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary


func before_each() -> void:
	DevHooks.args["close-planets"] = true  # [planets] these checks are the one-planet release's: every planet after Verdance shut
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate()
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}


func after_each() -> void:
	DevHooks.args.erase("close-planets")
	DevHooks.args.erase("open-planets")
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur


func test_district_summary_from_live_summary_or_level_bytes() -> void:
	assert_eq(Bloom.district_summary({"bloom_summary": {"thriving": 150, "land": 200}}), Vector2i(150, 200))
	var raw := PackedByteArray()
	raw.resize(40)
	raw.fill(0)
	for i: int in 12:
		raw[i] = 5
	raw[20] = 4
	var s: Vector2i = Bloom.district_summary({"hex_levels": {"levels": Marshalls.raw_to_base64(raw)}})
	assert_eq(s.x, 12, "only level-5 (Thriving) hexes count")
	assert_eq(s.y, int(Bloom.cfg()["default_land_hexes"]))
	assert_eq(Bloom.district_summary({}), Vector2i(0, int(Bloom.cfg()["default_land_hexes"])))


func test_thriving_district_threshold() -> void:
	assert_true(Bloom.is_thriving_district(Vector2i(120, 200), 0.6))
	assert_false(Bloom.is_thriving_district(Vector2i(119, 200), 0.6))
	assert_false(Bloom.is_thriving_district(Vector2i(0, 0), 0.6))
	var m: Dictionary = Bloom.measure([Vector2i(150, 200), Vector2i(30, 200), Vector2i(200, 230)] as Array[Vector2i], 0.004)
	assert_eq(int(m["thriving_hexes"]), 380)
	assert_eq(int(m["thriving_districts"]), 2)
	assert_almost_eq(float(m["planet_pct"]), 0.4, 0.0001)


func test_milestones_unlock_in_order_and_pay_once() -> void:
	var none: Dictionary = {"thriving_hexes": 0, "thriving_districts": 0, "planet_pct": 0.0}
	assert_eq(Bloom.check(none), [] as Array[String])
	var some: Dictionary = {"thriving_hexes": 30, "thriving_districts": 1, "planet_pct": 0.1}
	var got: Array[String] = Bloom.check(some)
	assert_eq(got, ["first_meadow", "thriving_district"] as Array[String])
	assert_true(GameState.flags.get("bloom_first_meadow", false))
	var cubes: float = GameState.get_currency("cubes").to_float()
	assert_almost_eq(cubes, 1800.0 + 4600.0, 0.01, "[money] old trinket rewards are 150 cubes each")
	assert_eq(Bloom.check(some), [] as Array[String], "never twice")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cubes, 0.01)
	# [beat] Three districts in bloom no longer end the game: the Verdance Bloom (the finale) is
	# the Cradle path, or 2% of the planet.
	var three: Dictionary = {"thriving_hexes": 90, "thriving_districts": 3, "planet_pct": 1.05}
	var got3: Array[String] = Bloom.check(three)
	assert_true("green_shoots" in got3)
	assert_false("verdance_bloom" in got3, "no early finale from three thriving districts")
	var cradle: Dictionary = {"thriving_hexes": 90, "thriving_districts": 3, "planet_pct": 1.05, "cradle_returned": 1.0}
	# [end] Where the game ends (the other planets closed) the finale milestone is the ending's own:
	# no measurement marks it, the finale does (Bloom.end_bloom; tests/test_one_planet_ending.gd).
	assert_false("verdance_bloom" in Bloom.check(cradle), "one planet: the ending marks it, not a measurement")
	DevHooks.args["open-planets"] = true  # the five-planet campaign: the Cradle path marks it
	assert_true("verdance_bloom" in Bloom.check(cradle))
	var pct: Dictionary = {"thriving_hexes": 30, "thriving_districts": 1, "planet_pct": 1.05}
	assert_false("wide_bloom" in Bloom.check(pct))
	var ms: Dictionary = Bloom.milestones().filter(func(m: Dictionary) -> bool: return m["id"] == "wide_bloom")[0]
	assert_almost_eq(Bloom.progress(ms, pct), 0.35, 0.001)


func test_seed_ark_locked_until_bloom_then_endless_waves() -> void:
	GameState.stats["plants_bloomed"] = 500.0
	Bloom.done_list().append("verdance_bloom")
	assert_false(Bloom.ark_unlocked(), "[end] one planet: no Seed Ark loop, even after the finale")
	assert_eq(Bloom.ark_step(), 0)
	Bloom.done_list().clear()
	DevHooks.args["open-planets"] = true  # [end] the five-planet campaign; on one planet: tests/test_one_planet_ending.gd
	assert_false(Bloom.ark_unlocked())
	assert_eq(Bloom.ark_step(), 0)
	assert_eq(Bloom.globe_line(), "")
	Bloom.done_list().append("verdance_bloom")
	assert_true(Bloom.ark_unlocked())
	# Counting starts when the Ark opens: old blooms don't count.
	assert_eq(Bloom.ark_progress(), 0)
	assert_string_contains(Bloom.globe_line(), "Seed Ark wave 1")
	var t0: int = Bloom.ark_target(0)
	var t1: int = Bloom.ark_target(1)
	assert_gt(t1, t0, "waves grow")
	GameState.stats["plants_bloomed"] = 500.0 + t0 - 1
	assert_eq(Bloom.ark_step(), 0)
	GameState.stats["plants_bloomed"] = 500.0 + t0 + t1 + 3
	assert_eq(Bloom.ark_step(), 2, "a big catch-up finishes several waves")
	assert_eq(int(Bloom.ark_state()["wave"]), 2)
	assert_eq(Bloom.ark_progress(), 3)
	assert_almost_eq(float(GameState.stats.get("ark_waves", 0.0)), 2.0, 0.001)
	assert_gt(GameState.get_currency("cubes").to_float(), 0.0, "the waves pay cubes (v13goals: no seeds)")
	assert_string_contains(Bloom.globe_line(), "wave 3")


func test_ark_keeps_paying_during_the_answer_and_announces_the_latest_wave_once() -> void:
	DevHooks.args["open-planets"] = true
	Bloom.done_list().append("verdance_bloom")
	var bloom: Bloom = autofree(Bloom.new())
	var notices := []
	var collect := func(text: String, _kind: String) -> void: notices.append(text)
	EventBus.toast.connect(collect)
	var was_playing := CradleAnswers.playing
	bloom._finale_pending = true
	bloom._report_waves()
	for wave: int in 3:
		if wave == 1:
			bloom._finale_pending = false
			CradleAnswers.playing = true
		GameState.inc_stat("plants_bloomed", Bloom.ark_target(wave))
		bloom._report_waves()
		assert_eq(int(GameState.stats.ark_waves), wave + 1)
		assert_true(notices.is_empty())
	var paid := GameState.get_currency("cubes").to_float()
	assert_gt(paid, 0.0)
	CradleAnswers.playing = false
	bloom._report_waves()
	bloom._report_waves()
	CradleAnswers.playing = was_playing
	EventBus.toast.disconnect(collect)
	assert_eq(notices.size(), 1)
	assert_string_contains(str(notices), "Seed Ark wave 3")
	assert_eq(GameState.get_currency("cubes").to_float(), paid)


func test_cradle_answer_keeps_the_reward_and_leaves_the_story_to_the_film() -> void:
	DevHooks.args["open-planets"] = true
	var bloom: Bloom = autofree(Bloom.new())
	var notices := []
	var collect := func(text: String, kind: String) -> void: notices.append([kind, text])
	EventBus.toast.connect(collect)
	bloom._celebrate("verdance_bloom")
	EventBus.toast.disconnect(collect)
	var ms: Dictionary = Bloom.milestones().filter(func(m: Dictionary) -> bool: return m.id == "verdance_bloom")[0]
	assert_eq(notices, [["story", tr("Verdance Bloom") + "  ·  " + Bloom._reward_text(ms.reward)]])
	assert_true(bloom._finale_pending)


func test_verdance_bloom_achievement_matches_the_signal_milestone() -> void:
	DevHooks.args["open-planets"] = true
	var ms: Dictionary = Bloom.milestones().filter(func(m: Dictionary) -> bool: return m.id == "verdance_bloom")[0]
	var achievement := Achievements.def("bloom_verdance")
	assert_has(Bloom.check({"planet_pct": 2.0}), ms.id)
	assert_true(Achievements.met(achievement))
	assert_eq(achievement.desc, ms.desc, "the Cradle has heard Lumi but is still in orbit")


func test_globe_line_shows_next_bloom_before_the_ark() -> void:
	Bloom.done_list().append("first_meadow")
	assert_string_contains(Bloom.globe_line(), "Verdance Bloom 1 /")


func test_bloom_achievements_wired() -> void:
	for id: String in ["bloom_meadow", "bloom_verdance", "ark_1", "curio_5", "biome_1", "wild_curio"]:
		assert_false(Achievements.def(id).is_empty(), id)
	GameState.flags["bloom_verdance_bloom"] = true
	assert_true(Achievements.met(Achievements.def("bloom_verdance")))
	GameState.flags["biomes_visited"] = ["dust_dunes", "frostcap", "rustlands"]
	assert_true(Achievements.met(Achievements.def("biome_3")))


func test_a_crew_milestone_leaves_the_camera_with_the_shuttle_until_touchdown() -> void:
	var hop := HubHop.new()
	add_child_autofree(hop)
	if not hop.is_in_group(&"hub_hop"):
		hop.add_to_group(&"hub_hop")
	var bloom := Bloom.new()
	bloom.world = self
	hop.flying = true
	assert_true(bloom._busy_story(), "the crew can earn the Cradle during a local flight")
	hop.flying = false
	assert_false(bloom._busy_story(), "the next check can play the transmission")
	bloom.free()


func test_district_celebration_names_the_current_planet() -> void:
	var previous := PlanetCfg.current
	var bloom: Bloom = autofree(Bloom.new())
	var notices: Array[String] = []
	var collect := func(text: String, kind: String) -> void:
		if kind == "story":
			notices.append(text)
	EventBus.toast.connect(collect)
	for planet: String in PlanetCfg.ids():
		PlanetCfg.current = planet
		notices.clear()
		bloom._celebrate("thriving_district")
		assert_eq(notices.size(), 1)
		assert_string_contains(str(notices), tr(PlanetCfg.name_of(planet)))
		assert_string_contains(str(notices), tr("A District in Bloom"))
		assert_string_contains(str(notices), tr("60% of the land round one base is fully green."))
		if planet != "verdance":
			assert_false(str(notices).contains("Verdance Bloom"))
	EventBus.toast.disconnect(collect)
	PlanetCfg.current = previous


## A player at 32% on the map read "3% of the planet clean" (planet_pct is a share of all land), and
## "Twelve bases" on a planet with ten. The toast says neither.
func test_milestone_toasts_give_no_number_the_map_contradicts() -> void:
	for ms: Dictionary in Bloom.milestones():
		var by_planet: bool = (ms["any"] as Array).any(func(c: Dictionary) -> bool: return c["type"] == "planet_pct")
		var desc: String = str(ms["desc"])
		if by_planet:
			assert_false(desc.contains("%"), "%s: the map counts base areas, not all land" % ms["id"])
			assert_false(desc.contains("Twelve") or desc.contains("hologram"), str(ms["id"]))
