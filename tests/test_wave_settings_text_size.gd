extends GutTest
## Settings promises "Larger text everywhere: menus, HUD, cards and subtitles." The HUD's prompt
## ("E   open locker") draws its own words, so the Text size has to reach it by itself.

var _text: float
var _ui: float


func before_each() -> void:
	_text = Settings.text_scale
	_ui = Settings.ui_scale
	Settings.ui_scale = 1.0
	_size(1.0)


func after_each() -> void:
	Settings.ui_scale = _ui
	_size(_text)


## As the Settings screen does it, without a file.
func _size(factor: float) -> void:
	Settings.text_scale = factor
	Settings.changed.emit()


func test_the_prompt_grows_with_the_text_size() -> void:
	var w := WorldPrompt.make(16)
	add_child_autofree(w)
	await wait_physics_frames(1)
	w.set_process(false)
	w.max_w = 600.0
	w.text = "E   open locker"
	for i: int in 20:
		w._process(0.02)
	var wide: float = w.content_width()
	var high: float = w.custom_minimum_size.y
	var badge: float = float(w._lay["lines"][0][0][3])
	_size(1.3)
	assert_gt(w.content_width(), wide * 1.15, "the words on screen grow at once")
	assert_gt(w.custom_minimum_size.y, high * 1.15, "and the line has room for them")
	assert_gt(float(w._lay["lines"][0][0][3]), badge, "the key too")
	_size(1.0)
	assert_almost_eq(w.content_width(), wide, 0.5, "and back")


func test_a_long_prompt_still_wraps_inside_its_width_at_the_largest_text() -> void:
	_size(1.3)
	var w := WorldPrompt.make(16)
	add_child_autofree(w)
	await wait_physics_frames(1)
	w.set_process(false)
	w.max_w = 420.0
	var m: Dictionary = w.measure("E   Wake the Tower Crane by the old harbour wall  (40 cubes · 12 parts)")
	assert_lte(float(m["w"]), 420.0)
	assert_gt(int(m["lines"]), 1)
