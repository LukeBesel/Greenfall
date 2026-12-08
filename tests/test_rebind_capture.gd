extends GutTest
## The Controls tab's rebind capture with real events: scrolling the list while a key slot waits
## must not bind the mouse wheel to a walk or use key (E, W gone until Reset), while the zoom rows
## still take the wheel.

var TEST_PATH: String = "user://test_rebind_capture_%d.cfg" % OS.get_process_id()
var _saved_path: String


func before_each() -> void:
	_gut_layer(false)  # GUT's own window lies over the panel and would take the mouse
	_saved_path = Settings.settings_path
	Settings.settings_path = TEST_PATH
	Settings.reset_bindings()


func after_each() -> void:
	_gut_layer(true)
	Settings.reset_bindings()
	Settings.settings_path = _saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _gut_layer(on: bool) -> void:
	var n: Node = get_tree().root.get_node_or_null("GutRunner/GutLayer")
	if n is CanvasLayer:
		(n as CanvasLayer).visible = on


## Scrolls the slot into view (the list follows focus) and gives the layout a few frames.
func _show(b: Button) -> void:
	b.grab_focus()
	for k: int in 4:
		await get_tree().process_frame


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


func _click(at: Vector2, b: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	get_viewport().push_input(mm, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = b
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await get_tree().process_frame


## A child picks one slot, changes their mind and clicks another: the click picks the other slot
## and does not put the first action on the left mouse button (E gone, a conflict with Scoop).
func test_click_on_another_slot_does_not_bind_the_click() -> void:
	var sp: SettingsPanel = await _panel()
	for k: int in 3:
		await get_tree().process_frame
	var other: Button = sp._bind_buttons["drop"][0]
	await _show(other)
	assert_true(other.is_visible_in_tree() and other.get_global_rect().size.x > 0.0, "the Drop slot is on screen")
	sp._begin_capture("interact", false)
	await get_tree().create_timer(0.25).timeout
	await _click(other.get_global_rect().get_center())
	assert_true(_key_bound("interact", KEY_E), "Interact keeps E")
	assert_eq(sp._capture_action, "drop", "the click picked the Drop slot")
	sp._end_capture()
	assert_true(Settings.conflicts().is_empty(), "no conflict made")


func test_click_on_its_own_slot_binds_the_click() -> void:
	Settings.set_binding("scoop", _key(KEY_J))
	var sp: SettingsPanel = await _panel()
	for k: int in 3:
		await get_tree().process_frame
	var own: Button = sp._bind_buttons["scoop"][0]
	await _show(own)
	sp._begin_capture("scoop", false)
	await get_tree().create_timer(0.25).timeout
	await _click(own.get_global_rect().get_center())
	assert_true(Settings.same_event(Settings.binding("scoop", false), _mb(MOUSE_BUTTON_LEFT)), "Scoop is back on the left mouse button")


func _key(code: Key) -> InputEventKey:
	var k := InputEventKey.new()
	k.physical_keycode = code
	return k
