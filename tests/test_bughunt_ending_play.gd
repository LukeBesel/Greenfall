extends GutTest
## [bughunt] Verdance's onward ending played in the real world (scenes/slice.tscn, fresh, no opening
## film): watched to its end, skipped at several moments with real key and pad events, and reached
## in awkward states. After each the world must be the one the film found: Lumi's keys, the HUD,
## the game's camera, the clock running, nothing paused, nothing held.

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary
var _base: Dictionary
var _cam0: Camera3D
var _pos0: Vector3
var _scale0: float
var _planet0: String
var _mood0: String
var _profile0: Dictionary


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
	_cam0 = get_viewport().get_camera_3d()


func after_all() -> void:
	Engine.time_scale = _scale0
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	get_viewport().disable_3d = false
	DevHooks.args = _args
	CradleMode.profile = _profile0  # its beats say the way onward is open: the next test's world would play the film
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


func _stats() -> EndingStats:
	var f: VerdanceEnding = _film()
	return f.get_node_or_null("EndingStats") as EndingStats if f else null


func _credits() -> CreditsRoll:
	for n: Node in _world.get_children():
		if n is CreditsRoll and not n.is_queued_for_deletion():
			return n
	return null


func _card() -> ToBeContinued:
	var f: VerdanceEnding = _film()
	if f:
		for n: Node in f.get_children():
			if n is ToBeContinued and (n as ToBeContinued).is_open:
				return n
	return null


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


## What a player can tell about the world.
func _state() -> Dictionary:
	var p: Patch = _lumi()
	var so: SliceOrbit = _so()
	var sky: SkyDirector = _world.get("sky_director") as SkyDirector
	var marks: int = 0
	for n: Node in VerdanceEnding.guide_marks(_world):
		if n.process_mode == Node.PROCESS_MODE_DISABLED:
			marks += 1
	var subs: Subtitles = Subtitles.current
	return {
		"keys": (p.input as PlayerInput).enabled, "cam_keys": so.cam.input_enabled, "hud": (_world.get("hud") as CanvasLayer).visible,
		"paused": get_tree().paused, "scale": Engine.time_scale, "game_cam": get_viewport().get_camera_3d() == _cam0,
		"view": so.cam.view, "moved": snappedf(p.global_position.distance_to(_pos0), 0.5), "cine_hold": p.cine_hold,
		"film": VerdanceEnding.playing, "finale": BloomFinale.playing, "wrapping": BloomFinale.wrapping_up,
		"toast_hold": Subtitles.film_holds_toasts, "no_3d": get_viewport().disable_3d, "sky_frozen": sky.frozen if sky else false,
		"marks_stopped": marks, "step": VerdanceEnding.step(), "story_busy": StoryScene.busy(_world),
		"screens": str(WalkScreens._open()), "film_node": _film() != null, "lumi_shown": p.is_visible_in_tree(),
		"lumi_runs": p.process_mode != Node.PROCESS_MODE_DISABLED, "music_cine": bool((_world.get("music") as Node).get("_cinematic")) if _world.get("music") else false,
	}


func _reset() -> void:
	Engine.time_scale = 1.0
	GameState.flags.erase(VerdanceEnding.STEP)
	GameState.flags.erase(EndingWatch.CALLED)
	var subs: Subtitles = Subtitles.current
	if subs and is_instance_valid(subs):
		subs.clear()
	var wr: Wren = _world.get("wren") as Wren
	if wr != null and wr.has_method("clear_queue"):
		wr.call("clear_queue")
	await _secs(0.3)


## Through the numbers, the credits and the card with the keys a player would press.
func _through_the_rest(pad: bool = false) -> Array[String]:
	var saw: Array[String] = []
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		# Key guards advance on the screens' own clocks. A real-time
		# sleep can expire before the first frame of a slow transition.
		var numbers := _stats()
		var roll := _credits()
		var card := _card()
		if numbers != null and not numbers._done:
			if not ("stats" in saw):
				saw.append("stats")
				assert_true(get_tree().paused, "the game stands still under the numbers")
			if numbers._t >= EndingStats.READ_S:
				await _key("ui_accept", pad)
		elif roll != null:
			if not ("credits" in saw):
				saw.append("credits")
			if not roll._done and roll._t >= 0.6:  # CreditsRoll._input
				await _key("ui_cancel", pad)
		elif card != null:
			if not ("next" in saw):
				saw.append("next")
			if card._t >= 0.5:  # ToBeContinued._answer
				await _key("ui_cancel", pad)
		elif _film() == null and not VerdanceEnding.playing:
			return saw
		await get_tree().process_frame
	fail_test("The ending still owns the world after 60 seconds. Saw %s" % str(saw))
	return saw


func _same_world(st: Dictionary, what: String) -> void:
	var want: Dictionary = _base.duplicate()
	want["step"] = "done"
	var bad: Dictionary = {}
	for k: String in want:
		if st.get(k) != want[k]:
			bad[k] = [st.get(k), want[k]]
	print("[probe] %s: %s" % [what, "same world" if bad.is_empty() else "DIFFERS %s" % str(bad)])
	assert_true(bad.is_empty(), "%s: the world differs [got, wanted]: %s" % [what, str(bad)])


func test_1_watched_to_the_end() -> void:
	await _reset()
	_base = _state()
	print("[probe] before: %s mouse %d" % [str(_base), Input.mouse_mode])
	assert_true(_base["keys"] and _base["hud"] and not _base["paused"], "play before the film: %s" % str(_base))
	assert_eq(EndingWatch.owed(), "film")
	assert_true(VerdanceEnding.in_yard(_world), "Lumi stands in Landing Yard")
	var t0: int = Time.get_ticks_msec()
	while not VerdanceEnding.playing and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	if not VerdanceEnding.playing:
		var d: HomewardDirector = HomewardDirector.of(_world)
		var wr0: Wren = _world.get("wren") as Wren
		var sb: Subtitles = Subtitles.current
		print("[probe] no film: watch %s owed '%s' tbc %s busy %s queue %s quiet %s wrapping %s wren %s subs %s modal %s overlay %s" % [str(_world.get_node_or_null("EndingWatch")),
			EndingWatch.owed(), str(d.tbc.is_open if d.tbc else null), str(d._busy), str(d._queue), str(d._quiet()), str(BloomFinale.wrapping_up),
			str(wr0.queued() if wr0 else -1), str(sb.is_busy() if sb else false), str(_world.any_modal_open()), str(_so().overlay_open())])
		print("[probe] wren queue %s cooldown %s bar '%s' objective %s" % [str(wr0._queue), str(wr0._cooldown), sb.current_text() if sb else "", str((_world.get("objectives") as Objectives).current().get("id", ""))])
	assert_true(VerdanceEnding.playing, "the world's own watch starts the film in a quiet moment")
	if not VerdanceEnding.playing:
		return
	var during: Dictionary = _state()
	print("[probe] during: %s" % str(during))
	assert_false(during["keys"] or during["hud"], "the film holds the keys and hides the HUD")
	# No screen key opens anything over the film.
	for key: String in ["open_juno", "open_globe", "interact", "glim_scan"]:
		await _key(key)
		await _secs(0.2)
		assert_eq(WalkScreens._open().size(), 0, "%s opens nothing over the film" % key)
		assert_true(VerdanceEnding.playing, "%s does not end the film" % key)
	Engine.time_scale = 6.0
	t0 = Time.get_ticks_msec()
	while VerdanceEnding.playing and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	assert_false(VerdanceEnding.playing, "the film ends by itself")
	assert_eq(VerdanceEnding.step(), "film")
	var saw: Array[String] = await _through_the_rest()
	assert_eq(saw, ["stats", "credits", "next"] as Array[String], "the numbers, the credits and the card, each once")
	var st: Dictionary = _state()
	print("[probe] after watching: %s mouse %d" % [str(st), Input.mouse_mode])
	_same_world(st, "watched")
	var card: Dictionary = (_world.get("objectives") as Objectives).current()
	print("[probe] card after: %s | %s" % [str(card.get("id", "")), str(card.get("text", ""))])
	assert_false(card.is_empty(), "the card shows a next thing after the ending")
	assert_eq(EndingWatch.owed(), "", "nothing more is owed")
	# W moves Lumi again.
	var at: Vector3 = _lumi().global_position
	WalkGoals._send("move_forward", true)
	await _secs(0.8)
	WalkGoals._send("move_forward", false)
	assert_gt(_lumi().global_position.distance_to(at), 0.2, "W moves Lumi after the ending")
	WalkHome._stand(_pos0, _so().bench_position())
	await _secs(0.3)


func _skip_case(name: String, at_s: float, pad: bool, pause_first: bool) -> void:
	await _reset()
	WalkHome._stand(_pos0, _so().bench_position())
	await _secs(0.3)
	var f: VerdanceEnding = VerdanceEnding.play(_world)
	assert_not_null(f, "%s: the film starts" % name)
	if f == null:
		return
	if at_s < 0.0:
		at_s = f._total + at_s
	if at_s <= 0.0:  # the very first frame: the press is taken and must not open the pause menu
		await _key("pause", pad)
		assert_true(VerdanceEnding.playing, "%s: a press in the first second does not skip" % name)
		assert_eq(WalkScreens._open().size(), 0, "%s: and opens no pause menu" % name)
		at_s = 1.2
	Engine.time_scale = 6.0
	var t0: int = Time.get_ticks_msec()
	while is_instance_valid(f) and VerdanceEnding.playing and f._t < at_s and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	if pause_first:
		if pad:
			await _key("ui_accept", pad)
		else:
			await _key("space")
		assert_eq(Engine.time_scale, 0.0, "%s: the film is paused" % name)
		await _secs(0.3)
	var part: String = str(f._part_at(f._t)[0]) if VerdanceEnding.playing else "over"
	await _key("ui_cancel" if pad else "pause", pad)
	await _secs(0.3)
	print("[probe] %s: skip pressed at %.1f s (%s), playing %s, step '%s'" % [name, at_s, part, str(VerdanceEnding.playing), VerdanceEnding.step()])
	assert_false(VerdanceEnding.playing, "%s: the film is over" % name)
	var saw: Array[String] = await _through_the_rest(pad)
	assert_eq(saw, ["stats", "credits", "next"] as Array[String], "%s: the numbers, the credits and the card follow" % name)
	_same_world(_state(), name)


func test_2_skipped_at_any_moment() -> void:
	if _base.is_empty():
		_base = _state()
	await _skip_case("skip first frame", 0.0, false, false)
	await _skip_case("skip in the old yard", 8.0, false, false)
	await _skip_case("skip in space", 28.0, false, false)
	await _skip_case("skip in the last second", -0.6, false, false)
	await _skip_case("skip while paused", 5.0, false, true)
	await _skip_case("pad: paused then B", 4.0, true, true)


## Ticks the world's own watch until it does something or `s` seconds are over.
func _watch(s: float) -> String:
	var ew: EndingWatch = _world.get_node_or_null("EndingWatch") as EndingWatch
	ew.set_process(false)
	var did: String = ""
	var n: int = int(s / 0.5)
	for k: int in n:
		did = ew.tick(0.5)
		if did != "" or VerdanceEnding.playing:
			break
		await get_tree().physics_frame
	return did


func _finish_film(name: String) -> void:
	if not VerdanceEnding.playing:
		return
	Engine.time_scale = 6.0
	var t0: int = Time.get_ticks_msec()
	var f: VerdanceEnding = _film()
	while is_instance_valid(f) and VerdanceEnding.playing and f._t < 2.0 and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	await _key("pause")
	await _through_the_rest()
	print("[probe] %s: after the film %s" % [name, str(_state())])


func test_4a_a_screen_open() -> void:
	if _base.is_empty():
		_base = _state()
	var ew: EndingWatch = _world.get_node_or_null("EndingWatch") as EndingWatch
	for base: String in ["bench", "pause", "map", "codex", "command"]:
		ew.set_process(false)  # only _watch() ticks it: the screen is up before the first look
		GameState.flags[VerdanceEnding.STEP] = "done"
		await WalkScreens._reset()
		var opened: bool = false
		match base:
			"map":
				_so().layers.open_survey()
				await _secs(0.7)
				opened = _so().layers.survey.is_open
			"codex":
				(_world.get("codex") as CodexScreen).open_screen()
				await _secs(0.7)
				opened = bool((_world.get("codex") as CodexScreen).is_open)
			"command":
				_so().set_command_view(true)
				await _secs(0.7)
				opened = _so().cam.view == "command"
			_:
				opened = await WalkScreens._open_base(base)
		var s0: String = WalkScreens._state()
		if not opened:
			print("[probe] screen %s: did not open (%s), not judged" % [base, s0])
			await WalkScreens._reset()
			continue
		await _reset()
		ew._calm = 0.0
		assert_false(VerdanceEnding.playing, "%s: no film before the first look" % base)
		var did: String = "" if get_tree().paused else await _watch(12.0)
		print("[probe] screen %s open (%s): the watch did '%s', film %s" % [base, s0, did, str(VerdanceEnding.playing)])
		if base != "command":
			assert_false(VerdanceEnding.playing, "the film does not start over the %s screen (%s)" % [base, s0])
		if VerdanceEnding.playing:
			await _finish_film("screen " + base)
			var st: Dictionary = _state()
			print("[probe] after a film from the %s: %s" % [base, str(st)])
			assert_true(st["hud"] and not st["paused"] and st["game_cam"] and st["cam_keys"], "after a film from the %s the game is back: %s" % [base, str(st)])
			if base == "command":
				_so().set_command_view(false)
				await _secs(0.5)
				assert_true((_lumi().input as PlayerInput).enabled, "leaving the Command view gives Lumi the keys")
		await WalkScreens._reset()
	WalkHome._stand(_pos0, _so().bench_position())
	await _secs(0.5)
	await _reset()


func test_4b_on_the_sled() -> void:
	if _base.is_empty():
		_base = _state()
	await _reset()
	WalkHome._stand(_pos0, _so().bench_position())
	var sled: HoverSled = OrbitSites.of(_world).sled
	GameState.upgrades[HoverSled.UPGRADE_ID] = 1
	sled.mount()
	await _secs(0.5)
	assert_true(sled.mounted, "Lumi rides the sled")
	var did: String = await _watch(12.0)
	print("[probe] sled: the watch did '%s', film %s" % [did, str(VerdanceEnding.playing)])
	if VerdanceEnding.playing:
		await _finish_film("sled")
		var st: Dictionary = _state()
		assert_true(st["keys"] and st["hud"] and not st["paused"] and st["game_cam"], "after a film on the sled play is back: %s" % str(st))
		assert_true(sled.mounted, "and Lumi still rides")
		var at: Vector3 = _lumi().global_position
		WalkGoals._send("move_forward", true)
		await _secs(0.8)
		WalkGoals._send("move_forward", false)
		assert_gt(_lumi().global_position.distance_to(at), 0.2, "the sled drives after the ending")
	sled.dismount()
	await _secs(0.3)
	assert_false(sled.mounted, "he can get off")
	WalkHome._stand(_pos0, _so().bench_position())
	await _secs(0.3)


## The film looks at the spot where he was when it began. He came home at full speed and slid out of it.
func test_4b2_at_full_speed() -> void:
	if _base.is_empty():
		_base = _state()
	await _reset()
	WalkHome._stand(_pos0, _so().bench_position())
	await _secs(0.3)
	_lumi().sphere_motor.hv = _lumi().forward() * -18.4  # the boost, away from the bench
	var f: VerdanceEnding = VerdanceEnding.play(_world)
	assert_not_null(f)
	if f == null:
		return
	await _secs(1.5)
	assert_lt(_lumi().global_position.distance_to(f._c), 0.5, "Lumi is where the film looks")
	await _finish_film("full speed")
	WalkHome._stand(_pos0, _so().bench_position())
	await _secs(0.3)


func test_4c_carrying_a_bale() -> void:
	if _base.is_empty():
		_base = _state()
	await _reset()
	WalkHome._stand(_pos0, _so().bench_position())
	await _secs(0.3)
	var p: Patch = _lumi()
	var bale: JunkCube = JunkCube.create(BigNum.from_float(10.0), {"fill": 1.0, "lumpy": false, "colors": [Color(0.5, 0.45, 0.4)]})
	_world.add_child(bale)
	bale.global_position = p.global_position + p.forward() * 1.2 + p.up() * 0.5
	p.pick_up(bale)
	await _secs(0.5)
	assert_eq(p.carried.size(), 1, "Lumi carries a bale")
	var did: String = await _watch(12.0)
	print("[probe] bale: the watch did '%s', film %s" % [did, str(VerdanceEnding.playing)])
	if VerdanceEnding.playing:
		await _finish_film("bale")
		var st: Dictionary = _state()
		assert_true(st["keys"] and st["hud"] and not st["paused"] and st["game_cam"], "after a film with a bale play is back: %s" % str(st))
		assert_eq(p.carried.size(), 1, "and the bale is still in his arms")
		assert_true(is_instance_valid(bale) and bale.carried, "the bale is whole")
	while not p.carried.is_empty():
		var c: JunkCube = p.pop_carried_cube()
		if is_instance_valid(c):
			c.queue_free()
	await _secs(0.3)


func test_4d_in_the_rain_and_with_an_event_running() -> void:
	if _base.is_empty():
		_base = _state()
	var ev: WorldEvents = _world.get("events") as WorldEvents
	for id: String in ["rain_shower", "supply_drop"]:
		await _reset()
		WalkHome._stand(_pos0, _so().bench_position())
		await _secs(0.3)
		ev.cancel()
		var ok: bool = ev.start(id, true)
		await _secs(0.5)
		var left0: float = float(ev.active.get("left", -1.0))
		var did: String = await _watch(12.0)
		print("[probe] event %s (started %s, %.0f s left): the watch did '%s', film %s" % [id, str(ok), left0, did, str(VerdanceEnding.playing)])
		if VerdanceEnding.playing:
			var f: VerdanceEnding = _film()
			Engine.time_scale = 6.0
			var t0: int = Time.get_ticks_msec()
			while is_instance_valid(f) and VerdanceEnding.playing and Time.get_ticks_msec() - t0 < 120000:
				await get_tree().process_frame
			Engine.time_scale = 1.0
			var left1: float = float(ev.active.get("left", -1.0))
			print("[probe] event %s: %.0f s left before the film, %.0f s after it (active now: %s)" % [id, left0, left1, str(not ev.active.is_empty())])
			await _through_the_rest()
			var st: Dictionary = _state()
			assert_true(st["keys"] and st["hud"] and not st["paused"] and st["game_cam"], "after a film in %s play is back: %s" % [id, str(st)])
		ev.cancel()


func test_4e_away_from_the_yard() -> void:
	if _base.is_empty():
		_base = _state()
	await _reset()
	var b: Vector3 = _so().bench_position()
	WalkHome._stand(b + WalkHome._north(b) * 120.0, b)
	await _secs(1.0)
	assert_false(VerdanceEnding.in_yard(_world), "Lumi is away from Landing Yard")
	var ew: EndingWatch = _world.get_node_or_null("EndingWatch") as EndingWatch
	ew._away = 0.0
	var did: String = await _watch(8.0)
	print("[probe] away: the watch did '%s' first" % did)
	assert_eq(did, "call", "WREN asks Lumi home once")
	assert_false(VerdanceEnding.playing)
	var subs: Subtitles = Subtitles.current
	if subs and is_instance_valid(subs):
		subs.clear()
	var wr: Wren = _world.get("wren") as Wren
	if wr != null and wr.has_method("clear_queue"):
		wr.call("clear_queue")
	var t0: int = Time.get_ticks_msec()
	while not ew.quiet() and Time.get_ticks_msec() - t0 < 90000:
		await get_tree().process_frame
	ew._away = EndingWatch.AWAY_S - 1.0
	did = await _watch(20.0)
	print("[probe] away: after the wait the watch did '%s', film %s" % [did, str(VerdanceEnding.playing)])
	assert_true(VerdanceEnding.playing, "after the wait the film plays where Lumi stands")
	var f: VerdanceEnding = _film()
	if f:
		var ids: Array = f._parts.map(func(q: Array) -> String: return q[0])
		assert_eq(ids, ["look", "space", "rest"], "without the two yard pictures")
	var here: Vector3 = _lumi().global_position
	await _finish_film("away")
	var st: Dictionary = _state()
	assert_true(st["keys"] and st["hud"] and not st["paused"] and st["game_cam"] and not st["no_3d"], "after the film away from home play is back: %s" % str(st))
	assert_lt(_lumi().global_position.distance_to(here), 1.0, "Lumi stands where he stood")
	WalkHome._stand(_pos0, _so().bench_position())
	await _secs(0.3)


## The world goes away in the middle (Quit to the title): nothing of the film is left behind on the
## statics the next world reads.
func test_9_the_world_freed_in_the_middle() -> void:
	await _reset()
	WalkHome._stand(_pos0, _so().bench_position())
	await _secs(0.3)
	var f: VerdanceEnding = VerdanceEnding.play(_world)
	assert_not_null(f)
	Engine.time_scale = 6.0
	var t0: int = Time.get_ticks_msec()
	while is_instance_valid(f) and f._t < 27.0 and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	assert_true(get_viewport().disable_3d, "in the space part the 3D view is off")
	assert_eq(VerdanceEnding.step(), "", "nothing is marked before the film is over: it plays again on the next load")
	_world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	print("[probe] world freed mid-film: playing %s finale %s wrapping %s toast_hold %s no_3d %s paused %s scale %s" % [str(VerdanceEnding.playing),
		str(BloomFinale.playing), str(BloomFinale.wrapping_up), str(Subtitles.film_holds_toasts), str(get_viewport().disable_3d), str(get_tree().paused), str(Engine.time_scale)])
	assert_false(VerdanceEnding.playing or BloomFinale.playing or BloomFinale.wrapping_up or Subtitles.film_holds_toasts, "no film flag outlives the world")
	assert_false(get_viewport().disable_3d, "the 3D view is back on")
	assert_false(get_tree().paused)
