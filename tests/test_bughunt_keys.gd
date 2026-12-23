extends GutTest
## Bug hunt, third pass: the short key list (J, G, Tab) and Juno's tabs, with real key, mouse and
## controller events on the real world (scenes/slice.tscn, fresh, no film).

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
	await _ticks(30)
	var gut_layer := get_tree().root.get_node_or_null("GutRunner/GutLayer") as CanvasLayer
	if gut_layer:
		gut_layer.visible = false  # the test runner's own window lies over the right half of the tabs


func after_all() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	Settings.reset_bindings()
	GameState.new_game()


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _hub() -> JunoHub:
	return JunoHub.of(_world)


func _lumi() -> Patch:
	return _world.get("patch") as Patch


func _input_on() -> bool:
	return (_lumi().input as PlayerInput).enabled


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _key(action: String, down: bool, echo: bool = false) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var e: InputEventKey = ev.duplicate()
			e.keycode = e.physical_keycode
			e.pressed = down
			e.echo = echo
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			return
	fail_test("no key bound to %s" % action)


func _tap(action: String) -> void:
	await get_tree().physics_frame
	_key(action, true)
	await _ticks(6)
	_key(action, false)
	await _ticks(6)


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _ticks(4)


func _pull(axis: JoyAxis) -> void:
	for v: float in [1.0, 0.0]:
		var m := InputEventJoypadMotion.new()
		m.axis = axis
		m.axis_value = v
		Input.parse_input_event(m)
		Input.flush_buffered_events()
		await _ticks(4)


## A real left click in the middle of a control.
func _click(c: Control) -> void:
	var at: Vector2 = c.get_global_transform_with_canvas() * (c.size * 0.5)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	get_viewport().push_input(move, true)
	await get_tree().process_frame
	var over := get_viewport().gui_get_hovered_control()
	if over != c:
		gut.p("click on %s lands on %s (mouse mode %d)" % [c.name, str(over.get_path()) if over else "nothing", Input.mouse_mode])
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		get_viewport().push_input(e, true)
	await _ticks(4)


func _close_all() -> void:
	var so: SliceOrbit = _so()
	Settings.last_input_pad = false
	_hub().close()
	var pm: PauseMenu = _world.get("pause_menu")
	if pm.is_open:
		pm.close_menu()
	var cx: CodexScreen = _world.get("codex")
	if cx.is_open:
		cx.close_screen()
	if so.layers.survey.is_open:
		so.layers.survey.close_view()
	so.cam.lens_view = false
	so.cam.view = "follow"
	get_tree().paused = false
	so.set_input(true)
	await _ticks(4)


func _everything() -> void:
	Glim.set_found(true)
	GameState.flags["songs"] = {"first_cd": true, "found": ["sunbaked"]}


func _nothing_up(why: String) -> void:
	assert_false(_hub().is_open or _hub()._bar.visible, "%s: Juno is shut" % why)
	assert_false(_so().any_screen_open(), "%s: no screen is left up" % why)
	assert_false(get_tree().paused, "%s: the game runs" % why)
	assert_true(_input_on(), "%s: Lumi has his controls" % why)
	assert_eq(JunoHub.inset, 0.0, why)
	assert_false(_hub()._shade.visible, "%s: the goals' shade is gone" % why)
	assert_false((_hub()._goals() as GoalsPanel).expanded, "%s: the goal card is small again" % why)
	assert_true((_hub()._goals() as GoalsPanel).is_visible_in_tree(), "%s: the goal card still shows" % why)


# --- J, G and Tab together, held, and over each other ------------------------------------------------

func test_j_g_and_tab_in_one_frame_leave_one_screen_and_close_cleanly() -> void:
	await _close_all()
	_everything()
	for order: Array in [["open_juno", "open_goals", "open_globe"], ["open_globe", "open_goals", "open_juno"],
			["open_goals", "open_globe", "open_juno"], ["open_goals", "open_juno", "open_globe"]]:
		await get_tree().physics_frame
		for a: String in order:
			_key(a, true)
		await _ticks(6)
		for a: String in order:
			_key(a, false)
		await _ticks(6)
		var up := 0
		for id: String in ["map", "robots", "goals", "music", "codex", "upgrades"]:
			if _hub()._showing(id):
				up += 1
		assert_lte(up, 1, "%s: at most one page shows" % str(order))
		assert_eq(_hub().is_open, _hub()._bar.visible, str(order))
		# Whatever is up, Juno's button, then Esc, gets back to play.
		for k: int in 3:
			if _hub().is_open or _so().any_screen_open():
				await _tap("open_juno")
		if _so().cam.lens_view:
			await _tap("open_juno")
		_nothing_up(str(order))
		assert_eq(_so().cam.view, "follow", str(order))


func test_j_held_does_not_flicker() -> void:
	await _close_all()
	_everything()
	await get_tree().physics_frame
	_key("open_juno", true)
	await _ticks(3)
	assert_true(_hub().is_open)
	var page := _hub().page
	for k: int in 12:
		_key("open_juno", true, true)  # the keyboard's repeat
		await _ticks(2)
		assert_true(_hub().is_open and _hub().page == page, "held: Juno stays up")
	_key("open_juno", false)
	await _ticks(4)
	assert_true(_hub().is_open)
	await _tap("open_juno")
	_nothing_up("J held")
	for a: String in ["open_goals", "open_globe"]:
		_key(a, true)
		await _ticks(3)
		for k: int in 8:
			_key(a, true, true)
			await _ticks(2)
		_key(a, false)
		await _ticks(4)
		assert_true(_so().any_screen_open(), "%s held: its screen stays up" % a)
		await _tap(a)
		_nothing_up(a + " held")


# --- The tabs with the mouse ----------------------------------------------------------------------------

func test_every_tab_answers_a_click() -> void:
	await _close_all()
	_everything()
	var hub := _hub()
	for id: String in ["goals", "codex", "music", "upgrades", "map", "robots"]:
		assert_true(hub.open("map" if id != "map" else "codex"), id)
		await _ticks(3)
		await _click(hub._tabs[id])
		assert_eq(hub.page, id, "a click on the %s tab opens it" % id)
		await _tap("open_juno")
		_nothing_up("click " + id)


func test_a_scan_from_each_page_runs_once_and_gives_play_back() -> void:
	await _close_all()
	_everything()
	var hub := _hub()
	var juno := GlimDirector.of(_world)
	for from: String in ["goals", "codex", "music", "upgrades", "map", "robots"]:
		juno._cooldown = 0.0
		var scans := int(GameState.stats.get("glim_scans", 0))
		assert_true(hub.open(from), from)
		await _ticks(3)
		await _click(hub._tabs["scan"])
		await _ticks(6)
		assert_eq(int(GameState.stats.get("glim_scans", 0)), scans + 1, "from %s: one scan" % from)
		_nothing_up("scan from " + from)
		assert_eq(_so().cam.view, "follow", from)
		assert_false(_so().cam.lens_view, from)


func test_the_lens_from_each_page_and_back() -> void:
	await _close_all()
	_everything()
	var hub := _hub()
	for from: String in ["goals", "codex", "music", "upgrades", "map", "robots"]:
		assert_true(hub.open(from), from)
		await _ticks(3)
		await _click(hub._tabs["lens"])
		await _ticks(6)
		assert_true(_so().cam.lens_view, "from %s: the lens is on" % from)
		assert_eq(_so().cam.view, "follow", "from %s: behind Lumi, not over the yard" % from)
		_nothing_up("lens from " + from)
		await _tap("open_juno")
		assert_false(_so().cam.lens_view, "from %s: Juno's button ends the lens" % from)
		_nothing_up("lens ended, from " + from)


# --- Other screens ----------------------------------------------------------------------------------------

func test_j_g_and_tab_do_nothing_under_the_pause_menu() -> void:
	await _close_all()
	_everything()
	var pm: PauseMenu = _world.get("pause_menu")
	await _tap("pause")
	assert_true(pm.is_open)
	for a: String in ["open_juno", "open_goals", "open_globe"]:
		await _tap(a)
		assert_true(pm.is_open, "%s: the pause menu stays" % a)
		assert_false(_hub().is_open or _so().layers.survey.is_open or (_hub()._goals() as GoalsPanel).expanded, "%s opens nothing over it" % a)
	await _tap("pause")
	assert_false(pm.is_open)
	await _ticks(10)
	_nothing_up("after the pause menu")


func test_the_goals_over_the_tv_keep_lumi_still() -> void:
	await _close_all()
	_everything()
	var eggs := _world.get("eggs") as EasterEggs
	var node := Node3D.new()
	_world.add_child(node)
	node.global_position = _lumi().global_position
	for kind: String in ["_tune_tv", "_peek_stars"]:
		for opener: String in ["open_goals", "scan", "lens"]:
			eggs.call(kind, {"node": node, "id": "test"})
			await _ticks(50)
			assert_false(_input_on(), "%s takes the keys" % kind)
			if opener == "open_goals":
				await _tap(opener)
				await _tap(opener)
			else:
				GlimDirector.of(_world)._cooldown = 0.0
				await _tap("open_juno")
				if _hub().is_open and _hub()._tabs[opener].visible:
					await _click(_hub()._tabs[opener])
				if opener == "lens":
					assert_false("lens" in _hub().pages(), "%s: no Lens tab over the picture" % kind)
				await _tap("open_juno") if _hub().is_open else await _ticks(1)
			assert_false(_hub().is_open, "%s then %s: Juno is shut again" % [kind, opener])
			var view: Variant = eggs.get("_tv" if kind == "_tune_tv" else "_peek")
			assert_true(is_instance_valid(view), "%s is still up after %s" % [kind, opener])
			assert_false(_so().cam.lens_view, "%s then %s: no lens behind the picture" % [kind, opener])
			var a := _lumi().global_position
			_key("move_forward", true)
			await _ticks(40)
			_key("move_forward", false)
			assert_lt(a.distance_to(_lumi().global_position), 0.1, "%s then %s: Lumi stands still" % [kind, opener])
			if is_instance_valid(view):
				view.call("close")
			var t0 := Time.get_ticks_msec()
			while is_instance_valid(view) and Time.get_ticks_msec() - t0 < 8000:
				await get_tree().process_frame
			await _ticks(4)
			_so().cam.lens_view = false
			assert_true(_input_on(), "%s gives the keys back" % kind)
	node.queue_free()


func test_g_does_nothing_during_a_film() -> void:
	await _close_all()
	_everything()
	var cc: CoreCharge = _world.get("core_charge")
	cc.call("_play", 25)
	await get_tree().create_timer(1.0).timeout
	for a: String in ["open_goals", "open_juno"]:
		await _tap(a)
		assert_false(_hub().is_open or (_hub()._goals() as GoalsPanel).expanded, "%s opens nothing over the film" % a)
	await _tap("pause")
	var t0: int = Time.get_ticks_msec()
	while bool(cc.get("_busy")) and Time.get_ticks_msec() - t0 < 40000:
		await get_tree().process_frame
	await get_tree().create_timer(1.5).timeout
	assert_true((_world.get("hud") as CanvasLayer).visible)
	_nothing_up("after the film")


# --- A controller ------------------------------------------------------------------------------------------

func test_a_controller_opens_juno_turns_the_pages_and_closes() -> void:
	await _close_all()
	_everything()
	var hub := _hub()
	await _pad(JOY_BUTTON_BACK)
	assert_true(hub.is_open, "View opens Juno")
	var seen: Array[String] = [hub.page]
	for k: int in 8:
		await _pull(JOY_AXIS_TRIGGER_RIGHT)
		if hub.page not in seen:
			seen.append(hub.page)
	seen.sort()
	assert_eq(seen, ["codex", "goals", "map", "music", "robots", "upgrades"] as Array[String], "RT reaches every page")
	await _pad(JOY_BUTTON_BACK)
	_nothing_up("View again")
	await _pad(JOY_BUTTON_Y)
	assert_true(_so().layers.survey.is_open, "Y opens the map")
	await _pad(JOY_BUTTON_Y)
	_nothing_up("Y again")
	Settings.last_input_pad = false


## The hint says "Press View and choose Scan", and Call vehicle has no other way in away from the yard.
func test_a_controller_can_choose_scan_lens_and_call_vehicle() -> void:
	await _close_all()
	_everything()
	var hub := _hub()
	var juno := GlimDirector.of(_world)
	var upgrades := GameState.upgrades.duplicate(true)
	GameState.upgrades[HoverSled.UPGRADE_ID] = 1
	await get_tree().create_timer(1.8).timeout
	var wants: Array[String] = ["scan", "lens"]
	var sled: HoverSled = _so().sites.sled
	var parked := sled.global_position
	sled.global_position = _lumi().global_position + _lumi().global_basis.z * 60.0  # left behind
	if SledCall.usable(_world):
		wants.append("vehicle")
	else:
		gut.p("the sled cannot be called here: %s" % SledCall.of(_world).reason())
	for want: String in wants:
		juno._cooldown = 0.0
		var scans := int(GameState.stats.get("glim_scans", 0))
		await _pad(JOY_BUTTON_BACK)
		assert_true(hub.is_open, "View opens Juno")
		var page := hub.page
		for k: int in JunoHub.PAGES.size():
			if hub._pick == want:
				break
			await _pull(JOY_AXIS_TRIGGER_LEFT)
		assert_eq(hub._pick, want, "a trigger reaches the %s tab" % want)
		assert_true(hub.is_open and hub._showing(hub.page), "%s: marked only, a page is still up (%s)" % [want, page])
		assert_eq(int(GameState.stats.get("glim_scans", 0)), scans, "%s: nothing starts before A" % want)
		assert_false(_so().cam.lens_view, want)
		await _pad(JOY_BUTTON_A)
		match want:
			"scan":
				assert_eq(int(GameState.stats.get("glim_scans", 0)), scans + 1, "A starts one scan")
			"lens":
				assert_true(_so().cam.lens_view, "A starts the lens")
				await _pad(JOY_BUTTON_BACK)
				assert_false(_so().cam.lens_view, "View ends it")
			"vehicle":
				assert_true(SledCall.of(_world).flying or not SledCall.usable(_world), "A calls the sled")
		_nothing_up("pad " + want)
	# A marked tab is dropped by going on to a page, and A is then the page's own again.
	await _pad(JOY_BUTTON_BACK)
	for k: int in JunoHub.PAGES.size():
		if hub._pick != "":
			break
		await _pull(JOY_AXIS_TRIGGER_LEFT)
	for k: int in JunoHub.PAGES.size():
		if hub._pick == "":
			break
		await _pull(JOY_AXIS_TRIGGER_LEFT)
	assert_true(hub.is_open and hub._pick == "" and hub._showing(hub.page), "on to a page: %s" % hub.page)
	await _pad(JOY_BUTTON_BACK)
	_nothing_up("pad, after a marked tab")
	GameState.upgrades = upgrades
	sled.global_position = parked
	Settings.last_input_pad = false


# --- What the button remembers --------------------------------------------------------------------------

func test_a_remembered_page_that_is_gone_falls_back() -> void:
	await _close_all()
	var flags := GameState.flags.duplicate(true)
	var stats := GameState.stats.duplicate(true)
	for bad: Variant in ["upgrades", "music", "vehicle", "garden", "photo", "nonsense", 7, null, ["codex"]]:
		GameState.flags.erase("songs")
		Glim.set_found(false)
		GameState.stats["robots_built"] = 0
		GameState.flags["juno_page"] = bad
		await _tap("open_juno")
		assert_true(_hub().is_open, "page %s remembered from an older save: Juno still opens" % str(bad))
		assert_true(_hub().page in ["goals", "codex", "map"], "on a page there is (%s)" % _hub().page)
		await _tap("open_juno")
		_nothing_up("remembered " + str(bad))
	GameState.flags = flags
	GameState.stats = stats
