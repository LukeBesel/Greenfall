extends GutTest
## The Controls tab's rebind capture with real events: scrolling the list while a key slot waits
## must not bind the mouse wheel to a walk or use key (E, W gone until Reset), while the zoom rows
## still take the wheel.

var TEST_PATH: String = "user://test_rebind_capture_%d.cfg" % OS.get_process_id()
var _saved_path: String


func before_each() -> void:
	_saved_path = Settings.settings_path
	Settings.settings_path = TEST_PATH
	Settings.reset_bindings()


func after_each() -> void:
	Settings.reset_bindings()
	Settings.settings_path = _saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _panel() -> SettingsPanel:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	await get_tree().process_frame
	sp.open_panel()
	sp.select_tab(3)
	await get_tree().process_frame
	return sp


func _wheel(b: MouseButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = b
		e.pressed = down
		e.factor = 1.0
		e.position = Vector2(400, 300)
		get_viewport().push_input(e, true)
	await get_tree().process_frame


func _key_bound(action: String, code: Key) -> bool:
	var k := InputEventKey.new()
	k.physical_keycode = code
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool: return Settings.same_event(e, k))


func test_wheel_while_waiting_for_a_key_does_not_bind_it() -> void:
	var sp: SettingsPanel = await _panel()
	for a: Array in [["interact", KEY_E], ["move_forward", KEY_W]]:
		sp._begin_capture(a[0], false)
		await get_tree().create_timer(0.25).timeout
		await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
		await _wheel(MOUSE_BUTTON_WHEEL_UP)
		assert_true(_key_bound(a[0], a[1]), "%s keeps its key after the list is scrolled" % a[0])
		var wheel: bool = InputMap.action_get_events(a[0]).any(func(e: InputEvent) -> bool: return e is InputEventMouseButton)
		assert_false(wheel, "%s did not get the mouse wheel" % a[0])
		sp._end_capture()


func test_zoom_rows_still_take_the_wheel() -> void:
	Settings.set_binding("zoom_in", _mb(MOUSE_BUTTON_MIDDLE))
	var sp: SettingsPanel = await _panel()
	sp._begin_capture("zoom_in", false)
	await get_tree().create_timer(0.25).timeout
	await _wheel(MOUSE_BUTTON_WHEEL_UP)
	assert_true(Settings.same_event(Settings.binding("zoom_in", false), _mb(MOUSE_BUTTON_WHEEL_UP)), "zoom in is back on the wheel")


func _mb(b: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = b
	return e
