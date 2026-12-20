extends Node
## [C301-C305] Claude 2 controller-only harness on the real game (loaded by tools/claude2/c301/run.gd).
## Plays with joypad events only (Input.parse_input_event, device 0): a spy on the window's input
## counts every event and fails the case on any key, mouse button or mouse motion. Reuses the
## production walk helpers (tools/walk_opening.gd in its pad mode) for walking and scooping, and
## never calls a UI method to move focus, select a row or buy: only observes.
##
## Every pad event writes one trace line: frame, event, focus owner, open screens, selected row,
## wallet and the level of the traced upgrade. Lines start with "[c2pad]"; "[c2pad] RESULT pass|fail".
## --c2-case=c301|c302|c303|c304|c305 picks the case.

const TAG := "[c2pad]"
var _fails: Array[String] = []
var _bad: Array[String] = []
var _pad_events: int = 0
var _so: SliceOrbit
var _w: Node
var _trace_on: bool = true
var _frame0: int = 0
var case_id: String = ""
## Cases that switch device on purpose (C302) set this: key / mouse events are then counted, not failed.
var allow_kbm: bool = false
var _kbm_events: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	case_id = DevHooks.get_s("c2-case", "c301")
	get_tree().root.window_input.connect(_spy)
	# Own watchdog (the outer `timeout` also counts the wait for a Godot slot): fail, never hang.
	var limit: float = float(DevHooks.get_s("c2-watchdog", "1200"))
	get_tree().create_timer(limit, true, false, true).timeout.connect(func() -> void:
		_check(false, "watchdog: the case did not finish in %d s" % int(limit))
		print("%s RESULT fail: watchdog" % TAG)
		get_tree().quit(2))
	_run.call_deferred()


func _spy(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		_pad_events += 1
	elif ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventMouseMotion:
		_kbm_events += 1
		if allow_kbm:
			return
		if _bad.size() < 12:
			_bad.append(ev.as_text())


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while _so == null:
		await get_tree().create_timer(0.5, true, false, true).timeout
		var cs: Node = get_tree().current_scene
		if cs != null and cs.get("orbit") is SliceOrbit:
			_so = cs.get("orbit") as SliceOrbit
		if Time.get_ticks_msec() - t0 > 600000:
			_check(false, "the world never came up")
			_finish()
			return
	_w = _so.w
	# The production walk helpers, in pad mode (as tools/walk_pad.gd sets them up).
	WalkOpening._active = true
	WalkOpening._pad = true
	WalkOpening._reloads = false
	WalkOpening._full = false
	WalkOpening._ts = maxf(Engine.time_scale, 1.0)
	WalkOpening._tree = get_tree()
	if not await WalkOpening._bind(_so):
		_check(false, "no Lumi / objectives")
		_finish()
		return
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on(), 120.0)
	print("%s world up after %.1f s, case %s" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0, case_id])
	_frame0 = Engine.get_process_frames()
	await button(JOY_BUTTON_LEFT_SHOULDER, "any button: the game learns a pad is in use")
	_check(Settings.last_input_pad, "the game knows a controller is in use")
	var script: GDScript = load("res://tools/claude2/c301/case_%s.gd" % case_id) as GDScript
	if script == null or not script.can_instantiate():
		_check(false, "no case script for %s (missing or parse error)" % case_id)
	else:
		await script.call("run", self)
	_finish()


func _finish() -> void:
	WalkOpening._release_all()
	await frames(4)
	_check(_bad.is_empty(), "no key, mouse button or mouse motion reached the window (%s)" % (", ".join(_bad) if not _bad.is_empty() else "none"))
	_fails.append_array(WalkOpening._fails)
	print("%s pad events seen by the window: %d; key/mouse events: %d (allowed: %s)" % [TAG, _pad_events, _kbm_events, str(allow_kbm)])
	print("%s RESULT %s" % [TAG, "pass" if _fails.is_empty() else "fail: " + "; ".join(_fails)])
	get_tree().quit(0 if _fails.is_empty() else 1)


# --- checks and trace ---------------------------------------------------------------------------

func check(ok: bool, what: String) -> void:
	_check(ok, what)


func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


func note(s: String) -> void:
	print("%s note: %s" % [TAG, s])


## Upgrade id whose level the trace shows.
var trace_upgrade: String = "compartment_size"


func bench() -> UpgradesScreen:
	return _w.get("upgrades") as UpgradesScreen


func ld() -> ListDetail:
	var scr := bench()
	var bay: BotBay = BotBay.of(_w)
	if bay and bay.is_open():
		scr = bay.screen
	return scr.get("_panel") as ListDetail if scr and scr.get("_panel") is ListDetail else null


func focus() -> Control:
	return get_viewport().gui_get_focus_owner()


## The row id the focus is on ("" when the focus is not a ListDetail row).
func focus_row() -> String:
	var l := ld()
	var f := focus()
	if l == null or f == null:
		return ""
	var rows: Dictionary = l.get("_rows")
	for id: String in rows:
		if rows[id] == f:
			return id
	return ""


func fname(c: Control) -> String:
	if c == null:
		return "<none>"
	var s := "%s:%s" % [c.get_class(), c.name]
	if c is Button and (c as Button).text != "":
		s += "'%s'" % (c as Button).text.left(18)
	return s


func screens() -> String:
	var out: Array[String] = []
	for k: String in ["pause_menu", "upgrades", "codex", "doc_view"]:
		var m: Node = _w.get(k)
		if m != null and bool(m.get("is_open")):
			out.append(k)
	for b: Node in get_tree().get_nodes_in_group("bot_bay"):
		if b is BotBay and (b as BotBay).is_open():
			out.append("bay")
	if bool(_so.call("any_screen_open")) and out.is_empty():
		out.append("other-screen")
	if get_tree().paused:
		out.append("PAUSED")
	return ",".join(out) if not out.is_empty() else "play"


func cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func state_line() -> String:
	var l := ld()
	return "focus=%s row=%s sel=%s screens=%s input=%s pad=%s cubes=%.1f %s=%d" % [
		fname(focus()), focus_row(), str(l.get("_sel")) if l and l.is_visible_in_tree() else "-",
		screens(), str(WalkOpening._input_on()), str(Settings.last_input_pad), cubes(), trace_upgrade, GameState.level_of(trace_upgrade)]


func trace(label: String) -> void:
	if _trace_on:
		print("%s trace f=%d %s | %s" % [TAG, Engine.get_process_frames() - _frame0, label, state_line()])


# --- pad events ---------------------------------------------------------------------------------

func frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func raw_button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = down
	e.pressure = 1.0 if down else 0.0
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Press and release `b` (held `hold` frames), then trace.
func button(b: JoyButton, label: String = "", hold: int = 4, after: int = 4) -> void:
	raw_button(b, true)
	await frames(hold)
	raw_button(b, false)
	await frames(after)
	trace("%s %s" % [bname(b), label])


func axis(a: JoyAxis, v: float) -> void:
	var m := InputEventJoypadMotion.new()
	m.device = 0
	m.axis = a
	m.axis_value = v
	Input.parse_input_event(m)
	Input.flush_buffered_events()


## The first pad button bound to `action` in the live InputMap (follows remaps).
func pad_button_of(action: String) -> int:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			return (ev as InputEventJoypadButton).button_index
	return -1


func action_button(action: String, label: String = "") -> void:
	var b := pad_button_of(action)
	if b < 0:
		_check(false, "no pad button bound to %s" % action)
		return
	await button(b as JoyButton, "(%s) %s" % [action, label])


static func bname(b: int) -> String:
	return {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_SHOULDER: "LB",
		JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "Up", JOY_BUTTON_DPAD_DOWN: "Down",
		JOY_BUTTON_DPAD_LEFT: "Left", JOY_BUTTON_DPAD_RIGHT: "Right", JOY_BUTTON_LEFT_STICK: "LS",
		JOY_BUTTON_RIGHT_STICK: "RS"}.get(b, "btn%d" % b)


## Lumi moves under the left stick (forward for `s` seconds): the world has the input back.
func lumi_moves(s: float = 0.5) -> bool:
	var p: Node3D = _w.get("patch") as Node3D
	var a := p.global_position
	axis(JOY_AXIS_LEFT_Y, -1.0)
	await secs(s)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	await frames(4)
	return p.global_position.distance_to(a) > 0.3


# --- other devices and the window (C302) -----------------------------------------------------

func raw_key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func key(k: Key, label: String = "", hold: int = 4, after: int = 4) -> void:
	raw_key(k, true)
	await frames(hold)
	raw_key(k, false)
	await frames(after)
	trace("key %s %s" % [OS.get_keycode_string(k), label])


## A real mouse sweep: `steps` moves of `step_px` (the device switch needs 48 px within 0.25 s).
func mouse_sweep(from: Vector2, step_px: Vector2, steps: int = 6, label: String = "") -> Vector2:
	var p := from
	for i: int in steps:
		var m := InputEventMouseMotion.new()
		p += step_px
		m.position = p
		m.global_position = p
		m.relative = step_px
		m.screen_relative = step_px
		Input.parse_input_event(m)
		Input.flush_buffered_events()
		await frames(1)
	await frames(2)
	trace("mouse sweep to %s %s" % [str(p), label])
	return p


## What the OS window sends when another window takes the focus: the Window propagates
## NOTIFICATION_WM_WINDOW_FOCUS_OUT to its tree (Window._propagate_window_notification) and the
## main loop sends NOTIFICATION_APPLICATION_FOCUS_OUT; then the same IN pair after `away_s`.
func focus_out_in(away_s: float, label: String = "") -> void:
	get_tree().root.propagate_notification(Window.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(1)
	trace("window focus out %s" % label)
	await secs(away_s)
	get_tree().root.propagate_notification(Window.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await frames(2)
	trace("window focus in after %.1f s" % away_s)
