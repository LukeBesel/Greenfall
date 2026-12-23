extends GutTest
## [v8bot] Owner: "paint the hex to control bot? doesnt make any sense. Dont say anything about
## telling it where to go it just goes on its own for the scoopies". No zone step, no zone goal, and
## old saves on or past the zone step move on cleanly.

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags


func _chain() -> Array:
	return Economy.read_json("res://data/objectives.json").get("objectives", [])


func _index(id: String) -> int:
	var ch: Array = _chain()
	for i: int in ch.size():
		if str((ch[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


func test_no_step_or_goal_asks_for_a_zone() -> void:
	for d: Dictionary in _chain():
		assert_ne(str(d.get("type", "")), "zone", "%s asks for a zone" % d.get("id", ""))
	for g: Dictionary in Economy.read_json("res://data/goals.json").get("goals", []):
		assert_ne(str(g.get("type", "")), "zone", "%s asks for a zone" % g.get("id", ""))


func test_no_early_text_tells_the_player_to_direct_the_robot() -> void:
	var stop: int = _index("robot2")  # [v13goals] the first-seed step is gone: up to the second robot
	assert_gt(stop, 0)
	var ch: Array = _chain()
	for i: int in stop + 1:
		var d: Dictionary = ch[i]
		var all: String = " ".join([str(d.get("text", "")), str(d.get("desc", "")), str(d.get("hint", "")), " ".join(d.get("lines", []))]).to_lower()
		for bad: String in ["paint", "zone", "open_juno", "show your robot", "show it where", "where to clean"]:
			assert_false(all.contains(bad), "%s says '%s'" % [d.get("id", ""), bad])
	var after: Dictionary = ch[_index("robot") + 1]
	assert_eq(str(after["id"]), "hex3", "the story goes straight on after the first robot")
	assert_string_contains(str(after.get("desc", "")), "on its own")


func _migrate(step: int, has_step: bool = true) -> int:
	GameState.flags.erase("objectives_v3")
	if has_step:
		GameState.flags["objective_step"] = step
	else:
		GameState.flags.erase("objective_step")
	var o := Objectives.new()
	o.chain = _chain()
	o.step = step
	o._drop_zone_step()
	var out: int = o.step
	o.free()
	return out


func test_old_save_on_the_zone_step_moves_on() -> void:
	var hex2: int = Objectives.ORDER_V3.find("hex2")  # [v13goals] the old chain's own index (hex2 is gone today)
	# The old chain had "zone" at hex2's index now: a save sitting on it lands on hex2.
	assert_eq(_migrate(hex2), hex2)
	assert_eq(int(GameState.flags["objective_step"]), hex2)
	# Past it: one step fewer in front.
	assert_eq(_migrate(hex2 + 3), hex2 + 2)
	assert_eq(int(GameState.flags["objective_step"]), hex2 + 2)
	# Before it: unchanged.
	assert_eq(_migrate(hex2 - 1), hex2 - 1)
	assert_true(GameState.flags.get("objectives_v3", false))


func test_migration_runs_once_and_not_for_new_games() -> void:
	var hex2: int = Objectives.ORDER_V3.find("hex2")  # [v13goals] the old chain's own index (hex2 is gone today)
	assert_eq(_migrate(0, false), 0)
	assert_false(GameState.flags.has("objective_step"))
	GameState.flags["objective_step"] = hex2 + 4
	var o := Objectives.new()
	o.chain = _chain()
	o.step = hex2 + 4
	o._drop_zone_step()  # the flag is set: a save made by this build keeps its step
	assert_eq(o.step, hex2 + 4)
	o.free()


func test_painted_zones_still_count_and_load() -> void:
	var crew := SphereCrew.new()
	var d: Dictionary = {"v": 1, "robots": [], "bales": [], "cashed": 0.0, "zones": {"clean": [5, 6]}, "hub_log": {}}
	crew.from_dict(d)
	assert_eq(crew.zone_cells().size(), 2, "a save's painted zones load")
	assert_eq(crew.to_dict()["zones"]["clean"].size(), 2, "and save again")
	crew.free()


# --- [v8bot] Owner: "painter is fine but it doesnt work to call robots there and you should be
# able to select how many robots come and it should choose the closest ones."

var _g: SphereGrid
var _t: SphereTerrain


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func _crew() -> SphereCrew:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.hubs = PackedInt32Array([100])
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	return crew


func _run(crew: SphereCrew, seconds: float, dt: float = 0.1) -> void:
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)


func test_scoopies_keep_working_with_bales_piled_and_no_haul_bug() -> void:
	GameState.flags["research"] = {"done": []}  # no Haul Bug plans yet
	var crew: SphereCrew = _crew()
	var a: Dictionary = crew.spawn("scoopie", 0, 100)
	var b: Dictionary = crew.spawn("scoopie", 0, 100)
	for i: int in 40:
		crew.bales.append({"id": 900 + i, "cell": 100, "dir": _g.centers[100], "value": 5.0, "units": 10.0, "claimed": ""})
	_run(crew, 30.0)
	var junk0: float = float(a["log"]["junk"]) + float(b["log"]["junk"])
	_run(crew, 30.0)
	assert_gt(float(a["log"]["junk"]) + float(b["log"]["junk"]), junk0, "they keep cleaning with 40 bales lying about")
	assert_false(CrewTalk.needs_hauler(crew, 100), "and nobody asks for a Haul Bug that can't be built yet")
	for u: Dictionary in [a, b]:
		assert_ne(CrewTalk.state(crew, u), CrewTalk.HELP, "no '!' on a working Scoopie")
		assert_true(CrewTalk.busy(u))
	assert_eq(int(CrewTalk.hub_summary(crew, 100)["working"]), 2, "the card counts them as working, not waiting")


## Three Scoopies at increasing distances from a painted hex; returns [crew, units nearest first, zone cell].
func _three_and_a_zone() -> Array:
	var crew: SphereCrew = _crew()
	var ring: PackedInt32Array = _g.cells_around(100, 3)
	var zc: int = ring[ring.size() - 1]
	var by_d: Array = []
	for c: int in ring:
		if c != zc and c != 100:
			by_d.append([_g.distance_m(c, zc), c])
	by_d.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var us: Array = []
	for k: int in [0, by_d.size() / 2, by_d.size() - 1]:  # near, middling, far
		us.append(crew.spawn("scoopie", 0, int(by_d[k][1])))
	_run(crew, 5.0)  # past the hello
	return [crew, us, zc]


func test_painting_with_one_robot_sends_exactly_the_closest() -> void:
	var r: Array = _three_and_a_zone()
	var crew: SphereCrew = r[0]
	var us: Array = r[1]
	var zc: int = r[2]
	crew.set_zone_count("clean", 1)
	crew.set_zone_cell("clean", zc, true)
	_run(crew, 1.0)
	var called: Array = us.filter(func(u: Dictionary) -> bool: return crew.is_called(u))
	assert_eq(called.size(), 1, "exactly one robot is called")
	assert_eq(called[0]["name"], us[0]["name"], "and it is the closest one")
	assert_eq(int(us[0]["job"]), zc, "it heads for the painted hex at once")
	assert_ne(int(us[1]["job"]), zc, "the others keep working on their own")
	assert_ne(int(us[2]["job"]), zc)
	var zcrew: Dictionary = crew.zone_crew("clean", 100)
	assert_eq(int(zcrew["called"]), 1)
	assert_eq(int(zcrew["coming"]) + int(zcrew["working"]), 1, "the card shows it on the way or working there")
	# Saved and loaded with the zone.
	var d: Dictionary = crew.to_dict()
	assert_eq(int(d["zone_n"]["clean"]), 1)
	# Erasing the paint releases it.
	crew.set_zone_cell("clean", zc, false)
	_run(crew, 1.0)
	assert_false(crew.is_called(us[0]), "erasing the paint releases the robot")
	# Back to "all": every robot is called.
	crew.set_zone_cell("clean", zc, true)
	crew.set_zone_count("clean", 0)
	_run(crew, 1.0)
	for u: Dictionary in us:
		assert_true(crew.is_called(u), "all robots come by default")


func test_zone_count_survives_a_reload() -> void:
	var crew: SphereCrew = _crew()
	crew.set_zone_cell("clean", 120, true)
	crew.set_zone_count("clean", 2)
	var d: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	var crew2: SphereCrew = _crew()
	crew2.from_dict(d)
	assert_eq(crew2.zone_count("clean"), 2)
	assert_true(crew2.zone_cells().has(120))


## Move the pointer between real projected cells without a desktop cursor.
class CursorCommand extends SphereCommand:
	var cursor := Vector2.INF

	func _aim_point(vp: Viewport) -> Vector2:
		return super._aim_point(vp) if centered() or cursor == Vector2.INF else cursor


func _painter(crew: SphereCrew, aim: int) -> CursorCommand:
	var cam := SphereCam.new()
	cam.target = crew.focus
	cam.surface = crew.surface
	add_child_autofree(cam)
	cam.view = "command"
	cam.set_physics_process(false)
	cam.set_process(false)
	cam.command_focus = _g.centers[aim]
	var ground := crew.surface.ground(_g.centers[aim])
	cam.camera.look_at_from_position(ground + _g.centers[aim] * 80.0, ground, SphereMath.any_perpendicular(_g.centers[aim]))
	var cmd := CursorCommand.new()
	cmd.crew = crew
	cmd.surface = crew.surface
	cmd.cam = cam
	cmd.grid = _g
	add_child_autofree(cmd)
	cmd._process(0.0)
	return cmd


func _pad_edge(cmd: SphereCommand, index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	cmd._unhandled_input(event)
	event.pressed = false
	cmd._unhandled_input(event)


func _mouse_edge(cmd: SphereCommand, position: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.button_index = button
	event.pressed = down
	cmd._unhandled_input(event)


func _key_edge(cmd: SphereCommand, code: Key, down := true, echo := false) -> void:
	var key := Settings._key(code)
	key.pressed = down
	key.echo = echo
	cmd._unhandled_input(key)


func test_command_keyboard_uses_the_highlight_and_never_paints_through_the_counter() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var cmd := _painter(crew, goal)
	var other := _g.neighbors(goal)[0]
	cmd.cursor = cmd.cam.camera.unproject_position(crew.surface.ground(_g.centers[other]))
	_key_edge(cmd, KEY_X)
	assert_true(crew.zone_for("clean", 100).has(goal), "the keyboard starts on the centre reticle")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(18, 0)
	cmd._unhandled_input(motion)
	cmd._process(0.1)
	assert_eq(cmd.hover_cell, other)
	assert_false(crew.zone_for("clean", 100).has(other), "a centred stroke cannot jump to the cursor")
	_key_edge(cmd, KEY_X, false)
	cmd.overlay.buttons["minus"] = Rect2(cmd.cursor - Vector2.ONE * 8, Vector2.ONE * 16)
	_key_edge(cmd, KEY_X)
	cmd.overlay.buttons.clear()
	cmd._process(0.1)
	assert_false(crew.zone_for("clean", 100).has(other), "starting on a count button never arms a stroke")
	_key_edge(cmd, KEY_X, false)
	_key_edge(cmd, KEY_X)
	_key_edge(cmd, KEY_X, false)
	assert_true(crew.zone_for("clean", 100).has(other), "short taps use the pointer")
	var copy := Settings._key(KEY_C)
	copy.pressed = true
	copy.meta_pressed = true
	cmd._unhandled_input(copy)
	assert_true(crew.zone_for("clean", 100).has(other), "Cmd+C cannot start an erase")
	_key_edge(cmd, KEY_C)
	assert_false(crew.zone_for("clean", 100).has(other))
	cmd.cursor = get_viewport().get_visible_rect().size * 0.5
	cmd._process(0.1)
	_key_edge(cmd, KEY_C, false)
	assert_false(cmd.zone_here(), "holding erase follows the cursor")
	assert_eq(cmd._paint, 0)


func test_command_pointer_cannot_work_through_the_crew_card_or_instructions() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var cmd := _painter(crew, goal)
	cmd.cursor = get_viewport().get_visible_rect().size * 0.5
	var target := Rect2(cmd.cursor - Vector2.ONE * 12, Vector2.ONE * 24)
	crew.set_zone_cell("clean", goal, true)
	crew.cells.set_state(goal, 0)
	crew.cells.set_junk(goal, 1.0)
	for panel: String in ["card", "hints"]:
		cmd.overlay.panels.assign([{"name": panel, "rect": target}])
		_mouse_edge(cmd, cmd.cursor, MOUSE_BUTTON_RIGHT, true)
		_mouse_edge(cmd, cmd.cursor, MOUSE_BUTTON_RIGHT, false)
		_key_edge(cmd, KEY_C)
		_key_edge(cmd, KEY_C, false)
		assert_true(cmd.zone_here(), panel + " protects the existing zone")
		crew.set_zone_cell("clean", goal, false)
		_mouse_edge(cmd, cmd.cursor, MOUSE_BUTTON_LEFT, true)
		_mouse_edge(cmd, cmd.cursor, MOUSE_BUTTON_LEFT, false)
		_mouse_edge(cmd, cmd.cursor, MOUSE_BUTTON_MIDDLE, true)
		_mouse_edge(cmd, cmd.cursor, MOUSE_BUTTON_MIDDLE, false)
		_key_edge(cmd, KEY_V)
		_key_edge(cmd, KEY_V, false)
		_key_edge(cmd, KEY_X)
		cmd._process(0.1)
		assert_eq(cmd.hover_cell, -1)
		assert_false(crew.is_claimed(goal))
		cmd.overlay.panels.clear()
		cmd._process(0.1)
		assert_false(cmd.zone_here(), "a blocked key press never arms a stroke")
		_key_edge(cmd, KEY_X, false)
		_key_edge(cmd, KEY_X)
		assert_true(cmd.zone_here())
		crew.set_zone_cell("clean", goal, false)
		cmd.overlay.panels.assign([{"name": panel, "rect": target}])
		cmd._process(0.1)
		assert_false(cmd.zone_here(), "a held stroke pauses over the panel")
		cmd.overlay.panels.clear()
		cmd._process(0.1)
		assert_true(cmd.zone_here(), "the same stroke resumes on exposed ground")
		_key_edge(cmd, KEY_X, false)


func test_command_slow_trackpad_motion_aims_paint_erase_and_dispatch() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var cmd := _painter(crew, _g.neighbors(goal)[0])
	cmd.cursor = cmd.cam.camera.unproject_position(crew.surface.ground(_g.centers[goal]))
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2.RIGHT
	for i: int in 3:
		cmd._unhandled_input(motion)
		cmd._process(0.01)
	assert_eq(cmd.hover_cell, goal)
	_key_edge(cmd, KEY_X)
	_key_edge(cmd, KEY_X, false)
	assert_true(crew.zone_for("clean", 100).has(goal))
	_key_edge(cmd, KEY_C)
	_key_edge(cmd, KEY_C, false)
	assert_false(cmd.zone_here())
	crew.cells.set_state(goal, 0)
	crew.cells.set_junk(goal, 1.0)
	assert_false(crew.is_claimed(goal))
	var paste := Settings._key(KEY_V)
	paste.pressed = true
	paste.meta_pressed = true
	cmd._unhandled_input(paste)
	assert_false(crew.is_claimed(goal), "Cmd+V cannot dispatch a cleaner")
	_key_edge(cmd, KEY_V)
	assert_true(crew.is_claimed(goal))


func test_command_reticle_ignores_jitter_and_resets_motion_when_panning() -> void:
	var cmd := _painter(_crew(), 100)
	var motion := InputEventMouseMotion.new()
	for dx: float in [2.0, -2.0, 2.0]:
		motion.relative = Vector2(dx, 0)
		cmd._unhandled_input(motion)
	assert_true(cmd.centered(), "jitter cannot take aim away from the reticle")
	_key_edge(cmd, KEY_W)
	_key_edge(cmd, KEY_W, false)
	cmd._unhandled_input(motion)
	assert_true(cmd.centered(), "panning starts a fresh motion threshold")
	_pad_edge(cmd, JOY_BUTTON_Y)
	cmd._unhandled_input(motion)
	assert_true(cmd.using_pad, "small motions before and after a device change stay separate")
	var other := _g.neighbors(100)[0]
	var point := cmd.cam.camera.unproject_position(cmd.surface.ground(_g.centers[other]))
	_mouse_edge(cmd, point, MOUSE_BUTTON_LEFT, true)
	_mouse_edge(cmd, point, MOUSE_BUTTON_LEFT, false)
	assert_false(cmd.centered())
	assert_true(cmd.crew.zone_for("clean", 100).has(other), "a click immediately targets the pointer")


func test_command_keyboard_stops_on_interrupt_and_waits_for_a_new_press() -> void:
	var cmd := _painter(_crew(), 100)
	for what: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_PAUSED]:
		_key_edge(cmd, KEY_X)
		assert_eq(cmd._paint, 1)
		cmd.notification(what)
		_key_edge(cmd, KEY_X, true, true)
		assert_eq(cmd._paint, 0, "key repeat cannot revive the old stroke")
		_key_edge(cmd, KEY_X, false)
	_key_edge(cmd, KEY_X)
	_key_edge(cmd, KEY_ESCAPE)
	assert_eq(cmd._paint, 0)
	_key_edge(cmd, KEY_C)
	cmd.cam.input_enabled = false
	cmd._process(0.1)
	cmd.cam.input_enabled = true
	_key_edge(cmd, KEY_C, true, true)
	assert_eq(cmd._paint, 0, "a menu can swallow key-up")
	_key_edge(cmd, KEY_X)
	_key_edge(cmd, KEY_C)
	_key_edge(cmd, KEY_X, false)
	assert_eq(cmd._paint, -1, "releasing the older key does not stop erase")
	_pad_edge(cmd, JOY_BUTTON_A)
	assert_eq(cmd._paint, 0)
	_key_edge(cmd, KEY_C, false)
	assert_true(cmd.using_pad)
	var center := get_viewport().get_visible_rect().size * 0.5
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, true)
	_key_edge(cmd, KEY_C)
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, false)
	assert_eq(cmd._paint, -1, "a late mouse release does not end a keyboard stroke")
	_key_edge(cmd, KEY_C, false)
	cmd.cam.view = "follow"
	_key_edge(cmd, KEY_X)
	assert_eq(cmd._paint, 0)


func test_command_keyboard_uses_rebound_actions_and_preserves_dispatch() -> void:
	var original := InputMap.action_get_events("scoop")
	var cmd := _painter(_crew(), 100)
	Settings.set_binding("scoop", Settings._key(KEY_I))
	assert_eq(KeyNames.code_of(SphereCommand.paint_binding("scoop")), KEY_I)
	_key_edge(cmd, KEY_I)
	assert_eq(cmd._paint, 1)
	_key_edge(cmd, KEY_I, false)
	assert_eq(cmd._paint, 0)
	for code: Key in [KEY_TAB, KEY_MINUS, KEY_ESCAPE, KEY_V, KEY_W, KEY_C]:
		Settings._set_events("scoop", [Settings._key(code)])
		assert_null(SphereCommand.paint_binding("scoop"))
	_key_edge(cmd, KEY_C)
	assert_eq(cmd._paint, 0, "ambiguous bindings never change the zone")
	Settings._set_events("scoop", original)


func test_map_pan_preserves_orders_even_when_drag_returns_to_origin() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var cmd := _painter(crew, fixture[2])
	var center := get_viewport().get_visible_rect().size * 0.5
	var start := cmd.cam.command_focus
	var motion := InputEventMouseMotion.new()
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, true)
	cmd._process(0.1)
	assert_false(cmd.zone_here())
	motion.position = center + Vector2(85, 30)
	cmd._unhandled_input(motion)
	assert_gt(start.distance_to(cmd.cam.command_focus), 0.00001)
	motion.position = center
	cmd._unhandled_input(motion)
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, false)
	assert_eq(cmd.painted_now, 0)
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, true)
	cmd.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, false)
	assert_false(cmd.zone_here())
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, true)
	motion.position = center + Vector2(3, 2)
	cmd._unhandled_input(motion)
	_mouse_edge(cmd, motion.position, MOUSE_BUTTON_LEFT, false)
	assert_true(crew.zone_for("clean", 100).has(fixture[2]))
	assert_eq(cmd.painted_now, 1)


func test_shift_drag_still_paints_and_a_plain_pan_keeps_existing_work() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var cmd := _painter(crew, fixture[2])
	var center := get_viewport().get_visible_rect().size * 0.5
	var mouse := InputEventMouseButton.new()
	mouse.position = center
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.shift_pressed = true
	mouse.pressed = true
	cmd._unhandled_input(mouse)
	assert_eq(cmd._paint, 1)
	assert_true(crew.zone_for("clean", 100).has(fixture[2]))
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, false)
	assert_eq(cmd._paint, 0)
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, true)
	var motion := InputEventMouseMotion.new()
	motion.position = center + Vector2(60, 5)
	cmd._unhandled_input(motion)
	cmd._process(0.1)
	_mouse_edge(cmd, motion.position, MOUSE_BUTTON_LEFT, false)
	assert_eq(crew.zone_for("clean", 100).size(), 1)
	assert_true(crew.zone_for("clean", 100).has(fixture[2]))
	assert_string_contains(CommandOverlay.hint_lines(cmd, true)[1], "Right-click")
	cmd._unhandled_input(mouse)
	assert_eq(cmd._paint, -1)
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, false)
	assert_eq(cmd._paint, 0)
	assert_false(crew.zone_for("clean", 100).has(fixture[2]))


func test_short_taps_paint_and_erase_and_releasing_over_the_counter_ends_a_drag() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var cmd := _painter(crew, goal)
	var center := get_viewport().get_visible_rect().size * 0.5
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, true)
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, false)
	assert_true(crew.zone_for("clean", 100).has(goal), "the whole mouse tap fit between frames")
	assert_eq(cmd.painted_now, 1)
	_run(crew, 0.6)
	crew.set_zone_cell("clean", goal, true)
	assert_false(crew._assign_dirty, "a stationary brush does not keep ranking the whole fleet")
	_pad_edge(cmd, JOY_BUTTON_X)
	assert_false(cmd.zone_here())
	_pad_edge(cmd, JOY_BUTTON_A)
	assert_true(crew.zone_for("clean", 100).has(goal), "a brief pad press works too")
	var minus := Rect2(20, 20, 40, 40)
	cmd.overlay.buttons["minus"] = minus
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, true)
	_mouse_edge(cmd, minus.get_center(), MOUSE_BUTTON_LEFT, false)
	assert_eq(cmd._paint, 0)
	assert_eq(cmd.count_now(), [0, 3], "a release never changes the count")
	_mouse_edge(cmd, minus.get_center(), MOUSE_BUTTON_LEFT, true)
	_mouse_edge(cmd, minus.get_center(), MOUSE_BUTTON_LEFT, false)
	assert_eq(cmd.count_now(), [2, 3])
	assert_eq(crew.zone_for("clean", 100).size(), 1)
	_mouse_edge(cmd, center, MOUSE_BUTTON_RIGHT, true)
	_mouse_edge(cmd, center, MOUSE_BUTTON_RIGHT, false)
	assert_false(cmd.zone_here())


func test_call_count_follows_the_viewed_base_through_a_save_and_legacy_all_override() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var far := _g.cell_at(-_g.centers[100])
	crew.hubs = PackedInt32Array([100, far])
	var ring := _g.cells_around(far, 2)
	for i: int in [1, 2, 3]:
		crew.spawn("scoopie", 0, ring[i], far)
	crew.set_zone_cell("clean", goal, true)
	crew.set_zone_cell("clean", ring[-1], true)
	crew.set_zone_count("clean", 2)  # The limit in an older save.
	var cmd := _painter(crew, goal)
	assert_eq(cmd.count_now(), [2, 3])
	_pad_edge(cmd, JOY_BUTTON_DPAD_LEFT)
	assert_eq(cmd.count_now(), [1, 3])
	cmd.cam.command_focus = _g.centers[far]
	assert_eq(cmd.count_now(), [2, 3], "home did not take away a remote worker")
	_pad_edge(cmd, JOY_BUTTON_DPAD_RIGHT)
	assert_eq(cmd.count_now(), [0, 3])
	_run(crew, 1.0)
	assert_eq(crew.zone_crew("clean", 100).called, 1)
	assert_eq(crew.zone_crew("clean", far).called, 3)
	assert_true(crew.is_called(fixture[1][0]), "one really sends the closest home worker")
	assert_eq(crew.zone_count("water", far), 0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	var other := _crew()
	other.hubs = crew.hubs.duplicate()
	other.from_dict(saved)
	assert_eq(other.zone_count("clean"), 2, "the default of the old profile remains intact")
	assert_eq(other.zone_count("clean", 100), 1)
	assert_eq(other.zone_count("clean", far), 0, "all survives a JSON round trip")
	_run(other, 1.0)
	assert_eq(other.zone_crew("clean", 100).called, 1)
	assert_eq(other.zone_crew("clean", far).called, 3)


func test_quick_repaint_redirects_the_same_worker_and_preserves_its_hopper() -> void:
	var crew := _crew()
	var ring := _g.cells_around(100, 3)
	var a := ring[-1]
	var b := ring[-5]
	var bot := crew.spawn("scoopie", 0, 100)
	crew.set_zone_cell("clean", a, true)
	_run(crew, 3.0)
	assert_true(crew.is_called(bot))
	assert_eq(int(bot.job), a)
	var hopper := float(bot.hopper)
	crew.set_zone_cell("clean", a, false)
	crew.set_zone_cell("clean", b, true)
	_run(crew, 0.8)
	assert_true(crew.is_called(bot))
	assert_eq(int(bot.job), b, "the same cleaner heads to the replacement hex")
	assert_false(crew._claimed.has(a))
	assert_gte(float(bot.hopper), hopper)


func test_reducing_a_call_releases_the_other_jobs_without_emptying_a_hopper() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var cleaners: Array = fixture[1]
	var marked := {}
	for u: Dictionary in cleaners:
		var c := crew.unit_cell(u)
		marked[c] = true
		crew.set_zone_cell("clean", c, true)
	_run(crew, 0.8)
	assert_eq(int(crew.zone_crew("clean", 100).called), 3)
	var redirected := 0
	for u: Dictionary in cleaners:
		assert_true(marked.has(int(u.job)))
		u.hopper = 0.65
	crew.set_zone_count("clean", 1, 100)
	crew._assign_zones()
	for u: Dictionary in cleaners:
		assert_eq(float(u.hopper), 0.65)
		if crew.is_called(u):
			assert_true(marked.has(int(u.job)))
		else:
			assert_false(marked.has(int(u.job)), "a cancelled trip no longer occupies a painted cell")
			redirected += 1
	assert_eq(redirected, 2)
	_run(crew, 0.5)
	for u: Dictionary in cleaners:
		if not crew.is_called(u):
			assert_gte(int(u.job), 0, "released cleaner went back to its other work")
			assert_false(marked.has(int(u.job)))


func test_middle_click_never_steals_a_job_or_redirects_a_distant_bases_crew() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var cmd := _painter(crew, goal)
	var far := _g.cell_at(-_g.centers[100])
	crew.hubs = PackedInt32Array([100, far])
	assert_true(cmd.order_nearest(far).is_empty(), "no cleaner was hired there")
	assert_false(crew._claimed.has(far))
	crew.cells.set_state(goal, 1)
	assert_true(cmd.order_nearest(goal).is_empty(), "a clean block cannot cancel an active route")
	crew.cells.set_state(goal, 0)
	crew.cells.set_junk(goal, 1.0)
	assert_false(crew._claimed.has(goal))
	var first := cmd.order_nearest(goal)
	assert_false(first.is_empty())
	if first.is_empty():
		return
	assert_eq(int(first.job), goal)
	assert_eq(crew._claimed[goal], first.name)
	var next := cmd.order_nearest(goal)
	assert_true(next.is_empty() or next.name == first.name)
	assert_eq(crew._claimed[goal], first.name)
	assert_eq(crew.robots().filter(func(x: Dictionary) -> bool: return int(x.job) == goal).size(), 1)


func test_command_dispatch_uses_the_reticle_without_painting(device: String = use_parameters(["keyboard", "pad", "mouse"])) -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var cmd := _painter(crew, goal)
	crew.cells.set_state(goal, 0)
	crew.cells.set_junk(goal, 1.0)
	assert_false(crew._claimed.has(goal))
	var center := get_viewport().get_visible_rect().size * 0.5
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(14, 0)
	cmd._unhandled_input(motion)
	assert_false(cmd.centered())
	match device:
		"keyboard":
			var pan := Settings._key(KEY_W)
			pan.pressed = true
			cmd._unhandled_input(pan)
			assert_true(cmd.centered())
			var key := Settings._key(KEY_V)
			key.pressed = true
			key.echo = true
			cmd._unhandled_input(key)
			assert_false(crew._claimed.has(goal), "held keys cannot dispatch again")
			key.echo = false
			cmd._unhandled_input(key)
			assert_false(cmd.using_pad)
		"pad":
			cmd.cam.input_enabled = false
			_pad_edge(cmd, JOY_BUTTON_RIGHT_STICK)
			assert_false(crew._claimed.has(goal), "a menu blocks orders")
			cmd.cam.input_enabled = true
			_pad_edge(cmd, JOY_BUTTON_RIGHT_STICK)
			assert_true(cmd.using_pad)
		"mouse":
			_mouse_edge(cmd, center, MOUSE_BUTTON_MIDDLE, true)
			_mouse_edge(cmd, center, MOUSE_BUTTON_MIDDLE, false)
	assert_eq(crew.robots().filter(func(u: Dictionary) -> bool: return int(u.job) == goal).size(), 1)
	assert_true(crew._claimed.has(goal))
	assert_false(cmd.zone_here())
	assert_false(cmd.cam.lens_view)
	var name_ := str(crew._claimed[goal])
	var lines := CommandOverlay.hint_lines(cmd)
	assert_string_contains(lines[0], name_)
	assert_string_contains(lines[0], "On my way")
	cmd._dispatch(goal)
	assert_eq(crew._claimed[goal], name_)
	assert_string_contains(cmd.dispatch_hint, "Already assigned")
	assert_eq(CommandOverlay.hint_lines(cmd)[2], lines[2])
	cmd._dispatch(-1)
	assert_string_contains(cmd.dispatch_hint, "Pick a block")
	cmd._process(2.1)
	assert_eq(cmd.dispatch_hint, "")


## The stick's click may do something else in play: in Juno's view it still sends the robot.
func test_a_button_reused_in_play_still_sends_from_the_command_view() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var cmd := _painter(crew, goal)
	crew.cells.set_state(goal, 0)
	crew.cells.set_junk(goal, 1.0)
	assert_true(bool(Settings.bind("jump", Settings._joy(JOY_BUTTON_RIGHT_STICK))["ok"]))
	_pad_edge(cmd, JOY_BUTTON_RIGHT_STICK)
	assert_true(crew._claimed.has(goal))
	Settings.reset_bindings()


func test_command_hints_follow_pad_family_and_live_dispatch_binding() -> void:
	var style := Settings.glyph_style
	var original := InputMap.action_get_events("cmd_send")
	var cmd := _painter(_crew(), 100)
	cmd.crew.units.append({"role": "water"})
	cmd.using_pad = true
	Settings.glyph_style = PadGlyphs.Style.PLAYSTATION
	var hints := CommandOverlay.hint_lines(cmd)
	assert_string_contains(hints[1], "Cross")
	assert_string_contains(hints[1], "Square")
	assert_string_contains(hints[2], "Triangle")
	assert_string_contains(hints[2], "R3")
	Settings.glyph_style = PadGlyphs.Style.SWITCH
	hints = CommandOverlay.hint_lines(cmd)
	assert_string_contains(hints[1], "Hold B")
	assert_string_contains(hints[1], "Hold Y")
	assert_string_contains(hints[2], "X ·")
	assert_string_contains(hints[2], "RS")
	cmd.crew.units.pop_back()
	Settings.set_binding("cmd_send", Settings._joy(JOY_BUTTON_X))
	assert_null(SphereCommand.dispatch_binding(true), "erase still owns this button")
	_pad_edge(cmd, JOY_BUTTON_A)
	assert_true(cmd.zone_here())
	_pad_edge(cmd, JOY_BUTTON_X)
	assert_false(cmd.zone_here())
	cmd.using_pad = false
	var key := Settings._key(KEY_I)
	Settings.set_binding("cmd_send", key)
	assert_eq(Settings.event_label(SphereCommand.dispatch_binding(false)), Settings.event_label(key))
	assert_false(" ".join(CommandOverlay.hint_lines(cmd)).contains(Settings.event_label(key) + " "), "only the few shown keys are ever named")
	Settings.set_binding("cmd_send", Settings._key(KEY_MINUS))
	assert_null(SphereCommand.dispatch_binding(false), "the robot count still owns minus")
	Settings._set_events("cmd_send", original)
	Settings.glyph_style = style


## [audit] - / + in Juno's view never fails silently: with no zone, or nothing to change, it says why.
func test_count_keys_explain_when_they_cannot_change_anything() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var cmd := _painter(crew, goal)
	assert_false(cmd.zone_here())
	cmd.change_count(1)
	assert_string_contains(cmd.dispatch_hint, "Paint a zone first")
	assert_string_contains(CommandOverlay.hint_lines(cmd)[0], "Paint a zone first")
	cmd._process(2.1)
	assert_eq(cmd.dispatch_hint, "", "the hint fades like the dispatch hints")
	crew.set_zone_cell("clean", goal, true)
	assert_true(cmd.zone_here())
	assert_eq(cmd.count_now(), [0, 3], "all three by default")
	cmd.change_count(1)
	assert_string_contains(cmd.dispatch_hint, "already assigned", "+ past all says so")
	assert_eq(cmd.count_now(), [0, 3])
	cmd.change_count(-1)
	assert_eq(cmd.dispatch_hint, "", "a change that works shows no refusal")
	cmd.change_count(-1)
	assert_eq(cmd.count_now(), [1, 3])
	cmd.change_count(-1)
	assert_string_contains(cmd.dispatch_hint, "At least one", "- below one says so")
	assert_eq(cmd.count_now(), [1, 3])


func test_drag_one_worker_without_panning_painting_or_stealing_a_claim() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var cmd := _painter(crew, goal)
	crew.cells.set_state(goal, 0)
	crew.cells.set_junk(goal, 1.0)
	var chosen: Dictionary = fixture[1][2]
	var other: Dictionary = fixture[1][0]
	var old_job := int(chosen.job)
	var center := get_viewport().get_visible_rect().size * 0.5
	var dot := center + Vector2(88, 42)
	cmd.overlay.dots.append({"unit": chosen, "pos": dot})
	var focus := cmd.cam.command_focus
	var motion := InputEventMouseMotion.new()
	motion.position = center
	_mouse_edge(cmd, dot, MOUSE_BUTTON_LEFT, true)
	assert_true(is_same(cmd.drag_worker, chosen))
	cmd._unhandled_input(motion)
	cmd.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, false)
	assert_eq(int(chosen.job), old_job)
	assert_false(crew.is_claimed(goal))
	_mouse_edge(cmd, dot, MOUSE_BUTTON_LEFT, true)
	cmd._unhandled_input(motion)
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, false)
	assert_true(cmd.drag_worker.is_empty())
	assert_eq(cmd.cam.command_focus, focus)
	assert_eq(cmd.painted_now, 0)
	assert_eq(int(chosen.job), goal, "the selected worker, even when another one is closer")
	assert_eq(crew._claimed.get(goal, ""), chosen.name)
	var other_job := int(other.job)
	crew.order(other, goal)
	assert_eq(int(other.job), other_job)
	assert_eq(crew._claimed.get(goal, ""), chosen.name)
	var far := _g.cell_at(-_g.centers[100])
	for neighbor: int in _g.neighbors(far):
		crew.cells.set_state(neighbor, 5)
	var path := crew.route(crew.unit_cell(chosen), far)
	assert_true(path.is_empty() or path[-1] != far, "the water isolates the destination")
	crew.order(chosen, far)
	assert_eq(int(chosen.job), goal, "reject unreachable orders before releasing the old job")
	assert_eq(crew._claimed.get(goal, ""), chosen.name)


func test_drag_cleaners_row_dispatches_one_local_worker_without_paint() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var goal: int = fixture[2]
	var cmd := _painter(crew, goal)
	crew.units.reverse()
	crew.cells.set_state(goal, 0)
	crew.cells.set_junk(goal, 1.0)
	var center := get_viewport().get_visible_rect().size * 0.5
	var row := Rect2(20, 155, 180, 22)
	cmd.overlay.worker_rows["clean"] = row
	var focus := cmd.cam.command_focus
	_mouse_edge(cmd, row.get_center(), MOUSE_BUTTON_LEFT, true)
	assert_eq(cmd.drag_role, "clean")
	assert_true(cmd.drag_worker.is_empty(), "defer choosing a robot until drop")
	var motion := InputEventMouseMotion.new()
	motion.position = center
	cmd._unhandled_input(motion)
	_mouse_edge(cmd, center, MOUSE_BUTTON_LEFT, false)
	assert_eq(crew._claimed.get(goal), fixture[1][0].name)
	assert_eq(cmd.painted_now, 0)
	assert_eq(cmd.cam.command_focus, focus)


func test_click_cleaners_row_sends_nearest_then_respects_count_and_claims() -> void:
	var fixture := _three_and_a_zone()
	var crew: SphereCrew = fixture[0]
	var us: Array = fixture[1]
	var goal: int = fixture[2]
	var cmd := _painter(crew, goal)
	for worker: Dictionary in us:
		crew._drop_job(worker)
		worker.mode = "idle"
	crew.units.reverse()
	var row := Rect2(20, 155, 180, 22)
	cmd.overlay.worker_rows["clean"] = row
	var click := func() -> void:
		_mouse_edge(cmd, row.get_center(), MOUSE_BUTTON_LEFT, true)
		_mouse_edge(cmd, row.get_center(), MOUSE_BUTTON_LEFT, false)
	click.call()
	assert_string_contains(cmd.dispatch_hint, "Select")
	crew.cells.set_state(goal, 0)
	crew.cells.set_junk(goal, 1.0)
	crew.set_zone_cell("clean", goal, true)
	crew.set_zone_count("clean", 1)
	click.call()
	assert_eq(crew._claimed.get(goal), us[0].name)
	var other := crew.unit_cell(us[1])
	crew.cells.set_state(other, 0)
	crew.cells.set_junk(other, 1.0)
	crew.set_zone_cell("clean", other, true)
	click.call()
	assert_false(crew.is_claimed(other))
	crew.set_zone_count("clean", 2)
	click.call()
	assert_eq(crew._claimed.get(other), us[1].name)
	assert_eq(crew._claimed.get(goal), us[0].name)
	assert_eq(cmd.painted_now, 0)
	assert_eq(cmd.drag_role, "")


func test_new_single_order_rechecks_a_deferred_but_reachable_hex() -> void:
	var setup := _three_and_a_zone()
	var crew: SphereCrew = setup[0]
	var target: int = setup[2]
	crew._skip[target] = crew._t + 60.0
	crew.set_zone_count("clean", 1)
	crew.set_zone_cell("clean", target, true)
	_run(crew, 1.0)
	var called := crew.robots().filter(crew.is_called)
	assert_eq(called.size(), 1)
	assert_eq(called[0].job, target)
	assert_eq(crew._claimed.get(target), called[0].name)
