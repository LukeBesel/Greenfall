extends GutTest
## Achievements that count work ("Press 1,000 bales") go on after a flight to another planet. Every
## world's save counts its own from zero (systems/achievements.gd journey_value, persist_save).

var _saved: Array


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, CradleMode.profile, SaveManager.slot]
	GameState.flags = {}
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.worlds().append({"index": 1, "seed": 1, "slot": 1, "claimed": 0, "stats": {}})
	add_child_autofree(Achievements.new())
	_land(0, {})


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	CradleMode.profile = _saved[2]
	SaveManager.slot = _saved[3]


## What a save does on the way out, then the profile as it comes back from its file.
func _leave() -> void:
	get_tree().call_group("persist", "persist_save")
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))


func _land(world: int, stats: Dictionary) -> void:
	CradleMode.profile["current"] = world
	SaveManager.slot = world
	GameState.stats = {"junk_removed": {}, "cubes_earned_total": [0.0, 0]}
	GameState.stats.merge(stats, true)


func _met(id: String) -> bool:
	return Achievements.met(Achievements.def(id))


func test_the_count_goes_on_from_the_last_planet() -> void:
	var units: float = 600.0 / Codex.kg_per_unit("metal")
	_land(0, {"cubes_made": 900, "junk_removed": {"metal": units}, "cubes_earned_total": BigNum.from_float(600000.0).serialize()})
	assert_almost_eq(Achievements.progress("cube_1000"), 0.9, 0.0001)
	_leave()
	_land(1, {"cubes_made": 50, "junk_removed": {"metal": units}, "cubes_earned_total": BigNum.from_float(300000.0).serialize()})
	assert_almost_eq(Achievements.progress("cube_1000"), 0.95, 0.0001, "bales: 900 there, 50 here")
	assert_true(_met("kg_total"), "600 kg there, 600 kg here")
	assert_almost_eq(Achievements.progress("earn_1m"), 0.9, 0.0001)
	GameState.stats["cubes_made"] = 100
	assert_has(Achievements.check_all(5.0), "cube_1000")


func test_going_back_and_forth_counts_nothing_twice() -> void:
	_land(0, {"cubes_made": 400})
	_leave()
	_land(1, {"cubes_made": 200})
	_leave()
	for k: int in 2:
		_land(0, {"cubes_made": 400})
		_leave()
		assert_almost_eq(Achievements.progress("cube_1000"), 0.6, 0.0001)
		_land(1, {"cubes_made": 200})
		_leave()
		assert_almost_eq(Achievements.progress("cube_1000"), 0.6, 0.0001)


func test_what_travels_already_is_not_added_up() -> void:
	_land(0, {"cds_found": 2})
	_leave()
	_land(1, {"cds_found": 2})  # the CDs come along (LockerItems.restore)
	assert_false(_met("trail_cds_found_3"), "two CDs are two CDs on every planet")


## Only the numbers are read (stat_values). Nothing is sent: Steam is off in a headless run.
func test_the_numbers_for_steam_are_the_whole_journeys() -> void:
	assert_false(SteamService.active)
	_land(0, {"cubes_made": 900, "plants_planted": 40, "plants_bloomed": 30, "time_played": 630.0, "shards_found": 3})
	_leave()
	_land(1, {"cubes_made": 50, "plants_planted": 5, "plants_bloomed": 2, "time_played": 330.0, "shards_found": 3})
	var sent: Dictionary = SteamService.stat_values()
	assert_eq(int(sent["CUBES_MADE"]), 950, "900 there, 50 here")
	assert_eq(int(sent["PLANTS_PLANTED"]), 45)
	assert_eq(int(sent["PLANTS_BLOOMED"]), 32)
	assert_eq(int(sent["MINUTES_PLAYED"]), 16)
	assert_eq(int(sent["SHARDS_FOUND"]), 3, "the shards come along")
	CradleMode.profile = {}
	assert_eq(int(SteamService.stat_values()["CUBES_MADE"]), 50, "asked before the profile is read")
	assert_true(CradleMode.profile.is_empty(), "and it is still to be read")


func test_animals_seen_and_photographed_elsewhere_still_count() -> void:
	var seen: Array = Codex.shown().filter(func(e: Dictionary) -> bool: return e["cat"] == "animals").map(func(e: Dictionary) -> String: return e["key"])
	var photos: Array = Collection.defs().map(func(t: Dictionary) -> String: return t["id"]).filter(func(id: String) -> bool: return id.begins_with("pic_"))
	GameState.flags = {"codex": seen.slice(0, 9), "trinkets": photos.slice(0, 5), "fauna_seen": ["lizard"], "fauna_photos": ["lizard"]}
	assert_almost_eq(Achievements.progress("naturalist"), 0.9, 0.0001)
	assert_false(_met("wild_photos"))
	GameState.flags["codex"] = seen.slice(0, 10)
	GameState.flags["trinkets"] = photos.slice(0, 6)
	assert_true(_met("naturalist"))
	assert_true(_met("wild_photos"))
