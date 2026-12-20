extends "res://tools/opus/o181/ach_test_base.gd"
## O182 · Two (or more) milestones completed on the same settlement tick.
## The live tracker (Achievements._process, once a second) is driven by hand; a crew settlement or a
## multi-hex clean raises several stats between two of its ticks. Real Achievements, EventBus,
## SteamService (fake platform, tools/opus/o181/fake_platform.gd). *_base pins a base behaviour that
## the diff in docs/opus/O181.md (O182 section) changes.


func _settle_first_tick(n: Achievements) -> void:
	n._process(1.5)  # the quiet catch-up tick after loading
	toasts.clear()


## Same tick, same stat: 0 -> 10 hexes crosses hex_1 and hex_10; plus a second stat's tier.
func test_two_tiers_and_a_second_stat_in_one_tick() -> void:
	var f: Object = fake()
	SteamService.attach(f, false)
	var n := tracker()
	_settle_first_tick(n)
	watch_signals(EventBus)
	GameState.stats["hexes_cleaned"] = 10  # one settlement: ten cells reported clean
	GameState.stats["cubes_made"] = 1
	n._process(1.5)
	for id: String in ["hex_1", "hex_10", "cube_1"]:
		assert_true(Achievements.is_unlocked(id), id)
		assert_eq(toasted(id), 1, "%s announced once" % id)
		assert_eq(int(f.sets.get(SteamService.api_name(id), 0)), 1, "%s reaches the platform once" % id)
	assert_signal_emit_count(EventBus, "achievement_unlocked", 3)
	var um: Dictionary = Achievements.unlocked_map()
	assert_eq(float(um["hex_1"]), float(um["hex_10"]), "one stamp for the tick")
	assert_eq(f.set_order(), ["HEX_1", "HEX_10", "CUBE_1"], "platform order = catalogue order")
	n._process(1.5)
	assert_eq(toasts.size(), 3, "the next tick repeats nothing")


## The meta achievement (ach_25) completes in the same tick as the two unlocks that reach 25.
func test_meta_achievement_closes_in_the_same_tick() -> void:
	var hist: Dictionary = {}
	for a: Dictionary in Achievements.defs():
		var id: String = str(a["id"])
		if id.begins_with("hex_") or id == "ach_25" or id == "cube_1" or id == "cube_100":
			continue
		hist[id] = 1000.0
		if hist.size() == 23:
			break
	GameState.flags["achievements"] = hist
	var n := tracker()
	_settle_first_tick(n)
	watch_signals(EventBus)
	GameState.stats["hexes_cleaned"] = 1
	GameState.stats["cubes_made"] = 1
	n._process(1.5)
	assert_true(Achievements.is_unlocked("ach_25"), "24 + 1 in one tick: the second pass catches the meta")
	assert_eq(Achievements.unlocked_count(), 26)
	assert_signal_emit_count(EventBus, "achievement_unlocked", 3)
	for id: String in ["hex_1", "cube_1", "ach_25"]:
		assert_eq(toasted(id), 1, id)


## Museum._complete_moment (systems/museum.gd:544) calls the static Achievements.check_all() outside
## the live node. Whatever else is due at that moment unlocks there too, but only the live node's own
## check_all return list is toasted, so those unlocks reach the save and the platform with no toast.
func test_out_of_band_check_swallows_concurrent_toasts_base() -> void:
	var f: Object = fake()
	SteamService.attach(f, false)
	var n := tracker()
	_settle_first_tick(n)
	GameState.stats["eggs_found"] = 15  # the 15th curiosity went on the last plinth
	GameState.flags["museum_complete"] = true
	Achievements.check_all()  # what Museum._complete_moment runs
	n._process(1.5)
	for id: String in ["curio_5", "curio_15", "museum_complete"]:
		assert_true(Achievements.is_unlocked(id), id)
		assert_eq(int(f.sets.get(SteamService.api_name(id), 0)), 1, "%s reached the platform" % id)
		assert_eq(toasted(id), 0, "BASE: %s is never announced" % id)


## Two checks in the same frame (out-of-band then the live node) never double-emit.
func test_two_checks_in_one_frame_never_duplicate() -> void:
	var f: Object = fake()
	SteamService.attach(f, false)
	var n := tracker()
	_settle_first_tick(n)
	watch_signals(EventBus)
	GameState.stats["hexes_cleaned"] = 50
	var a: Array[String] = Achievements.check_all()
	var b: Array[String] = Achievements.check_all()
	n._process(1.5)
	assert_eq(a, ["hex_1", "hex_10", "hex_50"] as Array[String])
	assert_eq(b, [] as Array[String])
	assert_signal_emit_count(EventBus, "achievement_unlocked", 3)
	assert_eq(f.total_sets(), 3)
