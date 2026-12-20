extends "res://tools/opus/o181/ach_test_base.gd"
## O185 · Change profiles while an achievement acknowledgment is still delayed.
## Delayed acknowledgments on this base: (1) the platform store (SteamService marks a store and sends
## it STORE_DELAY = 2 s later), (2) the live tracker's toast (once a second, and quiet catch-up on the
## first tick after loading). Profiles are switched the way ui/profile_picker.gd does it
## (SaveManager.set_profile + CradleMode.reload_for_profile + SaveManager.load_game) with real save
## files under SaveManager.dev_dir. The platform is tools/opus/o181/fake_platform.gd.


func _use(n: int) -> void:
	SaveManager.set_profile(n)
	CradleMode.reload_for_profile()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game(), "profile %d loads" % n)
	else:
		GameState.new_game()


func _make_profiles() -> void:
	# p1: a long game; p2: a short one. Both saved through the real writer.
	_use(1)
	GameState.stats["hexes_cleaned"] = 260
	GameState.stats["cubes_made"] = 1200
	Achievements.check_all(1000.0)
	assert_true(SaveManager.save_game(false))
	_use(2)
	GameState.stats["hexes_cleaned"] = 3
	assert_true(SaveManager.save_game(false))


## p1 unlocks, the store is still pending, the player switches to p2: the one store that follows
## commits p1's unlock (correct: Steam achievements are per account) together with p2's stats, which
## overwrite p1's larger lifetime stats on the account.
func test_pending_store_carries_next_profile_stats_over_account_stats_base() -> void:
	_make_profiles()
	var f: Object = fake()
	_use(1)
	SteamService.attach(f, false)  # launch on p1: sync pushes p1
	SteamService.store_now()
	assert_eq(int(f.stats["HEXES_CLEANED"]), 260)
	GameState.stats["hexes_cleaned"] = 300
	GameState.stats["cubes_made"] = 2000
	GameState.stats["robots_built"] = 1
	var got: Array[String] = Achievements.check_all()
	assert_eq(got, ["robot_1"] as Array[String])
	var before: int = f.stored
	assert_true(SteamService._store_pending, "acknowledgment delayed")
	assert_true(SaveManager.save_game(false), "quit to title saves p1")
	_use(2)  # profile picker within the 2 s window; game_loaded -> sync_achievements + push_stats
	SteamService.store_now()  # the delayed store fires once
	assert_eq(f.stored - before, 1, "one store for both profiles' calls")
	var snap: Dictionary = f.stored_snapshots[-1]
	assert_true(snap["achieved"].has("ROBOT_1"), "p1's unlock is committed (account-level)")
	assert_eq(int(snap["stats"]["HEXES_CLEANED"]), 3, "BASE: the account's lifetime stat drops from 300 to p2's 3")
	assert_eq(int(snap["stats"]["CUBES_MADE"]), 0, "BASE: and bales from 2000 to 0")
	assert_false(Achievements.is_unlocked("robot_1"), "p2's save never gets p1's unlock")
	assert_false(Achievements.is_unlocked("hex_250"))


## Steamworks can mark a stat "increment only"; then the lower write is refused and the game ignores
## the refusal (SteamService.push_stats drops setStat*'s return).
func test_increment_only_stats_refuse_the_lower_profile() -> void:
	_make_profiles()
	var f: Object = fake()
	f.increment_only = true
	_use(1)
	SteamService.attach(f, false)
	_use(2)
	SteamService.store_now()
	assert_eq(int(f.stats["HEXES_CLEANED"]), 260, "kept by the platform rule, not by the game")


## The live tracker's toast is per scene: a stat reached in p1 but not yet checked when the player
## leaves is never announced in p2 and is announced (once) when p1 comes back.
func test_unchecked_unlock_is_attributed_to_its_own_profile() -> void:
	_make_profiles()
	var f: Object = fake()
	SteamService.attach(f, false)
	_use(1)
	var a := tracker()
	a._process(1.5)  # first tick: quiet catch-up
	toasts.clear()
	GameState.stats["robots_built"] = 1  # robot_1 is due at the next tick ...
	assert_true(SaveManager.save_game(false))  # ... but the player quits to title first
	a.queue_free()
	_use(2)
	var b := tracker()
	b._process(1.5)
	b._process(1.5)
	assert_false(Achievements.is_unlocked("robot_1"), "p2 does not get p1's due unlock")
	assert_eq(toasted("robot_1"), 0)
	assert_eq(int(f.sets.get("ROBOT_1", 0)), 0, "nor does the platform from p2")
	assert_true(SaveManager.save_game(false))
	b.queue_free()
	_use(1)
	var c := tracker()
	c._process(1.5)
	assert_true(Achievements.is_unlocked("robot_1"), "p1 unlocks it on return")
	assert_eq(toasted("robot_1"), 1, "announced once in p1 (a single catch-up shows its own toast)")
	assert_eq(int(f.sets.get("ROBOT_1", 0)), 1)


## Alternating profiles re-sends nothing the platform already has (getAchievement guard), and every
## profile's map stays its own.
func test_alternating_profiles_resend_nothing() -> void:
	_make_profiles()
	var f: Object = fake()
	_use(1)
	SteamService.attach(f, false)
	var first: int = f.total_sets()
	assert_gt(first, 0)
	var p1: Dictionary = Achievements.unlocked_map().duplicate()
	for i: int in 4:
		_use(2 if i % 2 == 0 else 1)
	assert_eq(f.total_sets(), first, "no repeat setAchievement across four switches")
	assert_eq(Achievements.unlocked_map(), p1, "p1's map unchanged after the round trip")
