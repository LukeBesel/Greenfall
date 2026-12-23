extends GutTest
## "Reduced motion: No screen flashes, shaking or flicker". A photo blinked the whole screen white
## all the same.

var _calm: bool


func before_each() -> void:
	_calm = Settings.reduced_motion


func after_each() -> void:
	Settings.reduced_motion = _calm


## capture() needs a real picture, so this asks for its blink alone.
func test_a_photo_does_not_blink_the_screen() -> void:
	var pm := PhotoMode.new()
	add_child_autofree(pm)
	pm._flash = ColorRect.new()
	pm._flash.color = Color(1, 1, 1, 0)
	pm.add_child(pm._flash)
	Settings.reduced_motion = true
	pm.call("_blink")
	assert_eq(pm._flash.color.a, 0.0, "calm")
	Settings.reduced_motion = false
	pm.call("_blink")
	assert_gt(pm._flash.color.a, 0.2, "the shutter's blink")
