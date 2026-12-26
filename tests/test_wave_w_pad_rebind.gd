extends GutTest
## The Controls tab with nothing but a controller. Its rows start on the keyboard's column: A there
## waited for a key, and no button of the controller did anything for eight seconds.

var TEST_PATH: String = "user://test_wave_w_pad_rebind_%d.cfg" % OS.get_process_id()
var _sp: SettingsPanel
var _saved_path: String


func before_each() -> void:
	_saved_path = Settings.settings_path
	Settings.settings_path = TEST_PATH
	Settings.reset_bindings()
	_sp = SettingsPanel.new()
	add_child_autofree(_sp)
	await get_tree().process_frame
	_sp.open_panel()
	_sp.select_tab(SettingsPanel.TABS.find("Controls"))
	for i: int in 4:
		await get_tree().process_frame


func after_each() -> void:
	_sp._end_capture()
	Settings.reset_bindings()
	Settings.settings_path = _saved_path
	Settings.last_input_pad = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _pad(btn: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = btn
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func test_a_controller_button_calls_off_a_waiting_key_slot() -> void:
	var was := Settings.binding("interact", false)
	var count: int = InputMap.action_get_events("interact").size()
	var slot: Button = _sp._bind_buttons["interact"][0]
	slot.grab_focus()
	await _pad(JOY_BUTTON_A)
	assert_eq(_sp._capture_action, "interact", "A on the keyboard's slot: it waits for a key")
	_sp._capture_t = 1.0  # the player took a moment
	await _pad(JOY_BUTTON_B)
	assert_eq(_sp._capture_action, "", "B calls it off")
	assert_true(_sp.is_open, "and only that: Settings stays")
	assert_eq(get_viewport().gui_get_focus_owner(), slot, "on the same slot")
	assert_eq(InputMap.action_get_events("interact").size(), count, "nothing was bound")
	assert_true(Settings.same_event(Settings.binding("interact", false), was), "E stays")
	await _pad(JOY_BUTTON_B)
	assert_false(_sp.is_open, "the next B leaves Settings")


func test_the_controllers_own_slot_still_takes_b() -> void:
	(_sp._bind_buttons["open_goals"][1] as Button).grab_focus()
	await _pad(JOY_BUTTON_A)
	assert_eq(_sp._capture_action, "open_goals")
	_sp._capture_t = 1.0
	await _pad(JOY_BUTTON_B)
	assert_true(Settings.same_event(Settings.binding("open_goals", true), Settings._joy(JOY_BUTTON_B)), "B is bound there")
	assert_true(_sp.is_open)
