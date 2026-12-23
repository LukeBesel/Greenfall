extends Node3D
## The race of the Tidewell Regatta (fun_regatta.gd): five boats at their moorings, two buoys, a
## family of ducks. Everything is worked out on a flat chart, x along the shore and y out to sea in
## metres from the shore's middle, and laid on the round sea once a frame. Every race draws other
## speeds, and which mishap happens to whom and where.

signal happened(act: String, a: int, b: int)
signal won(k: int)

const Props := preload("res://planet/planets/tidewell/fun_regatta_props.gd")
const MailProps := preload("res://planet/planets/tidewell/mail_props.gd")
const WAKE := preload("res://planet/planets/tidewell/fun_regatta_wake.gdshader")
const BOATS: int = 5
const MOOR_M: float = 12.0      # from the shore's middle out to the moored boats
const MOOR_GAP_M: float = 4.3
const BUOY := Vector2(26.0, 38.0)
const ROUND_M: float = 3.7      # the innermost boat's way round a buoy
const LANE_M: float = 1.5
const LINE_M: float = 4.0       # so far before its mooring a boat has finished
const APART_M: float = 3.7
const PASS_TURN: float = 0.6    # boats that meet slide past each other, all on the same side
const TURN_RATE: float = 0.75
const GREET_S: float = 2.6      # bell, nods, then off
const SEE_M: float = 150.0      # farther than this nobody sees the robots move
const DUCKS: int = 5
const DUCK_MS: float = 1.15
const WAKE_SIZE := Vector2(8.0, 13.0)
## Seconds each mishap lasts.
const LAST_S: Dictionary = {"back": 15.0, "duck": 30.0, "tangle": 10.0, "plug": 11.0, "doors": 15.0, "tune": 7.0, "twice": 60.0}
const BUILD_US: int = 2000        # a frame's share of building a boat
const DOOR_REST: float = 0.16    # radians the wardrobe's doors hang open at rest
## What makes up for the mishaps only one boat can have (measured over many races).
const FAIR: Array[float] = [0.014, -0.006, 0.014, -0.002, -0.022]
const TUNE: Array[int] = [0, 2, 4, 7, 4, 2, 0]


class Racer:
	extends RefCounted
	var k: int = 0
	var node: Node3D
	var model: Node3D
	var robot: RobotVisual
	var wake: MeshInstance3D
	var foam: ShaderMaterial
	var path := PackedVector2Array()
	var along := PackedFloat32Array()
	var moor := Vector2.ZERO
	var pos := Vector2.ZERO
	var yaw: float = 0.0
	var s: float = 0.0
	var v: float = 0.0
	var pace: float = 1.0
	var luck: float = 0.0          # how far ahead of the rest it would like to be, as a share of the way
	var shove := Vector2.ZERO
	var aside := Vector2.ZERO      # off its way while tangled or going round twice
	var home: bool = true
	var done: bool = false
	var act: String = ""
	var act_t: float = 0.0
	var act_from := Vector2.ZERO
	var act_aside := Vector2.ZERO
	var act_n: int = 0
	var mate: Racer
	var turned: float = 0.0
	var sink: float = 0.0
	var bend: float = 0.0
	var run: float = 0.0
	var phase: float = 0.0

	func length() -> float:
		return along[along.size() - 1]

	func share() -> float:
		return s / length()

	func at(m: float) -> Vector2:
		var hi: int = clampi(along.bsearch(m), 1, along.size() - 1)
		return path[hi - 1].lerp(path[hi], clampf((m - along[hi - 1]) / maxf(along[hi] - along[hi - 1], 0.001), 0.0, 1.0))

	func way(m: float) -> Vector2:
		return (at(minf(m + 0.7, length())) - at(maxf(m - 0.7, 0.0))).normalized()


var fun: Node3D
var cfg: Dictionary = {}
var racers: Array[Racer] = []
var mode: String = "ready"       # ready, greet, race, home
var winner: int = -1
var plan: Array[Dictionary] = [] # {act, k, share}
var buoys: Array[Node3D] = []
var ducks: Array[Node3D] = []
var race_t: float = 0.0
var _at := Vector3.ZERO
var _along := Vector3.RIGHT
var _out := Vector3.FORWARD
var _size: float = 1.0
var _t: float = 0.0
var _rang: Array[bool] = [false, false]
var _duck_p := PackedVector2Array()
var _duck_yaw := PackedFloat32Array()
var _duck_to := Vector2.ZERO
var _duck_go: bool = false       # crossing now
var _line: Node3D
var _rng := RandomNumberGenerator.new()


## A wished-for sound, or the one the game has.
static func sound(wished: String, have: String, at: Vector3, pitch: float = 1.0, db: float = 0.0) -> void:
	Audio.play_at(wished if Audio.has_sound(wished) else have, at, pitch, db)


# --- The course -----------------------------------------------------------------------------------

## The way of the boat at mooring k: round the left buoy, round the right one and home. -1 and
## BOATS give the innermost and the outermost edge, for looking whether the sea is free.
static func course(k: int, size: float) -> PackedVector2Array:
	var moor := Vector2((clampi(k, 0, BOATS - 1) - (BOATS - 1) * 0.5) * MOOR_GAP_M, MOOR_M)
	var r: float = (ROUND_M + LANE_M * (BOATS - 1 - k)) * lerpf(size, 1.0, 0.5)
	var left := Vector2(-BUOY.x * size, MOOR_M + (BUOY.y - MOOR_M) * size)
	var right := Vector2(-left.x, left.y)
	var pts := PackedVector2Array()
	var a0: float = fposmod((moor - left).angle() - acos(r / moor.distance_to(left)), TAU)
	var a1: float = (moor - right).angle() + acos(r / moor.distance_to(right))
	_leg(pts, moor, left + Vector2.from_angle(a0) * r)
	_arc(pts, left, r, a0, PI * 0.5)
	_leg(pts, left + Vector2(0, r), right + Vector2(0, r))
	_arc(pts, right, r, PI * 0.5, a1)
	_leg(pts, right + Vector2.from_angle(a1) * r, moor)
	pts.append(moor)
	return pts


static func _leg(pts: PackedVector2Array, a: Vector2, b: Vector2) -> void:
	var n: int = maxi(2, int(a.distance_to(b) / 2.5))
	for i: int in n:
		pts.append(a.lerp(b, float(i) / n))


static func _arc(pts: PackedVector2Array, mid: Vector2, r: float, from: float, to: float) -> void:
	for i: int in 14:
		pts.append(mid + Vector2.from_angle(lerpf(from, to, i / 14.0)) * r)


func lay(at: Vector3, along: Vector3, out: Vector3, size: float) -> void:
	_rng.randomize()
	_at = at
	_along = along
	_out = out
	_size = size
	for s: float in [-1.0, 1.0]:
		var b: Node3D = MailProps.buoy(0 if s < 0.0 else 1, true, 1.15)
		add_child(b)
		buoys.append(b)
		_place(b, buoy_at(buoys.size() - 1), 0.0)
	for i: int in DUCKS:
		var d: MeshInstance3D = Props.duck(2.9 if i == 0 else 1.55)
		add_child(d)
		ducks.append(d)
		_duck_p.append(_duck_home() + Vector2(-1.3 * i, 0))
		_duck_yaw.append(0.0)
	_duck_to = _duck_home()
	_line = Props.washing_line()
	_line.visible = false
	add_child(_line)


func buoy_at(i: int) -> Vector2:
	return Vector2(BUOY.x * _size * (-1.0 if i == 0 else 1.0), MOOR_M + (BUOY.y - MOOR_M) * _size)


func _duck_home() -> Vector2:
	return Vector2(0, MOOR_M + 15.0 * _size)


## A boat and its robot, one step a frame.
func add_boat(k: int) -> void:
	var r := Racer.new()
	r.k = k
	r.node = Node3D.new()
	r.node.name = "Boat%d" % k
	var made: Array = Props.boat_plan(k)
	r.model = made[0]
	r.node.add_child(r.model)
	r.node.visible = false
	add_child(r.node)
	while true:
		await get_tree().process_frame
		if not is_inside_tree() or is_queued_for_deletion():
			return
		if not (made[1] as Props.Later).step(BUILD_US):
			break
	await get_tree().process_frame
	if not is_inside_tree() or is_queued_for_deletion():
		return
	Props.finish(made)
	r.phase = k * 1.7
	r.path = course(k, _size)
	r.along.append(0.0)
	for i: int in range(1, r.path.size()):
		r.along.append(r.along[i - 1] + r.path[i - 1].distance_to(r.path[i]))
	r.moor = r.path[0]
	r.pos = r.moor
	r.yaw = -PI * 0.5
	r.wake = MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = WAKE_SIZE
	sheet.center_offset = Vector3(0, 0, WAKE_SIZE.y * 0.3)
	r.wake.mesh = sheet
	r.foam = ShaderMaterial.new()
	r.foam.shader = WAKE
	r.foam.render_priority = 1  # the sea is see-through too: the foam goes on top of it
	r.foam.set_shader_parameter("size", WAKE_SIZE)
	r.wake.material_override = r.foam
	r.wake.position.y = 0.12
	r.wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.wake.visibility_range_end = 180.0
	r.node.add_child(r.wake)
	_set_down(r, 0.0)
	r.node.visible = true
	await get_tree().process_frame
	if not is_inside_tree() or is_queued_for_deletion():
		return
	r.robot = RobotVisual.new()
	r.robot.build(Props.CREW[k][0], Props.CREW[k][1])
	r.robot.position = Props.CREW[k][2]
	r.robot.rotation_degrees.y = Props.CREW[k][3]
	r.model.add_child(r.robot)
	if r.robot._ground != null:
		r.robot._ground.visible = false  # its lamp would light the sea through the floor
	if k == Props.HATTED and r.robot._head != null:
		var hat: Node3D = Props.paper_hat()
		hat.position = Vector3(0, 0.2, 0.02)
		r.robot._head.add_child(hat)
	racers.append(r)


# --- The race -------------------------------------------------------------------------------------

func ready_to_go() -> bool:
	return mode == "ready" and racers.size() == BOATS


## Lumi may still change his mind until the first boat is round the second buoy.
func may_choose() -> bool:
	return racers.size() == BOATS and (mode != "race" or not _rang[1])


func plan_ids() -> Array:
	return plan.map(func(e: Dictionary) -> String: return e["act"])


## Which mishap happens to whom, and how far round. "tangle" picks its two when it comes to it.
func go(acts: Array[String]) -> void:
	if not ready_to_go():
		return
	plan.clear()
	winner = -1
	race_t = 0.0
	_rang = [false, false]
	var free: Array[int] = [0, 1, 2, 3, 4]
	var luck: Array[float] = [0.045, 0.022, 0.0, -0.022, -0.045]
	for r: Racer in racers:
		r.luck = luck.pop_at(_rng.randi() % luck.size()) + FAIR[r.k]
		r.pace = _rng.randf_range(0.97, 1.03)
		r.s = 0.0
		r.done = false
		r.home = false
		r.act = ""
		r.mate = null
		r.robot.nod(1.0)
	var slots: Array[float] = [0.13, 0.35, 0.54, 0.7]
	var own: Dictionary = {"plug": 0, "doors": 4, "tune": 2}
	for act: String in acts:
		if own.has(act):
			free.erase(own[act])
	for act: String in acts:
		var share: float = slots.pop_at(_rng.randi() % slots.size()) if not slots.is_empty() else _rng.randf_range(0.2, 0.7)
		var k: int = -1
		if own.has(act):
			k = own[act]
		elif act != "tangle" and not free.is_empty():
			k = free.pop_at(_rng.randi() % free.size())
		elif act != "tangle":
			continue
		plan.append({"act": act, "k": k, "share": share + _rng.randf_range(-0.03, 0.03)})
	for e: Dictionary in plan:
		if e["act"] == "twice":
			e["share"] = _buoy_share(racers[e["k"]], _rng.randi() % 2)
		elif e["act"] == "duck":
			e["share"] = 0.5 + _rng.randf_range(-0.06, 0.06)
			var r: Racer = racers[e["k"]]
			_duck_to = _beside(r, float(e["share"]) * r.length() + 5.0, 5.5)
	mode = "greet"
	sound("tw_fun_regatta_start", "tidewell_bell", _spot(Vector2(0, MOOR_M)), 1.1, -6.0)


func greet(k: int) -> void:
	if k < racers.size():
		racers[k].robot.nod(1.2)


## The middle of a buoy's bend, as a share of the boat's way.
func _buoy_share(r: Racer, buoy: int) -> float:
	var best: int = 0
	var c: Vector2 = buoy_at(buoy)
	var mid: Vector2 = c + Vector2(-1.0 if buoy == 0 else 1.0, 0.0) * 6.0
	for i: int in r.path.size():
		if r.path[i].distance_squared_to(mid) < r.path[best].distance_squared_to(mid):
			best = i
	return r.along[best] / r.length()


## A place `m` metres from a boat's way, on the side of the course's middle (below 0: the other).
func _beside(r: Racer, s: float, m: float) -> Vector2:
	var p: Vector2 = r.at(s)
	var side: Vector2 = r.way(s).orthogonal()
	if side.dot(_duck_home() - p) < 0.0:
		side = -side
	return p + side * m


func _process(delta: float) -> void:
	if racers.is_empty() or not is_instance_valid(fun.lumi):
		return
	var dt: float = minf(delta, 0.1)
	_t += dt
	match mode:
		"greet":
			race_t += dt
			if race_t >= GREET_S:
				race_t = 0.0
				mode = "race"
		"race", "home":
			race_t += dt
			_sail(dt)
	var eye: Vector3 = fun.lumi.global_position
	var seen: bool = eye.distance_to(_at) < SEE_M
	for r: Racer in racers:
		_set_down(r, dt)
		if seen and r.robot != null:
			r.robot.attend = eye if r.home and eye.distance_to(r.node.global_position) < 24.0 else Vector3.ZERO
			r.robot.animate(0.0, r.act in ["plug", "tune", "doors"], dt)
	_swim(dt)
	if seen:
		_stretch_line()
		for i: int in buoys.size():
			_place(buoys[i], buoy_at(i), 0.0, sin(_t * 0.9 + i) * 0.06, sin(_t * 0.8 + i * 2.0) * 0.05)


func _sail(dt: float) -> void:
	var mean: float = 0.0
	var first: float = 0.0
	for r: Racer in racers:
		mean += r.share() / BOATS
		first = maxf(first, r.share())
	for e: Dictionary in plan.duplicate():
		if e["act"] == "tangle":
			if first >= float(e["share"]):
				_tangle(e)
		elif racers[e["k"]].share() >= float(e["share"]) and racers[e["k"]].act == "":
			plan.erase(e)
			_begin(racers[e["k"]], e["act"])
			happened.emit(e["act"], e["k"], -1)
	var all_home: bool = true
	for r: Racer in racers:
		if not r.home:
			_steer(r, mean, dt)
			all_home = all_home and r.home
	for i: int in 2:
		if not _rang[i] and racers.any(func(r: Racer) -> bool: return r.pos.distance_to(buoy_at(i)) < 11.0):
			_rang[i] = true
			sound("tw_fun_buoy_ring", "tidewell_bell", _spot(buoy_at(i)), 1.25, -7.0)
	_keep_apart(dt)
	if all_home:
		mode = "ready"
		plan.clear()


## The two boats nearest each other, of those with nothing else to do.
func _tangle(e: Dictionary) -> void:
	var a: Racer = null
	var b: Racer = null
	var best: float = 14.0
	for i: int in BOATS:
		for j: int in range(i + 1, BOATS):
			var p: Racer = racers[i]
			var q: Racer = racers[j]
			if p.act != "" or q.act != "" or p.done or q.done:
				continue
			var d: float = p.pos.distance_to(q.pos)
			if d < best:
				best = d
				a = p
				b = q
	if a == null:
		return  # nobody near enough yet
	plan.erase(e)
	_begin(a, "tangle")
	_begin(b, "tangle")
	a.mate = b
	b.mate = a
	happened.emit("tangle", a.k, b.k)


func _begin(r: Racer, act: String) -> void:
	r.act = act
	r.act_t = 0.0
	r.act_n = 0
	r.act_from = r.pos
	r.act_aside = r.aside
	r.turned = 0.0
	var at: Vector3 = r.node.global_position
	match act:
		"plug":
			sound("tw_fun_plug_out", "pop", at, 0.8, -2.0)
		"doors":
			sound("tw_fun_doors_open", "clunk", at, 0.8, -4.0)
			_swing(r, 1.32)
		"tangle":
			sound("tw_fun_boats_bump", "thunk", at, 0.8, -6.0)
			r.robot.nod(1.0)
		"back":
			sound("tw_fun_boat_creak", "groan", at, 1.4, -12.0)
		"duck":
			r.robot.nod(1.0)


func _end(r: Racer) -> void:
	if r.act == "doors":
		_swing(r, 0.0)
	r.act = ""
	r.mate = null
	r.robot.nod(0.8)


## The wardrobe's doors stand up into the wind like two sails (radians from flat).
func _swing(r: Racer, to: float) -> void:
	for side: float in [-1.0, 1.0]:
		var door: Node3D = r.model.get_node("DoorL" if side < 0.0 else "DoorR")
		door.create_tween().tween_property(door, "rotation:z", side * (to if to > 0.0 else DOOR_REST), 1.3).set_trans(Tween.TRANS_SINE)


func _steer(r: Racer, mean: float, dt: float) -> void:
	var base: float = r.length() / float(cfg["race_s"])
	var want: float = base * r.pace * (1.0 + 0.09 * sin(_t * 0.31 + r.phase) + 0.05 * sin(_t * 0.83 + r.phase * 2.1))
	if winner < 0:
		want *= 1.0 + clampf((mean + r.luck * smoothstep(0.0, 0.8, mean) - r.share()) * 2.6, -0.16, 0.34)  # nobody is left far behind
	else:
		want *= 1.2
	var aim: float = r.way(r.s).angle()
	var rate: float = TURN_RATE
	var off := Vector2.ZERO
	r.act_t += dt
	var over: bool = r.act != "" and r.act_t >= float(LAST_S[r.act])
	match r.act:
		"back":
			aim += PI
			want *= 0.9
		"duck":
			want = 0.0
			if not _duck_go and r.act_t > 1.2 and _duck_p[0].distance_to(_duck_to) < 1.5:
				_duck_go = true
				_duck_to = _beside(r, r.s + 4.6, -9.0)
				sound("tw_fun_duck_quack", "rubber_duck", _spot(_duck_p[0]), 1.3, -8.0)
			elif _duck_go and _duck_p[DUCKS - 1].distance_to(_duck_to) < 8.5:
				over = true
		"plug":
			want *= 0.4
			rate = 0.0
			r.yaw += dt * 0.95 * sin(PI * clampf(r.act_t / 11.0, 0.0, 1.0))
			if int(r.act_t / 0.55) > r.act_n:
				r.act_n += 1
				var side: Vector3 = r.node.global_basis.x * (1.2 if r.act_n % 2 else -1.2)
				Vfx.burst("puff", r.node.global_position + side + r.node.global_basis.y * 0.2, Color(0.88, 0.96, 1.0, 0.75), 0.9)
				if r.act_n % 3 == 1:
					sound("tw_fun_bath_bubble", "lake_lap", r.node.global_position, 1.1, -8.0)
		"doors":
			if r.act_t < 10.0:
				want *= 1.27
			else:
				want *= 0.55  # and then the wind has had enough
				if r.act_n == 0:
					r.act_n = 1
					_swing(r, 0.0)
					sound("tw_fun_doors_shut", "thunk", r.node.global_position, 0.9, -6.0)
		"tune":
			want *= 0.15
			if int(r.act_t / 0.8) > r.act_n and r.act_n < TUNE.size():
				sound("tw_fun_piano_note", "ding", r.node.global_position, pow(2.0, (TUNE[r.act_n] - 5) / 12.0), -4.0)
				r.robot.nod(0.45)
				r.act_n += 1
		"tangle":
			want *= 0.25
			var in_: float = smoothstep(0.0, 1.8, r.act_t)
			var mid: Vector2 = (r.at(r.s) + r.mate.at(r.mate.s)) * 0.5
			var first: bool = r.k < r.mate.k
			var ang: float = (r.act_from - r.mate.act_from).angle() if first else (r.mate.act_from - r.act_from).angle() + PI
			ang += 1.5 * sin(PI * clampf(r.act_t / 10.0, 0.0, 1.0))  # round each other and back again
			off = (mid + Vector2.from_angle(ang) * 1.95 - r.at(r.s)) * in_
			aim = ang + PI * 0.5
			if cos(angle_difference(r.yaw, aim)) < 0.0:
				aim += PI
			rate = 0.5
		"twice":
			# Once more round: the boat's own way waits meanwhile.
			var c: Vector2 = buoy_at(0 if r.share() < 0.5 else 1)
			var arm: Vector2 = r.at(r.s) - c
			r.turned = minf(r.turned + dt * r.v / arm.length(), TAU)
			var now: Vector2 = arm.rotated(-r.turned)
			off = now - arm + r.act_aside * exp(-r.act_t)
			aim = now.angle() - PI * 0.5
			rate = 1.6
			want *= 1.35
			over = r.turned >= TAU - 0.001
	if over:
		_end(r)
		if _duck_go:
			_duck_go = false
			_duck_to = _duck_home()
	if r.done:
		var left_m: float = r.length() - r.s
		want = clampf(left_m * 0.5, 0.25, want)
	# A boat pointing the wrong way first turns.
	var fits: float = cos(angle_difference(r.yaw, aim)) if rate > 0.0 else 1.0
	r.v = move_toward(r.v, want * clampf(0.25 + 0.75 * fits, 0.12, 1.0), dt * 1.1)
	if r.act != "twice":
		r.s = minf(r.s + r.v * dt, r.length())
	r.aside = r.aside.lerp(off, 1.0 - exp(-(3.0 if r.act == "tangle" else 0.6) * dt)) if r.act != "twice" and (off != Vector2.ZERO or r.aside.length() > 0.02) else off
	var was: Vector2 = r.pos
	r.pos = r.at(r.s) + r.aside + r.shove
	r.run += was.distance_to(r.pos)
	if r.done and r.length() - r.s < 1.2:
		aim = -PI * 0.5  # bow to the shore again
		if r.length() - r.s < 0.05 and (r.aside + r.shove).length() < 0.1 and absf(angle_difference(r.yaw, aim)) < 0.06:
			r.home = true
			r.v = 0.0
	var turn: float = clampf(angle_difference(r.yaw, aim) * 1.6, -rate, rate)
	r.yaw += turn * dt
	r.bend = lerpf(r.bend, turn if rate > 0.0 else 0.0, 1.0 - exp(-1.5 * dt))
	if not r.done and r.s >= r.length() - LINE_M:
		r.done = true
		if r.act != "":
			_end(r)
		r.robot.nod(1.3)
		if winner < 0:
			winner = r.k
			mode = "home"
			won.emit(r.k)


func _keep_apart(dt: float) -> void:
	for r: Racer in racers:
		r.shove = r.shove.move_toward(Vector2.ZERO, dt * (0.3 + 0.35 * r.shove.length()))
	for i: int in BOATS:
		for j: int in range(i + 1, BOATS):
			var a: Racer = racers[i]
			var b: Racer = racers[j]
			if a.mate == b:
				continue
			var gap: Vector2 = a.pos - b.pos
			var d: float = gap.length()
			if d >= APART_M:
				continue
			var push: Vector2 = (gap / d if d > 0.05 else Vector2.RIGHT).rotated(PASS_TURN) * minf((APART_M - d) * 2.4, 2.8) * dt
			if a.home:
				b.shove -= push * 2.0
			elif b.home:
				a.shove += push * 2.0
			else:
				a.shove += push
				b.shove -= push


# --- On the sea -----------------------------------------------------------------------------------

func _spot(p: Vector2) -> Vector3:
	return fun.sea_top(_at + _along * p.x + _out * p.y)


func _place(n: Node3D, p: Vector2, yaw: float, pitch: float = 0.0, roll: float = 0.0) -> void:
	var at: Vector3 = _spot(p)
	var fwd: Vector3 = _along * cos(yaw) + _out * sin(yaw)
	var up: Vector3 = at.normalized()
	n.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, fwd.slide(up).normalized()) * Basis.from_euler(Vector3(pitch, 0, roll)) * Basis.from_scale(n.scale), at)


func _set_down(r: Racer, dt: float) -> void:
	_place(r.node, r.pos, r.yaw)
	var fast: float = clampf(r.v / 3.2, 0.0, 1.0)
	var t: float = _t + r.phase
	var swell: float = sin(t * 1.1) * 0.05 + sin(t * 1.7 + 1.0) * 0.035
	var sink: float = 0.0
	if r.act == "plug":
		sink = 0.3 * smoothstep(0.0, 5.0, r.act_t) * smoothstep(11.0, 8.0, r.act_t)
	r.sink = lerpf(r.sink, sink, 1.0 - exp(-3.0 * dt))
	r.model.position.y = swell - r.sink + 0.05
	r.model.rotation = Vector3(sin(t * 1.3) * 0.03 + 0.03 * fast, 0, sin(t * 0.95) * 0.045 + r.bend * 0.09)
	# The wake lies behind the way it goes, which is not always behind its stern.
	r.wake.rotation.y = PI if r.act == "back" and cos(angle_difference(r.yaw, r.way(r.s).angle())) < 0.0 else 0.0
	r.foam.set_shader_parameter("fast", fast)
	r.foam.set_shader_parameter("bend", r.bend)
	r.foam.set_shader_parameter("run", r.run)
	if r.k == 2:
		var arm: Node3D = r.model.get_node("Arm")
		arm.rotation.z = sin(_t * 3.9) * 0.5
	elif r.k == 0:
		(r.model.get_node("Plug") as Node3D).rotation = Vector3(sin(t * 1.9) * 0.16, 0, sin(t * 1.4) * 0.2 + (0.9 * sin(_t * 5.0) * r.sink))


## The ducks swim in a row after their mother.
func _swim(dt: float) -> void:
	for i: int in ducks.size():
		var to: Vector2 = _duck_to + (Vector2(cos(_t * 0.12), sin(_t * 0.12)) * 3.0 if _duck_to == _duck_home() else Vector2.ZERO)
		var gap: float = 0.4
		if i > 0:
			to = _duck_p[i - 1]
			gap = 1.3 if i == 1 else 0.8
		var d: Vector2 = to - _duck_p[i]
		if d.length() > gap:
			var v: float = minf(DUCK_MS * (1.0 if i == 0 else 1.25), (d.length() - gap) * 1.5)
			_duck_p[i] += d.normalized() * v * dt
			_duck_yaw[i] = lerp_angle(_duck_yaw[i], d.angle(), 1.0 - exp(-3.0 * dt))
		_place(ducks[i], _duck_p[i], _duck_yaw[i], sin(_t * 2.1 + i) * 0.04, sin(_t * 1.6 + i * 2.0) * 0.05)


## The washing line the two tangled boats share.
func _stretch_line() -> void:
	var a: Racer = null
	for r: Racer in racers:
		if r.act == "tangle" and r.mate != null and r.k < r.mate.k and r.act_t > 1.3 and r.act_t < 8.2:
			a = r
	_line.visible = a != null
	if a == null:
		return
	var p: Vector3 = a.model.global_transform * Vector3(0, 1.75, 0.4)
	var q: Vector3 = a.mate.model.global_transform * Vector3(0, 1.75, 0.4)
	var way: Vector3 = q - p
	_line.global_transform = Transform3D(Basis.looking_at(way.normalized(), p.normalized()) * Basis.from_scale(Vector3(1, 1, way.length())), p)
