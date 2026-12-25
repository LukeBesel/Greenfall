extends GutTest
## The map, Juno and the goals on a button that also walks the menus. The D-pad is free in play, so a
## player can put Goals there (it has no button of its own on a controller): in the Codex every step up
## then went to the goals, and the map shut itself on the way to one of its buttons.
## Builds the real world once and presses real controller buttons.

const KEPT: Array[String] = ["last_input_pad", "no_write"]

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary
var _was: Dictionary = {}


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _so().layers == null or _world.get("codex") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	await _ticks(30)


func after_all() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func before_each() -> void:
	for key: String in KEPT:
		_was[key] = Settings.get(key)
	Settings.no_write = true


func after_each() -> void:
	_hub().close()
	if _map().is_open:
		_map().close_view()
	_so().set_input(true)
	Settings.reset_bindings()
	for key: String in KEPT:
		Settings.set(key, _was[key])
	await _ticks(4)


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _hub() -> JunoHub:
	return JunoHub.of(_world)


func _map() -> GlobeView:
	return _so().layers.survey


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _tap(btn: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = btn
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _ticks(6)


func _put(action: String, btn: JoyButton) -> void:
	assert_true(Settings.bind(action, Settings._joy(btn))["ok"], "%s can be put there" % action)


func test_goals_on_the_dpad_opens_them_in_play_and_walks_the_codex() -> void:
	_put("open_goals", JOY_BUTTON_DPAD_UP)
	await _tap(JOY_BUTTON_DPAD_UP)
	assert_eq(_hub().page, "goals", "in play it opens the goals")
	await _tap(JOY_BUTTON_DPAD_UP)
	assert_eq(_hub().page, "goals", "there it moves the page")
	_hub().go("codex")
	await _ticks(6)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_DPAD_UP)
	assert_eq(_hub().page, "codex", "a step up is a step up")
	await _tap(JOY_BUTTON_B)
	assert_false(_hub().is_open, "Back leaves")


func test_juno_on_a_shoulder_turns_the_codexs_tabs() -> void:
	_put("open_juno", JOY_BUTTON_RIGHT_SHOULDER)
	assert_true(_hub().open("codex"))
	await _ticks(6)
	var codex := _world.get("codex") as CodexScreen
	var tab: String = codex._tab
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	assert_true(codex.is_open and _hub().is_open, "the Codex stays")
	assert_ne(codex._tab, tab, "on its next tab")
	assert_eq((_hub()._keys[2].get_child(0) as PromptGlyph).action, "ui_cancel", "the bar names the button that closes")


func test_the_map_on_the_dpad_stays_while_you_walk_it() -> void:
	_put("open_globe", JOY_BUTTON_DPAD_LEFT)
	await _tap(JOY_BUTTON_DPAD_LEFT)
	assert_true(_map().is_open, "in play it opens the map")
	await _tap(JOY_BUTTON_DPAD_LEFT)
	assert_true(_map().is_open, "there it walks")
	assert_string_contains(_map().hint_text(), "{ui_cancel}")
	assert_false("{open_globe}" in _map().hint_text(), "the hint names the button that closes")
	await _tap(JOY_BUTTON_B)
	assert_false(_map().is_open)


func test_the_map_on_its_own_button_still_shuts_it() -> void:
	await _tap(JOY_BUTTON_Y)
	assert_true(_map().is_open)
	assert_string_contains(_map().hint_text(), "{open_globe}")
	await _tap(JOY_BUTTON_Y)
	assert_false(_map().is_open)


func test_the_map_on_the_dpad_does_not_shut_the_workbench() -> void:
	_put("open_globe", JOY_BUTTON_DPAD_DOWN)
	var bench: UpgradesScreen = _world.get("upgrades") as UpgradesScreen
	bench.open_screen()
	await _ticks(10)
	assert_true(bench.is_open)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	assert_true(bench.is_open, "a step down is a step down")
	assert_false(_map().is_open)
	bench.close_screen()
	await _ticks(6)
