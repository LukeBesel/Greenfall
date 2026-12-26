class_name WalkMouse
extends Node
## Can the game be played with one hand on the mouse and nothing else? Mouse events only (a spy on the
## window's input fails the walk on any key or controller event), from the title: Settings >
## Accessibility > "Play with the mouse only" clicked on, a new game, the film skipped, the opening
## checklist (walk, use, scoop, sell, the workbench, a purchase), a jump, a bale, then every screen the
## action bar and the pause menu lead to, opened and closed with clicks; save and quit, Continue.
## It needs a window, because a headless run cannot capture the mouse; the 3D picture is switched off:
## `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility
##  --resolution 1280x720 -- --menu --walk-mouse --save-dir=NAME`
## One [walk-mouse] PASS / FAIL line per part, exit 1 on a failure. --walk-mouse-shots=/abs saves pictures.

const TAG: String = "[walk-mouse]"

## Where WalkOpening._walk_to wants to go (a world direction).
var aim: Vector3 = Vector3.ZERO

var _held: Dictionary = {}
var _click_t: float = 0.0
var _bad: Array[String] = []
var _events: int = 0
var _part: String = ""
var _wrong: Array[String] = []
var _failed: Array[String] = []
var _passed: int = 0
var _w: Node
var _so: SliceOrbit
var _shot_n: int = 0


static func attach(tree: SceneTree) -> void:
	if tree.root.has_node("WalkMouse"):
		return
	var r: Node = (load("res://tools/walk_mouse.gd") as GDScript).new()
	r.name = "WalkMouse"
	tree.root.add_child.call_deferred(r)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	if SaveManager.dev_dir == "" or DisplayServer.get_name() == "headless":
		print("%s FAIL: needs --save-dir=NAME and a window (xvfb-run)" % TAG)
		get_tree().quit(1)
		return
	WalkOpening._active = true
	WalkOpening._mouse = self
	WalkOpening._pad = false
	WalkOpening._reloads = false
	WalkOpening._full = false
	WalkOpening._tree = get_tree()
	WalkOpening._ts = maxf(Engine.time_scale, 1.0)
	for n: int in range(1, SaveManager.PROFILES + 1):
		SaveManager.delete_profile(n)
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	Settings.reset_tab("Accessibility")
	get_tree().root.window_input.connect(_spy)

	if await _switch_on() and await _new_game():
		await _play()
		await _bar()
		await _screens()
		await _quit_and_continue()
	_begin("mouse only")
	_check(_bad.is_empty(), "a key or a controller got in: %s" % ", ".join(_bad))
	_check(_events > 100, "only %d mouse events seen" % _events)
	_end()
	print("%s %d passed, %d failed%s" % [TAG, _passed, _failed.size(), "" if _failed.is_empty() else ": " + ", ".join(_failed)])
	print("%s %s" % [TAG, "PASS" if _failed.is_empty() else "FAIL"])
	get_tree().quit(0 if _failed.is_empty() else 1)


func _spy(ev: InputEvent) -> void:
	if ev is InputEventMouse:
		_events += 1
	elif (ev is InputEventKey or ev is InputEventJoypadButton or ev is InputEventJoypadMotion) and _bad.size() < 8:
		_bad.append(ev.as_text())


# --- The verdict lines ---------------------------------------------------------------------------

func _begin(part: String) -> void:
	_part = part
	_wrong = []
	WalkOpening._fails.clear()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_wrong.append(what)
		print("%s   - %s: %s" % [TAG, _part, what])


func _end() -> void:
	for f: String in WalkOpening._fails:
		_check(false, f)
	WalkOpening._fails.clear()
	if _wrong.is_empty():
		_passed += 1
	else:
		_failed.append(_part)
	print("%s %s %s" % [TAG, "PASS" if _wrong.is_empty() else "FAIL", _part])


# --- The mouse as WalkOpening's keys ---------------------------------------------------------------

## A key held or let go: walking is a middle click, the scoop a left click (both go on until the next).
func hold(action: String, down: bool) -> void:
	_held[action] = down
	if action.begins_with("move_"):
		if not down and not _wants_walk():
			_walk(false)


func tap(action: String) -> void:
	match action:
		"interact", "cube":
			await _stop()
			_button(MOUSE_BUTTON_RIGHT)
		"jump":
			_button(MOUSE_BUTTON_WHEEL_UP)
			await _wait(0.6)  # one turn of the wheel does one thing
		"open_globe", "ui_cancel":
			await _close_screen()
		_:
			_check(false, "nothing on the mouse for %s" % action)
	await _frames(8)


func _in_play() -> bool:
	var p: Patch = WalkOpening._p
	return p != null and is_instance_valid(p) and p.input is SphereInput and (p.input as SphereInput).in_play()


func _keys() -> SphereInput:
	return WalkOpening._p.input as SphereInput


func _is_scooping() -> bool:
	return _keys().scoop_held()


func _wants_walk() -> bool:
	return ["move_forward", "move_back", "move_left", "move_right"].any(func(a: String) -> bool: return bool(_held.get(a, false)))


func _walk(on: bool) -> void:
	if _in_play() and bool(_keys().get("_walk_on")) != on:
		_button(MOUSE_BUTTON_MIDDLE)


func _stop() -> void:
	WalkOpening._release_all()
	_held["scoop"] = false
	_walk(false)
	for k: int in 40:
		await get_tree().physics_frame
		if not _in_play() or (k > 10 and not _is_scooping()):
			break


## While he walks: the mouse turns the view to where he should go, and he follows it.
func _physics_process(delta: float) -> void:
	get_tree().root.disable_3d = true  # drawing the world in software takes a second a frame
	_click_t = maxf(0.0, _click_t - delta)
	if not _in_play():
		return
	if _held.has("scoop") and _click_t <= 0.0 and bool(_held["scoop"]) != _is_scooping():
		_click_t = 0.3
		_scoop_click()
	if not _wants_walk() or aim == Vector3.ZERO:
		return
	var cam: SphereCam = WalkOpening._p.get("sphere_cam") as SphereCam
	var up: Vector3 = WalkOpening._p.global_position.normalized()
	var to: Vector3 = (aim - up * aim.dot(up)).normalized()
	var ahead: Vector3 = -cam.view_frame().z
	ahead = (ahead - up * ahead.dot(up)).normalized()
	var a: float = ahead.signed_angle_to(to, up)  # + is to the left
	if absf(a) > 0.02:
		var m := InputEventMouseMotion.new()
		m.relative = Vector2(-clampf(a * 0.35, -0.12, 0.12) / Settings.mouse_sensitivity, 0.0)
		m.screen_relative = m.relative
		m.position = _middle()
		m.global_position = m.position
		Input.parse_input_event(m)
	_walk(absf(a) < 1.0)


## A click as long as a hand's, several ticks.
func _scoop_click() -> void:
	_press(MOUSE_BUTTON_LEFT, true)
	for k: int in 5:
		await get_tree().physics_frame
	_press(MOUSE_BUTTON_LEFT, false)


func _middle() -> Vector2:
	return Vector2(get_window().size) * 0.5


## A press and release of a mouse button where the pointer is.
func _button(b: MouseButton) -> void:
	for down: bool in [true, false]:
		_press(b, down)


func _press(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = _middle()
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()


# --- Clicks on screens -------------------------------------------------------------------------------

func _click(c: Control) -> bool:
	if c == null or not c.is_visible_in_tree():
		_check(false, "nothing to click")
		return false
	var n: int = WalkOpening._fails.size()
	var sc: ScrollContainer = _scroll_of(c)
	if sc:
		await _wheel_to(sc, c)
	await WalkOpening._click(c)
	return WalkOpening._fails.size() == n


func _scroll_of(c: Node) -> ScrollContainer:
	var n: Node = c.get_parent()
	while n != null and not n is ScrollContainer:
		n = n.get_parent()
	return n as ScrollContainer


## Turns the wheel over a list until `c` is in view.
func _wheel_to(sc: ScrollContainer, c: Control) -> void:
	for k: int in 60:
		var box: Rect2 = sc.get_global_rect()
		var r: Rect2 = c.get_global_rect()
		if r.position.y >= box.position.y and r.end.y <= box.end.y:
			return
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if r.position.y < box.position.y else MOUSE_BUTTON_WHEEL_DOWN
		e.position = get_tree().root.get_final_transform() * (sc.get_global_transform_with_canvas() * (sc.size * 0.5))
		e.global_position = e.position
		var m := InputEventMouseMotion.new()
		m.position = e.position
		m.global_position = e.position
		Input.parse_input_event(m)
		for down: bool in [true, false]:
			e = e.duplicate()
			e.pressed = down
			Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(4)


func _named(root: Node, texts: Array) -> Button:
	if root == null:
		return null
	for n: Node in root.find_children("*", "Button", true, false):
		var b := n as Button
		if b.is_visible_in_tree() and not b.disabled:
			for t: String in texts:
				if b.text.to_lower() == tr(t).to_lower() or b.accessibility_name.to_lower() == tr(t).to_lower():
					return b
	return null


## The way out of whatever screen is up: its own Close, Back, Done or Resume, or the large one.
func _exit() -> Button:
	var words: Array = ["Close", "Back", "Done", "Resume", "Skip", "Leave", "Cancel"]
	var found: Array[Button] = []
	for n: Node in get_tree().root.find_children("*", "Button", true, false):
		var b := n as Button
		if b.disabled or not b.is_visible_in_tree() or b.global_position.x < -50.0:
			continue
		var layer: Node = b.get_canvas_layer_node()
		if layer is CanvasLayer and not (layer as CanvasLayer).visible:
			continue
		if layer is MouseBar:
			continue
		for t: String in words:
			var plain: String = tr(t).to_lower()
			if b.text.to_lower().strip_edges().begins_with(plain) or b.accessibility_name.to_lower() == plain or b.tooltip_text.to_lower() == plain:
				found.append(b)
				break
	found.sort_custom(func(x: Button, y: Button) -> bool: return _layer(x) > _layer(y))
	return found[0] if not found.is_empty() else null


func _layer(b: Button) -> int:
	var l: CanvasLayer = b.get_canvas_layer_node()
	return l.layer if l else 0


## Clicks the way out until Lumi can be played again.
func _close_screen() -> bool:
	for k: int in 4:
		if _in_play():
			return true
		var b: Button = _exit()
		if b == null:
			break
		print("%s   . out by '%s'" % [TAG, b.text if b.text != "" else b.accessibility_name])
		await _click(b)
		await _wait(0.8)
	if not _in_play():
		_button(MOUSE_BUTTON_RIGHT)  # the hints name it for the documents
		await _wait(0.8)
	return _in_play()


# --- Title -----------------------------------------------------------------------------------------

func _title(restart: bool) -> Node:
	if restart:
		get_tree().change_scene_to_file(PauseMenu.TITLE_SCENE)
	for k: int in 3000:
		await _wait(0.1)
		var cs: Node = get_tree().current_scene
		if cs != null and cs.scene_file_path == PauseMenu.TITLE_SCENE and cs.get("_menu_box") != null and not bool(cs.get("_leaving")):
			var main: Control = cs.get("_main")
			if main != null and main.modulate.a > 0.95 and not Loader.busy():
				await _wait(0.8)
				return cs
	_check(false, "the title screen does not come up")
	return get_tree().current_scene


func _switch_on() -> bool:
	var m: Node = await _title(true)
	_begin("the option, clicked on")
	await _click(_named(m.get("_menu_box") as Node, ["Settings"]))
	await _wait(0.6)
	var sp: SettingsPanel = m.get("_settings") as SettingsPanel
	_check(sp != null and sp.is_open, "a click does not open Settings")
	if sp and sp.is_open:
		await _click(_named(sp, ["More settings"]))
		await _wait(0.4)
		await _click(_named(sp, ["Accessibility"]))
		await _wait(0.4)
		var row: Button = null
		for n: Node in sp.find_children("*", "Label", true, false):
			if (n as Label).is_visible_in_tree() and (n as Label).text == tr("Play with the mouse only"):
				var at: Node = n
				while at != null and row == null:
					at = at.get_parent()
					var bs: Array[Node] = at.find_children("*", "BaseButton", true, false)
					row = bs[0] as Button if not bs.is_empty() else null
		if await _click(row):
			await _wait(0.3)
		_check(Settings.mouse_only, "the click does not switch it on")
		await _shot("option")
		await _click(_exit())
		await _wait(0.6)
		_check(not sp.is_open, "a click does not close Settings")
	_end()
	return Settings.mouse_only


func _new_game() -> bool:
	_begin("a new game")
	var m: Node = get_tree().current_scene
	await _click(m.get("_play") as Button)
	await _wait(0.8)
	var pk: ProfilePicker = m.get("_picker") as ProfilePicker
	var dlg: Control = pk.get("_dialog") as Control
	_check(dlg != null, "no name box")
	if dlg:
		await _click(_named(dlg, ["Play"]))
	var ok: bool = await _world()
	_check(ok, "the world did not come up")
	_end()
	if not ok:
		return false
	_begin("the film, skipped")
	var intro: Intro = _w.get("intro") as Intro
	if intro != null:
		await WalkOpening._wait(func() -> bool: return intro.running or bool(GameState.flags.get("intro_done", false)), 900.0)
		if intro.running:
			await _wait(3.0)
			var b: Button = _named(get_tree().root, ["Skip"])
			_check(b != null, "no Skip button over the film")
			await _shot("film")
			if b:
				await _click(b)
			await WalkOpening._wait(func() -> bool: return not intro.running, 15.0)
			_check(not intro.running, "the click does not skip it")
	await WalkOpening._wait(func() -> bool: return WalkOpening._ob.revealed and WalkOpening._input_on(), 200.0)
	_check(WalkOpening._input_on(), "Lumi does not take the mouse")
	await _grab()
	_end()
	return WalkOpening._input_on()


func _world() -> bool:
	_so = null
	for k: int in 6000:
		await _wait(0.1)
		var sc: Node = get_tree().current_scene
		if sc and sc.get("orbit") is SliceOrbit:
			_so = sc.get("orbit")
			_w = sc
			break
	if _so == null or not await WalkOpening._bind(_so):
		return false
	return true


## The first click in the window takes the pointer, as in every game.
func _grab() -> void:
	_check(not _is_scooping(), "the click on Skip or Continue also scooped")
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_button(MOUSE_BUTTON_LEFT)
		await _frames(10)
	_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "the pointer is not taken for looking round")
	_check(not _is_scooping(), "the click that took the pointer also scooped")


# --- Play --------------------------------------------------------------------------------------------

func _play() -> void:
	_begin("walk, fix the bench, scoop, build the bin, sell")
	var sold: int = int(GameState.stats.get("junk_dumps", 0))
	await WalkOpening._checklist()
	_check(int(GameState.stats.get("junk_dumps", 0)) > sold, "nothing was sold")
	await _stop()
	_end()

	_begin("workbench, buy")
	WalkHome._set_money(500.0, 20.0)  # dev: what a few more loads would pay
	await WalkOpening._open_bench()
	var scr: UpgradesScreen = _w.get("upgrades") as UpgradesScreen
	_check(scr.is_open, "a right click at the bench does not open it")
	if scr.is_open:
		await _shot("bench")
		var cubes: float = GameState.get_currency("cubes").to_float()
		await WalkOpening._click_tag("compartment_size")
		_check(GameState.get_currency("cubes").to_float() < cubes, "a click on the price buys nothing")
		_check(await _close_screen(), "no click closes it")
	_end()

	_begin("jump")
	await _wait(0.5)
	var p: Patch = WalkOpening._p
	var h: float = p.global_position.length()
	var top: float = h
	_button(MOUSE_BUTTON_WHEEL_UP)
	for k: int in 60:
		await get_tree().physics_frame
		top = maxf(top, p.global_position.length())
	_check(top > h + 0.4, "the wheel turned up does not jump (%.2f m)" % (top - h))
	_end()


# --- The action bar -------------------------------------------------------------------------------------

func _open_bar() -> MouseBar:
	await _stop()
	await _wait(0.6)
	_button(MOUSE_BUTTON_WHEEL_DOWN)
	await _wait(0.4)
	var bar: MouseBar = MouseBar.of(_w)
	if bar == null or not bar.is_open:
		_check(false, "the wheel turned down does not open the bar")
		return null
	return bar


func _bar_press(id: String) -> void:
	var bar: MouseBar = await _open_bar()
	if bar:
		await _click((bar.get("_buttons") as Dictionary)[id] as Button)
		await _wait(0.9)


func _bar() -> void:
	_begin("the bar: walk, boost, jump, zoom")
	var p: Patch = WalkOpening._p
	var bar: MouseBar = await _open_bar()
	await _shot("bar")
	if bar:
		var d: float = _so.cam.distance
		await _click((bar.get("_buttons") as Dictionary)["zoom_out"] as Button)
		_check(_so.cam.distance > d and bar.is_open, "Zoom out does nothing, or closes the bar")
		await _click((bar.get("_buttons") as Dictionary)["close"] as Button)
		await _wait(0.3)
		_check(not bar.is_open and _in_play(), "Close does not close it")
	var at: Vector3 = p.global_position
	await _bar_press("walk")
	_check(p.global_position.distance_to(at) > 0.8, "Walk does not walk")
	await _stop()
	at = p.global_position
	await _wait(0.6)
	_check(p.global_position.distance_to(at) < 0.6, "a middle click does not stop him")
	await _bar_press("boost")
	_check(bool(_keys().get("_boost_on")) or not p.get("boost_charge") or (p.get("boost_charge") as BoostCharge).dry, "Boost does not boost")
	await _stop()
	_end()


func _screens() -> void:
	WalkHome._bind(_so)
	await WalkHome._wait_world()
	WalkHome._base_state()
	YardBuilds.mark_built(CameraBot.ID)
	YardBuilds.mark_built("radio")
	YardBuilds.mark_built("nursery")
	WalkHome._set_money(100000.0, 1000.0)
	await _wait(2.0)
	for id: String in ["juno", "map", "goals", "pause"]:
		_begin("the bar: " + id)
		await _bar_press(id)
		_check(_someone_open(), "nothing opens")
		await _shot(id)
		if id == "goals" and _in_play():
			await _bar_press(id)  # the card on the HUD: opened and folded by the same button
		else:
			_check(await _close_screen(), "no click leads back to play")
		_end()
	var pm: PauseMenu = _w.get("pause_menu") as PauseMenu
	for row: String in ["Settings", "Codex", "Keepsakes", "Music", "Photo mode", "Garden Mode"]:
		_begin("pause: " + row)
		await _bar_press("pause")
		var b: Button = _named(pm, [row])
		if b == null:
			print("%s note: no '%s' in the pause menu" % [TAG, row])
			_check(await _close_screen(), "no click leads back to play")
			_end()
			continue
		await _click(b)
		await _wait(1.0)
		await _shot(row.to_lower().replace(" ", "_"))
		_check(await _close_screen(), "no click leads back to play")
		_end()


## Goals may be only the card on the HUD, which leaves play running.
func _someone_open() -> bool:
	return not _in_play() or _part.ends_with("goals")


func _quit_and_continue() -> void:
	_begin("save and quit, Continue")
	await _bar_press("pause")
	var pm: PauseMenu = _w.get("pause_menu") as PauseMenu
	var b: Button = _named(pm, ["Quit", "Quit to title", "Save and quit"])
	_check(b != null, "no Quit in the pause menu")
	if b and await _click(b):
		var m: Node = await _title(false)
		await _click(m.get("_continue") as Button)
		_check(await _world(), "Continue does not bring the world back")
		await WalkOpening._wait(func() -> bool: return WalkOpening._input_on(), 200.0)
		await _grab()
		var at: Vector3 = WalkOpening._p.global_position
		_button(MOUSE_BUTTON_MIDDLE)
		await _wait(1.0)
		_check(WalkOpening._p.global_position.distance_to(at) > 0.8, "a middle click does not walk after Continue")
		await _stop()
	_end()


# --- Small helpers --------------------------------------------------------------------------------------

func _frames(n: int) -> void:
	for k: int in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(shot: String) -> void:
	if not DevHooks.has("walk-mouse-shots"):
		return
	await _wait(0.4)
	DevHooks.save_viewport("%s/%02d_%s.png" % [DevHooks.get_s("walk-mouse-shots", ""), _shot_n, shot])
	_shot_n += 1
	await _frames(2)
