extends GutTest
## A held stick in the menus. Pushed since before the screen came up (Lumi was walking), it moved the
## focus off the first button by itself: Menu while walking towards the camera ended on Quit. And a
## second controller lying on the table ended every held push of the first.

var _box: VBoxContainer
var _bs: Array[Button] = []


func before_each() -> void:
	UITheme.get_theme()
	await get_tree().process_frame
	await get_tree().process_frame
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child_autofree(layer)
	_box = VBoxContainer.new()
	_box.theme = UITheme.get_theme()
	_box.position = Vector2(200, 60)
	_box.custom_minimum_size = Vector2(260, 0)
	layer.add_child(_box)
	_bs = []
	for i: int in 14:
		var b := Button.new()
		b.text = "Row %d" % i
		b.custom_minimum_size = Vector2(0, 40)
		_box.add_child(b)
		_bs.append(b)
	_box.visible = false
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()
	await get_tree().process_frame


func after_each() -> void:
	for device: int in [0, 1]:
		_stick(0.0, device)
	_dpad(false)
	Input.flush_buffered_events()
	Settings.last_input_pad = false


func _stick(y: float, device: int = 0) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = JOY_AXIS_LEFT_Y
	e.axis_value = y
	Input.parse_input_event(e)


func _dpad(down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_DPAD_DOWN
	e.pressed = down
	Input.parse_input_event(e)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _at() -> int:
	return _bs.find(get_viewport().gui_get_focus_owner())


func _open() -> void:
	_box.visible = true
	_bs[0].grab_focus()


func test_a_stick_held_from_walking_leaves_the_first_button() -> void:
	_stick(1.0)
	await _wait(0.45)
	_open()
	await _wait(0.5)
	assert_eq(_at(), 0, "the screen opened on its first button and stays there")
	_stick(0.0)
	await _wait(0.05)
	_stick(1.0)
	await _wait(0.1)
	assert_eq(_at(), 1, "a push made on the screen steps")
	await _wait(0.6)
	assert_gt(_at(), 2, "and repeats while it is held")


func test_a_dpad_held_from_play_leaves_the_first_button() -> void:
	_dpad(true)
	await _wait(0.45)
	_open()
	await _wait(0.4)
	assert_eq(_at(), 0)
	_dpad(false)
	await _wait(0.05)
	_dpad(true)
	await _wait(0.7)
	assert_gt(_at(), 2, "a press made on the screen repeats")


func test_a_dpad_tap_does_not_wake_the_stick_held_from_walking() -> void:
	_stick(1.0)
	await _wait(0.45)
	_open()
	await _wait(0.1)
	_dpad(true)
	await _wait(0.05)
	_dpad(false)
	await _wait(0.6)
	assert_eq(_at(), 1, "one tap, one step")
	_stick(0.0)
	await _wait(0.05)
	_dpad(true)
	await _wait(0.7)
	assert_gt(_at(), 3, "with the stick let go the d-pad repeats")


func test_a_held_push_goes_on_when_the_focus_is_gone_for_a_moment() -> void:
	_open()
	_stick(1.0)
	await _wait(0.5)
	var from: int = _at()
	assert_gt(from, 1, "held: it repeats")
	_bs[from].release_focus()  # a list built anew under the focus
	await get_tree().process_frame
	_bs[from].grab_focus()
	await _wait(0.35)
	assert_gt(_at(), from, "and goes on")


func test_a_second_controller_at_rest_does_not_end_the_push() -> void:
	_open()
	await get_tree().process_frame
	_stick(1.0, 0)
	for i: int in 45:
		_stick(0.02 if i % 2 == 0 else -0.01, 1)
		await _wait(0.02)
	assert_gt(_at(), 3, "held on the first controller: it repeats (row %d)" % _at())
	_stick(0.0, 0)
	await _wait(0.05)
	var stop: int = _at()
	await _wait(0.25)
	assert_eq(_at(), stop, "let go: it stops")
	_stick(-1.0, 1)
	await _wait(0.1)
	assert_eq(_at(), stop - 1, "the second controller works as well when it is used")
	await _wait(0.45)
	assert_lt(_at(), stop - 1, "held on the second: it repeats")
