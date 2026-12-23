extends GutTest
## Bug hunt: the telescope's view opens 0.7 s after E (the dome parts first). A screen opened in
## that moment (Esc: the pause menu; Tab: the map) got the telescope's view on top of it, and
## closing the view then unpaused the game under the pause menu or gave Lumi the keys under the map.


var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro", "scope"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _so().layers == null or _so().hub_frame == null or _world.get("codex") == null or LateDirector.of(_world) == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	await _ticks(60)
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	_so().set_input(true)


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
	for k: int in 3:
		for n: Node in _open_nodes():
			for m: String in ["close_screen", "close_view", "close_menu", "close_panel", "close"]:
				if n.has_method(m):
					n.call(m)
					break
		await _ticks(10)
	get_tree().paused = false
	if _so().cam.view == "command":
		_so().set_command_view(false)
	_so().set_input(true)
	await _ticks(10)


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _lumi() -> Patch:
	return _world.get("patch") as Patch


func _placer() -> GardenPlacer:
	return LateDirector.of(_world).placer


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _key(action: String, down: bool) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = (ev as InputEventKey).physical_keycode
			e.keycode = (ev as InputEventKey).physical_keycode if (ev as InputEventKey).physical_keycode != 0 else (ev as InputEventKey).keycode
			e.pressed = down
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			return
		if ev is InputEventMouseButton:
			var mb := InputEventMouseButton.new()
			mb.button_index = (ev as InputEventMouseButton).button_index
			mb.pressed = down
			mb.position = Vector2(700, 400)
			Input.parse_input_event(mb)
			Input.flush_buffered_events()
			return
	fail_test("no key bound to %s" % action)


func _tap(action: String) -> void:
	await get_tree().physics_frame
	_key(action, true)
	await _ticks(6)
	_key(action, false)
	await _ticks(12)


func _open_nodes() -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [_world]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.get_script() != null:
			var v: Variant = n.get("is_open")
			if (v is bool and bool(v)) or (n.has_method("is_open") and bool(n.call("is_open"))):
				out.append(n)
		for c: Node in n.get_children():
			stack.append(c)
	return out.filter(func(o: Node) -> bool: return not (o is JunoHub) or (o as JunoHub).holds_play())


func _open_names() -> Array[String]:
	var out: Array[String] = []
	for n: Node in _open_nodes():
		out.append(str((n.get_script() as Script).resource_path.get_file().get_basename()))
	out.sort()
	return out


func _input_on() -> bool:
	return (_lumi().input as PlayerInput).enabled and _so().cam.input_enabled


func _state() -> String:
	return "open=%s paused=%s input=%s view=%s hud=%s target=%s" % [str(_open_names()), str(get_tree().paused), str(_input_on()), _so().cam.view,
		str((_world.get("hud") as CanvasLayer).visible), str(_so().cam.target.name) if is_instance_valid(_so().cam.target) else "freed"]


func _play_is_back(what: String) -> void:
	assert_true(_open_names().is_empty() and not get_tree().paused and _input_on() and _so().cam.view == "follow"
		and (_world.get("hud") as CanvasLayer).visible and _so().cam.target == _lumi(),
		"%s: play is back, nothing open, HUD shown, the camera on Lumi (%s)" % [what, _state()])


func _scope() -> Telescope:
	return _world.get_node_or_null("Telescope") as Telescope


func _at_the_telescope() -> void:
	var sc: Telescope = _scope()
	var at: Vector3 = sc._anchor.global_position
	var gp: Vector3 = _so().globe.terrain.ground(at.normalized())
	var fwd: Vector3 = sc._model.global_position - gp
	fwd = (fwd - gp.normalized() * fwd.dot(gp.normalized())).normalized()
	_lumi().place_on_sphere(gp, fwd)
	await _ticks(20)


func test_e_opens_the_view_and_esc_leaves() -> void:
	assert_not_null(_scope(), "the telescope stands")
	await _at_the_telescope()
	await _tap("interact")
	await _ticks(90)
	assert_eq(_open_names(), ["telescope_view"] as Array[String], "E at the telescope opens its view (%s)" % _state())
	await _tap("pause")
	await _ticks(20)
	_play_is_back("Esc out of the telescope")


func test_a_screen_opened_while_the_dome_parts_keeps_the_screen() -> void:
	for key: String in ["pause", "open_globe"]:
		await _at_the_telescope()
		_key("interact", true)
		await _ticks(4)
		_key("interact", false)
		await _ticks(8)
		await _tap(key)
		await _ticks(90)
		assert_lte(_open_names().size(), 1, "E then %s: one screen at a time (%s)" % [key, _state()])
		for k: int in 4:
			if _open_names().is_empty() and not get_tree().paused:
				break
			await _tap("pause")
			await _ticks(20)
			if _open_names().size() > 0:
				assert_true(get_tree().paused or not _input_on(), "E then %s, Esc %d: with %s still open the game is not handed back (%s)" % [key, k + 1, str(_open_names()), _state()])
		_play_is_back("E then %s, then Esc" % key)
		await after_each()
