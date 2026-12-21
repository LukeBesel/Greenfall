extends GutTest
## A screen that does not pause the game (the map on M, the rocket's list) must keep the world's
## hotkeys to itself: with one of them open, the Codex key, the workbench key and the Command view
## key did their usual thing underneath, and closing one screen gave Lumi's controls back (and hid
## the mouse) while the other was still up.
## Builds the real world once (scenes/slice.tscn, fresh, no film) and presses real keys.

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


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
	while (_world.get("orbit") == null or (_world.get("orbit") as SliceOrbit).layers == null or _world.get("codex") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for k: int in 30:
		await get_tree().physics_frame


func after_all() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _key(action: String, down: bool) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var e: InputEventKey = ev.duplicate()
			e.pressed = down
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			return
	fail_test("no key bound to %s" % action)


func _tap(action: String) -> void:
	await get_tree().physics_frame
	_key(action, true)
	for k: int in 6:
		await get_tree().physics_frame
	_key(action, false)
	for k: int in 6:
		await get_tree().physics_frame


func _close_all() -> void:
	var so: SliceOrbit = _so()
	var cx: CodexScreen = _world.get("codex")
	if cx.is_open:
		cx.close_screen()
	if so.layers.survey.is_open:
		so.layers.survey.close_view()
	if so.sites and so.sites.picker and so.sites.picker.is_open:
		so.sites.picker.close()
	so.cam.view = "follow"
	so.set_input(true)
	for k: int in 4:
		await get_tree().physics_frame


func test_the_world_is_up() -> void:
	assert_not_null(_so(), "the globe slice built")
	assert_not_null(_so().layers.survey, "the map exists")
	assert_true(_world.get("patch") is Patch, "Lumi exists")


func test_codex_key_does_nothing_under_the_map() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	var cx: CodexScreen = _world.get("codex")
	await _tap("open_globe")
	assert_true(so.layers.survey.is_open, "M opens the map")
	await _tap("open_codex")
	assert_false(cx.is_open, "the Codex key does not open the Codex on top of the map")
	assert_true(so.layers.survey.is_open, "the map is still open")
	var input: PlayerInput = (_world.get("patch") as Patch).input as PlayerInput
	assert_false(input.enabled, "Lumi's controls stay off while the map is open")
	await _close_all()


func test_command_view_key_does_nothing_under_the_map() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	await _tap("open_globe")
	assert_true(so.layers.survey.is_open, "M opens the map")
	await _tap("open_command")
	assert_eq(so.cam.view, "follow", "the Command view key does not switch the camera under the map")
	await _close_all()


func test_codex_key_does_nothing_under_the_rocket_list() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	if so.sites == null or so.sites.picker == null:
		pass_test("no rocket list on this globe")
		return
	var cx: CodexScreen = _world.get("codex")
	so.sites.open_rocket()
	await get_tree().physics_frame
	assert_true(so.sites.picker.is_open, "the rocket's list is open")
	await _tap("open_codex")
	assert_false(cx.is_open, "the Codex key does not open the Codex on top of the rocket's list")
	await _tap("open_globe")
	assert_false(so.layers.survey.is_open, "the map key does not open the map on top of the rocket's list")
	await _close_all()


func test_the_keys_still_work_in_play() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	var cx: CodexScreen = _world.get("codex")
	await _tap("open_codex")
	assert_true(cx.is_open, "the Codex key opens the Codex in play")
	await _tap("open_codex")
	assert_false(cx.is_open, "and closes it")
	await _tap("open_command")
	assert_eq(so.cam.view, "command", "the Command view key switches the camera in play")
	await _tap("open_command")
	assert_eq(so.cam.view, "follow", "and back")
	await _close_all()
