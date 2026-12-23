extends GutTest
## Request 18 gives the Lucky Clover. A save already past it gets the part on load, once.

var _keep: Dictionary


func before_each() -> void:
	_keep = {"flags": GameState.flags, "stats": GameState.stats, "cur": GameState.currencies}
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}


func after_each() -> void:
	GameState.flags = _keep["flags"]
	GameState.stats = _keep["stats"]
	GameState.currencies = _keep["cur"]


## The board as the game starts it on a loaded save.
func _load_board() -> void:
	var c := Contracts.new()
	add_child_autofree(c)
	c.set_process(false)


func test_a_save_past_request_18_gets_the_lucky_clover_once() -> void:
	GameState.flags["contracts"] = {"slots": [], "done_total": 22.0, "track_done": 22.0}  # numbers as a save file holds them
	_load_board()
	assert_eq(RobotBuilder.count("lucky_clover"), 1, "the Locker says 18 of 18 requests, so it is owned")
	_load_board()
	assert_eq(RobotBuilder.count("lucky_clover"), 1, "Continue adds no second one")
	assert_true(RobotBuilder.take_part("lucky_clover"))
	_load_board()
	assert_eq(RobotBuilder.count("lucky_clover"), 0, "a part that was used up does not come back")


func test_a_save_before_request_18_waits_for_it() -> void:
	GameState.flags["contracts"] = {"slots": [], "done_total": 17.0, "track_done": 17.0}
	_load_board()
	assert_eq(RobotBuilder.count("lucky_clover"), 0)
