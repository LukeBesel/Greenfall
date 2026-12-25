extends GutTest
## [review] While an old TV plays a vision, nothing else may take the screen or the keys: the ending
## film and the Bloom Core films wait for it, and the camera, Garden Mode and the Command view do not
## answer. (Films that are up when a vision is asked for, and who hands what back: test_story_scene.gd.)

var _world: Node3D
var _was_enabled: bool
var _profile0: Dictionary
var _args: Dictionary
var _flags: Dictionary
var _hub_level: Variant


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_profile0 = CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false


func after_all() -> void:
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	StorySfx.finish_pending()
	get_tree().paused = false
	DevHooks.args = _args
	CradleMode.profile = _profile0
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_hub_level = GameState.world.get("hub_level")


func after_each() -> void:
	await _close_vision()
	GameState.flags = _flags
	if _hub_level == null:
		GameState.world.erase("hub_level")
	else:
		GameState.world["hub_level"] = _hub_level


func _start() -> void:
	if is_instance_valid(_world):
		return
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	await _wait(func() -> bool: return _world.get("orbit") != null and (_world.get("orbit") as SliceOrbit).layers != null and _world.get("codex") != null, 240.0)
	await _wait(func() -> bool: return _tv() != null, 20.0)
	_flags = GameState.flags.duplicate(true)


func _wait(until: Callable, s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(until.call()):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _tv() -> VisionTvs:
	var hf: HubFrame = _so().hub_frame
	return hf.node(VisionTvs.HOST_KEY) as VisionTvs if hf else null


func _key(action: String, down: bool) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var e: InputEventKey = ev.duplicate()
			e.pressed = down
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			return
	fail_test("no key bound to %s" % action)


func _play_sea() -> VisionPlayer:
	var p: VisionPlayer = VisionPlayer.open(_world, "sea")
	assert_true(await _wait(func() -> bool: return p.phase == VisionPlayer.Phase.PLAY, 40.0), "the picture is on")
	return p


func _close_vision() -> void:
	if VisionPlayer.playing():
		VisionPlayer.current.close()
		await _wait(func() -> bool: return not VisionPlayer.playing(), 5.0)
		await get_tree().process_frame


## A fresh world still has its own opening lines to say; a save this far into the game has none.
func _hush() -> void:
	Subtitles.current.clear()
	(_world.get("wren") as Wren)._queue.clear()


# --- Item 1: the ending ----------------------------------------------------------------------------

func test_the_ending_waits_for_a_vision() -> void:
	await _start()
	Homeward.mark_beat(StoryArc.exit_beat(0))
	GameState.flags[EndingWatch.CALLED] = true
	var ew := EndingWatch.new()
	ew.world = _world
	_world.add_child(ew)
	ew.set_process(false)
	ew._away = EndingWatch.AWAY_S + 1.0
	HomewardDirector.of(_world)._queue.clear()
	await _play_sea()
	assert_eq(EndingWatch.owed(), "film")
	var early: String = await _tick_ending(ew, EndingWatch.CALM_S + 3.0)
	assert_eq(early, "", "the ending does not start over the picture")
	if early == "":
		assert_true(VisionPlayer.playing(), "it was still on")
		await _close_vision()
		assert_eq(await _tick_ending(ew, EndingWatch.CALM_S + 12.0), "film", "it starts once the TV is off")
	for e: Node in _world.find_children("*", "VerdanceEnding", true, false):
		e.queue_free()
	ew.queue_free()
	await get_tree().process_frame


func _tick_ending(ew: EndingWatch, s: float) -> String:
	var until: int = Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		_hush()
		var got: String = ew.tick(get_process_delta_time())
		if got != "":
			return got
		if VerdanceEnding.playing:  # the world's own watch was quicker
			return "film"
	return ""


# --- Item 2: the Bloom Core films ------------------------------------------------------------------

func test_a_core_film_waits_for_a_vision() -> void:
	await _start()
	var cc: CoreCharge = _world.get("core_charge")
	await _play_sea()
	cc._pending = [75] as Array[int]
	cc._work_wait = 0.0
	cc._t = 99.0
	_hush()
	assert_false(await _wait(func() -> bool: return cc._busy, 5.0), "no film under the picture")
	await _close_vision()
	_hush()
	assert_true(await _wait(func() -> bool: return cc._busy, 15.0), "it plays once the TV is off")
	await _wait(func() -> bool: return _film() != null, 5.0)
	var film: Cine = _film()
	assert_not_null(film)
	if film:
		assert_false(((_world.get("patch") as Patch).input as PlayerInput).enabled, "the film holds Lumi")
		film.skipped = true
	await _wait(func() -> bool: return not cc._busy, 20.0)


func _film() -> Cine:
	for c: Cine in _world.find_children("*", "Cine", true, false):
		if c.running:
			return c
	return null


# --- Item 4: the keys ------------------------------------------------------------------------------

func test_the_camera_keeps_still_under_a_vision() -> void:
	await _start()
	var c: SphereCam = _so().cam
	await _play_sea()
	var from: Vector3 = c.camera.global_basis.z
	var lens: bool = c.lens_view
	Input.action_press("look_right", 1.0)
	for k: int in 30:
		await get_tree().process_frame
	Input.action_release("look_right")
	_key("lens_view", true)
	_key("lens_view", false)
	await get_tree().process_frame
	assert_lt(rad_to_deg(from.angle_to(c.camera.global_basis.z)), 1.0, "degrees the stick turned the hidden view")
	assert_eq(c.lens_view, lens, "the lens key waits")
	c.lens_view = lens
	await _close_vision()
	assert_true(c.input_enabled, "the camera answers again")


func test_garden_mode_does_not_open_under_a_vision() -> void:
	await _start()
	GameState.world["hub_level"] = 5
	var placers: Array = _world.find_children("*", "GardenPlacer", true, false)
	assert_eq(placers.size(), 1)
	await _play_sea()
	_key(JunoHub.ask("garden"), true)
	_key(JunoHub.ACTION, false)
	await get_tree().process_frame
	assert_false(placers[0].is_open)
	await _close_vision()
	if placers[0].is_open:
		placers[0].close()


func test_the_command_view_takes_no_click_under_a_vision() -> void:
	await _start()
	GameState.flags["visions_found"] = ["town", "sea"]
	var so := _so()
	so.cam.view = "command"
	so.crews.on_view(so)
	for k: int in 40:
		await get_tree().process_frame
	so.open_codex("codex")
	await get_tree().process_frame
	var codex := _world.get("codex") as CodexScreen
	codex._watch_vision("sea")
	await _wait(func() -> bool: return VisionPlayer.playing() and VisionPlayer.current.phase == VisionPlayer.Phase.PLAY, 40.0)
	var cmd := _world.get_node_or_null("SphereCommand") as SphereCommand
	assert_not_null(cmd)
	var at: Vector2 = get_viewport().get_visible_rect().size * 0.5
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e)
		if down:
			assert_false(cmd._map_pressed, "the map under the picture is not pressed")
	await _close_vision()
	await _wait(func() -> bool: return codex.is_open, 5.0)
	codex.close_screen()
	so.cam.view = "follow"
	so.crews.on_view(so)


# --- Recorded sounds --------------------------------------------------------------------------------------

func test_recorded_tv_sounds_replace_the_made_ones() -> void:
	await _start()
	var rec := AudioStreamWAV.new()
	rec.mix_rate = 22050
	rec.data = PackedByteArray()
	rec.data.resize(22050)
	assert_null(StorySfx.vision_recording("tv_no_such_sound"), "nothing recorded: the made one plays")
	var had: Dictionary = {}
	for id: String in ["tv_hiss", "tv_bed_sea", "tv_on", "tv_off", "tv_slip"]:
		had[id] = Audio.streams_of(id)
		Audio.override(id, [rec])
	var p: VisionPlayer = await _play_sea()
	assert_true(p._beds.any(func(b: AudioStreamPlayer) -> bool: return b.stream == rec), "the recorded background plays")
	assert_eq(p._beds.size(), 2, "with what is timed to the picture, without the made background")
	assert_eq(p._snow_bed.stream, rec, "and the recorded static")
	await _close_vision()
	for id: String in had:
		if (had[id] as Array).is_empty():
			Audio._sounds.erase(id)
		else:
			Audio.override(id, had[id])


func test_wrens_line_waits_for_the_signal_tower() -> void:
	await _start()
	var wren: Wren = _world.get("wren")
	var had: Dictionary = GameState.flags.duplicate(true)
	GameState.flags.erase("visions_unsaid")
	GameState.flags["signal_tower"] = 0
	if not wren.awake():  # the profile's relay may keep him on the air
		VisionTvs.told(_world, "rime_lake", true)
		assert_eq(GameState.flags["visions_unsaid"], ["rime_lake"], "kept for later")
		VisionTvs.told(_world, "rime_lake", false)
		assert_eq(GameState.flags["visions_unsaid"], ["rime_lake"], "still nobody hears him, and it waits once")
	else:
		pending("the relay is on")
	GameState.flags["signal_tower"] = 1
	VisionTvs.told(_world, "rime_lake", false)
	assert_eq(GameState.flags.get("visions_unsaid", []), [], "said when it is watched again")
	GameState.flags = had


func test_wrens_line_outlives_a_quit_during_the_picture() -> void:
	await _start()
	var wren: Wren = _world.get("wren")
	var t: VisionTvs = _tv()
	GameState.flags.erase("visions_unsaid")
	GameState.flags.erase("visions_found")
	GameState.flags["signal_tower"] = 1
	t.use()
	assert_true(VisionPlayer.playing())
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags))  # the game is left here
	assert_eq(saved["visions_found"], [t.vision_id], "found")
	await _close_vision()
	assert_eq(GameState.flags.get("visions_unsaid", ["never kept"]), [], "said after it")
	GameState.flags = saved
	wren._queue.clear()
	t.use()
	await _close_vision()
	assert_eq(GameState.flags.get("visions_unsaid", ["never kept"]), [], "said when it is watched after Continue")
	assert_eq(VisionTvs.found_ids(), [t.vision_id] as Array[String], "and counted once")
	GameState.flags["visions_unsaid"] = []
