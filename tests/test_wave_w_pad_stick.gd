extends GutTest
## One push of the left stick is one step. On its way in a stick sends many events and each reads as
## pressed: the quality preset, the language or a workbench category ran several places at a push.
## (And the map's planets, and photo mode's choices: InputDevice.press.)

const WAY_IN: Array[float] = [0.2, 0.55, 0.7, 0.85, 0.97, 1.0, 0.98]

var _no_write: bool


func before_each() -> void:
	_no_write = Settings.no_write
	Settings.no_write = true


func after_each() -> void:
	_axis(0.0)
	Input.flush_buffered_events()
	Settings.last_input_pad = false
	Settings.no_write = _no_write


func _axis(v: float, axis: JoyAxis = JOY_AXIS_LEFT_X) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)


## A whole push, two events a frame, then back to the middle (well inside the first repeat).
func _push(way: float) -> void:
	for i: int in WAY_IN.size():
		_axis(WAY_IN[i] * way)
		if i % 2 == 1:
			await get_tree().process_frame
	await get_tree().process_frame
	for v: float in [0.6, 0.2, 0.0]:
		_axis(v * way)
	await get_tree().process_frame
	await get_tree().process_frame


class Values extends Node:
	var at: int = 0

	func get_value(_key: String) -> Variant:
		return at

	func set_value(_key: String, v: Variant) -> void:
		at = int(v)


func test_a_choice_in_settings_steps_once_a_push() -> void:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	await get_tree().process_frame
	sp.open_panel()
	var got: Array[int] = []
	sp._cycler(sp._pages[0], "Test", ["0", "1", "2", "3", "4", "5", "6", "7", "8"], 0, func(i: int) -> void: got.append(i))
	await get_tree().process_frame
	await get_tree().process_frame
	var row: Control = sp._pages[0].get_child(sp._pages[0].get_child_count() - 1)
	var b: Button = row.find_children("*", "Button", true, false)[0]
	b.grab_focus()
	await _push(1.0)
	assert_eq(got, [1] as Array[int], "right: the next one")
	await _push(1.0)
	await _push(-1.0)
	assert_eq(got, [1, 2, 1] as Array[int], "each push counts once, either way")
	assert_eq(get_viewport().gui_get_focus_owner(), b, "the focus stays on the row")


func test_a_choice_in_photo_mode_steps_once_a_push() -> void:
	var values := Values.new()
	add_child_autofree(values)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child_autofree(layer)
	var panel := PhotoPanel.new()
	panel.owner_mode = values
	layer.add_child(panel)
	panel.cycler(panel.section("Look"), "Filter", "filter", ["0", "1", "2", "3", "4", "5", "6", "7", "8"])
	await get_tree().process_frame
	(panel._rows["filter"]["ctl"] as Button).grab_focus()
	await _push(1.0)
	assert_eq(values.at, 1, "right: the next filter")
	await _push(-1.0)
	assert_eq(values.at, 0, "left: back")


func test_a_workbench_list_turns_one_category_a_push() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child_autofree(layer)
	var ld := ListDetail.new()
	var cats: Array = []
	var data: Array = []
	for c: String in ["a", "b", "c", "d", "e", "f", "g"]:
		cats.append([c, c.to_upper()])
		data.append({"id": "row_" + c, "cat": c, "name": c, "desc": "One line.", "lv": 1, "max": 3, "price": {"cubes": 10.0},
			"state": "ready", "table": [], "action": "Install", "act": func() -> bool: return true})
	ld.categories = cats
	ld.provider = func() -> Array: return data
	layer.add_child(ld)
	await get_tree().process_frame
	ld.first_button().grab_focus()
	assert_eq(ld._cat, "a")
	await _push(1.0)
	assert_eq(ld._cat, "b", "right: the next category")
	await _push(1.0)
	assert_eq(ld._cat, "c")
	await _push(-1.0)
	assert_eq(ld._cat, "b", "left: back one")


class CountingMap extends SystemMap:
	var steps: Array[int] = []

	func _cycle(step: int) -> void:
		steps.append(step)


func test_the_solar_system_goes_one_planet_a_push() -> void:
	var m := CountingMap.new()
	add_child_autofree(m)
	m.is_open = true  # the choice of a planet alone: no orrery is built
	await _push(1.0)
	await _push(-1.0)
	m.is_open = false
	assert_eq(m.steps, [1, -1] as Array[int])


func test_keys_the_dpad_and_the_menus_own_repeat_still_step() -> void:
	var m := CountingMap.new()
	add_child_autofree(m)
	m.is_open = true
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	key.physical_keycode = KEY_RIGHT
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_RIGHT
	var sent := InputEventAction.new()
	sent.action = "ui_right"
	var n: int = 0
	for ev: InputEvent in [key, pad, sent]:
		n += 1
		for down: bool in [true, false]:
			var e: InputEvent = ev.duplicate()
			e.set("pressed", down)
			Input.parse_input_event(e)
			Input.flush_buffered_events()
		assert_eq(m.steps.size(), n, ev.get_class())
	m.is_open = false
