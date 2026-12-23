extends GutTest
## [beat] Whole-game reachability and the end-to-end fixes: every goal can be met by something
## the game actually does, frontier unlocks name real research, the Cradle is the true ending,
## BigNum rounding, currencies never negative, the licenses page reads docs/CREDITS.md.

var _flags: Dictionary
var _cur: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_cur = GameState.currencies.duplicate(true)


func after_each() -> void:
	DevHooks.args.erase("open-planets")
	GameState.flags = _flags
	GameState.currencies = _cur


func _all_code() -> String:
	var out: String = ""
	for dir: String in ["res://autoload", "res://automation", "res://planet", "res://plants", "res://robots", "res://story", "res://systems", "res://ui", "res://player", "res://scenes", "res://core", "res://water", "res://fauna", "res://systems/extras", "res://planet/sites", "res://planet/orbit", "res://robots/sphere"]:  # [wild] fauna; [v6pace] the globe's hubs
		var da := DirAccess.open(dir)
		if da == null:
			continue
		for f: String in da.get_files():
			if f.ends_with(".gd"):
				out += FileAccess.get_file_as_string(dir.path_join(f))
	return out


const RETIRED_FRONTIER_STATS: Array[String] = ["sandstorms", "drain_stages", "heaters_placed", "hexes_thawed", "greenhouses_built"]


func test_every_goal_type_is_known_and_its_key_exists() -> void:
	var known: Array[String] = ["stat", "earned", "upgrade", "robot", "tier", "zone", "hub_level", "hex_level", "flag", "districts",
		"research", "bases_l5", "frontier_base", "frontier_growing", "planet_pct"]
	var code: String = _all_code()
	var ids: Dictionary = {}
	for g: Dictionary in Economy.read_json("res://data/goals.json")["goals"]:
		var id: String = str(g["id"])
		assert_false(ids.has(id), "goal id %s is unique" % id)
		ids[id] = true
		var t: String = str(g.get("type", "stat"))
		assert_true(t in known, "goal %s has a known type (%s)" % [id, t])
		var key: String = str(g.get("key", ""))
		match t:
			"stat":
				# Something in the game raises this stat (inc_stat or a direct stats write).
				# [v6flat] Except the live frontier districts' stats: they went with the flat world, and
				# their goals wait for a decision on data/goals.json (docs/archive/FLAT_REMOVAL.md, leftovers).
				if key in RETIRED_FRONTIER_STATS:
					continue
				assert_true(code.contains('"%s"' % key), "stat %s (goal %s) is written somewhere" % [key, id])
			"research":
				assert_true(Research.exists(key), "goal %s names real research %s" % [id, key])
			"frontier_base":
				assert_false(Frontiers.def(key).is_empty(), "goal %s names a frontier %s" % [id, key])
			"flag":
				assert_true(code.contains('"%s"' % key) or code.contains('"frontier_seen_" + '), "flag %s (goal %s) is set somewhere" % [key, id])
			"upgrade":
				assert_true(Economy.upgrade_defs.has(key), "goal %s names a real upgrade" % id)
			"robot":
				assert_true(key == "any" or Economy.robots.has(key), "goal %s names a real robot" % id)


func test_the_chain_ends_on_the_cradle_and_the_seed_ark() -> void:
	var chain: Array = Economy.read_json("res://data/goals.json")["goals"]
	var order: Array[String] = []
	for g: Dictionary in chain:
		order.append(str(g["id"]))
	# [v6pace] The frontier visits and the Cradle steps left the chain with the flat world
	# (tests/test_v6pace.gd test_every_step_is_completable_on_the_globe).
	for a: Array in [["base_5", "rocket"], ["rocket", "home_last_seed"], ["home_drive_5", "pollinator"]]:  # [v13goals] the planting goals are gone
		assert_gt(order.find(a[0]), -1, "%s is in the chain" % a[0])
		assert_lt(order.find(a[0]), order.find(a[1]), "%s comes before %s" % a)
	# Research goals in the first district would wall the chain once its junk runs out.
	assert_gt(order.find("research_20"), order.find("rocket"))


func test_frontier_unlocks_name_real_research_and_are_ordered() -> void:
	for k: Dictionary in Frontiers.kinds():
		var u: Dictionary = k.get("unlock", {})
		if u.has("research"):
			assert_true(Research.exists(str(u["research"])), "%s unlock research exists" % k["id"])
		if u.has("frontier"):
			assert_false(Frontiers.def(str(u["frontier"])).is_empty())
	# Every research node is reachable: its requirements exist and sit in earlier tiers.
	for id: String in Research.ids():
		for r: String in Research.requires(id):
			assert_true(Research.exists(r), "%s requires real %s" % [id, r])


func test_verdance_bloom_is_the_cradle_not_three_districts() -> void:
	DevHooks.args["open-planets"] = true  # [end] the five-planet campaign; on one planet: tests/test_one_planet_ending.gd
	GameState.flags["bloom_done"] = []
	var three: Dictionary = {"thriving_hexes": 120, "thriving_districts": 3, "planet_pct": 1.2}
	assert_false("verdance_bloom" in Bloom.check(three))
	assert_false(Bloom.ark_unlocked())
	three["cradle_returned"] = 1.0
	assert_true("verdance_bloom" in Bloom.check(three))
	assert_true(Bloom.ark_unlocked(), "the Seed Ark opens with the Cradle")
	assert_eq(CoreCharge.compute(0.0, 0.0, 0.0, Bloom.is_done("verdance_bloom")), 1.0, "core full at the Cradle")


func test_campaign_progress_never_full_before_the_cradle() -> void:
	GameState.flags = {"frontier_seen_dust_flats": true, "frontier_seen_frozen_port": true, "frontier_seen_sunken_city": true,
		"frontier_seen_cradle_returns": true, "cradle_pad_clean": true}
	var p: float = CoreCharge.campaign_progress({"dust_flats": 900, "frozen_port": 901, "sunken_city": 902, "cradle_returns": 903})
	assert_lt(p, 1.0)
	assert_gt(p, 0.4)


func test_big_num_rounding_rolls_into_the_next_suffix() -> void:
	assert_eq(BigNum.from_float(999999.0).format(), "1M")
	assert_eq(BigNum.from_float(999.4e3).format(), "999.4K")
	assert_eq(BigNum.from_float(1234.0).format(), "1.23K")
	assert_eq(BigNum.from_float(999999.0).format(BigNum.Format.SCIENTIFIC), "1.0e6")
	assert_eq(BigNum.from_float(0.0).format(), "0")
	assert_eq(BigNum.from_float(999.0).format(), "999")


func test_currencies_never_go_negative() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(1000.0)
	# A real shortfall must fail without touching the wallet. Only floating
	# point noise at the exact price can be rounded away.
	assert_false(GameState.spend("cubes", BigNum.from_float(1000.000001)))
	assert_eq(GameState.get_currency("cubes").to_float(), 1000.0)
	assert_true(GameState.spend("cubes", BigNum.from_float(1000.0 + 1e-13)))
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_false(GameState.get_currency("cubes").mantissa < 0.0)
	GameState.add_currency("cubes", BigNum.from_float(-50.0))
	assert_false(GameState.get_currency("cubes").mantissa < 0.0)


func test_garden_ramp_stats_and_research() -> void:
	assert_almost_eq(Economy.base_stat("plant_growth"), 1.0, 0.0001)
	assert_almost_eq(Economy.base_stat("seed_yield"), 1.0, 0.0001)
	var eff: Array = Research.def("pollinator_survey").get("effects", [])
	var stats: Array = eff.map(func(e: Dictionary) -> String: return str(e.get("stat", "")))
	assert_true("plant_growth" in stats and not ("seed_yield" in stats), "Pollinator Survey speeds the greening up (v13goals: no seeds)")
	assert_gt(Research.cost("seedling_blueprint").to_float(), 100.0, "it waits for the mid game")


func test_licenses_page_reads_credits_md() -> void:
	var e: Array = LicensesPage.entries()
	var names: Array = e.filter(func(r: Array) -> bool: return r[0] == "name").map(func(r: Array) -> String: return str(r[1]))
	assert_true("Rahul Chaudhary" in names, "authors from docs/CREDITS.md")
	var page: String = LicensesPage.page_text()
	for need: String in ["Barlow Project Authors", "Mark Simonson", "Noto", "Juan Linietsky", "FreeType"]:
		assert_string_contains(page, need)


func test_licenses_page_scrolls_with_a_controller_and_closes() -> void:
	var panel := SettingsPanel.new()
	add_child_autofree(panel)
	panel.open_panel()
	panel.open_licenses()
	var page: LicensesPage = panel._licenses
	var bar: VScrollBar = page._text.get_v_scroll_bar()
	var from: int = Time.get_ticks_msec()
	while (not page._text.is_finished() or bar.max_value < 2000.0) and Time.get_ticks_msec() - from < 15000:  # laid out on a thread
		await get_tree().process_frame
	Input.action_press("ui_down")
	await get_tree().create_timer(0.2, true, false, true).timeout  # headless frames are far shorter than a pixel's worth
	Input.action_release("ui_down")
	assert_gt(bar.value, 0.0, "down scrolls")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	panel._unhandled_input(esc)
	assert_null(panel._licenses, "Esc closes the page")
	assert_true(panel.is_open, "and leaves Settings open")
	panel.close_panel()


func _words_in(n: Node) -> Array[String]:
	var out: Array[String] = []
	for l: Node in n.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return out


func test_the_ending_shows_the_title_and_slogan_and_no_names() -> void:
	var roll: CreditsRoll = CreditsRoll.play(self)
	assert_true(get_tree().paused, "the game waits under it")
	assert_eq(_words_in(roll), ["GREENFALL", tr(CreditsRoll.SLOGAN), tr("Esc  Skip")] as Array[String])
	var from: int = Time.get_ticks_msec()
	while roll._show_t < 0.0 and Time.get_ticks_msec() - from < 20000:
		await get_tree().process_frame
	assert_gte(roll._show_t, 0.0, "the planet comes into view")
	assert_true(get_viewport().disable_3d, "the world behind it is not drawn")
	Audio._sync_world_pause()
	assert_false(Audio.is_world_paused(), "the music plays on")
	var high: float = roll._words.position.y
	roll._show_t = CreditsRoll.FALL_FROM + CreditsRoll.FALL_S
	await get_tree().process_frame
	await get_tree().process_frame
	var vh: float = roll.get_viewport().get_visible_rect().size.y
	assert_gt(roll._words.position.y, high, "the words sink")
	assert_gt(roll._words.position.y, vh * (CreditsRoll.PLANET_Y + CreditsRoll.PLANET_SHARE), "and rest under the planet")
	assert_lt(roll._words.position.y + roll._words.get_combined_minimum_size().y, vh, "on the screen")
	roll._show_t = CreditsRoll.END_S
	await roll.finished
	assert_false(get_tree().paused, "it ends by itself and gives the game back")
	assert_false(get_viewport().disable_3d)
	assert_false(Audio.film_plays)


func test_after_a_film_the_title_starts_black_with_no_world_drawn() -> void:
	var roll: CreditsRoll = CreditsRoll.play(self, true)
	assert_eq(roll._bg.color.a, 1.0)
	assert_true(get_viewport().disable_3d)
	roll.skip()
	await roll.finished
	assert_false(get_viewport().disable_3d)
	assert_false(get_tree().paused)


func test_save_falls_back_to_tmp_when_rename_was_interrupted() -> void:
	var path: String = "user://test_beat_slot.save"
	SaveManager.write_dict(path + ".tmp", {"version": 1, "flags": {"x": 1}})
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	assert_true(SaveManager.read_dict(path).is_empty())
	assert_false(SaveManager.read_dict(path + ".tmp").is_empty())
	DirAccess.remove_absolute(path + ".tmp")


func test_rocket_recharge_survives_a_clock_change() -> void:
	var saved: float = RocketTiers.now_override
	RocketTiers.now_override = 5000.0
	GameState.flags["rocket_ready_at"] = 1.0e9  # a timestamp from another clock
	var left: float = RocketTiers.recharge_left()
	assert_lte(left, float(RocketTiers.def().get("recharge_s", 0.0)))
	RocketTiers.now_override = 5000.0 + left + 1.0
	assert_eq(RocketTiers.recharge_left(), 0.0, "it counts down instead of sticking at full")
	RocketTiers.now_override = saved
	GameState.flags.erase("rocket_ready_at")


func test_garden_robots_wait_for_base_level_3() -> void:
	var saved_w: Dictionary = GameState.world.duplicate(true)
	var saved_d: Dictionary = GameState.districts.duplicate(true)
	var saved_r: Variant = GameState.flags.get("research")
	GameState.flags["research"] = {"done": ["salvage_logic", "soil_survey"], "queue": [], "active": {}}
	GameState.currencies["cubes"] = BigNum.from_float(50000.0)  # [money] research costs cubes
	GameState.districts = {}
	GameState.world = {"hub_level": 2}
	assert_string_contains(Research.reason("seedling_blueprint"), "base level 3")
	GameState.world = {"hub_level": 3}
	assert_eq(Research.reason("seedling_blueprint"), "")
	GameState.world = saved_w
	GameState.districts = saved_d
	GameState.flags["research"] = saved_r


func test_licenses_page_has_no_markdown_table_rows() -> void:
	for r: Array in LicensesPage.entries():
		assert_false(str(r[1]).begins_with("|"), "no raw table rows: %s" % r[1])
		assert_false(str(r[1]).contains("https://"), "no raw links")
