class_name WalkPadTitle
extends Node
## [g4pad] The title screen on a controller alone (its own save folder: it erases profiles).
## Joypad events only; a spy on the window's input fails the walk on any key or mouse event.
##   1. first launch: PLAY has the focus, the D-pad walks PLAY / Settings / Quit and never loses it;
##   2. three profiles played: CONTINUE has the focus, the D-pad reaches every profile's button,
##      PROFILES and Settings; A on Settings opens it, B comes back to the same button;
##   3. the Profiles page: A opens it with the focus on a button; the D-pad reaches Delete, A asks
##      first with the focus on Cancel, A on Cancel keeps the save; Delete then really deletes only
##      that profile; Rename opens a box a pad can leave again (B); B closes the page;
##   4. nothing on any of these screens names a key or the mouse;
##   5. A on CONTINUE starts the game.
## `godot --headless --path . -- --menu --walk-pad-title --save-dir=NAME`: [walk-pad-title] lines,
## exit 1 on a failure. --walk-pad-shots=/abs/dir (rendered) saves a frame of each state.
## In tools/check_exit.sh.

const TAG: String = "[walk-pad-title]"

var _fails: Array[String] = []
var _bad_events: Array[String] = []
var _pad_events: int = 0
var _re: RegEx
var _shot_n: int = 0


static func attach(tree: SceneTree) -> void:
	if tree.root.has_node("WalkPadTitle"):
		return
	var r := WalkPadTitle.new()
	r.name = "WalkPadTitle"
	tree.root.add_child.call_deferred(r)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	if SaveManager.dev_dir == "":
		print("%s FAIL: needs --save-dir=NAME (it erases profiles)" % TAG)
		get_tree().quit(1)
		return
	_re = RegEx.new()
	_re.compile(WalkPad.KEY_WORDS)
	get_tree().root.window_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			_pad_events += 1
		elif (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventMouseMotion) and _bad_events.size() < 12:
			_bad_events.append(ev.as_text()))
	for n: int in range(1, SaveManager.PROFILES + 1):
		SaveManager.delete_profile(n)
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()

	# 1. First launch.
	var m: Node = await _title()
	await _press(JOY_BUTTON_LEFT_SHOULDER)  # any button: the game now knows a controller is in use
	_check(Settings.last_input_pad, "the game knows a controller is in use")
	_check(_focus() == m.get("_play") and m.get("_play") != null, "first launch: PLAY has the focus (%s)" % _fname(_focus()))
	var seen: Dictionary = await _roam(m.get("_ui") as Control, [[JOY_BUTTON_DPAD_DOWN, 5], [JOY_BUTTON_DPAD_UP, 5]])
	_check(seen.size() >= 3, "first launch: the D-pad walks PLAY, Settings and Quit (%s)" % ", ".join(seen.values()))
	_scan("first launch")
	await _shot("first_launch")

	# 2. Three profiles played.
	for n: int in [1, 2, 3]:
		_write_save(n, [3000.0, 5400.0, 600.0][n - 1])
	m = await _title()
	_check(_focus() == m.get("_continue"), "three profiles: CONTINUE has the focus (%s)" % _fname(_focus()))
	_scan("the title with three profiles")
	await _shot("three_profiles")
	var st: Button = null
	for b: Node in (m.get("_menu_box") as Node).find_children("*", "Button", true, false):
		if (b as Button).text.to_lower() == tr("Settings").to_lower() and (b as Button).is_visible_in_tree():
			st = b
	var at_settings: bool = await _go_to(st)
	_check(at_settings, "title: the D-pad reaches Settings")
	var sp: SettingsPanel = m.get("_settings") as SettingsPanel
	if at_settings:
		await _press(JOY_BUTTON_A)
		await _wait(0.6)
		_check(sp != null and sp.is_open, "title: A opens Settings")
	if at_settings and sp and sp.is_open:
		_check(_focus() != null and sp.is_ancestor_of(_focus()), "title settings: the focus is on one of its rows (%s)" % _fname(_focus()))
		_scan("the title's Settings")
		await _press(JOY_BUTTON_B)
		await _wait(0.6)
		_check(not sp.is_open, "title settings: B closes it")
		_check(_focus() == st, "title settings: the focus is back on Settings (%s)" % _fname(_focus()))

	# 3. The Profiles page.
	var at_profiles: bool = await _go_to(m.get("_profiles_btn") as Button)
	_check(at_profiles, "title: the D-pad reaches PROFILES")
	if at_profiles:
		await _press(JOY_BUTTON_A)
		await _wait(0.6)
	var pk: ProfilePicker = m.get("_picker")
	_check(pk != null and pk.visible, "profiles: A opens the page")
	if pk and pk.visible:
		_check(_focus() is Button and pk.is_ancestor_of(_focus()), "profiles: the focus is on a button (%s)" % _fname(_focus()))
		_scan("the Profiles page")
		await _shot("profiles_page")
		for n: int in [2, 3]:
			_check(await _go_to(_row_btn(pk, n, tr("Continue"))), "profiles: the D-pad reaches profile %d's Continue" % n)
		var at_del: bool = await _go_to(_row_btn(pk, 3, tr("Delete")))
		_check(at_del, "profiles: the D-pad reaches profile 3's Delete")
		if not at_del:
			_finish()
			return
		await _press(JOY_BUTTON_A)
		await _wait(0.4)
		_check(pk.get("_dialog") != null, "profiles: Delete asks first")
		_check(_focus() is Button and (_focus() as Button).text == tr("Cancel"), "profiles: the question opens with the focus on Cancel (%s)" % _fname(_focus()))
		_scan("the Delete question")
		await _shot("delete_confirm")
		await _press(JOY_BUTTON_A)
		await _wait(0.4)
		_check(pk.get("_dialog") == null and _has_save(3), "profiles: A on Cancel keeps the profile")
		_check(_focus() is Button and pk.is_ancestor_of(_focus()), "profiles: the focus is back on the page (%s)" % _fname(_focus()))
		_check(await _go_to(_row_btn(pk, 3, tr("Delete"))), "profiles: Delete again")
		await _press(JOY_BUTTON_A)
		await _wait(0.4)
		var yes: Button = _dialog_btn(pk, tr("Delete"))
		var at_yes: bool = await _go_to(yes)
		_check(at_yes, "profiles: the D-pad reaches the question's Delete")
		if not at_yes:
			_finish()
			return
		await _press(JOY_BUTTON_A)
		await _wait(0.5)
		_check(not _has_save(3) and _has_save(1) and _has_save(2), "profiles: A on Delete erases that profile and no other")
		_check(_focus() is Button and pk.is_ancestor_of(_focus()) and _focus().is_visible_in_tree(), "profiles: after the delete the focus is on a button of the page (%s)" % _fname(_focus()))
		# The freed slot takes a new profile: A opens the name box, B backs out with nothing added.
		var add: Button = _row_btn(pk, 3, tr("New profile"))
		var at_add: bool = add != null and await _go_to(add)
		_check(at_add, "profiles: the D-pad reaches New profile in the free slot")
		if at_add:
			await _press(JOY_BUTTON_A)
			await _wait(0.4)
			_check(_dialog_btn(pk, tr("Play")) != null, "profiles: A on New profile asks for a name")
			_check(await _go_to(_dialog_btn(pk, tr("Play"))), "profiles: the D-pad reaches the name box's Play")
			await _press(JOY_BUTTON_B)
			await _wait(0.4)
			_check(pk.get("_dialog") == null and SaveManager.profile_slot == 1 and not _has_save(3), "profiles: B adds nothing")
			_check(_focus() == add, "profiles: the focus is back on New profile (%s)" % _fname(_focus()))
		# Rename: a text box. A pad has no keys: it must at least be possible to leave it.
		var rn: Button = _row_btn(pk, 2, tr("Rename"))
		if rn and await _go_to(rn):
			await _press(JOY_BUTTON_A)
			await _wait(0.4)
			_check(pk.get("_dialog") != null, "profiles: Rename opens its box")
			await _shot("rename_box")
			await _press(JOY_BUTTON_B)
			await _wait(0.4)
			_check(pk.get("_dialog") == null, "profiles: B leaves the Rename box (a pad cannot type)")
			_check(_focus() is Button and pk.is_ancestor_of(_focus()), "profiles: the focus is back on the page after Rename (%s)" % _fname(_focus()))
		await _press(JOY_BUTTON_B)
		await _wait(0.6)
		_check(not is_instance_valid(pk) or not pk.visible, "profiles: B closes the page")
		m = await _title(false)  # (a deleted profile rebuilds the title: wait for it as a player would)
		_check(_focus() is Button and (m.get("_ui") as Control).is_ancestor_of(_focus()) and _focus().is_visible_in_tree(), "profiles: back on the title the focus is on a button (%s)" % _fname(_focus()))

	# 5. CONTINUE.
	m = await _title()
	_check(_focus() == m.get("_continue"), "CONTINUE has the focus again (%s)" % _fname(_focus()))
	await _press(JOY_BUTTON_A)
	await _wait(0.5)
	# The title may already be gone by now: then the game's scene has to be the one that is up or loading.
	var cs: Node = get_tree().current_scene
	_check(bool(m.get("_leaving")) if is_instance_valid(m) else Loader.busy() or (cs != null and cs.scene_file_path != PauseMenu.TITLE_SCENE), "A on CONTINUE starts the game")
	_finish()


func _finish() -> void:
	_check(_pad_events > 20, "played with joypad events (%d seen by the window)" % _pad_events)
	_check(_bad_events.is_empty(), "no key or mouse event was needed (%s)" % (", ".join(_bad_events) if not _bad_events.is_empty() else "none sent"))
	_check(Settings.last_input_pad, "the prompts follow the controller to the end")
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	get_tree().quit(0 if _fails.is_empty() else 1)


## The title screen built anew (as after a start), faded in.
func _title(restart: bool = true) -> Node:
	if restart:
		get_tree().change_scene_to_file(PauseMenu.TITLE_SCENE)
	for k: int in 1800:
		await _wait(0.1)
		var cs: Node = get_tree().current_scene
		if cs != null and cs.scene_file_path == PauseMenu.TITLE_SCENE and cs.get("_menu_box") != null and not bool(cs.get("_leaving")):
			var main: Control = cs.get("_main")
			if main != null and main.modulate.a > 0.95 and not Loader.busy():
				await _wait(0.3)
				return cs
	_check(false, "the title screen comes up")
	return get_tree().current_scene


func _write_save(n: int, played: float) -> void:
	var d: Dictionary = GameState.to_dict()
	d["stats"] = {"time_played": played}
	d["saved_unix"] = Time.get_unix_time_from_system()
	DirAccess.make_dir_recursive_absolute(SaveManager.profile_dir(n))
	SaveManager.write_dict(SaveManager.profile_dir(n).path_join("slot_0.save"), d)


func _has_save(n: int) -> bool:
	return FileAccess.file_exists(SaveManager.profile_dir(n).path_join("slot_0.save"))


func _row_btn(pk: ProfilePicker, n: int, text: String) -> Button:
	var grid: Array = pk.get("_grid")
	if n - 1 >= grid.size():
		return null
	for b: Variant in grid[n - 1]:
		if b is Button and (b as Button).text == text:
			return b
	return null


func _dialog_btn(pk: ProfilePicker, text: String) -> Button:
	var dlg: Control = pk.get("_dialog")
	if dlg == null:
		return null
	for b: Node in dlg.find_children("*", "Button", true, false):
		if (b as Button).text == text:
			return b
	return null


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _fname(c: Control) -> String:
	if c == null:
		return "nothing"
	var t: String = str(c.get("text")) if "text" in c else ""
	return "%s '%s'" % [c.get_class(), t.left(24)] if t != "" else "%s %s" % [c.get_class(), c.name]


## D-pad presses towards `target` (down / up first, then left / right), as a player's eye leads
## his thumb. True when it has the focus.
func _go_to(target: Control) -> bool:
	if target == null or not target.is_visible_in_tree():
		return false
	var stuck: int = 0
	for k: int in 40:
		var f: Control = _focus()
		if f == target:
			return true
		if f == null:
			return false
		var d: Vector2 = target.get_global_rect().get_center() - f.get_global_rect().get_center()
		var vert: bool = absf(d.y) > 12.0 and (stuck % 2 == 0 or absf(d.x) <= 12.0)
		var btn: JoyButton = (JOY_BUTTON_DPAD_DOWN if d.y > 0.0 else JOY_BUTTON_DPAD_UP) if vert else (JOY_BUTTON_DPAD_RIGHT if d.x > 0.0 else JOY_BUTTON_DPAD_LEFT)
		await _press(btn)
		if _focus() == f:
			stuck += 1
			if stuck > 4:
				return false
	return _focus() == target


func _roam(root: Control, dirs: Array) -> Dictionary:
	var seen: Dictionary = {}
	for d: Array in dirs:
		for k: int in int(d[1]):
			await _press(d[0])
			var f: Control = _focus()
			if f == null or not f.is_visible_in_tree() or not root.is_ancestor_of(f):
				_check(false, "the focus is lost after a D-pad press (on %s)" % _fname(f))
				return seen
			seen[f] = _fname(f)
	return seen


func _scan(label: String) -> void:
	var found: Array[String] = []
	WalkPad._re = _re
	WalkPad._scan_node(get_tree().root, found)
	_check(found.is_empty(), "%s: nothing on screen names a key or the mouse%s" % [label, "" if found.is_empty() else " (" + "; ".join(found.slice(0, 6)) + ")"])


func _press(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(3)


func _frames(n: int) -> void:
	for k: int in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


func _shot(shot: String) -> void:
	if not DevHooks.has("walk-pad-shots") or DisplayServer.get_name() == "headless":
		return
	await _frames(3)
	DevHooks.save_viewport("%s/title_%02d_%s.png" % [DevHooks.get_s("walk-pad-shots", "screenshots/walk_pad"), _shot_n, shot])
	_shot_n += 1
