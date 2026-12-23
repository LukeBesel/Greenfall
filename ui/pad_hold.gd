class_name PadHold
extends Node
## [orbD] Long-press on the pad's map button (View / Back by default): a short press opens the
## globe map as before; holding it HOLD_S toggles the goal tracker ("toggle_goals"), so the goals
## work on any pad, Xbox included (every standard button already has a job).
## It intercepts the last joypad button bound to "open_globe" (button()) before any
## other node sees it, and re-sends the right action as an InputEventAction. The keyboard and the
## other toggle_goals bindings (G, touchpad, paddle 1) are untouched.
## It keeps itself the root's last child, so its _input runs first (input goes last child first).
## [prompts] It also keeps the hold's progress for the prompts (progress(): the goals glyph fills
## up in amber while View is held), takes other holds' progress (report(), e.g. a "hold to open"
## elsewhere), and, when the controller in use is unplugged and no other is left, turns the
## prompts back to keyboard and mouse at once.

signal sent(action: String)

## action -> [progress 0..1, msec it was last reported]: holds in progress, for the prompts.
static var _holds: Dictionary = {}
## A hold that stops reporting for this long is over (reports come every frame).
const LAPSE_MS: int = 120

const HOLD_S: float = 0.5
const SHORT_ACTION: String = "open_globe"
const LONG_ACTION: String = "toggle_goals"

var _held: bool = false
var _hold_device: int = -1
var _t: float = 0.0
var _fired_long: bool = false
var _release_next: String = ""


## How far a hold of this action has got (0 when it is not being held).
static func progress(action: String) -> float:
	var e: Array = _holds.get(action, [])
	if e.is_empty() or Time.get_ticks_msec() - int(e[1]) > LAPSE_MS:
		return 0.0
	return float(e[0])


## A hold elsewhere reports its progress every frame it runs (0..1); it lapses by itself when the
## reports stop.
static func report(action: String, p: float) -> void:
	_holds[action] = [clampf(p, 0.0, 1.0), Time.get_ticks_msec()]


static func install(tree: SceneTree) -> void:
	if tree.root.get_node_or_null("PadHold"):
		return
	var n := PadHold.new()
	n.name = "PadHold"
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(n)


## True for a pad button event that is bound to the map action.
static func is_hold_button(event: InputEvent) -> bool:
	return event is InputEventJoypadButton and Settings.same_event(event, button())


## The pad button that does both: the map's last one (View; Y opens the map at once), or null.
static func button() -> InputEvent:
	var out: InputEvent = null
	if InputMap.has_action(SHORT_ACTION):
		for ev: InputEvent in InputMap.action_get_events(SHORT_ACTION):
			if ev is InputEventJoypadButton:
				out = ev
	return out


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection)


## [prompts] The pad in use went away and no other is connected: back to keyboard prompts.
func _on_joy_connection(device: int, connected: bool) -> void:
	# The engine sends no release for a button held on a pad that goes away: end its hold here.
	if not connected and _held and device == _hold_device:
		_held = false
		_fired_long = false
		report(LONG_ACTION, 0.0)
	if connected or not Settings.last_input_pad or device != Settings.last_pad_device:
		return
	if Input.get_connected_joypads().is_empty():
		Settings.last_input_pad = false
		Settings.input_device_changed.emit(false)


func _input(event: InputEvent) -> void:
	if not is_hold_button(event):
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo():
		_held = true
		_hold_device = event.device
		_t = 0.0
		_fired_long = false
	elif not event.is_pressed() and _held:
		_held = false
		if not _fired_long:
			send(SHORT_ACTION)


func _process(delta: float) -> void:
	var p: Node = get_parent()
	if p and p.get_child(p.get_child_count() - 1) != self:
		p.move_child(self, -1)
	if _release_next != "":
		_send_one(_release_next, false)
		_release_next = ""
	if _held and not _fired_long:
		_t += delta
		if _t >= HOLD_S:
			_fired_long = true
			send(LONG_ACTION)
		# A tap stays a tap: the fill only shows once the press is clearly a hold.
		report(LONG_ACTION, 1.0 if _fired_long else clampf((_t - 0.12) / (HOLD_S - 0.12), 0.0, 1.0))
	elif _held:
		report(LONG_ACTION, 1.0)


## Press now, release next frame (like a real button tap).
func send(action: String) -> void:
	if not InputMap.has_action(action):
		return
	_send_one(action, true)
	_release_next = action
	sent.emit(action)


func _send_one(action: String, pressed: bool) -> void:
	var a := InputEventAction.new()
	a.action = action
	a.pressed = pressed
	Input.parse_input_event(a)
