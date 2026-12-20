extends "res://tools/opus/o181/ach_test_base.gd"
## O183 · Replay notifications the platform did not take, against an offline adapter.
## No Steam call: tools/opus/o181/fake_platform.gd handed to SteamService.attach(fake, false).
## Boundaries (O113 covered init failure, refused set then next launch, and quit; O099 covered
## relaunch replay with and without getAchievement):
##   A. unlocks while the adapter is detached (suppressed by `active`), then attach mid-session;
##   B. the adapter is up but the user's stats have not arrived (stats_ready = false): every
##      setAchievement / setStat refused, getAchievement ret=false; the stats arrive later in the session;
##   C. storeStats fails (offline backend) and is not retried until the next save;
##   D. the speed test's unlocks (PerfBench.active) never reach the platform.
## *_base pins the base behaviour the O183 diff in docs/opus/O181.md changes.


func _ids_in_catalogue_order(ids: Array) -> Array[String]:
	var out: Array[String] = []
	for a: Dictionary in Achievements.defs():
		if str(a["id"]) in ids:
			out.append(SteamService.api_name(str(a["id"])))
	return out


func test_detached_unlocks_replay_once_on_attach() -> void:
	GameState.stats["hexes_cleaned"] = 50
	GameState.stats["cubes_made"] = 1
	var got: Array[String] = Achievements.check_all()
	assert_eq(got.size(), 4)
	var f: Object = fake()
	assert_eq(f.log.size(), 0, "nothing reached the adapter while detached")
	SteamService.attach(f, false)
	assert_eq(f.set_order(), _ids_in_catalogue_order(got), "attach replays each suppressed unlock once, catalogue order")
	SteamService.store_now()
	assert_eq(f.stored, 1)
	EventBus.game_loaded.emit()
	assert_eq(f.total_sets(), 4, "a later sync sends nothing again")


func test_stats_not_ready_loses_unlocks_until_next_load_base() -> void:
	var f: Object = fake()
	f.stats_ready = false
	GameState.stats["hexes_cleaned"] = 1
	Achievements.check_all()
	SteamService.attach(f, false)  # sync: HEX_1 refused
	GameState.stats["cubes_made"] = 1
	Achievements.check_all()  # live unlock: CUBE_1 refused
	assert_eq(f.refused.get("HEX_1", 0), 1)
	assert_eq(f.refused.get("CUBE_1", 0), 1)
	f.stats_ready = true  # the user's stats arrive a moment later
	GameState.stats["robots_built"] = 1
	Achievements.check_all()
	for i: int in 5:
		SteamService._process(SteamService.STORE_DELAY + 0.1)  # the session goes on
	assert_true(f.achieved.has("ROBOT_1"), "new unlocks go through")
	assert_false(f.achieved.has("HEX_1"), "BASE: the refused replay is not retried this session")
	assert_false(f.achieved.has("CUBE_1"), "BASE: nor the refused live unlock")
	assert_true(relaunch(), "save and Continue: game_loaded -> sync_achievements")
	assert_true(f.achieved.has("HEX_1") and f.achieved.has("CUBE_1"), "the next load replays both")
	assert_eq(f.total_sets(), 3, "each accepted exactly once")


func test_failed_store_waits_for_the_next_save() -> void:
	var f: Object = fake()
	SteamService.attach(f, false)
	SteamService.store_now()
	var base: int = f.stored
	f.online = false
	GameState.stats["hexes_cleaned"] = 1
	Achievements.check_all()
	SteamService._process(SteamService.STORE_DELAY + 0.1)
	assert_eq(f.stored, base, "store refused offline")
	assert_false(SteamService._store_pending, "BASE: the refusal is dropped, no retry is queued")
	f.online = true
	for i: int in 3:
		SteamService._process(SteamService.STORE_DELAY + 0.1)
	assert_eq(f.stored, base, "BASE: nothing stores until something else queues a store")
	assert_true(SaveManager.save_game(false))  # autosave: game_saved -> push_stats -> store queued
	SteamService._process(SteamService.STORE_DELAY + 0.1)
	assert_eq(f.stored, base + 1, "the next save stores it")
	assert_true(f.stored_snapshots[-1]["achieved"].has("HEX_1"))


func test_speed_test_unlocks_never_reach_the_platform() -> void:
	var f: Object = fake()
	SteamService.attach(f, false)
	var keep: Dictionary = GameState.to_dict()
	PerfBench.active = true
	GameState.stats["hexes_cleaned"] = 10
	var got: Array[String] = Achievements.check_all()
	PerfBench.active = false
	assert_eq(got.size(), 2, "the bench's state unlocked two")
	assert_eq(f.total_sets(), 0, "suppressed")
	GameState.from_dict(keep)  # PerfBench._restore puts the snapshot back
	EventBus.game_loaded.emit()
	assert_eq(f.total_sets(), 0, "and never replayed after the restore")
