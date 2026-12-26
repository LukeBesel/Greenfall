extends "res://tests/support/gap_saves.gd"
## "Recover a planet" under Profiles (systems/opus/o122/recovery_candidates.gd, CradleMode.restore_orphan):
## an older profile file came back, from a cloud or a backup, and does not know a planet whose save is on
## the disk. The player gets it back whole, and only what belongs to this game is offered.


func _offers() -> Dictionary:
	var out := {}
	for c: Dictionary in CradleMode.RecoveryCandidates.scan(SaveManager.save_dir(), CradleMode.profile)["candidates"]:
		out[int(c["slot"])] = str(c["status"])
	return out


## A save of planet `id` with nothing else in it.
func _bare(slot: int, id: String, more: Dictionary = {}) -> void:
	var d := {"version": GameState.SAVE_VERSION, "saved_unix": 1000.0 + slot, "flags": {}, "stats": {"time_played": 7200.0},
		"orbit": {"schema": 1, "planet_id": id}}
	d.merge(more, true)
	assert_true(SaveManager.write_dict(SaveManager.slot_path(slot), d))


func test_a_planet_the_profile_forgot_comes_back_as_it_was() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(137.0)
	GameState.add_currency("parts", BigNum.from_float(23.0))
	save()
	var old := SaveManager.read_dict(CradleMode.profile_path())
	play_on(1, 512.0)
	GameState.add_currency("parts", BigNum.from_float(7.0))
	save()
	var parts := have("parts")
	assert_true(Homeward.travel_to_planet(0, null))
	save()
	assert_eq(have("parts"), 23.0, "home has its own Parts")
	lose("profile.")
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), old), "the profile from before the flight")
	start_game()
	assert_eq(planets(), [0], "Ochre is not on its list")
	var file: String = world_files()["slot_1.save"]
	assert_eq(_offers(), {1: "offer"})
	assert_true(CradleMode.restore_orphan(1))
	assert_eq(planets(), [0, 1])
	assert_eq(world_files()["slot_1.save"], file, "its save was not touched")
	assert_eq(Homeward.current_planet(), 0, "Lumi stays where he is")
	assert_eq(have("cubes"), 137.0)
	assert_false(CradleMode.restore_orphan(1), "once is enough")
	start_game()
	assert_eq(planets(), [0, 1], "it is still there after the next start")
	assert_true(Homeward.travel_to_planet(1, null))
	assert_eq(have("cubes"), 512.0, "all is there")
	assert_eq(have("parts"), parts, "Parts are counted once, without a second arrival kit")
	assert_true(Homeward.travel_to_planet(0, null))
	assert_eq(have("parts"), 23.0, "and home kept its own")


func test_a_save_of_another_game_is_not_offered() -> void:
	save()
	_bare(4, "rime")
	start_game()
	var files := world_files()
	assert_eq(_offers(), {4: "weak"}, "nothing says it belongs here")
	assert_false(CradleMode.restore_orphan(4))
	assert_false(CradleMode.restore_orphan(4, true))
	assert_false(CradleMode.restore_orphan(5), "and a slot without a save is no planet")
	assert_eq(planets(), [0])
	assert_eq(world_files(), files)


func test_of_two_saves_of_one_planet_the_player_picks_one() -> void:
	save()
	_bare(0, "verdance", {"campaign_parts": {"rev": 5, "amount": [1.0, 1], "carry": 0.0, "slots": [0, 3, 4]}})
	_bare(3, "rime")
	_bare(4, "rime")
	start_game()
	assert_eq(_offers(), {3: "tie", 4: "tie"})
	assert_false(CradleMode.restore_orphan(3), "the game does not choose for him")
	assert_eq(planets(), [0])
	assert_true(CradleMode.restore_orphan(3, true), "his choice")
	assert_eq(planets(), [0, 3])
	assert_eq(int(CradleMode.worlds()[1]["slot"]), 3)
	assert_eq(_offers(), {4: "conflict"})
	assert_false(CradleMode.restore_orphan(4, true), "there are never two Rimes")
	assert_true(FileAccess.file_exists(SaveManager.slot_path(4)), "the other one is kept")
