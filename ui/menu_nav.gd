class_name MenuNav
extends Node
## [focus] Menu input feel for keys and pads (a child of UIFeel, on the root):
##   - a held stick or d-pad repeats: Godot steps once per push (ui_up.. hold the d-pad and the
##     left stick), then the next step comes after FIRST_REPEAT s and one every REPEAT s after
##     that (joypad buttons send no echo, and the stick sends no step while held); a held step
##     stops at the end of a list, a fresh press wraps round; a stick still pushed from walking
##     when a screen opens does nothing there until it is let go or pushed another way;
##   - a focused slider steps by about a twentieth of its range (never less than its own step),
##     by arrows, d-pad or stick, held or tapped;
##   - a d-pad / arrow / Tab step that lands on a disabled button goes on past it (or stays),
##     unless the button says why it is disabled (a tooltip): then it is a stop with its reason;
##   - when the focused control goes away (a sub-panel closes) and nothing takes the focus, it
##     goes back to the last control that still shows on a menu screen.
## Only while the focus is on a menu screen (UIFeel.in_menu), never in play: the stick walks Lumi.

const FIRST_REPEAT: float = 0.35
const REPEAT: float = 0.09
const PLAY_MS: int = 200  # no menu had the focus for this long: a stick pushed now walks Lumi
const STICK_ON: float = 0.5
const STICK_OFF: float = 0.3
const SLIDER_STEPS: float = 20.0
## Screens that use the left stick themselves (map spin, photo camera, garden cursor, telescope):
## no stick navigation while the focus is inside one.
const STICK_SCREENS: Array[String] = ["GlobeView", "PhotoMode", "GardenPlacer", "TelescopeView"]
const DIRS: Array[String] = ["ui_left", "ui_right", "ui_up", "ui_down"]
const HISTORY: int = 12

var _stick: Dictionary = {}  # device -> Vector2 (the walking stick)
var _stick_dev: int = -1  # the controller whose stick pushed last
var _stick_dir: String = ""
var _pad_dir: String = ""  # held d-pad direction
var _next_ms: int = 0
var _menu_ms: int = -PLAY_MS  # when a menu last had the focus while a direction was held
var _from_play: bool = false  # the held direction was already pushed before the menu came up
var _last_nav: String = ""
var _last_nav_frame: int = -100
var _focus: Control = null
var _history: Array[WeakRef] = []
var _restore_frame: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection)


## A controller lost (its cable, its battery) with the stick or the d-pad held: nobody lets go of it
## any more, and the focus would run on by itself.
func _on_joy_connection(device: int, connected: bool) -> void:
	if connected:
		return
	_stick.erase(device)
	if device == _stick_dev:
		_stick_dev = -1
		_stick_dir = ""
	_pad_dir = ""


func _focus_owner() -> Control:
	var vp: Viewport = get_viewport()
	return vp.gui_get_focus_owner() if vp else null


## The focus is on a shown control of a menu screen.
func menu_focus() -> Control:
	var f: Control = _focus_owner()
	if f == null or not f.is_visible_in_tree() or not UIFeel.in_menu(f):
		return null
	return f


static func _in_stick_screen(c: Control) -> bool:
	var n: Node = c
	while n != null:
		var s: Script = n.get_script() as Script
		if s != null and s.get_global_name() in STICK_SCREENS:
			return true
		if n.has_meta("stick_nav_off"):
			return true
		n = n.get_parent()
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		return
	# Remember which way the last menu step went (for the disabled-button skip).
	for a: String in DIRS + ["ui_focus_next", "ui_focus_prev"]:
		if event.is_action_pressed(a, true, true):
			_last_nav = a
			_last_nav_frame = Engine.get_process_frames()
			break
	if event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
		# The stick that walks Lumi walks the menus (Settings > Swap sticks).
		var stick_x: JoyAxis = JOY_AXIS_RIGHT_X if Settings.swap_sticks else JOY_AXIS_LEFT_X
		var stick_y: JoyAxis = JOY_AXIS_RIGHT_Y if Settings.swap_sticks else JOY_AXIS_LEFT_Y
		if jm.axis == stick_x or jm.axis == stick_y:
			var v: Vector2 = _stick.get(jm.device, Vector2.ZERO)
			if jm.axis == stick_x:
				v.x = jm.axis_value
			else:
				v.y = jm.axis_value
			_stick[jm.device] = v
			# A second controller lying on the table sends small movements too: they end no push of this one.
			if jm.device == _stick_dev or v.length() >= STICK_ON:
				_stick_dev = jm.device
				_stick_changed(v)
		return
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		var d: String = _dpad_action(jb.button_index)
		if d != "":
			if jb.pressed:
				_pad_dir = d
				if _stick_dir == "":  # a stick still pushed from walking goes on being left out
					_from_play = false
				_next_ms = Time.get_ticks_msec() + int(FIRST_REPEAT * 1000.0)
			elif d == _pad_dir:
				_pad_dir = ""
	# Sliders: a sensible step for arrows, d-pad and stick (the default step is often 1/100).
	var f: Control = menu_focus()
	if f is Slider and (f as Slider).editable:
		var s: Slider = f as Slider
		var dec: String = "ui_left" if s is HSlider else "ui_down"
		var inc: String = "ui_right" if s is HSlider else "ui_up"
		var dirv: int = 0
		if event.is_action_pressed(dec, true, true):
			dirv = -1
		elif event.is_action_pressed(inc, true, true):
			dirv = 1
		if dirv != 0:
			s.value = s.value + dirv * slider_step(s)
			get_viewport().set_input_as_handled()


## `event` starts a press of `action`. A stick sends a stream of values for one push, and its events'
## own is_action_pressed() says yes to each of them: a picker ran on several values, the workbench
## list through several categories. Only the event that crosses the dead zone counts here.
static func pressed(event: InputEvent, action: StringName) -> bool:
	return event.is_action_pressed(action) and (not event is InputEventJoypadMotion or Input.is_action_just_pressed_by_event(action, event))


## What a button does inside a menu, whatever else the player put on it.
const WALKS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept",
	&"ui_tab_next", &"ui_tab_prev", &"juno_tab_next", &"juno_tab_prev"]


## `event` presses a key that opens a page (the map, Juno, the goals) while a screen is up: it shuts
## or swaps that screen. Not from a button that also walks the menus: with Goals on the D-pad, every
## step up in the Codex went to the goals.
static func opener(event: InputEvent, action: StringName) -> bool:
	return Settings.just_pressed(event, action) and not walks(event)


static func walks(event: InputEvent) -> bool:
	return WALKS.any(func(a: StringName) -> bool: return InputMap.has_action(a) and event.is_action(a))


## The action a hint names for closing: `action`, or Back when its button walks the menus.
static func close_key(action: String) -> String:
	var ev := Settings.prompt_binding(action, Settings.last_input_pad)
	return "ui_cancel" if ev != null and walks(ev) else action


static func _dpad_action(b: JoyButton) -> String:
	match b:
		JOY_BUTTON_DPAD_LEFT: return "ui_left"
		JOY_BUTTON_DPAD_RIGHT: return "ui_right"
		JOY_BUTTON_DPAD_UP: return "ui_up"
		JOY_BUTTON_DPAD_DOWN: return "ui_down"
	return ""


## The step a key / pad press moves a slider: its own step when it has about SLIDER_STEPS stops or
## fewer, else a whole number of its steps near a twentieth of the range.
static func slider_step(s: Range) -> float:
	var span: float = absf(s.max_value - s.min_value)
	if span <= 0.0:
		return 0.0
	var st: float = s.step if s.step > 0.0 else span / 100.0
	var stops: float = span / st
	if stops <= SLIDER_STEPS * 1.25:
		return st
	return st * roundf(stops / SLIDER_STEPS)


## The stick's direction as a ui action ("" in the middle), with a little stickiness.
func _stick_changed(v: Vector2) -> void:
	var d: String = ""
	var keep: bool = _stick_dir != "" and _axis_of(_stick_dir, v) >= STICK_OFF
	if keep:
		d = _stick_dir
	elif v.length() >= STICK_ON:
		if absf(v.x) > absf(v.y):
			d = "ui_right" if v.x > 0.0 else "ui_left"
		else:
			d = "ui_down" if v.y > 0.0 else "ui_up"
	if d == _stick_dir:
		return
	_stick_dir = d
	if d == "":
		return
	_from_play = false
	# Godot's ui_up.. take the stick's first push themselves (one step per push): this only repeats.
	_next_ms = Time.get_ticks_msec() + int(FIRST_REPEAT * 1000.0)


static func _axis_of(action: String, v: Vector2) -> float:
	match action:
		"ui_left": return -v.x
		"ui_right": return v.x
		"ui_up": return -v.y
		"ui_down": return v.y
	return 0.0


## A held step stops at the end of a list instead of wrapping round (a fresh press still wraps).
## Sliders and controls that take the arrows themselves are never stopped.
static func _wraps(f: Control, action: String) -> bool:
	if f is Range:
		return false
	var side: Side = SIDE_BOTTOM
	match action:
		"ui_left": side = SIDE_LEFT
		"ui_right": side = SIDE_RIGHT
		"ui_up": side = SIDE_TOP
	var n: Control = f.find_valid_focus_neighbor(side)
	if n == null:
		return false
	var a: Vector2 = f.get_global_rect().get_center()
	var b: Vector2 = n.get_global_rect().get_center()
	match side:
		SIDE_LEFT: return b.x > a.x + 1.0
		SIDE_RIGHT: return b.x < a.x - 1.0
		SIDE_TOP: return b.y > a.y + 1.0
	return b.y < a.y - 1.0


## One menu step, as the player's own press and release would be.
func _send(action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		e.strength = 1.0 if down else 0.0
		Input.parse_input_event(e)


func _process(_delta: float) -> void:
	# Held stick / d-pad: repeat.
	var held: String = _stick_dir if _stick_dir != "" else _pad_dir
	if held != "":
		var now: int = Time.get_ticks_msec()
		var f: Control = menu_focus()
		if f != null:
			_menu_ms = now
		elif now - _menu_ms > PLAY_MS:
			_from_play = true
		if now >= _next_ms:
			if f != null and not _from_play and not (_stick_dir != "" and _in_stick_screen(f)) and not _wraps(f, held):
				_send(held)
			_next_ms = now + int(REPEAT * 1000.0)
	_watch_focus()


func _watch_focus() -> void:
	var f: Control = _focus_owner()
	if f == _focus:
		if f == null and _restore_frame >= 0 and Engine.get_process_frames() >= _restore_frame:
			_restore_frame = -1
			_restore()
		return
	var prev: Control = _focus if is_instance_valid(_focus) else null
	_focus = f
	if f == null:
		# The focused control went away (hidden or freed) or the focus was let go. A closing
		# sub-panel usually hands the focus back itself: give it two frames first.
		if prev == null or not prev.is_visible_in_tree():
			_restore_frame = Engine.get_process_frames() + 2
		return
	_restore_frame = -1
	if _dead(f) and Engine.get_process_frames() - _last_nav_frame <= 2 and UIFeel.in_menu(f):
		_skip_disabled.call_deferred(f, prev, _last_nav)
		return
	_remember(f)


func _remember(c: Control) -> void:
	for i: int in range(_history.size() - 1, -1, -1):
		if _history[i].get_ref() == c or _history[i].get_ref() == null:
			_history.remove_at(i)
	_history.append(weakref(c))
	while _history.size() > HISTORY:
		_history.remove_at(0)


## A disabled button with nothing to say. One with a tooltip (why it is locked, what unlocks it)
## stays a stop, so a pad player can read the reason, as the mouse can by pointing at it.
static func _dead(c: Control) -> bool:
	return c is BaseButton and (c as BaseButton).disabled and c.tooltip_text.strip_edges() == ""


## A step landed on a disabled button: go on the same way to the next enabled one, else back.
func _skip_disabled(at: Control, prev: Control, how: String) -> void:
	if not is_instance_valid(at) or _focus_owner() != at:
		return
	_last_nav_frame = -100  # the moves below are not the player's steps (no skip from them again)
	var c: Control = at
	for i: int in 12:
		match how:
			"ui_left": c = c.find_valid_focus_neighbor(SIDE_LEFT)
			"ui_right": c = c.find_valid_focus_neighbor(SIDE_RIGHT)
			"ui_up": c = c.find_valid_focus_neighbor(SIDE_TOP)
			"ui_down": c = c.find_valid_focus_neighbor(SIDE_BOTTOM)
			"ui_focus_next": c = c.find_next_valid_focus()
			"ui_focus_prev": c = c.find_prev_valid_focus()
			_: c = null
		if c == null or c == at:
			break
		if not _dead(c):
			c.grab_focus()
			return
	if is_instance_valid(prev) and prev.is_visible_in_tree() and prev.focus_mode != Control.FOCUS_NONE:
		prev.grab_focus()


## Focus back on the newest remembered control that still shows on a menu screen.
func _restore() -> void:
	if _focus_owner() != null:
		return
	for i: int in range(_history.size() - 1, -1, -1):
		var c: Control = _history[i].get_ref() as Control
		if c == null or c.is_queued_for_deletion() or not c.is_visible_in_tree():
			continue
		if c.focus_mode == Control.FOCUS_NONE or (c is BaseButton and (c as BaseButton).disabled):
			continue
		if not UIFeel.in_menu(c):
			continue
		c.grab_focus(UIFeel.pointer_mode())
		return
