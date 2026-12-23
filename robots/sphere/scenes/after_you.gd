extends CrewScene
## Manners on the road, where a Haul Bug brings its bales in:
##   ASIDE  a free robot stands in its way: it drives a step or two off the line, watches the load go
##          by, gets a nod for it, nods back and returns to where it stood
##   PASS   two robots with work meet or wait for one another, mostly by the scale: each looks at the
##          other, and as the way opens the one that waited nods and the other nods back
## In PASS nobody is moved: both are at work, and their way and pace stay the crew's.

enum { ASIDE, PASS }

const NEAR_M: float = 30.0       # from Lumi: further off nobody sees the heads move
const WAY_HALF_M: float = 2.0    # this near the middle of the load's line is in its way
const CLEAR_M: float = 2.9       # and this far off it is out of it
const SOON_S: Vector2 = Vector2(2.6, 7.0)  # ASIDE: the load is this far off, in seconds
const MEET_S: Vector2 = Vector2(0.8, 5.0)  # PASS: they are nearest in this long
const MEET_M: float = 3.8        # and this near then
const GAP_M: float = 0.35        # further off again than they were at the nearest: the way is open
const TURN_RATE: float = 2.0

var act: int = PASS
var _home := Vector3.ZERO
var _front := Vector3.ZERO
var _nearest: float = INF
var _errand: String = ""         # PASS: what the one that goes first was about
var _open_t: float = -1.0        # since the way opened
var _nods: int = 0
var _off: bool = false           # ASIDE: on its way home
var _home_t: float = -1.0        # and there


func cast(near: Array[Dictionary], lumi: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var movers: Array[Dictionary] = near.filter(func(u: Dictionary) -> bool: return _at(u).distance_to(lumi) < NEAR_M and _on_its_way(u))
	for h: Dictionary in movers:
		if str(h["mode"]) == "to_depot":
			for u: Dictionary in near:
				if can_stroll(u) and _blocks(u, h) and _way_off(u, h, lumi) != Vector3.ZERO:
					act = ASIDE
					return [u, h]
	var best: float = INF
	for i: int in movers.size():
		for k: int in range(i + 1, movers.size()):
			var a: Dictionary = movers[i]
			var b: Dictionary = movers[k]
			var d: float = _at(a).distance_to(lumi)
			if d < best and "haul" in [str(a["role"]), str(b["role"])] and _will_meet(a["bot"], b["bot"]):
				best = d
				# The one with its hands full goes first; of two alike, the one in front.
				var a_loaded: bool = str(a["mode"]) == "to_depot"
				var a_first: bool = a_loaded
				if a_loaded == (str(b["mode"]) == "to_depot"):
					a_first = seen_from(a["bot"], _at(b), (a["bot"] as SphereBot).heading).x < 0.0
				out = [a, b]
				if a_first:
					out.reverse()
	act = PASS
	return out


func begin() -> void:
	_errand = str(who[1]["mode"])
	if act == ASIDE:
		_home = body(0).global_position
		_front = body(0).heading
		up_and_doing(0, true)
		go_near(0, _way_off(who[0], who[1], stage.crew.focus.global_position))


## In PASS both are at work: they are only looked after, so nothing they do ends it but step().
func holds(u: Dictionary) -> bool:
	return CrewScenes.spare(u) if act == ASIDE and is_same(u, who[0]) else true


func pause_s() -> float:
	return 55.0


func came_off() -> bool:
	return _nods > 0


func step(delta: float) -> bool:
	return _step_aside(delta) if act == ASIDE else _step_pass(delta)


func _step_pass(delta: float) -> bool:
	_greet(delta)
	return t < 9.0 and (_open_t < 0.0 or _open_t < 1.7) and body(0).global_position.distance_to(body(1).global_position) < 26.0


func _step_aside(delta: float) -> bool:
	var b: SphereBot = body(0)
	look(0).mood = RobotVisual.MOOD_READY
	if b.has_goal() and lumi_ahead(0):
		return false
	if _home_t >= 0.0:
		_home_t += delta
		return turn_to(0, b.global_position + _front * 5.0, TURN_RATE, delta) > 0.1 and _home_t < 2.5
	if _off:
		if not b.has_goal():
			_home_t = 0.0
		return t < 24.0
	_greet(delta)
	if not b.has_goal():
		turn_to(0, body(1).global_position, TURN_RATE, delta)
	if _open_t > 1.9 or t > 11.0:
		_off = true
		_let_go_of(1)
		who.resize(1)
		let_go(0)
		up_and_doing(0, true)
		if not nobody_at(_home, who[0]):
			return false  # somebody parked there meanwhile: it stays here
		go_near(0, _home)
	return true


## Both look at each other while they are near. The way opens when they draw apart again.
func _greet(delta: float) -> void:
	var d: float = body(0).global_position.distance_to(body(1).global_position)
	_nearest = minf(_nearest, d)
	if _open_t >= 0.0:
		_open_t += delta
	elif _nearest < MEET_M + 1.5 and (d > _nearest + GAP_M or (act == PASS and str(who[1]["mode"]) != _errand)):
		_open_t = 0.0  # it is by, or has set down its load and is off
	if d < 9.0:
		look(0).attend = _face(1)
		if d < 6.0:
			look(1).attend = _face(0)
	var strength: float = 0.4 if Settings.reduced_motion else 0.9
	# ASIDE: the driver says thanks first. PASS: the one that waited does.
	var first: int = 1 if act == ASIDE else 0
	if _nods == 0 and _open_t >= 0.0:
		_nods = 1
		look(first).nod(strength)
	elif _nods == 1 and _open_t > 0.55:
		_nods = 2
		look(1 - first).nod(strength * 0.7)


func end() -> void:
	if act == ASIDE:
		let_go(0)
	else:
		_let_go_of(0)
	if who.size() > 1:
		_let_go_of(1)


## One at work: only its head was ours.
func _let_go_of(i: int) -> void:
	if has_body(i):
		look(i).attend = Vector3.ZERO


static func _at(u: Dictionary) -> Vector3:
	return (u["bot"] as Node3D).global_position


static func _on_its_way(u: Dictionary) -> bool:
	return str(u["mode"]) in ["go", "to_bale", "to_depot", "to_refill"] and (u["bot"] as SphereBot).has_goal()


## Free robot `u` stands on the straight line `h` drives now, and has the time to get off it.
static func _blocks(u: Dictionary, h: Dictionary) -> bool:
	var hb: SphereBot = h["bot"]
	var way: Vector3 = SphereMath.heading_to(hb.dir, hb.goal, hb.heading)
	var at: Vector2 = seen_from(hb, _at(u), way)
	var there_s: float = at.x / maxf(hb.speed, 0.5)
	return absf(at.y) < WAY_HALF_M and there_s > SOON_S.x and there_s < SOON_S.y and at.x < hb.dir.angle_to(hb.goal) * hb.surface.radius + 1.5


## Where `u` gets out of the way of `h`: the nearer side of its line, else the other (ZERO: neither).
func _way_off(u: Dictionary, h: Dictionary, lumi: Vector3) -> Vector3:
	var b: SphereBot = u["bot"]
	var hb: SphereBot = h["bot"]
	var way: Vector3 = SphereMath.heading_to(hb.dir, hb.goal, hb.heading)
	var y: float = seen_from(hb, b.global_position, way).y
	for side: float in [1.0 if y >= 0.0 else -1.0, -1.0 if y >= 0.0 else 1.0]:
		var p: Vector3 = b.global_position + hb.dir.cross(way) * (side * CLEAR_M - y)
		if p.distance_to(lumi) > 2.0 and nobody_at(p, u) and open_ground(u, p):
			return p
	return Vector3.ZERO


## Going on as they do now, they come close in a few seconds.
static func _will_meet(a: SphereBot, b: SphereBot) -> bool:
	var to: Vector3 = b.global_position - a.global_position
	if to.length_squared() > 600.0:
		return false
	var v: Vector3 = b.heading * b.moving_speed - a.heading * a.moving_speed
	var vv: float = v.length_squared()
	if vv < 0.2:
		return to.length() < MEET_M  # one waits behind the other
	var when: float = -to.dot(v) / vv
	return when > MEET_S.x and when < MEET_S.y and (to + v * when).length() < MEET_M and _drives_for(a, when) and _drives_for(b, when)


## Its way does not end long before `s` seconds are over.
static func _drives_for(b: SphereBot, s: float) -> bool:
	return not b.path.is_empty() or b.dir.angle_to(b.goal) * b.surface.radius > (s - 0.7) * b.moving_speed


func _face(i: int) -> Vector3:
	return body(i).global_position + body(i).dir * 0.7
