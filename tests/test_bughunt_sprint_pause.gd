extends GutTest
## Bug hunt, 23 Dec: the double tap that starts the boost, across the pause menu. The pause stops
## Lumi's ticks, so the double tap's clock stood still and its memory was kept: one tap of W before
## Esc and one press of W after it (any time later) boosted, and a boost begun before Esc went on
## after it on a fresh press. A screen, a film or a lost window drops what the double tap remembers
## (SphereInput._drop_latched, as for the scoop and E).

const DT: float = 1.0 / 60.0

var _in: SphereInput
var _down: bool = false


func before_each() -> void:
	_in = SphereInput.new()
	_down = false
	_in.sprint_key = func() -> bool: return _down
	_in._sync()


func _key(down: bool, seconds: float) -> void:
	_down = down
	var t: float = 0.0
	while t < seconds:
		_in._sync()
		_in._update_sprint(DT)
		t += DT


## The pause menu: the keys go away, no tick runs while it is up (InputGuard calls _sync each frame).
func _pause() -> void:
	_in.enabled = false
	_in._sync()
	_in.enabled = true


func test_one_tap_before_the_pause_and_one_after_is_a_walk() -> void:
	_key(true, 0.08)
	_key(false, 0.05)
	_pause()
	_key(true, 0.3)
	assert_false(_in.boost_held(), "W, Esc ... Esc, W: two presses minutes apart are no double tap")


func test_a_boost_does_not_outlive_the_pause() -> void:
	_key(true, 0.08)
	_key(false, 0.08)
	_key(true, 0.3)
	assert_true(_in.boost_held(), "(set-up) boosting")
	_pause()
	_key(true, 0.3)
	assert_false(_in.boost_held(), "the key down when the menu closes: a walk, as after any screen")


func test_a_double_tap_after_the_pause_still_boosts() -> void:
	_pause()
	_key(true, 0.08)
	_key(false, 0.08)
	_key(true, 0.1)
	assert_true(_in.boost_held())
