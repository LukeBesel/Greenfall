class_name WalkInput
extends RefCounted
## Input edge cases played with real key, mouse, trackpad and controller events, the way a child
## presses them: keys held while a screen opens and closes, a button that opens a screen and
## closes it again, presses spammed, the camera zoomed with a mouse wheel and a MacBook trackpad.
## --walk-input (headless, `-- --fresh --orbit --no-intro --glim --orbit-sled=1`): prints
## [walk-input] lines, exit 1 on a failure. tools/check_exit.sh runs it with the tests.

const TAG: String = "[walk-input]"

static var _fails: Array[String] = []
static var _tree: SceneTree
static var _so: SliceOrbit
static var _w: Node
static var _p: Patch


static func run_dev(so: SliceOrbit) -> void:
	_so = so
	_w = so.w
	_tree = _w.get_tree()
	WalkHome._bind(so)
	if not await WalkHome._wait_world():
		print("%s FAIL: the world did not come up" % TAG)
		_tree.quit(1)
		return
	_p = _w.get("patch") as Patch
	for k: int in 240:
		if WalkScreens._input_on() if WalkScreens._p != null else false:
			break
		WalkScreens._p = _p
		WalkScreens._so = so
		WalkScreens._w = _w
		WalkScreens._tree = _tree
		await _secs(0.5)
	WalkHome._base_state()
	await _secs(1.0)
	_check(WalkScreens._input_on(), "play: Lumi takes input")
	for step: Callable in [_held_across_map, _glim_close, _sled_use, _zoom, _bumpers, _bench_spam, _jump_spam, _keyboard_bale]:
		await _reset()
		await step.call()
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), "; ".join(_fails)]])
	_tree.quit(0 if _fails.is_empty() else 1)


## W held while the map opens, let go while it is up: when it closes, Lumi stands.
static func _held_across_map() -> void:
	WalkGoals._send("move_forward", true)
	await _secs(0.4)
	await WalkScreens._tap("open_globe")
	await _secs(0.3)
	WalkGoals._send("move_forward", false)
	await _secs(0.3)
	await WalkScreens._tap("open_globe")
	await _secs(0.3)
	var a: Vector3 = _p.global_position
	await _secs(0.6)
	var moved: float = a.distance_to(_p.global_position)
	_check(moved < 0.05 and WalkScreens._open().is_empty(), "W let go under the map: after it closes Lumi stands (moved %.2f m; %s)" % [moved, WalkScreens._state()])


static func _glim_director() -> GlimDirector:
	for n: Node in _w.get_children():
		if n is GlimDirector:
			return n as GlimDirector
	return null


## Hold F: Glim's panel. Tap F again: it closes, and nothing else happens (no scan, no "still
## scanning" refusal), and it does not open again.
static func _glim_close() -> void:
	var gd: GlimDirector = _glim_director()
	if gd == null or not Glim.is_found():
		_check(false, "Juno is found (run with --glim)")
		return
	await _secs(9.0)  # any earlier scan's cool-down is over
	var scans0: int = int(GameState.stats.get("glim_scans", 0))
	WalkGoals._send("glim_scan", true)
	await _secs(0.8)
	WalkGoals._send("glim_scan", false)
	await _secs(0.3)
	_check(gd.panel.is_open, "F held: Juno's panel opens (%s)" % WalkScreens._state())
	await WalkScreens._tap("glim_scan")
	await _secs(0.8)
	var scans1: int = int(GameState.stats.get("glim_scans", 0))
	_check(not gd.panel.is_open and not _tree.paused, "F tapped: Juno's panel closes (%s)" % WalkScreens._state())
	_check(scans1 == scans0, "the F that closed the panel did not also scan (%d scans)" % (scans1 - scans0))
	# Held F through the close (Esc closes it while F is still down): it does not open again.
	WalkGoals._send("glim_scan", true)
	await _secs(0.8)
	_check(gd.panel.is_open, "F held again: the panel opens")
	await WalkScreens._tap("pause")
	await _secs(1.0)
	_check(not gd.panel.is_open, "Esc with F still down: the panel stays shut (%s)" % WalkScreens._state())
	WalkGoals._send("glim_scan", false)
	await _secs(0.5)
	var scans2: int = int(GameState.stats.get("glim_scans", 0))
	_check(scans2 == scans0 and not gd.panel.is_open, "letting go of F after that: no scan, nothing opens (%d scans; %s)" % [scans2 - scans0, WalkScreens._state()])
	if gd.panel.is_open:
		gd.panel.close_panel()


## E by the parked sled with a bale in reach: E gets on the sled, and only that.
static func _sled_use() -> void:
	var sled: HoverSled = _so.sites.sled if _so.sites else null
	if sled == null or HoverSled.owned_tier() <= 0:
		_check(false, "a sled is owned (run with --orbit-sled=1)")
		return
	if sled.mounted:
		sled.dismount()
	var at: Vector3 = _p.global_position
	var fwd: Vector3 = _p.forward()
	sled.global_position = at + fwd * 1.6
	await _secs(0.3)
	var c: JunkCube = _bale_at(at - fwd * 0.9)
	await _secs(1.5)
	_check(_p.nearest_loose_cube() == c, "a bale lies in reach")
	await WalkScreens._tap("interact")
	await _secs(0.4)
	_check(sled.mounted, "E by the sled: Lumi gets on")
	_check(_p.carried.is_empty(), "the same E did not also pick up the bale (carrying %d)" % _p.carried.size())
	for b: JunkCube in _p.carried.duplicate():
		_p.place_top_cube()
	await _secs(0.3)
	await WalkScreens._tap("interact")
	await _secs(0.4)
	_check(not sled.mounted, "E on the sled: Lumi gets off")
	_check(_p.carried.is_empty(), "the E that got him off did not also pick up the bale (carrying %d)" % _p.carried.size())
	for b: JunkCube in _p.carried.duplicate():
		_p.place_top_cube()
	# A controller: A is use and hop. Getting off with A is not also a hop.
	await WalkScreens._tap("interact")
	await _secs(0.4)
	_check(sled.mounted, "E: on the sled again")
	var hops: Array[int] = [0]
	var count := func() -> void: hops[0] += 1
	_p.sphere_motor.jumped.connect(count)
	await WalkScreens._pad_tap("interact")
	await _secs(0.8)
	_check(not sled.mounted and hops[0] == 0 and _p.carried.is_empty(), "A on the sled: Lumi gets off, and does not hop or pick up (mounted %s, %d hops, carrying %d)" % [str(sled.mounted), hops[0], _p.carried.size()])
	_p.sphere_motor.jumped.disconnect(count)
	for b: JunkCube in _p.carried.duplicate():
		_p.place_top_cube()
	# Riding, a screen up: E belongs to the screen, not the sled.
	if not sled.mounted:
		await WalkScreens._tap("interact")
		await _secs(0.4)
	for key: String in ["open_globe", "open_codex"]:
		await WalkScreens._tap(key)
		await _secs(0.5)
		var st: String = WalkScreens._state()
		await WalkScreens._tap("interact")
		await _secs(0.4)
		_check(sled.mounted, "riding, %s up (%s): E does not throw Lumi off the sled" % [key, st])
		await WalkScreens._reset()
		if not sled.mounted:
			sled.global_position = _p.global_position + _p.forward() * 1.6
			await _secs(0.2)
			await WalkScreens._tap("interact")
			await _secs(0.4)
	if sled.mounted:
		sled.dismount()
	c.queue_free()


static func _bale_at(pos: Vector3) -> JunkCube:
	var at: Vector3 = _so.globe.terrain.ground(pos.normalized())
	var c: JunkCube = JunkCube.create(BigNum.new(5.0), {"fill": 1.0, "colors": [Color(0.6, 0.5, 0.4)]})
	_w.add_child(c)
	c.global_transform = Transform3D(_p.global_basis, at + _p.up() * 0.5)
	return c


## The camera zooms with the wheel (to its limits and no further) and with two fingers / a pinch
## on a trackpad.
static func _zoom() -> void:
	var cam: SphereCam = _so.cam
	var d0: float = cam.distance
	for k: int in 30:
		_wheel(MOUSE_BUTTON_WHEEL_UP)
		await _tree.process_frame
	_check(is_equal_approx(cam.distance, cam.min_distance), "wheel up x30: the camera stops at its nearest (%.2f)" % cam.distance)
	for k: int in 40:
		_wheel(MOUSE_BUTTON_WHEEL_DOWN)
		await _tree.process_frame
	_check(is_equal_approx(cam.distance, cam.max_distance), "wheel down x40: the camera stops at its farthest (%.2f)" % cam.distance)
	cam.distance = d0
	var pan := InputEventPanGesture.new()  # two fingers on a MacBook trackpad, pushed up = zoom in
	pan.position = Vector2(480, 270)
	pan.delta = Vector2(0.0, -2.0)
	for k: int in 6:
		_tree.root.push_input(pan.duplicate(), true)
		await _tree.process_frame
	_check(cam.distance < d0 - 0.2, "two fingers up on a trackpad: the camera comes closer (%.2f -> %.2f)" % [d0, cam.distance])
	var d1: float = cam.distance
	pan.delta = Vector2(0.0, 2.0)
	for k: int in 12:
		_tree.root.push_input(pan.duplicate(), true)
		await _tree.process_frame
	_check(cam.distance > d1 + 0.2, "two fingers down: the camera backs off (%.2f -> %.2f)" % [d1, cam.distance])
	var d2: float = cam.distance
	var mag := InputEventMagnifyGesture.new()  # pinch out = closer
	mag.position = Vector2(480, 270)
	mag.factor = 1.2
	for k: int in 4:
		_tree.root.push_input(mag.duplicate(), true)
		await _tree.process_frame
	_check(cam.distance < d2 - 0.2, "pinch out on a trackpad: the camera comes closer (%.2f -> %.2f)" % [d2, cam.distance])
	cam.distance = d0


## Plant tool found (the hotbar has two tools): a bumper tapped picks the next tool, held it
## zooms the camera (ui/hotbar.gd); Ctrl + wheel still zooms.
static func _bumpers() -> void:
	var had: bool = bool(GameState.flags.get("seeds_unlocked", false))
	GameState.flags["seeds_unlocked"] = true
	await _secs(0.3)
	var cam: SphereCam = _so.cam
	var d0: float = cam.distance
	var t0: int = int(_p.tool)
	await _pad_button(JOY_BUTTON_RIGHT_SHOULDER, 0.1)
	await _secs(0.3)
	if AutoGrow.on():  # planting is gone (owner item 117): the scoop is the only tool, so the bumpers are the camera's zoom keys
		_check(int(_p.tool) == t0 and cam.distance < d0 - 0.05, "RB tapped: the scoop is the only tool and stays (%d -> %d), the camera comes one step closer (%.2f -> %.2f)" % [t0, int(_p.tool), d0, cam.distance])
	else:
		_check(int(_p.tool) != t0 and is_equal_approx(cam.distance, d0), "RB tapped: the next tool (%d -> %d), the camera stays (%.2f)" % [t0, int(_p.tool), cam.distance])
	await _pad_button(JOY_BUTTON_LEFT_SHOULDER, 0.1)
	await _secs(0.3)
	_check(int(_p.tool) == t0, "LB tapped: back to the first tool")
	if AutoGrow.on():
		_check(absf(cam.distance - d0) < 0.2, "LB tapped: the camera steps back out (%.2f, was %.2f)" % [cam.distance, d0])
		cam.distance = d0
		await _secs(0.2)
	await _pad_button(JOY_BUTTON_RIGHT_SHOULDER, 1.2)
	await _secs(0.3)
	_check(cam.distance < d0 - 0.3 and int(_p.tool) == t0, "RB held: the camera comes closer, the tool stays (%.2f -> %.2f, tool %d)" % [d0, cam.distance, int(_p.tool)])
	var d1: float = cam.distance
	await _pad_button(JOY_BUTTON_LEFT_SHOULDER, 1.2)
	await _secs(0.3)
	_check(cam.distance > d1 + 0.3 and int(_p.tool) == t0, "LB held: the camera backs off (%.2f -> %.2f)" % [d1, cam.distance])
	cam.distance = d0
	for k: int in 3:
		_wheel(MOUSE_BUTTON_WHEEL_UP, true)
		await _tree.process_frame
	_check(cam.distance < d0 - 0.3 and int(_p.tool) == t0, "Ctrl + wheel: the camera zooms, the tool stays (%.2f -> %.2f)" % [d0, cam.distance])
	cam.distance = d0
	GameState.flags["seeds_unlocked"] = had
	if _p.tool != t0:
		_p.set_tool(t0)


static func _pad_button(b: JoyButton, hold: float) -> void:
	await _tree.physics_frame
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.device = 0
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		if down:
			await _secs(hold)


static func _wheel(b: MouseButton, ctrl: bool = false) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = b
		e.pressed = down
		e.ctrl_pressed = ctrl
		e.factor = 1.0
		e.position = Vector2(480, 270)
		_tree.root.push_input(e, true)


## E spammed at the bench: one screen, which Esc closes, and play comes back.
static func _bench_spam() -> void:
	var b: Vector3 = _so.bench_position()
	var gp: Vector3 = _so.globe.terrain.ground(b.normalized())
	var off: Vector3 = _so.globe.terrain.ground((b + WalkHome._north(b) * 2.0).normalized()) - gp
	WalkHome._stand(gp + off.normalized() * 1.8, b)
	await _secs(0.3)
	for k: int in 6:
		await _quick_tap("interact")
	await _secs(0.6)
	_check(WalkScreens._open().size() == 1, "E x6 at the bench: one screen (%s)" % WalkScreens._state())
	for k: int in 3:
		if WalkScreens._open().is_empty():
			break
		await WalkScreens._tap("pause")
		await _secs(0.5)
	_check(WalkScreens._open().is_empty() and not _tree.paused and WalkScreens._input_on(), "Esc: the bench closes, play comes back (%s)" % WalkScreens._state())


## Space spammed: hops, never stuck in the air, back on the ground after.
static func _jump_spam() -> void:
	var m: SphereMotor = _p.sphere_motor
	for k: int in 12:
		await _quick_tap("jump")
	await _secs(1.5)
	_check(not m.hopping, "Space x12: Lumi is back on the ground")
	var a: Vector3 = _p.global_position
	await _secs(0.5)
	_check(a.distance_to(_p.global_position) < 0.05, "and stands still (moved %.2f m)" % a.distance_to(_p.global_position))


## Exercise the same physical keys the Mac prompts teach, without a mouse.
## Stage a small load if the reset spot has no loose material within reach.
static func _keyboard_bale() -> void:
	var hold := Settings.hold_to_scoop
	Settings.hold_to_scoop = true
	await _send_key(KEY_X, true)
	_check(_p.input.scoop_held(), "X holds the scoop")
	await _send_key(KEY_X, false)
	_check(not _p.input.scoop_held(), "releasing X stops the scoop")
	Settings.hold_to_scoop = hold
	if _p.compartment.reserved_fill() <= 0.0001:
		_p.compartment.add("metal", 2.0)
	var before := int(GameState.stats.get("cubes_made", 0))
	await _send_key(KEY_C, true)
	await _send_key(KEY_C, false)
	await _secs(Patch.CUBE_TIME + 0.5)
	_check(int(GameState.stats.get("cubes_made", 0)) == before + 1, "C makes exactly one bale")


static func _send_key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _tree.physics_frame
	await _tree.physics_frame


static func _quick_tap(action: String) -> void:
	var src: InputEvent = WalkGoals._event(action)
	for down: bool in [true, false]:
		await _send_key((src as InputEventKey).physical_keycode, down)


static func _reset() -> void:
	await WalkScreens._reset()


static func _check(ok: bool, what: String) -> void:
	if what == "":
		return
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


static func _secs(s: float) -> void:
	await _tree.create_timer(s, true, false, true).timeout
