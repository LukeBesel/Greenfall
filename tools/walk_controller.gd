class_name WalkController
extends Node
## Can the whole game be played with a controller only? Joypad events only (a spy on the window's
## input fails the walk on any key or mouse event), from the title: Settings (a value changed by
## D-pad and by stick), the save profiles, a new game, the film, move / look / scoop / sell / the
## workbench / a purchase (the opening checklist), save and quit, Continue, then every screen.
## For every screen: the focus is on it when it opens, the D-pad reaches every button, the focused
## one carries the focus ring, nothing names a key, B closes it, the focus is not lost after.
## `godot --headless --path . -- --menu --intro --walk-controller --save-dir=NAME`: one
## [walk-controller] PASS / FAIL line per screen, exit 1 on a failure (a screen it could not get to
## is one: "NOT TESTED"). tools/check_exit.sh runs it. --walk-controller-shots=/abs
## (rendered) saves a picture of each screen; --walk-controller-only=screens goes straight from a new
## game to the screens.

const TAG: String = "[walk-controller]"
const DPAD: Array[JoyButton] = [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT]
const SIDES: Array[Side] = [SIDE_BOTTOM, SIDE_RIGHT, SIDE_TOP, SIDE_LEFT]

var _bad_events: Array[String] = []
var _pad_events: int = 0
var _screen: String = ""
var _wrong: Array[String] = []
var _failed: Array[String] = []
var _passed: int = 0
var _so: SliceOrbit
var _w: Node
var _shot_n: int = 0


static func attach(tree: SceneTree) -> void:
	if tree.root.has_node("WalkController"):
		return
	# --walk-controller-more: the parts this walk leaves out (tools/walk_controller_more.gd).
	var file: String = "walk_controller_more" if DevHooks.has("walk-controller-more") else "walk_controller"
	var r: Node = (load("res://tools/%s.gd" % file) as GDScript).new()
	r.name = "WalkController"
	tree.root.add_child.call_deferred(r)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	if SaveManager.dev_dir == "":
		print("%s FAIL: needs --save-dir=NAME" % TAG)
		get_tree().quit(1)
		return
	WalkOpening._active = true
	WalkOpening._pad = true
	WalkOpening._reloads = false
	WalkOpening._full = false
	WalkOpening._tree = get_tree()
	WalkOpening._ts = maxf(Engine.time_scale, 1.0)
	WalkPad._tree = get_tree()
	WalkPad._re = RegEx.new()
	WalkPad._re.compile(WalkPad.KEY_WORDS)
	get_tree().root.window_input.connect(_spy)
	for n: int in range(1, SaveManager.PROFILES + 1):
		SaveManager.delete_profile(n)
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()

	var late: Array[String] = ["locker", "glim", "glim-music", "rocket", "garden"]
	if DevHooks.get_s("walk-controller-only", "") == "screens":  # a short run (screenshots)
		for a: String in late:
			DevHooks.args[a] = "1"
		if await _enter(true):
			await _screens_part()
	else:
		await _title_part()
		if await _enter(true):
			await _play_part()
			await _save_and_quit()
			# Back with the late things standing, so every screen has its real way in.
			for a: String in late:
				DevHooks.args[a] = "1"
			if await _enter(false):
				await _screens_part()
				await _save_and_quit()

	_begin("controller only")
	_check(_bad_events.is_empty(), "a key or mouse event got in: %s" % ", ".join(_bad_events))
	_check(_pad_events > 100, "only %d joypad events seen" % _pad_events)
	_check(Settings.last_input_pad, "the prompts fell back to the keyboard")
	_end()
	print("%s %d passed, %d failed%s" % [TAG, _passed, _failed.size(), "" if _failed.is_empty() else ": " + ", ".join(_failed)])
	print("%s %s" % [TAG, "PASS" if _failed.is_empty() else "FAIL"])
	get_tree().quit(0 if _failed.is_empty() else 1)


func _spy(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		_pad_events += 1
	elif (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventMouseMotion) and _bad_events.size() < 8:
		_bad_events.append(ev.as_text())


# --- The verdict lines ---------------------------------------------------------------------------

func _begin(screen: String) -> void:
	_screen = screen
	_wrong = []


func _check(ok: bool, what: String) -> void:
	if not ok:
		_wrong.append(what)
		print("%s   - %s: %s" % [TAG, _screen, what])


func _end() -> void:
	if _wrong.is_empty():
		_passed += 1
		print("%s PASS %s" % [TAG, _screen])
	else:
		_failed.append(_screen)
		print("%s FAIL %s: %s" % [TAG, _screen, "; ".join(_wrong)])


# --- The title -----------------------------------------------------------------------------------

func _title_part() -> void:
	var m: Node = await _title()
	await _press(JOY_BUTTON_LEFT_SHOULDER)  # the first thing a pad player does is press a button
	_begin("title")
	await _audit(m.get("_ui") as Control)
	await _shot("title")
	_end()

	_begin("title settings")
	var st: Button = _button_named(m.get("_menu_box") as Node, "Settings")
	if await _go_to(st):
		await _press(JOY_BUTTON_A)
		await _wait(0.6)
		var sp: SettingsPanel = m.get("_settings") as SettingsPanel
		_check(sp != null and sp.is_open, "A does not open it")
		if sp and sp.is_open:
			Settings.save_settings()
			var keep: String = FileAccess.get_file_as_string(Settings.SETTINGS_PATH)
			await _audit(sp)
			await _change_value(sp)
			await _tabs(sp)
			await _close_with_b(func() -> bool: return sp.is_open)
			_check(_focus() == st, "after B the focus is not back on Settings (%s)" % _fname(_focus()))
			_put_back(keep)
	else:
		_check(false, "the D-pad does not reach Settings")
	_end()

	_begin("save profiles")
	var pbtn: Button = m.get("_profiles_btn") as Button
	if pbtn == null or not pbtn.is_visible_in_tree():  # first launch: no Profiles button, by design
		print("%s note: no Profiles button before anybody has played" % TAG)
	else:
		await _profiles(m, pbtn)
	_end()


func _profiles(m: Node, pbtn: Button) -> void:
	if not await _go_to(pbtn):
		_check(false, "the D-pad does not reach Profiles")
		return
	await _press(JOY_BUTTON_A)
	await _wait(0.6)
	var pk: Control = m.get("_picker") as Control
	_check(pk != null and pk.visible, "A does not open it")
	if pk == null or not pk.visible:
		return
	await _audit(pk)
	await _close_with_b(func() -> bool: return is_instance_valid(pk) and pk.visible)
	_check(_focus() == pbtn, "after B the focus is not back on Profiles (%s)" % _fname(_focus()))


## On the Basics page: down to a slider, then D-pad left and the left stick right.
func _change_value(sp: SettingsPanel) -> void:
	for k: int in 20:
		if _focus() is Slider:
			break
		await _press(JOY_BUTTON_DPAD_DOWN)
	var s: Slider = _focus() as Slider
	if s == null:
		_check(false, "no slider reached by D-pad")
		return
	var v0: float = s.value
	var left_first: bool = v0 > s.min_value + 0.001
	await _press(JOY_BUTTON_DPAD_LEFT if left_first else JOY_BUTTON_DPAD_RIGHT)
	var v1: float = s.value
	_check(absf(v1 - v0) > 0.0001, "the D-pad does not change the slider (%.2f)" % v0)
	var dir: float = 1.0 if left_first else -1.0
	await _stick(JOY_AXIS_LEFT_X, dir)
	_check(absf(s.value - v1) > 0.0001, "the left stick does not change the slider (%.2f)" % v1)


## The D-pad walk steps every cycler and toggle it passes: put the settings back as they were.
func _put_back(text: String) -> void:
	var f: FileAccess = FileAccess.open(Settings.SETTINGS_PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	Settings.load_settings()
	Settings.apply_language()
	Settings.apply_ui_scale()
	Settings.apply_display()


## RB through the tabs (when the full tab row is open) and back; the focus stays on the panel.
func _tabs(screen: Node) -> void:
	for k: int in 6:
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
		await _wait(0.15)
		var f: Control = _focus()
		if f == null or not f.is_visible_in_tree() or not screen.is_ancestor_of(f):
			_check(false, "focus lost after RB x%d (%s)" % [k + 1, _fname(f)])
			return


# --- Into the game, out to the title -------------------------------------------------------------

## A on PLAY (a new game) or CONTINUE on the title; waits for the world.
func _enter(fresh: bool) -> bool:
	_begin("new game" if fresh else "continue")
	var m: Node = await _title(fresh)
	print("%s   . on the title, focus %s" % [TAG, _fname(_focus())])
	var b: Button = m.get("_play" if fresh else "_continue") as Button
	_check(b != null and _focus() == b, "the focus is not on %s (%s)" % ["PLAY" if fresh else "CONTINUE", _fname(_focus())])
	if b == null or not await _go_to(b):
		_check(false, "the D-pad does not reach it")
		_end()
		return false
	await _press(JOY_BUTTON_A)
	print("%s   . A on %s" % [TAG, b.text])
	if fresh:
		await _name_box(m)
		_begin("new game")
	_so = null
	for k: int in 3000:
		await _wait(0.2)
		var sc: Node = get_tree().current_scene
		if sc and sc.get("orbit") is SliceOrbit:
			_so = sc.get("orbit")
			_w = sc
			break
	var ok: bool = _so != null and await WalkOpening._bind(_so)
	_check(ok, "the world did not come up")
	if ok and fresh:
		_end()
		await _film()
	else:
		if ok:
			await WalkOpening._wait(func() -> bool: return WalkOpening._input_on(), 200.0)
			_check(WalkOpening._input_on(), "Lumi does not take the stick")
		_end()
	return ok


## PLAY on an empty profile asks for a name first: B backs out, the D-pad reaches its Play.
func _name_box(m: Node) -> void:
	_begin("new game name box")
	await _wait(0.6)
	var pk: ProfilePicker = m.get("_picker") as ProfilePicker
	var dlg: Control = pk.get("_dialog") as Control
	_check(pk.visible and dlg != null, "it does not open")
	if dlg == null:
		_end()
		return
	await _audit(dlg)
	await _shot("name_box")
	await _press(JOY_BUTTON_B)
	await _wait(0.6)
	_check(pk.get("_dialog") == null, "one press of B does not close it")
	_check(_focus() != null and _focus().is_visible_in_tree(), "no focus after B (%s)" % _fname(_focus()))
	for k: int in 2:  # back on the page behind it, or on the title
		if pk.visible:
			await _press(JOY_BUTTON_B)
			await _wait(0.6)
	var play: Button = m.get("_play") as Button
	_check(_focus() == play, "back on the title the focus is not on PLAY (%s)" % _fname(_focus()))
	if await _go_to(play):
		await _press(JOY_BUTTON_A)
		await _wait(0.6)
	dlg = pk.get("_dialog") as Control
	var yes: Button = _button_named(dlg, "Play") if dlg else null
	if yes and await _go_to(yes):
		await _press(JOY_BUTTON_A)
	else:
		_check(false, "the D-pad does not reach its Play")
	_end()


func _film() -> void:
	_begin("opening film")
	var intro: Intro = _w.get("intro") as Intro
	if intro != null:  # a new game from the title plays it, with or without --intro
		await WalkOpening._wait(func() -> bool: return intro.running or bool(GameState.flags.get("intro_done", false)), 900.0)
	if intro == null or not intro.running:
		_check(false, "the film did not play")
		await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and not Loader.busy(), 200.0)
		await _wait(2.0)
		_end()
		return
	await _wait(3.0)
	var pauser: StoryPause = intro.get("_pauser") as StoryPause
	await _press(JOY_BUTTON_A)
	_check(pauser != null and pauser.paused, "A does not pause it")
	await _scan()
	await _shot("film")
	await _press(JOY_BUTTON_A)
	_check(pauser != null and not pauser.paused, "A does not resume it")
	await _press(JOY_BUTTON_B)
	await WalkOpening._wait(func() -> bool: return not intro.running, 15.0)
	_check(not intro.running, "B does not skip it")
	await WalkOpening._wait(func() -> bool: return WalkOpening._ob.revealed and WalkOpening._input_on(), 200.0)
	var pm: PauseMenu = _w.get("pause_menu") as PauseMenu
	_check(WalkOpening._input_on() and (pm == null or not pm.is_open), "Lumi does not take the stick after it")
	_end()


func _save_and_quit() -> void:
	_begin("save and quit to title")
	WalkOpening._release_all()
	var pm: PauseMenu = _w.get("pause_menu") as PauseMenu
	await _press(JOY_BUTTON_START)
	await _wait(0.6)
	_check(pm != null and pm.is_open, "Start does not open the pause menu")
	var quit: Button = _button_named(pm, "Quit") if pm else null
	if quit and await _go_to(quit):
		for a: String in ["fresh", "objective", "orbit", "intro", "locker", "glim", "glim-music", "rocket", "garden"]:
			DevHooks.args.erase(a)
		await _press(JOY_BUTTON_A)
		var m: Node = await _title(false)
		_check(m.get("_continue") != null and _focus() == m.get("_continue"), "on the title the focus is not on CONTINUE (%s)" % _fname(_focus()))
		_check(FileAccess.file_exists(SaveManager.profile_dir(1).path_join("slot_0.save")), "no save file")
	else:
		_check(false, "the D-pad does not reach Quit (%s, focus %s)" % [str(quit), _fname(_focus())])
	_end()


func _title(restart: bool = true) -> Node:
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


# --- Play: move, look, scoop, sell, workbench, buy -------------------------------------------------

func _play_part() -> void:
	# The opening checklist: fix the bench (A), scoop (RT), sell at the bin, buy at the workbench.
	_begin("scoop, sell, workbench, buy")
	WalkOpening._fails.clear()
	var sold0: int = int(GameState.stats.get("junk_dumps", 0))
	await WalkOpening._checklist()
	_check(int(GameState.stats.get("junk_dumps", 0)) > sold0, "nothing was sold")
	for f: String in WalkOpening._fails:
		_check(false, f)
	# The checklist's last step: buy at the workbench.
	var scr: UpgradesScreen = _w.get("upgrades") as UpgradesScreen
	WalkHome._set_money(500.0, 20.0)  # dev: what a few more loads would pay
	await WalkOpening._open_bench()
	_check(scr.is_open, "A at the bench does not open the workbench")
	if scr.is_open:
		await _scan()
		await _buy(scr)
		await _close_with_b(func() -> bool: return scr.is_open)
	await _wait(0.6)
	var tut: Tutorial = _w.get("tutorial") as Tutorial
	_check(tut == null or tut.done(), "the checklist is not finished (%s)" % (tut.step_id() if tut else ""))
	await _scan()
	_end()

	_begin("move and look")
	var p: Patch = WalkOpening._p
	var at: Vector3 = p.global_position
	await _axis(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(0.8)
	await _axis(JOY_AXIS_LEFT_Y, 0.0)
	_check(p.global_position.distance_to(at) > 0.5, "the left stick does not move Lumi (%.1f m)" % p.global_position.distance_to(at))
	var cam3: Camera3D = get_viewport().get_camera_3d()
	var f0: Vector3 = -cam3.global_basis.z
	await _axis(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(0.6)
	await _axis(JOY_AXIS_RIGHT_X, 0.0)
	_check(f0.angle_to(-get_viewport().get_camera_3d().global_basis.z) > 0.25, "the right stick does not turn the view")
	await _scan()
	await _shot("play")
	_end()


# --- Every screen ----------------------------------------------------------------------------------

func _screens_part() -> void:
	WalkHome._bind(_so)
	await WalkHome._wait_world()
	WalkHome._base_state()
	YardBuilds.mark_built(CameraBot.ID)
	YardBuilds.mark_built("radio")
	YardBuilds.mark_built("nursery")
	GameState.flags["bloom_finale_seen"] = true  # the Ark Bridge
	Homeward.state()["answered"] = true  # and the solar system
	DevHooks.args["bench-all"] = "1"  # every workbench tab
	GameState.flags["locker_built"] = true
	WalkHome._set_money(100000.0, 1000.0)
	await _wait(2.0)

	if DevHooks.get_s("walk-controller-pick", "") == "music":  # dev: these two only
		await _command()
		await _from_pause("radio", "Music", "TunesPicker")
		return
	if DevHooks.has("walk-controller-pick"):  # dev: two screens only
		await _from_pause("photo mode", "Photo mode", "PhotoMode")
		await _from_pause("ark bridge", "Ark Bridge", "ArkBridge")
		return
	await _pause_screen()
	await _map()
	await _command()
	await _juno_tabs()
	for row: Array in [["codex", "Codex", "CodexScreen"], ["keepsakes", "Keepsakes", "ExtrasPanel"], ["radio", "Music", "TunesPicker"], ["photo mode", "Photo mode", "PhotoMode"], ["garden", "Garden Mode", "GardenPlacer"], ["ark bridge", "Ark Bridge", "ArkBridge"]]:
		if row[2] == "ArkBridge" and Homeward.ends_here():  # this release ends on this planet: no bridge (LateMenu.refresh)
			print("%s note: no Ark Bridge while the game ends here" % TAG)
			continue
		await _from_pause(row[0], row[1], row[2])
	await _bench()
	await _bot_bay()
	await _locker()
	await _glim()
	await _rocket()


func _pause_screen() -> void:
	_begin("pause")
	var pm: PauseMenu = _w.get("pause_menu") as PauseMenu
	WalkOpening._release_all()
	await _press(JOY_BUTTON_START)
	await _wait(0.6)
	_check(pm.is_open, "Start does not open it")
	await _audit(pm)
	await _shot("pause")
	var st: Button = pm.get("_settings_btn") as Button
	var carried: int = WalkOpening._p.carried.size()
	await _close_with_b(func() -> bool: return pm.is_open)
	await _wait(0.4)
	_check(WalkOpening._input_on() and WalkOpening._p.carried.size() == carried, "the B that closed it was also a drop, or Lumi has no stick")
	_end()

	_begin("pause settings")
	await _press(JOY_BUTTON_START)
	await _wait(0.6)
	if await _go_to(st):
		await _press(JOY_BUTTON_A)
		await _wait(0.6)
		var sp: SettingsPanel = pm.get("_settings") as SettingsPanel
		_check(sp.is_open, "A does not open it")
		Settings.save_settings()
		var keep: String = FileAccess.get_file_as_string(Settings.SETTINGS_PATH)
		await _change_value(sp)
		await _shot("settings")
		# the full tabs ("All settings"), then every page by RB
		var more: Button = _button_with(sp, ["All settings", "More settings", "More"])
		if more and await _go_to(more):
			await _press(JOY_BUTTON_A)
			await _wait(0.4)
			_check(_focus() != null and sp.is_ancestor_of(_focus()), "focus lost after opening all settings")
		await _audit(sp)
		for k: int in 6:
			await _press(JOY_BUTTON_RIGHT_SHOULDER)
			await _wait(0.3)
			await _audit(sp, "tab %d " % k, false, sp.get("_tab") not in [3, 5])  # Controls and "Play with the mouse only" name keys on purpose
		await _close_with_b(func() -> bool: return sp.is_open)
		_check(pm.is_open and _focus() == st, "after B the focus is not back on Settings (%s)" % _fname(_focus()))
		_put_back(keep)
	else:
		_check(false, "the D-pad does not reach Settings")
	await _close_with_b(func() -> bool: return pm.is_open)
	_end()


func _map() -> void:
	_begin("map")
	var sv: Object = _so.layers.get("survey") if _so.layers else null
	JunoHub.ask("map")
	await _press(JOY_BUTTON_BACK)
	await _wait(1.2)
	_check(sv != null and bool(sv.get("is_open")), "View does not open it")
	if sv != null and bool(sv.get("is_open")):
		var y0: float = float(sv.get("_yaw"))
		await _axis(JOY_AXIS_RIGHT_X, 1.0)
		await _wait(0.6)
		await _axis(JOY_AXIS_RIGHT_X, 0.0)
		_check(absf(float(sv.get("_yaw")) - y0) > 0.2, "the right stick does not turn the globe")
		await _audit(sv as Node, "", true)
		await _shot("map")
		await _close_with_b(func() -> bool: return bool(sv.get("is_open")))
		await _wait(0.6)
		_check(WalkOpening._input_on(), "Lumi has no stick after it")
	_end()


func _command() -> void:
	_begin("command view")
	var cam: Node = WalkOpening._p.get("sphere_cam")
	JunoHub.ask("robots")
	await _press(JOY_BUTTON_BACK)
	await _wait(1.0)
	_check(str(cam.get("view")) == "command", "View does not open it")
	await _scan()
	await _shot("command")
	if str(cam.get("view")) == "command":
		await _orders()
	await _press(JOY_BUTTON_B)
	await _wait(1.0)
	_check(str(cam.get("view")) != "command" and WalkOpening._input_on(), "B does not give play back")
	_end()


## Every order of the Command view: paint, erase, how many, next job, the pin, send, a robot's own job.
func _orders() -> void:
	var cmd: SphereCommand = _w.get_node_or_null("SphereCommand") as SphereCommand
	if cmd == null or cmd.crew == null:
		_check(false, "NOT TESTED: no crew to order")
		return
	# Three cleaners to count, and a robot with another job: what a few more builds would bring.
	for k: int in 2:
		cmd.crew.spawn("scoopie", 1, cmd.crew.hub_cell)
	var multi: Dictionary = cmd.crew.spawn("multibot", 1, cmd.crew.hub_cell, -1, "", "plant")
	var at: int = _dirty_near(cmd)
	if at < 0:
		_check(false, "NOT TESTED: no block to paint in the signal")
		return
	cmd.cam.command_focus = cmd.grid.centers[at]
	await _wait(1.5)
	var n0: int = cmd.crew.zone_cells().size()
	await _press(JOY_BUTTON_A)
	var n1: int = cmd.crew.zone_cells().size()
	_check(n1 > n0, "A does not paint")
	await _press(JOY_BUTTON_X)
	_check(cmd.crew.zone_cells().size() < n1, "X does not erase")
	await _press(JOY_BUTTON_A)
	var all: Array[int] = cmd.count_now()
	await _press(JOY_BUTTON_DPAD_LEFT)
	_check(all[1] > 1 and cmd.count_now()[0] == all[1] - 1, "D-pad left does not call one robot fewer (%s of %s)" % [cmd.count_now(), all])
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check(cmd.count_now()[0] == 0, "D-pad right does not call them all again (%s)" % [cmd.count_now()])
	cmd.dispatch_hint = ""
	await _press(JOY_BUTTON_RIGHT_STICK)
	_check(cmd.dispatch_hint != "", "the right stick's click sends nobody and says nothing")
	await _press(JOY_BUTTON_DPAD_UP)
	_check(cmd.pin_cell() >= 0, "D-pad up sets no waypoint")
	await _press(JOY_BUTTON_DPAD_UP)
	_check(cmd.pin_cell() < 0, "D-pad up again does not clear the waypoint")
	var role0: String = cmd.role
	await _press(JOY_BUTTON_Y)
	_check(cmd.role != role0, "Y does not go to the next job (%s)" % [cmd.roles()])
	for k: int in cmd.roles().size():
		if cmd.role != role0:
			await _press(JOY_BUTTON_Y)
	# The robot under the reticle: it walks, so the view goes after it.
	var under: bool = false
	for k: int in 60:
		# The view leans: what the reticle is on lies a little off the point the camera follows.
		var to: Vector3 = cmd.crew.unit_dir(multi)
		var on: Vector3 = SphereCommand.pick_dir(cmd.cam.camera, cmd.cam.get_viewport().get_visible_rect().size * 0.5, cmd.surface)
		if on != Vector3.ZERO:
			cmd.cam.command_focus = (cmd.cam.command_focus + (to - on) * 0.5).normalized() if k > 0 else to
		await _wait(0.1)
		under = is_same(cmd.hover_unit, multi)
		if under:
			break
	_check(under, "NOT TESTED: the reticle never stood on the Multibot")
	if under:
		var job0: String = str(multi["role"])
		cmd.dispatch_hint = ""
		await _press(JOY_BUTTON_DPAD_DOWN)
		_check(str(multi["role"]) != job0 or cmd.dispatch_hint != "", "D-pad down does not give the robot its next job, and does not say why")


## The nearest block to Lumi that can be painted, with others like it all round (the reticle may be one off).
func _dirty_near(cmd: SphereCommand) -> int:
	var here: Vector3 = cmd.surface.up_at(WalkOpening._p.global_position)
	var best: int = -1
	var close: float = 0.0
	for c: int in cmd.grid.cell_count():
		var d: float = cmd.grid.centers[c].dot(here)
		if d <= close or not cmd.can_highlight(c):
			continue
		var round_it: bool = true
		for o: int in cmd.grid.neighbors(c):
			round_it = round_it and cmd.can_highlight(o)
		if round_it:
			best = c
			close = d
	return best


# --- Juno's tabs that start something --------------------------------------------------------------

func _juno_tabs() -> void:
	await _juno_photo()
	await _juno_garden()
	await _juno_scan()
	await _juno_lens()
	await _juno_vehicle()


## View, then one trigger until `id` is marked, then A. `trigger` pulled once is one tab.
func _juno_start(id: String, from: String, trigger: JoyAxis) -> bool:
	var hub: JunoHub = JunoHub.of(_w)
	WalkOpening._release_all()
	JunoHub.ask(from)
	await _press(JOY_BUTTON_BACK)
	await _wait(0.8)
	_check(hub != null and hub.is_open, "View does not open Juno")
	if hub == null or not hub.is_open:
		return false
	if id not in hub.pages():
		_check(false, "NOT TESTED: Juno has no '%s' tab (%s)" % [id, ", ".join(hub.pages())])
		await _press(JOY_BUTTON_BACK)
		await _wait(0.8)
		return false
	for k: int in hub.pages().size():
		if hub._pick == id:
			break
		await _axis(trigger, 0.6)  # a slow pull is still one tab
		await _axis(trigger, 1.0)
		await _axis(trigger, 0.0)
		await _wait(0.4)
	_check(hub._pick == id, "the trigger does not reach its tab (on %s)" % (hub._pick if hub._pick != "" else hub.page))
	await _scan()
	if hub._pick != id:
		await _press(JOY_BUTTON_BACK)
		await _wait(0.8)
		return false
	await _press(JOY_BUTTON_A)
	await _wait(1.0)
	_check(not hub.is_open, "A leaves Juno's tabs up")
	return true


func _back_in_play() -> void:
	await _wait(0.8)
	_check(WalkOpening._input_on() and not get_tree().paused, "Lumi has no stick after it")
	_end()


func _juno_photo() -> void:
	_begin("photo mode (Juno)")
	if await _juno_start("photo", "goals", JOY_AXIS_TRIGGER_LEFT):
		var ph: PhotoMode = _w.get("photo") as PhotoMode
		_check(ph.is_open, "A does not open it")
		if ph.is_open:
			await _scan()
			var mode0: int = int(ph.values["cam_mode"])
			await _press(JOY_BUTTON_BACK)
			_check(int(ph.values["cam_mode"]) != mode0, "View does not free the camera")
			var shut0: bool = bool((ph.get("_panel") as Node).get("collapsed"))
			await _press(JOY_BUTTON_Y)
			_check(bool((ph.get("_panel") as Node).get("collapsed")) != shut0, "Y does not fold the panel")
			await _close_with_b(func() -> bool: return ph.is_open)
	await _back_in_play()


func _juno_garden() -> void:
	_begin("garden (Juno)")
	if await _juno_start("garden", "goals", JOY_AXIS_TRIGGER_LEFT):
		var g: Node = _of_class("GardenPlacer")
		_check(g != null and bool(g.get("is_open")), "A does not open it")
		if g != null and bool(g.get("is_open")):
			await _garden(g)
			await _close_with_b(func() -> bool: return bool(g.get("is_open")))
	await _back_in_play()


func _juno_scan() -> void:
	_begin("scan (Juno)")
	var gd: GlimDirector = GlimDirector.of(_w)
	if gd != null:
		gd._cooldown = 0.0
	var n: int = int(GameState.stats.get("glim_scans", 0))
	if await _juno_start("scan", "map", JOY_AXIS_TRIGGER_RIGHT):
		_check(int(GameState.stats.get("glim_scans", 0)) > n, "A does not scan")
	await _back_in_play()


func _juno_lens() -> void:
	_begin("lens (Juno)")
	var cam: SphereCam = _so.cam
	if await _juno_start("lens", "map", JOY_AXIS_TRIGGER_RIGHT):
		_check(cam.lens_view, "A does not open it")
		await _scan()
		await _press(JOY_BUTTON_BACK)
		await _wait(0.6)
		_check(not cam.lens_view, "View does not close it")
		_check(not JunoHub.of(_w).is_open, "the View that closed it also opened Juno")
	cam.lens_view = false
	await _back_in_play()


func _juno_vehicle() -> void:
	_begin("call vehicle (Juno)")
	var sites: OrbitSites = OrbitSites.of(_w)
	var sled: HoverSled = sites.sled if sites else null
	var post: SledCall = SledCall.of(_w)
	if sled == null or post == null:
		_check(false, "NOT TESTED: no hover-sled on this planet")
		_end()
		return
	GameState.upgrades[HoverSled.UPGRADE_ID] = maxi(int(GameState.upgrades.get(HoverSled.UPGRADE_ID, 0)), 1)
	var p: Patch = WalkOpening._p
	var up: Vector3 = p.global_position.normalized()
	var side: Vector3 = up.cross(p.forward()).normalized()
	var away: Vector3 = up.rotated(side, 60.0 / p.global_position.length())
	sled.global_transform = Transform3D(SphereGrid.frame(away), _so.globe.terrain.ground(away))  # left 60 m off
	await _wait(0.5)
	if await _juno_start("vehicle", "map", JOY_AXIS_TRIGGER_RIGHT):
		await WalkOpening._wait(func() -> bool: return not post.flying, 15.0)
		var d: float = sled.global_position.distance_to(p.global_position)
		_check(d < 15.0, "the hover-sled did not come (%.0f m away)" % d)
	await _back_in_play()


## A screen whose only controller way in is its row in the pause menu.
func _from_pause(screen: String, row: String, cls: String) -> void:
	_begin(screen)
	var pm: PauseMenu = _w.get("pause_menu") as PauseMenu
	WalkOpening._release_all()
	await _press(JOY_BUTTON_START)
	await _wait(0.6)
	var b: Button = null
	for r: String in row.split("|"):
		b = b if b else _button_with(pm, [r])
	if b == null:
		await _press(JOY_BUTTON_B)
		await _wait(0.5)
		_check(false, "NOT TESTED: no '%s' row in the pause menu" % row)
		_end()
		return
	_check(await _go_to(b), "the D-pad does not reach its row")
	await _press(JOY_BUTTON_A)
	await _wait(1.5)
	var node: Node = _of_class(cls)
	var up: Callable = func() -> bool: return node != null and is_instance_valid(node) and (bool(node.get("is_open")) if "is_open" in node else (node as CanvasItem).is_visible_in_tree() if node is CanvasItem else true)
	_check(bool(up.call()), "A does not open it")
	if bool(up.call()):
		if cls == "GardenPlacer":
			await _garden(node)
		elif cls == "PhotoMode":
			await _scan()  # the stick flies the camera; its buttons have pad shortcuts
			await _audit(node, "", true)
		else:
			await _audit(node)
			if cls in ["CodexScreen", "ExtrasPanel"]:
				for k: int in 6:  # the Codex has seven tabs
					await _press(JOY_BUTTON_RIGHT_SHOULDER)
					await _wait(0.4)
					await _audit(node, "tab %d " % (k + 1), true)
		await _shot(screen.replace(" ", "_"))
		await _close_with_b(up)
		await _wait(0.8)
		if pm.is_open:  # it went back to the menu it came from: that is fine, with a focus
			_check(_focus() != null and pm.is_ancestor_of(_focus()), "back on the pause menu the focus is lost")
			await _close_with_b(func() -> bool: return pm.is_open)
		_check(WalkOpening._input_on() and not get_tree().paused, "Lumi has no stick after it")
	_end()


func _garden(g: Node) -> void:
	await _scan()
	var c0: Variant = g.get("cell")
	await _axis(JOY_AXIS_LEFT_X, 1.0)
	await _wait(0.6)
	await _axis(JOY_AXIS_LEFT_X, 0.0)
	_check(g.get("cell") != c0, "the stick does not move the placing cursor")
	var s0: int = int(g.get("sel"))
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check(int(g.get("sel")) != s0, "D-pad right does not choose another thing")


func _bench() -> void:
	_begin("workbench")
	var scr: UpgradesScreen = _w.get("upgrades") as UpgradesScreen
	await WalkOpening._open_bench()
	_check(scr.is_open, "A at the bench does not open it")
	if scr.is_open:
		var tabs: Array[String] = []
		for k: int in 6:
			var id: String = str(scr.get("_tab"))
			if id in tabs:
				break
			tabs.append(id)
			await _audit(scr, "%s tab: " % id)
			await _shot("bench_" + id)
			if k == 0:
				await _buy(scr)
			await _press(JOY_BUTTON_RIGHT_SHOULDER)
			await _wait(0.6)
			_check(_focus() != null and scr.is_ancestor_of(_focus()), "focus lost after RB from %s" % id)
		print("%s note: workbench tabs seen: %s" % [TAG, ", ".join(tabs)])
		await _close_with_b(func() -> bool: return scr.is_open)
		await _wait(0.5)
		_check(WalkOpening._input_on(), "Lumi has no stick after it")
	_end()


## A on the focused row buys; the focus stays on the screen.
func _buy(scr: Node) -> void:
	var cubes0: float = GameState.get_currency("cubes").to_float()
	for k: int in 6:
		await _press(JOY_BUTTON_A)
		await _wait(0.5)
		var f: Control = _focus()
		_check(f != null and f.is_visible_in_tree() and scr.is_ancestor_of(f), "focus lost after A (%s)" % _fname(f))
		if GameState.get_currency("cubes").to_float() < cubes0:
			return
		print("%s   . A bought nothing on %s" % [TAG, _fname(f)])
		await _press(JOY_BUTTON_DPAD_DOWN)
	_check(false, "six presses of A on rows spent nothing")


func _bot_bay() -> void:
	_begin("bot bay (robots, crew)")
	var bay: BotBay = BotBay.of(_w)
	if bay == null:
		_check(false, "NOT TESTED: no bay")
		_end()
		return
	await WalkOpening._open_bay()
	_check(bay.is_open(), "A at the Bot Bay does not open it")
	if bay.is_open():
		await _audit(bay.screen)
		await _shot("bot_bay")
		await _close_with_b(func() -> bool: return bay.is_open())
		await _wait(0.5)
		_check(WalkOpening._input_on(), "Lumi has no stick after it")
	_end()


func _locker() -> void:
	_begin("locker")
	var cl: CanvasLayer = LockerPanel.open_overlay(_w)  # (the cabinet's A prompt opens this)
	await _wait(1.0)
	await _audit(cl)
	await _shot("locker")
	await _press(JOY_BUTTON_A)
	await _wait(0.4)
	_check(_focus() != null and cl.is_ancestor_of(_focus()), "focus lost after A on a choice")
	await _close_with_b(func() -> bool: return is_instance_valid(cl) and not cl.has_meta("closing"))
	await _wait(1.0)
	_check(WalkOpening._input_on() and not get_tree().paused, "Lumi has no stick after it")
	_end()


func _glim() -> void:
	_begin("glim panel")
	JunoHub.ask("upgrades")
	await _press(JOY_BUTTON_BACK)
	await _wait(0.6)
	var panel: Node = _of_class("GlimPanel")
	if panel == null or not bool(panel.get("is_open")):
		_check(false, "View does not open it")
		_end()
		return
	await _audit(panel)
	await _shot("glim")
	await _close_with_b(func() -> bool: return bool(panel.get("is_open")))
	await _wait(0.8)
	_check(WalkOpening._input_on(), "Lumi has no stick after it")
	_end()


func _rocket() -> void:
	_begin("rocket picker")
	var sites: Object = _so.get("sites")
	var picker: RocketPicker = sites.get("picker") as RocketPicker if sites else null
	var spot: Node3D = (_so.get("rocket_spot") if "rocket_spot" in _so else sites.get("rocket_spot")) as Node3D
	if picker == null or spot == null or not spot.visible:
		_check(false, "NOT TESTED: no rocket")
		_end()
		return
	await WalkOpening._walk_to(func() -> Vector3: return spot.global_position, func() -> bool: return "Rocket" in str(_w.call("interact_prompt", WalkOpening._p)), "the rocket", 2.0)
	await _press(JOY_BUTTON_A)
	await _wait(0.8)
	_check(picker.is_open, "A at the rocket does not open it")
	if picker.is_open:
		await _audit(picker)
		await _shot("rocket")
		await _close_with_b(func() -> bool: return picker.is_open)
		await _wait(0.5)
		_check(WalkOpening._input_on(), "Lumi has no stick after it")
	_end()


# --- One screen: focus, reach, ring, names ---------------------------------------------------------

## The focus is on `root`, carries the ring, and real D-pad presses from it reach every button.
## `may_be_bare`: a screen with no buttons at all (map, photo mode) needs no focus.
func _audit(root: Node, label: String = "", may_be_bare: bool = false, scan: bool = true) -> void:
	await _wait(0.4)
	var want: Array[Control] = _controls(root)
	var mouse_only: Array[String] = []
	for c: Node in root.find_children("*", "BaseButton", true, false):
		var b: BaseButton = c as BaseButton
		if b.focus_mode != Control.FOCUS_ALL and b.is_visible_in_tree() and not b.disabled and not b.has_meta("pad_shortcut"):
			mouse_only.append(_fname(b))
	if not mouse_only.is_empty():
		print("%s note: %s %sbuttons the D-pad cannot stand on: %s" % [TAG, _screen, label, ", ".join(mouse_only.slice(0, 12))])
	var start: Control = _focus()
	if want.is_empty() and may_be_bare:
		await _scan(label)
		return
	if start == null or not start.is_visible_in_tree() or not (start == root or root.is_ancestor_of(start)):
		_check(false, "%sno focus on it when it opens (%s)" % [label, _fname(start)])
		if want.is_empty():
			return
		start = want[0]
		start.grab_focus()
		await _frames(3)
	await _wait(0.3)
	var ring: Node = get_tree().root.find_children("*", "FocusRing", true, false).pop_front()
	var ringed: bool = start.has_meta("own_focus") or start.has_meta("no_focus_ring") or (ring != null and ring.call("target") == _focus())
	if not ringed:
		await _wait(2.0)
		var up: Node = start.get_parent()
		while up is Control:
			if (up as Control).clip_contents:
				print("%s   . clip %s %s (the control %s)" % [TAG, up.get_class(), (up as Control).get_global_rect(), start.get_global_rect()])
			up = up.get_parent()
		print("%s   . 2 s later: ring on it %s, rect %s" % [TAG, ring.call("target") == _focus(), UIFeel.screen_rect(start)])
	_check(ringed, "%sthe focused %s has no focus ring (visible focus %s, shown %s, rect %s, pointer %s)" % [label, _fname(start), start.has_focus(true), start.is_visible_in_tree(), UIFeel.screen_rect(start), UIFeel.pointer_mode()])
	if scan:
		await _scan(label)
	# Walk the D-pad from every control reached, as far as it leads.
	var seen: Dictionary = {start.get_instance_id(): true}
	var queue: Array = [start]  # untyped: a rebuilt page frees its old controls
	while not queue.is_empty() and seen.size() < 140:
		var next: Variant = queue.pop_front()
		if not is_instance_valid(next):
			continue
		var c: Control = next
		for i: int in 4:
			if not is_instance_valid(c) or not c.is_visible_in_tree():
				break
			if (c is Range or c is LineEdit) and i % 2 == 1:  # left / right change a value or move the caret
				continue
			c.grab_focus()
			await get_tree().process_frame
			if not is_instance_valid(c):
				break
			var from: String = _fname(c)
			await _press(DPAD[i], 1)
			var g: Control = _focus()
			if g == null or not g.is_visible_in_tree():
				_check(false, "%sfocus lost on D-pad from %s" % [label, from])
				return
			if not (g == root or root.is_ancestor_of(g)):
				_check(false, "%sthe D-pad walks off it, to %s" % [label, _fname(g)])
				g.release_focus()
				continue
			if not seen.has(g.get_instance_id()):
				seen[g.get_instance_id()] = true
				queue.append(g)
	# What a button leads to can depend on where the player comes from: the radio's Play is dead while
	# a CD that can't be played is picked. For one still missing, go straight on from every control.
	var lost := func() -> bool: return want.any(func(w: Variant) -> bool:
		return is_instance_valid(w) and (w as Control).is_visible_in_tree() and not seen.has((w as Control).get_instance_id()))
	for w: Variant in want:
		for dir: JoyButton in DPAD:
			if not lost.call() or not is_instance_valid(w) or not (w as Control).is_visible_in_tree() or not seen.has((w as Control).get_instance_id()):
				break
			(w as Control).grab_focus()
			await get_tree().process_frame
			for step: int in 4:
				var at: Control = _focus()
				if at == null or at is LineEdit or (at is Range and dir in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]):
					break
				await _press(dir, 1)
				var to: Control = _focus()
				if to == null or to == at or not (to == root or root.is_ancestor_of(to)):
					break
				seen[to.get_instance_id()] = true
	var missed: Array[String] = []
	for w: Variant in want:
		if is_instance_valid(w) and (w as Control).is_visible_in_tree() and not seen.has((w as Control).get_instance_id()):
			# Standing on another item can switch it off (Play, for a CD that cannot play here): from the
			# item the page opened with, straight to it.
			if is_instance_valid(start) and start.is_visible_in_tree():
				start.grab_focus()
				await _wait(0.3)
			if MenuNav._dead(w) or not await _go_to(w):
				missed.append(_fname(w))
	_check(missed.is_empty(), "%sthe D-pad cannot reach %d of %d: %s" % [label, missed.size(), want.size(), ", ".join(missed.slice(0, 8))])
	if is_instance_valid(start) and start.is_visible_in_tree():
		start.grab_focus()
		await get_tree().process_frame


func _controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	for n: Node in root.find_children("*", "Control", true, false):
		var c: Control = n as Control
		if not (c is BaseButton or c is Range) or c is ScrollBar or c is ProgressBar:
			continue
		if c.focus_mode != Control.FOCUS_ALL or not c.is_visible_in_tree() or c.is_queued_for_deletion():
			continue
		if c is BaseButton and MenuNav._dead(c):
			continue
		if c is CloseButton:
			continue  # "Close" with B drawn in it: the pad button it names does it
		if c is Button and (c as Button).text.ends_with("[%s]" % Settings.glyph("open_globe")):
			continue
		out.append(c)
	return out


func _scan(label: String = "") -> void:
	await _frames(3)
	var found: Array[String] = []
	WalkPad._scan_node(get_tree().root, found)
	# Place and item names that happen to hold a key's word.
	found = found.filter(func(s: String) -> bool: return not ("Fold Space" in s or "Fallen Wheel" in s or "Rusted Wheel Rim" in s))
	_check(found.is_empty(), "%sa key or the mouse is named: %s" % [label, "; ".join(found.slice(0, 4))])


func _close_with_b(open: Callable) -> void:
	await _press(JOY_BUTTON_B)
	await _wait(0.8)
	if bool(open.call()):
		_check(false, "one press of B does not close it")
		for k: int in 3:
			await _press(JOY_BUTTON_B)
			await _wait(0.8)


# --- Small helpers ---------------------------------------------------------------------------------

func _of_class(cls: String) -> Node:
	var found: Array[Node] = get_tree().root.find_children("*", cls, true, false)
	return found[0] if not found.is_empty() else null


func _button_named(root: Node, english: String) -> Button:
	for b: Node in root.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text.to_lower() == tr(english).to_lower():
			return b
	return null


func _button_with(root: Node, english: Array) -> Button:
	for b: Node in root.find_children("*", "Button", true, false):
		for e: String in english:
			if (b as Button).is_visible_in_tree() and (b as Button).text.to_lower().begins_with(tr(e).to_lower()):
				return b
	return null


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _fname(c: Control) -> String:
	if c == null:
		return "nothing"
	var t: String = str(c.get("text")) if "text" in c else ""
	return "'%s'" % t.left(24).replace("\n", " ") if t != "" else "%s %s" % [c.get_class(), c.name]


## D-pad presses towards `target`, as a player's eye leads the thumb. True when it has the focus.
func _go_to(target: Control) -> bool:
	if target == null or not target.is_visible_in_tree():
		return false
	var stuck: int = 0
	for k: int in 60:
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


func _press(b: JoyButton, frames: int = 3) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = b
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(frames)


func _axis(axis: JoyAxis, value: float) -> void:
	var m := InputEventJoypadMotion.new()
	m.device = 0
	m.axis = axis
	m.axis_value = value
	Input.parse_input_event(m)
	Input.flush_buffered_events()
	await _frames(2)


## A push of the stick and let go.
func _stick(axis: JoyAxis, value: float) -> void:
	await _axis(axis, value)
	await _axis(axis, 0.0)


func _frames(n: int) -> void:
	for k: int in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(shot: String) -> void:
	if not DevHooks.has("walk-controller-shots") or DisplayServer.get_name() == "headless":
		return
	await _wait(0.5)
	var dir: String = DevHooks.get_s("walk-controller-shots", "")
	DevHooks.save_viewport("%s/%02d_%s.png" % [dir, _shot_n, shot])
	_shot_n += 1
	await _frames(2)
