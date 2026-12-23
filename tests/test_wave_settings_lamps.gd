extends GutTest
## "Reduced motion: No screen flashes, shaking or flicker". Lamps that get their power back
## stuttered on and off all the same.

var _calm: bool


func before_each() -> void:
	_calm = Settings.reduced_motion


func after_each() -> void:
	Settings.reduced_motion = _calm


func _lamp() -> OmniLight3D:
	var l := OmniLight3D.new()
	l.set_meta("yard_light", true)
	add_child_autofree(l)
	return l


## Counts how often the lamp comes on, in [0].
func _count(l: Light3D) -> Array[int]:
	var n: Array[int] = [0]
	l.visibility_changed.connect(func() -> void:
		if l.visible:
			n[0] += 1)
	return n


func test_lamps_come_on_once() -> void:
	Settings.reduced_motion = true
	var street := _lamp()
	var yard := _lamp()
	var a := _count(street)
	var b := _count(yard)
	PowerFx.flicker_on(self, [], [street])
	YardArt.flicker_on(self, yard, 0.0, true)
	await wait_seconds(1.5)
	assert_true(street.visible, "the street lamp is lit")
	assert_true(yard.visible, "the yard lamp is lit")
	assert_eq(a[0], 1, "the street lamp came on once")
	assert_eq(b[0], 1, "the yard lamp came on once")


func test_lamps_still_stutter_without_it() -> void:
	Settings.reduced_motion = false
	var street := _lamp()
	var yard := _lamp()
	var a := _count(street)
	var b := _count(yard)
	PowerFx.flicker_on(self, [], [street])
	YardArt.flicker_on(self, yard, 0.0, true)
	await wait_seconds(1.5)
	assert_true(street.visible and yard.visible, "both are lit")
	assert_gt(a[0], 1)
	assert_gt(b[0], 1)
