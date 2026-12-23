extends CrewScene
## A helping hand: a free robot sees another at work, drives up beside it, works along for a few
## seconds with its own tool (a scoop digs, a fork is held up), they nod to each other, and it drives
## back to where it stood. It takes nothing off the ground and changes no numbers.
##
## The one at work must not feel it: the helper keeps SIDE_M off its flank (further than robots push
## each other apart) and out of the strip ahead of it (where it would be steered round), and leaves
## the moment the worker turns its way.

enum { NOTICE, COME, TURN, HELP, THANKS, BACK, SETTLE }

const NEAR_M: float = 30.0         # from Lumi: further off nobody sees the heads move
const FAR_M: float = 13.0          # a helper comes from no further than this
const SIDE_M: float = 2.7          # beside the worker
const AHEAD_M: float = 0.4         # and a little in front of its middle, level with the tool
const PILE_M: float = 1.9          # ahead of the worker: what both work at
const STRIP_M: float = 1.75        # half as wide as what the worker needs free ahead of it
const STRIP_LONG_M: float = 6.5
const LOST_M: float = 5.5          # the worker went on: that was all the help it needed
const CALM_MPS: float = 0.5        # a worker in the middle of a pile, not one that sweeps along
const FOLLOW_S: float = 0.8        # how often the one that comes looks where the worker is by now
const HELP_S: Vector2 = Vector2(5.0, 7.5)
const HEAVE_S: float = 2.5
const TURN_RATE: float = 1.8

var _part: int = NOTICE
var _part_t: float = 0.0
var _home := Vector3.ZERO
var _front := Vector3.ZERO         # which way it looked there
var _pile := Vector3.ZERO
var _aimed: float = 0.0
var _help_s: float = 6.0
var _nods: int = 0
var _off: bool = false             # on its way home


func cast(near: Array[Dictionary], lumi: Vector3) -> Array[Dictionary]:
	var free: Array[Dictionary] = near.filter(func(u: Dictionary) -> bool: return _at(u).distance_to(lumi) < NEAR_M and can_stroll(u))
	if free.is_empty():
		return []
	var best: Array[Dictionary] = []
	var best_d: float = INF
	for w: Dictionary in near:
		var wb: SphereBot = w["bot"]
		if str(w["mode"]) != "work" or wb.moving_speed > CALM_MPS or SphereCrew.task(w) not in ["clean", "plant"]:
			continue
		# The nearest free one that need not cross in front of it; only for that one the ground is checked.
		var here: Vector3 = wb.global_position
		var left: Vector3 = wb.dir.cross(wb.heading)
		var u: Dictionary = {}
		var u_d: float = FAR_M
		var side: float = 1.0
		for f: Dictionary in free:
			var to: Vector3 = _at(f) - here
			var d: float = to.length()
			var y: float = to.dot(left)
			if d < u_d and d > SIDE_M and (absf(y) > STRIP_M + 0.5 or to.dot(wb.heading) < 0.0):
				u = f
				u_d = d
				side = -1.0 if y < 0.0 else 1.0
		var all_in_all: float = u_d + 0.3 * here.distance_to(lumi)
		if u.is_empty() or all_in_all >= best_d:
			continue
		var spot: Vector3 = _spot(wb, side)
		if spot.distance_to(lumi) > 2.2 and nobody_at(spot, u) and open_ground(u, spot):
			best = [u, w]
			best_d = all_in_all
	return best


func begin() -> void:
	var b: SphereBot = body(0)
	_home = b.global_position
	_front = b.heading
	up_and_doing(0, true)
	_help_s = lerpf(HELP_S.x, HELP_S.y, temper(who[0], "calm"))


## The worker is only watched, never moved: its scene goes on when its job is done.
func holds(u: Dictionary) -> bool:
	return CrewScenes.spare(u) if is_same(u, who[0]) else true


func pause_s() -> float:
	return 75.0


func came_off() -> bool:
	return _nods > 0


func step(delta: float) -> bool:
	_part_t += delta
	var b: SphereBot = body(0)
	var rv: RobotVisual = look(0)
	rv.mood = RobotVisual.MOOD_READY  # wide awake
	if b.has_goal() and lumi_ahead(0):
		return false
	if _part < THANKS:
		var wb: SphereBot = body(1)
		if _part <= COME:
			_pile = wb.global_position + wb.heading * PILE_M
			rv.attend = _face(1)
		if str(who[1]["mode"]) != "work" or b.global_position.distance_to(wb.global_position) > (LOST_M if _part > COME else FAR_M + 3.0) \
				or (_part > NOTICE and _in_its_way()):
			# Thanks if it has helped at all, else it just turns back.
			_next(THANKS if _part == HELP and _part_t > 1.5 else BACK)
	match _part:
		NOTICE:
			if turn_to(0, body(1).global_position, TURN_RATE, delta) < 0.4 or _part_t > 1.6:
				b.look_turn = 0.0
				_go_beside()
				_next(COME)
		COME:
			if not b.has_goal():
				_next(TURN)
			elif _part_t > 9.0:
				_next(BACK)
			elif _part_t - _aimed > FOLLOW_S:
				_go_beside()
		TURN:
			rv.attend = _pile
			if turn_to(0, _pile, TURN_RATE, delta) < 0.12 or _part_t > 2.0:
				_next(HELP)
		HELP:
			turn_to(0, _pile, TURN_RATE, delta)
			_work_along(rv)
			if _part_t > _help_s:
				_next(THANKS)
		THANKS:
			_thanks(rv)
			if _part_t > 2.2:
				_next(BACK)
		BACK:
			if not _off:
				if _part_t > 0.4:
					_off = true
					if not nobody_at(_home, who[0]):
						return false  # somebody parked there meanwhile: it stays here
					go_near(0, _home)
			elif not b.has_goal():
				_next(SETTLE)
			elif _part_t > 10.0:
				return false
		SETTLE:
			if turn_to(0, b.global_position + _front * 5.0, TURN_RATE, delta) < 0.1 or _part_t > 2.5:
				return false
	return true


func end() -> void:
	_let_worker_go()
	let_go(0)
	if has_body(0):
		look(0).heave = 0.0


## To the worker's flank on the side it comes from.
func _go_beside() -> void:
	_aimed = _part_t if _part == COME else 0.0
	var p: Vector3 = _spot(body(1), signf(seen_from(body(1), body(0).global_position, body(1).heading).y))
	if open_ground(who[0], p):
		go_near(0, p)


func _next(part: int) -> void:
	_part = part
	_part_t = 0.0
	if part >= THANKS:
		let_go(0)
		look(0).heave = 0.0
		up_and_doing(0, true)
	if part == BACK:
		_let_worker_go()

func _work_along(rv: RobotVisual) -> void:
	rv.attend = _pile
	if Settings.reduced_motion:
		return  # it stands by and looks on
	if str(who[0]["type"]) == "haulbug":
		# It has nothing to dig with: its fork goes under the pile and lifts, holds, and lets down.
		var k: float = fmod(_part_t, HEAVE_S) / HEAVE_S
		rv.heave = smoothstep(0.1, 0.4, k) * (1.0 - smoothstep(0.7, 0.95, k))
	else:
		rv.act_work = true


## The helper looks up and nods, the worker looks round from its job and nods back.
func _thanks(rv: RobotVisual) -> void:
	if who.size() < 2 or not has_body(1):
		return
	var wv: RobotVisual = look(1)
	rv.attend = _face(1)
	wv.attend = _face(0)
	wv.heed = true
	var strength: float = 0.4 if Settings.reduced_motion else 0.9
	if _nods == 0 and _part_t > 0.7:
		_nods = 1
		wv.nod(strength)
	elif _nods == 1 and _part_t > 1.25:
		_nods = 2
		rv.nod(strength)


func _let_worker_go() -> void:
	if who.size() < 2:
		return
	if has_body(1):
		look(1).heed = false
		look(1).attend = Vector3.ZERO
	who.resize(1)


## The worker comes toward the helper, or has it in the strip ahead: time to go.
func _in_its_way() -> bool:
	var wb: SphereBot = body(1)
	var at: Vector2 = seen_from(wb, body(0).global_position, wb.heading)
	return at.length() < 2.0 or (at.x > 0.0 and at.x < STRIP_LONG_M and absf(at.y) < STRIP_M)


static func _at(u: Dictionary) -> Vector3:
	return (u["bot"] as Node3D).global_position


func _spot(wb: SphereBot, side: float) -> Vector3:
	return wb.global_position + wb.heading * AHEAD_M + wb.dir.cross(wb.heading) * (side if side != 0.0 else 1.0) * SIDE_M


func _face(i: int) -> Vector3:
	return body(i).global_position + body(i).dir * 0.7
