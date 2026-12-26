extends GutTest
## A story beat filmed by Cine (the Bloom Core beats) owns the keys until it has handed the game
## back. Esc skips it; a second Esc during the fade-out used to fall through to the world and open
## the pause menu, and the beat then ended "under a menu": the HUD stayed hidden for the rest of
## the session. The Codex, map and workbench keys also acted behind the film.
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
	while (_world.get("orbit") == null or (_world.get("orbit") as SliceOrbit).layers == null or _world.get("codex") == null \
			or _world.get("core_charge") == null or _world.get("building") == true) and Time.get_ticks_msec() - t0 < 240000:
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


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _settle() -> void:
	var pm: PauseMenu = _world.get("pause_menu")
	if pm.is_open:
		pm.close_menu()
	var cx: CodexScreen = _world.get("codex")
	if cx.is_open:
		cx.close_screen()
	var cc: CoreCharge = _world.get("core_charge")
	# A standalone Cine has no CoreCharge owner. Both kinds stay in
	# the film group through the fade, until their nodes leave the tree.
	var t0: int = Time.get_ticks_msec()
	while cc._busy or get_tree().get_first_node_in_group(StoryScene.FILMS) != null:
		if Time.get_ticks_msec() - t0 >= 40000:
			fail_test("The film did not give the game back within 40 seconds")
			return
		await get_tree().process_frame


func test_a_second_esc_while_a_beat_fades_out_leaves_the_hud() -> void:
	await _settle()
	var cc: CoreCharge = _world.get("core_charge")
	var hud: CanvasLayer = _world.get("hud")
	var pm: PauseMenu = _world.get("pause_menu")
	var input: PlayerInput = (_world.get("patch") as Patch).input as PlayerInput
	assert_true(hud.visible, "the HUD shows before the beat")
	cc.call("_play", 25)
	await _wait(1.0)
	assert_false(hud.visible, "the beat hides the HUD")
	await _tap("pause")  # Esc: skip
	await _tap("pause")  # Esc again, as a child mashing the key does
	assert_false(pm.is_open, "the second Esc does not open the pause menu behind the fade")
	if pm.is_open:
		pm.close_menu()
	await _settle()
	assert_true(hud.visible, "the HUD is back after the beat")
	assert_true(input.enabled, "Lumi's controls are back")
	assert_false(get_tree().paused, "the game runs")


## The film looks at the spot where he was when it began. In the boost he slid 8 m past the camera.
func test_lumi_stands_still_when_a_beat_begins() -> void:
	await _settle()
	var cc: CoreCharge = _world.get("core_charge")
	var lumi: Patch = _world.get("patch") as Patch
	var at: Vector3 = lumi.global_position
	lumi.sphere_motor.hv = lumi.forward() * -18.4
	cc.call("_play", 25)
	await _wait(1.5)
	assert_lt(lumi.global_position.distance_to(at), 0.5, "Lumi is where the film looks")
	await _tap("pause")  # skip
	await _settle()
	assert_true((lumi.input as PlayerInput).enabled, "Lumi's controls are back")


func test_the_codex_key_does_nothing_during_a_beat() -> void:
	await _settle()
	var cc: CoreCharge = _world.get("core_charge")
	var hud: CanvasLayer = _world.get("hud")
	var cx: CodexScreen = _world.get("codex")
	var so: SliceOrbit = _so()
	cc.call("_play", 25)
	await _wait(1.0)
	await _tap(JunoHub.ask("codex"))
	assert_false(cx.is_open, "the Codex key does not open the Codex over the film")
	await _tap("open_globe")
	assert_false(so.layers.survey.is_open, "the map key does not open the map over the film")
	if so.layers.survey.is_open:
		so.layers.survey.close_view()
	await _tap("pause")  # skip
	await _settle()
	assert_true(hud.visible, "the HUD is back after the beat")
	assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled, "Lumi's controls are back")


## A planet's own films (Tidewell's harbour answer, Ochre's road switch, the 100% moments) are made by
## nodes that came into the world before its screens, and those hear a key first. Tab opened the map
## over the film, and closing the map gave Lumi's keys and the HUD back in the middle of it.
func test_a_film_made_by_an_early_node_owns_the_keys_too() -> void:
	await _settle()
	var so: SliceOrbit = _so()
	var juno: JunoHub = JunoHub.of(_world)
	var input: PlayerInput = (_world.get("patch") as Patch).input as PlayerInput
	var owner_ := Node3D.new()
	_world.add_child(owner_)
	_world.move_child(owner_, 0)
	var film := Cine.new()
	film.world = _world
	owner_.add_child(film)
	film.begin()
	await _wait(0.3)
	await _tap("open_globe")
	assert_false(so.layers.survey.is_open, "the map key does not open the map over the film")
	if so.layers.survey.is_open:
		so.layers.survey.close_view()
	await _tap("open_juno")
	assert_false(juno.is_open, "nor Juno's key her pages")
	if juno.is_open:
		juno.close()
	assert_false(input.enabled, "Lumi stands still while the film runs")
	assert_false(film.skipped)
	await _tap("pause")
	assert_true(film.skipped, "Esc skips it")
	film.end()
	await _settle()
	assert_true(input.enabled, "Lumi's controls are back")
	owner_.queue_free()


## A lost controller opens the pause menu over a film too. The film ended under it and kept the HUD.
func test_a_film_that_ends_behind_the_pause_menu_gives_the_hud_back() -> void:
	await _settle()
	var hud: CanvasLayer = _world.get("hud")
	var pm: PauseMenu = _world.get("pause_menu")
	var film := Cine.new()
	film.world = _world
	_world.add_child(film)
	film.begin()
	await _wait(0.8)
	assert_false(hud.visible, "the film hides the HUD")
	Settings.pad_lost.emit()
	assert_true(pm.is_open, "a lost controller opens the pause menu")
	film.end()
	var t0: int = Time.get_ticks_msec()
	while is_instance_valid(film) and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
	assert_false(is_instance_valid(film), "the film is over")
	assert_true(pm.is_open, "and the menu still up")
	pm.close_menu()
	await _wait(0.3)
	assert_true(hud.visible, "the HUD is back")
	assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled, "Lumi's controls are back")
	assert_false(get_tree().paused, "the game runs")


func test_esc_still_opens_the_pause_menu_in_play() -> void:
	await _settle()
	var pm: PauseMenu = _world.get("pause_menu")
	await _tap("pause")
	assert_true(pm.is_open, "Esc opens the pause menu in play")
	pm.close_menu()
	await _wait(0.2)
