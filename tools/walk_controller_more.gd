extends WalkController
## What tools/walk_controller.gd leaves out, on the same rules (joypad events only, exit 1 on a
## failure): the stick as a real one sends it (a stream of values, a drift near the dead zone), the
## trigger as a button, buttons held while a screen opens or closes, the hover-sled and both boosts,
## the music player's own buttons and hints, going from the mouse to the pad and
## back on every screen, the pad unplugged, a document, the ending to its last card.
## `godot --headless --path . -- --menu --walk-controller --walk-controller-more --save-dir=NAME`
## The mouse and key events of the "mouse to pad" part are sent on purpose and not counted.

var _own: bool = false


func _spy(ev: InputEvent) -> void:
	if not _own:
		super(ev)


func _run() -> void:
	DevHooks.args["walk-controller-only"] = "screens"
	DevHooks.args["orbit-sled"] = "1"
	super()


func _screens_part() -> void:
	WalkHome._bind(_so)
	await WalkHome._wait_world()
	WalkHome._base_state()
	YardBuilds.mark_built(CameraBot.ID)
	YardBuilds.mark_built("radio")
	DevHooks.args["bench-all"] = "1"
	GameState.flags["locker_built"] = true
	GameState.flags["songs"] = {"first_cd": true, "found": ["sunbaked"]}
	WalkHome._set_money(100000.0, 1000.0)
	await _wait(2.0)
	for part: Callable in [_drift, _held, _boost, _sled, _music, _mouse_to_pad, _document, _unplug, _ending]:
		WalkOpening._release_all()
		await part.call()


func _p() -> Patch:
	return WalkOpening._p


func _play(what: String) -> void:
	_check(WalkOpening._input_on() and not get_tree().paused, "%s: Lumi has no stick" % what)


func _down(b: JoyButton, on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _frames(3)


## The stick or trigger the way hardware reports it: many values on the way there.
func _ramp(axis: JoyAxis, to: float, from: float = 0.0) -> void:
	for k: int in 8:
		await _axis(axis, lerpf(from, to, (k + 1) / 8.0))


func _drift() -> void:
	_begin("stick drift and trigger")
	var at: Vector3 = _p().global_position
	var cam3: Camera3D = get_viewport().get_camera_3d()
	var f0: Vector3 = -cam3.global_basis.z
	for k: int in 30:  # a worn stick rests off centre and trembles
		await _axis(JOY_AXIS_LEFT_Y, -0.14 + 0.03 * sin(k))
		await _axis(JOY_AXIS_RIGHT_X, 0.13 + 0.03 * cos(k))
	_check(_p().global_position.distance_to(at) < 0.05, "a resting stick at 0.15 walks Lumi (%.2f m)" % _p().global_position.distance_to(at))
	_check(f0.angle_to(-get_viewport().get_camera_3d().global_basis.z) < 0.03, "a resting stick at 0.15 turns the view")
	await _axis(JOY_AXIS_LEFT_Y, 0.0)
	await _axis(JOY_AXIS_RIGHT_X, 0.0)
	await _axis(JOY_AXIS_TRIGGER_RIGHT, 0.2)
	await _wait(0.2)
	_check(not _p().input.scoop_held(), "a finger resting on RT (0.2) scoops")
	await _ramp(JOY_AXIS_TRIGGER_RIGHT, 1.0, 0.2)
	await _wait(0.2)
	_check(_p().input.scoop_held(), "RT pulled slowly does not scoop")
	await _ramp(JOY_AXIS_TRIGGER_RIGHT, 0.0, 1.0)
	await _wait(0.2)
	_check(not _p().input.scoop_held(), "RT let go still scoops")
	_end()


func _held() -> void:
	_begin("buttons held over a screen")
	var pm: PauseMenu = _w.get("pause_menu") as PauseMenu
	# RT and the stick held into the pause menu, let go there.
	await _ramp(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _ramp(JOY_AXIS_LEFT_Y, -1.0)
	await _press(JOY_BUTTON_START)
	await _wait(0.4)
	_check(pm.is_open, "Start does not open the menu with RT and the stick held")
	await _ramp(JOY_AXIS_LEFT_Y, 0.0, -1.0)
	await _ramp(JOY_AXIS_TRIGGER_RIGHT, 0.0, 1.0)
	_check(pm.is_ancestor_of(_focus()), "the pause menu lost its focus")
	await _press(JOY_BUTTON_B)
	await _wait(0.5)
	var at: Vector3 = _p().global_position
	await _wait(0.5)
	_check(not _p().input.scoop_held() and _p().global_position.distance_to(at) < 0.1, "let go in the menu, still on after it")
	# RT pulled in the menu and kept: no scoop until it is let go.
	await _press(JOY_BUTTON_START)
	await _wait(0.4)
	await _ramp(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _press(JOY_BUTTON_B)
	await _wait(0.5)
	_check(not _p().input.scoop_held(), "an RT pulled in the menu scoops after it")
	await _ramp(JOY_AXIS_TRIGGER_RIGHT, 0.0, 1.0)
	# A on Resume: pressed in the menu, let go in play. No hop, no use.
	await _press(JOY_BUTTON_START)
	await _wait(0.4)
	await _down(JOY_BUTTON_A, true)
	await _wait(0.4)
	await _down(JOY_BUTTON_A, false)
	var top: float = 0.0
	var h0: float = _p().global_position.length()
	for k: int in 30:
		await get_tree().process_frame
		top = maxf(top, _p().global_position.length() - h0)
	_check(not pm.is_open, "A on Resume does not close the menu")
	_check(top < 0.1, "the A on Resume also hopped (%.2f m)" % top)
	# LT pulled through Juno's tabs and kept while View closes him: no scan.
	var scans: int = int(GameState.stats.get("glim_scans", 0))
	await _press(JOY_BUTTON_BACK)
	await _wait(0.5)
	await _ramp(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _press(JOY_BUTTON_BACK)
	await _wait(0.5)
	await _ramp(JOY_AXIS_TRIGGER_LEFT, 0.0, 1.0)
	await _wait(0.4)
	_check(int(GameState.stats.get("glim_scans", 0)) == scans, "an LT held out of Juno's tabs scanned")
	_play("after the held buttons")
	await _ramp(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _ramp(JOY_AXIS_TRIGGER_LEFT, 0.0, 1.0)
	await _wait(0.4)
	_check(int(GameState.stats.get("glim_scans", 0)) == scans + 1, "LT does not scan in play")
	_end()


func _boost() -> void:
	_begin("boost on foot")
	await _wait(1.0)
	await _ramp(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(0.6)
	var slow: float = _p().sphere_motor.speed * _p().sphere_motor.speed_mult
	await _down(JOY_BUTTON_LEFT_STICK, true)
	await _wait(0.5)
	_check(_p().sphere_motor.boost_t > 0.3, "L3 does not boost (%.2f, cruise %.1f)" % [_p().sphere_motor.boost_t, slow])
	await _down(JOY_BUTTON_LEFT_STICK, false)
	await _wait(0.8)
	_check(_p().sphere_motor.boost_t < 0.3, "the boost goes on after L3")
	await _ramp(JOY_AXIS_LEFT_Y, 0.0, -1.0)
	_end()


func _sled() -> void:
	_begin("hover-sled")
	var sled: HoverSled = _so.sites.sled
	if sled.mounted:  # --orbit-sled starts him on it
		await _press(JOY_BUTTON_A)
		await _wait(0.8)
	_check(not sled.mounted, "A does not get off")
	_play("off the sled")
	_p().place_on_sphere(sled.global_position + sled.global_basis.x * 1.6, _p().forward())
	await _wait(0.5)
	var line: String = WalkOpening._shown_prompt()
	_check(line.begins_with(Settings.glyph("interact") + " ") and sled.prompt() in line, "the prompt does not name A (%s)" % line)
	await _press(JOY_BUTTON_A)
	await _wait(0.5)
	_check(sled.mounted, "A does not get on")
	var at: Vector3 = _p().global_position
	var way: float = 0.0
	for dir: float in [-1.0, 1.0]:  # (a wall may stand in one of them)
		await _ramp(JOY_AXIS_LEFT_Y, 0.0, dir)
		await _ramp(JOY_AXIS_LEFT_Y, dir)
		await _wait(0.8)
		way = maxf(way, _p().global_position.distance_to(at))
	_check(way > 1.0, "the stick does not drive it (%.2f m)" % way)
	await _down(JOY_BUTTON_LEFT_STICK, true)
	await _wait(0.5)
	_check(_p().sphere_motor.boost_t > 0.3, "L3 does not boost it")
	await _down(JOY_BUTTON_LEFT_STICK, false)
	await _ramp(JOY_AXIS_LEFT_Y, 0.0, 1.0)
	await _scan()
	await _wait(1.0)
	await _press(JOY_BUTTON_A)
	await _wait(0.6)
	_check(not sled.mounted, "A does not get off again")
	_play("off the sled again")
	WalkOpening._stand(WalkOpening._p.global_position, _p().forward())
	_end()


## The tips of the focused controls: the walk's own scan reads only what is drawn.
func _tips(root: Node) -> void:
	var bad: Array[String] = []
	var re := RegEx.new()
	re.compile("(?<![A-Za-z])(Esc|Tab|Space|Shift|Enter|Drag|drag|Wheel|wheel|click|Click)(?![A-Za-z])|  [\\[\\]\\\\]$")
	for c: Control in _controls(root):
		if re.search(c.tooltip_text) != null:
			bad.append("%s \"%s\"" % [_fname(c), c.tooltip_text.replace("\n", " ")])
	_check(bad.is_empty(), "a tip names a key or the mouse: %s" % "; ".join(bad))


func _music() -> void:
	_begin("music player")
	var pk: TunesPicker = _w.get_node_or_null("TunesPicker") as TunesPicker
	JunoHub.ask("music")
	await _press(JOY_BUTTON_BACK)
	await _wait(1.0)
	_check(pk != null and pk.is_open, "View does not open it")
	if pk == null or not pk.is_open:
		_end()
		return
	await _audit(pk, "first page: ")
	_tips(pk)
	# A on a disc plays it and gives play back; opened again, the disc has its transport.
	if not pk._remote.visible:
		await _press(JOY_BUTTON_A)
		await _wait(1.0)
		_check(not pk.is_open, "A on a disc does not go back to play")
		_play("a disc chosen")
		_check(Tunes.now_playing() != "", "A on a disc plays nothing")
		JunoHub.ask("music")
		await _press(JOY_BUTTON_BACK)
		await _wait(1.0)
	_check(pk._remote.visible, "the playing disc shows no transport")
	print("%s   . playing '%s', transport %s, focus %s" % [TAG, Tunes.now_playing(), pk._remote.visible, _fname(_focus())])
	if pk._remote.visible:
		var pause: Button = pk._remote.buttons[1]
		_check(await _go_to(pause), "the D-pad does not reach Pause")
		_tips(pk)
		var was: bool = Tunes.director().listening_paused
		await _press(JOY_BUTTON_A)
		await _wait(0.4)
		_check(Tunes.director().listening_paused != was, "A does not pause the music")
		await _press(JOY_BUTTON_A)
		await _wait(0.4)
		_check(Tunes.director().listening_paused == was, "A does not resume it")
	for id: String in pk._tabs:
		var b: Button = pk._tabs[id]
		if b.is_visible_in_tree():
			_check(await _go_to(b), "the D-pad does not reach %s" % id)
			await _press(JOY_BUTTON_A)
			await _wait(0.5)
			await _audit(pk, "%s: " % id)
			_tips(pk)
	await _press(JOY_BUTTON_B)
	await _wait(0.6)
	_check(not pk.is_open, "B does not close it")
	_play("after the music")
	_end()


## A click on nothing and a real mouse move, then the D-pad: the focus must be on the screen at once.
func _switch(root: Node, what: String) -> void:
	_own = true
	for at: Vector2 in [Vector2(8, 360), Vector2(640, 700)]:
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = at
			e.global_position = at
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			await _frames(2)
	await _frames(3)
	_check(not Settings.last_input_pad, "%s: a click does not switch the prompts" % what)
	_own = false
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _wait(0.3)
	_check(Settings.last_input_pad, "%s: the D-pad does not switch the prompts back" % what)
	var f: Control = _focus()
	_check(f != null and f.is_visible_in_tree() and root.is_ancestor_of(f), "%s: after the mouse the D-pad has no focus (%s)" % [what, _fname(f)])


func _mouse_to_pad() -> void:
	_begin("mouse to pad and back")
	var pm: PauseMenu = _w.get("pause_menu") as PauseMenu
	await _press(JOY_BUTTON_START)
	await _wait(0.5)
	await _switch(pm, "pause")
	if await _go_to(pm.get("_settings_btn") as Button):
		await _press(JOY_BUTTON_A)
		await _wait(0.5)
		await _switch(pm.get("_settings") as Node, "settings")
		await _press(JOY_BUTTON_B)
		await _wait(0.4)
	await _press(JOY_BUTTON_B)
	await _wait(0.5)
	for page: String in ["music", "codex", "upgrades"]:
		JunoHub.ask(page)
		await _press(JOY_BUTTON_BACK)
		await _wait(0.8)
		var root: Node = {"music": _w.get_node_or_null("TunesPicker"), "codex": _w.get("codex"), "upgrades": _of_class("GlimPanel")}[page]
		await _switch(root, page)
		await _press(JOY_BUTTON_BACK)
		await _wait(0.6)
		_play("after " + page)
	var scr: UpgradesScreen = _w.get("upgrades") as UpgradesScreen
	await WalkOpening._open_bench()
	await _switch(scr, "workbench")
	await _press(JOY_BUTTON_B)
	await _wait(0.5)
	var ph: PhotoMode = _w.get("photo") as PhotoMode
	ph.open(true)
	await _wait(0.8)
	await _switch(ph, "photo mode")
	await _press(JOY_BUTTON_B)
	await _wait(0.5)
	var cl: CanvasLayer = LockerPanel.open_overlay(_w)
	await _wait(0.8)
	await _switch(cl, "locker")
	await _press(JOY_BUTTON_B)
	await _wait(1.0)
	_play("after the mouse")
	_end()


func _document() -> void:
	_begin("a document")
	var dv: Node = _w.get("doc_view")
	if dv == null:
		_screen += " (NOT TESTED: none here)"
		_end()
		return
	dv.call("show_doc", {"title": "Test", "body": "One line.", "text": "One line."})
	await _wait(0.8)
	_check(bool(dv.get("is_open")), "it does not open")
	await _scan()
	await _press(JOY_BUTTON_B)
	await _wait(0.8)
	_check(not bool(dv.get("is_open")), "B does not close it")
	_play("after the document")
	_end()


## The engine's own message for a pulled cable or an empty battery (it cannot be pulled here).
func _unplug() -> void:
	_begin("the pad unplugged")
	var pm: PauseMenu = _w.get("pause_menu") as PauseMenu
	await _ramp(JOY_AXIS_LEFT_Y, -1.0)
	Input.joy_connection_changed.emit(0, false)
	await _wait(0.4)
	_check(pm.is_open and get_tree().paused, "the game does not stop")
	_check(not Settings.last_input_pad, "the prompts do not go to the keyboard")
	await _axis(JOY_AXIS_LEFT_Y, 0.0)
	await _press(JOY_BUTTON_B)  # plugged in again
	await _wait(0.5)
	_check(not pm.is_open and Settings.last_input_pad, "back on the pad, B does not go on")
	_play("after the pad came back")
	_end()


func _ending() -> void:
	_begin("the ending")
	Homeward.state()["answered"] = false
	GameState.flags["intro_done"] = true
	_check(VerdanceEnding.play(_w) != null, "it cannot start here")
	for k: int in 200:
		if VerdanceEnding.playing:
			break
		await _wait(0.2)
	_check(VerdanceEnding.playing, "the film does not start")
	await _wait(3.0)
	var film: Node = _of_class("VerdanceEnding")
	await _press(JOY_BUTTON_A)
	_check(film != null and (film.get("_pauser") as StoryPause).paused, "A does not pause it")
	await _scan("film: ")
	await _press(JOY_BUTTON_A)
	_check(film != null and not (film.get("_pauser") as StoryPause).paused, "A does not go on")
	await _press(JOY_BUTTON_B)
	await _wait(2.5)
	var seen: Array[String] = []
	for k: int in 40:
		var on: String = ""
		var top: Node = null
		for cls: String in ["EndingStats", "CreditsRoll", "ToBeContinued"]:
			for n: Node in get_tree().root.find_children("*", cls, true, false):
				if not n.is_queued_for_deletion() and not bool(n.get("_done") if "_done" in n else false) and bool(n.get("is_open") if "is_open" in n else true):
					on = cls
					top = n
					break
		if on == "" and not VerdanceEnding.playing and not BloomFinale.wrapping_up:
			break
		if on != "" and on not in seen:
			seen.append(on)
			await _wait(1.2)
			await _scan(on + ": ")
			if on == "ToBeContinued":
				await _audit(top, on + ": ")
		await _press(JOY_BUTTON_A)
		await _wait(0.8)
	print("%s   . after the film: %s" % [TAG, ", ".join(seen)])
	_check(seen.size() >= 2, "the numbers and the credits did not come (%s)" % str(seen))
	await _wait(1.0)
	_play("after the ending")
	_end()
