extends GutTest
## A save from the planting game was still offered the Robot Nursery for 2,500 Cubes. On the round
## world no robot can retire (its crew isn't in Fleet.robots()), so the garden stayed empty for good.

var _flags: Dictionary
var _world: Dictionary
var _force: int


func before_each() -> void:
	_flags = GameState.flags
	_world = GameState.world
	_force = AutoGrow.force
	GameState.flags = {"first_sprout": true}  # an old save: something was planted by hand
	GameState.world = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.world = _world
	AutoGrow.force = _force


func test_an_old_save_is_not_offered_a_nursery_nobody_can_use() -> void:
	AutoGrow.force = 1
	assert_false(HubBuilds.listed(null, "nursery"))
	assert_true(HubBuilds.listed(null, "shack"), "the other builds stay")


func test_the_planting_game_still_offers_it() -> void:
	AutoGrow.force = 0
	assert_true(HubBuilds.listed(null, "nursery"))


func test_a_nursery_that_stands_stays() -> void:
	AutoGrow.force = 1
	YardBuilds.mark_built("nursery")
	assert_true(HubBuilds.is_built(null, "nursery"))
	assert_true(ExtrasPanel.tab_open("nursery"))
