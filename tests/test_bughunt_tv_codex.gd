extends GutTest
## The Codex opened from the pause menu (a controller's Start) over the old TV's last broadcast or
## the telescope. B closed the picture behind it and left the Codex up, and the picture ran out
## behind it. The Codex takes the presses now and the picture waits.
## Builds the real world once (scenes/slice.tscn, fresh, no film) and presses real buttons.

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


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _tap(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _wait(0.12)


func test_b_closes_the_codex_and_not_the_picture_behind_it() -> void:
	var at := Node3D.new()
	_world.add_child(at)
	at.global_position = (_world.get("patch") as Patch).global_position
	var eggs: Node = _world.get("eggs")
	var menu := _world.get("pause_menu") as PauseMenu
	var codex := _world.get("codex") as CodexScreen
	for kind: String in ["_tv", "_peek"]:
		eggs.call("_tune_tv" if kind == "_tv" else "_peek_stars", {"node": at, "id": "bughunt"})
		var picture: Node = eggs.get(kind)
		await _wait(1.0)
		await _tap(JOY_BUTTON_START)
		assert_true(menu.is_open, "Start opens the pause menu over %s" % kind)
		menu.close_menu()
		_so().open_codex()
		await _wait(0.3)
		var t0: float = picture.get("_t")
		await _wait(0.5)
		assert_true(codex.is_open)
		assert_almost_eq(float(picture.get("_t")), t0, 0.001, "%s waits behind the Codex" % kind)
		await _tap(JOY_BUTTON_B)
		assert_false(codex.is_open, "B closes the Codex over %s" % kind)
		await _wait(0.8)
		assert_true(is_instance_valid(picture) and is_instance_valid(eggs.get(kind)), "%s is still there" % kind)
		await _tap(JOY_BUTTON_B)
		await _wait(1.2)
		assert_false(is_instance_valid(eggs.get(kind)), "the next B closes %s" % kind)
		assert_true((_world.get("patch") as Patch).input.enabled and _so().cam.input_enabled, "Lumi has the controls")
	at.queue_free()
