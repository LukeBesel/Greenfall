extends "res://tools/opus/o181/ach_test_base.gd"
## O181 · Unlock order after migrating a save that is missing intermediate milestone flags.
## Every case writes a historical (v0) save through SaveManager.write_dict and Continues through the
## real SaveManager.load_game (migrate v0->v7, from_dict, game_loaded), then runs the real
## Achievements.check_all / Bloom.check. Tests named *_base pin a base behaviour that the diffs in
## docs/opus/O181.md change (they flip when the diff is applied).

const T_OLD_1: float = 1_700_000_000.0  # hex_1 earned long ago
const T_OLD_50: float = 1_700_500_000.0  # hex_50 earned later
const T_NOW: float = 1_800_000_000.0  # the first check after Continue


func _codex_order(ids: Array) -> Array:
	# ui/codex_screen.gd:806-813: unlocked cards sorted newest stamp first.
	var um: Dictionary = Achievements.unlocked_map()
	var l: Array = ids.duplicate()
	l.sort_custom(func(a: String, b: String) -> bool: return float(um[a]) > float(um[b]))
	return l


## A save holding hex_1 and hex_50 but not the intermediate hex_10 (a tier added after the save, or
## lost in an older merge): Continue back-fills hex_10 with the current time, so the history shows
## the 10-hex tier as earned AFTER the 50-hex tier.
func test_missing_intermediate_tier_is_stamped_after_its_successor_base() -> void:
	GameState.stats["hexes_cleaned"] = 60
	assert_true(load_legacy(0, func(d: Dictionary) -> void:
		d["flags"]["achievements"] = {"hex_1": T_OLD_1, "hex_50": T_OLD_50}))
	watch_signals(EventBus)
	var got: Array[String] = Achievements.check_all(T_NOW)
	assert_eq(got, ["hex_10"] as Array[String], "only the missing tier unlocks")
	assert_signal_emit_count(EventBus, "achievement_unlocked", 1)
	var um: Dictionary = Achievements.unlocked_map()
	assert_eq(float(um["hex_1"]), T_OLD_1, "historical stamps are kept")
	assert_eq(float(um["hex_50"]), T_OLD_50)
	assert_eq(float(um["hex_10"]), T_NOW, "BASE: the back-filled tier gets the check time")
	assert_gt(float(um["hex_10"]), float(um["hex_50"]), "BASE: hex_10 is stamped after hex_50 (tier order inverted)")
	if float(um["hex_10"]) > float(um["hex_50"]):
		assert_eq(_codex_order(["hex_1", "hex_10", "hex_50"]), ["hex_10", "hex_50", "hex_1"],
			"so the Codex (newest first) lists hex_10 above hex_50")
	assert_eq(Achievements.check_all(T_NOW + 5.0), [] as Array[String], "nothing unlocks twice")


## A full catch-up from an old save: one check, catalogue order, one stamp, ach_25 in the same check.
func test_catch_up_unlocks_follow_catalogue_order_in_one_check() -> void:
	for k: String in ["hexes_cleaned", "cubes_made", "robots_built", "upgrades_bought", "distance_m"]:
		GameState.stats[k] = 100000
	assert_true(load_legacy(0))
	var got: Array[String] = Achievements.check_all(T_NOW)
	var order: Array[String] = []
	for a: Dictionary in Achievements.defs():
		if str(a["id"]) in got and str(a["id"]) != "ach_25":
			order.append(str(a["id"]))
	var without_meta: Array[String] = got.duplicate()
	without_meta.erase("ach_25")
	assert_eq(without_meta, order, "first pass unlocks in data/achievements.json order")
	assert_gt(got.size(), 3, "more than three: the live node folds these into one toast")
	for id: String in got:
		assert_eq(float(Achievements.unlocked_map()[id]), T_NOW, "%s shares the catch-up stamp" % id)


## Older worlds can hold a plain `true` instead of a stamp (systems/locker_items.gd _achievements).
## It still counts and still reaches the platform, but the Codex reads it as 1970-01-01 and sorts it
## below every dated unlock.
func test_boolean_unlock_from_old_world_shows_epoch_date_base() -> void:
	GameState.stats["hexes_cleaned"] = 10
	assert_true(load_legacy(0, func(d: Dictionary) -> void:
		d["flags"]["achievements"] = {"hex_1": true, "hex_10": T_OLD_50}))
	assert_true(Achievements.is_unlocked("hex_1"))
	assert_eq(Achievements.check_all(T_NOW), [] as Array[String], "nothing re-unlocks")
	var v: Variant = Achievements.unlocked_map()["hex_1"]
	assert_true(v is bool, "BASE: the bool survives migrate and from_dict")
	# ui/codex_screen.gd:856
	assert_eq(Time.get_date_string_from_unix_time(int(float(v))), "1970-01-01", "BASE: the card's date")
	var f: Object = fake()
	SteamService.attach(f, false)
	assert_eq(f.sets.get("HEX_1", 0), 1, "the platform still gets it once")


## Bloom milestones keep two records: flags.bloom_done (pays the reward) and flags.bloom_<id> (the
## achievement). A save with the milestone in bloom_done but the intermediate flag missing never
## gets the achievement: Bloom.check skips done milestones and nothing else writes the flag.
func test_bloom_done_without_flag_never_unlocks_base() -> void:
	assert_true(load_legacy(0, func(d: Dictionary) -> void:
		d["flags"]["bloom_done"] = ["first_meadow", "thriving_district"]
		d["flags"]["bloom_first_meadow"] = true))  # bloom_thriving_district missing
	var m: Dictionary = {"thriving_hexes": 100, "thriving_districts": 2, "planet_pct": 0.1}
	var cubes: float = GameState.get_currency("cubes").to_float()
	assert_eq(Bloom.check(m), [] as Array[String], "both milestones count as done")
	assert_eq(GameState.get_currency("cubes").to_float(), cubes, "no second payment")
	var got: Array[String] = Achievements.check_all(T_NOW)
	assert_true("bloom_meadow" in got)
	assert_false("bloom_district" in got, "BASE: the district achievement can never unlock")
	assert_false(Achievements.is_unlocked("bloom_district"), "BASE: and stays locked")


## The reverse skew: the achievement flag without the bloom_done entry pays the milestone again.
## Latent: every live writer (Bloom.check, Bloom.end_bloom, LateDirector.dev_post_finale) writes both.
func test_bloom_flag_without_done_pays_again_base() -> void:
	assert_true(load_legacy(0, func(d: Dictionary) -> void:
		d["flags"]["bloom_first_meadow"] = true
		d["flags"]["achievements"] = {"bloom_meadow": T_OLD_1}))
	var cubes: float = GameState.get_currency("cubes").to_float()
	var got: Array[String] = Bloom.check({"thriving_hexes": 30, "thriving_districts": 0, "planet_pct": 0.0})
	assert_eq(got, ["first_meadow"] as Array[String], "BASE: the milestone is celebrated again")
	assert_almost_eq(GameState.get_currency("cubes").to_float() - cubes, 1800.0, 0.01, "BASE: and its 1800 cubes paid again")
	assert_almost_eq(float(Achievements.unlocked_map()["bloom_meadow"]), T_OLD_1, 0.01, "the achievement itself is not re-sent")


## Version-0 achievement maps survive every migration step with their stamps. Key order does not:
## the writer sorts keys (JSON), so after any save the map is alphabetical, and the stamp is the only
## record of unlock order (ties from one catch-up check have no order at all).
func test_achievement_map_survives_v0_to_v7_byte_for_byte() -> void:
	var src: Dictionary = {"hex_50": T_OLD_50, "hex_1": T_OLD_1, "retired_x": 3.0}
	assert_true(load_legacy(0, func(d: Dictionary) -> void:
		d["flags"]["achievements"] = src.duplicate()))
	var um: Dictionary = Achievements.unlocked_map()
	var want: Array = src.keys()
	want.sort()
	assert_eq(um.keys(), want, "same keys, alphabetical after the save (insertion order lost)")
	for k: String in src:
		assert_eq(float(um[k]), float(src[k]))
	assert_eq(Achievements.unlocked_count(), 2, "retired ids kept but not counted")
