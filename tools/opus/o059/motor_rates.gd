extends RefCounted
## O059 probe. Lumi's real SphereMotor (flat_slide, data/patch.json "move" and
## "jump" exactly as Patch.enable_sphere / apply_move_cfg / apply_jump_cfg set
## them) on a smooth globe of Verdance's size, stepped by hand at a fixed
## physics delta. The game's physics delta is 1/120 s x Engine.time_scale:
## 1/60, 1/30 and 1/15 s are what a --time-scale=2, 4 and 8 run feeds it.
## The body is a CharacterBody3D in the test tree, as F017.

var host: Node3D
var surface: SphereSurface
var body: CharacterBody3D
var motor: SphereMotor
var landed_n := 0
var jumped_n := 0


func open(parent: Node, radius_m: float = 1840.0, fixed: bool = false) -> void:
	host = Node3D.new()
	parent.add_child(host)
	surface = SphereSurface.new(radius_m)
	body = CharacterBody3D.new()
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	body.wall_min_slide_angle = 0.0
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.42
	cyl.height = 0.95
	shape.shape = cyl
	shape.position = Vector3(0, 0.25 + 0.475, 0)
	body.add_child(shape)
	host.add_child(body)
	motor = O059Motor.new(surface) if fixed else SphereMotor.new(surface)
	motor.flat_slide = true
	motor.ray_mask = PhysLayers.WORLD | PhysLayers.PROP
	motor.step_mask = PhysLayers.WORLD | PhysLayers.PROP
	motor.ray_top = 0.9
	var mv: Dictionary = Economy.read_json("res://data/patch.json").get("move", {})
	motor.max_step = float(mv.get("max_step", motor.max_step))
	motor.round_keep = float(mv.get("round_keep", motor.round_keep))
	for k: String in ["accel", "decel", "ease_rate", "ease_floor", "turn_rate", "turn_max", "boost_mult", "boost_ramp"]:
		if mv.has(k):
			motor.set(k, float(mv[k]))
	var j: Dictionary = Economy.read_json("res://data/patch.json").get("jump", {})
	var h: float = maxf(float(j.get("height_m", 0.7)), 0.05)
	var rise: float = maxf(float(j.get("rise_s", 0.25)), 0.05)
	var fall: float = maxf(float(j.get("fall_s", 0.22)), 0.05)
	motor.jump_speed = 2.0 * h / rise
	motor.gravity_up = 2.0 * h / (rise * rise)
	motor.gravity_down = 2.0 * h / (fall * fall)
	motor.jump_cut_speed = float(j.get("cut_speed", 2.2))
	motor.coyote_s = float(j.get("coyote_s", 0.12))
	motor.jump_buffer_s = float(j.get("buffer_s", 0.14))
	motor.air_control = float(j.get("air_control", 0.6))
	motor.mound_mask = PhysLayers.MOUND
	motor.wall_from_above = true
	motor.speed = Economy.stat("move_speed", {})
	motor.landed.connect(func(_i: float) -> void: landed_n += 1)
	motor.jumped.connect(func() -> void: jumped_n += 1)


func close() -> void:
	if host:
		host.free()
	host = null


func _reset(at: Vector3, facing: Vector3) -> void:
	motor.place(body, surface.project(at), facing)
	motor.boost_t = 0.0
	motor.distance = 0.0
	motor.hopping = false
	landed_n = 0
	jumped_n = 0


## From a standstill, steer straight at a mark `dist_m` away (world-space wish,
## as the autoplay bot steers) until within `reach_m` of it. Returns the time,
## how high he rose over his ride height and the ground/air flips on the way.
func reach(dist_m: float, reach_m: float, dt: float, boost: bool, max_s: float = 120.0) -> Dictionary:
	var start := Vector3(0, 0, 1) * surface.radius
	var east := Vector3.RIGHT
	_reset(start, east)
	var u0 := surface.up_at(start)
	var goal_dir := u0.rotated(Vector3.UP, dist_m / surface.radius)
	var goal := surface.ground(goal_dir)
	var t := 0.0
	var max_rise := 0.0
	var max_drop := 0.0
	var air := 0
	var flips := 0
	var was := true
	var ride_err := 0.0
	var ok := false
	while t < max_s:
		var d := surface.arc_dist(body.global_position, goal)
		if d <= reach_m:
			ok = true
			break
		var u := surface.up_at(body.global_position)
		var to := goal - body.global_position
		var wish := (to - u * to.dot(u)).normalized()
		motor.step(body, wish, dt, boost, false)
		t += dt
		var ride: float = motor.ride_height + motor.boost_lift * (motor.boost_t * motor.boost_t * (3.0 - 2.0 * motor.boost_t))
		var alt := surface.altitude(body.global_position)
		if motor.boost_t >= 1.0:
			ride_err = maxf(ride_err, absf(alt - ride))
		max_rise = maxf(max_rise, alt - ride)
		max_drop = maxf(max_drop, ride - alt)
		if not motor.grounded:
			air += 1
		if motor.grounded != was:
			flips += 1
			was = motor.grounded
	return {"ok": ok, "t": t, "max_rise": max_rise, "max_drop": max_drop, "air_ticks": air, "air_s": air * dt,
		"flips": flips, "landed": landed_n, "ride_err": ride_err, "path_m": motor.distance}


## Stand still, then press the hop on the first tick and hold it `hold_s`
## (a tap: one tick). Walk forward at full stick if `walk`.
func hop(dt: float, hold_s: float, walk: bool) -> Dictionary:
	var start := Vector3(0, 0, 1) * surface.radius
	_reset(start, Vector3.RIGHT)
	var t := 0.0
	# settle and, for a walk, reach top speed first
	for i: int in int(round(1.5 / dt)):
		motor.step(body, Vector3.RIGHT if walk else Vector3.ZERO, dt, false, false)
	var p0 := body.global_position
	var took := false
	var tick := 0
	while t < 3.0:
		motor.jump_hold = t < hold_s
		var u := surface.up_at(body.global_position)
		var w := (Vector3.RIGHT - u * Vector3.RIGHT.dot(u)).normalized() if walk else Vector3.ZERO
		motor.step(body, w, dt, false, tick == 0)
		tick += 1
		t += dt
		if motor.hopping:
			took = true
		if took and not motor.hopping:
			break
	return {"took_off": took, "peak": motor.hop_peak, "air_s": motor.hop_time, "land_t": t,
		"run_m": surface.arc_dist(p0, body.global_position)}


var crate: StaticBody3D
const CRATE_AHEAD_M := 4.0


## A solid crate (WORLD layer) `height_m` tall, 2 x 2 m, its near face
## CRATE_AHEAD_M - 1 m east of the start. Await two physics frames after this
## before stepping, so the space has it.
func add_crate(height_m: float) -> void:
	if crate:
		crate.free()
	crate = StaticBody3D.new()
	crate.collision_layer = PhysLayers.WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, height_m, 2.0)
	cs.shape = box
	crate.add_child(cs)
	host.add_child(crate)
	var start := Vector3(0, 0, 1) * surface.radius
	var u := surface.up_at(start).rotated(Vector3.UP, CRATE_AHEAD_M / surface.radius)
	crate.global_transform = Transform3D(SphereMath.basis_from_up_fwd(u, Vector3.RIGHT), surface.ground(u) + u * height_m * 0.5)


## Walk east at full stick from a standstill and press the hop (held) when the
## near face is `press_m` ahead. True when he ends on the crate's top.
func crate_hop(dt: float, press_m: float) -> Dictionary:
	var start := Vector3(0, 0, 1) * surface.radius
	_reset(start, Vector3.RIGHT)
	motor.jump_hold = true
	var t := 0.0
	var pressed := false
	var face_m := CRATE_AHEAD_M - 1.0
	while t < 4.0:
		var u := surface.up_at(body.global_position)
		var w := (Vector3.RIGHT - u * Vector3.RIGHT.dot(u)).normalized()
		var gone := surface.arc_dist(start, body.global_position)
		var press := not pressed and face_m - gone <= press_m
		if press:
			pressed = true
		motor.step(body, w, dt, false, press)
		t += dt
		if surface.arc_dist(start, body.global_position) > CRATE_AHEAD_M:
			break  # over the crate's middle
	var gone2 := surface.arc_dist(start, body.global_position)
	var alt := surface.altitude(body.global_position)
	return {"on_top": gone2 > CRATE_AHEAD_M and alt > 0.3, "gone_m": gone2, "alt": alt, "peak": motor.hop_peak}
