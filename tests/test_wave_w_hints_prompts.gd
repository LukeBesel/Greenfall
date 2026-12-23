extends GutTest
## The line on the screen and what the use key does have to agree: beside a sleeping landmark, at a
## workbench in its reach, at the trash bin, and on a controller, where one button is use and hop.

const LINE := "~ Water tower: asleep."

var _radius: float
var _orbit: Dictionary
var _flags: Dictionary
var _active: String


func before_each() -> void:
	_radius = JunkCube.planet_radius
	_orbit = GameState.orbit
	_flags = GameState.flags
	_active = HubPlan.active_planet
	JunkCube.planet_radius = 0.0
	GameState.orbit = {"schema": 1}
	GameState.flags = {}
	HubPlan.active_planet = "verdance"


func after_each() -> void:
	JunkCube.planet_radius = _radius
	GameState.orbit = _orbit
	GameState.flags = _flags
	HubPlan.active_planet = _active


class Purpose extends HubPurpose:
	var work_done := false
	var limited := false

	func current_step(_i: int) -> Dictionary:
		return {"do": "wake", "done": false} if work_done else {"do": "clean", "done": false, "have": 1, "need": 5}

	func needs_supply_upgrade(_i: int) -> bool:
		return limited


func test_a_sleeping_landmark_says_on_the_screen_what_it_waits_for() -> void:
	var hud: HUD = autofree(HUD.new())
	var hp: Purpose = autofree(Purpose.new())
	hp.site = 2
	var said := hud._prompt_text(hp.landmark_prompt())
	assert_string_contains(said, HubPlan.landmark_name("verdance", 2))
	assert_string_contains(said, hp.step_text(2, hp.current_step(2)))
	assert_false(said.begins_with("~"), "the mark for 'no key' is not shown")
	hp.work_done = true
	hp.limited = true
	assert_eq(hud._prompt_text(hp.landmark_prompt()), hp.limit_text(), "why this rocket can wake no more bases")
	hp.limited = false
	assert_true(hp.landmark_prompt().begins_with("E "), "ready: the key is offered")
