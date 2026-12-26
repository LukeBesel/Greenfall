extends "res://tests/support/gap_saves.gd"
## profile.save and all its copies are lost (systems/profile_index_recovery.gd, CradleMode.recover_index):
## the planets are found again from their own saves. When they do not fit together nothing is guessed: the
## game goes on at home, no save is touched, and no second copy of a planet can be started.

const IndexRecovery := preload("res://systems/profile_index_recovery.gd")


func test_both_planets_come_back_with_all_they_had() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(137.0)
	GameState.add_currency("parts", BigNum.from_float(23.0))
	save()
	play_on(1, 512.0)
	GameState.add_currency("parts", BigNum.from_float(7.0))
	save()
	var known := IndexRecovery.identity(CradleMode.worlds())
	var parts := have("parts")
	var files := world_files()
	lose("profile.")
	start_game()
	assert_eq(IndexRecovery.identity(CradleMode.worlds()), known, "the same worlds in the same order")
	assert_eq(world_files(), files, "looking for them wrote nothing")
	assert_eq(Homeward.current_planet(), 1, "he is where he was")
	assert_eq(have("cubes"), 512.0)
	assert_eq(have("parts"), parts)
	assert_true(Homeward.travel_to_planet(0, null))
	assert_eq(have("cubes"), 137.0, "Verdance kept its own Cubes")
	assert_eq(have("parts"), 23.0, "and its own Parts, counted once")
	assert_true(Homeward.travel_to_planet(1, null))
	assert_eq(have("cubes"), 512.0)
	assert_eq(have("parts"), parts, "and Ochre its own")


func test_a_planet_missing_in_between_stops_the_guess_but_costs_no_save() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(137.0)
	save()
	play_on(1, 512.0)
	play_on(2, 900.0)
	lose("profile.")
	lose("slot_1.")
	var files := world_files()
	start_game()
	assert_eq(planets(), [0], "home, and nothing made up")
	assert_eq(have("cubes"), 137.0, "Verdance is played on")
	assert_ne(SaveManager.damage_notice, "", "the player is told")
	assert_eq(Homeward.flight_blocker(2), tr("A save of %s is still on this computer but is not linked to this profile") % Homeward.planet_name(2),
		"the map says why Tidewell is shut, and not that a drive is missing")
	assert_false(Homeward.travel_to_planet(2, null), "no second Tidewell over the first")
	save()
	start_game()
	assert_true(CradleMode.index_held("tidewell"), "also after the next start")
	assert_eq(world_files().get("slot_2.save"), files["slot_2.save"], "its save is as it was")
	# Ochre's save is really gone: that flight is free.
	assert_false(CradleMode.index_held("ochre"))
	assert_true(Homeward.travel_to_planet(1, null))
	save()
	assert_eq(planets(), [0, 1])
	assert_eq(world_files().get("slot_2.save"), files["slot_2.save"], "and it takes no other planet's place")


func test_two_saves_of_one_planet_are_both_kept() -> void:
	save()
	play_on(1, 512.0)
	var dir := SaveManager.save_dir()
	lose("profile.")
	assert_eq(DirAccess.copy_absolute(dir.path_join("slot_1.save"), dir.path_join("slot_3.save")), OK)
	var files := world_files()
	start_game()
	assert_eq(planets(), [0])
	assert_true(CradleMode.index_held("ochre"), "the game does not choose one of the two")
	assert_false(Homeward.travel_to_planet(1, null))
	assert_eq(world_files().get("slot_1.save"), files["slot_1.save"])
	assert_eq(world_files().get("slot_3.save"), files["slot_3.save"])
	# The player moves both files away: the planet is free again.
	lose("slot_1.")
	lose("slot_3.")
	assert_false(CradleMode.index_held("ochre"))
