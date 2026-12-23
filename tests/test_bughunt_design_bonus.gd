extends GutTest
## Bug hunt: a robot design's +2% speed counts only once the design can be seen on that robot. A Mk I
## is too rusty to paint: the choice is kept and starts working at Mk II.

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = _flags


func test_a_design_on_a_mk1_gives_nothing_until_mk2() -> void:
	var plain: float = Economy.robot_stat("scoopie", "speed")
	GameState.flags["robot_designs"] = {"scoopie": {"theme": "aurora"}}
	assert_eq(Economy.robot_stat("scoopie", "speed"), plain, "no bonus from a design nobody can see")
	assert_eq(Designs.breakdown("scoopie.speed"), [] as Array[Dictionary], "and the tooltip lists none")
	assert_eq(RobotDesign.theme_for("scoopie"), "aurora", "the choice stays saved")
	GameState.flags["tier_scoopie"] = 1
	assert_almost_eq(Economy.robot_stat("scoopie", "speed"), plain * 1.02, 0.00001, "it starts at Mk II")
