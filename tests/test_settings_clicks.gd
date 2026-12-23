extends GutTest
## A mouse click in Settings does what it says, also as the first click after a controller slot of
## the Controls tab was left waiting for a button (that click was swallowed: nothing happened).

var _sp: SettingsPanel


func before_each() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1000  # above the test runner's own window, which would take the clicks
	add_child_autofree(layer)
	_sp = SettingsPanel.new()
	layer.add_child(_sp)
	await wait_frames(2)
	_sp.open_panel()
	_sp._set_more(true)
	_sp.select_tab(SettingsPanel.TABS.find("Controls"))
	await wait_frames(20)


func after_each() -> void:
	_sp._end_capture()


func _click(c: Control) -> void:
	var at: Vector2 = c.get_global_rect().get_center()
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	get_viewport().push_input(m, true)
	await wait_frames(2)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.position = at
		e.global_position = at
		e.pressed = down
		get_viewport().push_input(e, true)
	await wait_frames(2)


func _wait_for_slot(action: String, pad: bool) -> void:
	await _click(_sp._bind_buttons[action][1 if pad else 0])
	assert_eq(_sp._capture_action, action, "the slot waits")
	assert_eq(_sp._capture_pad, pad)
	_sp._capture_t = 1.0  # the player took a moment


func test_the_click_after_a_waiting_slot_is_not_lost(pad: bool = use_parameters([true, false])) -> void:
	var actions: Array = _sp._bind_buttons.keys()
	var before: Dictionary = {}
	for a: String in actions:
		before[a] = InputMap.action_get_events(a).duplicate()
	# to the keyboard slot of another row: that one waits now
	await _wait_for_slot(actions[0], pad)
	await _click(_sp._bind_buttons[actions[1]][0])
	assert_eq(_sp._capture_action, actions[1], "one click moved on to the other slot")
	assert_false(_sp._capture_pad)
	_sp._end_capture()
	# to a tab
	await _wait_for_slot(actions[0], pad)
	await _click(_sp._tab_buttons[SettingsPanel.TABS.find("Audio")])
	assert_eq(_sp._capture_action, "", "the wait is over")
	assert_eq(_sp._tab, SettingsPanel.TABS.find("Audio"), "and the same click opened the tab")
	_sp.select_tab(SettingsPanel.TABS.find("Controls"))
	await wait_frames(4)
	# to Back
	await _wait_for_slot(actions[0], pad)
	await _click(_sp._back)
	assert_false(_sp.is_open, "and the same click on Back closed Settings")
	for a: String in actions:
		assert_eq(InputMap.action_get_events(a).size(), (before[a] as Array).size(), "%s: nothing was bound on the way" % a)


func test_a_click_on_the_waiting_controller_slot_only_cancels() -> void:
	var action: String = _sp._bind_buttons.keys()[0]
	await _wait_for_slot(action, true)
	await _click(_sp._bind_buttons[action][1])
	assert_eq(_sp._capture_action, "", "cancelled, and not started again by the same click")
