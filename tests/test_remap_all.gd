extends GutTest
## Every control can be moved, on the keyboard and on a controller, and nobody can lock themselves
## out: a trigger counts once however slowly it is pulled, pause is never lost, and what is changed,
## emptied or reset is still so after a restart.

var TEST_PATH: String = "user://test_remap_all_%d.cfg" % OS.get_process_id()
var _saved_path: String


func before_each() -> void:
	_saved_path = Settings.settings_path
	Settings.settings_path = TEST_PATH
	Settings.reset_bindings()
	_let_go()


func after_each() -> void:
	_let_go()
	Settings.reset_bindings()
	Settings.settings_path = _saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _let_go() -> void:
	for device: int in 2:
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			Settings._feel_axis(_push(axis, 0.0, device))


func _push(axis: JoyAxis, value: float, device: int = 0) -> InputEventJoypadMotion:
	var m := InputEventJoypadMotion.new()
	m.device = device
	m.axis = axis
	m.axis_value = value
	return m


func _button(index: JoyButton, down: bool = true) -> InputEventJoypadButton:
	var b := InputEventJoypadButton.new()
	b.button_index = index
	b.pressed = down
	return b


func _has(action: String, ev: InputEvent) -> bool:
	return Settings._bound(action, ev)


## How many of these positions of an axis count as a press of `action`.
func _presses(action: String, axis: JoyAxis, travel: Array[float], device: int = 0) -> int:
	var n: int = 0
	for value: float in travel:
		if Settings.just_pressed(_push(axis, value, device), action):
			n += 1
	return n


func _panel() -> SettingsPanel:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	await get_tree().process_frame
	sp.open_panel()
	sp.select_tab(3)
	await get_tree().process_frame
	return sp


func _capture(sp: SettingsPanel, action: String, pad: bool) -> void:
	sp._begin_capture(action, pad)
	await get_tree().create_timer(0.25).timeout


# --- One pull is one press ------------------------------------------------------------------------

func test_a_slow_pull_of_a_trigger_counts_once() -> void:
	var pull: Array[float] = [0.1, 0.3, 0.55, 0.7, 0.9, 1.0]
	assert_eq(_presses("glim_scan", JOY_AXIS_TRIGGER_LEFT, pull), 1)
	assert_eq(_presses("glim_scan", JOY_AXIS_TRIGGER_LEFT, [0.95, 1.0, 0.97]), 0, "still held")
	assert_eq(_presses("glim_scan", JOY_AXIS_TRIGGER_LEFT, [0.5, 0.0]), 0, "letting go is no press")
	assert_eq(_presses("glim_scan", JOY_AXIS_TRIGGER_LEFT, pull), 1, "the next pull counts")


func test_everybody_who_asks_about_the_same_event_gets_the_same_answer() -> void:
	Settings._feel_axis(_push(JOY_AXIS_TRIGGER_LEFT, 0.1))
	var ev := _push(JOY_AXIS_TRIGGER_LEFT, 0.9)
	assert_true(Settings.just_pressed(ev, "glim_scan"))
	assert_true(Settings.just_pressed(ev, "juno_tab_prev"))
	assert_true(Settings.just_pressed(ev, "glim_scan"))


func test_the_second_controller_has_its_own_triggers() -> void:
	assert_eq(_presses("glim_scan", JOY_AXIS_TRIGGER_LEFT, [0.4, 1.0], 0), 1)
	assert_eq(_presses("glim_scan", JOY_AXIS_TRIGGER_LEFT, [0.4, 1.0], 1), 1, "the first one held does not count for it")
	assert_eq(_presses("glim_scan", JOY_AXIS_TRIGGER_LEFT, [0.9], 0), 0)


func test_an_action_moved_to_a_trigger_counts_once_too() -> void:
	Settings.bind("open_globe", Settings._axis(JOY_AXIS_TRIGGER_LEFT, 1.0))
	assert_eq(_presses("open_globe", JOY_AXIS_TRIGGER_LEFT, [0.2, 0.6, 0.8, 1.0]), 1)
	assert_false(_has("glim_scan", Settings._axis(JOY_AXIS_TRIGGER_LEFT, 1.0)), "the old scan button gave way")


# --- Swaps and pause ------------------------------------------------------------------------------

func test_the_shipped_controls_clash_nowhere() -> void:
	assert_eq(Settings.conflicts(), {})
	for view: String in Settings.ALSO_IN:
		for held: String in Settings.ALSO_IN[view]:
			for ev: InputEvent in InputMap.action_get_events(held):
				for order: String in (Settings.COMMAND if view == "command" else Settings.PHOTO):
					assert_false(_has(order, ev), "%s: %s and %s" % [view, held, order])


func test_a_key_taken_from_pause_is_swapped() -> void:
	var tab := Settings._key(KEY_TAB)
	var done: Dictionary = Settings.bind("open_globe", Settings._key(KEY_ESCAPE))
	assert_true(bool(done["ok"]))
	assert_eq(done["others"], ["pause"])
	assert_true(Settings.same_event(done["got"], tab))
	assert_true(_has("open_globe", Settings._key(KEY_ESCAPE)))
	assert_true(_has("pause", tab), "pause has the map's old key")
	assert_false(_has("cmd_next_role", tab), "and the Command view does not use it for something else")
	assert_eq(Settings.conflicts(), {})


func test_start_pauses_beside_the_players_own_button() -> void:
	var start := Settings._joy(JOY_BUTTON_START)
	Settings.bind("pause", Settings._joy(JOY_BUTTON_X))
	assert_true(Settings.same_event(Settings.binding("pause", true), Settings._joy(JOY_BUTTON_X)))
	assert_true(_has("pause", start), "Start still pauses")
	assert_false(_has("cube", start), "what had X did not get Start for it")
	assert_not_null(Settings.binding("cube", true), "and it has a button")
	assert_eq(Settings.conflicts(), {})
	Settings.bind("open_globe", start)
	assert_true(_has("open_globe", start))
	assert_false(_has("pause", start), "Start is the map's now, by choice")
	assert_true(_has("pause", Settings._joy(JOY_BUTTON_X)))


func test_pause_on_start_alone_gets_the_other_button() -> void:
	Settings.bind("open_globe", Settings._joy(JOY_BUTTON_START))
	assert_true(_has("pause", Settings._joy(JOY_BUTTON_Y)))
	assert_eq(Settings.conflicts(), {})


func test_use_and_jump_go_on_sharing() -> void:
	var done: Dictionary = Settings.bind("jump", Settings._joy(JOY_BUTTON_X))
	assert_true(_has("interact", Settings._joy(JOY_BUTTON_A)), "Interact keeps A")
	assert_eq(done["others"], ["cube"])
	Settings.bind("jump", Settings._joy(JOY_BUTTON_A))
	assert_true(_has("interact", Settings._joy(JOY_BUTTON_A)))


func test_a_menu_button_does_not_clash_with_play() -> void:
	var done: Dictionary = Settings.bind("buy_max", Settings._joy(JOY_BUTTON_Y))
	assert_eq(done["others"], [])
	assert_true(_has("open_globe", Settings._joy(JOY_BUTTON_Y)))


func test_an_order_cannot_take_the_back_button() -> void:
	var done: Dictionary = Settings.bind("cmd_paint", Settings._joy(JOY_BUTTON_B))
	assert_false(bool(done["ok"]))
	assert_eq(done["why"], "ui_cancel")
	assert_true(_has("cmd_paint", Settings._joy(JOY_BUTTON_A)))


func test_a_button_given_to_play_still_gives_its_order() -> void:
	var click := Settings._joy(JOY_BUTTON_RIGHT_STICK)
	Settings.bind("open_globe", click)
	assert_false(_has("lens_view", click))
	assert_true(Settings.is_order(_button(JOY_BUTTON_RIGHT_STICK)))
	assert_true(Settings.same_event(SphereCommand.dispatch_binding(true), click))


# --- Empty, reset, saved --------------------------------------------------------------------------

func test_clear_and_reset() -> void:
	for action: String in Settings.NEVER_EMPTY:
		assert_false(Settings.clear_binding(action, true), action)
		assert_false(Settings.clear_binding(action, false), action)
	assert_true(Settings.clear_binding("lens_view", false))
	assert_null(Settings.binding("lens_view", false))
	assert_not_null(Settings.binding("lens_view", true), "its button stays")
	Settings.bind("open_globe", Settings._key(KEY_K))
	assert_null(Settings.binding("lens_view", false), "another change does not bring it back")
	Settings.reset_bindings()
	assert_true(_has("lens_view", Settings._key(KEY_V)))
	assert_true(_has("open_globe", Settings._key(KEY_TAB)))


func test_what_was_changed_is_there_after_a_restart() -> void:
	Settings.bind("pause", Settings._joy(JOY_BUTTON_X))
	Settings.bind("cmd_send", Settings._key(KEY_K))
	Settings.bind("photo_closer", Settings._joy(JOY_BUTTON_LEFT_STICK))
	Settings.clear_binding("open_goals", false)
	Settings.clear_binding("buy_max", true)
	var cube := Settings.binding("cube", true)
	Settings.save_settings()
	Settings.reset_bindings()
	assert_not_null(Settings.binding("open_goals", false))
	Settings.load_settings()
	assert_true(_has("pause", Settings._joy(JOY_BUTTON_X)))
	assert_true(_has("pause", Settings._joy(JOY_BUTTON_START)))
	assert_true(_has("cmd_send", Settings._key(KEY_K)))
	assert_true(_has("photo_closer", Settings._joy(JOY_BUTTON_LEFT_STICK)))
	assert_true(_has("cube", cube))
	assert_null(Settings.binding("open_goals", false))
	assert_null(Settings.binding("buy_max", true))
	assert_not_null(Settings.binding("buy_max", false))


# --- The Controls page ----------------------------------------------------------------------------

func test_escape_can_go_back_on_pause() -> void:
	Settings.bind("pause", Settings._key(KEY_K))
	assert_false(_has("pause", Settings._key(KEY_ESCAPE)))
	var sp: SettingsPanel = await _panel()
	await _capture(sp, "pause", false)
	var esc := Settings._key(KEY_ESCAPE)
	esc.pressed = true
	get_viewport().push_input(esc, true)
	assert_true(_has("pause", Settings._key(KEY_ESCAPE)))
	await _capture(sp, "open_globe", false)
	get_viewport().push_input(esc.duplicate() as InputEvent, true)
	assert_eq(sp._capture_action, "", "on any other row it cancels")
	assert_true(_has("open_globe", Settings._key(KEY_TAB)))


func test_a_stick_that_was_held_binds_only_when_pushed_again() -> void:
	var sp: SettingsPanel = await _panel()
	Settings._feel_axis(_push(JOY_AXIS_TRIGGER_LEFT, 1.0))
	await _capture(sp, "open_globe", true)
	get_viewport().push_input(_push(JOY_AXIS_TRIGGER_LEFT, 0.95), true)
	assert_eq(sp._capture_action, "open_globe", "still waiting")
	get_viewport().push_input(_push(JOY_AXIS_TRIGGER_LEFT, 0.0), true)
	get_viewport().push_input(_push(JOY_AXIS_TRIGGER_LEFT, 0.9), true)
	assert_eq(sp._capture_action, "")
	assert_true(_has("open_globe", Settings._axis(JOY_AXIS_TRIGGER_LEFT, 1.0)))


func test_a_tap_of_b_binds_and_a_long_press_cancels() -> void:
	var b := Settings._joy(JOY_BUTTON_B)
	var sp: SettingsPanel = await _panel()
	await _capture(sp, "open_globe", true)
	get_viewport().push_input(_button(JOY_BUTTON_B), true)
	sp._process(SettingsPanel.HOLD_TO_CANCEL + 0.1)
	assert_eq(sp._capture_action, "")
	assert_false(_has("open_globe", b), "held: nothing changed")
	get_viewport().push_input(_button(JOY_BUTTON_B, false), true)
	await _capture(sp, "open_globe", true)
	get_viewport().push_input(_button(JOY_BUTTON_B), true)
	get_viewport().push_input(_button(JOY_BUTTON_B, false), true)
	assert_true(_has("open_globe", b), "tapped: bound")
	assert_true(sp.is_open)


func test_the_page_says_what_was_swapped() -> void:
	var sp: SettingsPanel = await _panel()
	sp.apply_binding("open_globe", Settings._key(KEY_ESCAPE))
	assert_true(sp._footer_note.is_visible_in_tree(), "the line at the bottom, in view from every row")
	assert_string_contains(sp._footer_note.text, Settings.display_name("pause"))


func test_more_controls_has_a_row_for_every_other_action() -> void:
	var sp: SettingsPanel = await _panel()
	assert_false(sp._bind_buttons.has("cmd_paint"), "folded")
	sp._unfold(true)
	for action: String in Settings._defaults:
		if not action in ["ui_left", "ui_right", "ui_up", "ui_down"]:
			assert_true(sp._bind_buttons.has(action), "%s can be changed" % action)
	sp.clear_binding("photo_hide")
	assert_null(Settings.binding("photo_hide", false))
	sp._unfold(false)
	assert_false(sp._bind_buttons.has("cmd_paint"))
