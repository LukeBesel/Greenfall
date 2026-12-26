extends GutTest
## Messages read in the order a player gets them (tools/read_log.gd, 23 Dec 2026): one thing is said
## once, nobody speaks of someone Lumi has not met, and a line about a job does not outlive it.

class Yard extends Node:
	var wren: Wren
	var contracts: Contracts
	func any_modal_open() -> bool:
		return false

var _save: Dictionary
var _subtitles: bool
var _toasts: Array[String] = []
var _args: Dictionary


func before_each() -> void:
	_save = GameState.to_dict()
	_subtitles = Settings.subtitles_enabled
	_args = DevHooks.args.duplicate()
	GameState.new_game()
	Settings.subtitles_enabled = true
	_toasts.clear()
	EventBus.toast.connect(_note)


func after_each() -> void:
	EventBus.toast.disconnect(_note)
	Settings.subtitles_enabled = _subtitles
	DevHooks.args = _args
	GameState.from_dict(_save)


func _note(text: String, _kind: String) -> void:
	_toasts.append(text)


func _yard() -> Yard:
	var yard: Yard = add_child_autofree(Yard.new())
	yard.wren = Wren.new()
	yard.wren.world = yard
	yard.add_child(yard.wren)
	yard.wren.set_process(false)
	yard.contracts = Contracts.new()
	yard.contracts.world = yard
	yard.add_child(yard.contracts)
	yard.contracts.set_process(false)
	return yard


func test_the_requests_board_is_announced_once() -> void:
	GameState.world["hub_level"] = 3
	GameState.flags["bench_tier"] = 3
	GameState.flags["signal_tower"] = 1
	for id: String in ["cubes", "parts"]:
		GameState.currencies[id] = BigNum.from_float(1.0e6)
	var yard := _yard()
	assert_true(BenchTiers.buy(yard))
	yard.contracts._process(0.6)
	assert_true(GameState.flags.get("requests_unlocked", false))
	assert_eq(_toasts, [] as Array[String], "WREN says it")
	assert_eq(yard.wren._queue.size(), 1)
	assert_string_contains(str(yard.wren._queue[0]["text"]), "Request Board")


func test_the_notice_stands_in_when_wren_cannot_be_read() -> void:
	GameState.world["hub_level"] = 3
	GameState.flags["signal_tower"] = 1
	Settings.subtitles_enabled = false
	var yard := _yard()
	GameState.flags["bench_tier"] = 4
	yard.contracts._process(0.6)
	assert_eq(_toasts.size(), 1)
	assert_string_contains(_toasts[0], "Request Board")
	assert_eq(yard.wren._queue.size(), 0)


func test_the_board_has_one_name() -> void:
	var pot := FileAccess.get_file_as_string("res://locale/greenfall.pot")
	assert_false("Requests Board" in pot)
	assert_false("Requests board" in pot)


func test_seed_ark_waves_explain_once_and_then_speak_seldom() -> void:
	DevHooks.args["open-planets"] = true
	Bloom.done_list().append("verdance_bloom")
	var bloom: Bloom = autofree(Bloom.new())
	bloom._report_waves()  # opens the count
	for wave: int in 11:
		GameState.inc_stat("plants_bloomed", Bloom.ark_target(wave))
		bloom._report_waves()
		if wave == 2:  # a Continue keeps what was said
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(int(GameState.stats.ark_waves), 11, "every wave pays")
	assert_eq(_toasts.size(), 3, "waves 1, 6 and 11: %s" % str(_toasts))
	assert_string_contains(_toasts[0], "{open_globe}")
	assert_string_contains(_toasts[1], "Seed Ark wave 6 ")
	assert_string_contains(_toasts[2], "Seed Ark wave 11 ")


func test_a_bloom_milestone_and_its_reward_are_one_message() -> void:
	PlanetCfg.current = "verdance"
	var bloom: Bloom = autofree(Bloom.new())
	bloom._celebrate("first_meadow")
	assert_eq(_toasts.size(), 1)
	assert_string_contains(_toasts[0], "First Meadow")
	assert_string_contains(_toasts[0], "1.8K")


func test_a_base_far_away_names_its_first_build_only() -> void:
	var yard: FarYard = autofree(FarYard.new())
	yard._say_built("bench")
	yard._say_built("bot_bay")
	assert_eq(_toasts.size(), 1)


func test_the_bin_is_not_explained_once_it_has_been_used() -> void:
	assert_true(await _bin_told(0))
	assert_false(await _bin_told(1))


func _bin_told(dumps: int) -> bool:
	_toasts.clear()
	GameState.flags.erase("bin_ok")
	GameState.stats["junk_dumps"] = dumps
	var camp := Camp.new()
	var yard: Node = autofree(Node.new())
	camp.world = yard
	add_child(camp)
	Camp.set_bin_ok(false)
	camp.build_bin()
	await get_tree().create_timer(Camp.BIN_TELL_S + 0.2).timeout
	camp.queue_free()
	return _toasts.any(func(t: String) -> bool: return t.begins_with(tr("Trash bin built.")) or "bin built" in t)


func test_nobody_speaks_of_juno_before_he_is_found() -> void:
	Glim.set_found(false)
	assert_false("Juno" in Tunes.first_cd_text("sunbaked"))
	Glim.set_found(true)
	assert_string_contains(Tunes.first_cd_text("sunbaked"), "Juno")


func test_wren_names_juno_when_the_card_does() -> void:
	var matched := 0
	for step: Dictionary in Economy.read_json("res://data/objectives.json")["objectives"]:
		if step["id"] == "glim":
			matched += 1
			assert_string_contains(str(step["text"]), "Juno")
			assert_string_contains(str(step["lines"][0]), "Juno")
	assert_eq(matched, 1, "Juno's card")


func test_auto_scan_promises_no_interval_it_does_not_keep() -> void:
	var matched := 0
	for tool_def: Dictionary in Economy.read_json("res://data/glim.json")["tracks"]:
		if tool_def["id"] == "auto":
			matched += 1
			assert_false("few seconds" in str(tool_def["desc"]))
			var every: Array = tool_def["values"].slice(1).map(func(v: Dictionary) -> float: return v["every"])
			assert_gt(every.size(), 1, "at least two scan intervals to compare")
			for i: int in range(1, every.size()):
				assert_lt(every[i], every[i - 1], "each level scans more often")
	assert_eq(matched, 1, "automatic scan track")


func test_words_that_ran_ahead_of_the_player() -> void:
	var pot := FileAccess.get_file_as_string("res://locale/greenfall.pot")
	assert_false(pot.is_empty(), "the translation template loaded")
	assert_false("keeps cleaning when you fly on" in pot, "the first base is woken before there is a rocket")
	assert_false("WREN reaches you through the signal tower. Each level makes her clearer." in pot, "WREN is he (Lucas's rule)")
	var drives := 0
	var cleanups := 0
	for goal: Dictionary in Economy.read_json("res://data/goals.json")["goals"]:
		if goal["id"] == "home_drive_5":
			drives += 1
			assert_string_contains(str(goal["short"]), "Orbital")
			assert_string_contains(str(goal["text"]), "Orbital")
		if goal["type"] == "planet_pct":  # the receipt (_complete_goal) uses the card's own words
			cleanups += 1
			assert_string_contains(Objectives.task_title(goal), tr("Clean %d%% of base areas") % roundi(float(goal["target"]) * 100.0))
	assert_eq(drives, 1, "Orbital drive card")
	assert_gt(cleanups, 0, "percentage cards")
