extends GutTest
## Lumi stands still while any full screen is open and while the game window is in the background.
## Real world, real key events, pairs of screens a player can really have open together: closing
## the first one used to hand the keys back under the second.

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
	await _ticks(60)


func after_all() -> void:
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func after_each() -> void:
	_key("move_forward", false)
	_stick(0.0)
	InputGuard.instance().notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	if _so().layers.survey.is_open:
		_so().layers.survey.close_view()
	if (_world.get("codex") as CodexScreen).is_open:
		(_world.get("codex") as CodexScreen).close_screen()
	_so().set_input(true)
	await _ticks(30)


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _lumi() -> Patch:
	return _world.get("patch") as Patch


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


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
	await _ticks(4)
	_key(action, false)
	await _ticks(4)


func _stick(y: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_LEFT_Y
	e.axis_value = y
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Metres Lumi moves in `n` physics ticks.
func _moved(n: int = 40) -> float:
	var a := _lumi().global_position
	await _ticks(n)
	return a.distance_to(_lumi().global_position)


func _fix_bench_starts() -> void:
	Camp.set_bench_ok(false)
	(_world.get("camp") as Camp).repair_bench()


func _repair_over() -> void:
	var t0 := Time.get_ticks_msec()
	while (_world.get("camp") as Camp).repairing and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().physics_frame


func test_lumi_walks_in_play() -> void:
	_key("move_forward", true)
	assert_gt(await _moved(), 0.5)


## The first minutes of the game: E fixes the bench, the map key right after it.
func test_the_bench_repair_ends_under_the_map() -> void:
	_fix_bench_starts()
	await _tap("open_globe")
	assert_true(_so().layers.survey.is_open, "the map opens during the repair")
	await _repair_over()
	assert_true(_so().layers.survey.is_open)
	_key("move_forward", true)
	assert_lt(await _moved(), 0.1, "Lumi stands still under the map")
	await _tap("open_globe")
	assert_false(_so().layers.survey.is_open)
	assert_gt(await _moved(), 0.5, "the key is really held: he walks once the map is shut")
	_key("move_forward", false)
	await _ticks(30)
	assert_lt(await _moved(), 0.1, "and stops when it is let go")


func test_the_bench_repair_ends_under_the_codex() -> void:
	_fix_bench_starts()
	await _tap(JunoHub.ask("codex"))
	assert_true((_world.get("codex") as CodexScreen).is_open)
	await _repair_over()
	_key("move_forward", true)
	assert_lt(await _moved(), 0.1, "Lumi stands still under the Codex")
	_key("move_forward", false)
	await _tap(JunoHub.ask("codex"))
	assert_lt(await _moved(), 0.1, "a key let go while the screen was up is not stuck")
	_key("move_forward", true)
	assert_gt(await _moved(), 0.5)


func _eggs() -> EasterEggs:
	return _world.get("eggs") as EasterEggs


## The old TV and the telescope: a second screen opened over them, then closed.
func test_closing_the_map_over_the_tv_or_the_telescope_keeps_lumi_still() -> void:
	var node := Node3D.new()
	_world.add_child(node)
	node.global_position = _lumi().global_position
	for kind: String in ["_tune_tv", "_peek_stars"]:
		for opener: String in ["map", "codex"]:
			_eggs().call(kind, {"node": node, "id": "test"})
			await _ticks(50)
			assert_false(_lumi().input.enabled, "%s takes the keys" % kind)
			await _tap(JunoHub.ask(opener))
			await _tap(JunoHub.ACTION)
			assert_false(_so().any_screen_open(), "the second screen is shut again")
			var view: Variant = _eggs().get("_tv" if kind == "_tune_tv" else "_peek")
			assert_true(is_instance_valid(view), "%s is still up" % kind)
			_key("move_forward", true)
			assert_lt(await _moved(), 0.1, "%s then %s: Lumi stands still" % [kind, opener])
			_key("move_forward", false)
			if is_instance_valid(view):
				view.call("close")
			var t0 := Time.get_ticks_msec()
			while is_instance_valid(view) and Time.get_ticks_msec() - t0 < 8000:
				await get_tree().process_frame
			await _ticks(4)
			assert_true(_lumi().input.enabled, "%s gives the keys back" % kind)
	node.queue_free()


func test_a_controller_does_not_walk_lumi_while_the_window_is_away() -> void:
	_stick(-1.0)
	assert_gt(await _moved(), 0.5, "the stick walks him")
	var guard := InputGuard.instance()
	guard.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_stick(-0.9)
	await _ticks(20)
	_stick(-1.0)
	var clock := float(_world.get("_t"))
	assert_lt(await _moved(), 0.1, "he stands still in the background")
	assert_false(get_tree().paused, "the game itself goes on")
	assert_gt(float(_world.get("_t")), clock)
	guard.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_stick(-0.95)
	assert_gt(await _moved(), 0.5, "back in the window the held stick walks him at once")
	guard.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_stick(-1.0)
	_stick(0.0)
	guard.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _ticks(30)
	assert_lt(await _moved(), 0.1, "a stick let go in the background is not stuck")


func test_a_trigger_tap_in_the_background_leaves_no_scoop_on() -> void:
	var hold := Settings.hold_to_scoop
	Settings.hold_to_scoop = false
	var guard := InputGuard.instance()
	guard.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	for v: float in [1.0, 0.0]:
		var e := InputEventJoypadMotion.new()
		e.axis = JOY_AXIS_TRIGGER_RIGHT
		e.axis_value = v
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _ticks(4)
	guard.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _ticks(4)
	assert_false(_lumi().input.scoop_held())
	Settings.hold_to_scoop = hold


## The cable pulled or the battery empty while the stick is pushed: Lumi walked on by himself and the
## game went on without its player. It stops as Start would stop it, and the pad picks it up again.
func test_a_lost_controller_pauses_the_game() -> void:
	var pm := _world.get("pause_menu") as PauseMenu
	_stick(-1.0)
	assert_gt(await _moved(), 0.5, "the stick walks him")
	assert_true(Settings.last_input_pad)
	Input.joy_connection_changed.emit(Settings.last_pad_device, false)
	await _ticks(4)
	assert_true(pm.is_open and get_tree().paused, "the pause menu is up")
	_stick(0.0)
	pm.close_menu()
	await _ticks(30)  # (the few steps he was in when it stopped)
	assert_lt(await _moved(), 0.1, "he stands still after it")
	assert_true((_lumi().input as PlayerInput).enabled, "and has his controls")
	# Over a screen that is already up nothing else opens.
	_so().layers.open_survey()
	await _ticks(4)
	_stick(-1.0)
	Input.joy_connection_changed.emit(Settings.last_pad_device, false)
	await _ticks(4)
	assert_false(pm.is_open, "no menu over the map")
	# A second controller nobody is using goes away: play goes on.
	_so().layers.survey.close_view()
	await _ticks(10)
	_stick(0.0)
	_stick(-1.0)
	Input.joy_connection_changed.emit(Settings.last_pad_device + 1, false)
	await _ticks(4)
	assert_false(pm.is_open, "another pad's cable is nothing to stop for")
	Settings.last_input_pad = false


## Some systems lose the focus-in message. A key pressed in this window proves it is back.
func test_a_key_press_proves_the_window_is_back() -> void:
	InputGuard.instance().notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _ticks(5)
	_key("move_forward", true)
	assert_gt(await _moved(), 0.5)


## Quit to title takes the world out of the tree a frame before it is freed, and the input guard
## still asks it about open screens then.
func test_a_world_on_its_way_out_answers_without_an_error() -> void:
	var parent: Node = _world.get_parent()
	parent.remove_child(_world)
	var so: SliceOrbit = _so()
	var modal: Variant = so.any_modal_open()
	var screen: Variant = so.any_screen_open()
	parent.add_child(_world)
	await _ticks(2)
	assert_eq(modal, false, "no screen is open in a world outside the tree")
	assert_eq(screen, false, "no screen is open in a world outside the tree")
	assert_engine_error_count(0)
