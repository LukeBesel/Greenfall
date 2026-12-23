extends GutTest
## The double tap on W at 15 pictures a second (SphereInput._update_sprint). A whole tap, or the gap
## between the two presses, arrives between two pictures: the key was only looked at, and the boost
## did not start. Real key events, one bundle a picture, and a few ticks after each.

const DT: float = 1.0 / 120.0
const TICKS: int = 6  # to a picture

var _in: SphereInput


func before_each() -> void:
	_in = SphereInput.new()
	_in.enabled = true
	for i: int in 3:  # the ticks right after the keys came back take no press
		await get_tree().physics_frame


func after_each() -> void:
	_send([false])
	await get_tree().physics_frame


## The key goes down (true) and up (false) in this order, all between two ticks.
func _send(way: Array[bool]) -> void:
	for down: bool in way:
		for ev: InputEvent in InputMap.action_get_events("move_forward"):
			if ev is InputEventKey:
				var e: InputEventKey = ev.duplicate()
				e.pressed = down
				Input.parse_input_event(e)
				break
	Input.flush_buffered_events()


func _picture(way: Array[bool]) -> void:
	_send(way)
	for i: int in TICKS:
		await get_tree().physics_frame
		_in._update_sprint(DT)


func test_a_tap_inside_one_picture_is_the_first_of_two() -> void:
	await _picture([true, false])
	assert_false(_in.boost_held(), "one tap is no boost")
	await _picture([])
	await _picture([true])
	assert_true(_in.boost_held(), "tap, press again")
	await _picture([])
	assert_true(_in.boost_held(), "for as long as the key is held")
	await _picture([false])
	assert_false(_in.boost_held())


func test_a_gap_inside_one_picture_is_seen() -> void:
	await _picture([true])
	await _picture([])
	await _picture([false, true])
	assert_true(_in.boost_held(), "let go and pressed again between two pictures")


func test_both_taps_inside_one_picture_do_not_hang() -> void:
	await _picture([true, false, true, false])
	assert_false(_in.boost_held(), "nothing is held")


func test_one_quick_press_is_a_walk() -> void:
	await _picture([true])
	assert_false(_in.boost_held(), "one press, counted once")
	for i: int in 8:
		await _picture([])
	assert_false(_in.boost_held())
	await _picture([false, true])
	assert_false(_in.boost_held(), "after a long walk: no tap, no boost")
