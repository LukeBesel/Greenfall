extends GutTest
## The map in the real world (scenes/slice.tscn, fresh, no film): not in the middle of a flight, and
## the way from the solar system to the globe and on to one of Juno's pages.

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary
var _homeward: Variant


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	_homeward = CradleMode._p().get("homeward")
	CradleMode._p()["homeward"] = {}
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or (_world.get("orbit") as SliceOrbit).layers == null or _world.get("codex") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	await _ticks(30)


func after_all() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	CradleMode._p()["homeward"] = _homeward if _homeward is Dictionary else {}
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _globe() -> GlobeView:
	return _so().layers.survey


func _hub() -> JunoHub:
	return JunoHub.of(_world)


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _key(action: String, down: bool) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var e: InputEventKey = ev.duplicate()
			e.keycode = e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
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


func _close_all() -> void:
	_world.set("launching", false)
	_hub().close()
	if _globe().is_open:
		_globe().close_view()  # opened from the solar system page, it leads back to that page
	_so().layers.system_map.close_map()
	get_tree().paused = false
	_so().cam.view = "follow"
	_so().set_input(true)
	await _ticks(4)


# --- In the air ------------------------------------------------------------------------------------

func test_the_map_key_does_nothing_during_a_flight() -> void:
	await _close_all()
	_world.set("launching", true)
	await _tap("open_globe")
	assert_false(_globe().is_open, "no map on the way to another planet")
	_world.set("launching", false)
	var hop := _so().sites.hop
	hop.flying = true
	_so().layers.open_survey()
	hop.flying = false
	assert_false(_globe().is_open, "no map on the way to another base")
	await _close_all()
	await _tap("open_globe")
	assert_true(_globe().is_open, "and on the ground the same key opens it")
	await _close_all()


# --- From the solar system to the globe ---------------------------------------------------------------

## "Choose a base" on the solar system page: it fades over to the globe in 0.85 s of real time.
func _choose_a_base() -> void:
	var m := _so().layers.system_map
	m.open_map()
	await _ticks(4)
	assert_true(m.is_open and get_tree().paused, "the solar system page is up and the game waits")
	m._hand_to_globe()


func _after_the_fade() -> void:
	await get_tree().create_timer(1.3, true, false, true).timeout
	await _ticks(2)


func test_escape_in_the_fade_does_not_let_the_game_run_under_the_globe() -> void:
	await _close_all()
	await _choose_a_base()
	_key("ui_cancel", true)
	_key("ui_cancel", false)
	await _after_the_fade()
	assert_true(_globe().is_open, "the globe comes as chosen")
	assert_true(get_tree().paused, "and the game still waits behind it")
	await _close_all()


func test_the_goals_key_goes_on_from_that_globe_to_the_goals() -> void:
	await _close_all()
	await _choose_a_base()
	await _after_the_fade()
	assert_true(_globe().is_open, "the globe is up")
	await _tap(JunoHub.GOALS)
	assert_false(_so().layers.system_map.is_open, "the solar system does not come back over the goals")
	assert_false(_globe().is_open)
	assert_eq(_hub().page, "goals")
	assert_false(get_tree().paused, "the goals never stop the game")
	assert_true((_world.get("hud") as CanvasLayer).visible, "the goal card is part of the HUD")
	await _tap(JunoHub.GOALS)
	assert_false(_so().any_screen_open(), "the same key shuts them")
	assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled, "Lumi has his controls")
	await _close_all()


func test_leaving_that_globe_leads_back_to_the_solar_system() -> void:
	await _close_all()
	await _choose_a_base()
	await _after_the_fade()
	_globe().close_view()
	await _ticks(2)
	assert_true(_so().layers.system_map.is_open and get_tree().paused, "as before")
	await _close_all()
	assert_false(_so().any_screen_open())
