extends GutTest
## Juno's one button and its pages, and a screen that does not pause the game (the map, the rocket's
## list), which must keep the world's hotkeys to itself: once, other keys did their usual thing underneath, and closing one screen gave Lumi's controls back (and hid
## the mouse) while the other was still up.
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


func _hub() -> JunoHub:
	return JunoHub.of(_world)


func _key(action: String, down: bool) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var e: InputEventKey = ev.duplicate()
			e.keycode = e.physical_keycode  # as a keyboard sends it: ui_cancel matches the key code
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


func _close_all() -> void:
	var so: SliceOrbit = _so()
	_hub().close()
	var cx: CodexScreen = _world.get("codex")
	if cx.is_open:
		cx.close_screen()
	if so.layers.survey.is_open:
		so.layers.survey.close_view()
	if so.sites and so.sites.picker and so.sites.picker.is_open:
		so.sites.picker.close()
	so.cam.view = "follow"
	so.set_input(true)
	for k: int in 4:
		await get_tree().physics_frame


func test_the_world_is_up() -> void:
	assert_not_null(_so(), "the globe slice built")
	assert_not_null(_so().layers.survey, "the map exists")
	assert_true(_world.get("patch") is Patch, "Lumi exists")


func test_one_button_opens_the_map_tab_and_closes_it() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	await _tap(JunoHub.ask("map"))
	assert_true(so.layers.survey.is_open)
	assert_true(_hub()._bar.visible)
	assert_false(((_world.get("patch") as Patch).input as PlayerInput).enabled, "Lumi's controls stay off while the map is open")
	await _tap("open_globe")
	assert_false(so.layers.survey.is_open or _hub()._bar.visible, "the map's own key closes it, tabs and all")
	await _tap("open_globe")
	assert_true(so.layers.survey.is_open, "and opens it")
	await _tap("open_globe")
	await _tap(JunoHub.ask("map"))
	await _tap(JunoHub.ACTION)
	assert_false(so.layers.survey.is_open or _hub()._bar.visible, "the same button closes it")
	assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled)
	assert_eq(JunoHub.inset, 0.0)


func _everything() -> void:
	Glim.set_found(true)
	GameState.flags["songs"] = {"first_cd": true, "found": ["sunbaked"]}


## The tabs that are pages, without those that start something.
func _pages() -> Array:
	return _hub().pages().filter(func(id: String) -> bool: return id not in JunoHub.MODES)


func test_every_page_opens_alone_and_gives_play_back() -> void:
	await _close_all()
	var flags := GameState.flags.duplicate(true)
	_everything()
	var hub := _hub()
	assert_eq(_pages(), ["robots", "goals", "music", "codex", "upgrades", "map"])
	assert_true(hub.open("map"))
	for from: String in _pages():
		for to: String in _pages():
			hub.go(from)
			hub.go(to)
			await get_tree().process_frame
			await get_tree().process_frame
			assert_eq(hub.page, to, "%s then %s" % [from, to])
			for id: String in _pages():
				assert_eq(hub._showing(id), id == to, "%s then %s: %s" % [from, to, id])
			assert_true(hub.is_open and _so().any_screen_open() or to == "robots", to)
	for id: String in _pages():
		hub.go(id)
		await _tap(JunoHub.ACTION)
		assert_false(hub.is_open or _so().any_screen_open() or get_tree().paused, "%s: closed" % id)
		assert_eq(_so().cam.view, "follow", id)
		assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled, "%s: Lumi walks again" % id)
		await _tap(JunoHub.ACTION)
		assert_eq(hub.page, id if id not in ["map", "goals"] else "robots" if id == "goals" else "upgrades", "the button comes back to the last page only it has")
	hub.close()
	GameState.flags = flags
	await get_tree().process_frame


func test_g_opens_and_closes_the_goals() -> void:
	await _close_all()
	var hub := _hub()
	GameState.flags["juno_page"] = "codex"
	await _tap(JunoHub.GOALS)
	assert_eq(hub.page, "goals")
	await _tap(JunoHub.GOALS)
	assert_false(hub.is_open or _so().any_screen_open())
	assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled)
	await _tap(JunoHub.ACTION)
	assert_eq(hub.page, "codex", "Juno's button keeps its own last page")
	await _tap(JunoHub.GOALS)
	assert_eq(hub.page, "goals", "from another page as well")
	await _tap(JunoHub.ACTION)
	assert_false(hub.is_open)


func test_the_map_juno_and_the_goals_lead_straight_to_each_other() -> void:
	await _close_all()
	var hub := _hub()
	var map := _so().layers.survey
	GameState.flags["juno_page"] = "codex"
	await _tap("open_globe")
	assert_true(map.is_open and not hub.is_open)
	await _tap(JunoHub.ACTION)
	assert_eq(hub.page, "codex", "from the map to Juno")
	assert_false(map.is_open)
	await _tap("open_globe")
	assert_eq(hub.page, "map", "and back")
	assert_true(map.is_open)
	await _tap("open_globe")
	assert_false(map.is_open or hub.is_open, "the map's key closes it here too")
	await _tap("open_globe")
	await _tap(JunoHub.GOALS)
	assert_eq(hub.page, "goals", "from the map to the goals")
	assert_false(map.is_open)
	await _tap("open_globe")
	assert_true(map.is_open)
	await _tap(JunoHub.ACTION)
	assert_false(hub.is_open or _so().any_screen_open() or map.is_open)
	assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled)
	map.open_view()
	map._flight_locked = true
	await _tap(JunoHub.ACTION)
	assert_true(map.is_open and not hub.is_open, "a flight on the map stays")
	map._flight_locked = false
	map.close_view()
	await get_tree().process_frame


## The base map opened from the star map gives the star map back when it closes. G closed it too, and the
## star map lay under the goals and then stood there without a pointer.
func test_the_goals_key_leaves_the_star_maps_base_map_alone() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	var m: SystemMap = so.layers.system_map
	if m == null:
		pass_test("no star map on this globe")
		return
	so.set_input(false)
	m.open_map()
	await _wait(0.5)
	m.call("_hand_to_globe")
	await _wait(1.2)
	assert_true(so.layers.survey.is_open and get_tree().paused, "the base map of the star map is up")
	await _tap("open_goals")
	assert_false(_hub().is_open, "G opens nothing over it")
	assert_true(so.layers.survey.is_open, "and it stays")
	assert_false(m.is_open)
	so.layers.survey.close_view()
	await _wait(0.5)
	if m.is_open:
		m.close_map()
	get_tree().paused = false
	await _close_all()


func test_the_lens_and_a_scan_start_from_juno() -> void:
	await _close_all()
	var flags := GameState.flags.duplicate(true)
	_everything()
	var hub := _hub()
	var cam := _so().cam
	hub.open("map")
	hub.go("lens")
	assert_true(cam.lens_view and not hub.is_open)
	await _tap(JunoHub.ACTION)
	assert_false(cam.lens_view or hub.is_open, "Juno's button ends the lens")
	hub.open("lens")
	await _tap("pause")
	assert_false(cam.lens_view or (_world.get("pause_menu") as PauseMenu).is_open, "so does Esc")
	assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled)
	var juno := GlimDirector.of(_world)
	await get_tree().process_frame
	await get_tree().process_frame
	juno._cooldown = 0.0
	var scans := int(GameState.stats.get("glim_scans", 0))
	hub.open("codex")
	hub.go("scan")
	assert_eq(int(GameState.stats.get("glim_scans", 0)), scans + 1)
	assert_false(hub.is_open or _so().any_screen_open())
	GameState.flags = flags
	await get_tree().process_frame


func test_esc_closes_every_page_and_the_tabs_with_it() -> void:
	await _close_all()
	var flags := GameState.flags.duplicate(true)
	_everything()
	for id: String in _pages():
		assert_true(_hub().open(id), id)
		await _tap("pause")
		assert_false(_hub().is_open or _hub()._bar.visible, "%s: Esc" % id)
		assert_false(_so().any_screen_open() or (_world.get("pause_menu") as PauseMenu).is_open, "%s: nothing is left up" % id)
		assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled, id)
	GameState.flags = flags
	await get_tree().process_frame


## The Dell, 25 Dec 2026: "F9 or Esc closes this", but Esc opened the pause menu underneath and the
## speed test's card stayed on top.
func test_esc_closes_only_the_speed_test() -> void:
	await _close_all()
	var menu := _world.get("pause_menu") as PauseMenu
	for step: String in ["card", "running", "between two parts"]:
		var test := PerfBench.new()
		test.process_mode = Node.PROCESS_MODE_ALWAYS
		test._tree = get_tree()
		get_tree().root.add_child(test)
		get_tree().root.move_child(test, 0)  # the test builds the world anew: it stands before it then
		if step == "card":
			test._show_card({"seconds": 60.0, "fps": 60.0, "low1_fps": 50.0, "longest_ms": 20.0, "draw_calls_avg": 1, "draw_calls_max": 2, "video_mem_mb": 1,
				"texture_mem_mb": 1, "quality": "Low", "window": "1x1", "render_scale": 1.0, "renderer": "r", "driver": "d", "gpu": "g", "steps": {}, "seconds_real": 1.0}, "")
		else:
			test._going = true
			test._sampling = step == "running"
		await _tap("pause")
		assert_false(menu.is_open, "%s: the pause menu stays shut" % step)
		if step == "card":
			assert_false(is_instance_valid(test) and not test.is_queued_for_deletion(), "Esc closes the card")
		else:
			assert_true(test._stop, "%s: Esc stops the test" % step)
		if menu.is_open:
			menu.close_menu()
		if is_instance_valid(test):
			test.queue_free()
		await get_tree().process_frame
	await _tap("pause")
	assert_true(menu.is_open, "with no speed test up it opens as always")
	menu.close_menu()
	await _close_all()


func test_numbers_and_triggers_change_the_page() -> void:
	await _close_all()
	var flags := GameState.flags.duplicate(true)
	_everything()
	var hub := _hub()
	hub.open("map")
	var three := Settings._key(KEY_3)
	three.pressed = true
	get_viewport().push_input(three, true)
	assert_eq(hub.page, "music")
	for pull: Array in [[JOY_AXIS_TRIGGER_RIGHT, "codex"], [JOY_AXIS_TRIGGER_LEFT, "music"], [JOY_AXIS_TRIGGER_LEFT, "goals"]]:
		for v: float in [0.6, 0.9, 1.0, 0.0]:
			var m := InputEventJoypadMotion.new()
			m.axis = pull[0]
			m.axis_value = v
			get_viewport().push_input(m, true)
		assert_eq(hub.page, str(pull[1]), "one page for one pull")
	hub.go("goals")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_gte(hub._goals_page._panel.get_global_rect().position.y, JunoHub.inset, "the goals page is under the tabs")
	assert_false(hub._goals().is_visible_in_tree(), "the small card does not show through it")
	hub.go("robots")
	await get_tree().process_frame
	hub.go("upgrades")
	assert_false((_world.get_node("SphereCommand") as SphereCommand).overlay.visible, "nothing of the robots' map stays behind a page that pauses")
	hub.go("robots")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true((_world.get_node("SphereCommand") as SphereCommand).overlay.visible)
	hub.step(-1)
	assert_eq([hub.page, hub._pick], ["robots", "way"], "round the end: a tab that starts something is only marked")
	hub.step(-1)
	assert_eq([hub.page, hub._pick], ["robots", "lens"])
	hub.step(-1)
	hub.step(-1)
	assert_eq([hub.page, hub._pick], ["map", ""], "and the page before those")
	hub.close()
	GameState.flags = flags
	await get_tree().process_frame


## The map's own key works over the robots' map as before, and the tabs then say Map.
func test_the_map_key_over_the_robots_page() -> void:
	await _close_all()
	assert_true(_hub().open("robots"))
	_so().layers.open_survey()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_hub().page, "map")
	assert_eq(_so().cam.view, "follow")
	await _tap(JunoHub.ACTION)
	assert_false(_hub().is_open or _so().any_screen_open())
	assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled)


func test_before_juno_the_button_has_the_goals_the_codex_and_the_map() -> void:
	await _close_all()
	var flags := GameState.flags.duplicate(true)
	var stats := GameState.stats.duplicate(true)
	GameState.flags.erase("songs")
	GameState.flags.erase("glim_found")
	GameState.stats["robots_built"] = 0
	if not Glim.is_found():
		assert_eq(_hub().pages(), ["goals", "codex", "map", "lens", "way"] as Array[String])
		_hub().open("map")
		assert_string_contains(_hub()._title.text, tr("Lumi").to_upper())
		_hub().close()
	GameState.flags = flags
	GameState.stats = stats


func test_the_tabs_fit_every_window_and_language() -> void:
	await _close_all()
	var flags := GameState.flags.duplicate(true)
	_everything()
	YardBuilds.mark_built(CameraBot.ID)
	var hub_level: Variant = GameState.world.get("hub_level", 1)
	GameState.world["hub_level"] = 5
	var hub := _hub()
	var away: Array = JunoHub.PAGES.map(func(p: Array) -> String: return str(p[0])).filter(func(id: String) -> bool: return id not in hub.pages())
	assert_eq(away, ["vehicle", "finish"], "every tab but the sled's and the one for skipping puzzles")
	var pad := Settings.last_input_pad
	var language := TranslationServer.get_locale()
	hub.open("map")
	for code: String in ["en", "de", "es", "fr", "pt_BR", "ja", "zh_CN"]:
		TranslationServer.set_locale(code)
		for on_pad: bool in [false, true]:
			Settings.last_input_pad = on_pad
			hub._refresh()
			hub._tabs["vehicle"].visible = true
			hub._tabs["finish"].visible = true
			hub._fit(853.0 - 24.0)
			await get_tree().process_frame
			assert_lte(hub._bar.get_combined_minimum_size().x, 853.0 - 24.0, "%s, UI scale 1.5" % code)
			assert_almost_eq(hub._bar.get_global_rect().get_center().x, hub._bar.get_viewport_rect().size.x * 0.5, 1.0, "%s: in the middle" % code)
	TranslationServer.set_locale(language)
	Settings.last_input_pad = pad
	GameState.world["hub_level"] = hub_level
	hub.close()
	GameState.flags = flags
	await get_tree().process_frame


func test_the_map_stays_shut_in_a_flight() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	if so.sites == null or so.sites.hop == null:
		pass_test("no rocket on this globe")
		return
	so.sites.hop.flying = true
	so.layers.open_survey()
	assert_false(so.layers.survey.is_open, "no map while the ship flies")
	so.sites.hop.flying = false
	await _close_all()
	_world.set("launching", true)
	so.layers.open_survey()
	assert_false(so.layers.survey.is_open, "nor at the launch home")
	_world.set("launching", false)
	await _close_all()
	so.layers.open_survey()
	assert_true(so.layers.survey.is_open, "on the ground it opens")
	await _close_all()


func test_junos_button_does_nothing_under_the_rocket_list() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	if so.sites == null or so.sites.picker == null:
		pass_test("no rocket list on this globe")
		return
	var cx: CodexScreen = _world.get("codex")
	so.sites.open_rocket()
	await get_tree().physics_frame
	assert_true(so.sites.picker.is_open, "the rocket's list is open")
	await _tap(JunoHub.ask("codex"))
	assert_false(cx.is_open, "the Codex key does not open the Codex on top of the rocket's list")
	await _tap(JunoHub.ask("map"))
	assert_false(so.layers.survey.is_open, "the map key does not open the map on top of the rocket's list")
	await _close_all()


## Lucas, 22 Dec: the map is on Tab, and it says how much of the whole planet is left.
func test_tab_opens_and_shuts_the_map_even_at_the_workbench() -> void:
	await _close_all()
	var so := _so()
	var map := so.layers.survey
	var pilot: Patch = _world.get("patch")
	var spot := pilot.global_position
	pilot.global_position = so.bench_position()
	await get_tree().physics_frame
	assert_true(so.near_bench())
	await _tap("open_globe")
	assert_true(map.is_open, "Tab is the map at the bench too; E is the bench")
	assert_false(_world.upgrades.is_open)
	map._find_btn.grab_focus()  # Tab would move on from a focused button
	var counts := so.globe.site_manager.live_counts()
	assert_string_contains(map._world_left.text, GlobeView._num(counts.y - counts.x))
	assert_string_contains(map._world_pct.text, HUD.fmt_small_pct(100.0 * counts.x / counts.y))
	assert_true(map._world_row.is_visible_in_tree() and map._world_left.is_visible_in_tree())
	await _tap("open_globe")
	assert_false(map.is_open)
	so.open_upgrades()
	if not _world.upgrades.is_open:  # the first use mends the bench
		so.open_upgrades()
	if _world.upgrades.is_open:
		await _tap("open_globe")
		assert_false(_world.upgrades.is_open, "Tab still shuts the workbench")
		assert_false(map.is_open, "and the same press opens nothing else")
	pilot.global_position = spot
	await _close_all()


func test_command_owns_job_shortcuts_and_drops_a_held_brush_on_map_open() -> void:
	await _close_all()
	var so := _so()
	var cmd := _world.get_node("SphereCommand") as SphereCommand
	await _tap(JunoHub.ask("robots"))
	await _tap("open_globe")  # physical Tab, as bound by default
	assert_false(so.layers.survey.is_open, "Tab belongs to the job selector")
	var y := InputEventJoypadButton.new()
	y.button_index = JOY_BUTTON_Y
	for down: bool in [true, false]:
		y.pressed = down
		get_viewport().push_input(y, true)
	assert_false(so.layers.survey.is_open, "Y does not also open the map")
	assert_true(cmd.using_pad)
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.pressed = true
	get_viewport().push_input(a, true)
	assert_eq(cmd._pad_paint, 1)
	assert_true(_hub().go("map"))
	assert_true(so.layers.survey.is_open)
	for k: int in 3:
		await get_tree().process_frame
	assert_eq(cmd._pad_paint, 0, "opening the map ends the held brush")
	assert_false(cmd.overlay.visible)
	var zone_before := cmd.crew.zone_cells().duplicate()
	var erase := InputEventJoypadButton.new()
	erase.button_index = JOY_BUTTON_X
	erase.pressed = true
	cmd._unhandled_input(erase)
	assert_eq(cmd.crew.zone_cells(), zone_before, "no erasing through the map")
	assert_true(_hub().go("robots"))
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(cmd.is_active() and cmd.overlay.visible)
	assert_false(cmd.lumi_input.enabled)
	assert_eq(cmd._pad_paint, 0, "a release swallowed by the map cannot leave a live brush")
	await _tap(JunoHub.ask("robots"))
	assert_true(cmd.lumi_input.enabled)
	await _close_all()


func test_junos_live_receiver_blocks_gameplay_keys_and_releases_the_player() -> void:
	await _close_all()
	var flags := GameState.flags.duplicate(true)
	GameState.flags["songs"] = {"first_cd": true, "found": ["sunbaked"]}
	var picker: TunesPicker = _world.get_node("TunesPicker")
	var player: PlayerInput = (_world.get("patch") as Patch).input
	var so := _so()
	await _tap(JunoHub.ask("music"))
	assert_true(picker.is_open)
	assert_true(so.any_screen_open())
	assert_false(get_tree().paused)
	assert_false(player.enabled)
	assert_false(so.cam.input_enabled)
	var clock := float(_world._t)
	await _tap("lens_view")
	assert_false(so.cam.lens_view)
	assert_true(picker.is_open)
	assert_gt(float(_world._t), clock, "The actual world advances behind the settings")
	assert_false(_world.codex.is_open)
	assert_false(_world.upgrades.is_open)
	assert_eq(so.cam.view, "follow")
	await _tap(JunoHub.ask("music"))
	assert_false(picker.is_open)
	assert_true(player.enabled)
	assert_true(so.cam.input_enabled)
	GameState.flags = flags


func test_receiver_shows_one_juno_and_restores_only_its_own_follower() -> void:
	await _close_all()
	var flags := GameState.flags.duplicate(true)
	var guide := GlimDirector.of(_world)
	Glim.set_found(true)
	guide._spawn(false)
	var picker: TunesPicker = _world.get_node("TunesPicker")
	assert_true(guide.bot.is_visible_in_tree())
	await _tap(JunoHub.ask("music"))
	assert_true(picker.is_open)
	assert_true(picker._hero.is_visible_in_tree())
	assert_true(picker._hero._juno, "the foreground portrait belongs to Juno")
	if DisplayServer.get_name() != "headless":
		assert_true(picker._hero.bot.is_visible_in_tree())
	assert_false(guide.bot.is_visible_in_tree(), "only the close-up is visible")
	guide.refresh()
	assert_false(guide.bot.visible, "refreshing an outfit does not bring back the second model")
	await _tap(JunoHub.ask("music"))
	assert_true(guide.bot.is_visible_in_tree(), "the shoulder companion returns")
	guide.bot.hide()
	picker.open()
	picker.close()
	assert_false(guide.bot.visible, "a companion hidden before opening stays hidden")
	guide.bot.show()
	GameState.flags = flags
	await get_tree().process_frame  # The receiver replaces disc rows with queue_free().


func test_first_cleanup_returns_to_the_same_assignment_after_reading_the_find() -> void:
	await _close_all()
	var book := _world.get("codex") as CodexScreen
	var logbook := _world.get("achievements") as Achievements
	var objectives := _world.get("objectives") as Objectives
	objectives._reveal()  # Skip the opening radio delay in this no-intro fixture.
	logbook._process(1.1)  # settle catch-up entries first
	var seen: Array[String] = []
	var capture := func(line: String, _kind: String) -> void:
		if "The Codex keeps" in line:
			seen.append(line)
	EventBus.toast.connect(capture)
	GameState.add_junk_removed("glass", 1.0)
	logbook._process(1.1)
	EventBus.toast.disconnect(capture)
	assert_eq(seen.size(), 1)
	assert_eq(GameState.flags.get("codex_lesson", ""), "junk:glass")
	var goal := str(objectives.current().get("id", ""))
	assert_ne(goal, "")
	await _tap(JunoHub.ask("codex"))
	assert_true(book.is_open)
	assert_eq(book._d_name.text, tr(str(Codex.entry("junk:glass")["name"])))
	await _tap(JunoHub.ask("codex"))
	assert_false(book.is_open)
	assert_eq(str(objectives.current().get("id", "")), goal)
	assert_true((_world.get("patch") as Patch).input.enabled)


## Lucas, 23 Dec: "boost like sprint for minecraft ... double tap w", with the real key and Lumi's
## own motor. Small steps nudged one after the other at the bench must not set it off.
## The old radio lifts the view to the sky for 5.7 s. E again in that time left the lens view on for good.
func test_a_second_look_at_the_sky_gives_the_view_back() -> void:
	await _close_all()
	var cam: SphereCam = _so().cam
	var eggs: EasterEggs = _world.get("eggs") as EasterEggs
	assert_not_null(eggs, "the home base has its curiosities")
	if eggs == null:
		return
	cam.lens_view = false
	eggs.call("_look_up")
	await get_tree().create_timer(1.5).timeout
	assert_true(cam.lens_view, "the view is up")
	eggs.call("_look_up")
	await get_tree().create_timer(6.5).timeout
	assert_false(cam.lens_view, "and the player has his own view back")
	cam.lens_view = false


func test_double_tap_w_boosts_and_small_steps_do_not() -> void:
	await _close_all()
	var pilot: Patch = _world.get("patch")
	var spot := pilot.global_transform
	pilot.boost_charge.refill()
	await _press_w(0.1)
	await _wait(0.35)
	for k: int in 4:  # nudging along
		await _press_w(0.12)
		assert_false(pilot.input.boost_held(), "step %d" % k)
		await _wait(0.3)
	await _press_w(0.6)
	await _press_w(0.6)
	assert_eq(pilot.boost_charge.charge, 1.0, "two long steps in a row do not boost either")
	await _wait(0.4)
	await _press_w(0.08)
	await _wait(0.08)
	_key("move_forward", true)
	await _wait(0.7)
	assert_true(pilot.input.boost_held(), "the second quick press boosts while it is held")
	assert_lt(pilot.boost_charge.charge, 1.0, "and uses the charge")
	var fast: float = pilot.sphere_motor.hv.length()
	_key("move_forward", false)
	await _wait(0.1)
	assert_false(pilot.input.boost_held(), "letting go ends it")
	await _wait(0.5)
	_key("move_forward", true)
	await _wait(0.7)
	assert_gt(fast, pilot.sphere_motor.hv.length() * 1.5, "faster than a walk")
	_key("move_forward", false)
	pilot.boost_charge.refill()
	pilot.global_transform = spot
	await _close_all()


func _press_w(s: float) -> void:
	_key("move_forward", true)
	await _wait(s)
	_key("move_forward", false)
	await get_tree().physics_frame


func _wait(s: float) -> void:
	for k: int in ceili(s * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func test_a_controller_moves_and_leaves_the_goals_page() -> void:
	await _close_all()
	var hub := _hub()
	hub.open("goals")
	var page := hub._goals_page
	page._left.custom_minimum_size.y = 3000.0
	for i: int in 3:
		await get_tree().process_frame
	assert_eq(get_viewport().gui_get_focus_owner(), page._map, "something has the focus")
	for b: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
		for down: bool in [true, false]:
			var e := InputEventJoypadButton.new()
			e.button_index = b
			e.pressed = down
			get_viewport().push_input(e, true)
	assert_eq(page._scroll.scroll_vertical, GoalsPage.SCROLL_PX, "two down, one up")
	assert_eq(get_viewport().gui_get_focus_owner(), page._map)
	page._left.custom_minimum_size.y = 0.0
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_B
		e.pressed = down
		get_viewport().push_input(e, true)
	assert_false(hub.is_open or page.is_open or get_tree().paused, "B closes it and the game runs on")
	await get_tree().process_frame
