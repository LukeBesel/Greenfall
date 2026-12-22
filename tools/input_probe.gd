class_name InputProbe
extends Node
## [input] How the controls feel in play, measured headless with real input events through the
## game's own chain (Input -> SphereInput -> Patch -> SphereMotor):
##   stick    the move stick's shape: dead zone, full-speed edge, curve, direction kept, a worn
##            stick at rest, the spring's overshoot when it is let go, keys on a diagonal;
##   trigger  RT as the scoop: a finger resting on it, the hysteresis;
##   jump     how long before landing a press still hops, how long after gliding off an edge;
##   use      how long before a bale is in reach E still picks it up (and A on a pad does not);
##   scoop    Hold and Toggle (tap, long press), a screen in between, the click that closed one;
##   stuck    leaving the window with W held, a press with nothing behind it when a screen opens;
##   mouse    the same turn at 30..240 fps and at any window / interface scale, the camera jump
##            after focus comes back (moves dropped, clicks kept).
## Run: godot --headless --path . res://tools/input_probe.tscn   ([input-probe] lines, exit 1 on a
## failure). tests/test_input_feel.gd asserts on the same measurements.

const TAG: String = "[input-probe]"
const R: float = 1840.0

var _fails: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree: SceneTree = get_tree()
	await tree.process_frame
	await tree.process_frame
	var hz: int = Engine.physics_ticks_per_second
	var c: Dictionary = InputFeel.cfg()
	print("%s physics %d Hz; data/patch.json input: %s" % [TAG, hz, JSON.stringify(c)])
	# --- the stick -------------------------------------------------------------------------
	print("%s stick: length -> walk share (old: Input.get_vector, radial dead zone 0.25, straight, no edge)" % TAG)
	for row: Array in stick_table():
		print("%s   %.2f -> old %.2f  new %.2f" % [TAG, row[0], row[1], row[2]])
	var dir: Dictionary = stick_direction()
	_check(float(dir["new_err_deg"]) < 0.01, "a slight diagonal keeps its direction (%.1f degrees off; a per-axis dead zone: %.1f)" % [float(dir["new_err_deg"]), float(dir["square_err_deg"])])
	var rest: Dictionary = stick_rest()
	_check(float(rest["new"]) == 0.0, "a worn stick resting at 0.15 off centre: Lumi still (%.2f)" % float(rest["new"]))
	var full: float = float(stick_table().filter(func(r: Array) -> bool: return is_equal_approx(r[0], 0.93))[0][2])
	_check(full >= 0.999, "a stick that only reaches 0.93 gives full speed (%.2f, old %.2f)" % [full, maxf(0.0, (0.93 - 0.25) / 0.75)])
	var snap: Dictionary = snapback()
	_check(float(snap["new_back"]) == 0.0, "let go from full: the spring's overshoot (to -0.3) moves him back %.2f (unfiltered %.2f)" % [float(snap["new_back"]), float(snap["raw_back"])])
	_check(float(snap["flick"]) > 0.9, "a real flick the other way goes through at once (%.2f)" % float(snap["flick"]))
	var lumi: Patch = await make_lumi(tree)
	var kb: Dictionary = await keys_diagonal(tree, lumi)
	_check(absf(float(kb["w"]) - 1.0) < 0.001 and absf(float(kb["wd"]) - 1.0) < 0.001, "keys: W %.3f, W+D %.3f (a diagonal is no faster)" % [float(kb["w"]), float(kb["wd"])])
	_check(absf(float(kb["pad_diag"]) - 1.0) < 0.001, "pad: the stick full into a corner %.3f" % float(kb["pad_diag"]))
	# --- the trigger -----------------------------------------------------------------------
	var tr_: Dictionary = await trigger(tree, lumi)
	_check(int(tr_["rest_new"]) == 0, "RT, a finger resting on it (0.18..0.28): scoop flickers %d times (old dead zone: %d)" % [int(tr_["rest_new"]), int(tr_["rest_old"])])
	_check(bool(tr_["hyst"]), "RT pressed to 0.35 scoops, eased to 0.2 keeps scooping, 0.1 lets go")
	# --- the hop ---------------------------------------------------------------------------
	var lead: Dictionary = await jump_buffer_sweep(tree, lumi, [4, 8, 12, 14, 15, 16, 17, 18, 20])
	print("%s jump: press k ticks before landing -> hops on landing: %s" % [TAG, str(lead["table"])])
	_check(float(lead["max_ms"]) >= 120.0, "a hop pressed up to %.0f ms before landing still fires (none at %.0f ms)" % [float(lead["max_ms"]), float(lead["miss_ms"])])
	var coy: Dictionary = await coyote_sweep(tree, lumi, [2, 6, 10, 12, 13, 14, 15, 16, 18, 22])
	print("%s coyote: press k ticks after he last touched the ground (gliding off an edge) -> hops: %s" % [TAG, str(coy["table"])])
	_check(float(coy["max_ms"]) >= 100.0, "a hop pressed up to %.0f ms after gliding off an edge still fires (none at %.0f ms)" % [float(coy["max_ms"]), float(coy["miss_ms"])])
	# --- use -------------------------------------------------------------------------------
	var use: Dictionary = await use_buffer_sweep(tree, lumi, [0, 2, 6, 10, 14, 16, 18, 20, 24])
	print("%s use: E pressed k ticks before a bale is in reach -> picked up: %s" % [TAG, str(use["table"])])
	_check(float(use["max_ms"]) >= 120.0, "E pressed up to %.0f ms before the bale is in reach still picks it up (not at %.0f ms; before: only on the same tick)" % [float(use["max_ms"]), float(use["miss_ms"])])
	_check(bool(use["once"]), "a picked-up bale stays in hand (the buffered press acts once)")
	var pad_a: Dictionary = await pad_a_no_late_use(tree, lumi)
	_check(bool(pad_a["hopped"]) and not bool(pad_a["used"]), "A with nothing to use hops, and does not pick up a bale that turns up after")
	# --- the scoop -------------------------------------------------------------------------
	var sc: Dictionary = await scoop_modes(tree, lumi)
	for k: String in sc:
		_check(bool(sc[k]), "scoop: %s" % k)
	# --- stuck keys ------------------------------------------------------------------------
	var st: Dictionary = await stuck_keys(tree, lumi)
	for k: String in st:
		_check(bool(st[k]), "keys: %s" % k)
	# --- the mouse -------------------------------------------------------------------------
	var fps: Dictionary = await mouse_fps(tree)
	print("%s mouse: 600 px over 1 s -> camera turn (rad) by frame rate: %s" % [TAG, str(fps["table"])])
	_check(float(fps["spread"]) < 0.001, "the same turn at every frame rate (spread %.4f rad, smoothing off)" % float(fps["spread"]))
	_check(float(fps["spread_smooth"]) < 0.001, "and with Mouse smoothing on, once it has caught up (spread %.4f rad)" % float(fps["spread_smooth"]))
	var sc2: Dictionary = mouse_scale()
	print("%s mouse: 12 px of hand movement -> look units by window x interface scale: %s" % [TAG, str(sc2["table"])])
	_check(float(sc2["spread"]) < 0.001, "the same turn in a window, full screen and at any interface scale (old: %.1f..%.1f)" % [float(sc2["old_min"]), float(sc2["old_max"])])
	var se: Dictionary = await mouse_settle(tree)
	_check(int(se["cam_during"]) == 0 and int(se["dropped"]) >= 1, "focus back: the cursor's jump (%d moves) never reaches the camera" % int(se["dropped"]))
	_check(bool(se["click_kept"]), "the click that brings the window back still scoops (no lost click)")
	_check(int(se["cam_after"]) > 0, "and the mouse looks again %.0f ms later" % (InputFeel.num("settle_s") * 1000.0))
	lumi.queue_free()
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	tree.quit(0 if _fails.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


# --- events ---------------------------------------------------------------------------------------

static func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func mouse_btn(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func pad_btn(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Everything up, as at the start.
static func all_up() -> void:
	for k: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_E, KEY_X, KEY_SHIFT]:
		key(k, false)
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	pad_btn(JOY_BUTTON_A, false)
	for a: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_RIGHT]:
		axis(a, 0.0)
	InputGuard.release_all()


static func ticks(tree: SceneTree, n: int) -> void:
	for i: int in n:
		await tree.physics_frame


# --- the stick (no tree) ----------------------------------------------------------------------------

## [stick length, old walk share, new walk share].
static func stick_table() -> Array:
	var c: Dictionary = InputFeel.cfg()
	var out: Array = []
	for l: float in [0.05, 0.1, 0.15, 0.2, 0.25, 0.3, 0.4, 0.5, 0.7, 0.9, 0.93, 1.0]:
		var old: float = maxf(0.0, (l - 0.25) / 0.75)
		var nw: float = InputFeel.shape(Vector2(0, -l), float(c["stick_inner"]), float(c["stick_outer"]), float(c["stick_curve"])).length()
		out.append([l, snappedf(old, 0.01), snappedf(nw, 0.01)])
	return out


static func stick_direction() -> Dictionary:
	var c: Dictionary = InputFeel.cfg()
	var raw := Vector2(0.45, -0.2)  # a little right of straight on
	var nw: Vector2 = InputFeel.shape(raw, float(c["stick_inner"]), float(c["stick_outer"]), float(c["stick_curve"]))
	var sq := Vector2(raw.x if absf(raw.x) > 0.25 else 0.0, raw.y if absf(raw.y) > 0.25 else 0.0)  # per axis
	return {"new_err_deg": rad_to_deg(absf(raw.angle_to(nw))), "square_err_deg": rad_to_deg(absf(raw.angle_to(sq)))}


static func stick_rest() -> Dictionary:
	var s := InputFeel.Stick.new(InputFeel.cfg())
	var worst: float = 0.0
	for i: int in 120:
		var a: float = i * 0.37
		worst = maxf(worst, s.feed(Vector2(cos(a), sin(a)) * 0.15, 1.0 / 120.0).length())
	return {"new": worst}


## Full forward, then let go: the spring swings to -0.3 and -0.1 past the centre before it rests.
static func snapback() -> Dictionary:
	var c: Dictionary = InputFeel.cfg()
	var s := InputFeel.Stick.new(c)
	var dt: float = 1.0 / 120.0
	for i: int in 30:
		s.feed(Vector2(0, -1), dt)
	var back: float = 0.0
	var raw_back: float = 0.0
	for v: float in [-0.0, 0.3, 0.12, 0.04, 0.0]:  # +y is back
		var o: Vector2 = s.feed(Vector2(0, v), dt)
		back = maxf(back, o.y)
		raw_back = maxf(raw_back, InputFeel.shape(Vector2(0, v), float(c["stick_inner"]), float(c["stick_outer"]), float(c["stick_curve"])).y)
	var s2 := InputFeel.Stick.new(c)
	for i: int in 30:
		s2.feed(Vector2(0, -1), dt)
	var flick: float = s2.feed(Vector2(0, 1), dt).y
	return {"new_back": back, "raw_back": raw_back, "flick": flick}


# --- Lumi -------------------------------------------------------------------------------------------

static func make_lumi(tree: SceneTree) -> Patch:
	var lumi := Patch.new()
	lumi.input = SphereInput.new()
	lumi.enable_sphere(SphereSurface.new(R), null)
	tree.root.add_child(lumi)
	lumi.place_on_sphere(Vector3(0, R, 0), Vector3(0, 0, -1))
	await ticks(tree, 4)
	return lumi


static func _home(tree: SceneTree, lumi: Patch) -> void:
	all_up()
	(lumi.input as PlayerInput).enabled = true
	lumi.place_on_sphere(Vector3(0, R, 0), Vector3(0, 0, -1))
	for i: int in 240:
		await tree.physics_frame
		var m: SphereMotor = lumi.sphere_motor
		if i > 6 and m.grounded and absf(m.vv) < 0.05 and m.hv.length() < 0.05:
			break


static func keys_diagonal(tree: SceneTree, lumi: Patch) -> Dictionary:
	await _home(tree, lumi)
	var inp: SphereInput = lumi.input
	key(KEY_W, true)
	await ticks(tree, 2)
	var w: float = inp.get_world_move(0.0).length()
	key(KEY_D, true)
	await ticks(tree, 2)
	var wd: float = inp.get_world_move(0.0).length()
	key(KEY_W, false)
	key(KEY_D, false)
	axis(JOY_AXIS_LEFT_X, 0.72)
	axis(JOY_AXIS_LEFT_Y, -0.72)  # a round gate's corner: length 1.02
	await ticks(tree, 2)
	var pd: float = inp.get_world_move(0.0).length()
	all_up()
	await _home(tree, lumi)
	return {"w": w, "wd": wd, "pad_diag": pd}


## RT: a resting finger (0.18..0.28) and a press eased off. Counts how often the scoop flips.
static func trigger(tree: SceneTree, lumi: Patch) -> Dictionary:
	await _home(tree, lumi)
	var inp: SphereInput = lumi.input
	var flips_new: int = 0
	var flips_old: int = 0
	var was_new: bool = false
	var was_old: bool = false
	for i: int in 60:
		axis(JOY_AXIS_TRIGGER_RIGHT, 0.18 if i % 3 == 0 else (0.28 if i % 3 == 1 else 0.23))
		await tree.physics_frame
		var n: bool = inp.scoop_held()
		var o: bool = Input.get_action_raw_strength("scoop") >= 0.25  # the old reading: the action's dead zone 0.25
		flips_new += int(n != was_new)
		flips_old += int(o != was_old)
		was_new = n
		was_old = o
	var seq: Array = []
	for v: float in [0.35, 0.2, 0.1]:
		axis(JOY_AXIS_TRIGGER_RIGHT, v)
		await ticks(tree, 2)
		seq.append(inp.scoop_held())
	all_up()
	await ticks(tree, 2)
	return {"rest_new": flips_new, "rest_old": flips_old, "hyst": seq == [true, true, false]}


## The longest press-before-landing that still hops, from a sweep of `leads` (physics ticks).
static func jump_buffer_sweep(tree: SceneTree, lumi: Patch, leads: Array) -> Dictionary:
	var hz: float = Engine.physics_ticks_per_second
	var land: int = await _hop_once(tree, lumi, -1)
	var table: Dictionary = {}
	var best: int = 0
	var miss: int = 999
	for k: int in leads:
		var r: int = await _hop_once(tree, lumi, land - k)
		var hopped: bool = r == -2
		table["%d ms" % roundi(k * 1000.0 / hz)] = hopped
		if hopped:
			best = maxi(best, k)
		else:
			miss = mini(miss, k)
	return {"table": table, "max_ms": best * 1000.0 / hz, "miss_ms": miss * 1000.0 / hz, "land_tick": land}


## A held hop (Space let go just after the top). press_at >= 0: Space pressed again at that tick
## for 3 ticks; returns -2 if that press hopped again on landing. press_at < 0: returns the tick of
## the landing.
static func _hop_once(tree: SceneTree, lumi: Patch, press_at: int) -> int:
	await _home(tree, lumi)
	var m: SphereMotor = lumi.sphere_motor
	var hops: Array = [0]
	var cb: Callable = func() -> void: hops[0] += 1
	m.jumped.connect(cb)
	key(KEY_SPACE, true)
	var land: int = -1
	var up_at: int = -1
	var air: bool = false
	for t: int in 240:
		await tree.physics_frame
		if up_at < 0 and air and m.vv < 0.3:
			key(KEY_SPACE, false)
			up_at = t
		if t == press_at:
			key(KEY_SPACE, true)
		if press_at >= 0 and t == press_at + 3:
			key(KEY_SPACE, false)
		if not m.grounded:
			air = true
		elif air and land < 0:
			land = t
		if land >= 0 and t > land + 40:
			break
	key(KEY_SPACE, false)
	m.jumped.disconnect(cb)
	if press_at >= 0 and press_at <= up_at:
		push_warning("%s the press at tick %d came before Space was let go (tick %d)" % [TAG, press_at, up_at])
	if press_at < 0:
		return land
	return -2 if hops[0] >= 2 else land


static func _platform(tree: SceneTree) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.PROP
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 1.6, 4)
	cs.shape = box
	b.add_child(cs)
	tree.root.add_child(b)
	b.global_position = Vector3(0, R + 0.8, 1.0)  # its edge 1 m ahead of where Lumi stands
	return b


## The longest delay after he last touched the ground, gliding off an edge with W held, at which
## Space still hops then and there (not a press kept for the landing below).
static func coyote_sweep(tree: SceneTree, lumi: Patch, delays: Array) -> Dictionary:
	var hz: float = Engine.physics_ticks_per_second
	var plat: StaticBody3D = _platform(tree)
	await ticks(tree, 2)
	var table: Dictionary = {}
	var best: int = 0
	var miss: int = 999
	for k: int in delays:
		all_up()
		lumi.place_on_sphere(Vector3(0, R + 1.6, 0), Vector3(0, 0, -1))
		lumi.global_position = Vector3(0, R + 1.6, 0)
		await ticks(tree, 30)
		var m: SphereMotor = lumi.sphere_motor
		var hops: Array = [0]
		var hop_t: Array = [-1]
		var cb: Callable = func() -> void: hops[0] += 1
		m.jumped.connect(cb)
		key(KEY_W, true)
		var last_g: int = -1
		var off: bool = false
		var pressed: int = -1
		for t: int in 360:
			await tree.physics_frame
			if hops[0] > 0 and hop_t[0] < 0:
				hop_t[0] = t
			if m.grounded:
				last_g = t
			else:
				off = true
				if pressed < 0 and last_g >= 0 and t - last_g == k:
					key(KEY_SPACE, true)
					pressed = t
			if pressed >= 0 and t == pressed + 3:
				key(KEY_SPACE, false)
				key(KEY_W, false)
			if pressed >= 0 and t >= pressed + 4:
				break
		await ticks(tree, 2)
		m.jumped.disconnect(cb)
		var hopped: bool = pressed >= 0 and hop_t[0] >= 0 and hop_t[0] <= pressed + 3  # at once, not on the landing below
		table["%d ms" % roundi(k * 1000.0 / hz)] = hopped
		if hopped:
			best = maxi(best, k)
		else:
			miss = mini(miss, k)
	plat.queue_free()
	await _home(tree, lumi)
	return {"table": table, "max_ms": best * 1000.0 / hz, "miss_ms": miss * 1000.0 / hz}


static func _bale(tree: SceneTree, lumi: Patch) -> JunkCube:
	var b := JunkCube.new()
	b.freeze = true
	tree.root.add_child(b)
	b.global_position = lumi.global_position + lumi.forward() * 0.8
	return b


static func _clear_bales(tree: SceneTree, lumi: Patch) -> void:
	while not lumi.carried.is_empty():
		var c: JunkCube = lumi.carried.pop_back()  # (pop_carried_cube hands it to a world there is none of here)
		c.queue_free()
	for n: Node in tree.get_nodes_in_group("junk_cube"):
		n.queue_free()
	await ticks(tree, 2)


## E pressed (and let go) k ticks before a bale is put in reach: picked up?
static func use_buffer_sweep(tree: SceneTree, lumi: Patch, leads: Array) -> Dictionary:
	var hz: float = Engine.physics_ticks_per_second
	var table: Dictionary = {}
	var best: int = -1
	var miss: int = 999
	var once: bool = true
	for k: int in leads:
		await _home(tree, lumi)
		await _clear_bales(tree, lumi)
		if k == 0:
			_bale(tree, lumi)
		key(KEY_E, true)
		for t: int in 40:
			await tree.physics_frame
			if t == 3:
				key(KEY_E, false)
			if k > 0 and t == k:  # the press was on tick 0
				_bale(tree, lumi)
		var got: bool = lumi.carried.size() == 1
		await ticks(tree, 30)
		once = once and lumi.carried.size() == (1 if got else 0)
		table["%d ms" % roundi(k * 1000.0 / hz)] = got
		if got:
			best = maxi(best, k)
		else:
			miss = mini(miss, k)
	await _clear_bales(tree, lumi)
	return {"table": table, "max_ms": best * 1000.0 / hz, "miss_ms": miss * 1000.0 / hz, "once": once}


## A on a pad is "use" and the hop. With nothing to use it hops; a bale that turns up a moment
## later is not picked up by that same press.
static func pad_a_no_late_use(tree: SceneTree, lumi: Patch) -> Dictionary:
	await _home(tree, lumi)
	await _clear_bales(tree, lumi)
	var hops: Array = [0]
	var cb: Callable = func() -> void: hops[0] += 1
	lumi.sphere_motor.jumped.connect(cb)
	pad_btn(JOY_BUTTON_A, true)
	await ticks(tree, 2)
	_bale(tree, lumi)
	await ticks(tree, 3)
	pad_btn(JOY_BUTTON_A, false)
	await ticks(tree, 40)
	lumi.sphere_motor.jumped.disconnect(cb)
	var used: bool = not lumi.carried.is_empty()
	await _clear_bales(tree, lumi)
	await _home(tree, lumi)
	return {"hopped": hops[0] >= 1, "used": used}


static func scoop_modes(tree: SceneTree, lumi: Patch) -> Dictionary:
	var out: Dictionary = {}
	var inp: SphereInput = lumi.input
	var hold0: bool = Settings.hold_to_scoop
	await _home(tree, lumi)
	Settings.hold_to_scoop = true
	mouse_btn(MOUSE_BUTTON_LEFT, true)
	await ticks(tree, 2)
	var a: bool = inp.scoop_held()
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	await ticks(tree, 2)
	out["Hold: scoops while the button is down, stops when it is let go"] = a and not inp.scoop_held()
	# The click that closed a screen (pressed while it was open) does not scoop until let go.
	inp.enabled = false
	await ticks(tree, 2)
	mouse_btn(MOUSE_BUTTON_LEFT, true)
	await ticks(tree, 1)
	inp.enabled = true
	await ticks(tree, 4)
	var stray: bool = inp.scoop_held()
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	await ticks(tree, 2)
	mouse_btn(MOUSE_BUTTON_LEFT, true)
	await ticks(tree, 2)
	out["Hold: the click that closed a screen does not scoop; the next click does"] = not stray and inp.scoop_held()
	# Held through a film (the keys taken and given back): it goes on scooping.
	inp.enabled = false
	await ticks(tree, 3)
	inp.enabled = true
	await ticks(tree, 4)
	out["Hold: a scoop held through a film goes on after it"] = inp.scoop_held()
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	await ticks(tree, 2)
	Settings.hold_to_scoop = false
	await ticks(tree, 4)
	var hz: int = Engine.physics_ticks_per_second
	mouse_btn(MOUSE_BUTTON_LEFT, true)
	await ticks(tree, hz / 10)
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	await ticks(tree, 3)
	var on1: bool = inp.scoop_held()
	mouse_btn(MOUSE_BUTTON_LEFT, true)
	await ticks(tree, hz / 10)
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	await ticks(tree, 3)
	out["Toggle: a tap turns it on, the next tap off"] = on1 and not inp.scoop_held()
	mouse_btn(MOUSE_BUTTON_LEFT, true)
	await ticks(tree, hz * 6 / 10)
	var long_on: bool = inp.scoop_held()
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	await ticks(tree, 3)
	out["Toggle: a long press works as a hold (on while held, off when let go)"] = long_on and not inp.scoop_held()
	mouse_btn(MOUSE_BUTTON_LEFT, true)
	await ticks(tree, 3)
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	await ticks(tree, 3)
	var on2: bool = inp.scoop_held()
	inp.enabled = false
	await ticks(tree, 3)
	inp.enabled = true
	await ticks(tree, 4)
	out["Toggle: a screen or a film turns a toggled scoop off"] = on2 and not inp.scoop_held()
	# The pause menu stops the tree (no physics ticks): InputGuard still sees the keys go and come.
	mouse_btn(MOUSE_BUTTON_LEFT, true)
	await ticks(tree, 3)
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	await ticks(tree, 3)
	var on3: bool = inp.scoop_held()
	tree.paused = true
	inp.enabled = false
	for i: int in 3:
		await tree.process_frame
	inp.enabled = true
	await tree.process_frame
	await tree.process_frame
	tree.paused = false
	await ticks(tree, 3)
	out["Toggle: the pause menu (tree paused) turns it off as well"] = on3 and not inp.scoop_held()
	Settings.hold_to_scoop = hold0
	all_up()
	await ticks(tree, 2)
	return out


static func stuck_keys(tree: SceneTree, lumi: Patch) -> Dictionary:
	var out: Dictionary = {}
	var inp: SphereInput = lumi.input
	await _home(tree, lumi)
	var g: InputGuard = InputGuard.instance()
	key(KEY_W, true)
	await ticks(tree, 30)
	var walking: bool = lumi.sphere_motor.hv.length() > 3.0
	g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)  # the player switches window with W down
	await ticks(tree, 90)  # (W's key-up goes to the other window)
	out["leaving the window with W held: Lumi stops and stays stopped"] = walking and not Input.is_action_pressed("move_forward") \
		and inp.get_world_move(0.0) == Vector3.ZERO and lumi.sphere_motor.hv.length() < 0.05
	key(KEY_W, false)
	await ticks(tree, 2)
	key(KEY_W, true)
	await ticks(tree, 20)
	out["back in the window, W walks again"] = lumi.sphere_motor.hv.length() > 2.0
	key(KEY_W, false)
	# Toggle scoop on, then the window is left: off.
	var hold0: bool = Settings.hold_to_scoop
	Settings.hold_to_scoop = false
	await _home(tree, lumi)
	mouse_btn(MOUSE_BUTTON_LEFT, true)
	await ticks(tree, 3)
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	await ticks(tree, 3)
	var tog: bool = inp.scoop_held()
	g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await ticks(tree, 2)
	out["a toggled scoop is off after leaving the window"] = tog and not inp.scoop_held()
	g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	Settings.hold_to_scoop = hold0
	# A press with nothing behind it (made in code, or a touch button whose release never came).
	await _home(tree, lumi)
	Input.action_press("move_forward")
	await ticks(tree, 4)
	inp.enabled = false  # a screen opens
	await ticks(tree, 4)
	inp.enabled = true
	await ticks(tree, 30)
	out["a press with nothing behind it is let go when a screen opens"] = not Input.is_action_pressed("move_forward") and lumi.sphere_motor.hv.length() < 0.05
	# A key really held through a screen is not stuck: it is held.
	key(KEY_W, true)
	await ticks(tree, 4)
	inp.enabled = false
	await ticks(tree, 4)
	inp.enabled = true
	await ticks(tree, 30)
	out["W really held through a screen still walks after it"] = lumi.sphere_motor.hv.length() > 2.0
	all_up()
	await _home(tree, lumi)
	return out


# --- the mouse --------------------------------------------------------------------------------------

class _Target:
	extends Node3D


static func _cam(tree: SceneTree) -> SphereCam:
	var t := _Target.new()
	tree.root.add_child(t)
	t.global_position = Vector3(0, R + 300.0, 0)  # off on its own, away from anything to collide
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R + 300.0)
	cam.target = t
	tree.root.add_child(cam)
	cam.set_process(false)
	cam.reset_frame(Vector3(0, 0, -1))
	return cam


static func _yaw_of(cam: SphereCam) -> float:
	return Vector3(0, 0, -1).signed_angle_to(-cam.frame.z, Vector3.UP)


## 600 px of mouse over one second, in one motion event per frame, at each frame rate: the camera's
## turn (what the camera does with the look it gathered from the events of each frame).
static func mouse_fps(tree: SceneTree) -> Dictionary:
	var table: Dictionary = {}
	var out: Dictionary = {}
	var sens: float = Settings.mouse_sensitivity
	var smooth0: bool = Settings.mouse_smoothing
	for smooth: bool in [false, true]:
		Settings.mouse_smoothing = smooth
		var lo: float = INF
		var hi: float = -INF
		for fps: int in [30, 60, 144, 240]:
			var cam: SphereCam = _cam(tree)
			await tree.physics_frame
			var dt: float = 1.0 / fps
			for f: int in fps:
				var e := InputEventMouseMotion.new()
				e.relative = Vector2(600.0 * dt, 0.0)
				e.screen_relative = e.relative
				cam._look_pending += SphereInput.mouse_look(e, 1.0) * sens
				cam.update_camera(dt)
			for f: int in fps:  # a second more without moving: smoothing catches up
				cam.update_camera(dt)
			var y: float = absf(_yaw_of(cam))
			if not smooth:
				table["%d fps" % fps] = snappedf(y, 0.0001)
			lo = minf(lo, y)
			hi = maxf(hi, y)
			cam.target.queue_free()
			cam.queue_free()
		out["spread_smooth" if smooth else "spread"] = hi - lo
	Settings.mouse_smoothing = smooth0
	out["table"] = table
	return out


## 12 px of hand movement with the window stretched (full screen at 1080p / 1440p / 4K) and the
## interface scaled: `relative` shrinks with both, the look does not.
static func mouse_scale() -> Dictionary:
	var table: Dictionary = {}
	var lo: float = INF
	var hi: float = -INF
	var olo: float = INF
	var ohi: float = -INF
	for win: float in [1.0, 1.5, 2.0, 3.0]:
		for ui: float in [1.0, 1.5]:
			var e := InputEventMouseMotion.new()
			e.screen_relative = Vector2(12.0, 0.0)
			e.relative = e.screen_relative / (win * ui)
			var x: float = SphereInput.mouse_look(e, 1.0).x
			table["window x%.1f ui x%.1f" % [win, ui]] = "old %.1f new %.1f" % [e.relative.x, x]
			lo = minf(lo, x)
			hi = maxf(hi, x)
			olo = minf(olo, e.relative.x)
			ohi = maxf(ohi, e.relative.x)
	return {"table": table, "spread": hi - lo, "old_min": olo, "old_max": ohi}


class _CamStandIn:
	extends Node
	var moves: int = 0
	var clicks: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			moves += 1
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			clicks += 1


## Focus comes back: the cursor's jump back to the middle arrives as big moves. The camera (here a
## stand-in reading _unhandled_input, as SphereCam does) gets none of them; a click is kept.
static func mouse_settle(tree: SceneTree) -> Dictionary:
	var g: InputGuard = InputGuard.instance()
	var cam := _CamStandIn.new()
	tree.root.add_child(cam)
	await tree.process_frame
	g.captured_override = true
	g.dropped = 0
	g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	for i: int in 3:
		var e := InputEventMouseMotion.new()
		e.relative = Vector2(340.0, -90.0)
		e.screen_relative = e.relative
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	mouse_btn(MOUSE_BUTTON_LEFT, true)
	var click: bool = Input.is_action_pressed("scoop") and cam.clicks == 1  # the action, and the click itself (it recaptures the mouse)
	mouse_btn(MOUSE_BUTTON_LEFT, false)
	var during: int = cam.moves
	var dropped: int = g.dropped
	# InputGuard measures elapsed milliseconds. Simulated frames in a busy
	# test run can advance the scene timer before that deadline.
	var deadline := Time.get_ticks_msec() + roundi(InputFeel.num("settle_s") * 1000.0) + 50
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	# [merge] The guard counts wall-clock ms and frames; on a slow machine the game timer can end
	# first. Wait (2 s at most) for the guard itself to say the settle is over.
	var t_end: int = Time.get_ticks_msec() + 2000
	while g.settling() and Time.get_ticks_msec() < t_end:
		await tree.process_frame
	var e2 := InputEventMouseMotion.new()
	e2.relative = Vector2(5.0, 0.0)
	e2.screen_relative = e2.relative
	Input.parse_input_event(e2)
	Input.flush_buffered_events()
	await tree.process_frame
	var after: int = cam.moves
	g.captured_override = false
	cam.queue_free()
	return {"cam_during": during, "dropped": dropped, "click_kept": click, "cam_after": after}
