extends Node
## Dev: a test player's hands on the lost ferry's own screens (planet/planets/tidewell/lost_run.gd):
## the spyglass, the sea chart and the water glass, played with the game's input actions, as a player
## would. Added by the planet's hooks under --autoplay and --tw-lost.

var wrong_first: bool = false    # one wrong bearing first, to see that nothing is lost
var _run_: Node
var _held: Dictionary = {}
var _tap_t: float = 0.0
var _chart_t: float = 0.0


func _init() -> void:
	name = "LostHands"
	process_mode = Node.PROCESS_MODE_ALWAYS


## True while a screen that takes a while is being played: nobody should close it.
func at_work() -> bool:
	if _run_ == null:
		return false
	return (_run_.dive != null and _run_.dive.is_open) or (_run_.chart != null and _run_.chart.is_open)


func _process(delta: float) -> void:
	if _run_ == null:
		_run_ = get_parent().get_node_or_null("LostRun")
		if _run_ == null:
			return
		_run_.show_all = true
	_tap_t -= delta
	var scope: Variant = _run_.scope
	if is_instance_valid(scope) and scope.is_open:
		var off: float = scope.aim_error_deg()
		if wrong_first:
			off += 6.0
		var close: bool = absf(off) < 0.35
		_hold("move_right", 0.0 if close else clampf(off / 6.0, 0.0, 1.0))
		_hold("move_left", 0.0 if close else clampf(-off / 6.0, 0.0, 1.0))
		if close and _tap("interact"):
			wrong_first = false
		return
	if _run_.chart != null and _run_.chart.is_open:
		_chart_t += delta
		_mark(_run_.chart)
		return
	_chart_t = 0.0
	if _run_.dive != null and _run_.dive.is_open:
		var want: Dictionary = _run_.dive.want()
		var move: Vector2 = want["move"]
		_hold("move_right", maxf(move.x, 0.0))
		_hold("move_left", maxf(-move.x, 0.0))
		_hold("move_forward", maxf(move.y, 0.0))
		_hold("move_back", maxf(-move.y, 0.0))
		_hold("interact", 1.0 if want["hold"] else 0.0)
		return
	for action: String in _held.keys():
		_hold(action, 0.0)


func _mark(chart: CanvasLayer) -> void:
	if _run_.stage() != "tw_lost_chart":
		if _chart_t > 4.0:
			_tap("interact")
		return
	var off: Vector2 = _run_.chart_at(_run_._cross()) - chart.pin_at()
	var close: bool = off.length() < 40.0
	_hold("move_right", 0.0 if close else clampf(off.x / 200.0, 0.0, 1.0))
	_hold("move_left", 0.0 if close else clampf(-off.x / 200.0, 0.0, 1.0))
	_hold("move_forward", 0.0 if close else clampf(off.y / 200.0, 0.0, 1.0))
	_hold("move_back", 0.0 if close else clampf(-off.y / 200.0, 0.0, 1.0))
	if close and _chart_t > 4.0:
		_tap("interact")


func _hold(action: String, strength: float) -> void:
	if strength > 0.02:
		Input.action_press(action, maxf(strength, 0.3))
		_held[action] = true
	elif _held.has(action):
		Input.action_release(action)
		_held.erase(action)


## A press as an event, not more than one a second.
func _tap(action: String) -> bool:
	if _tap_t > 0.0:
		return false
	_tap_t = 1.2
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)
	return true
