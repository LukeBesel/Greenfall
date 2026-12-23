extends GutTest
## Garden Mode with "Make a bale" or Interact put on a trigger in Controls. A trigger on its way down
## sends many events and each reads as pressed: one pull turned the decoration several steps.

const WAY_DOWN: Array[float] = [0.35, 0.6, 0.85, 1.0]

var _bound: String = ""
var _lt: InputEventJoypadMotion
var _garden: CountingPlacer


class CountingPlacer extends GardenPlacer:
	var places: int = 0

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _refresh() -> void:
		pass

	func try_place() -> bool:
		places += 1
		return true


func before_each() -> void:
	_lt = Settings._axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_garden = CountingPlacer.new()
	add_child_autofree(_garden)
	_garden.is_open = true


func after_each() -> void:
	_garden.is_open = false
	_axis(0.0)
	if _bound != "":
		InputMap.action_erase_event(_bound, _lt)
	_bound = ""
	Settings.last_input_pad = false


func _bind(action: String) -> void:
	_bound = action
	InputMap.action_add_event(action, _lt)


func _axis(v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_TRIGGER_LEFT
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## A whole pull and the way back (outside the physics step, where "just pressed" counts a step later).
func _pull() -> void:
	await get_tree().process_frame
	for v: float in WAY_DOWN:
		_axis(v)
	await get_tree().process_frame
	for v: float in [0.7, 0.4, 0.1, 0.0]:
		_axis(v)
	await get_tree().process_frame


func test_one_quarter_turn_a_pull() -> void:
	_bind("cube")
	await _pull()
	assert_eq(_garden.rot, 1)
	await _pull()
	assert_eq(_garden.rot, 2)


func test_one_try_to_place_a_pull() -> void:
	_bind("interact")
	await _pull()
	assert_eq(_garden.places, 1, "the second one buzzed: the spot was taken")
	await _pull()
	assert_eq(_garden.places, 2)
