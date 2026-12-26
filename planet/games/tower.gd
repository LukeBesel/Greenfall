extends "res://planet/games/yard_game.gd"
## Bale Tower: a bale swings from a crane, E lets it go. It stays when most of it lies on the one below; a bale
## set down nearly true counts double. Three may fall. The hook swings a little faster as the tower grows, and
## the view rises with it. No physics: a bale either stays or slides off, so the tower never falls by chance.

const YardProps := preload("res://planet/games/yard_props.gd")
const AT_M: float = 7.5
const SWING_M: float = 2.9
const SLOW: float = 1.35         # of the swing, radians a second
const QUICK: float = 2.5
const ROOM_M: float = 3.1        # the hanging bale's middle over the tower's top
const STAYS_M: float = 0.78      # so far off the middle of the one below it still holds
const TRUE_M: float = 0.14
const MAST_M: float = -4.6
const VIEW_BACK_M: float = 4.4

var _view: Camera3D
var _was: Camera3D
var _jib: Node3D
var _hook: Node3D
var _hanging: Node3D
var _falling: Dictionary = {}        # {node, x, y, v, to}
var _tumbling: Array[Dictionary] = []
var _stack: int = 0
var _top_x: float = 0.0
var _misses: int = 0
var _a: float = 0.0
var _high: float = 0.0               # the crane's arm and the view, eased
var _next_t: float = 0.0
var _held: bool = true
var _end_t: float = -1.0


func begin() -> void:
	var bales: int = int(def["bales"])
	var mast: Node3D = YardProps.mast(MAST_M, bales * YardProps.BALE.y + ROOM_M + 3.0)
	add_child(mast)
	stand(mast, 0.0, AT_M)
	_jib = YardProps.jib(MAST_M)
	add_child(_jib)
	_hook = YardProps.hook()
	add_child(_hook)
	to_line()
	_high = ROOM_M
	_was = get_viewport().get_camera_3d()
	_view = Camera3D.new()
	_view.fov = 62.0
	_view.near = _was.near
	_view.far = _was.far
	_view.cull_mask = _was.cull_mask
	_view.environment = _was.environment
	_view.attributes = _was.attributes
	add_child(_view)
	_hang()
	_swing(0.0)
	_view.make_current()
	games.hud.note(Objectives.glyphs(tr("Press {interact} to let the bale go")), 4.5)
	_show()


func room_m() -> float:
	return 9.0


func end() -> void:
	super()
	if is_instance_valid(_was):
		_was.make_current()


func _show() -> void:
	var won: bool = YardGames.won(def["id"])
	games.hud.show_points(points, tr("May still fall: %d") % maxi(0, int(def["misses"]) - _misses), (tr("Master: %d points") if won else tr("To win: %d points")) % int(def["master"] if won else def["pass"]))


func _hang() -> void:
	_hanging = YardProps.bale(_stack + _misses)
	add_child(_hanging)


## The tower's own frame: x to the right, y up from the ground where it stands.
func _put(n: Node3D, x: float, y: float, roll: float = 0.0) -> void:
	stand(n, 0.0, AT_M)
	var b: Basis = n.global_basis
	n.global_position += b.x * x + b.y * y
	n.global_basis = b * Basis(Vector3.BACK, roll)


func _top_y() -> float:
	return _stack * YardProps.BALE.y


func _hook_x() -> float:
	return sin(_a) * SWING_M


func _swing(delta: float) -> void:
	_a += delta * lerpf(SLOW, QUICK, clampf(_stack / float(def["bales"]), 0.0, 1.0))
	var want: float = _top_y() + ROOM_M
	_high = want if delta <= 0.0 else lerpf(_high, want, 1.0 - exp(-2.5 * delta))
	_put(_jib, 0.0, _high + YardProps.HOOK_M + 0.1)
	_put(_hook, _hook_x(), _high + YardProps.HOOK_M)
	if _hanging != null:
		_put(_hanging, _hook_x(), _high)
	# The view: from behind the line, up with the tower.
	var up: Vector3 = spot(0.0, AT_M).normalized()
	var eye: Vector3 = spot(0.6, -VIEW_BACK_M) + up * maxf(2.6, _high - 0.2)
	var at: Vector3 = spot(0.0, AT_M) + up * maxf(1.9, _high - 1.6)
	_view.global_transform = Transform3D(Basis.looking_at(at - eye, up), eye)


func tick(delta: float) -> void:
	_swing(delta)
	var down: bool = Input.is_action_pressed("interact") or Input.is_action_pressed("drop") or Input.is_action_pressed("scoop")
	if down and not _held and _hanging != null and lumi().input.get("enabled") != false:
		_falling = {"node": _hanging, "x": _hook_x(), "y": _high, "v": 0.0}
		_hanging = null
		Audio.play("clunk", 1.5, -12.0)
	_held = down
	if not _falling.is_empty():
		_fall(delta)
	for t: Dictionary in _tumbling.duplicate():
		_tumble(t, delta)
	if _hanging == null and _falling.is_empty() and _end_t < 0.0:
		_next_t -= delta
		if _next_t <= 0.0:
			_hang()
	if _end_t >= 0.0:
		_end_t -= delta
		if _end_t < 0.0:
			done = true


func _fall(delta: float) -> void:
	_falling["v"] = float(_falling["v"]) + 20.0 * delta
	_falling["y"] = float(_falling["y"]) - float(_falling["v"]) * delta
	var rest: float = _top_y() + YardProps.BALE.y * 0.5
	var x: float = _falling["x"]
	var n: Node3D = _falling["node"]
	if float(_falling["y"]) > rest:
		_put(n, x, _falling["y"])
		return
	_falling = {}
	_next_t = 0.35
	var off: float = x - _top_x
	if _stack > 0 and absf(off) > STAYS_M:
		_miss(n, x, rest, off)
		return
	var neat: bool = _stack > 0 and absf(off) < TRUE_M
	if neat:
		x = _top_x
	_put(n, x, rest)
	_top_x = x
	_stack += 1
	var worth: int = 2 if neat else 1
	points += worth
	say_points(n.global_position + n.global_basis.y * 0.9 + n.global_basis.x * 1.1, worth)
	Audio.play("land", 0.8, -4.0)
	Vfx.burst("dust", n.global_position - n.global_basis.y * 0.4, Color(0.8, 0.68, 0.52, 0.5), 0.8)
	if neat:
		Audio.play("coin", 1.15, -9.0)
	if _stack >= int(def["bales"]):
		games.hud.note(tr("The tower is done!"), 2.5)
		_end_t = 1.6
	_show()


## Too far out: it tips over the edge and goes. Dust where it lands, nothing is left lying.
func _miss(n: Node3D, x: float, y: float, off: float) -> void:
	_misses += 1
	Audio.play("clunk", 0.7, -8.0)
	_tumbling.append({"node": n, "x": x, "y": y, "v": 0.0, "side": signf(off), "roll": 0.0, "hits": absf(off) < YardProps.BALE.x})
	if _misses >= int(def["misses"]):
		_end_t = 1.8
	_show()


func _tumble(t: Dictionary, delta: float) -> void:
	t["v"] = float(t["v"]) + 20.0 * delta
	t["y"] = float(t["y"]) - float(t["v"]) * delta
	if t["hits"]:
		t["x"] = float(t["x"]) + float(t["side"]) * 1.9 * delta
		t["roll"] = float(t["roll"]) - float(t["side"]) * 2.4 * delta
	var n: Node3D = t["node"]
	_put(n, t["x"], t["y"], t["roll"])
	if float(t["y"]) < 0.35:
		Vfx.burst("dust", n.global_position, Color(0.8, 0.68, 0.52, 0.55), 1.2)
		Audio.play("land", 0.7, -7.0)
		n.queue_free()
		_tumbling.erase(t)
