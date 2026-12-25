extends GutTest
## [rush] A player who hammers a key through the moments in which the game changes hands (tools/rusher.gd
## plays whole games that way): the press that opens a list or a machine, a wake, a landing, the first
## half second of a film and of the ending. In the real world (scenes/slice.tscn) with real key and pad
## events. Nothing may be bought, flown or lost that the player did not choose.

var _world: Node3D
var _was_enabled: bool
var _profile0: Dictionary
var _args: Dictionary
var _pos0: Vector3
var _scale0: float
var _planet0: String
var _mood0: String


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_was_enabled = SaveManager.enabled
	_profile0 = CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	_scale0 = Engine.time_scale
	_planet0 = PlanetCfg.current
	_mood0 = Audio.get_music_mood()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	Tunes.st()["first_cd"] = true
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _so().layers == null or HomewardDirector.of(_world) == null or OrbitSites.of(_world) == null \
			or _world.get("objectives") == null or _world.get("hud") == null or bool(_world.get("building"))) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for k: int in 30:
		await get_tree().physics_frame
	WalkHome._bind(_so())
	await WalkHome._wait_world()
	WalkHome._base_state()
	WalkScreens._so = _so()
	WalkScreens._w = _world
	WalkScreens._tree = get_tree()
	WalkScreens._p = _lumi()
	await _secs(1.0)
	_stage()
	_pos0 = _lumi().global_position


func after_all() -> void:
	Engine.time_scale = _scale0
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	get_viewport().disable_3d = false
	DevHooks.args = _args
	CradleMode.profile = _profile0
	SaveManager.enabled = _was_enabled
	GameState.new_game()
	PlanetCfg.current = _planet0
	Audio.set_music_mood(_mood0)


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _lumi() -> Patch:
	return _world.get("patch") as Patch


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


## A save that has earned the ending: 15% clean, WREN's exit lines said (tools/ending_shots.gd).
func _stage() -> void:
	WalkPlanets._stage_clean(_so(), 0.15)
	Homeward.store_current(Homeward.hud_fraction(false))
	Homeward.mark_beat(StoryArc.exit_beat(0))
	GameState.flags.erase(VerdanceEnding.STEP)


func _film() -> VerdanceEnding:
	return _world.get_node_or_null("VerdanceEnding") as VerdanceEnding


func _key(action: String, pad: bool = false) -> void:
	var keys: Dictionary = {"ui_accept": KEY_ENTER, "ui_cancel": KEY_ESCAPE, "pause": KEY_ESCAPE, "space": KEY_SPACE}
	var pads: Dictionary = {"ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B, "pause": JOY_BUTTON_START}
	if not keys.has(action):
		if pad:
			await WalkScreens._pad_tap(action)
		else:
			await WalkScreens._tap(action)
		return
	await get_tree().physics_frame
	for down: bool in [true, false]:
		var e: InputEvent
		if pad:
			var b := InputEventJoypadButton.new()
			b.button_index = pads[action]
			b.device = 0
			b.pressed = down
			b.pressure = 1.0 if down else 0.0
			e = b
		else:
			var k := InputEventKey.new()
			k.keycode = keys[action]
			k.physical_keycode = keys[action]
			k.pressed = down
			e = k
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _secs(0.1)


## `n` quick presses of one button, `gap` seconds apart, as a hurried thumb gives them.
func _mash(action: String, pad: bool, n: int = 4, gap: float = 0.06) -> void:
	var ev: InputEvent = null
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventJoypadButton if pad else e is InputEventKey:
			ev = e
			break
	for i: int in n:
		for down: bool in [true, false]:
			var e: InputEvent = ev.duplicate()
			e.set("pressed", down)
			if pad:
				e.device = 0
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			await _secs(gap)


func _put(at: Vector3, off: float = 1.6) -> void:
	var up: Vector3 = at.normalized()
	var side: Vector3 = (_pos0 - at).slide(up).normalized()
	WalkOpening._p = _lumi()
	WalkOpening._so = _so()
	WalkOpening._w = _world
	WalkOpening._stand(at + side * off, at)
	await _secs(0.4)


func _calm_down() -> void:
	for i: int in 8:
		if WalkScreens._open().is_empty() and (_lumi().input as PlayerInput).enabled:
			break
		await _key("ui_cancel")
		await _secs(0.3)
	await _secs(0.3)


func _wallet() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


func test_hammering_the_bench_open_buys_nothing() -> void:
	for spot: String in ["bench", "bay"]:
		for pad: bool in [false, true]:
			GameState.currencies["cubes"] = BigNum.from_float(5.0e6)
			GameState.currencies["parts"] = BigNum.from_float(5000.0)
			var bay: BotBay = BotBay.of(_world, BotBay.HOME)
			await _put(_world.call("bench_pos") if spot == "bench" else bay.stand_point(), 1.6 if spot == "bench" else 0.1)
			var before: Vector2 = _wallet()
			await _mash("interact", pad)
			await _secs(0.3)
			print("[probe] %s pad %s: prompt '%s', open %s, wallet %s -> %s" % [spot, pad, _lumi().prompt, str(WalkScreens._open()), before, _wallet()])
			assert_true(_wallet().x >= before.x and _wallet().y >= before.y, "%s, %s: hammering the opening key spent nothing" % [spot, "pad" if pad else "keys"])
			await _calm_down()


func test_hammering_at_the_rocket_does_not_fly() -> void:
	GameState.orbit["rocket_owned"] = true
	_so().sites._sync_rocket()
	for pad: bool in [false, true]:
		await WalkTravel._stand_at_rocket(_so())
		await _secs(0.4)
		var ask: String = (_world.get("interactables") as Interactables).prompt(_lumi().global_position)
		await _mash("interact", pad)
		await _secs(0.2)
		print("[probe] rocket pad %s: asked '%s', open %s, flying %s" % [pad, ask, str(WalkScreens._open()), _so().sites.hop.flying])
		assert_false(_so().sites.hop.flying, "%s: the presses that open the list do not pick a place to fly to" % ("pad" if pad else "keys"))
		while _so().sites.hop.flying:
			await get_tree().process_frame
		await _calm_down()


func test_keys_held_into_the_film_do_not_stay_down() -> void:
	WalkHome._bind(_so())
	await _put(_world.call("bench_pos"), 6.0)
	var at: Vector3 = _lumi().global_position
	Input.action_press("move_forward")
	Input.action_press("scoop")
	await _secs(0.2)
	var film: VerdanceEnding = VerdanceEnding.play(_world)
	assert_not_null(film)
	at = _lumi().global_position
	await _mash("interact", false, 3)
	await _secs(0.6)
	assert_lt(_lumi().global_position.distance_to(at), 1.0, "Lumi stands still in the film with W held")
	assert_eq(WalkScreens._open(), [] as Array[String], "no screen opened under the film")
	Input.action_release("move_forward")
	Input.action_release("scoop")
	assert_true(VerdanceEnding.playing, "E does not end the film")
	film._t = film._total
	await _secs(0.3)
	# Hammered all the way through: every part is still seen for a moment, and the game comes back.
	var t0: int = Time.get_ticks_msec()
	while not VerdanceEnding.onward_done() and Time.get_ticks_msec() - t0 < 60000:
		await _mash("ui_accept", false, 1)
	print("[probe] numbers, credits and card hammered away in %.1f s, open %s" % [(Time.get_ticks_msec() - t0) / 1000.0, str(WalkScreens._open())])
	assert_true(VerdanceEnding.onward_done())
	await _calm_down()
	assert_true((_lumi().input as PlayerInput).enabled and not get_tree().paused)


func test_the_ending_waits_for_an_open_screen() -> void:
	GameState.flags.erase(VerdanceEnding.STEP)
	await _put(_world.call("bench_pos"))
	var watch: EndingWatch = _world.get_node("EndingWatch") as EndingWatch
	watch._calm = EndingWatch.CALM_S - 0.05  # the film starts at its next look
	await _mash("interact", false, 1, 0.02)
	var open: Array[String] = WalkScreens._open()
	assert_false(open.is_empty(), "E opened a screen in the last moment before the film")
	await _secs(2.0)
	assert_false(VerdanceEnding.playing, "the film does not start over %s" % str(open))
	await _calm_down()
	assert_true((_lumi().input as PlayerInput).enabled and not get_tree().paused)
