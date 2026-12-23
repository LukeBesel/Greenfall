class_name InputDevice
extends RefCounted
## [prompts] Which device the player is on, for button prompts: keyboard and mouse, or a
## controller. The last real input wins at once, but noise never flips it back and forth:
##  - keys, mouse buttons, the wheel and pad buttons count on press (never on release or echo);
##  - a stick or trigger counts when it moves from rest (under AXIS_REST) past AXIS_ON, once per
##    push: a stick that drifts or sits half-pushed never counts again until it has been at rest;
##  - mouse motion counts only when it adds up to MOUSE_TRAVEL_PX screen pixels within
##    MOUSE_WINDOW_S, and not in the first WEAK_GRACE_S after a switch to the pad (a bumped desk
##    or a jittery sensor is not "the player picked up the mouse");
##  - touch and the mouse events the engine emulates from touch, and actions sent by code
##    (InputEventAction: the touch overlay), never count.
## Settings._input feeds every event through one of these (autoload/Settings.gd).

enum { NO_CHANGE = -1, KEYBOARD = 0, PAD = 1 }

const AXIS_ON: float = 0.6
const AXIS_REST: float = 0.3
const MOUSE_TRAVEL_PX: float = 48.0
const MOUSE_WINDOW_S: float = 0.25
const WEAK_GRACE_S: float = 0.35

## Joypad device id of the last controller input that counted (-1 before any).
var pad_device: int = -1
## "device:axis" -> false while that axis is pushed and has already counted.
var _armed: Dictionary = {}
var _mouse_travel: float = 0.0
var _mouse_t0: float = -1000.0
var _switched_at: float = -1000.0


## True for the event that presses `action`, once per press. A stick or trigger on its way in sends
## many events, and each of them reads as pressed: one push of the stick ran through a whole list of
## choices. Keys, buttons and actions sent by code read as they always did (no echo).
static func press(ev: InputEvent, action: StringName) -> bool:
	return ev.is_action_pressed(action) and (not ev is InputEventJoypadMotion or Input.is_action_just_pressed_by_event(action, ev))


## Feeds one event at time `now` (seconds) while the prompts show `on_pad`. Returns KEYBOARD or
## PAD when the device in use changes, else NO_CHANGE.
func feed(ev: InputEvent, now: float, on_pad: bool) -> int:
	var want: int = classify(ev, now, on_pad)
	if want == NO_CHANGE or (want == PAD) == on_pad:
		return NO_CHANGE
	_switched_at = now
	_mouse_travel = 0.0
	return want


## What this event says about the device in use (KEYBOARD, PAD or NO_CHANGE); keeps the axis and
## mouse state up to date.
func classify(ev: InputEvent, now: float, on_pad: bool) -> int:
	if ev is InputEventAction or ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		return NO_CHANGE
	if ev.device == InputEvent.DEVICE_ID_EMULATION:  # mouse events made from touch
		return NO_CHANGE
	if ev is InputEventJoypadButton:
		if not ev.is_pressed():
			return NO_CHANGE
		pad_device = ev.device
		return PAD
	if ev is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = ev
		var k: String = "%d:%d" % [m.device, m.axis]
		var v: float = absf(m.axis_value)
		if v <= AXIS_REST:
			_armed[k] = true
			return NO_CHANGE
		if v < AXIS_ON or not bool(_armed.get(k, true)):
			return NO_CHANGE
		_armed[k] = false
		pad_device = m.device
		return PAD
	if ev is InputEventKey:
		return KEYBOARD if ev.is_pressed() and not ev.is_echo() else NO_CHANGE
	if ev is InputEventMouseButton:
		return KEYBOARD if ev.is_pressed() else NO_CHANGE
	if ev is InputEventMouseMotion:
		if not on_pad:
			return NO_CHANGE
		if now - _mouse_t0 > MOUSE_WINDOW_S:
			_mouse_t0 = now
			_mouse_travel = 0.0
		if now - _switched_at < WEAK_GRACE_S:
			return NO_CHANGE
		_mouse_travel += (ev as InputEventMouseMotion).screen_relative.length()
		return KEYBOARD if _mouse_travel >= MOUSE_TRAVEL_PX else NO_CHANGE
	return NO_CHANGE
