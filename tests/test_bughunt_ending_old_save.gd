extends GutTest
## [bughunt] A save from the one-planet release has seen the ending film (the Cradle comes home:
## flags.verdance_ending_seen) but has no flags.verdance_end_step: that key came later, with the
## onward ending. With the other planets open, EndingWatch.owed() read only the step, so such a save
## got a second ending (film, numbers, credits) as soon as WREN had said her exit lines.

var _flags: Dictionary
var _homeward: Variant
var _args: Dictionary
var _profile: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	_flags = GameState.flags.duplicate(true)
	_homeward = GameState.world.get("homeward")
	_homeward = (_homeward as Dictionary).duplicate(true) if _homeward is Dictionary else null
	_args = DevHooks.args.duplicate()
	DevHooks.args.erase("close-planets")
	DevHooks.args["open-planets"] = "1"


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.flags = _flags
	if _homeward == null:
		GameState.world.erase("homeward")
	else:
		GameState.world["homeward"] = _homeward
	DevHooks.args = _args


func _earned() -> void:
	GameState.flags.erase(VerdanceEnding.STEP)
	GameState.flags.erase(VerdanceEnding.FLAG)
	Homeward.mark_beat(StoryArc.exit_beat(0))


func test_a_save_that_earned_it_is_owed_the_film() -> void:
	_earned()
	assert_false(Homeward.ends_here(), "the other planets are open")
	assert_eq(EndingWatch.owed(), "film")


func test_a_save_that_saw_the_cradle_come_home_is_not_owed_a_second_ending() -> void:
	_earned()
	GameState.flags[VerdanceEnding.FLAG] = true
	GameState.flags[VerdanceEnding.FLAG_AT] = [0.0, 0.0, 0.0]
	assert_true(VerdanceEnding.over(), "the ending is behind this save")
	assert_eq(EndingWatch.owed(), "", "no second ending film for a save that has seen one")


func test_a_one_planet_ending_closed_in_the_middle_still_owes_its_rest() -> void:
	_earned()
	GameState.flags[VerdanceEnding.FLAG] = true
	GameState.flags[VerdanceEnding.STEP] = "stats"
	assert_eq(EndingWatch.owed(), "rest", "the credits are still to come")
