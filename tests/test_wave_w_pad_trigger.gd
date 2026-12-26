extends GutTest
## Goals, Juno, the map or Pause put on a trigger in Controls. A trigger on its way down sends many
## events and each reads as pressed: one pull opened the screen, shut it and opened it again.
## (On the real world: tests/test_bughunt_keys.gd.)

const WAY_DOWN: Array[float] = [0.35, 0.6, 0.85, 1.0]

var _bound: String = ""
var _lt: InputEventJoypadMotion
var _no_write: bool


func before_each() -> void:
	_no_write = Settings.no_write
	Settings.no_write = true
	_lt = Settings._axis(JOY_AXIS_TRIGGER_LEFT, 1.0)


func after_each() -> void:
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	if _bound != "":
		InputMap.action_erase_event(_bound, _lt)
	_bound = ""
	get_tree().paused = false
	Settings.last_input_pad = false
	Settings.no_write = _no_write


func _bind(action: String) -> void:
	_bound = action
	InputMap.action_add_event(action, _lt)


func _axis(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## A whole pull and the way back (outside the physics step, where "just pressed" counts a step later).
func _pull(axis: JoyAxis = JOY_AXIS_TRIGGER_LEFT) -> void:
	await get_tree().process_frame
	for v: float in WAY_DOWN:
		_axis(axis, v)
	await get_tree().process_frame
	for v: float in [0.7, 0.4, 0.1, 0.0]:
		_axis(axis, v)
	await get_tree().process_frame


func test_the_pull_that_opened_the_pause_menu_does_not_close_it() -> void:
	var host := Node.new()
	add_child_autofree(host)
	var pm := PauseMenu.new()
	host.add_child(pm)
	await get_tree().process_frame
	_bind("pause")
	_axis(JOY_AXIS_TRIGGER_LEFT, WAY_DOWN[0])
	pm.open_menu()  # as the world does at the first event of the pull
	for i: int in range(1, WAY_DOWN.size()):
		_axis(JOY_AXIS_TRIGGER_LEFT, WAY_DOWN[i])
	assert_true(pm.is_open, "the rest of the pull leaves it open")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await get_tree().process_frame
	assert_true(pm.is_open)
	await _pull()
	assert_false(pm.is_open, "the next pull closes it")


class CountingHub extends JunoHub:
	var did: Array[String] = []

	func _process(_delta: float) -> void:
		pass

	func _refresh() -> void:
		pass

	func open(id: String = "") -> bool:
		did.append("open " + id)
		is_open = true
		page = id if id != "" else "codex"
		return true

	func close() -> void:
		did.append("close")
		is_open = false

	func step(by: int) -> void:
		did.append("step %d" % by)


func test_goals_on_a_trigger_open_once_and_close_once() -> void:
	var hub := CountingHub.new()
	add_child_autofree(hub)
	_bind("open_goals")
	await _pull()
	assert_eq(hub.did, ["open goals"] as Array[String])
	await _pull(JOY_AXIS_TRIGGER_RIGHT)
	assert_eq(hub.did, ["open goals", "step 1"] as Array[String], "the other trigger still turns the page")
	await _pull()
	assert_eq(hub.did, ["open goals", "step 1", "close"] as Array[String])


func test_juno_on_a_trigger_opens_on_the_page_left_last() -> void:
	var hub := CountingHub.new()
	add_child_autofree(hub)
	_bind("open_juno")
	await _pull()
	assert_eq(hub.did, ["open "] as Array[String], "and turns no page on the way")
	await _pull()
	assert_eq(hub.did, ["open ", "close"] as Array[String])


class CountingGlobe extends GlobeView:
	var closes: int = 0

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func close_view() -> void:
		closes += 1


func test_the_map_takes_one_close_a_pull() -> void:
	var map := CountingGlobe.new()
	add_child_autofree(map)
	map.is_open = true
	_bind("open_globe")
	await _pull()
	map.is_open = false
	assert_eq(map.closes, 1)


func _settings_panel() -> SettingsPanel:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	await get_tree().process_frame
	sp.open_panel()
	await get_tree().process_frame
	return sp


func test_pause_on_a_trigger_goes_back_one_step_a_pull_in_settings() -> void:
	var sp: SettingsPanel = await _settings_panel()
	_bind("pause")
	sp._reset_pressed()
	assert_true(sp._confirm_reset, "Settings asks before it resets")
	await _pull()
	assert_false(sp._confirm_reset, "one pull: the question is gone")
	assert_true(sp.is_open, "and only the question")
	sp.open_licenses()
	await get_tree().process_frame
	await _pull()
	assert_null(sp._licenses, "one pull: the licences are shut")
	assert_true(sp.is_open, "and only the licences")
	await _pull()
	assert_false(sp.is_open, "the next pull leaves Settings")


func test_the_pull_that_binds_pause_leaves_settings_open() -> void:
	Settings.reset_bindings()
	var sp: SettingsPanel = await _settings_panel()
	sp.select_tab(SettingsPanel.TABS.find("Controls"))
	await get_tree().process_frame
	sp._begin_capture("pause", true)
	sp._capture_t = 1.0  # the player took a moment
	await _pull()
	assert_eq(sp._capture_action, "", "the slot took the trigger")
	assert_true(Settings.same_event(Settings.binding("pause", true), _lt), "Pause is on LT")
	assert_true(sp.is_open, "the rest of the pull leaves Settings alone")
	await _pull()
	assert_false(sp.is_open, "the next pull is Pause: back")
	Settings.reset_bindings()


func test_a_trigger_chosen_in_controls_gets_the_triggers_dead_zone() -> void:
	Settings.reset_bindings()
	Settings.set_binding("open_goals", Settings._axis(JOY_AXIS_TRIGGER_LEFT, 1.0))
	assert_almost_eq(InputMap.action_get_deadzone("open_goals"), Settings.TRIGGER_DEADZONE, 0.001, "a finger resting on it does nothing")
	Settings.set_binding("open_goals", Settings._axis(JOY_AXIS_RIGHT_X, 1.0))
	assert_almost_eq(InputMap.action_get_deadzone("open_goals"), Settings.STICK_DEADZONE, 0.001, "a stick keeps its own")
	Settings.reset_bindings()
