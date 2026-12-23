extends GutTest
## Bug hunt, third pass: settings files from before the short key list (J, G, Tab) load cleanly.

var TEST_PATH: String = "user://test_bughunt_keys_%d.cfg" % OS.get_process_id()
var _saved_path: String


func before_each() -> void:
	_saved_path = Settings.settings_path
	Settings.settings_path = TEST_PATH
	Settings.reset_bindings()


func after_each() -> void:
	Settings.reset_bindings()
	Settings.settings_path = _saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _k(code: Key) -> InputEventKey:
	return Settings._key(code)


## A changed key is saved with the action's whole list: the controller button comes along.
func _old_file(bindings: Dictionary, pads: Dictionary = {}) -> void:
	var cfg := ConfigFile.new()
	for a: String in bindings:
		var list: Array = bindings[a].duplicate() if bindings[a] is Array else []
		var pad: InputEvent = pads.get(a, Settings.binding(a, true))
		if pad and not list.is_empty():
			list.append(Settings.event_to_dict(pad))
		cfg.set_value("bindings", a, list if bindings[a] is Array else bindings[a])
	cfg.save(TEST_PATH)


## How many play actions a key does.
func _uses(code: Key) -> Array[String]:
	var out: Array[String] = []
	for e: Array in Settings.REBINDABLE:
		if InputMap.action_has_event(str(e[0]), _k(code)):
			out.append(str(e[0]))
	return out


func _one_each(why: String) -> void:
	assert_true(Settings.conflicts().is_empty(), "%s: %s" % [why, str(Settings.conflicts())])
	for a: String in ["open_juno", "open_globe"]:
		assert_not_null(Settings.binding(a, false), "%s: %s has a key" % [why, a])
		assert_not_null(Settings.binding(a, true), "%s: %s has a controller button" % [why, a])
	for gone: String in ["open_map", "open_radio", "open_command", "open_codex", "toggle_goals", "photo_mode", "garden_mode"]:
		assert_false(InputMap.has_action(gone), "%s: %s is not back" % [why, gone])


func test_a_file_full_of_old_and_broken_bindings_loads() -> void:
	_old_file({
		"open_map": [{"t": "key", "code": KEY_M}], "open_radio": [{"t": "key", "code": KEY_N}],
		"open_codex": [{"t": "key", "code": KEY_K}], "toggle_goals": [{"t": "key", "code": KEY_G}],
		"open_command": [{"t": "key", "code": KEY_TAB}], "photo_mode": [{"t": "key", "code": KEY_P}],
		"garden_mode": [{"t": "key", "code": KEY_B}], "glim_scan": "not a list", "scoop": [{"t": "key"}, 7, null],
		"open_goals": [], "lens_view": [{"t": "what"}], "drop": [{"t": "key", "code": "Q"}],
	})
	Settings.load_settings()
	_one_each("old and broken")
	assert_eq(_uses(KEY_J), ["open_juno"] as Array[String])
	assert_eq(_uses(KEY_G), ["open_goals"] as Array[String])
	assert_eq(_uses(KEY_TAB), ["open_globe"] as Array[String])
	assert_eq(_uses(KEY_M), [] as Array[String], "M is not the map again")
	assert_not_null(Settings.binding("scoop", false), "the scoop still has a button")
	Settings.save_settings()
	Settings.reset_bindings()
	Settings.load_settings()
	_one_each("saved again")
	assert_eq(_uses(KEY_J), ["open_juno"] as Array[String])
	assert_eq(_uses(KEY_G), ["open_goals"] as Array[String])
	assert_eq(_uses(KEY_TAB), ["open_globe"] as Array[String])


## The player's own key for anything, shown or not, on J, G or Tab: one action per key, and Juno
## and the map still have a key. (The goals may be left without one: they are a tab of Juno's.)
func test_an_old_custom_key_on_j_g_or_tab_never_doubles(action: String = use_parameters(["jump", "interact", "cube", "boost", "pause", "drop", "lens_view", "glim_scan", "tool_plant", "zoom_in", "move_forward"])) -> void:
	for code: Key in [KEY_J, KEY_G, KEY_TAB]:
		Settings.reset_bindings()
		_old_file({action: [{"t": "key", "code": code}]})
		Settings.load_settings()
		_one_each("%s on %s" % [action, OS.get_keycode_string(code)])
		assert_lte(_uses(code).size(), 1, "%s on %s: %s" % [action, OS.get_keycode_string(code), str(_uses(code))])
		for k: Key in [KEY_J, KEY_G, KEY_TAB, KEY_M, KEY_N]:
			assert_lte(_uses(k).size(), 1, "%s on %s: %s does %s" % [action, OS.get_keycode_string(code), OS.get_keycode_string(k), str(_uses(k))])
		var first := {}
		for e: Array in Settings.REBINDABLE:
			first[e[0]] = InputMap.action_get_events(str(e[0])).map(func(ev: InputEvent) -> Dictionary: return Settings.event_to_dict(ev))
		Settings.save_settings()
		Settings.reset_bindings()
		Settings.load_settings()
		for e: Array in Settings.REBINDABLE:
			assert_eq(InputMap.action_get_events(str(e[0])).map(func(ev: InputEvent) -> Dictionary: return Settings.event_to_dict(ev)), first[e[0]],
				"%s on %s: %s is the same after a save and a load" % [action, OS.get_keycode_string(code), e[0]])


func test_j_g_and_tab_move_to_another_key_and_back(action: String = use_parameters(["open_juno", "open_goals", "open_globe"])) -> void:
	var home: InputEvent = Settings.binding(action, false)
	for other: Key in [KEY_P, KEY_V, KEY_F, KEY_Q, KEY_1]:
		Settings.set_binding(action, _k(other))
		assert_eq(_uses(other), [action] as Array[String], "%s alone has %s" % [action, OS.get_keycode_string(other)])
		assert_true(Settings.conflicts().is_empty(), str(Settings.conflicts()))
		Settings.save_settings()
		Settings.reset_bindings()
		Settings.load_settings()
		assert_eq(_uses(other), [action] as Array[String], "after a load too")
		_one_each("%s on %s" % [action, OS.get_keycode_string(other)])
		Settings.set_binding(action, home)
		assert_false(Settings.is_rebound(action), "%s is on its own key again" % action)
		assert_true(Settings.conflicts().is_empty(), str(Settings.conflicts()))
		Settings.save_settings()
		Settings.reset_bindings()
		Settings.load_settings()
		assert_true(InputMap.action_has_event(action, home), "%s back and loaded" % action)
		_one_each("%s back" % action)
	# The unnamed key it borrowed is free again, so its old job has it again.
	for pair: Array in [[KEY_V, "lens_view"], [KEY_F, "glim_scan"], [KEY_Q, "drop"], [KEY_1, "tool_scoop"]]:
		assert_true(InputMap.action_has_event(str(pair[1]), _k(pair[0])), "%s is back on %s (no row in Settings can give it back)" % [pair[1], OS.get_keycode_string(pair[0])])


## Before Juno's one button the map was on M and View. A player who only moved the map's key has
## View in the saved list as well.
func test_an_old_map_key_leaves_view_to_juno() -> void:
	_old_file({"open_globe": [{"t": "key", "code": KEY_B}]}, {"open_globe": Settings._joy(JOY_BUTTON_BACK)})
	Settings.load_settings()
	assert_true(InputMap.action_has_event("open_globe", _k(KEY_B)), "the player's own map key stays")
	assert_true(InputMap.action_has_event("open_juno", Settings._joy(JOY_BUTTON_BACK)), "View is Juno's (he was on %s)" % Settings.event_label(Settings.binding("open_juno", true)))
	assert_true(InputMap.action_has_event("open_globe", Settings._joy(JOY_BUTTON_Y)), "the map has Y")
	_one_each("old map key")
	Settings.save_settings()
	Settings.reset_bindings()
	Settings.load_settings()
	assert_true(InputMap.action_has_event("open_juno", Settings._joy(JOY_BUTTON_BACK)))
	assert_true(InputMap.action_has_event("open_globe", Settings._joy(JOY_BUTTON_Y)))
	assert_true(InputMap.action_has_event("open_globe", _k(KEY_B)))
	_one_each("old map key, saved again")


func test_reset_gives_the_new_keys() -> void:
	_old_file({"jump": [{"t": "key", "code": KEY_J}], "boost": [{"t": "key", "code": KEY_TAB}], "cube": [{"t": "key", "code": KEY_G}], "open_globe": [{"t": "key", "code": KEY_M}]})
	Settings.load_settings()
	_one_each("custom")
	Settings.reset_bindings()
	assert_eq(_uses(KEY_J), ["open_juno"] as Array[String])
	assert_eq(_uses(KEY_G), ["open_goals"] as Array[String])
	assert_eq(_uses(KEY_TAB), ["open_globe"] as Array[String])
	assert_eq(_uses(KEY_M), [] as Array[String])
	Settings.save_settings()
	Settings.load_settings()
	assert_eq(_uses(KEY_J), ["open_juno"] as Array[String])
	assert_eq(_uses(KEY_G), ["open_goals"] as Array[String])
	assert_eq(_uses(KEY_TAB), ["open_globe"] as Array[String])
