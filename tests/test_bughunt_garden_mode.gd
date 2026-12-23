extends GutTest
## Bug hunt: Garden Mode played with real keys on the real world (it is locked on a fresh world,
## so no walk had opened it): opening, placing, picking up, every screen key pressed on top of
## it, leaving it, a save inside it.

const KEYS: Array[String] = ["open_globe", "glim_scan", "lens_view", "jump", "open_juno", "pause", "drop"]

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro", "garden"]:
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


func _open_garden() -> bool:
	await _tap(JunoHub.ask("garden"))
	await _ticks(20)
	return _placer().is_open


func test_opens_from_junos_button_and_esc_leaves() -> void:
	var d0: float = _so().cam.distance
	var p0: float = _so().cam.pitch
	assert_true(await _open_garden(), "Juno's Garden page starts Garden Mode (%s)" % _state())
	assert_eq(_open_names(), ["garden_placer"] as Array[String], "one screen")
	var at: Vector3 = _lumi().global_position
	var cur: Vector3 = _placer()._cursor_pos
	_key("move_forward", true)
	await _ticks(30)
	_key("move_forward", false)
	assert_lt(_lumi().global_position.distance_to(at), 0.05, "W slides the cursor, Lumi stands")
	assert_gt(_placer()._cursor_pos.distance_to(cur), 1.0, "the cursor moved")
	await _tap("pause")
	_play_is_back("Esc")
	assert_almost_eq(_so().cam.distance, d0, 0.01, "the camera's distance is back")
	assert_almost_eq(_so().cam.pitch, p0, 0.01, "the camera's pitch is back")


func test_a_screen_key_on_top_leaves_one_screen_and_play_comes_back() -> void:
	for key: String in KEYS:
		assert_true(await _open_garden(), "%s: Garden Mode opens (%s)" % [key, _state()])
		if not _placer().is_open:
			continue
		await _tap(key)
		await _ticks(20)
		assert_lte(_open_names().size(), 1, "garden then %s: one screen at a time (%s)" % [key, _state()])
		assert_eq(_so().cam.view, "follow", "garden then %s: the camera view is not switched underneath (%s)" % [key, _state()])
		for k: int in 4:
			if _open_names().is_empty() and not get_tree().paused:
				break
			await _tap("pause")
			await _ticks(20)
		_play_is_back("garden then %s, then Esc" % key)
		await after_each()


func test_place_and_pick_up_never_makes_cubes() -> void:
	var d: Decor = _placer().decor
	var f: SphereField = _world.field
	GameState.currencies = {}
	GameState.add_currency("cubes", BigNum.from_float(100000.0))
	var earned0: float = GameState.production_earnings()
	assert_true(await _open_garden(), "Garden Mode opens")
	_placer().select("bench")
	# A free cell near Lumi: the nearest one the rules allow.
	var here: Vector2i = Decor.cell_at(d.to_local(_lumi().global_position))
	var cell := Vector2i(9999, 9999)
	for r: int in range(3, 60):
		for a: int in 16:
			var c: Vector2i = here + Vector2i(int(round(cos(a * TAU / 16.0) * r)), int(round(sin(a * TAU / 16.0) * r)))
			if cell.x == 9999 and d.place_block_reason("bench", c, 0) == "":
				cell = c
	if cell.x == 9999:
		gut.p("no free cell near Lumi on the fresh world: %s" % d.place_block_reason("bench", here + Vector2i(12, 0), 0))
		pending("no free cell for a bench near the start")
		return
	_placer().move_to(cell)
	var before: float = GameState.get_currency("cubes").to_float()
	for k: int in 6:
		await _tap("interact")
		assert_eq(d.items.size(), 1, "E places the bench (round %d)" % k)
		assert_almost_eq(GameState.get_currency("cubes").to_float(), before - 5000.0, 0.5, "and takes its price once")
		await _tap("interact")
		assert_eq(d.items.size(), 1, "a second E on the same cell places nothing")
		assert_almost_eq(GameState.get_currency("cubes").to_float(), before - 5000.0, 0.5, "and takes nothing")
		await _tap("scoop")
		assert_eq(d.items.size(), 0, "the scoop picks it up")
		assert_almost_eq(GameState.get_currency("cubes").to_float(), before, 0.5, "for exactly its price")
	assert_almost_eq(GameState.production_earnings(), earned0, 0.5, "a refund is not income")
	await _tap("interact")
	await _tap("drop")
	_play_is_back("Q")
	assert_eq(d.items.size(), 1, "the bench stays after leaving")
	# Saved and loaded: one bench, at its cell.
	get_tree().call_group("persist", "persist_save")
	var saved: Dictionary = GameState.world.get("decor", {})
	assert_eq((saved.get("items", []) as Array).size(), 1, "one bench in the save")
	var again := Decor.new()
	again.hub_index = 0
	_so().hub_frame.add_child(again)
	again.setup(_world)
	assert_eq(again.items.size(), 1, "one bench after a load")
	again.queue_free()


func test_a_save_inside_garden_mode_and_focus_loss() -> void:
	assert_true(await _open_garden(), "Garden Mode opens")
	InputGuard.instance().notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _ticks(20)
	InputGuard.instance().notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _ticks(20)
	gut.p("after focus loss: %s" % _state())
	get_tree().call_group("persist", "persist_save")
	var at: Vector3 = _lumi().global_position
	_key("move_forward", true)
	await _ticks(30)
	_key("move_forward", false)
	assert_lt(_lumi().global_position.distance_to(at), 0.05, "after the window came back W still slides the cursor, Lumi stands (%s)" % _state())
	for k: int in 4:
		if _open_names().is_empty() and not get_tree().paused:
			break
		await _tap("pause")
		await _ticks(20)
	_play_is_back("focus loss in Garden Mode, then Esc")


func test_the_map_key_twice_does_not_hand_lumi_the_keys_under_garden_mode() -> void:
	assert_true(await _open_garden(), "Garden Mode opens")
	await _tap("open_globe")
	await _ticks(20)
	await _tap("open_globe")
	await _ticks(20)
	assert_true(_placer().is_open, "Garden Mode is still open (%s)" % _state())
	var at: Vector3 = _lumi().global_position
	_key("move_forward", true)
	await _ticks(30)
	_key("move_forward", false)
	assert_lt(_lumi().global_position.distance_to(at), 0.05, "Lumi stands while placing (%s)" % _state())
	assert_false(_input_on(), "Lumi has no keys while placing (%s)" % _state())
	await _tap("pause")
	_play_is_back("map key twice, then Esc")


func test_no_garden_mode_in_a_rocket_flight() -> void:
	_world.set("launching", true)
	_so().set_input(false)
	var opened: bool = LateDirector.of(_world).open_garden()
	assert_false(opened, "Pause > Garden Mode does not open in a rocket flight")
	if opened:
		_placer().close()
		assert_false(_input_on(), "and leaving it does not give Lumi the keys in the air (%s)" % _state())
	_world.set("launching", false)


func test_a_story_film_waits_for_garden_mode() -> void:
	var cc: CoreCharge = _world.get("core_charge")
	assert_true(bool(cc.call("_quiet")), "in play a Bloom Core beat may start")
	assert_true(await _open_garden(), "Garden Mode opens")
	assert_true(_world.any_modal_open(), "Garden Mode holds story beats back like any screen that takes Lumi's keys")
	assert_false(bool(cc.call("_quiet")), "a Bloom Core beat's film does not start over Garden Mode (its end showed the HUD and gave Lumi the keys under the placer)")
	await _tap("pause")
	_play_is_back("Esc")
	assert_true(bool(cc.call("_quiet")), "and may again once Garden Mode is left")


func test_garden_mode_from_the_command_view_keeps_lumi_still_afterwards() -> void:
	# A controller's Start opens the pause menu in the Command view (Esc leaves the view first);
	# its Garden Mode button closes the menu and calls LateDirector.open_garden().
	_so().set_command_view(true)
	_so().set_input(true)
	await _ticks(30)
	assert_false((_lumi().input as PlayerInput).enabled, "in the Command view the move keys pan the view")
	var opened: bool = LateDirector.of(_world).open_garden()
	await _ticks(20)
	if opened:
		await _tap("drop")
		await _ticks(20)
	assert_false(_placer().is_open, "Garden Mode is shut again (%s)" % _state())
	if _so().cam.view == "command":
		var at: Vector3 = _lumi().global_position
		_key("move_forward", true)
		await _ticks(40)
		_key("move_forward", false)
		assert_lt(_lumi().global_position.distance_to(at), 0.05, "back in the Command view W pans, Lumi stands (%s)" % _state())
		assert_false((_lumi().input as PlayerInput).enabled, "Lumi has no keys in the Command view (%s)" % _state())
	else:
		_play_is_back("Garden Mode left the Command view")
