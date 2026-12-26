extends GutTest
## One story picture at a time (story/story_scene.gd): no film or beat starts over an old TV's
## vision, no vision starts over a film, and a picture holds the camera and the world's keys until
## it is over. Builds the real world once (scenes/slice.tscn, fresh, no opening film).

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary
var _flags: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	await _wait(func() -> bool: return _world.get("orbit") != null and _so().layers != null and _world.get("codex") != null and _world.get("core_charge") != null, 240.0)
	for k: int in 30:
		await get_tree().physics_frame


func after_all() -> void:
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	StorySfx.finish_pending()
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)


func after_each() -> void:
	var pm: PauseMenu = _world.get("pause_menu")
	if pm.is_open:
		pm.close_menu()
	if VisionPlayer.playing():
		VisionPlayer.current.close()
		await _wait(func() -> bool: return not VisionPlayer.playing(), 5.0)
	await get_tree().process_frame
	_so().set_input(true)
	GameState.flags = _flags


func _wait(until: Callable, s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(until.call()):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _lumi_input() -> PlayerInput:
	return _world.get("patch").input as PlayerInput


func _press(ev: InputEvent) -> void:
	for down: bool in [true, false]:
		var e: InputEvent = ev.duplicate()
		e.set("pressed", down)
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame


func _key(action: String) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			await _press(ev)
			return


func _vision() -> VisionPlayer:
	var p: VisionPlayer = VisionPlayer.open(_world, "sea")
	assert_not_null(p)
	await _wait(func() -> bool: return p.phase == VisionPlayer.Phase.PLAY, 60.0)
	return p


# Put the replay site within reach for this call only, without moving Lumi.
func _can_replay_here(intro: Intro) -> bool:
	var old_site := intro._site
	intro._site = _world.get("patch") as Node3D
	var allowed := intro.can_replay()
	intro._site = old_site
	return allowed


func test_no_film_or_beat_starts_over_a_vision() -> void:
	var hd: HomewardDirector = HomewardDirector.of(_world)
	var cc: CoreCharge = _world.get("core_charge")
	var bloom: Bloom = _world.get_node("Bloom")
	await _wait(func() -> bool: return hd._quiet() and cc._quiet(), 20.0)
	assert_true(hd._quiet(), "quiet before")
	assert_true(cc._quiet(), "quiet before")
	var intro := _world.get("intro") as Intro
	if intro == null:
		fail_test("the opening replay is missing")
		return
	assert_true(_can_replay_here(intro), "replay available before the vision")
	await _vision()
	assert_false(hd._quiet(), "the ending, the restored moments and the letters wait")
	assert_false(cc._quiet(), "the Bloom Core memories wait")
	assert_true(bloom._busy_story(), "the Cradle's answer waits")
	assert_true(LateDirector.of(_world).story_busy())
	var film: VerdanceEnding = VerdanceEnding.play(_world)
	assert_null(film, "the ending does not begin behind the picture")
	if film:
		film.free()
	assert_false(_can_replay_here(intro), "the vision blocks even a nearby replay")


func test_no_vision_starts_over_a_film() -> void:
	var c := Cine.new()
	c.world = _world
	_world.add_child(c)
	c.begin()
	var p: VisionPlayer = VisionPlayer.open(_world, "sea")
	assert_null(p, "the film has the screen")
	c.free()
	if p:
		p.free()
	BloomFinale.playing = true
	p = VisionPlayer.open(_world, "sea")
	BloomFinale.playing = false
	assert_null(p)
	if p:
		p.free()
	assert_not_null(VisionPlayer.open(_world, "sea"), "and when it is over the TV works again")


func test_a_vision_never_gives_back_what_a_film_holds() -> void:
	var p: VisionPlayer = await _vision()
	var c := Cine.new()  # forced over it: nothing in the game does this now
	c.world = _world
	_world.add_child(c)
	c.begin()
	p.close()
	await _wait(func() -> bool: return not VisionPlayer.playing(), 5.0)
	await get_tree().process_frame
	assert_false(_lumi_input().enabled, "Lumi stands still for the film")
	c.free()
	assert_true(_lumi_input().enabled)
	assert_false(Subtitles.film_holds_toasts)
	(_world.get("patch") as Patch).cine_hold = false


func test_the_worlds_keys_do_nothing_under_a_vision() -> void:
	await _vision()
	var goals: GoalsPanel = _world.find_children("*", "GoalsPanel", true, false)[0]
	var spread: bool = goals.expanded
	for a: String in ["goals", "robots", "map"]:
		await _key(JunoHub.ask(a))
	await _key("open_globe")
	JunoHub.ask("map")
	var tap := InputEventAction.new()  # the View button's short tap
	tap.action = "open_juno"
	await _press(tap)
	assert_eq(_so().cam.view, "follow")
	assert_eq(goals.expanded, spread)
	assert_false(_so().any_screen_open(), "no screen opened behind it")
	assert_true(VisionPlayer.playing())


func test_start_pauses_a_vision_and_b_ends_it() -> void:
	var p: VisionPlayer = await _vision()
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	await _press(start)
	var pm: PauseMenu = _world.get("pause_menu")
	assert_true(pm.is_open, "Start opens the pause menu")
	assert_true(VisionPlayer.playing())
	assert_false((pm.find_child("PhotoBtn", true, false) as Button).visible)
	var at: float = p.picture_t
	for k: int in 5:
		await get_tree().process_frame
	assert_almost_eq(p.picture_t, at, 0.12, "the picture waits")
	pm.close_menu()
	for k: int in 4:
		await get_tree().process_frame
	assert_false(_so().cam.input_enabled, "the vision still holds the camera")
	assert_false(_lumi_input().enabled)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	await _press(b)
	assert_true(await _wait(func() -> bool: return not VisionPlayer.playing(), 3.0), "B turns it off")


func test_the_camera_rests_under_a_memory_film() -> void:
	var c := Cine.new()
	c.world = _world
	_world.add_child(c)
	c.begin()
	assert_false(_so().cam.input_enabled)
	var tap := InputEventAction.new()
	tap.action = "open_juno"
	await _press(tap)
	assert_false(_so().any_screen_open(), "the View button opens no map behind it")
	c.free()
	assert_true(_so().cam.input_enabled)
	if _so().layers.survey.is_open:
		_so().layers.survey.close_view()


func test_a_skipped_film_takes_its_sounds_along() -> void:
	for id: String in ["roar", "fanfare"]:
		for p: AudioStreamPlayer in Audio._players:
			if p.stream in Audio.streams_of(id):
				p.stop()
	var c := Cine.new()
	c.world = _world
	_world.add_child(c)
	c.begin()
	Audio.game_t += 20.0
	Audio.film_cue("roar", 0.2, -40.0)
	Audio.film_cue("fanfare", 0.2, -40.0)
	assert_eq(Audio._voices_of(Audio.streams_of("roar")), 1)
	await _key("ui_cancel")
	assert_true(c.skipped)
	await get_tree().create_timer(0.6).timeout
	assert_eq(Audio._voices_of(Audio.streams_of("roar")), 0, "the engines stop with the picture")
	assert_eq(Audio._voices_of(Audio.streams_of("fanfare")), 0)
	c.free()
