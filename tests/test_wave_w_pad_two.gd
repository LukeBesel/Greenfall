extends GutTest
## Two controllers connected: the tiny movements of the one lying on the table were taken for the
## first one's stick being let go, and a held stick no longer ran through a list.

var _bs: Array[Button] = []


func before_each() -> void:
	UITheme.get_theme()
	await get_tree().process_frame
	await get_tree().process_frame
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child_autofree(layer)
	var box := VBoxContainer.new()
	box.theme = UITheme.get_theme()
	box.position = Vector2(200, 60)
	box.custom_minimum_size = Vector2(260, 0)
	layer.add_child(box)
	_bs = []
	for i: int in 14:
		var b := Button.new()
		b.text = "Row %d" % i
		b.custom_minimum_size = Vector2(0, 40)
		box.add_child(b)
		_bs.append(b)
	await get_tree().process_frame
	_bs[0].grab_focus()
	await get_tree().process_frame


func after_each() -> void:
	for device: int in [0, 1]:
		_stick(0.0, device)
	Input.flush_buffered_events()
	Settings.last_input_pad = false


func _stick(y: float, device: int) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = JOY_AXIS_LEFT_Y
	e.axis_value = y
	Input.parse_input_event(e)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _at() -> int:
	return _bs.find(get_viewport().gui_get_focus_owner())


func test_a_second_controller_at_rest_does_not_end_the_push() -> void:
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
