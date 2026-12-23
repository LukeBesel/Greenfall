extends CrewScene
## What free robots do when nobody needs them, a small thing now and then a few metres from Lumi:
##   ROUND  two of them drive slowly round each other, stop face to face and nod
##   SWEEP  a tidy one sweeps a clean spot, looks at it, and sweeps it again
##   COPY   a curious one turns when Lumi turns and hops when he hops, a moment late
##   BEAT   two or three turn to each other and nod in time to the song that plays
## The kind of the robot and its temper (BotLife) decide who does which.

enum { ROUND, SWEEP, COPY, BEAT }

const NEAR_M: float = 17.0      # seen from here
const PAUSE_S: float = 80.0     # to PAUSE_S * 1.8
const AFTER_S: float = 40.0     # nothing in the wake of a welcome
const SAME_S: float = 300.0     # the same act again only after this
const CLEAR_M: float = 1.7      # ROUND: free ground outside the ring

const ROOMS: int = 4            # ROUND: so many pairs are looked at for room to do it
const RING_M: float = 1.6       # ROUND: how far each keeps from the middle
const RING_MPS: float = 0.85
const RING_TURN: float = TAU * 0.8
const SPOT_M: float = 1.0       # SWEEP: the spot in front of it
const COPY_M: float = 9.0
const LATE_S: float = 0.55      # COPY: how long after him
const HOP_S: float = 0.4
const HOP_M: float = 0.13
const TURNED: float = 0.8       # rad between two looks: he turned on the spot
const BEAT_M: float = 6.5
const NODS: int = 9

var act: int = -1
var _middle := Vector3.ZERO     # ROUND
var _gone: PackedFloat32Array = [0.0, 0.0]
var _was: Array[Vector3] = []
var _part: int = 0              # which part of the act, and since when
var _part_t: float = 0.0
var _spot := Vector3.ZERO       # SWEEP
var _late: Array = []           # COPY: [when, how far he had turned, hopped] until it is their turn
var _his := Vector3.ZERO        # his front a frame ago
var _turned: float = 0.0        # how far he has turned since it began
var _want: float = 0.0          # how far the robot should have
var _mine: float = 0.0          # and has
var _my_front := Vector3.ZERO
var _up: bool = false
var _hop_t: float = -1.0
var _busy_t: float = 0.0        # when he last did something to copy
var _hover: float = -1.0        # the height it stands at, while a hop changes it
var _beat: int = -1             # BEAT
var _nods: int = 0


## Did he just turn on the spot or hop: worth copying.
static func watch(stage: CrewScenes) -> void:
	var f: Node3D = stage.crew.focus
	var m: Dictionary = stage.memory.get_or_add("play", {"last": -1, "done": {}, "front": Vector3.ZERO, "at": Vector3.ZERO, "turned": 0.0})
	var front: Vector3 = -f.global_basis.z
	var still: bool = f.global_position.distance_to(m["at"]) < 1.2
	m["turned"] = (m["front"] as Vector3).signed_angle_to(front, f.global_basis.y) if still and m["front"] != Vector3.ZERO else 0.0
	m["front"] = front
	m["at"] = f.global_position


func cast(near: Array[Dictionary], lumi: Vector3) -> Array[Dictionary]:
	var home: Dictionary = stage.memory.get("welcome", {"back": -1.0, "last": -INF})
	if (float(home["back"]) >= 0.0 and stage.clock - float(home["back"]) < 10.0) or stage.clock - float(home["last"]) < AFTER_S:
		return []  # he has just come home: they are about to greet him, or have
	var cam: Camera3D = stage.get_viewport().get_camera_3d()
	var free: Array[Dictionary] = []
	for u: Dictionary in near:
		if not CrewScenes.spare(u) or str(u["role"]) == "skim":
			continue
		var at: Vector3 = (u["bot"] as Node3D).global_position
		# In the picture, and drawn with its joints (NearCrew): else there is nothing to see.
		if at.distance_to(lumi) < NEAR_M and ((u["bot"] as SphereBot).visual as RobotVisual).full_body and (cam == null or cam.is_position_in_frustum(at)):
			free.append(u)
	if free.is_empty():
		return []
	var m: Dictionary = stage.memory["play"]
	var done: Dictionary = m["done"]  # act -> when it was last seen
	for k: int in 4:
		act = (int(m["last"]) + 1 + k) % 4
		if stage.clock - float(done.get(act, -INF)) < SAME_S:
			continue
		var cast_: Array[Dictionary] = _cast_act(free, lumi, m)
		if not cast_.is_empty():
			m["last"] = act
			done[act] = stage.clock
			return cast_
	return []


func _cast_act(free: Array[Dictionary], lumi: Vector3, m: Dictionary) -> Array[Dictionary]:
	match act:
		ROUND:
			return _best_pair(free, 9.0, "brisk", true)
		SWEEP:
			# The calmest of those with a scoop.
			var tidy: Array[Dictionary] = free.filter(func(u: Dictionary) -> bool: return str(u["type"]) in ["scoopie", "multibot"])
			return _best(tidy, "calm")
		COPY:
			if Settings.reduced_motion or absf(float(m["turned"])) < TURNED:
				return []
			return _best(free.filter(func(u: Dictionary) -> bool: return _at(u).distance_to(lumi) < COPY_M), "curious")
		BEAT:
			if Settings.reduced_motion or not _song():
				return []
			var two: Array[Dictionary] = _best_pair(free, BEAT_M, "curious", false)
			for u: Dictionary in free:
				if two.size() == 2 and not two.has(u) and _at(u).distance_to(_at(two[0])) < BEAT_M and _at(u).distance_to(_at(two[1])) < BEAT_M:
					two.append(u)
			return two
	return []


static func _at(u: Dictionary) -> Vector3:
	return (u["bot"] as Node3D).global_position


static func _best(of: Array[Dictionary], what: String) -> Array[Dictionary]:
	var best: Array[Dictionary] = []
	for u: Dictionary in of:
		if best.is_empty() or temper(u, what) > temper(best[0], what):
			best = [u]
	return best


## The two that have most of `what` between them and stand close enough together. `drive`: with open
## ground for both to drive round a middle.
func _best_pair(free: Array[Dictionary], apart_m: float, what: String, drive: bool) -> Array[Dictionary]:
	var pairs: Array = []
	var n: int = mini(free.size(), 8)  # a big crew: the first few will do
	for i: int in n:
		for k: int in range(i + 1, n):
			var d: float = _at(free[i]).distance_to(_at(free[k]))
			if d > 1.6 and d < apart_m:
				pairs.append([temper(free[i], what) + temper(free[k], what), free[i], free[k]])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for p: Array in pairs.slice(0, ROOMS):
		if not drive or _find_room(p[1], p[2], free):
			return [p[1], p[2]]
	return []


## Their middle, or a spot beside it: a yard is full of things.
func _find_room(a: Dictionary, b: Dictionary, free: Array[Dictionary]) -> bool:
	var mid: Vector3 = (_at(a) + _at(b)) * 0.5
	var along: Vector3 = (_at(a) - _at(b)).normalized() * 1.5
	var side: Vector3 = along.cross((a["bot"] as SphereBot).dir)
	for off: Vector3 in [Vector3.ZERO, side, -side, along, -along]:
		_middle = mid + off
		if _room(a, b, free):
			return true
	return false


func _room(a: Dictionary, b: Dictionary, free: Array[Dictionary]) -> bool:
	var out: Vector3 = (_at(a) - _middle).normalized() * RING_M
	if stage.crew.focus.global_position.distance_to(_middle) < RING_M + CLEAR_M:
		return false
	for u: Dictionary in free:
		if not is_same(u, a) and not is_same(u, b) and _at(u).distance_to(_middle) < RING_M + CLEAR_M:
			return false
	for k: int in 6:
		if not open_ground(a if k < 2 or k > 4 else b, _middle + out.rotated((a["bot"] as SphereBot).dir, k * TAU / 6.0)):
			return false
	return true


func _song() -> bool:
	var deck: Node = Tunes.director()
	return deck != null and deck.on_air() and not deck.paused and not deck.listening_paused


## Which nod of the song it is. Every second beat: at 120 a minute a nod on each would be a shiver.
func _count() -> int:
	return floori(float(Tunes.director().position()) * Tunes.bpm() / 120.0)


func begin() -> void:
	for i: int in who.size():
		show_badge(i, false)
	match act:
		SWEEP:
			var b: SphereBot = body(0)
			_spot = b.global_position - b.global_basis.z * SPOT_M
		COPY:
			_his = -stage.crew.focus.global_basis.z
			_my_front = body(0).heading
			# The turn that caught its eye is the first it copies.
			_want = clampf(float((stage.memory["play"] as Dictionary)["turned"]), -2.0, 2.0)
			_turned = _want


func step(delta: float) -> bool:
	_part_t += delta
	for i: int in who.size():
		look(i).mood = RobotVisual.MOOD_READY
	match act:
		ROUND:
			return _round(delta)
		SWEEP:
			return _sweep()
		COPY:
			return _copy(delta)
		BEAT:
			return _nod_along(delta)
	return false


func _next_part() -> void:
	_part += 1
	_part_t = 0.0


func _face(i: int) -> Vector3:
	return body(i).global_position + body(i).dir * BotLife.LOOK_UP_M


func _round(delta: float) -> bool:
	for i: int in 2:
		look(i).attend = _face(1 - i)
	if stage.crew.focus == null or stage.crew.focus.global_position.distance_to(_middle) < RING_M + 1.0:
		return false  # he walks in between them: they stop
	match _part:
		0:  # a look at each other first
			if _part_t > 0.9:
				_was = [body(0).global_position - _middle, body(1).global_position - _middle]
				_next_part()
		1:
			var left: bool = false
			for i: int in 2:
				var b: SphereBot = body(i)
				var out: Vector3 = SphereMath.tangent(b.global_position - _middle, b.dir)
				_gone[i] += _was[i].signed_angle_to(out, b.dir)
				_was[i] = out
				if _gone[i] >= RING_TURN:
					b.goal = Vector3.ZERO
					continue
				left = true
				# A point a little ahead on the ring: how far ahead sets the pace. The one that is
				# behind goes a bit faster, so they stay across from each other.
				var pace: float = RING_MPS * clampf(1.0 + (_gone[1 - i] - _gone[i]) * 0.8, 0.6, 1.4)
				var ahead: float = b.stop_m + 2.0 * clampf(pace / b.speed, 0.25, 0.8)
				go_near(i, _middle + out.normalized().rotated(b.dir, ahead / RING_M) * RING_M)
			if not left or _part_t > 22.0:
				for i: int in 2:
					body(i).goal = Vector3.ZERO
				_next_part()
		_:
			var off: float = 0.0
			for i: int in 2:
				off = maxf(off, turn_to(i, body(1 - i).global_position, 1.6, delta))
			# Face to face: one nods, then the other.
			match _part:
				2:
					if (off < 0.12 and _part_t > 0.8) or _part_t > 4.0:
						look(0).nod(_soft(0.9))
						_next_part()
				3:
					if _part_t > 0.55:
						look(1).nod(_soft(0.9))
						_next_part()
				4:
					return _part_t < 1.4
	return true


func _soft(strength: float) -> float:
	return 0.0 if Settings.reduced_motion else strength


func _sweep() -> bool:
	var rv: RobotVisual = look(0)
	# The closer look goes over the spot from side to side.
	rv.attend = _spot + body(0).global_basis.x * (0.55 * sin(_part_t * TAU / 1.7) if _part == 2 else 0.0)
	rv.act_work = _part == 1 or _part == 3
	# Looks; sweeps; looks closer, its scoop held up out of the way; sweeps again; is content.
	rv.salute = 0.0 if _part != 2 or Settings.reduced_motion else smoothstep(0.5, 1.0, _part_t) * (1.0 - smoothstep(1.7, 2.1, _part_t))
	if _part_t > [1.2, RobotVisual.SCOOP_S * 0.98, 2.3, RobotVisual.SCOOP_S * 0.98, 1.6][_part]:
		if _part == 4:
			return false
		_next_part()
		if _part == 4:
			rv.act_work = false
			rv.nod(_soft(0.8))
	return true


func _copy(delta: float) -> bool:
	var f: Node3D = stage.crew.focus
	var b: SphereBot = body(0)
	if f == null or f.global_position.distance_to(b.global_position) > COPY_M + 3.0 or t > 16.0 or t - _busy_t > 4.5:
		look(0).nod(0.6)
		return false
	look(0).attend = f.global_position + f.global_basis.y * BotLife.LOOK_UP_M
	# What he does now, for later.
	var front: Vector3 = -f.global_basis.z
	var by: float = _his.signed_angle_to(front, f.global_basis.y)
	_his = front
	_turned += by
	if absf(by) > 0.4 * delta:
		_busy_t = t
	var up: bool = f.has_method("hop_lift") and float(f.call("hop_lift")) > 0.05
	if up and not _up:
		_busy_t = t
	_late.append([t, _turned, up and not _up])
	_up = up
	# What he did a moment ago, now.
	while not _late.is_empty() and float(_late[0][0]) <= t - LATE_S:
		var did: Array = _late.pop_front()
		_want = did[1]
		if did[2] and _hop_t < 0.0:
			_hop_t = 0.0
			_hover = b.hover
	_mine += _my_front.signed_angle_to(b.heading, b.dir)
	_my_front = b.heading
	turn_by(0, _want - _mine, 2.6, delta)
	if _hop_t >= 0.0:
		_hop_t += delta
		var k: float = minf(_hop_t / HOP_S, 1.0)
		b.hover = _hover + HOP_M * 4.0 * k * (1.0 - k)
		look(0).salute = sin(k * PI)
		if k >= 1.0:
			_land()
			look(0).nod(0.5)
	return true


func _land() -> void:
	if _hover >= 0.0 and has_body(0):
		body(0).hover = _hover
	_hover = -1.0
	_hop_t = -1.0


func _nod_along(delta: float) -> bool:
	if not _song() or t > 24.0:
		return false
	var ready: bool = true
	for i: int in who.size():
		var other: int = (i + 1) % who.size()
		look(i).attend = _face(other)
		ready = turn_to(i, body(other).global_position, 1.5, delta) < 0.6 and ready
	if not ready and _part == 0 and _part_t < 3.5:
		return true
	var beat: int = _count()
	if _part == 0:
		_next_part()
		_beat = beat  # the first nod waits for the next beat
	if beat != _beat:
		_beat = beat
		_nods += 1
		for i: int in who.size():
			look(i).nod(lerpf(0.75, 1.15, temper(who[i], "brisk")))
	return _nods < NODS


func end() -> void:
	_land()
	for i: int in who.size():
		let_go(i)


func pause_s() -> float:
	return PAUSE_S * randf_range(1.0, 1.8)
