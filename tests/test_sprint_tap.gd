extends GutTest
## The double tap that starts the boost (planet/sphere/sphere_input.gd _update_sprint): forward
## tapped, pressed again at once and held = boost while it is held. Slow steps never start it.

const DT: float = 1.0 / 60.0

var _in: SphereInput
var _down: bool = false


func before_each() -> void:
	_in = SphereInput.new()
	_down = false
	_in.sprint_key = func() -> bool: return _down


func _key(down: bool, seconds: float) -> void:
	_down = down
	var t: float = 0.0
	while t < seconds:
		_in._update_sprint(DT)
		t += DT


func test_a_double_tap_held_boosts_until_the_key_is_let_go() -> void:
	_key(true, 0.08)
	_key(false, 0.08)
	_key(true, 0.05)
	assert_true(_in.boost_held(), "tap, press again: boosting")
	_key(true, 3.0)
	assert_true(_in.boost_held(), "for as long as the key is held")
	_key(false, 0.05)
	assert_false(_in.boost_held(), "letting go ends it")
	_key(true, 0.5)
	assert_false(_in.boost_held(), "a plain press after a boost does not start another")


func test_holding_forward_is_a_walk() -> void:
	_key(true, 2.0)
	assert_false(_in.boost_held())


func test_slow_steps_by_the_bench_do_not_boost() -> void:
	for i: int in 5:
		_key(true, 0.12)
		_key(false, 0.3)
		assert_false(_in.boost_held(), "step %d" % i)
	_key(true, 0.5)
	assert_false(_in.boost_held())


func test_a_long_first_press_is_not_a_tap() -> void:
	_key(true, 0.4)
	_key(false, 0.05)
	_key(true, 0.3)
	assert_false(_in.boost_held(), "walk, stop, walk: no boost")


func test_a_screen_taking_the_keys_ends_it() -> void:
	_key(true, 0.08)
	_key(false, 0.08)
	_key(true, 0.2)
	assert_true(_in.boost_held())
	_in.enabled = false
	_key(true, 0.05)
	assert_false(_in.boost_held())
	_in.enabled = true
	_key(true, 0.5)
	assert_false(_in.boost_held(), "the key still down when the screen closes: a walk")
