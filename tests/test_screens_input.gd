extends GutTest
## Every screen by controller or keyboard alone, in the running world: faults found by the audit's
## one-by-one visits (tools/pad_pass.gd, `--ui-audit --ui-audit-screens=pad`) and by reading.

const MM := preload("res://ui/main_menu.gd")

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro", "scope", "locker", "glim", "glim-music"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _so().layers == null or _so().hub_frame == null or _world.get("codex") == null or LateDirector.of(_world) == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	await _frames(60)
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	_so().set_input(true)


func after_all() -> void:
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await _frames(2)
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func after_each() -> void:
	await _pad(JOY_BUTTON_LEFT_STICK, 1)
	get_tree().paused = false
	_so().set_input(true)
	await _frames(10)


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _frames(n: int) -> void:
	for k: int in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _pad(btn: JoyButton, after: int = 3) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = btn
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)
	await _frames(after)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)
	await _frames(3)


func _assert_play_runs(what: String) -> void:
	await _wait(0.5)
	assert_false(get_tree().paused, what + ": the game runs")
	assert_false(_so().any_screen_open(), what + ": nothing is open")


func test_bumpers_turn_the_lockers_tabs() -> void:
	var cl: CanvasLayer = LockerPanel.open_overlay(_world)
	await _wait(0.5)
	var lp := cl.find_children("*", "LockerPanel", true, false)[0] as LockerPanel
	var first: String = lp.editing()
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	assert_ne(lp.editing(), first, "RB: the next tab")
	var f: Control = get_viewport().gui_get_focus_owner()
	assert_true(f != null and str(f.get_meta("who", "")) == lp.editing(), "the focus is on the tab it turned to")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	assert_eq(lp.editing(), first, "LB: back again")
	await _key(KEY_E)
	assert_ne(lp.editing(), first, "E turns the tabs on a keyboard")
	await _pad(JOY_BUTTON_B)
	await _wait(0.6)
	assert_false(is_instance_valid(cl), "B closes the Locker")
	await _assert_play_runs("Locker")


func test_e_closes_the_bot_bay_it_opened() -> void:
	BotBay.mark_built(BotBay.HOME)
	var bay: BotBay = BotBay.of(_world)
	bay.open()
	await _wait(0.5)
	assert_true(bay.is_open())
	await _pad(JOY_BUTTON_LEFT_STICK)
	assert_string_contains(bay.screen._close_text(), Settings.glyph("ui_cancel"), "a controller reads its B")
	await _key(KEY_E)
	await _wait(0.5)
	assert_false(bay.is_open(), "E closes it")
	await _assert_play_runs("Bot Bay")


func test_start_leaves_the_music_screen() -> void:
	var tp := _world.get_node("TunesPicker") as TunesPicker
	_so().set_input(false)
	tp.open()
	await _wait(0.4)
	assert_true(tp.is_open)
	await _pad(JOY_BUTTON_START)
	assert_false(tp.is_open, "Start goes back, as on every other screen")
	await _wait(0.4)


## The zoom to a world takes 0.35 s and then drew the world's view into a screen that was gone.
func test_b_during_the_telescopes_zoom() -> void:
	var had: Dictionary = RemoteProgress.sample
	RemoteProgress.make_sample()
	var v: TelescopeView = Telescope.of(_world).view
	v.open_view()
	await _wait(0.3)
	var at: int = -1
	for i: int in v.entries.size():
		if bool(v.entries[i]["visited"]):
			at = i
	assert_gt(at, -1, "a world to look at")
	v._zoom_to(at)
	await _frames(2)
	v.close_view()
	await _wait(0.7)
	assert_false(v.is_open)
	assert_ne(v.mode, "remote", "no view opens after the telescope is closed")
	assert_null(v.district)
	RemoteProgress.sample = had
	await _assert_play_runs("telescope")


## B while the map zooms in on this planet: the globe opened 0.85 s later over the running game.
func test_b_during_the_maps_zoom_to_the_globe() -> void:
	var m: SystemMap = _so().layers.system_map
	_so().set_input(false)
	m.open_map()
	await _wait(0.3)
	assert_true(m.is_open)
	if _world.get("globe") == null:
		pending("this world has no globe to hand over to")
		m.close_map()
		return
	m._hand_to_globe()
	await _frames(2)
	m.close_map()
	await _wait(1.1)
	assert_false(m.is_open, "the map stays closed")
	assert_false((_world.get("globe") as GlobeView).is_open, "the globe does not open after all")


func test_the_credits_scroll_without_a_mouse() -> void:
	var mm: Node3D = autofree(MM.new())
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child_autofree(ui)
	mm.set("_ui", ui)
	mm.call("_build_credits")
	var page: Control = mm.get("_credits")
	page.visible = true
	await _frames(4)
	var sc := page.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	(page.get_meta("back") as Button).grab_focus()
	await _pad(JOY_BUTTON_DPAD_DOWN)
	var low: int = sc.scroll_vertical
	assert_gt(low, 0, "down scrolls the names")
	await _pad(JOY_BUTTON_DPAD_UP)
	assert_lt(sc.scroll_vertical, low, "up scrolls back")
	assert_eq(get_viewport().gui_get_focus_owner(), page.get_meta("back"), "Back keeps the focus")


## The field took the first Esc (it only stopped typing), so leaving the box needed two.
func test_one_esc_leaves_the_profile_name_boxes() -> void:
	var pk := ProfilePicker.new()
	add_child_autofree(pk)
	pk.visible = true
	await _frames(4)
	for box: String in ["_rename", "_ask_name"]:
		pk.call(box, 1)
		await _frames(4)
		assert_true(get_viewport().gui_get_focus_owner() is LineEdit, box + ": ready to type")
		await _key(KEY_ESCAPE)
		assert_null(pk.get("_dialog"), box + ": one Esc closes it")
		assert_true(pk.visible, box + ": and nothing more")


## The wide Rocket page hid Close from the d-pad.
func test_close_is_beside_the_lockers_tabs() -> void:
	GameState.flags["rocket_tier"] = 2
	var cl: CanvasLayer = LockerPanel.open_overlay(_world)
	await _wait(0.5)
	var lp := cl.find_children("*", "LockerPanel", true, false)[0] as LockerPanel
	lp.set_editing("rocket")
	await _frames(4)
	assert_eq(lp.editing(), "rocket")
	var to := lp._who_btns[-1].find_valid_focus_neighbor(SIDE_RIGHT) as Button
	assert_not_null(to)
	assert_true(to != null and not lp.is_ancestor_of(to) and to.pressed.is_connected(cl.get_meta("shut")), "right of the tab row: Close")
	(cl.get_meta("shut") as Callable).call()
	await _wait(0.5)
