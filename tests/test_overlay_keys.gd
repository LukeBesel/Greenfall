extends GutTest
## A screen that does not pause the game (the map on M, the rocket's list) must keep the world's
## hotkeys to itself: with one of them open, the Codex key, the workbench key and the Command view
## key did their usual thing underneath, and closing one screen gave Lumi's controls back (and hid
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


func _close_all() -> void:
	var so: SliceOrbit = _so()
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


func test_codex_key_does_nothing_under_the_map() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	var cx: CodexScreen = _world.get("codex")
	await _tap("open_globe")
	assert_true(so.layers.survey.is_open, "M opens the map")
	await _tap("open_codex")
	assert_false(cx.is_open, "the Codex key does not open the Codex on top of the map")
	assert_true(so.layers.survey.is_open, "the map is still open")
	var input: PlayerInput = (_world.get("patch") as Patch).input as PlayerInput
	assert_false(input.enabled, "Lumi's controls stay off while the map is open")
	await _close_all()


func test_command_view_key_does_nothing_under_the_map() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	await _tap("open_globe")
	assert_true(so.layers.survey.is_open, "M opens the map")
	await _tap("open_command")
	assert_eq(so.cam.view, "follow", "the Command view key does not switch the camera under the map")
	await _close_all()


func test_codex_key_does_nothing_under_the_rocket_list() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	if so.sites == null or so.sites.picker == null:
		pass_test("no rocket list on this globe")
		return
	var cx: CodexScreen = _world.get("codex")
	so.sites.open_rocket()
	await get_tree().physics_frame
	assert_true(so.sites.picker.is_open, "the rocket's list is open")
	await _tap("open_codex")
	assert_false(cx.is_open, "the Codex key does not open the Codex on top of the rocket's list")
	await _tap("open_globe")
	assert_false(so.layers.survey.is_open, "the map key does not open the map on top of the rocket's list")
	await _close_all()


func test_the_keys_still_work_in_play() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	var cx: CodexScreen = _world.get("codex")
	await _tap("open_codex")
	assert_true(cx.is_open, "the Codex key opens the Codex in play")
	await _tap("open_codex")
	assert_false(cx.is_open, "and closes it")
	await _tap("open_command")
	assert_eq(so.cam.view, "command", "the Command view key switches the camera in play")
	await _tap("open_command")
	assert_eq(so.cam.view, "follow", "and back")
	await _close_all()


func test_tab_shows_the_progress_globe_and_play_goes_on() -> void:
	await _close_all()
	var so := _so()
	var pilot: Patch = _world.get("patch")
	var spot := pilot.global_position
	var panel := (_world.get("hud") as HUD).progress
	pilot.global_position = spot + (so.globe.grid.centers[0] - spot.normalized()).slide(spot.normalized()).normalized() * 12.0
	assert_false(so.near_bench())
	await _tap("open_upgrades")
	assert_true(panel.is_open, "a tap opens it")
	assert_false(so.any_screen_open(), "it is not a screen: nothing stops")
	assert_true(pilot.input.enabled and not get_tree().paused)
	assert_false(_world.upgrades.is_open)
	var t0 := Time.get_ticks_msec()
	while not panel.sheet.ready() and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	assert_true(panel.sheet.ready(), "the globe's pictures arrive")
	gut.p("full count on its thread: %.0f ms" % (panel.sheet.last_us / 1000.0))
	# The same numbers as the map on M.
	so.layers.survey._refresh_progress()
	assert_string_contains(so.layers.survey._pct.text, str(so.layers.survey.reading().area.pct))
	assert_eq((panel._rows[0].value as Label).text, so.layers.survey._pct.text)
	assert_string_contains(so.layers.survey._areas_lbl.text, str(so.layers.survey.reading().planet.pct))
	assert_string_contains((panel._rows[1].value as Label).text, str(so.layers.survey.reading().planet.pct))
	# Cleaning a hex lights it.
	var cells := so.globe.cells
	var shell := so.layers.survey.shell
	var cell := -1
	for c: int in so.globe.site_manager.regions[0]:
		if cells.is_dirty(c) and not (cells.flags[c] & SphereCells.F_HUB):
			cell = c
			break
	var before := panel.sheet.share_of(shell.owner_of(cell))
	assert_almost_eq(before.b, 1.0, 0.5, "the start area counts")
	assert_gt(before.g, 0.0, "and is the area Lumi is in")
	var junk := cells.junk[cell]
	cells.junk[cell] = 0.0
	cells.cell_changed.emit(cell)
	panel.sheet.sync()
	assert_gt(panel.sheet.share_of(shell.owner_of(cell)).r, before.r)
	cells.junk[cell] = junk
	cells.cell_changed.emit(cell)
	panel.sheet.sync()
	await _tap("open_upgrades")
	assert_false(panel.is_open, "a second tap shuts it")
	assert_false(cells.cell_changed.is_connected(panel.sheet._on_cell), "shut, it follows nothing")
	await get_tree().physics_frame
	_key("open_upgrades", true)
	await get_tree().create_timer(0.7).timeout
	assert_true(panel.is_open, "held, it stays")
	_key("open_upgrades", false)
	await get_tree().create_timer(0.2).timeout
	assert_false(panel.is_open, "let go, it shuts")
	await _tap("open_upgrades")
	assert_true(panel.is_open)
	await _tap("open_globe")
	assert_false(panel.is_open, "a full screen takes over")
	await _close_all()
	await _tap("open_upgrades")
	await _tap("open_command")
	assert_false(panel.is_open, "so does the Command view")
	await _close_all()
	pilot.global_position = spot


func test_command_owns_job_shortcuts_and_drops_a_held_brush_on_map_open() -> void:
	await _close_all()
	var so := _so()
	var cmd := _world.get_node("SphereCommand") as SphereCommand
	await _tap("open_command")
	GameState.flags.erase("bench_hint_seen")
	await _tap("open_upgrades")  # physical Tab, as bound by default
	assert_false(GameState.flags.get("bench_hint_seen", false), "Tab belongs to the job selector")
	var y := InputEventJoypadButton.new()
	y.button_index = JOY_BUTTON_Y
	for down: bool in [true, false]:
		y.pressed = down
		get_viewport().push_input(y, true)
	assert_false(GameState.flags.get("bench_hint_seen", false), "Y does not also ask for a workbench")
	assert_true(cmd.using_pad)
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.pressed = true
	get_viewport().push_input(a, true)
	assert_eq(cmd._pad_paint, 1)
	await _tap("open_globe")
	assert_true(so.layers.survey.is_open)
	assert_eq(cmd._pad_paint, 0, "opening the map ends the held brush")
	assert_false(cmd.overlay.visible)
	var zone_before := cmd.crew.zone_cells().duplicate()
	var erase := InputEventJoypadButton.new()
	erase.button_index = JOY_BUTTON_X
	erase.pressed = true
	cmd._unhandled_input(erase)
	assert_eq(cmd.crew.zone_cells(), zone_before, "no erasing through the map")
	so.layers.survey.close_view()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(cmd.is_active() and cmd.overlay.visible)
	assert_false(cmd.lumi_input.enabled)
	assert_eq(cmd._pad_paint, 0, "a release swallowed by the map cannot leave a live brush")
	await _tap("open_command")
	assert_true(cmd.lumi_input.enabled)
	await _close_all()


func test_junos_live_receiver_blocks_gameplay_keys_and_releases_the_player() -> void:
	await _close_all()
	var flags := GameState.flags.duplicate(true)
	GameState.flags["songs"] = {"first_cd": true, "found": ["sunbaked"]}
	var picker: TunesPicker = _world.get_node("TunesPicker")
	var player: PlayerInput = (_world.get("patch") as Patch).input
	var so := _so()
	await _tap("open_radio")
	assert_true(picker.is_open)
	assert_true(so.any_screen_open())
	assert_false(get_tree().paused)
	assert_false(player.enabled)
	assert_false(so.cam.input_enabled)
	var clock := float(_world._t)
	await _tap("open_codex")
	await _tap("open_command")
	await _tap("open_upgrades")
	assert_true(picker.is_open)
	assert_gt(float(_world._t), clock, "The actual world advances behind the settings")
	assert_false(_world.codex.is_open)
	assert_false(_world.upgrades.is_open)
	assert_eq(so.cam.view, "follow")
	await _tap("open_radio")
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
	await _tap("open_radio")
	assert_true(picker.is_open)
	assert_true(picker._hero.is_visible_in_tree())
	assert_true(picker._hero._juno, "the foreground portrait belongs to Juno")
	if DisplayServer.get_name() != "headless":
		assert_true(picker._hero.bot.is_visible_in_tree())
	assert_false(guide.bot.is_visible_in_tree(), "only the close-up is visible")
	guide.refresh()
	assert_false(guide.bot.visible, "refreshing an outfit does not bring back the second model")
	await _tap("open_radio")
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
	await _tap("open_codex")
	assert_true(book.is_open)
	assert_eq(book._d_name.text, tr(str(Codex.entry("junk:glass")["name"])))
	await _tap("open_codex")
	assert_false(book.is_open)
	assert_eq(str(objectives.current().get("id", "")), goal)
	assert_true((_world.get("patch") as Patch).input.enabled)
