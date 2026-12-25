extends "res://tests/support/gap_saves.gd"
## Payments whose two halves lie in two files, the world's and the profile's (systems/settlement.gd). One of
## the files can come back older than the other: nothing is then paid twice, and nothing paid for is lost.

const Settlement := preload("res://systems/settlement.gd")


## The world's file from before comes back beside the newer profile.
func _roll_back_world(old: Dictionary) -> void:
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), old))
	start_game()


func test_parts_of_a_goal_are_not_paid_again_by_an_older_world_file() -> void:
	Homeward.make_planet_world(1)  # two planets: they share their Parts
	GameState.add_currency("parts", BigNum.from_float(10.0))
	save()
	var old := SaveManager.read_dict(SaveManager.slot_path())
	assert_eq(Settlement.pay_parts_once("goal:first", 25.0), 25.0)
	save()
	_roll_back_world(old)
	assert_eq(have("parts"), 35.0, "the shared Parts are the profile's")
	assert_false(Settlement.parts_due("goal:first"))
	assert_eq(Settlement.pay_parts_once("goal:first", 25.0), 0.0, "the goal is reached again and its Parts are there already")
	assert_eq(have("parts"), 35.0)
	assert_eq(Settlement.pay_parts_once("goal:second", 5.0), 5.0, "another goal pays as always")
	save()
	start_game()
	assert_eq(have("parts"), 40.0)
	assert_false(Settlement.parts_due("goal:first"), "it is remembered")


func test_with_one_planet_an_older_file_pays_again() -> void:
	GameState.add_currency("parts", BigNum.from_float(10.0))
	save()
	var old := SaveManager.read_dict(SaveManager.slot_path())
	assert_eq(Settlement.pay_parts_once("goal:first", 25.0), 25.0)
	save()
	_roll_back_world(old)
	assert_eq(have("parts"), 10.0, "the Parts went back with the world")
	assert_true(Settlement.parts_due("goal:first"), "so the goal owes them")
	assert_eq(Settlement.pay_parts_once("goal:first", 25.0), 25.0)
	assert_eq(have("parts"), 35.0)


func test_a_drive_that_was_paid_for_stays_when_the_profile_is_the_older_file() -> void:
	Homeward.hud_override = Homeward.leave_pct(0)
	var cost: Dictionary = Homeward.next_drive()["cost"]
	GameState.add_currency("cubes", BigNum.from_float(float(cost["cubes"]) + 31.0))
	GameState.add_currency("parts", BigNum.from_float(float(cost["parts"]) + 9.0))
	save()
	var old := SaveManager.read_dict(CradleMode.profile_path())
	assert_true(Homeward.buy_drive())
	var tier := Homeward.drive()
	assert_gt(tier, 0)
	lose("profile.")
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), old), "the profile from before he paid")
	start_game()
	assert_eq(Homeward.drive(), tier, "the world says it is paid")
	assert_eq(have("cubes"), 31.0, "once")
	assert_eq(have("parts"), 9.0)
	save()
	start_game()
	assert_eq(Homeward.drive(), tier, "and now the profile knows it too")


func test_hundreds_of_cleaned_hexes_do_not_push_a_goal_out_of_the_book() -> void:
	Homeward.make_planet_world(1)
	Settlement.note_parts("goal:first")
	for i: int in 250:
		Settlement.note_parts("hex:%d" % i)
		if i % 50 == 49:
			save()  # the game saves every minute: the oldest go first
	assert_false(Settlement.parts_due("goal:first"), "the goal is still written down")
	assert_false(Settlement.parts_due("hex:249"), "and the last hex")
	assert_lt(Settlement.book(GameState.flags).size(), 250, "the book does not grow for ever")
	assert_lt(Settlement.book(CradleMode.profile).size(), 250)
