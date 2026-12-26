extends Node3D
## One of Lumi's lanes (bowling.gd): drums to bowl over, or rings to slide a puck onto. He takes a
## ball from the rack, sets it on the rail and stands behind it: walking round the rail turns it,
## walking back pulls its spring, a chalk arrow on the boards shows where it will go and how hard,
## and E lets it roll. No clock anywhere. The machine at the end lifts what still stands, sweeps the
## rest into the pit and sets up again. Physics: bowling_sim.gd. Models: bowling_props.gd.
##
## keep (in the save): {throws, score, rolls: [per throw], left: [drum numbers] or [[x, z] or []],
## best, last: [score, rolls]}. A throw counts once everything has come to rest; what happens on
## the way there (flying off, loading) leaves the lane as it was before the throw.

signal rolled(points: int, clean: bool, cleared: bool)  # clean: from a full set; cleared: nothing left
signal round_over(score: int, best: bool)
signal spoiled

const Sim := preload("res://planet/planets/anvil/fun/bowling_sim.gd")
const Props := preload("res://planet/planets/anvil/fun/bowling_props.gd")
const RACK_AT := Vector3(-2.35, 0, -1.7)
const BENCH_AT := Vector3(2.4, 0, -1.5)
const WAKE_M: float = 34.0
const REST_Z: float = -0.06     # where the ball lies on the rail
const PULL_M: float = 0.5
const GO_Z: float = 0.62        # the rail's tip
const TIDY: float = 0.015       # how exactly the machine sets a drum down
const HAND_UP_M: float = 1.28
const LUMI_R: float = 0.42
const HEAR_S: float = 0.045     # between two clatters

enum Phase { READY, HELD, LOADED, ROLLING }

var cfg: Dictionary
var keep: Dictionary
var kind: String = "drums"
var lumi: Patch
var phase: int = Phase.READY
var tidying: bool = false  # the machine is at work: he may fetch and aim, not let go
var aim: float = 0.0   # radians, + toward +x
var pull: float = 0.0  # 0 slow .. 1 fast
var sim: Sim

var _deep: float = 1.0
var _rng := RandomNumberGenerator.new()
var _mm: MultiMesh
var _places: Array[Transform3D] = []
var _ball: MeshInstance3D      # the one in play
var _ball_body: Sim.Body
var _spent: MeshInstance3D     # the last one, on its way into the pit
var _ball_turn := Basis()
var _waiting: Array[MeshInstance3D] = []
var _rail: Node3D
var _carriage: Node3D
var _spring: MeshInstance3D
var _arrow: MeshInstance3D
var _plate: Node3D
var _bar: Node3D
var _flaps: Array[Dictionary] = []  # {node, label, text}
var _names: Label3D
var _scores: Label3D
var _notch: int = 0
var _heard: float = 0.0
var _late: float = 0.0  # seconds a finished throw is left to look at
var _move: Tween
var _swept: float = -INF


## deep: how far down the legs must reach. p_keep is the lane's own part of the save.
func setup(p_cfg: Dictionary, p_keep: Dictionary, p_deep: float) -> void:
	cfg = p_cfg
	keep = p_keep
	kind = str(cfg["id"])
	_deep = p_deep
	_rng.randomize()
	_fill_keep()


func _fill_keep() -> void:
	for key: String in ["throws", "score", "best"]:
		keep[key] = int(keep.get(key, 0))
	if not keep.get("rolls") is Array:
		keep["rolls"] = []
	if not keep.get("left") is Array or (kind == "drums" and (keep["left"] as Array).is_empty()):
		keep["left"] = _full()


func _full() -> Array:
	return range(10) if kind == "drums" else []


func throws_of() -> int:
	return int(cfg["throws"])


func _from() -> float:
	return float(cfg["first"]) - 0.75 if kind == "drums" else float(cfg["middle"]) - 1.95


func _end() -> float:
	return float(cfg["sim"]["end"])


# --- Building it ------------------------------------------------------------------------------------

## Builds the lane a piece a frame. Await it; false when it was freed on the way.
func build() -> bool:
	var steps: Array[Callable] = [
		func() -> void: add_child(Props.lane(kind, cfg, _deep)),
		_build_machine, _build_rail, _build_rack, _build_board, _build_walls,
	]
	for step: Callable in steps:
		step.call()
		await get_tree().process_frame
		if not is_inside_tree():
			return false
	_set_up()
	_show_pieces()
	_write_board(false)
	return true


func _build_machine() -> void:
	add_child(Props.machine(_from(), _end()))
	_plate = Props.plate(_from(), _end())
	_plate.position.y = Props.PLATE_UP
	add_child(_plate)
	_bar = Props.bar()
	_bar.position = Vector3(0, 2.1, _from() + 0.3)
	add_child(_bar)
	var pieces := MultiMeshInstance3D.new()
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = Props.drum() if kind == "drums" else Props.puck()
	_mm.instance_count = 10 if kind == "drums" else throws_of()
	_mm.custom_aabb = AABB(Vector3(-2.6, -0.5, -1.0), Vector3(5.2, 4.0, 16.0))
	pieces.multimesh = _mm
	pieces.visibility_range_end = 110.0
	add_child(pieces)
	_places.resize(_mm.instance_count)
	_lamp(Vector3(0, 1.85, _from() + 0.9), 1.1)
	_lamp(Props.LAMP_AT - Vector3(-0.2, 0.2, 0.3), 1.5)


func _lamp(at: Vector3, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color(1.0, 0.8, 0.55)
	lamp.light_energy = energy
	lamp.omni_range = 5.5
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 60.0
	lamp.distance_fade_length = 20.0
	add_child(lamp)


func _build_rail() -> void:
	_rail = Props.rail()
	add_child(_rail)
	_carriage = Props.carriage()
	_rail.add_child(_carriage)
	_spring = Props.spring()
	_rail.add_child(_spring)
	_arrow = Props.arrow()
	_arrow.visible = false
	add_child(_arrow)
	_pull_to(0.0)


func _build_rack() -> void:
	var rack: Node3D = Props.rack(kind)
	rack.name = "Rack"
	add_child(rack)
	rack.position = RACK_AT
	var seat: Node3D = Props.bench()
	add_child(seat)
	seat.position = BENCH_AT
	var mesh: Mesh = Props.ball() if kind == "drums" else _mm.mesh
	for k: int in throws_of():
		var one := MeshInstance3D.new()
		one.mesh = mesh
		one.visibility_range_end = 90.0
		one.position = Props.rest_at(kind, k)
		one.rotation = Vector3(k * 1.3, k * 2.1, 0) if kind == "drums" else Vector3(0, k * 1.1, 0)
		rack.add_child(one)
		_waiting.append(one)
	_ball = MeshInstance3D.new()
	_ball.mesh = mesh
	_ball.visible = false
	add_child(_ball)
	_spent = _ball.duplicate() as MeshInstance3D
	add_child(_spent)
	_show_rack()


func _build_board() -> void:
	var board: Node3D = Props.board()
	board.position = Vector3(0, 0.5, _end() + 1.45)
	board.rotation.y = PI
	add_child(board)
	for k: int in 3:
		_add_flap(board, Vector2(0.6, 0.6), Vector3(-1.35 + (k - 1) * 0.66, 4.64, 0.13), 0.0062)
	for k: int in 2:
		_add_flap(board, Vector2(0.78, 0.92), Vector3(-1.35 + (k - 0.5) * 0.84, 3.98, 0.13), 0.0098)
	_names = _chalk(board, Vector3(-0.12, 4.68, 0.07), HORIZONTAL_ALIGNMENT_LEFT, 0.0042)
	_scores = _chalk(board, Vector3(2.38, 4.68, 0.07), HORIZONTAL_ALIGNMENT_RIGHT, 0.0042)
	var sign_: Label3D = _chalk(board, Vector3(0, 5.2, 0.06), HORIZONTAL_ALIGNMENT_CENTER, 0.0042)
	sign_.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sign_.modulate = Color(0.95, 0.89, 0.74)
	sign_.text = tr(str(cfg["sign"]["name"]))
	_fit(sign_, 3.3, 64)


func _chalk(board: Node3D, at: Vector3, side: int, pixel: float) -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.font()
	l.font_size = 64
	l.pixel_size = pixel
	l.outline_size = 0
	l.modulate = Color(0.93, 0.93, 0.86)
	l.shaded = false
	l.double_sided = false
	l.horizontal_alignment = side as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.line_spacing = 14.0
	l.position = at
	l.visibility_range_end = 70.0
	board.add_child(l)
	return l


## A long name in another language is set smaller, never past the edge.
static func _fit(l: Label3D, wide_m: float, size: int) -> void:
	var widest: float = 1.0
	for line: String in l.text.split("\n"):
		widest = maxf(widest, l.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	l.font_size = clampi(floori(size * minf(1.0, wide_m / (widest * l.pixel_size))), 16, size)


func _add_flap(board: Node3D, size: Vector2, at: Vector3, pixel: float) -> void:
	var node: MeshInstance3D = Props.flap(size)
	board.add_child(node)
	node.position = at
	var l: Label3D = _chalk(node, Vector3(0, -size.y * 0.5, 0.022), HORIZONTAL_ALIGNMENT_CENTER, pixel)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.font_size = 96
	_flaps.append({"node": node, "label": l, "text": ""})


## What Lumi stands on and what stops him. One flat floor over boards, gutters and beams, so that
## there is no edge to hang on; the way up is the ramp behind (a side is a small hop).
func _build_walls() -> void:
	var floor_ := StaticBody3D.new()
	floor_.collision_layer = PhysLayers.WORLD
	floor_.collision_mask = 0
	add_child(floor_)
	var z0: float = Props.BACK_Z
	_box(floor_, Vector3(Props.WIDE * 2.0, 0.7, Props.LINE_Z - z0), Vector3(0, -0.35, (Props.LINE_Z + z0) * 0.5))
	var end: float = _end() + 1.25
	_box(floor_, Vector3(Props.EDGE * 2.0 + 0.36, 0.7, end - Props.LINE_Z), Vector3(0, -0.35, (Props.LINE_Z + end) * 0.5))
	var ramp := CollisionShape3D.new()
	var wedge := BoxShape3D.new()
	wedge.size = Vector3(3.8, 0.3, Props.RAMP_M + 0.35)
	ramp.shape = wedge
	var slope: float = atan2(0.62, Props.RAMP_M)
	ramp.transform = Transform3D(Basis(Vector3.RIGHT, -slope), Vector3(0, 0, z0)) * Transform3D(Basis(), Vector3(0, -0.155, -(Props.RAMP_M + 0.35) * 0.5))
	floor_.add_child(ramp)
	var solid := StaticBody3D.new()
	solid.collision_layer = PhysLayers.PROP
	solid.collision_mask = 0
	add_child(solid)
	_box(solid, Vector3(0.7, 1.0, 2.5), RACK_AT + Vector3(0, 0.5, 0))
	_box(solid, Vector3(0.5, 0.75, 2.3), BENCH_AT + Vector3(0, 0.375, 0))
	_box(solid, Vector3(0.6, 0.8, 0.6), Vector3(0, 0.4, 0))
	_box(solid, Vector3(0.12, 2.6, 0.12), Vector3(Props.LAMP_AT.x - 0.5, 1.3, Props.LAMP_AT.z))
	for s: float in [-1.0, 1.0]:
		for z: float in [_from(), _end() - 0.1]:
			_box(solid, Vector3(0.2, 3.0, 0.2), Vector3(s * (Props.EDGE + 0.32), 1.2, z))
	_box(solid, Vector3(Props.EDGE * 2.0 + 0.4, 2.2, 1.4), Vector3(0, 0.6, _end() + 0.72))


static func _box(body: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.position = at
	body.add_child(c)


# --- What Lumi does with E --------------------------------------------------------------------------

func _him() -> Vector3:
	return to_local(lumi.global_position)


## Balls still to throw in this round.
func balls_left() -> int:
	return throws_of() - int(keep["throws"])


## Not with a bale in his arms: he would put the ball back at once.
func can_take() -> bool:
	return phase == Phase.READY and balls_left() > 0 and (lumi == null or lumi.carried.is_empty())


func take() -> void:
	if not can_take():
		return
	if int(keep["throws"]) == 0:
		keep["score"] = 0
		keep["rolls"] = []
		_write_board(true)
	phase = Phase.HELD
	_show_rack()
	_ball.visible = true
	_ball.reparent(lumi, false)
	_ball.transform = Transform3D(Basis(), Vector3(0, HAND_UP_M + (0.33 if kind == "drums" else 0.0), 0))
	Audio.play("pop", 0.7, -4.0)


func can_set() -> bool:
	return phase == Phase.HELD


func set_down() -> void:
	if not can_set():
		return
	phase = Phase.LOADED
	_ball.reparent(_rail, false)
	_ball_turn = Basis()
	_follow_aim(1.0)
	_arrow.visible = true
	Audio.play("thunk", 0.8, -3.0)


## Behind the rail, where the push would go down the lane.
func can_go() -> bool:
	return phase == Phase.LOADED and not tidying and not _disturbed() and _him().z < -0.35


func go() -> void:
	if not can_go():
		return
	phase = Phase.ROLLING
	_arrow.visible = false
	_ball.reparent(self, false)
	var way := Vector2(sin(aim), cos(aim))
	_ball_body = sim.add("ball" if kind == "drums" else "puck", way * GO_Z, int(keep["throws"]))
	_ball_body.vel = way * speed_of(pull)
	_late = 0.0
	sim.start()
	var snap: Tween = create_tween()
	snap.tween_method(_pull_to, pull, 0.0, 0.09)
	Audio.play("clunk", 0.75, -1.0)
	var rolls: String = "an_fun_lane_roll" if kind == "drums" else "an_fun_lane_slide"
	if Audio.has_sound(rolls):
		Audio.play_at(rolls, global_position, 1.0, -3.0)
	else:
		Audio.play_at("thud" if kind == "drums" else "whoosh", global_position, 0.7, -4.0)


## How fast the spring sends it off. A puck's pull is measured in how far it slides.
func speed_of(p: float) -> float:
	var c: Dictionary = cfg["pull"]
	if kind == "drums":
		return lerpf(float(c["slow"]), float(c["fast"]), p)
	return sqrt(2.0 * float(cfg["sim"]["puck"]["drag"]) * lerpf(float(c["short"]), float(c["long"]), p))


## He put it back: the ball is on the rack again and the throw is still his.
func put_back() -> void:
	if phase != Phase.HELD and phase != Phase.LOADED:
		return
	phase = Phase.READY
	_arrow.visible = false
	_pull_to(0.0)
	_hide_ball()
	_show_rack()


func _hide_ball() -> void:
	_ball.visible = false
	if _ball.get_parent() != self:
		_ball.reparent(self, false)
	_ball_body = null


func _exit_tree() -> void:
	if is_instance_valid(_ball) and _ball.get_parent() == lumi:
		_ball.queue_free()


# --- Every frame while he is here -------------------------------------------------------------------

func wake() -> void:
	set_process(true)


func _process(delta: float) -> void:
	if lumi == null or sim == null:
		return
	var him: Vector3 = _him()
	if phase == Phase.READY and him.length() > WAKE_M and (tidying or sim.over and not _disturbed()):
		set_process(false)
		return
	_heard = maxf(0.0, _heard - delta)
	match phase:
		Phase.HELD:
			if not lumi.carried.is_empty() or him.length() > WAKE_M:
				put_back()  # his hands are full, or he has wandered off with it
		Phase.LOADED:
			_follow_aim(1.0 - exp(-11.0 * delta))
			if him.length() > WAKE_M:
				put_back()
	if (phase == Phase.LOADED or phase == Phase.ROLLING) and him.z < 0.0 and him.length() < 6.0:
		_watch_the_lane(delta)
	if tidying:
		return
	_mind_lumi(him)
	if not sim.over:
		sim.advance(delta)
		_turn_ball(delta)
		_show_pieces()
		_clatter()
	elif phase == Phase.ROLLING:
		_late += delta
		if _late > 0.5:
			_count()
	elif _disturbed() and not _in_the_way(him):
		_tidy()


## He walks backwards to pull the spring. Once he stands he turns round to where the ball will go, or goes.
func _watch_the_lane(delta: float) -> void:
	var up: Vector3 = lumi.up()
	if lumi.sphere_motor == null or lumi.velocity.slide(up).length() > 0.4:
		return
	var ahead: Vector3 = (global_basis * Vector3(sin(aim), 0, cos(aim))).slide(up).normalized()
	var now: Vector3 = lumi.sphere_motor.fwd
	lumi.sphere_motor.fwd = now.rotated(up, now.signed_angle_to(ahead, up) * (1.0 - exp(-7.0 * delta)))  # the walk keeps his heading


## Lumi among the drums knocks them about like anything else, but it does not count.
func _mind_lumi(him: Vector3) -> void:
	if absf(him.x) > Props.EDGE + LUMI_R or him.z < Props.LINE_Z or him.z > _end() + 0.4 or him.y > 1.2 or him.y < -0.5:
		sim.guest = {}
		return
	var going: Vector3 = global_basis.inverse() * lumi.velocity
	sim.guest = {"at": Vector2(him.x, him.z), "vel": Vector2(going.x, going.z), "r": LUMI_R}
	if sim.over and phase != Phase.ROLLING and Vector2(going.x, going.z).length() > 0.1 and _near_piece(him):
		sim.start()


func _near_piece(him: Vector3) -> bool:
	return sim.bodies.any(func(b: Sim.Body) -> bool: return not b.out and b.middle().distance_to(Vector2(him.x, him.z)) < 1.5)


func _in_the_way(him: Vector3) -> bool:
	return absf(him.x) < Props.EDGE + 0.9 and him.z > (_from() - 1.0 if kind == "drums" else 0.8) and him.z < _end() + 0.5 and him.y < 2.6


func _disturbed() -> bool:
	return sim.bodies.any(func(b: Sim.Body) -> bool: return b.moved)


## The rail turns with him (much less than he walks), and its spring follows him back.
func _follow_aim(k: float) -> void:
	var him: Vector3 = _him()
	if him.z < -0.2:
		var turn: Dictionary = cfg["turn"]
		var walked: float = clampf(rad_to_deg(atan2(him.x, -him.z)) / float(turn["walk_deg"]), -1.0, 1.0)
		var c: Dictionary = cfg["pull"]
		var back: float = clampf(inverse_lerp(float(c["near"]), float(c["far"]), Vector2(him.x, him.z).length()), 0.0, 1.0)
		aim = lerpf(aim, -walked * deg_to_rad(float(turn["aim_deg"])), k)
		pull = lerpf(pull, back, k)
	_rail.rotation.y = aim
	_pull_to(pull)
	_ball.transform = Transform3D(_ball_turn, Vector3(0, 0.36 if kind == "drums" else 0.17, REST_Z - pull * PULL_M))
	_arrow.position = Vector3(sin(aim), 0, cos(aim)) * (GO_Z + 0.15) + Vector3(0, 0.022, 0)
	_arrow.rotation.y = aim
	_arrow.scale = Vector3(0.8 + 0.5 * pull, 1, 1.5 + 3.4 * pull)
	var notch: int = roundi(pull * 8.0)
	if notch != _notch:
		_notch = notch
		Audio.play("tick", 0.8 + notch * 0.05, -14.0)


func _pull_to(p: float) -> void:
	_carriage.position.z = -p * PULL_M
	var from: float = -0.99
	_spring.position.z = from
	_spring.scale.z = maxf(0.05, -0.46 - p * PULL_M * 0.9 - from)


func _turn_ball(delta: float) -> void:
	if _ball_body == null:
		return
	var b: Sim.Body = _ball_body
	_ball.visible = not b.out
	var v := Vector3(b.vel.x, 0, b.vel.y)
	if kind == "drums":
		if v.length() > 0.01:
			_ball_turn = Basis(Vector3.UP.cross(v.normalized()), v.length() * delta / b.r) * _ball_turn
	else:
		_ball_turn = Basis(Vector3.UP, v.length() * delta * 0.5) * _ball_turn
	_ball.transform = Transform3D(_ball_turn.orthonormalized(), Vector3(b.pos.x, (b.r if kind == "drums" else 0.0) - (0.14 if b.gutter != 0.0 else 0.0), b.pos.y))


func _clatter() -> void:
	for knock: Array in sim.knocks:
		if _heard > 0.0:
			break
		var hard: float = clampf(float(knock[1]) / 5.0, 0.0, 1.0)
		var at: Vector3 = to_global(Vector3((knock[2] as Vector2).x, 0.3, (knock[2] as Vector2).y))
		var db: float = lerpf(-15.0, -1.0, sqrt(hard))
		match str(knock[0]):
			"hit":
				_ring_out("an_fun_drum_hit", "clunk", at, 0.62, db + 1.0)
			"drum", "guest":
				_ring_out("an_fun_drum_clank", "clunk", at, _rng.randf_range(0.85, 1.35), db - 2.0)
			"fall":
				_ring_out("an_fun_drum_fall", "thunk", at, _rng.randf_range(0.65, 0.95), -8.0)
			"puck":
				_ring_out("an_fun_puck_clack", "click", at, 0.7, db)
			"gutter":
				_ring_out("an_fun_gutter", "groan" if kind == "drums" else "thunk", at, 0.8, -9.0)
			"stop":
				_ring_out("an_fun_pit", "thud", at, 0.75, db)
		_heard = HEAR_S
	sim.knocks.clear()


static func _ring_out(own: String, plain: String, at: Vector3, pitch: float, db: float) -> void:
	Audio.play_at(own if Audio.has_sound(own) else plain, at, pitch if not Audio.has_sound(own) else lerpf(pitch, 1.0, 0.6), db)


# --- What it was worth ------------------------------------------------------------------------------

func _count() -> void:
	if sim.touched:
		phase = Phase.READY  # the ball goes back to the rack: the throw is his again
		spoiled.emit()
		_tidy()
		return
	keep["throws"] = int(keep["throws"]) + 1
	var points: int = 0
	var clean: bool = true
	var cleared: bool = false
	if kind == "drums":
		var stood: int = (keep["left"] as Array).size()
		clean = stood == 10
		points = sim.fallen()
		var left: Array = []
		for b: Sim.Body in sim.of_kind("drum"):
			if not b.down():
				left.append(b.index)
		cleared = left.is_empty()
		keep["left"] = _full() if cleared or balls_left() == 0 else left
		(keep["rolls"] as Array).append(points)
		keep["score"] = int(keep["score"]) + points
	else:
		var lying: Array = []
		lying.resize(int(keep["throws"]))
		lying.fill([])
		var rolls: Array = []
		rolls.resize(int(keep["throws"]))
		rolls.fill(0)
		for b: Sim.Body in sim.bodies:
			if not b.out:
				lying[b.index] = [b.pos.x, b.pos.y]
				rolls[b.index] = Sim.ring_points(b.pos, Vector2(0, float(cfg["middle"])), cfg["rings"])
			b.moved = false
		points = int(rolls.back())
		cleared = points == int(cfg["rings"][0][1])
		keep["left"] = lying
		keep["rolls"] = rolls
		keep["score"] = 0
		for one: int in rolls:
			keep["score"] = int(keep["score"]) + one
	var done: bool = balls_left() == 0
	var score: int = int(keep["score"])
	var best: bool = done and score > int(keep["best"])
	if done:
		keep["throws"] = 0
		keep["left"] = _full()
		if best:
			keep["best"] = score
	phase = Phase.READY
	rolled.emit(points, clean, cleared)
	_write_board(true)
	if done:
		round_over.emit(score, best)
	if kind == "drums" or done:
		_tidy(0.4 if kind == "drums" else 2.2)
	else:
		_hide_ball()  # from here on it is one of the pucks lying there
		_set_up()
		_show_pieces()
		_show_rack()


# --- The machine ------------------------------------------------------------------------------------

## The set as the save has it, at rest.
func _set_up() -> void:
	sim = Sim.new(cfg["sim"])
	_ball_body = null
	if kind == "drums":
		var spots: Array[Vector2] = Sim.triangle(float(cfg["first"]), float(cfg["gap"]))
		for v: Variant in keep["left"]:
			var off := Vector2(_rng.randf_range(-TIDY, TIDY), _rng.randf_range(-TIDY, TIDY))
			sim.add("drum", spots[int(v)] + off, int(v))
	else:
		for k: int in (keep["left"] as Array).size():
			var at: Array = keep["left"][k]
			if at.size() == 2:
				sim.add("puck", Vector2(float(at[0]), float(at[1])), k)


## Lifts what stands, sweeps the rest into the pit, sets the next ones down. Lumi can go and fetch
## his ball meanwhile; it waits only while he stands underneath.
func _tidy(wait_s: float = 0.0) -> void:
	tidying = true
	var old: Array[Sim.Body] = sim.bodies.duplicate()
	var ball: Sim.Body = _ball_body
	if ball != null:
		_spent.transform = _ball.transform
		_spent.visible = _ball.visible
		_hide_ball()
	_show_rack()
	var held: Dictionary = {}  # lifted out of the way: index -> its transform
	for b: Sim.Body in old:
		if kind == "drums" and b != ball and not b.down() and float(b.index) in _floats(keep["left"]):
			held[b.index] = _place_of(b)
	var down_y: float = 0.86 if kind == "drums" else 0.32
	_swept = -INF
	if _move:
		_move.kill()
	_move = create_tween()
	_move.tween_interval(maxf(wait_s, 0.01))
	_move.tween_callback(_wait_for_lumi)
	if not held.is_empty():
		_move.tween_callback(Audio.play_at.bind("hydraulic", to_global(Vector3(0, 1, _from())), 0.9, -8.0))
		_move.tween_property(_plate, "position:y", down_y, 0.55).set_trans(Tween.TRANS_SINE)
		_move.tween_callback(Audio.play_at.bind("clunk", to_global(Vector3(0, 1, _from())), 0.8, -8.0))
		_move.tween_method(_lift.bind(held, down_y), down_y, Props.PLATE_UP, 0.6).set_trans(Tween.TRANS_SINE)
	_move.tween_property(_bar, "position", Vector3(0, 0, _start_of_sweep()), 0.4).set_trans(Tween.TRANS_SINE)
	_move.tween_callback(Audio.play_at.bind("servo", to_global(Vector3(0, 0, _from())), 0.6, -8.0))
	_move.tween_method(_sweep.bind(old, held, ball), _start_of_sweep(), _end() + 0.35, 1.3).set_trans(Tween.TRANS_SINE)
	_move.tween_callback(_swept_out)
	_move.tween_property(_bar, "position", Vector3(0, 2.1, _end() - 0.6), 0.3)
	_move.tween_property(_bar, "position", Vector3(0, 2.1, _from() + 0.3), 0.6).set_trans(Tween.TRANS_SINE)
	if kind == "drums":
		_move.tween_callback(Audio.play_at.bind("hydraulic", to_global(Vector3(0, 1, _from())), 0.8, -8.0))
		_move.tween_method(_lower.bind(down_y), Props.PLATE_UP, down_y, 0.7).set_trans(Tween.TRANS_SINE)
		_move.tween_callback(Audio.play_at.bind("thunk", to_global(Vector3(0, 0, _from())), 0.7, -7.0))
		_move.tween_property(_plate, "position:y", Props.PLATE_UP, 0.6).set_trans(Tween.TRANS_SINE)
	elif not (keep["left"] as Array).is_empty():
		_move.tween_method(_slide_back, 1.0, 0.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_move.tween_callback(_tidied)


static func _floats(list: Array) -> Array:
	return list.map(func(v: Variant) -> float: return float(v))


func _start_of_sweep() -> float:
	return _from() - 0.5 if kind == "drums" else 0.9


## The machine is polite: nothing moves while he stands in it.
func _wait_for_lumi() -> void:
	if lumi == null or not _in_the_way(_him()):
		return
	_move.pause()
	while is_inside_tree() and lumi != null and _in_the_way(_him()):
		await get_tree().create_timer(0.3).timeout
	if is_inside_tree() and _move and _move.is_valid():
		_move.play()


func _lift(y: float, held: Dictionary, from: float) -> void:
	_plate.position.y = y
	for index: int in held:
		_put(index, (held[index] as Transform3D).translated(Vector3(0, y - from, 0)))


func _sweep(z: float, old: Array[Sim.Body], held: Dictionary, ball: Sim.Body) -> void:
	_bar.position.z = z
	for b: Sim.Body in old:
		if held.has(b.index) and b != ball:
			continue
		var from: float = minf(b.pos.y, b.pos.y + b.way.y * b.reach()) - b.r
		var push: float = maxf(0.0, z + 0.06 - from)
		var gone: bool = b.out or b.middle().y + push > _end() + 0.3
		if b == ball:
			_spent.visible = _spent.visible and not gone
			_spent.position.z = b.pos.y + push
			if kind == "drums" and z > _swept and push > 0.0 and _swept > -INF:
				_spent.basis = Basis(Vector3.RIGHT, (z - _swept) / b.r) * _spent.basis
		else:
			_put(b.index, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -0.3, _end())) if gone else _place_of(b).translated(Vector3(0, 0, push)))
	_swept = z


func _swept_out() -> void:
	Audio.play_at("impact", to_global(Vector3(0, 0, _end())), 1.2, -10.0)
	_spent.visible = false
	_set_up()
	if kind == "drums":
		_lower(Props.PLATE_UP, 0.86)
	else:
		_slide_back(1.0)


func _lower(y: float, on_ground: float) -> void:
	_plate.position.y = y
	_show_pieces(y - on_ground)


## Pucks he shoved with his feet come back out of the pit to where they lay.
func _slide_back(k: float) -> void:
	for b: Sim.Body in sim.bodies:
		_put(b.index, _place_of(b).translated(Vector3(0, 0, (_end() + 0.35 - b.pos.y) * k)))


func _tidied() -> void:
	tidying = false
	_show_pieces()


# --- Looks ------------------------------------------------------------------------------------------

func _put(index: int, at: Transform3D) -> void:
	if _places[index] != at:
		_places[index] = at
		_mm.set_instance_transform(index, at)


func _show_pieces(up_m: float = 0.0) -> void:
	var there: Dictionary = {}
	for b: Sim.Body in sim.bodies:
		if b == _ball_body or b.out:
			continue
		there[b.index] = true
		_put(b.index, _place_of(b).translated(Vector3(0, up_m, 0)))
	for k: int in _mm.instance_count:
		if not there.has(k):
			_put(k, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -0.3, _end())))


## Where a body is drawn: standing, rocking, going over about its lower edge, lying on its side.
static func _place_of(b: Sim.Body) -> Transform3D:
	if b.kind == "puck":
		return Transform3D(Basis(Vector3.UP, b.index * 1.4), Vector3(b.pos.x, 0, b.pos.y))
	var way := Vector3(b.way.x, 0, b.way.y)
	var axis: Vector3 = Vector3.UP.cross(way).normalized()
	var lean: float = b.lean()
	if b.rock > 0.0:
		lean += 0.24 * b.rock_amp * (b.rock / Sim.TIP_BACK_S) * sin((Sim.TIP_BACK_S - b.rock) * 11.0)
	var turn := Basis(axis, lean) * Basis(Vector3.UP, b.index * 1.9 + b.roll / b.r)
	return Transform3D(turn, Vector3(b.pos.x, absf(sin(lean)) * b.r, b.pos.y))


func _show_rack() -> void:
	var left: int = balls_left()
	if phase != Phase.READY:
		left -= 1
	for k: int in _waiting.size():
		_waiting[k].visible = k < left


## The rolls and the score on the flaps, the names in chalk under each other by score.
func _write_board(flip: bool) -> void:
	var rolls: Array = keep["rolls"]
	for k: int in 3:
		_flap_to(k, str(int(rolls[k])) if k < rolls.size() else "", flip)
	var score: int = int(keep["score"])
	@warning_ignore("integer_division")
	_flap_to(3, str(score / 10), flip)
	_flap_to(4, str(score % 10), flip)
	var rows: Array = []
	for one: Dictionary in cfg["old"]:
		rows.append([int(one["score"]), tr(str(one["name"]))])
	if int(keep["best"]) > 0:
		rows.append([int(keep["best"]) + 0.5, tr("Lumi")])  # level with an old score, he goes above it
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	_names.text = "\n".join(rows.map(func(r: Array) -> String: return str(r[1])))
	_scores.text = "\n".join(rows.map(func(r: Array) -> String: return str(floori(float(r[0])))))
	_fit(_names, 1.95, 74)
	_scores.font_size = _names.font_size


func _flap_to(k: int, text: String, flip: bool) -> void:
	var flap: Dictionary = _flaps[k]
	if flap["text"] == text and (flap["label"] as Label3D).text == text:
		return
	flap["text"] = text
	var label: Label3D = flap["label"]
	if not flip:
		label.text = text
		return
	var node: Node3D = flap["node"]
	var turn: Tween = node.create_tween()
	turn.tween_interval(0.12 * k)
	turn.tween_property(node, "rotation:x", -PI * 0.5, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	turn.tween_callback(func() -> void:
		label.text = text
		Audio.play_at("tick", node.global_position, 0.7, -4.0))
	turn.tween_property(node, "rotation:x", 0.0, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
