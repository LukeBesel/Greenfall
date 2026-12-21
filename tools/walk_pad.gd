class_name WalkPad
extends RefCounted
## [g4pad] The opening on a controller alone: New Game to the first robot, played with joypad
## events only (left stick, RT, A / B / X / Y, Start, View, the D-pad, the right stick and the
## bumpers), the way a child with a pad in his hands plays it. A spy on the window's input fails
## the walk on any key, mouse button or mouse motion: nothing here may need a keyboard.
##
## It runs the steps of the opening walk (tools/walk_opening.gd, in its controller mode: bench rows
## by D-pad and A, Y closes) and adds what only a pad player meets:
##   - the film: A pauses, A resumes, B skips; the hint in the corner names pad buttons;
##   - what is on screen never names a key: the prompt line, the card, the key strip, the pause
##     menu's list, the workbench (checked at every step);
##   - the key strip's three buttons work (lens on the right stick's click, the goal list on a held
##     View, the map on a tapped View), the right stick turns the camera, the bumpers zoom;
##   - Start opens the pause menu with the focus on a button, the D-pad reaches Settings, B backs
##     out of each, and the B that closed a screen does not also drop what Lumi carries;
##   - the map: View opens it, the right stick turns the globe, a bumper zooms, B closes it;
##   - quitting and coming back: Start, D-pad to Quit, A, then A on the title's focused Continue
##     (twice: after the first upgrade and with the first robot built).
##
## --walk-pad[=S] (start after S s, default 6), headless: `-- --fresh --orbit --intro --walk-pad`.
## Prints [walk-pad] lines (and the opening walk's [walk-opening] lines), exit 1 on any failure.
## In tools/check_exit.sh. --walk-pad-short stops after the first upgrade (a quick run of the
## pad-only parts). --walk-pad-fault sends one key press: the walk must then fail (it proves the spy).

const TAG: String = "[walk-pad]"
## Words that only a keyboard or mouse player can act on. Single letters are checked where a
## glyph stands (the prompt line, the key caps), since "A", "B", "X" and "Y" are pad buttons too.
const KEY_WORDS: String = "(?<![A-Za-z])(Esc|Tab|Space|Spacebar|Shift|Ctrl|Enter|LMB|RMB|MMB|WASD|Mouse|mouse|click|Click|keyboard|Keyboard|Wheel|wheel)(?![A-Za-z])"

static var _active: bool = false
static var _tree: SceneTree
static var _bad_events: Array[String] = []
static var _pad_events: int = 0
static var _device_flips: int = 0
static var _re: RegEx
static var _scans: int = 0


static func run_dev(so: SliceOrbit) -> void:
	if _active:  # the world rebuilt after Continue: the running walk picks it up
		WalkOpening._next_so = so
		return
	_active = true
	_tree = so.w.get_tree()
	WalkOpening._active = true
	WalkOpening._pad = true
	WalkOpening._reloads = false
	WalkOpening._full = false
	WalkOpening._ts = maxf(Engine.time_scale, 1.0)
	WalkOpening._tree = _tree
	_re = RegEx.new()
	_re.compile(KEY_WORDS)
	_tree.root.window_input.connect(_on_window_input)
	Settings.input_device_changed.connect(func(pad: bool) -> void:
		if not pad:
			_device_flips += 1)
	await _tree.create_timer(DevHooks.get_f("walk-pad", 6.0), true, false, true).timeout
	if not await WalkOpening._bind(so):
		print("%s FAIL: no Lumi / objectives" % TAG)
		_tree.quit(1)
		return
	print("%s mode: controller only%s" % [TAG, " (screens)" if DevHooks.has("walk-pad-screens") else (" (short)" if DevHooks.has("walk-pad-short") else "")])
	EventBus.toast.connect(func(t: String, _k: String) -> void: WalkOpening._toasts.append(t))
	if DevHooks.has("walk-pad-screens"):
		await WalkOpening._wait(func() -> bool: return WalkOpening._input_on(), 300.0)
		await _button(JOY_BUTTON_LEFT_SHOULDER)  # the first thing a pad player does is press a button
		await _locker()
		await _menu_screens()
		await _glim_panel()
		await _rocket()
		await _finish()
		return
	await _intro()
	await WalkOpening._wait(func() -> bool: return WalkOpening._ob.revealed and WalkOpening._input_on(), 300.0)
	_check(WalkOpening._ob.revealed and WalkOpening._input_on(), "after the film: the card is up and Lumi takes the stick")
	_check(Settings.last_input_pad, "the game knows a controller is in use (prompts follow it)")
	if DevHooks.has("walk-pad-fault"):  # proves the spy: one key press must fail the walk
		await WalkOpening._key_tap(KEY_G)
	await _shot("first_view")
	await _strip()
	await _camera()
	await _command()
	await WalkOpening._checklist()
	await _scan("the restart checklist")
	await _shot("after_checklist")
	await _pause_and_settings()
	await WalkOpening._dump3()
	await WalkOpening._compartment()
	await _scan("the first upgrade")
	await _shot("first_upgrade")
	await WalkOpening._open_bench()
	await _scan("the workbench")
	await _shot("workbench")
	await WalkOpening._close_bench()
	await _quit_and_continue("after the first upgrade")
	if not DevHooks.has("walk-pad-short"):
		await WalkOpening._baler()
		await _scan("the Baler")
		await _shot("baler")
		await WalkOpening._power()
		await WalkOpening._tower()
		await WalkOpening._glim()
		await _scan("Glim")
		await _shot("glim")
		await WalkOpening._hex()
		await _map()
		await WalkOpening._bench2()
		await WalkOpening._robot()
		await _scan("the first robot")
		await _shot("first_robot")
		await WalkOpening._open_bay()
		await _scan("the Bot Bay")
		await _shot("bot_bay")
		await WalkOpening._close_bay()
		await _quit_and_continue("with the first robot built")
		_check(int(WalkOpening._snap()["robots"]) >= 1, "with the first robot built: it is there after Continue (%s)" % str(WalkOpening._snap()["robots"]))
	await _finish()


static func _finish() -> void:
	WalkOpening._release_all()
	await WalkOpening._frames(6)
	_check(_pad_events > 50, "the walk was played with joypad events (%d seen by the window)" % _pad_events)
	_check(_bad_events.is_empty(), "no key, mouse button or mouse motion was needed (%s)" % (", ".join(_bad_events) if not _bad_events.is_empty() else "none sent"))
	_check(_device_flips == 0 and Settings.last_input_pad, "the prompts never fell back to keyboard glyphs (%d switches)" % _device_flips)
	_check(_scans >= 2, "the screen's texts were read %d times for key names" % _scans)
	var fails: Array[String] = WalkOpening._fails
	print("%s %s" % [TAG, "PASS" if fails.is_empty() else "FAIL: " + "; ".join(fails)])
	_tree.quit(0 if fails.is_empty() else 1)


## --walk-pad-shots=/abs/dir (a rendered run): one frame of what the player sees at each moment.
static var _shot_n: int = 0
static func _shot(name: String) -> void:
	if not DevHooks.has("walk-pad-shots") or DisplayServer.get_name() == "headless":
		return
	for k: int in 3:
		await _tree.process_frame
	DevHooks.save_viewport("%s/%02d_%s.png" % [DevHooks.get_s("walk-pad-shots", "screenshots/walk_pad"), _shot_n, name])
	_shot_n += 1
	await _tree.process_frame


static func _on_window_input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		_pad_events += 1
	elif ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventMouseMotion:
		if _bad_events.size() < 12:
			_bad_events.append(ev.as_text())


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAIL", what])
	if not ok:
		WalkOpening._fails.append(what)


# --- The film ------------------------------------------------------------------------------------

static func _intro() -> void:
	var w: Node = WalkOpening._w
	var intro: Intro = w.get("intro") as Intro
	if intro != null and DevHooks.has("intro"):
		await WalkOpening._wait(func() -> bool: return intro.running or bool(GameState.flags.get("intro_done", false)), 900.0)
	if intro == null or not intro.running:
		print("%s note: no film this run (--no-intro or a save)" % TAG)
		await _button(JOY_BUTTON_A)  # still: the first thing a pad player does is press a button
		return
	await WalkOpening._secs(4.0)
	var pauser: StoryPause = intro.get("_pauser") as StoryPause
	await _button(JOY_BUTTON_A)
	_check(pauser != null and pauser.paused, "film: A pauses it")
	var hint: String = StoryPause.hint()
	_check(Settings.glyph("ui_accept") in hint and Settings.glyph("ui_cancel") in hint and _re.search(hint) == null, "film: the corner hint names the pad's buttons (%s)" % hint)
	var skip: Label = intro.get("_skip") as Label
	_check(skip != null and skip.text == hint, "film: that hint is what the corner label shows (%s)" % (skip.text if skip else "no label"))
	await _scan("the paused film")
	await _shot("film_paused")
	await WalkOpening._secs(1.0)
	await _button(JOY_BUTTON_A)
	_check(pauser != null and not pauser.paused, "film: A again resumes it")
	await WalkOpening._secs(1.0)
	await _button(JOY_BUTTON_B)
	await WalkOpening._wait(func() -> bool: return not intro.running, 15.0)
	_check(not intro.running, "film: B skips it")
	var pm: Variant = w.get("pause_menu")
	await WalkOpening._secs(0.5)
	_check(pm == null or not bool(pm.get("is_open")), "film: the B that skipped did not also open a menu")


# --- The key strip, the camera ---------------------------------------------------------------------

static func _strip() -> void:
	var hud: Node = WalkOpening._w.get("hud")
	var hints: KeyHints = hud.get("_hints") as KeyHints if hud else null
	_check(hints != null and hints.visible, "key strip: it shows in the first minutes")
	for it: Array in KeyHints.SHORT:
		var a: String = str(it[0])
		var pad_ev: InputEvent = Settings.binding(a, true)
		var g: String = Settings.glyph(a)
		_check(pad_ev != null and g != "?" and g != Settings.event_label(Settings.binding(a, false)), "key strip: '%s %s' is a pad button" % [g, str(it[1])])
	if hints:
		var caps: Array[String] = _caps(hints)
		var want: Array[String] = []
		for it: Array in KeyHints.SHORT:
			want.append(str(it[0]))
		_check(caps == want, "key strip: it draws a badge for each of %s (%s)" % [str(want), str(caps)])
	var cam: Node = WalkOpening._p.get("sphere_cam")
	if cam and "lens_view" in cam:
		var was: bool = bool(cam.get("lens_view"))
		await WalkOpening._tap("lens_view")
		_check(bool(cam.get("lens_view")) != was, "key strip: a click of the right stick switches the lens view")
		await WalkOpening._tap("lens_view")
		_check(bool(cam.get("lens_view")) == was, "key strip: another click switches it back")
	var gp: GoalsPanel = hud.get("goals") as GoalsPanel if hud else null
	if gp:
		var ex: bool = gp.expanded
		await _hold_view(0.9)
		_check(gp.expanded != ex, "key strip: holding View opens the goal list")
		var sv0: Variant = WalkOpening._so.layers.get("survey") if WalkOpening._so.layers else null
		_check(not (sv0 is Object) or not bool((sv0 as Object).get("is_open")), "key strip: the held View did not also open the map")
		await _hold_view(0.9)
		_check(gp.expanded == ex, "key strip: holding View again closes the goal list")


## The actions of the key badges the strip draws, in order (ui/prompt_glyph.gd).
static func _caps(hints: KeyHints) -> Array[String]:
	var out: Array[String] = []
	for g: Node in hints.find_children("*", "PromptGlyph", true, false):
		if not g.is_queued_for_deletion() and (g as PromptGlyph).is_visible_in_tree():
			out.append((g as PromptGlyph).action)
	return out


static func _camera() -> void:
	var cam: Node = WalkOpening._p.get("sphere_cam")
	if cam == null:
		return
	var c3: Camera3D = _tree.root.get_camera_3d()
	var f0: Vector3 = -c3.global_basis.z if c3 else Vector3.ZERO
	await _axis(JOY_AXIS_RIGHT_X, 1.0)
	await WalkOpening._secs(0.6)
	await _axis(JOY_AXIS_RIGHT_X, 0.0)
	await WalkOpening._frames(4)
	c3 = _tree.root.get_camera_3d()
	var turned: float = rad_to_deg(f0.angle_to(-c3.global_basis.z)) if c3 else 0.0
	_check(turned > 15.0, "camera: the right stick turns the view (%.0f degrees in 0.6 s)" % turned)
	var p0: float = float(cam.get("pitch"))
	await _axis(JOY_AXIS_RIGHT_Y, -1.0)
	await WalkOpening._secs(0.4)
	await _axis(JOY_AXIS_RIGHT_Y, 0.0)
	_check(absf(float(cam.get("pitch")) - p0) > 0.05, "camera: the right stick tilts the view (pitch %.2f -> %.2f)" % [p0, float(cam.get("pitch"))])
	var d0: float = float(cam.get("distance"))
	for k: int in 3:
		await WalkOpening._tap("zoom_in")
	await WalkOpening._secs(0.5)
	var d1: float = float(cam.get("distance"))
	for k: int in 3:
		await WalkOpening._tap("zoom_out")
	await WalkOpening._secs(0.5)
	_check(d1 < d0 - 0.2 and float(cam.get("distance")) > d1 + 0.2, "camera: the bumpers zoom in and out (%.1f -> %.1f -> %.1f m)" % [d0, d1, float(cam.get("distance"))])


## D-pad down is the Command view (robots' zones). A child presses it by accident long before he
## has a robot: whatever it shows, it must name pad buttons and B (or the same button) must give
## the play view back.
static func _command() -> void:
	var cam: Node = WalkOpening._p.get("sphere_cam")
	if cam == null or not ("view" in cam):
		return
	await WalkOpening._tap("open_command")
	await WalkOpening._secs(0.8)
	var opened: bool = str(cam.get("view")) == "command"
	print("%s note: D-pad down with no robot built: the view is '%s'" % [TAG, str(cam.get("view"))])
	if not opened:
		return
	await _scan("the Command view")
	await _shot("command_no_robot")
	await WalkOpening._tap_ui("ui_cancel")
	await WalkOpening._secs(0.8)
	var by_b: bool = str(cam.get("view")) != "command"
	if not by_b:
		await WalkOpening._tap("open_command")
		await WalkOpening._secs(0.8)
	_check(str(cam.get("view")) != "command" and WalkOpening._input_on(), "command view: %s gives the play view back and Lumi takes the stick" % ("B" if by_b else Settings.glyph("open_command")))
	_check(by_b, "command view: B leaves it (a child's first try)")


# --- Pause, Settings -------------------------------------------------------------------------------

static func _pause_and_settings() -> void:
	var pm: PauseMenu = WalkOpening._w.get("pause_menu") as PauseMenu
	if pm == null:
		_check(false, "pause: no pause menu")
		return
	WalkOpening._release_all()
	await WalkOpening._tap("pause")
	await WalkOpening._secs(0.6)
	_check(pm.is_open, "pause: Start opens the pause menu")
	if not pm.is_open:
		return
	var vp: Viewport = pm.get_viewport()
	var f: Control = vp.gui_get_focus_owner()
	_check(f is Button and f.is_visible_in_tree() and pm.is_ancestor_of(f), "pause: the focus is on a button (%s)" % (str((f as Button).text) if f is Button else str(f)))
	await _scan("the pause menu")
	await _shot("pause")
	var st: Button = pm.get("_settings_btn") as Button
	_check(await _focus_to(st), "pause: the D-pad reaches Settings")
	await WalkOpening._tap_ui("ui_accept")
	await WalkOpening._secs(0.5)
	var sp: SettingsPanel = pm.get("_settings") as SettingsPanel
	_check(sp != null and sp.is_open, "pause: A opens Settings")
	if sp and sp.is_open:
		f = vp.gui_get_focus_owner()
		_check(f != null and f.is_visible_in_tree() and sp.is_ancestor_of(f), "settings: the focus is on one of its rows (%s)" % str(f))
		var seen: Dictionary = {}
		for k: int in 6:
			await WalkOpening._tap_ui("ui_down")
			f = vp.gui_get_focus_owner()
			if f != null and f.is_visible_in_tree() and sp.is_ancestor_of(f):
				seen[f] = true
		_check(seen.size() >= 3, "settings: the D-pad walks its rows (%d different rows)" % seen.size())
		await _scan("Settings")
		await _shot("settings")
		await WalkOpening._tap_ui("ui_cancel")
		await WalkOpening._secs(0.5)
		_check(not sp.is_open and pm.is_open, "settings: B goes back to the pause menu")
		_check(vp.gui_get_focus_owner() == st, "settings: back on the pause menu the focus is on Settings again")
	var carried: int = WalkOpening._p.carried.size()
	await WalkOpening._tap_ui("ui_cancel")
	await WalkOpening._secs(0.6)
	_check(not pm.is_open and not _tree.paused, "pause: B closes the pause menu and the game runs")
	_check(WalkOpening._input_on(), "pause: Lumi takes the stick again")
	_check(WalkOpening._p.carried.size() == carried, "pause: the B that closed the menu did not drop anything")


## D-pad down (then up) until `target` has the focus.
static func _focus_to(target: Control) -> bool:
	if target == null:
		return false
	var vp: Viewport = target.get_viewport()
	for dir: String in ["ui_down", "ui_up"]:
		for k: int in 14:
			if vp.gui_get_focus_owner() == target:
				return true
			await WalkOpening._tap_ui(dir)
	return vp.gui_get_focus_owner() == target


# --- The map ---------------------------------------------------------------------------------------

static func _map() -> void:
	var sv: Variant = WalkOpening._so.layers.get("survey") if WalkOpening._so.layers else null
	if not (sv is Object):
		print("%s note: no map on this world" % TAG)
		return
	var gv: Object = sv
	WalkOpening._release_all()
	await WalkOpening._tap("open_globe")
	await WalkOpening._secs(1.0)
	_check(bool(gv.get("is_open")), "map: a tap on View opens it")
	if not bool(gv.get("is_open")):
		return
	await _scan("the map")
	await _shot("map")
	var y0: float = float(gv.get("_yaw"))
	await _axis(JOY_AXIS_RIGHT_X, 1.0)
	await WalkOpening._secs(0.6)
	await _axis(JOY_AXIS_RIGHT_X, 0.0)
	_check(absf(float(gv.get("_yaw")) - y0) > 0.2, "map: the right stick turns the globe (%.2f -> %.2f)" % [y0, float(gv.get("_yaw"))])
	var z0: float = float(gv.get("_zoom"))
	WalkOpening._send("zoom_in", true)
	await WalkOpening._secs(0.6)
	WalkOpening._send("zoom_in", false)
	await WalkOpening._secs(0.6)
	_check(absf(float(gv.get("_zoom")) - z0) > 0.05, "map: a held bumper zooms (%.2f -> %.2f)" % [z0, float(gv.get("_zoom"))])
	await WalkOpening._tap_ui("ui_cancel")
	await WalkOpening._secs(1.2)
	_check(not bool(gv.get("is_open")) and WalkOpening._input_on(), "map: B closes it and Lumi takes the stick again")


# --- The Locker, the rocket (--walk-pad-screens) -----------------------------------------------------

## The focus owner's words, for the log.
static func _fname(c: Control) -> String:
	if c == null:
		return "nothing"
	var t: String = str(c.get("text")) if "text" in c else ""
	return "%s '%s'" % [c.get_class(), t.left(24)] if t != "" else "%s %s" % [c.get_class(), c.name]


## D-pad presses in `dirs` order; returns the different controls the focus stood on.
static func _roam(root: Node, dirs: Array) -> Dictionary:
	var vp: Viewport = _tree.root
	var seen: Dictionary = {}
	for d: Array in dirs:
		for k: int in int(d[1]):
			await WalkOpening._tap_ui(str(d[0]))
			var f: Control = vp.gui_get_focus_owner()
			if f == null or not f.is_visible_in_tree() or not root.is_ancestor_of(f):
				_check(false, "%s: the focus is lost after %s x%d (on %s)" % [root.name, str(d[0]), k + 1, _fname(f)])
				return seen
			seen[f] = _fname(f)
	return seen


static func _locker() -> void:
	var w: Node = WalkOpening._w
	var cl: CanvasLayer = LockerPanel.open_overlay(w)  # (the cabinet's A prompt opens this)
	cl.name = "Locker"
	await _tree.create_timer(1.0, true, false, true).timeout
	var vp: Viewport = _tree.root
	var f: Control = vp.gui_get_focus_owner()
	_check(f != null and f.is_visible_in_tree() and cl.is_ancestor_of(f), "locker: it opens with the focus on one of its buttons (%s)" % _fname(f))
	await _scan("the Locker")
	await _shot("locker")
	var seen: Dictionary = await _roam(cl, [["ui_down", 8], ["ui_right", 6], ["ui_down", 6], ["ui_up", 3], ["ui_left", 3]])
	_check(seen.size() >= 6, "locker: the D-pad walks its choices (%d different controls: %s)" % [seen.size(), ", ".join(seen.values().slice(0, 8))])
	var style0: String = var_to_str(GameState.flags.get("lumi_style", {})) + var_to_str(GameState.get("lumi_style") if "lumi_style" in GameState else null)
	await WalkOpening._tap_ui("ui_accept")
	await _tree.create_timer(0.4, true, false, true).timeout
	f = vp.gui_get_focus_owner()
	_check(f != null and f.is_visible_in_tree() and cl.is_ancestor_of(f), "locker: after A on a choice the focus is still in the Locker (%s)" % _fname(f))
	print("%s note: locker style before / after A: %s" % [TAG, "changed" if style0 != var_to_str(GameState.flags.get("lumi_style", {})) + var_to_str(GameState.get("lumi_style") if "lumi_style" in GameState else null) else "same (a locked choice, or the look is kept elsewhere)"])
	await WalkOpening._tap_ui("ui_cancel")
	await _tree.create_timer(1.0, true, false, true).timeout
	_check(not is_instance_valid(cl) or cl.has_meta("closing"), "locker: B closes it")
	await _tree.create_timer(0.6, true, false, true).timeout
	_check(not _tree.paused and WalkOpening._input_on(), "locker: the game runs and Lumi takes the stick again")


## What a pad reaches only through the pause menu (no button of its own): the Codex, Keepsakes,
## photo mode, the radio. Each: Start, D-pad to its row, A; the screen is up (Lumi does not take
## the stick), nothing on it names a key, the D-pad never loses the focus, B gives play back.
static func _menu_screens() -> void:
	var pm: PauseMenu = WalkOpening._w.get("pause_menu") as PauseMenu
	if pm == null:
		return
	if not CameraBot.available():  # (the camera bot is a late yard build: given here, so photo mode is in the menu)
		YardBuilds.mark_built(CameraBot.ID)
		print("%s note: the camera bot is given for this run" % TAG)
	for want: String in ["Codex", "Keepsakes", "Photo mode", "Radio"]:
		WalkOpening._release_all()
		await WalkOpening._tap("pause")
		await _tree.create_timer(0.6, true, false, true).timeout
		if not pm.is_open:
			_check(false, "%s: Start opens the pause menu" % want)
			return
		var row: Button = null
		for b: Node in pm.find_children("*", "Button", true, false):
			if (b as Button).is_visible_in_tree() and (b as Button).text.begins_with(TranslationServer.translate(want)):
				row = b
		if row == null:
			print("%s note: no '%s' in the pause menu on this run (not unlocked)" % [TAG, want])
			await WalkOpening._tap_ui("ui_cancel")
			await _tree.create_timer(0.5, true, false, true).timeout
			continue
		_check(await _focus_to(row), "%s: the D-pad reaches it in the pause menu" % want)
		await WalkOpening._tap_ui("ui_accept")
		await _tree.create_timer(1.2, true, false, true).timeout
		var up: bool = not pm.is_open and (not WalkOpening._input_on() or _tree.paused or _photo_open())
		_check(up, "%s: A opens it (the pause menu is gone, the screen holds the game)" % want)
		await _scan(want)
		await _shot("menu_" + want.to_lower().replace(" ", "_"))
		var f0: Control = _tree.root.gui_get_focus_owner()
		if f0 != null:
			var lost: bool = false
			for dir: String in ["ui_down", "ui_down", "ui_right", "ui_up", "ui_left"]:
				await WalkOpening._tap_ui(dir)
				var f: Control = _tree.root.gui_get_focus_owner()
				if f == null or not f.is_visible_in_tree():
					lost = true
			_check(not lost, "%s: the D-pad never loses the focus" % want)
		for k: int in 3:  # B: out of a sub-page, then out of the screen
			if WalkOpening._input_on() and not _tree.paused and not _photo_open():
				break
			await WalkOpening._tap_ui("ui_cancel")
			await _tree.create_timer(0.8, true, false, true).timeout
		_check(WalkOpening._input_on() and not _tree.paused and not pm.is_open and not _photo_open(), "%s: B gives play back (within three presses)" % want)


## Photo mode is its own layer (it leaves the game running under a free camera).
static func _photo_open() -> bool:
	for n: Node in _tree.root.find_children("*", "PhotoMode", true, false):
		if bool(n.get("is_open")):
			return true
	return false


## Glim's panel: the left trigger held. It opens with a focus, names no key, B closes it.
static func _glim_panel() -> void:
	if not InputMap.has_action("glim_scan") or not (DevHooks.has("glim") or DevHooks.has("glim-music")):
		print("%s note: no Glim on this run (add --glim)" % TAG)
		return
	WalkOpening._release_all()
	await _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _tree.create_timer(1.2, true, false, true).timeout
	await _axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _tree.create_timer(0.5, true, false, true).timeout
	var up: bool = not WalkOpening._input_on() or _tree.paused
	_check(up, "glim: holding the left trigger opens his panel")
	if not up:
		return
	var f: Control = _tree.root.gui_get_focus_owner()
	_check(f != null and f.is_visible_in_tree(), "glim: the panel opens with the focus on one of its buttons (%s)" % _fname(f))
	await _scan("Glim's panel")
	await _shot("glim_panel")
	await WalkOpening._tap_ui("ui_cancel")
	await _tree.create_timer(0.8, true, false, true).timeout
	_check(WalkOpening._input_on() and not _tree.paused, "glim: B closes the panel and Lumi takes the stick")


static func _rocket() -> void:
	var so: SliceOrbit = WalkOpening._so
	var sites: Object = so.get("sites")
	var picker: RocketPicker = sites.get("picker") as RocketPicker if sites else null
	if picker == null or not DevHooks.has("rocket"):
		print("%s note: no rocket on this run (add --rocket)" % TAG)
		return
	var spot: Node3D = (so.get("rocket_spot") if "rocket_spot" in so else sites.get("rocket_spot")) as Node3D
	if spot == null or not spot.visible:
		_check(false, "rocket: it stands on the pad (--rocket)")
		return
	await WalkOpening._walk_to(func() -> Vector3: return spot.global_position, func() -> bool: return "Rocket" in str(WalkOpening._w.call("interact_prompt", WalkOpening._p)), "the rocket", 2.0)
	await WalkOpening._frames(6)
	_check(WalkOpening._shown_prompt().begins_with(Settings.glyph("interact") + " "), "rocket: its prompt starts with %s (%s)" % [Settings.glyph("interact"), WalkOpening._shown_prompt()])
	await _shot("rocket_prompt")
	await WalkOpening._tap("interact")
	await _tree.create_timer(0.8, true, false, true).timeout
	_check(picker.is_open, "rocket: A opens the list of bases")
	if not picker.is_open:
		return
	var f: Control = _tree.root.gui_get_focus_owner()
	_check(f is Button and f.is_visible_in_tree() and picker.is_ancestor_of(f), "rocket: the focus is on a base's button (%s)" % _fname(f))
	await _scan("the rocket's list")
	await _shot("rocket_list")
	var hubs0: int = int(GameState.stats.get("hubs_seen", 0))
	var flown0: int = int((GameState.orbit as Dictionary).get("hubs_flown", 0)) if "orbit" in GameState and GameState.orbit is Dictionary else 0
	await WalkOpening._tap_ui("ui_accept")
	await _tree.create_timer(1.5, true, false, true).timeout
	var flying: bool = not picker.is_open
	_check(flying, "rocket: A on a base's button starts the flight (the list closes)")
	if not flying:
		await WalkOpening._tap_ui("ui_cancel")
		await _tree.create_timer(0.6, true, false, true).timeout
		_check(not picker.is_open, "rocket: B closes the list")
		return
	for k: int in 240:
		if WalkOpening._input_on() and (int(GameState.stats.get("hubs_seen", 0)) > hubs0 or (GameState.orbit is Dictionary and int((GameState.orbit as Dictionary).get("hubs_flown", 0)) > flown0)):
			break
		await _tree.create_timer(0.5, true, false, true).timeout
	_check(WalkOpening._input_on(), "rocket: after the flight Lumi takes the stick at the new base")
	await _scan("the new base")
	await _shot("arrived")


# --- Quit and Continue -----------------------------------------------------------------------------

## Start, the D-pad to Quit, A (the game saves and goes to the title), A on the focused Continue.
static func _quit_and_continue(label: String) -> void:
	WalkOpening._release_all()
	await WalkOpening._frames(3)
	var pm: PauseMenu = WalkOpening._w.get("pause_menu") as PauseMenu
	var before: Dictionary = WalkOpening._snap()
	await WalkOpening._tap("pause")
	await WalkOpening._secs(0.6)
	_check(pm != null and pm.is_open, "%s: Start opens the pause menu" % label)
	if pm == null or not pm.is_open:
		return
	var quit: Button = null
	for b: Node in pm.find_children("*", "Button", true, false):
		if (b as Button).text == TranslationServer.translate("Quit") and (b as Button).is_visible_in_tree():
			quit = b
	_check(await _focus_to(quit), "%s: the D-pad reaches Quit" % label)
	if quit == null:
		return
	for a: String in ["fresh", "objective", "orbit"]:  # a restart has none of these
		DevHooks.args.erase(a)
	DevHooks.args["menu"] = "title"  # any dev flag makes the title skip itself: show it, as a restart does
	if bool(GameState.flags.get("intro_done", false)):
		DevHooks.args.erase("intro")
	await WalkOpening._tap_ui("ui_accept")
	var menu: Node = null
	for k: int in 120:
		var sc: Node = _tree.current_scene
		if sc and sc.get("_continue") is Button and (sc.get("_continue") as Button).is_visible_in_tree():
			menu = sc
			break
		await WalkOpening._secs(0.5)
	_check(menu != null, "%s: A on Quit saves and shows the title, Continue is offered" % label)
	if menu == null:
		return
	for k: int in 120:  # the loading veil fades over the title: a player presses when he sees the buttons
		if not Loader.busy():
			break
		await WalkOpening._secs(0.5)
	await WalkOpening._secs(1.0)
	var cont: Button = menu.get("_continue") as Button
	_check(cont.get_viewport().gui_get_focus_owner() == cont, "%s: on the title the focus is on Continue (%s)" % [label, str(cont.get_viewport().gui_get_focus_owner())])
	await _scan("the title")
	await _shot("title")
	WalkOpening._next_so = null
	await WalkOpening._tap_ui("ui_accept")
	DevHooks.args.erase("menu")
	for k: int in 600:
		if WalkOpening._next_so != null:
			break
		await WalkOpening._secs(0.5)
	_check(WalkOpening._next_so != null, "%s: A on Continue loads the game" % label)
	if WalkOpening._next_so == null:
		return
	await WalkOpening._bind(WalkOpening._next_so)
	WalkOpening._next_so = null
	await WalkOpening._wait(func() -> bool: return WalkOpening._ob.revealed and WalkOpening._input_on(), 120.0)
	await WalkOpening._secs(2.5)
	_check(WalkOpening._input_on(), "%s: after Continue Lumi takes the stick" % label)
	var after: Dictionary = WalkOpening._snap()
	for k: String in ["card", "checklist", "cubes", "parts", "carried", "bench_ok", "tower", "glim", "bench_tier", "robots", "upgrades"]:
		_check(str(before[k]) == str(after[k]), "%s: after Continue %s is the same (%s, was %s)" % [label, k, str(after[k]), str(before[k])])
	_check(Settings.last_input_pad, "%s: the prompts still follow the controller" % label)


# --- Reading the screen ----------------------------------------------------------------------------

## Every text on screen now: none names a key or the mouse; the prompt line starts with the pad's
## button.
static func _scan(label: String) -> void:
	await WalkOpening._frames(3)
	_scans += 1
	var found: Array[String] = []
	_scan_node(_tree.root, found)
	_check(found.is_empty(), "%s: nothing on screen names a key or the mouse%s" % [label, "" if found.is_empty() else " (" + "; ".join(found.slice(0, 6)) + ")"])
	var hud: Node = WalkOpening._w.get("hud") if is_instance_valid(WalkOpening._w) else null
	var pl: Label = hud.get("_prompt") as Label if hud else null
	if pl and pl.is_visible_in_tree() and pl.text.strip_edges() != "" and str(WalkOpening._p.get("prompt")) != "" and not str(WalkOpening._p.get("prompt")).begins_with("~"):
		_check(pl.text.begins_with(Settings.glyph("interact") + " "), "%s: the prompt line starts with %s (%s)" % [label, Settings.glyph("interact"), pl.text])


static var _songs_cache: Array[String] = []
static var _songs_read: bool = false


## Song titles and band names from data/songs.json (shown when a song starts; never a key name).
static func _song_names() -> Array[String]:
	if _songs_read:
		return _songs_cache
	_songs_read = true
	var f: FileAccess = FileAccess.open("res://data/songs.json", FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f else null
	if d is Dictionary:
		for e: Variant in (d as Dictionary).get("songs", []):
			if e is Dictionary and str((e as Dictionary).get("title", "")) != "":
				_songs_cache.append(str((e as Dictionary)["title"]))
		var a: Variant = (d as Dictionary).get("artists", {})
		for e: Variant in (a.values() if a is Dictionary else (a if a is Array else [])):
			if e is Dictionary and str((e as Dictionary).get("name", "")) != "":
				_songs_cache.append(str((e as Dictionary)["name"]))
	return _songs_cache


static func _scan_node(n: Node, found: Array[String]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	if n is PromptGlyph and (n as PromptGlyph).is_visible_in_tree():  # a drawn badge: it must be the pad's own
		var pg: PromptGlyph = n
		if not pg.pad() or (not pg.action.begins_with("@") and not pg.action.begins_with("#") and pg.action != "" and not PromptGlyph.has_binding(pg.action, true)):
			found.append("a keyboard badge for '%s' (%s)" % [pg.action, pg.get_parent().name])
	if n is Control and (n as Control).is_visible_in_tree() and (n as Control).modulate.a > 0.05:
		var t: String = ""
		if n is RichTextLabel:
			t = (n as RichTextLabel).get_parsed_text()
		elif n is Label or n is Button:
			t = str(n.get("text"))
		if t != "":
			for nm: String in _song_names():  # a song's own name ("Morning Shift" on the now-playing line) is no key
				t = t.replace(nm, "")
			var m: RegExMatch = _re.search(t)
			if m:
				found.append("'%s' in \"%s\" (%s)" % [m.get_string(), t.replace("\n", " ").left(70), n.name])
	for c: Node in n.get_children():
		_scan_node(c, found)


# --- Pad events ------------------------------------------------------------------------------------

static func _button(b: JoyButton, frames: int = 6) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = b
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await WalkOpening._frames(frames)
	await WalkOpening._frames(3)


static func _axis(axis: JoyAxis, value: float) -> void:
	var m := InputEventJoypadMotion.new()
	m.device = 0
	m.axis = axis
	m.axis_value = value
	Input.parse_input_event(m)
	Input.flush_buffered_events()
	await WalkOpening._frames(1)


## View held for `s` seconds of real time (ui/pad_hold.gd counts process time), then let go.
static func _hold_view(s: float) -> void:
	var ev: InputEvent = Settings.binding("open_globe", true)
	if not (ev is InputEventJoypadButton):
		_check(false, "no pad button on the map action")
		return
	var b: JoyButton = (ev as InputEventJoypadButton).button_index
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _tree.create_timer(s, true, false, true).timeout
	await WalkOpening._frames(2)
	var r := InputEventJoypadButton.new()
	r.device = 0
	r.button_index = b
	r.pressed = false
	Input.parse_input_event(r)
	Input.flush_buffered_events()
	await WalkOpening._frames(8)
