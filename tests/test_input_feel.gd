extends GutTest
## [input] How the controls feel in play, with real input events through Input -> SphereInput ->
## Patch -> SphereMotor (tools/input_probe.gd measures; this asserts on the same measurements):
## the stick's radial dead zone, edge and curve, no twitch on release, keys no faster on a
## diagonal, a trigger that does not flicker, the hop's press buffer and coyote time, "use" kept a
## moment for what turns up, Hold and Toggle scoop, no stuck key after leaving the window or a
## screen, and a mouse that turns the same at any frame rate, window size or interface scale and
## does not swing the camera when the window gets focus back.

var lumi: Patch


## The sweeps are written for 120 ticks a second: the same times at the rate in use.
static func _ticks(at_120: Array) -> Array:
	return at_120.map(func(n: int) -> int: return roundi(n * Engine.physics_ticks_per_second / 120.0))


func before_all() -> void:
	lumi = await InputProbe.make_lumi(get_tree())


func after_all() -> void:
	InputProbe.all_up()
	if is_instance_valid(lumi):
		lumi.free()


func test_numbers_are_in_the_data_and_the_dead_zones_are_set() -> void:
	var j: Dictionary = Economy.read_json("res://data/patch.json").get("input", {})
	for k: String in InputFeel.DEFAULTS:
		assert_true(j.has(k), "data/patch.json input.%s" % k)
	assert_almost_eq(InputMap.action_get_deadzone("look_left"), Settings.STICK_DEADZONE, 0.001, "camera stick")
	assert_almost_eq(InputMap.action_get_deadzone("move_forward"), Settings.STICK_DEADZONE, 0.001, "move stick (menus, map)")
	assert_almost_eq(InputMap.action_get_deadzone("scoop"), Settings.TRIGGER_DEADZONE, 0.001, "RT")
	assert_almost_eq(InputMap.action_get_deadzone("glim_scan"), Settings.TRIGGER_DEADZONE, 0.001, "LT")
	assert_false(Settings.mouse_smoothing, "no mouse smoothing by default")


func test_stick_dead_zone_is_round_with_a_smooth_rescale() -> void:
	var rows: Array = InputProbe.stick_table()
	var last: float = -1.0
	for r: Array in rows:
		assert_gte(float(r[2]), last, "rises steadily (%.2f at %.2f)" % [float(r[2]), float(r[0])])
		last = float(r[2])
		if float(r[0]) <= InputFeel.num("stick_inner"):
			assert_eq(float(r[2]), 0.0, "nothing inside the dead zone (%.2f)" % float(r[0]))
		if float(r[0]) >= InputFeel.num("stick_outer"):
			assert_almost_eq(float(r[2]), 1.0, 0.001, "full speed from the edge on (%.2f)" % float(r[0]))
	assert_lt(float(InputProbe.stick_direction()["new_err_deg"]), 0.01, "a slight diagonal keeps its direction")
	assert_eq(float(InputProbe.stick_rest()["new"]), 0.0, "a worn stick at rest does not drift")
	var s: Dictionary = InputProbe.snapback()
	assert_gt(float(s["raw_back"]), 0.05, "(the overshoot would move him back unfiltered)")
	assert_eq(float(s["new_back"]), 0.0, "let go: no twitch the other way")
	assert_gt(float(s["flick"]), 0.9, "a real flick the other way goes through at once")


func test_keys_on_a_diagonal_are_no_faster() -> void:
	var r: Dictionary = await InputProbe.keys_diagonal(get_tree(), lumi)
	assert_almost_eq(float(r["w"]), 1.0, 0.001)
	assert_almost_eq(float(r["wd"]), 1.0, 0.001, "W+D")
	assert_almost_eq(float(r["pad_diag"]), 1.0, 0.001, "the pad's corner")


func test_trigger_counts_from_a_depth_and_does_not_flicker() -> void:
	var r: Dictionary = await InputProbe.trigger(get_tree(), lumi)
	assert_gt(int(r["rest_old"]), 10, "(a resting finger flickered the old reading)")
	assert_eq(int(r["rest_new"]), 0, "a finger resting on RT does not scoop")
	assert_true(bool(r["hyst"]), "pressed scoops, eased off a little keeps scooping, let go stops")


func test_hop_pressed_before_landing_and_after_an_edge() -> void:
	var b: Dictionary = await InputProbe.jump_buffer_sweep(get_tree(), lumi, _ticks([8, 14, 16, 20]))
	assert_gte(float(b["max_ms"]), 120.0, "a press %.0f ms before landing hops on landing" % float(b["max_ms"]))
	assert_lt(float(b["miss_ms"]), 200.0, "a press long before is forgotten (%.0f ms)" % float(b["miss_ms"]))
	var c: Dictionary = await InputProbe.coyote_sweep(get_tree(), lumi, _ticks([6, 12, 18]))
	assert_gte(float(c["max_ms"]), 100.0, "a press %.0f ms after the edge still hops" % float(c["max_ms"]))
	assert_between(float(c["miss_ms"]), float(c["max_ms"]), 160.0, "not in mid fall (%.0f ms)" % float(c["miss_ms"]))


func test_use_pressed_just_before_there_is_something_to_use() -> void:
	var r: Dictionary = await InputProbe.use_buffer_sweep(get_tree(), lumi, _ticks([0, 6, 16, 24]))
	assert_gte(float(r["max_ms"]), 120.0, "E %.0f ms before the bale is in reach picks it up %s" % [float(r["max_ms"]), str(r["table"])])
	assert_lt(float(r["miss_ms"]), 250.0, "a press long before is forgotten")
	assert_true(bool(r["once"]), "the kept press acts once (the bale stays in hand)")
	var a: Dictionary = await InputProbe.pad_a_no_late_use(get_tree(), lumi)
	assert_true(bool(a["hopped"]), "A with nothing to use hops")
	assert_false(bool(a["used"]), "and is not kept for a bale that turns up after")


func test_scoop_hold_and_toggle() -> void:
	var r: Dictionary = await InputProbe.scoop_modes(get_tree(), lumi)
	assert_eq(r.size(), 7)
	for k: String in r:
		assert_true(bool(r[k]), k)


func test_no_stuck_keys() -> void:
	var r: Dictionary = await InputProbe.stuck_keys(get_tree(), lumi)
	assert_eq(r.size(), 5)
	for k: String in r:
		assert_true(bool(r[k]), k)


func test_mouse_turns_the_same_at_any_frame_rate_and_scale() -> void:
	var f: Dictionary = await InputProbe.mouse_fps(get_tree())
	assert_lt(float(f["spread"]), 0.001, str(f["table"]))
	assert_lt(float(f["spread_smooth"]), 0.001, "smoothing on")
	var s: Dictionary = InputProbe.mouse_scale()
	assert_lt(float(s["spread"]), 0.001, str(s["table"]))
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(3, 4)
	assert_eq(SphereInput.mouse_look(m, -1.0), Vector2(3, -4), "a motion made in code (relative only) still looks, inverted y")


func test_focus_back_does_not_swing_the_camera_or_lose_a_click() -> void:
	var r: Dictionary = await InputProbe.mouse_settle(get_tree())
	assert_eq(int(r["cam_during"]), 0, "the cursor's jump never reaches the camera")
	assert_gt(int(r["dropped"]), 0)
	assert_true(bool(r["click_kept"]), "the click is kept")
	assert_gt(int(r["cam_after"]), 0, "and the mouse looks again after settle_s")


func test_look_motion_belongs_to_one_view_and_one_window() -> void:
	var cam := SphereCam.new()
	autofree(cam)
	cam._look_pending = Vector2.ONE
	cam.view = "follow"
	cam.input_enabled = true
	assert_eq(cam._look_pending, Vector2.ONE, "ordinary updates keep real input")
	for change: String in ["menu", "command", "lens", "window", "app", "pause"]:
		cam._look_pending = Vector2.ONE
		cam._look_v = Vector2.ONE
		cam._yaw_acc = 0.25
		cam._yaw_rate = 4.0
		cam._gesture_twice(Vector2.ONE)
		match change:
			"menu":
				cam.input_enabled = false
				cam.input_enabled = true
			"command": cam.view = "command"
			"lens": cam.lens_view = true
			"window": cam.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"app": cam.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"pause": cam.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		assert_eq(cam._look_pending, Vector2.ZERO, change)
		assert_eq(cam._look_v, Vector2.ZERO, change)
		assert_eq(cam._yaw_acc, 0.0, change)
		assert_eq(cam._yaw_rate, 0.0, change)
		assert_false(cam._gesture_twice(Vector2.ONE), change)
		cam.view = "follow"
		cam.lens_view = false


func test_paused_window_focus_changes_clear_held_actions_and_settle_on_return() -> void:
	var guard := InputGuard.instance()
	var paused := get_tree().paused
	get_tree().paused = true
	for pair: Array in [[Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_IN],
			[Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_RESUMED]]:
		var epoch := InputGuard.focus_epoch
		Input.action_press("move_forward")
		Input.action_press("look_right")
		guard.notification(pair[0])
		assert_gt(InputGuard.focus_epoch, epoch)
		assert_false(Input.is_action_pressed("move_forward"))
		assert_false(Input.is_action_pressed("look_right"))
		guard._settle_frames = 0
		guard._settle_until_ms = 0
		guard.notification(pair[1])
		assert_true(guard.settling())
	get_tree().paused = paused


## On a slow computer a quick tap can begin and end between two ticks.
func test_a_tap_shorter_than_a_tick_still_scoops_once() -> void:
	var hold := Settings.hold_to_scoop
	var inp := SphereInput.new()
	inp.enabled = true
	inp._was_enabled = true
	Settings.hold_to_scoop = false
	await get_tree().physics_frame
	Input.action_press("scoop")
	Input.action_release("scoop")
	await get_tree().physics_frame  # reported from the next tick on
	inp.update(0.016)
	assert_true(inp._scoop_toggled, "toggle: on")
	for i: int in 3:
		await get_tree().physics_frame
		inp.update(0.016)
	assert_true(inp._scoop_toggled, "stays on, and one tap is not counted twice")
	Settings.hold_to_scoop = true
	Input.action_press("scoop")
	Input.action_release("scoop")
	await get_tree().physics_frame  # reported from the next tick on
	inp.update(0.016)
	assert_true(inp._scoop_on, "hold: one tick of scooping")
	await get_tree().physics_frame
	inp.update(0.016)
	assert_false(inp._scoop_on)
	Settings.hold_to_scoop = hold
