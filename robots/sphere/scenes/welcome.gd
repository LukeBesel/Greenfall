extends CrewScene
## Lumi is back at a base after a good while away: with the rocket, or on foot from far off. The free
## robots near him turn to him and wave one after another, a small ripple from the nearest outwards,
## each in its own time. A few come a couple of metres closer first and stop in a loose half circle.
## Robots at work only nod. Once per return (watch() keeps the book), then not for minutes.

const HOME_M: float = 42.0      # this near a base's middle he is there
const FAR_M: float = 150.0      # only a trip that took him this far from it counts
const GONE_S: float = 150.0     # and only one this long
const AGAIN_S: float = 420.0    # seconds between two welcomes, whatever he does
const OUT_S: float = 1.6        # time to climb out of the rocket
const FRESH_S: float = 45.0     # later than this he is simply there
const NODS_ONLY_S: float = 14.0 # nobody free by then: the robots at work nod to him instead

const NEAR_M: float = 15.0
const NOD_M: float = 20.0
const WAVERS: int = 5
const NODDERS: int = 3
const POLITE_M: float = 4.6     # nobody comes closer than this
const COME_M: float = 2.6       # nor further than this to meet him
const APART_M: float = 2.4
const HIS_WAY_M: float = 2.6    # half the width of the way ahead of him that stays free
const LONGEST_S: float = 14.0

var _wavers: int = 0            # the first so many of `who` are free and wave; the rest nod
var _see: PackedFloat32Array = []     # when each one notices him
var _wave_at: PackedFloat32Array = [] # when its wave began (-1: not yet)
var _come: Array[Vector3] = []        # where it goes to meet him (ZERO: stays)
var _done: Array[bool] = []
var _next_wave: float = 0.0


## The book: where he was last at home, how far and how long he has been off since.
static func watch(stage: CrewScenes) -> void:
	var crew: SphereCrew = stage.crew
	if crew.grid == null or crew.surface == null or crew.hubs.is_empty() or Loader.active:
		return
	var m: Dictionary = stage.memory.get_or_add("welcome", {"seen": -1.0, "far": {}, "back": -1.0, "last": -INF})
	if not crew.focus.is_visible_in_tree():
		if float(m["seen"]) < 0.0:
			m["seen"] = 0.0  # the first sight of this world is out of the rocket: he does arrive
		return
	var at: Vector3 = crew.surface.up_at(crew.focus.global_position)
	var here: int = -1
	var first: bool = float(m["seen"]) < 0.0  # a loaded game: where he stands he has been all along
	# base -> [when he was last there, has been far off since]; one not in it: not for a long while.
	var far: Dictionary = m["far"]
	for hub: int in crew.hubs:
		var d: float = at.angle_to(crew.grid.centers[hub]) * crew.surface.radius
		if d < HOME_M:
			here = hub
		elif first and d < FAR_M:
			far[hub] = [stage.clock, false]
		if d > FAR_M and far.has(hub):
			far[hub][1] = true
	if here >= 0:
		var was: Array = far.get(here, [-INF, true])
		if not first and bool(was[1]) and stage.clock - float(was[0]) > GONE_S and stage.clock - float(m["last"]) > AGAIN_S:
			m["back"] = stage.clock
		far[here] = [stage.clock, false]
	m["seen"] = stage.clock


func cast(near: Array[Dictionary], lumi: Vector3) -> Array[Dictionary]:
	var m: Dictionary = stage.memory.get("welcome", {})
	var since: float = stage.clock - float(m.get("back", -1.0))
	if float(m.get("back", -1.0)) < 0.0 or since < OUT_S or since > FRESH_S or not stage.crew.focus.is_visible_in_tree():
		return []
	var free: Array[Dictionary] = []
	var busy: Array[Dictionary] = []
	for u: Dictionary in near:
		var d: float = _dist(u, lumi)
		if CrewScenes.spare(u):
			if d < NEAR_M and ((u["bot"] as SphereBot).visual as RobotVisual).full_body:  # its far mesh has no arm
				free.append(u)
		elif d < NOD_M and is_instance_valid(u["bot"]) and str(u["mode"]) != "hello":
			busy.append(u)
	if free.size() < 2 and (since < NODS_ONLY_S or busy.size() < 2):
		return []
	var nearer: Callable = func(a: Dictionary, b: Dictionary) -> bool: return _dist(a, lumi) < _dist(b, lumi)
	free.sort_custom(nearer)
	busy.sort_custom(nearer)
	free.resize(mini(free.size(), WAVERS))
	busy.resize(mini(busy.size(), NODDERS))
	_wavers = free.size()
	free.append_array(busy)
	return free


static func _dist(u: Dictionary, lumi: Vector3) -> float:
	return (u["bot"] as Node3D).global_position.distance_to(lumi)


func begin() -> void:
	var m: Dictionary = stage.memory["welcome"]
	m["back"] = -1.0
	m["last"] = stage.clock
	var lumi: Vector3 = stage.crew.focus.global_position
	for i: int in who.size():
		# The nearest sees him first; a slow one takes a moment longer.
		var at: float = 0.2 + 0.32 * i + 0.5 * (1.0 - temper(who[i], "brisk"))
		_see.append(at if i < _wavers else at + 0.4)
		_wave_at.append(-1.0)
		_done.append(false)
		_come.append(_meeting_place(i, lumi) if i < _wavers else Vector3.ZERO)


## A point on the robot's own line to Lumi, so together they make a loose half circle. ZERO: it is
## near enough, not the kind to come, or the way there is his or somebody's.
func _meeting_place(i: int, lumi: Vector3) -> Vector3:
	var at: Vector3 = body(i).global_position
	var d: float = at.distance_to(lumi)
	var go: float = minf(COME_M, d - POLITE_M - 0.6 * temper(who[i], "calm"))
	if go < 1.0 or temper(who[i], "curious") < 0.3 or str(who[i]["role"]) == "skim":
		return Vector3.ZERO
	var p: Vector3 = at.move_toward(lumi, go)
	if _in_his_way(p) or not open_ground(who[i], p):
		return Vector3.ZERO
	for k: int in who.size():
		if k != i and (_come[k] if k < i and _come[k] != Vector3.ZERO else body(k).global_position).distance_to(p) < APART_M:
			return Vector3.ZERO
	return p


func _in_his_way(p: Vector3) -> bool:
	var f: Node3D = stage.crew.focus
	var l: Vector3 = f.global_transform.affine_inverse() * p
	return l.z < 0.0 and absf(l.x) < HIS_WAY_M


## Robots at work are in it too, for one nod: each one is let go by itself in step().
func holds(_u: Dictionary) -> bool:
	return true


func step(delta: float) -> bool:
	if not is_instance_valid(stage.crew.focus) or t > LONGEST_S:
		return false
	var lumi: Vector3 = stage.crew.focus.global_position + stage.crew.focus.global_basis.y * BotLife.LOOK_UP_M
	for i: int in who.size():
		if _done[i] or t < _see[i]:
			continue
		if i >= _wavers:
			_done[i] = true
			look(i).nod(0.0 if Settings.reduced_motion else 0.7)
		elif not CrewScenes.spare(who[i]) or body(i).global_position.distance_to(lumi) > NOD_M:
			_finish(i)  # work came, or he has walked on
		else:
			_welcome(i, lumi, delta)
	return _done.has(false)


func _welcome(i: int, lumi: Vector3, delta: float) -> void:
	var b: SphereBot = body(i)
	var rv: RobotVisual = look(i)
	var brisk: float = temper(who[i], "brisk")
	rv.mood = RobotVisual.MOOD_READY
	rv.attend = lumi
	show_badge(i, false)
	if _come[i] != Vector3.ZERO and _wave_at[i] < 0.0:
		if not b.has_goal() and t < _see[i] + 0.5:
			return  # a look first, then it comes
		if not b.has_goal() and b.global_position.distance_to(_come[i]) > 1.0 and t < _see[i] + 1.0:
			go_near(i, _come[i])
		if b.has_goal():
			# The last bit of the way is a crawl: it rolls out instead. And if he comes to it, it waits.
			if b.global_position.distance_to(_come[i]) > 0.8 and b.global_position.distance_to(lumi) > POLITE_M - 0.6 and t < _see[i] + 5.0:
				return
			b.goal = Vector3.ZERO
	var off: float = turn_to(i, lumi, lerpf(1.3, 2.1, brisk), delta)
	if _wave_at[i] < 0.0:
		if (off < 0.5 or t > _see[i] + 5.0) and t >= _next_wave:
			_wave_at[i] = t
			_next_wave = t + lerpf(0.6, 0.35, brisk)
		return
	var lively: bool = temper(who[i], "curious") > 0.4
	var k: float = (t - _wave_at[i]) / lerpf(2.7, 2.1, brisk)
	rv.salute = 0.0 if Settings.reduced_motion else _wave(k, lively, rv.type_id == "haulbug")
	if k >= 1.0:
		rv.nod(0.0 if Settings.reduced_motion else 0.6)
		_finish(i)


## The lift over one wave (k 0..1). A lively one holds its scoop up over its head and swings it twice;
## a shy one only lifts it in front of it. A Haul Bug, which has no scoop, opens and shuts its arms.
static func _wave(k: float, lively: bool, hauler: bool) -> float:
	var up: float = smoothstep(0.0, 0.2, k) * (1.0 - smoothstep(0.78, 1.0, k))
	var swing: float = 0.5 - 0.5 * cos(clampf((k - 0.24) / 0.5, 0.0, 1.0) * TAU * 2.0)
	if hauler:
		return up * (1.0 - 0.85 * swing)
	return up * (RobotVisual.SALUTE_HIGH - 0.7 * swing) if lively else up


func _finish(i: int) -> void:
	_done[i] = true
	let_go(i)


func end() -> void:
	for i: int in mini(_wavers, who.size()):
		if not _done[i]:
			_finish(i)


func pause_s() -> float:
	return 5.0  # the book in watch() counts the minutes
