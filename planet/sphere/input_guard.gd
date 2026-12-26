class_name InputGuard
extends Node
## [input] The window and the mouse, for play. One per game, under the root (SphereInput installs
## it). Leaving the window releases every action: the key-up of a key held while the player
## switched away goes to the other window, and the key stayed down here (Lumi walking on by
## himself). Inputs drop what they hold in memory then too (focus_epoch). After the window gets
## focus back, and whenever the mouse is captured, mouse moves are dropped for settle_s
## (data/patch.json "input"): the cursor's jump back to the window's middle read as one big look
## and swung the camera. The click that brings the window back is not a scoop: SphereInput ignores it
## as a tap (click_back) and scoops only once it is held.

## Bumped on every focus loss; SphereInput compares it to drop latched presses.
static var focus_epoch: int = 0
## The window is in the background. A controller still reaches the game there, so Lumi's input
## reads nothing until the window is back (SphereInput.keys_withheld). The message that it is back can
## get lost, so the screens go by behind() instead: _input here keeps the controller's presses from them
## then, and what asks Input itself for a stick or a held button looks at it too.
static var away: bool = false
## What front() can answer.
enum Front { UNKNOWN, YES, NO }
## Tests: stands in for front() (a Callable that returns a Front).
static var front_fn: Callable = Callable()
## The last mouse press brought the window back to the front. SphereInput clears it once the button
## is up again.
static var click_back: bool = false
static var _inst: InputGuard

## Tests and tools/input_probe.gd: a headless run never captures the mouse.
var captured_override: bool = false
## Mouse moves dropped while settling (for the probe).
var dropped: int = 0
## Inputs whose _sync() runs every frame, also while the tree is paused (here, not in a static
## var: freed with the tree, nothing left over at exit).
var _watched: Array[WeakRef] = []
var _settle_until_ms: int = 0
var _back_ms: int = -100000  # when the window came back
var _settle_frames: int = 0
var _last_mode: int = -1


## Adds the guard under the root once (deferred: SphereInput is made while the tree builds).
static func install() -> void:
	if is_instance_valid(_inst):
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	_inst = InputGuard.new()
	_inst.name = "InputGuard"
	tree.root.add_child.call_deferred(_inst)


static func instance() -> InputGuard:
	return _inst if is_instance_valid(_inst) else null


## `o._sync()` every frame from now on (while `o` lives).
static func watch(o: Object) -> void:
	if is_instance_valid(_inst):
		_inst._watched.append(weakref(o))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	away = false
	_last_mode = Input.mouse_mode


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		away = true
		focus_lost()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		if away:
			_back_ms = Time.get_ticks_msec()
		away = false
		settle()


## Every action let go, every latched press forgotten, the next mouse moves dropped.
func focus_lost() -> void:
	release_all()
	focus_epoch += 1
	settle()


## Drops mouse moves for the next settle_s (and at least the next two frames).
func settle() -> void:
	_settle_until_ms = Time.get_ticks_msec() + roundi(InputFeel.num("settle_s") * 1000.0)
	_settle_frames = 2


func settling() -> bool:
	return _settle_frames > 0 or Time.get_ticks_msec() < _settle_until_ms


## Takes the mouse for the game: at the end of a load, or when a screen closes. Behind another window it
## only asks (the pointer is hidden over the game, not held) and gets it once the window is in front:
## Windows would pull the pointer out of the program the player is using and lock it into the game's
## window. A screen that opens meanwhile shows the pointer, and that takes the request back.
static func capture() -> void:
	Input.mouse_mode = mode_for(DisplayServer.get_name() == "headless" or DisplayServer.window_is_focused())


## A box or screen that remembered the mouse when it opened gives it back as it was.
static func give_back(was: Input.MouseMode) -> void:
	if was == Input.MOUSE_MODE_CAPTURED:
		capture()
	else:
		Input.mouse_mode = was


static func mode_for(in_front: bool) -> Input.MouseMode:
	return Input.MOUSE_MODE_CAPTURED if in_front else Input.MOUSE_MODE_HIDDEN


func _captured() -> bool:
	return captured_override or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _check_mode() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		capture()  # asked for behind another window
	var m: int = Input.mouse_mode
	if m != _last_mode:
		if m == Input.MOUSE_MODE_CAPTURED:
			settle()
		_last_mode = m


func _input(event: InputEvent) -> void:
	_check_mode()
	if event is InputEventMouseButton and event.is_pressed():
		# The window's own message comes just before the click on most systems, after it on some.
		click_back = away or Time.get_ticks_msec() - _back_ms < roundi(InputFeel.num("focus_click_s") * 1000.0)
	if away and (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		away = false  # only the front window gets these: the message that it came back was lost
	if away and pad_press(event):
		match _front_now():
			Front.NO:
				get_viewport().set_input_as_handled()  # no screen and nothing in the world gets it
				return
			Front.YES:
				away = false  # the message was lost: a player with only a controller has no key to press
	if event is InputEventMouseMotion and _captured() and settling():
		dropped += 1
		get_viewport().set_input_as_handled()


## Is the game's window the front one? Only a Windows or a macOS window is believed. Anywhere else
## (Linux, a handheld or a TV in its game mode, a run without a window) the answer is UNKNOWN, and no
## press is kept from the game: better one too many than a menu nobody can reach. The Windows game on a
## Steam Deck calls itself Windows; the two variables come from Steam there.
static func front(server: String = DisplayServer.get_name(), focused: bool = DisplayServer.window_is_focused(),
		handheld: bool = OS.get_environment("SteamDeck") == "1" or OS.get_environment("SteamOS") == "1") -> Front:
	if handheld or not server in ["Windows", "macOS"]:
		return Front.UNKNOWN
	return Front.YES if focused else Front.NO


static func _front_now() -> int:
	return front() if front_fn.is_null() else int(front_fn.call())


## Another window is in front, and that is sure.
static func behind() -> bool:
	return away and _front_now() == Front.NO


## A controller's press: a button that goes down, a stick or trigger off its rest. Letting go is none
## and always goes through, or what was held before the window went away would stay held.
static func pad_press(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) >= Settings.STICK_DEADZONE
	return event is InputEventJoypadButton and event.is_pressed()


func _process(_delta: float) -> void:
	_check_mode()
	# The last node under the root gets _input first. A world or a menu loaded later comes after it.
	if get_index() < get_parent().get_child_count() - 1:
		get_parent().move_child(self, -1)
	if _settle_frames > 0:
		_settle_frames -= 1
	for i: int in range(_watched.size() - 1, -1, -1):
		var o: Object = _watched[i].get_ref()
		if o == null:
			_watched.remove_at(i)
		else:
			o.call("_sync")


## Releases every pressed action (what the engine does itself on most platforms when the window
## loses focus; done here as well so no platform leaves one down).
static func release_all() -> void:
	for a: StringName in InputMap.get_actions():
		if Input.is_action_pressed(a):
			Input.action_release(a)


## Releases those of `actions` that read as pressed while nothing bound to them is down: a press
## made in code or by the touch overlay whose release never came, or a key whose key-up was lost.
## A key the player really holds stays held.
static func release_orphans(actions: Array) -> int:
	var n: int = 0
	for a: String in actions:
		if InputMap.has_action(a) and Input.is_action_pressed(a) and not bound_down(a):
			Input.action_release(a)
			n += 1
	return n


## Whether anything bound to `action` is physically down now.
static func bound_down(action: String) -> bool:
	var dz: float = InputMap.action_get_deadzone(action)
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev
			if (k.physical_keycode != KEY_NONE and Input.is_physical_key_pressed(k.physical_keycode)) \
					or (k.keycode != KEY_NONE and Input.is_key_pressed(k.keycode)):
				return true
		elif ev is InputEventMouseButton:
			if Input.is_mouse_button_pressed((ev as InputEventMouseButton).button_index):
				return true
		elif ev is InputEventJoypadButton:
			for d: int in _pads():
				if Input.is_joy_button_pressed(d, (ev as InputEventJoypadButton).button_index):
					return true
		elif ev is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = ev
			for d: int in _pads():
				var v: float = Input.get_joy_axis(d, jm.axis)
				if signf(v) == signf(jm.axis_value) and absf(v) >= dz:
					return true
	return false


## The controllers to look at: the connected ones, device 0 and the one in use (a pad's events can
## arrive before it is listed, and a headless run lists none).
static func _pads() -> Array[int]:
	var out: Array[int] = []
	out.assign(Input.get_connected_joypads())
	for d: int in [0, Settings.last_pad_device]:
		if not out.has(d):
			out.append(d)
	return out
