extends RefCounted
## One trip of the steel ball through the ball run (ball_run.gd): up under the magnet, from plate to
## plate, down into the bowl or beside the run, and home over the ground. It only moves two points, the
## ball and the magnet, and says what happened. ball_run.gd draws it, rings the plates and counts.
##
## step() gives what happened in this frame:
##   ["grab"]  ["ring", post]  ["miss", post]  ["bounce", how hard 0..1]  ["bowl"]  ["home"]

const Track := preload("res://planet/planets/anvil/ball_run_track.gd")

enum {REST, LIFT, DROP, PLATE, CHUTE, HOP, FALL, BOWL, HOME}

const R: float = 0.32                            # the ball
const G: float = 9.8
const CARRY_M: float = 8.45                      # the ball's height on its way over to the first plate
const MAGNET_REST_M: float = 3.2
const LOWER_S: float = 0.8
const UP_S: float = 2.6
const OVER_S: float = 1.1
const PLATE_S: float = 0.2
const BOWL_S: float = 2.4
const BOWL_IN_M: float = 0.85                    # the ball comes in this far from the bowl's middle
const ROLL: float = 3.6                          # m/s over the ground
const WAIT_S: float = 2.0                        # so long it waits for Lumi in its way

var at: int = REST
var post: int = 0                                # the post it is on, or came from last
var way: int = 0
var next: int = -1
var rung := PackedInt32Array()                   # the plates of this trip
var ball := Vector3(Track.PAD.x, R, Track.PAD.y)
var magnet := Vector3(Track.PAD.x, MAGNET_REST_M, Track.PAD.y)  # its two tips
var turns: Array = []                            # the chutes, as the save has them
var turning: int = 0                             # bit by bit: chutes that are just being turned
var blocked: bool = false                        # Lumi stands in the way
var heading := Vector2.ZERO                      # where it rolls, on the ground

var _t: float = 0.0
var _x: float = 0.0
var _far: float = 0.0                            # a flight's length over the ground, and its time
var _span: float = 1.0
var _rise: float = 0.0
var _from := Vector3.ZERO
var _path := PackedVector3Array()                # y: over the ground
var _long: float = 0.0
var _speed: float = 0.0
var _waited: float = 0.0
var _hops: bool = false
var _held: bool = false                          # the magnet has it


func send() -> void:
	_go(LIFT)
	rung.clear()
	_from = magnet
	_held = false


## Whether a chute has the ball on it or is about to: it must not turn away under it.
func holds(p: int) -> bool:
	return post == p and (at == PLATE or at == CHUTE)


## `ground`: gives the ground's height at x, z.
func step(delta: float, ground: Callable) -> Array[Array]:
	var out: Array[Array] = []
	_t += delta
	if at != LIFT:
		_rest_magnet(delta)
	match at:
		REST:
			ball = _over(Track.PAD, ground)
		LIFT:
			_lift(ground, out)
		DROP:
			ball.y = maxf(CARRY_M - 0.5 * G * _t * _t, Track.TOP_M + R)
			if ball.y <= Track.TOP_M + R:
				_land(0, out)
		PLATE:
			if _t >= PLATE_S and (turning >> post) & 1 == 0:
				_go(CHUTE)
				way = posmod(int(turns[post]), 4)
				next = Track.next_of(post, way)
				_x = 0.0
		CHUTE:
			_roll(delta, ground, out)
		HOP, FALL:
			_fly(out)
		BOWL:
			_spin()
		HOME:
			_home(delta, ground, out)
	return out


func _go(to: int) -> void:
	at = to
	_t = 0.0


func _over(p: Vector2, ground: Callable) -> Vector3:
	return Vector3(p.x, float(ground.call(p.x, p.y)) + R, p.y)


static func top(p: int) -> Vector3:
	var f: Vector2 = Track.foot(p)
	return Vector3(f.x, Track.height(p) + R, f.y)


func _rest_magnet(delta: float) -> void:
	var over := Vector3(Track.PAD.x, magnet.y, Track.PAD.y)
	if magnet.distance_to(over) > 0.01:
		magnet = magnet.move_toward(over, 2.6 * delta)
	else:
		magnet.y = move_toward(magnet.y, MAGNET_REST_M, 3.0 * delta)


func _lift(ground: Callable, out: Array[Array]) -> void:
	var low: Vector3 = _over(Track.PAD, ground)
	var high := Vector3(low.x, CARRY_M, low.z)
	if _t < LOWER_S:
		ball = low
		magnet = _from.lerp(low + Vector3.UP * R, smoothstep(0.0, LOWER_S, _t))
		return
	if not _held:
		_held = true
		out.append(["grab"])
	var up: float = smoothstep(0.0, UP_S, _t - LOWER_S)
	var over: float = smoothstep(0.0, OVER_S, _t - LOWER_S - UP_S)
	ball = low.lerp(high, up).lerp(Vector3(Track.foot(0).x, CARRY_M, Track.foot(0).y), over)
	magnet = ball + Vector3.UP * R
	if over >= 1.0:
		_go(DROP)


func _land(on: int, out: Array[Array]) -> void:
	_go(PLATE)
	post = on
	ball = top(on)
	rung.append(on)
	out.append(["ring", on])


## Down the chute. Towards a plate it runs, towards nothing it slows down and tips over the lip.
func _roll(delta: float, ground: Callable, out: Array[Array]) -> void:
	var v: float = lerpf(1.3, 3.4, minf(_x / 1.9, 1.0))
	if next < 0:
		v = lerpf(1.3, 2.4, minf(_x / 1.5, 1.0)) * (1.0 - 0.75 * smoothstep(1.7, Track.ARM_M, _x))
	_x = minf(_x + v * delta, Track.ARM_M)
	var side := Vector2(Track.WAYS[way])
	ball = top(post) + Vector3(side.x * _x, Track.arm_y(_x), side.y * _x)
	if _x < Track.ARM_M:
		return
	_from = ball
	var to_y: float
	if next < 0:
		var down: Vector2 = Track.foot(post) + side * Track.FALL_M
		to_y = _over(down, ground).y
		_far = Track.FALL_M - Track.ARM_M
		_rise = 0.35
		out.append(["miss", post])
	else:
		to_y = Track.height(next) + R + (0.29 if next == Track.BOWL else 0.0)
		_far = Track.GRID_M - Track.ARM_M - (BOWL_IN_M if next == Track.BOWL else 0.0)
		_rise = 1.7
	_span = (_rise + sqrt(_rise * _rise + 2.0 * G * maxf(ball.y - to_y, 0.0))) / G
	_go(FALL if next < 0 else HOP)


func _fly(out: Array[Array]) -> void:
	var t: float = minf(_t, _span)
	var side := Vector2(Track.WAYS[way]) * _far * (t / _span)
	ball = _from + Vector3(side.x, _rise * t - 0.5 * G * t * t, side.y)
	if _t < _span:
		return
	if at == FALL:
		out.append(["bounce", 1.0])
		_head_home(Track.way_home(post, way), true)
	elif next == Track.BOWL:
		_go(BOWL)
		out.append(["bowl"])
	else:
		_land(next, out)


## Round and round, closer to the middle, and through the hole.
func _spin() -> void:
	var k: float = minf(_t / BOWL_S, 1.0)
	var r: float = lerpf(BOWL_IN_M, 0.05, k * k)
	var turn: float = Vector2(Track.WAYS[way]).angle() + PI + TAU * 3.5 * lerpf(k, k * k, 0.4)
	var mid: Vector3 = top(Track.BOWL)
	ball = mid + Vector3(cos(turn) * r, 0.4 * r * r, sin(turn) * r)
	if k >= 1.0:
		_head_home(Track.way_from_bowl(), false)


func _head_home(points: PackedVector2Array, bounces: bool) -> void:
	_go(HOME)
	_path.clear()
	for p: Vector2 in points:
		_path.append(Vector3(p.x, 0.0, p.y))
	_hops = bounces
	_speed = 1.2
	if not bounces:  # through the hole, and out of the spout under the bowl
		_path[0].y = Track.height(Track.BOWL) - 0.75
		_path.insert(0, _path[0] + Vector3.UP * 0.75)
	_long = 0.0
	for i: int in range(1, _path.size()):
		_long += _path[i - 1].distance_to(_path[i])
	_x = 0.0
	_waited = 0.0
	heading = (points[1] - points[0]).normalized()


func _home(delta: float, ground: Callable, out: Array[Array]) -> void:
	if blocked and _waited < WAIT_S:  # it waits a little for Lumi, then rolls on: it is never stuck
		_waited += delta
		_speed = 0.6
		return
	if not blocked:
		_waited = 0.0
	_speed = minf(minf(_speed + 2.6 * delta, ROLL), 0.5 + 1.6 * (_long - _x))
	var was: float = _x
	_x = minf(_x + _speed * delta, _long)
	var wide: float = minf(0.6, minf(_x, _long - _x))  # round the corners
	var p: Vector3 = (_along(_x - wide) + _along(_x) + _along(_x + wide)) / 3.0
	var hop: float = 0.0
	if _hops:
		if _x < 0.9:
			hop = 0.45 * sin(PI * _x / 0.9)
		elif _x < 1.5:
			hop = 0.14 * sin(PI * (_x - 0.9) / 0.6)
		for mark: float in [0.9, 1.5]:
			if was < mark and _x >= mark:
				out.append(["bounce", 0.6 if mark < 1.0 else 0.3])
	var gone := Vector2(p.x - ball.x, p.z - ball.z)
	if gone.length() > 0.001:
		heading = gone.normalized()
	ball = _over(Vector2(p.x, p.z), ground) + Vector3.UP * (p.y + hop)
	if _long - _x < 0.005:
		_go(REST)
		ball = _over(Track.PAD, ground)
		out.append(["home"])


func _along(s: float) -> Vector3:
	for i: int in range(1, _path.size()):
		var l: float = _path[i - 1].distance_to(_path[i])
		if s <= l or i == _path.size() - 1:
			return _path[i - 1].lerp(_path[i], clampf(s / l, 0.0, 1.0))
		s -= l
	return _path[0]
