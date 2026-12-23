class_name WalkScreens
extends RefCounted
## Screens stacked with real key and controller events: every screen that a key opens is opened,
## then every other screen key is pressed on top of it, then the screen is closed the way a player
## closes it. After each: at most one screen is open, and once all are shut the game runs, Lumi
## takes the keys again and nothing is left open.
## --walk-screens (headless, `-- --fresh --orbit --no-intro --glim-music`): prints
## [walk-screens] lines, exit 1 on a failure. --walk-screens-table prints every combination.

const TAG: String = "[walk-screens]"
## What a player can press in play to open something.
const KEYS: Array[String] = ["open_juno", "open_globe", "pause", "glim_scan", "lens_view", "interact"]
## The pages of Juno's button, each opened the way a hint leads there.
const PAGES: Array[String] = ["map", "robots", "goals", "music", "codex", "upgrades", "photo", "garden"]

static var _fails: Array[String] = []
static var _tree: SceneTree
static var _so: SliceOrbit
static var _w: Node
static var _p: Patch
static var _table: bool = false


static func run_dev(so: SliceOrbit) -> void:
	_so = so
	_w = so.w
	_tree = _w.get_tree()
	_table = DevHooks.has("walk-screens-table")
	if DevHooks.has("walk-screens-film"):
		await _film()
		return
	WalkHome._bind(so)
	if not await WalkHome._wait_world():
		print("%s FAIL: the world did not come up" % TAG)
		_tree.quit(1)
		return
	_p = _w.get("patch") as Patch
	for k: int in 240:
		if _input_on():
			break
		await _secs(0.5)
	WalkHome._base_state()
	YardBuilds._global()[CameraBot.ID] = true  # Blink is built: photo mode opens
	await _secs(1.0)
	_check(_input_on() and not _tree.paused and _open().is_empty(), "play: Lumi takes input, nothing open (%s)" % _state())

	var bases: Array[String] = ["map", "bench", "bay", "codex", "pause", "photo", "music", "robots", "goals", "upgrades"]
	var only: String = DevHooks.get_s("walk-screens-only", "")
	for base: String in bases:
		if only != "" and base != only:
			continue
		for key: String in KEYS:
			await _combo(base, key, false)
		for key: String in ["pause", "open_juno", "open_globe", "drop"]:
			await _combo(base, key, true)
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), "; ".join(_fails)]])
	_tree.quit(0 if _fails.is_empty() else 1)


## --walk-screens-film (a new game with the opening film, `-- --fresh --orbit --intro --walk-screens
## --walk-screens-film`): while the film plays, no screen key opens a screen over it or gives
## Lumi the keys; Esc skips it, and then play is as usual.
static func _film() -> void:
	var it: Intro = null
	for k: int in 2400:
		it = _w.get("intro") as Intro if is_instance_valid(_w) else null
		if it != null and it.running and _w.get("patch") != null and _so.layers != null and _so.layers.survey != null:
			break
		await _secs(0.25)
	_check(it != null and it.running, "the opening film plays")
	if it == null or not it.running:
		_tree.quit(1)
		return
	_p = _w.get("patch") as Patch
	await _secs(3.0)
	for pad: bool in [false, true]:
		for key: String in PAGES + ["open_globe", "interact"] as Array[String]:
			if not it.running:
				_check(false, "the film still plays before %s" % key)
				break
			var t0: bool = _tree.paused
			var action: String = JunoHub.ask(key) if key in PAGES else key
			if pad:
				await _pad_tap(action)
			else:
				await _tap(action)
			await _secs(0.4)
			var st: String = _state()
			var bad: bool = not _open().is_empty() or _input_on() or _so.cam.view == "command" or _tree.paused != t0
			if bad or _table:
				print("%s   film, %s%s: %s running=%s" % [TAG, key, " (pad)" if pad else "", st, str(it.running)])
			_check(not bad and it.running, "film, %s%s: nothing opens over the film and Lumi has no keys (%s)" % [key, " (pad)" if pad else "", st])
			if bad:  # shut it by hand, so the next key is judged alone
				for n: Node in _open_nodes():
					for m: String in ["close_screen", "close_view", "close_menu", "close_panel", "close"]:
						if n.has_method(m):
							n.call(m)
							break
				await _secs(0.5)
				_tree.paused = t0
				_so.set_input(false)
				if _so.cam.view == "command":
					_so.cam.view = "follow"
	await _tap("pause")  # Esc skips
	for k: int in 240:
		if not it.busy() and _input_on():
			break
		await _secs(0.5)
	_check(not it.running and _open().is_empty() and not _tree.paused and _input_on(), "Esc skips the film: no pause menu, Lumi takes the keys (%s)" % _state())
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), "; ".join(_fails)]])
	_tree.quit(0 if _fails.is_empty() else 1)


## Opens `base`, presses `key` on top of it (pad: the controller's button for that action), then
## closes with Esc / B until nothing is open.
static func _combo(base: String, key: String, pad: bool) -> void:
	var name: String = "%s then %s%s" % [base, key, " (pad)" if pad else ""]
	await _reset()
	if not await _open_base(base):
		_check(false, "%s: %s opens (%s)" % [name, base, _state()])
		return
	var s0: String = _state()
	var n0: int = _open().size()
	var pos0: Vector3 = _p.global_position
	if pad:
		await _pad_tap(key)
	else:
		await _tap(key)
	await _secs(0.5)
	var s1: String = _state()
	var n1: int = _open().size()
	# Keys under the screen must not move Lumi.
	WalkGoals._send("move_forward", true)
	await _secs(0.4)
	WalkGoals._send("move_forward", false)
	var moved: float = _p.global_position.distance_to(pos0)
	var trail: Array[String] = []
	for k: int in 4:
		if _open().is_empty() and not _tree.paused:
			break
		if pad:
			await _pad_tap("drop" if k % 2 == 0 else "pause")
		else:
			await _tap("pause")
		await _secs(0.5)
		trail.append(_state())
	var s2: String = _state()
	if _table:
		print("%s   %-34s | %s | %s | moved %.2f | %s" % [TAG, name, s0, s1, moved, " > ".join(trail)])
	_check(n1 <= maxi(n0, 1), "%s: one screen at a time (before: %s; after: %s)" % [name, s0, s1])
	if n1 > 0 or _tree.paused:
		_check(moved < 0.05, "%s: W under the screen does not move Lumi (%.2f m; %s)" % [name, moved, s1])
	var cmd: bool = _so.cam.view == "command"
	_check(_open().is_empty() and not _tree.paused and (_input_on() or cmd),
		"%s: closed again, the game runs and Lumi takes the keys (%s; presses: %s)" % [name, s2, " > ".join(trail)])
	if base != "robots":
		_check(not cmd, "%s: a key under the screen did not change the camera view (%s)" % [name, s2])
	if cmd:  # Command view: the move keys pan the view, Lumi stands
		var at: Vector3 = _p.global_position
		WalkGoals._send("move_forward", true)
		await _secs(0.4)
		WalkGoals._send("move_forward", false)
		_check(_p.global_position.distance_to(at) < 0.05, "%s: back in the Command view W pans, Lumi stands (he moved %.2f m)" % [name, _p.global_position.distance_to(at)])


static func _open_base(base: String) -> bool:
	match base:
		"bench":
			var b: Vector3 = _so.bench_position()
			var gp: Vector3 = _so.globe.terrain.ground(b.normalized())
			var off: Vector3 = _so.globe.terrain.ground((b + WalkHome._north(b) * 2.0).normalized()) - gp
			WalkHome._stand(gp + off.normalized() * 1.8, b)
			await WalkGoals._frames(_tree, 4)
			await _tap("interact")
		"bay":
			var bay: BotBay = BotBay.of(_w)
			if bay == null:
				return false
			WalkHome._stand(_so.globe.terrain.ground(bay.stand_point().normalized()), bay.global_position)
			await WalkGoals._frames(_tree, 4)
			await _tap("interact")
		_:
			await _tap(JunoHub.ask(base) if base in PAGES else base)
	await _secs(0.7)
	if base == "robots":
		return _so.cam.view == "command"
	return _open().size() == 1


## Everything shut by force (a combination that went wrong must not spoil the next).
static func _reset() -> void:
	for k: int in 3:
		for n: Node in _open_nodes():
			for m: String in ["close_screen", "close_view", "close_menu", "close_panel", "close"]:
				if n.has_method(m):
					n.call(m)
					break
		await _secs(0.3)
		if _open().is_empty():
			break
	_tree.paused = false
	if _so.cam.view == "command":
		_so.cam.view = "follow"
		_so.crews.on_view(_so)
	_so.set_input(true)
	# Open ground a little away from the bench, so "interact" has nothing to use.
	var b: Vector3 = _so.bench_position()
	WalkHome._stand(b + WalkHome._north(b) * 9.0, b)
	await _secs(0.4)


static func _open_nodes() -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [_tree.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.get_script() != null:
			var v: Variant = n.get("is_open")
			if (v is bool and bool(v)) or (v is Callable and n.has_method("is_open") and bool(n.call("is_open"))):
				out.append(n)
		for c: Node in n.get_children():
			stack.append(c)
	# A Bot Bay and its own screen are one screen.
	var bays: Array[Node] = out.filter(func(o: Node) -> bool: return o is BotBay)
	for b: Node in bays:
		out.erase((b as BotBay).screen)
	# Juno's bar lies over a page that is a screen of its own. His Goals page is counted as the bar.
	return out.filter(func(o: Node) -> bool: return not (o is GoalsPage) and (not (o is JunoHub) or (o as JunoHub).holds_play()))


static func _open() -> Array[String]:
	var out: Array[String] = []
	for n: Node in _open_nodes():
		var s: String = str((n.get_script() as Script).resource_path.get_file().get_basename())
		out.append(s)
	out.sort()
	return out


static func _state() -> String:
	return "open=%s paused=%s input=%s view=%s" % [str(_open()), str(_tree.paused), str(_input_on()), str(_so.cam.view)]


static func _input_on() -> bool:
	return _p.input is PlayerInput and (_p.input as PlayerInput).enabled and _so.cam.input_enabled


## A key as a keyboard sends it (key code and physical key code both set: the built-in ui_cancel
## matches the key code).
static func _tap(action: String) -> void:
	var src: InputEvent = WalkGoals._event(action)
	if not (src is InputEventKey):
		await WalkGoals._tap(_tree, action)
		return
	await _tree.physics_frame
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = (src as InputEventKey).physical_keycode
		e.keycode = (src as InputEventKey).physical_keycode
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _secs(0.1)


static func _pad_tap(action: String) -> void:
	var src: InputEventJoypadButton = null
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			src = ev as InputEventJoypadButton
	if src == null:
		return
	await _tree.physics_frame
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = src.button_index
		e.device = 0
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _secs(0.1)


static func _check(ok: bool, what: String) -> void:
	if not ok or not _table:
		print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


static func _secs(s: float) -> void:
	await _tree.create_timer(s, true, false, true).timeout
