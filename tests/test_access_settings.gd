extends GutTest
## The accessibility options (systems/access.gd): declared, in range, saved, loaded and reset.

var TEST_PATH: String = "user://test_access_%d.cfg" % OS.get_process_id()
var _path: String
var _kept: Dictionary = {}


func before_each() -> void:
	_path = Settings.settings_path
	Settings.settings_path = TEST_PATH
	for key: String in Access.FIELDS:
		_kept[key] = Settings.get(key)


func after_each() -> void:
	for key: String in _kept:
		Settings.set(key, _kept[key])
	Settings.settings_path = _path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


## A value that is not the default.
func _other(key: String) -> Variant:
	var f: Array = Access.FIELDS[key]
	if f[2] is bool:
		return not f[2]
	return f[4] if not is_equal_approx(f[4], f[2]) else f[3]


func test_every_option_is_declared_with_its_default() -> void:
	for key: String in Access.FIELDS:
		assert_true(key in Settings, key)
		if not Access.FOLLOWS.has(key):
			assert_eq(Settings._initial[key], Access.FIELDS[key][2], key)
		assert_true(SettingsPanel.TABS.has(Access.FIELDS[key][0]), key)


func test_every_option_comes_back_from_the_file() -> void:
	for key: String in Access.FIELDS:
		Settings.set(key, _other(key))
	Settings.save_settings()
	for key: String in Access.FIELDS:
		Settings.set(key, Settings._initial[key])
	Settings.load_settings()
	for key: String in Access.FIELDS:
		assert_eq(Settings.get(key), _other(key), key)


func test_nonsense_in_the_file_keeps_the_default() -> void:
	var cfg := ConfigFile.new()
	for key: String in Access.FIELDS:
		cfg.set_value(Access.FIELDS[key][1], key, "much")
	cfg.save(TEST_PATH)
	Settings.load_settings()
	for key: String in Access.FIELDS:
		if not Access.FOLLOWS.has(key):
			assert_eq(Settings.get(key), Access.FIELDS[key][2], key)


func test_swapped_sticks_keep_the_players_own_buttons() -> void:
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_PADDLE2
	Settings.set_binding("interact", b)
	Settings.swap_sticks = true
	assert_eq((Settings.binding("move_forward", true) as InputEventJoypadMotion).axis, JOY_AXIS_RIGHT_Y)
	assert_eq((Settings.binding("look_up", true) as InputEventJoypadMotion).axis, JOY_AXIS_LEFT_Y)
	assert_true(Settings.same_event(Settings.binding("interact", true), b))
	Settings.swap_sticks = false
	assert_eq((Settings.binding("move_forward", true) as InputEventJoypadMotion).axis, JOY_AXIS_LEFT_Y)
	Settings.reset_bindings()


func test_a_second_controller_plays_too() -> void:
	var e := InputEventJoypadButton.new()
	e.device = 1
	e.button_index = JOY_BUTTON_A
	e.pressed = true
	assert_true(InputMap.event_is_action(e, "interact"))


func test_hud_size_is_held_with_large_text_and_interface() -> void:
	var ui: float = Settings.ui_scale
	var text: float = Settings.text_scale
	Settings.hud_scale = 1.5
	Settings.ui_scale = 1.0
	Settings.text_scale = 1.0
	assert_almost_eq(Settings.hud_factor(), 1.5, 0.01)
	Settings.ui_scale = 1.5
	assert_almost_eq(Settings.hud_factor(), 1.0, 0.01)
	Settings.ui_scale = ui
	Settings.text_scale = text
