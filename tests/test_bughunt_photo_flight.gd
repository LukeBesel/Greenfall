extends GutTest
## Pause > Photo mode during a rocket flight between bases opened photo mode over the flight, which
## the photo key refuses ("Photo mode isn't available during a rocket flight."). The entry is hidden
## while the rocket flies. Builds the real world once (scenes/slice.tscn, fresh, no film).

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


func _photo_entry() -> bool:
	var menu := _world.get("pause_menu") as PauseMenu
	await _tap(JOY_BUTTON_START)
	assert_true(menu.is_open)
	var shown: bool = (menu.find_child("PhotoBtn", true, false) as Button).visible
	menu.close_menu()
	await _wait(0.2)
	return shown


func test_no_photo_mode_in_the_rocket() -> void:
	YardBuilds._global()[CameraBot.ID] = true
	GameState.orbit["rocket_owned"] = true
	assert_true(await _photo_entry(), "on the ground the entry is there")
	var landed: Array = [null]
	(func() -> void: landed[0] = await _so().sites.hop_to(1)).call()
	var t0: int = Time.get_ticks_msec()
	while not _so().sites.hop.flying and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	await _wait(2.0)
	assert_true(_so().sites.hop.flying, "the rocket is in the air")
	assert_false(await _photo_entry(), "in the rocket it is not")
	t0 = Time.get_ticks_msec()
	while landed[0] == null and Time.get_ticks_msec() - t0 < 90000:
		await get_tree().process_frame
	assert_true(landed[0] == true, "the flight lands")
	assert_true(await _photo_entry(), "and after it, it is back")
