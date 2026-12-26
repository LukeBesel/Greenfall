extends Node3D
## [late] A ride on a late work (docs/LATE_WORKS.md, "A ride"): E at the lift's foot takes Lumi up, then down the
## model's path with the camera behind him; at the end he stands on his feet and the controls are back.
## `LateRide.attach(world, model_root)` makes one under the model. The model's root offers, in its own space:
##   ride_path() -> Curve3D            the line his feet follow
##   ride_lift() -> Array[Vector3]     where he gets on, the top of the lift, further points on foot to the path
## and, if it has them:
##   ride_lift_car() -> Node3D         goes up with him from the first to the second lift point and comes back
##   ride_lift_cam(k) -> Vector3       where the camera is at k (0 to 1) of the way up
##   ride_car() -> Node3D              what he sits on along the path; meta "seat": Vector3, his feet in it
##   ride_speed() -> Dictionary        {min, max (m/s), gravity (share of 9.8), drag (1/m), friction (m/s2), end (m/s)}
##   ride_look() -> Dictionary         {distance (m), pitch (radians, under 0 is from above), fov (degrees),
##                                     ahead (m along the path it looks), pipe (m: the radius of a half pipe he can
##                                     swing in; 0 = he only leans)}
##   ride_bank(s) -> float             how far the track leans at s metres (radians, + right); else from the bends
##   ride_prompt() -> String           the text for E
##   ride_at(s, speed, on) -> void     called every frame of the way down, and once with on = false at the end
## While he rides he is out of play (as in the rocket: process_mode off, so no body, no keys, no scoop) and this
## node moves him and the camera. Whatever ends it (the end of the path, E or Esc, the model freed, the world left)
## goes through _release(), which puts everything back. A save in between puts him at the foot of the ride.

signal started
signal ended

enum { IDLE, BOARD, LIFT, WALK, SLIDE, OFF }

const NAME := "LateRide"
const REACH: float = 2.4
const BOARD_S: float = 0.7
const LIFT_MPS: float = 9.6       # the lift's average speed: 58 m in about 6 s
const WALK_MPS: float = 4.4
const OFF_S: float = 0.75
const FADE_IN_S: float = 0.28
const FADE_OUT_S: float = 0.5
const SKIP_AFTER_S: float = 0.5
const STEP: float = 1.0 / 120.0
const SWING: float = 0.42         # radians up the wall at full stick
const COVER := Color(0.07, 0.05, 0.035)
const COVER_LAYER: int = 15
## Keys of the world that open screens: not in the middle of a ride.
const HELD: Array[StringName] = [&"open_globe", &"open_juno", &"open_goals", &"lens_view"]
const WIND := "res://audio/planets/ochre/wind.ogg"

var world: Node
var model: Node3D
var state: int = IDLE
## For tests and tools: metres along the path, speed, seconds since E, the top speed so far.
var s: float = 0.0
var speed: float = 0.0
var clock: float = 0.0
var top_speed: float = 0.0

var _curve: Curve3D
var _len: float = 0.0
var _lift: Array[Vector3] = []
var _walk: Curve3D
var _lumi: Patch
var _cam: SphereCam
var _focus: SphereCam.ChaseFocus
var _spec: Dictionary = {}
var _look: Dictionary = {}
var _saved: Dictionary = {}
var _home := Transform3D.IDENTITY   # where he stood on the ground (a save, or a ride cut off)
var _t: float = 0.0
var _from := Transform3D.IDENTITY
var _land := Transform3D.IDENTITY
var _swing: float = 0.0
var _swing_v: float = 0.0
var _bank: float = 0.0
var _fast: float = 0.0
var _cam_from := Transform3D.IDENTITY
var _cam_now := Transform3D.IDENTITY
var _cam_mix: float = 1.0        # 0: still where the last view was, 1: this phase's own view
var _cam_mix_s: float = 1.2
var _arm: float = 1.0
var _own: Array[RID] = []
var _fade: float = 0.0
var _fade_to: float = 0.0
var _skip: bool = false
var _veil: ColorRect
var _hint: CanvasLayer
var _wind: AudioStreamPlayer
var _hiss: AudioStreamPlayer
var _foot_mark: Node3D
var _top_mark: Node3D
var _car: Node3D
var _car_home := Transform3D.IDENTITY
var _lift_car: Node3D
var _lift_home := Transform3D.IDENTITY
var _at_top: bool = false


static func attach(world_: Node, model_: Node3D) -> Node3D:
	if model_ == null or not model_.has_method("ride_path") or not model_.has_method("ride_lift"):
		return null
	var old: Node = model_.get_node_or_null(NAME)
	if old != null and not old.is_queued_for_deletion():
		return old as Node3D
	var r: Node3D = (load("res://systems/late/late_ride.gd") as GDScript).new()
	r.name = NAME
	r.set("world", world_)
	r.set("model", model_)
	model_.add_child(r)
	return r


## Whether Lumi is on any ride now.
static func riding(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group(&"late_ride").any(func(n: Node) -> bool: return bool(n.call("busy")))


func busy() -> bool:
	return state != IDLE


## Where Lumi gets on.
func foot() -> Vector3:
	return _foot_mark.global_position if _foot_mark != null else global_position


func _enter_tree() -> void:
	add_to_group(&"late_ride")
	# After the world itself has written the save (parents come first in a group), Lumi's place is put right.
	add_to_group(&"persist")
	process_mode = Node.PROCESS_MODE_INHERIT
	if model == null:
		model = get_parent() as Node3D
	_read_model()
	if _curve == null or _lift.size() < 2:
		return
	if _foot_mark == null:
		_foot_mark = _mark("RideFoot", _lift[0])
		_top_mark = _mark("RideTop", _curve.sample_baked(0.0))
	var ia: Interactables = _things()
	if ia:
		for m: Node3D in [_foot_mark, _top_mark]:
			var e: Dictionary = ia.register(m, REACH, _prompt, _use.bind(m == _top_mark), _can_use.bind(m))
			e["over_sled"] = true  # getting off the sled here is to ride (player/vehicle.gd)


func _exit_tree() -> void:
	_release(false)
	var ia: Interactables = _things()
	if ia:
		for m: Node3D in [_foot_mark, _top_mark]:
			if m:
				ia.unregister(m)


func _ready() -> void:
	set_process(false)
	set_process_input(false)


func _mark(name_: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name_
	n.position = at
	add_child(n)
	return n


func _things() -> Interactables:
	return world.get("interactables") as Interactables if is_instance_valid(world) and "interactables" in world else null


func _read_model() -> void:
	if model == null or not model.has_method("ride_path"):
		return
	_curve = model.call("ride_path")
	_lift.assign(model.call("ride_lift"))
	_len = _curve.get_baked_length() if _curve else 0.0
	_spec = {"min": 4.0, "max": 16.0, "gravity": 0.6, "drag": 0.009, "friction": 0.35, "end": 2.4}
	if model.has_method("ride_speed"):
		_spec.merge(model.call("ride_speed"), true)
	_look = {"distance": 5.5, "pitch": -0.4, "fov": 70.0, "ahead": 4.5, "pipe": 0.0}
	if model.has_method("ride_look"):
		_look.merge(model.call("ride_look"), true)


# --- starting ------------------------------------------------------------------------------------------

func _find_lumi() -> Patch:
	var p: Variant = world.get("patch") if is_instance_valid(world) and "patch" in world else null
	if p is Patch and is_instance_valid(p):
		return p
	return get_tree().get_first_node_in_group("patch") as Patch


func _prompt() -> String:
	return str(model.call("ride_prompt")) if model.has_method("ride_prompt") else tr("E   Take a ride")


## He stands by this mark (the registry measures along the ground only: the gallery is right over the yard), on
## foot, with his hands free.
func _can_use(mark: Node3D) -> bool:
	if state != IDLE or not is_inside_tree() or riding(get_tree()):
		return false
	var p: Patch = _find_lumi()
	if p == null or p.sphere_motor == null or not p.can_process() or p.cine_hold or p._cubing > 0.0 or not p.carried.is_empty():
		return false
	var sled: HoverSled = p.get_node_or_null("HoverSled") as HoverSled
	if sled != null and sled.mounted:
		return false
	return absf((mark.global_position - p.global_position).dot(p.up())) < 2.5


func _use(from_top: bool) -> void:
	start(from_top)


## Takes Lumi on the ride. from_top: he already stands by the path's start (he walked up the tower).
func start(from_top: bool = false) -> bool:
	if state != IDLE or _curve == null or _len < 1.0 or not is_inside_tree():
		return false
	_lumi = _find_lumi()
	if _lumi == null or _lumi.sphere_motor == null or _lumi.has_meta("aboard"):  # on Tidewell's boat or at its crane
		return false
	_cam = _lumi.sphere_cam as SphereCam
	_at_top = from_top
	var sf: SphereSurface = _lumi.sphere
	_home = _lumi.global_transform
	if from_top:  # his saved place is at the foot of the ride, not up here
		var g: Vector3 = _out(_lift[0])
		_home = Transform3D(SphereMath.basis_from_up_fwd(sf.up_at(g), _lumi.forward()), sf.project(g, _lumi.sphere_motor.ride_height))
	# Everything that is changed below, as it was.
	var hud: CanvasLayer = world.get("hud") as CanvasLayer if is_instance_valid(world) and "hud" in world else null
	_saved = {"mode": _lumi.process_mode, "model_mode": _lumi.model.process_mode, "visible": _lumi.visible, "cine": _lumi.cine_hold,
		"happy": _lumi.model._happy_target, "hud": hud if hud != null and hud.visible else null}
	if _cam:
		_saved.merge({"dist": _cam.distance, "pitch": _cam.pitch, "target": _cam.target})
	_lumi.sphere_motor.hv = Vector3.ZERO
	_lumi.sphere_motor.vv = 0.0
	_lumi.sphere_motor.clear_jump()
	_lumi.velocity = Vector3.ZERO
	_lumi.model.set_scooping(false)
	_lumi.model.beam_at(null)
	Audio.loop("beam_hum", 0.0)
	_lumi.prompt = ""
	_lumi.cine_hold = true
	_lumi.process_mode = Node.PROCESS_MODE_DISABLED
	_lumi.model.process_mode = Node.PROCESS_MODE_PAUSABLE  # he still blinks and leans
	_keys(false)
	if hud:
		hud.visible = false
	if _cam:
		_focus = SphereCam.ChaseFocus.new()
		_focus.name = "RideFocus"
		add_child(_focus)
		_focus.global_position = _lumi.global_position
		_cam.target = _focus  # the mouse and the stick do not turn a chase
		_cam.set_process(false)
		_cam.set_physics_process(false)
		_cam._restore_posts(_cam._masked_posts.keys())
		_cam_now = _cam.camera.global_transform
	_lift_car = model.call("ride_lift_car") as Node3D if model.has_method("ride_lift_car") else null
	if _lift_car:
		_lift_home = _lift_car.transform
	_car = model.call("ride_car") as Node3D if model.has_method("ride_car") else null
	if _car:
		_car_home = _car.transform
	_walk = _round_off(from_top)
	_own = [_lumi.get_rid()]
	for n: Node in model.find_children("*", "CollisionObject3D", true, false):
		_own.append((n as CollisionObject3D).get_rid())
	process_mode = Node.PROCESS_MODE_PAUSABLE  # even if the model is switched off around it
	add_to_group(StoryScene.FILMS)  # every story picture and letter waits until he is down (StoryScene.busy)
	s = 0.0
	speed = 0.0
	clock = 0.0
	top_speed = 0.0
	_swing = 0.0
	_swing_v = 0.0
	_bank = 0.0
	_fast = 0.0
	_arm = 1.0
	_skip = false
	Subtitles.race_hold(true)  # small notices and her lines wait until he is down, as in a race
	_show_hint(true)
	_sound(true)
	set_process(true)
	set_process_input(true)
	_go(WALK if from_top else BOARD)
	started.emit()
	return true


## From the top of the lift to the start of the path on foot, corners rounded.
func _round_off(from_top: bool) -> Curve3D:
	var p: Array[Vector3] = []
	if from_top:
		p.append(_in(_lumi.global_position))
	else:
		for i: int in range(1, _lift.size()):
			p.append(_lift[i])
	var start_: Vector3 = _curve.sample_baked(0.0)
	if p.is_empty() or p[p.size() - 1].distance_to(start_) > 0.05:
		p.append(start_)
	var c := Curve3D.new()
	c.bake_interval = 0.1
	for i: int in p.size():
		var h := Vector3.ZERO
		if i > 0 and i < p.size() - 1:
			h = (p[i + 1] - p[i - 1]).normalized() * minf(p[i].distance_to(p[i - 1]), p[i].distance_to(p[i + 1])) * 0.36
		c.add_point(p[i], -h, h)
	return c


func _keys(on: bool) -> void:
	if is_instance_valid(_lumi) and _lumi.input is PlayerInput:
		var k: PlayerInput = _lumi.input
		if on:
			# A screen that is up gives the keys back itself when it closes.
			var screen: bool = is_instance_valid(world) and world.is_inside_tree() and world.has_method("any_screen_open") and bool(world.call("any_screen_open"))
			k.enabled = not screen
			k.swallow()
		elif k.enabled:
			k.enabled = false


# --- the ride ------------------------------------------------------------------------------------------

func _go(next: int) -> void:
	state = next
	_t = 0.0
	_from = _lumi.global_transform
	if next != LIFT:  # the lift goes on with the view of getting on
		_cam_from = _cam_now
		_cam_mix = 0.0
	match next:
		BOARD:
			_cam_mix_s = 1.7
		LIFT:
			Audio.play("hydraulic", 0.9, -10.0, 0.04, "ride")
		WALK:
			_cam_mix_s = 1.4 if _at_top else 0.9
		SLIDE:
			_cam_mix_s = 1.9
			speed = maxf(float(_spec["min"]) * 0.6, 0.5)
			_lumi.model.set_happy(1.0)
			Audio.play("whoosh", 0.8, -11.0, 0.04, "ride")
		OFF:
			_cam_mix_s = OFF_S + 0.15
			_land = _landing()
			_lumi.model.set_happy(float(_saved["happy"]))
			_lumi.model.hop(0.6)
			if model.has_method("ride_at"):
				model.call("ride_at", _len, 0.0, false)


func _process(delta: float) -> void:
	if state == IDLE:
		_tick_fade(delta)
		if _fade <= 0.0:
			set_process(false)
		return
	if not is_instance_valid(_lumi) or not _lumi.is_inside_tree():
		_release(false)
		return
	if not is_instance_valid(model) or not model.is_visible_in_tree():
		_release(true)
		return
	_keys(false)  # the pause menu gives them back when it closes
	clock += delta
	_t += delta
	_tick_fade(delta)
	if _skip and _fade >= 1.0:
		_finish_now()
		return
	match state:
		BOARD:
			_board()
		LIFT:
			_go_up()
		WALK:
			_go_over()
		SLIDE:
			_slide(minf(delta, 0.1))
		OFF:
			_step_off()
	if state != IDLE:
		_move_camera(minf(delta, 0.1))
		_tick_sound(delta)


func _out(p: Vector3) -> Vector3:
	return model.global_transform * p


func _in(p: Vector3) -> Vector3:
	return model.global_transform.affine_inverse() * p


func _up() -> Vector3:
	return _lumi.sphere.up_at(_lumi.global_position)


## Upright at the model's local point, facing `fwd` (world), turning there no faster than he can.
func _stand(p: Vector3, fwd: Vector3, turn: float) -> void:
	var u: Vector3 = _lumi.sphere.up_at(p)
	var want: Basis = SphereMath.basis_from_up_fwd(u, fwd)
	_lumi.global_transform = Transform3D(_lumi.global_basis.orthonormalized().slerp(want, clampf(turn, 0.0, 1.0)), p)


func _board() -> void:
	var k: float = clampf(_t / BOARD_S, 0.0, 1.0)
	var e: float = smoothstep(0.0, 1.0, k)
	var to: Vector3 = _out(_lift[0])
	_stand(_from.origin.lerp(to, e), to - _from.origin if k < 0.7 and _from.origin.distance_to(to) > 0.4 else -model.global_basis.x, 0.12)
	_lumi.model.set_motion(3.0 * (1.0 - k), 0.6 * (1.0 - k), Vector2.ZERO, get_process_delta_time())
	if k >= 1.0:
		_go(LIFT)


func lift_seconds() -> float:
	return maxf(2.0, _lift[0].distance_to(_lift[1]) / LIFT_MPS)


## Starts and stops softly, even in between.
static func ease_run(k: float) -> float:
	var a: float = 0.24
	var v: float = 1.0 / (1.0 - a)
	if k < a:
		var x: float = k / a
		return v * a * (x * x * x - 0.5 * x * x * x * x)
	if k > 1.0 - a:
		return 1.0 - ease_run(1.0 - k)
	return v * (k - a * 0.5)


func _go_up() -> void:
	var k: float = clampf(_t / lift_seconds(), 0.0, 1.0)
	var e: float = ease_run(k)
	var p: Vector3 = _lift[0].lerp(_lift[1], e)
	if _lift_car:
		_lift_car.position = _lift_home.origin + (_lift[1] - _lift[0]) * e
	# He looks out over the land on the way, and turns to the gangway at the top.
	var out: Vector3 = model.global_basis * (Vector3(_lift[0].x, 0, _lift[0].z).normalized().rotated(Vector3.UP, lerpf(-0.9, 0.5, k)))
	if k > 0.86 and _lift.size() > 2:
		out = model.global_basis * (_lift[2] - _lift[1])
	_stand(_out(p), out, 0.06)
	_lumi.model.set_motion(0.0, 0.0, Vector2.ZERO, get_process_delta_time())
	if k >= 1.0:
		Audio.play("clunk", 1.1, -12.0, 0.04, "ride")
		_go(WALK)


func _go_over() -> void:
	var l: float = maxf(_walk.get_baked_length(), 0.01)
	var total: float = maxf(l / WALK_MPS, 0.35) + 0.25
	var k: float = clampf(_t / total, 0.0, 1.0)
	var d: float = l * smoothstep(0.0, 1.0, k)
	var p: Vector3 = _walk.sample_baked(d)
	var ahead: Vector3 = _walk.sample_baked(minf(d + 0.5, l)) - _walk.sample_baked(maxf(d - 0.1, 0.0))
	if d > l - 0.55:
		ahead = _curve.sample_baked(0.6) - _curve.sample_baked(0.0)
	_stand(_out(p), model.global_basis * ahead, 0.16)
	var v: float = WALK_MPS * sin(k * PI)
	_lumi.model.set_motion(v, v / 4.6, Vector2.ZERO, get_process_delta_time())
	if k > 0.8:
		_lumi.model.crouch((k - 0.8) * 3.0)
	if k >= 1.0:
		_go(SLIDE)


## The path's frame at d: x right, y up, z back, leaning into the bend.
func frame_at(d: float, bank: float) -> Transform3D:
	var p: Vector3 = _curve.sample_baked(clampf(d, 0.0, _len), true)
	var t: Vector3 = (_curve.sample_baked(minf(d + 0.3, _len), true) - _curve.sample_baked(maxf(d - 0.3, 0.0), true)).normalized()
	var r: Vector3 = t.cross(Vector3.UP).normalized()
	var u: Vector3 = r.cross(t).normalized()
	return Transform3D(Basis(r, u, -t) * Basis(Vector3.BACK, -bank), p)


func _track_bank(d: float) -> float:
	if model.has_method("ride_bank"):
		return float(model.call("ride_bank", d))
	return clampf(atan(speed * speed * _bend(d) / 9.8) * 0.7, -0.55, 0.55)


## 1/m, + to the right.
func _bend(d: float) -> float:
	var a: Vector3 = _curve.sample_baked(clampf(d - 1.5, 0.0, _len), true)
	var b: Vector3 = _curve.sample_baked(clampf(d, 0.0, _len), true)
	var c: Vector3 = _curve.sample_baked(clampf(d + 1.5, 0.0, _len), true)
	var t0: Vector3 = (b - a).normalized()
	var t1: Vector3 = (c - b).normalized()
	return (t1 - t0).dot((c - a).normalized().cross(Vector3.UP).normalized()) / 1.5


func _slide(delta: float) -> void:
	var left: float = delta
	var lo: float = _spec["min"]
	var hi: float = _spec["max"]
	var end_v: float = _spec["end"]
	var before: float = speed
	while left > 0.0 and s < _len:
		var dt: float = minf(left, STEP)
		left -= dt
		var y0: float = _curve.sample_baked(maxf(s - 0.4, 0.0)).y
		var y1: float = _curve.sample_baked(minf(s + 0.4, _len)).y
		var down: float = (y0 - y1) / (minf(s + 0.4, _len) - maxf(s - 0.4, 0.0))
		var a: float = float(_spec["gravity"]) * 9.8 * down - float(_spec["friction"]) - float(_spec["drag"]) * speed * speed
		speed += a * dt
		# Never slower than a stroll (once under way), and gently to rest over the last metres.
		if speed < lo:
			speed = move_toward(speed, lo, (absf(a) + 1.6) * dt)
		speed = minf(speed, minf(hi, sqrt(end_v * end_v + 2.0 * 3.6 * maxf(_len - s, 0.0))))
		s += speed * dt
	s = minf(s, _len)
	top_speed = maxf(top_speed, speed)
	_fast = lerpf(_fast, clampf((speed - lo) / maxf(hi - lo, 0.1), 0.0, 1.0), 1.0 - exp(-2.0 * delta))
	_bank = lerpf(_bank, _track_bank(s), 1.0 - exp(-14.0 * delta))
	# His own lean: the stick swings him up the wall, and a bend taken faster than it leans swings him out.
	var pull: float = clampf(speed * speed * _bend(s) / 9.8 - tan(_bank), -0.6, 0.6)
	var flat: float = smoothstep(0.0, 3.0, s) * (1.0 - smoothstep(_len - 8.0, _len - 3.5, s))
	var want: float = (_steer() * SWING - pull * 0.32) * flat
	_swing_v += ((want - _swing) * 26.0 - _swing_v * 7.5) * delta
	_swing = clampf(_swing + _swing_v * delta, -0.75, 0.75)
	var f: Transform3D = frame_at(s, _bank)
	var pipe: float = _look["pipe"]
	var th: float = _swing
	var at: Vector3 = f * Vector3(sin(th) * pipe, pipe * (1.0 - cos(th)), 0.0)
	var b: Basis = f.basis * Basis(Vector3.BACK, th if pipe > 0.0 else -th * 0.7)
	if _car:
		_car.global_transform = model.global_transform * Transform3D(b, at)
		at += b * (_car.get_meta("seat", Vector3.ZERO) as Vector3)
	var gx := Transform3D((model.global_basis * b).orthonormalized(), _out(at))
	if _t < 0.4:
		gx = _from.interpolate_with(gx, smoothstep(0.0, 0.4, _t))
	_lumi.global_transform = gx
	_lumi.sphere_motor.altitude = _lumi.sphere_motor.ride_height  # his shadow and his light lie on the track
	_lumi.sphere_motor.ground_normal = gx.basis.y
	_lumi.model.crouch(0.8)
	_lumi.model.set_motion(speed * 0.3, 0.25 + 0.5 * _fast, Vector2(-_swing_v * 3.0, (speed - before) / maxf(delta, 0.001)), delta)
	if model.has_method("ride_at"):
		model.call("ride_at", s, speed, true)
	if s >= _len - 0.02:
		_go(OFF)


func _steer() -> float:
	return Input.get_axis("move_left", "move_right") if InputMap.has_action("move_left") else 0.0


## Where he will stand: past the end of the path, on whatever is there, facing on. His body is only asked.
func _landing() -> Transform3D:
	var keep: Transform3D = _lumi.global_transform
	var f: Transform3D = frame_at(_len, 0.0)
	var fwd: Vector3 = model.global_basis * -f.basis.z
	var p: Vector3 = _out(f.origin - f.basis.z * 1.0)
	_lumi.sphere_motor.place(_lumi, p, fwd, true)
	var out: Transform3D = _lumi.global_transform
	_lumi.global_transform = keep
	return out


func _step_off() -> void:
	var k: float = clampf(_t / OFF_S, 0.0, 1.0)
	var x: Transform3D = _from.interpolate_with(_land, smoothstep(0.0, 0.92, k))
	x.origin += _land.basis.y * sin(clampf(k / 0.92, 0.0, 1.0) * PI) * 0.3
	_lumi.global_transform = x
	_lumi.model.set_motion(1.5 * (1.0 - k), 0.3 * (1.0 - k), Vector2.ZERO, get_process_delta_time())
	if k >= 1.0:
		_lumi.model.land(0.5)
		Audio.play("land", 1.0, -13.0, 0.05, "lumi")
		_release(true, true)


# --- the camera ----------------------------------------------------------------------------------------

func _move_camera(delta: float) -> void:
	if _cam == null or not is_instance_valid(_cam) or _cam.camera == null:
		return
	_focus.global_position = _lumi.global_position
	var up: Vector3 = _up()
	var chest: Vector3 = _lumi.global_position + up * 0.75
	var eye: Vector3
	var at: Vector3
	var top := up
	match state:
		BOARD, LIFT:
			var k: float = 0.0 if state == BOARD else clampf(_t / lift_seconds(), 0.0, 1.0)
			eye = _lift_eye(ease_run(k))
			at = chest + up * lerpf(0.9, -0.5, smoothstep(0.0, 0.8, k))
		WALK:
			eye = _lift_eye(1.0)
			at = chest
		SLIDE:
			var pull_back: float = 0.0 if Settings.reduced_motion else 0.18 * _fast
			var v: Array = _chase(s, float(_look["distance"]) * (1.0 + pull_back))
			eye = v[0]
			at = v[1]
			top = v[2]
		OFF:
			# Straight into the view play goes on with.
			var u: Vector3 = _land.basis.y
			at = _land.origin + u * 1.1
			var pt: float = clampf(float(_saved["pitch"]), -1.35, -0.06)
			eye = at + (_land.basis.z * cos(pt) - u * sin(pt)).normalized() * float(_saved["dist"])
			top = u
	eye = _clear(chest, eye, delta)
	var view := Transform3D(Basis.looking_at((at - eye).normalized(), top), eye)
	_cam_mix = minf(1.0, _cam_mix + delta / _cam_mix_s)
	if _cam_mix < 1.0:
		var e: float = _cam_mix * _cam_mix * _cam_mix * (_cam_mix * (_cam_mix * 6.0 - 15.0) + 10.0)
		view = Transform3D(_cam_from.basis.slerp(view.basis, e), _cam_from.origin.lerp(view.origin, e))
	_cam_now = view
	_cam.global_position = view.origin
	_cam.camera.global_transform = view
	_cam.camera.h_offset = 0.0
	_cam.camera.v_offset = 0.0
	var base: float = float(Settings.fov)
	var fov: float = base
	if state == SLIDE:
		fov = clampf(float(_look["fov"]) * base / 70.0, 40.0, 100.0) + (0.0 if Settings.reduced_motion else 6.0 * _fast)
	_cam.camera.fov = lerpf(_cam.camera.fov, fov, 1.0 - exp(-2.5 * delta))


func _lift_eye(k: float) -> Vector3:
	if model.has_method("ride_lift_cam"):
		return _out(model.call("ride_lift_cam", k))
	# Outside it, coming slowly round to one side.
	var out := Vector3(_lift[0].x, 0, _lift[0].z)
	out = (out.normalized() if out.length() > 0.5 else Vector3.BACK).rotated(Vector3.UP, lerpf(-0.2, -1.2, k))
	return _out(_lift[0].lerp(_lift[1], k) + out * 5.0 + Vector3(0, lerpf(1.6, 2.4, k), 0))


## Behind him on the path itself and above it: a spot he has just come through, so it is always clear and it swings
## round a bend after him by itself. [eye, what it looks at, its up].
func _chase(d: float, dist: float) -> Array:
	var pt: float = -float(_look["pitch"])
	var back: float = dist * cos(pt)
	var d0: float = d - back
	var f: Transform3D = frame_at(maxf(d0, 0.0), 0.0)
	var o: Vector3 = f.origin + (f.basis.z * -minf(d0, 0.0))
	var lean: float = 0.0 if Settings.reduced_motion else _bank * 0.22
	var eye: Vector3 = _out(o) + _up() * dist * sin(pt)
	if d0 > 0.0:  # over the middle of a leaning track, not over its low side
		eye += model.global_basis * f.basis.x * sin(_track_bank(d0)) * dist * sin(pt) * 0.55
	var a: Transform3D = frame_at(minf(d + float(_look["ahead"]), _len), 0.0)
	var near: Vector3 = _lumi.global_position + _up() * 0.7
	var at: Vector3 = near.lerp(_out(a.origin) + _up() * 0.7, 0.55)
	return [eye, at, _up().rotated((at - eye).normalized(), lean)]


## Nothing solid between him and the camera: in quickly, out again slowly. The model itself is not asked: its path
## and the camera's own way are clear of it, and a rail between them is no reason to jump.
func _clear(from: Vector3, eye: Vector3, delta: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return eye
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.22
	q.shape = ball
	q.collision_mask = PhysLayers.WORLD | PhysLayers.PROP
	q.exclude = _own
	q.transform = Transform3D(Basis(), from)
	q.motion = eye - from
	var r: PackedFloat32Array = space.cast_motion(q)
	var free: float = 1.0 if r.is_empty() or r[0] >= 1.0 else maxf(r[0] - 0.03, 0.12)
	_arm = lerpf(_arm, free, 1.0 - exp((-11.0 if free < _arm else -2.0) * delta))
	return from.lerp(eye, _arm)


# --- sound ----------------------------------------------------------------------------------------------

func _sound(on: bool) -> void:
	if not on:
		for p: AudioStreamPlayer in [_wind, _hiss]:
			if p != null and is_instance_valid(p):
				p.stop()
		return
	if _wind == null:
		var st: AudioStream = load(WIND) if ResourceLoader.exists(WIND) else null
		if st is AudioStreamOggVorbis:
			st = st.duplicate()
			(st as AudioStreamOggVorbis).loop = true
		_wind = AudioStreamPlayer.new()
		_hiss = AudioStreamPlayer.new()
		for p: AudioStreamPlayer in [_wind, _hiss]:
			p.stream = st
			p.bus = SoundCfg.bus_of("whoosh")
			p.volume_db = -60.0
			add_child(p)
	if _wind.stream:
		_wind.play()
		_hiss.play(3.7)


## The wind grows with speed and height; the same air much higher is the hiss of glass under him.
func _tick_sound(delta: float) -> void:
	var k: float = clampf(speed / 14.0, 0.0, 1.2) if state == SLIDE else (0.22 if state in [LIFT, WALK] else 0.0)
	var w: float = lerpf(-34.0, -9.0, k) if k > 0.0 else -60.0
	var h: float = lerpf(-30.0, -15.0, k) if state == SLIDE else -60.0
	var e: float = 1.0 - exp(-3.0 * delta)
	_wind.volume_db = lerpf(_wind.volume_db, w, e)
	_hiss.volume_db = lerpf(_hiss.volume_db, h, e)
	_wind.pitch_scale = lerpf(0.85, 1.3, clampf(k, 0.0, 1.0))
	_hiss.pitch_scale = lerpf(2.1, 2.9, clampf(k, 0.0, 1.0))


# --- ending ---------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if state == IDLE:
		return
	if is_instance_valid(world) and world.has_method("any_screen_open") and bool(world.call("any_screen_open")):
		return  # that screen's keys
	var ours: bool = event.is_action_pressed("interact") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")
	if ours:
		if clock > SKIP_AFTER_S:
			finish()
	else:
		for a: StringName in HELD:
			ours = ours or (InputMap.has_action(a) and event.is_action_pressed(a))
	if ours:
		get_viewport().set_input_as_handled()


## Asks for the end: a short fade, then he stands where the path ends.
func finish() -> void:
	if state == IDLE or state == OFF or _skip:
		return
	_skip = true
	_fade_to = 1.0
	_show_hint(false)


func _finish_now() -> void:
	_fade_to = 0.0
	_land = _landing()
	_release(true, true)


## Everything back as it was. place: put him somewhere on the ground (at_end: past the end of the path; otherwise
## where he got on). Safe to call at any time and more than once.
func _release(place: bool, at_end: bool = false) -> void:
	if state == IDLE:
		return
	state = IDLE
	if is_in_group(StoryScene.FILMS):
		remove_from_group(StoryScene.FILMS)
	_skip = false
	Subtitles.race_hold(false)
	_show_hint(false)
	_sound(false)
	set_process_input(false)
	if model != null and is_instance_valid(model) and model.has_method("ride_at"):
		model.call("ride_at", _len, 0.0, false)
	if _car != null and is_instance_valid(_car):
		_car.transform = _car_home
	if _lift_car != null and is_instance_valid(_lift_car):
		_lift_car.transform = _lift_home
	var hud: Variant = _saved.get("hud")
	if is_instance_valid(hud) and hud is CanvasLayer:
		(hud as CanvasLayer).visible = true
	if is_instance_valid(_lumi):
		_lumi.process_mode = _saved["mode"]
		_lumi.visible = _saved["visible"]
		_lumi.cine_hold = _saved["cine"]
		if is_instance_valid(_lumi.model):
			_lumi.model.process_mode = _saved["model_mode"]
			_lumi.model.set_happy(float(_saved["happy"]))
		if _lumi.is_inside_tree():
			var to: Transform3D = _land if at_end else _home
			_lumi.place_on_sphere(to.origin, -to.basis.z, true)
		else:
			_lumi.global_transform = _land if at_end else _home
		_keys(true)
	if _cam != null and is_instance_valid(_cam):
		_cam.set_process(true)
		_cam.set_physics_process(true)
		_cam.distance = _saved["dist"]
		_cam.pitch = _saved["pitch"]
		var tg: Variant = _saved.get("target")
		_cam.target = tg if is_instance_valid(tg) else _lumi
		if _cam.is_inside_tree() and is_instance_valid(_lumi) and _lumi.is_inside_tree():
			_cam.reset_frame(-_lumi.global_basis.z)
	if _focus != null and is_instance_valid(_focus):
		_focus.queue_free()
	_focus = null
	process_mode = Node.PROCESS_MODE_INHERIT
	if not place:
		_fade = 0.0
		_fade_to = 0.0
		if _veil:
			_veil.color.a = 0.0
	_lumi = null
	_cam = null
	ended.emit()


func _tick_fade(delta: float) -> void:
	_fade = move_toward(_fade, _fade_to, delta / (FADE_IN_S if _fade_to > _fade else FADE_OUT_S))
	if _fade > 0.0 and _veil == null:
		var cl := CanvasLayer.new()
		cl.layer = COVER_LAYER
		add_child(cl)
		_veil = ColorRect.new()
		_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(_veil)
	if _veil:
		_veil.color = Color(COVER, _fade)
		_veil.visible = _fade > 0.0


func _show_hint(on: bool) -> void:
	if _hint:
		_hint.queue_free()
		_hint = null
	if not on:
		return
	_hint = CanvasLayer.new()
	_hint.layer = COVER_LAYER + 1
	add_child(_hint)
	var l := PanelContainer.new()
	l.add_theme_stylebox_override("panel", HudReadable.pill(0.84))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(PromptLabel.new(tr("{interact}  to the end"), 16, UITheme.CREAM))
	l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.offset_right = -24.0
	l.offset_top = 18.0
	_hint.add_child(l)


## A save during a ride (SaveManager calls the group "persist", the world before what stands in it): he is written
## down where he got on, on the ground.
func persist_save() -> void:
	if state == IDLE or not is_instance_valid(world):
		return
	var orb: Variant = world.get("orbit") if "orbit" in world else null
	var globe: Variant = (orb as Object).get("globe") if orb is Object and is_instance_valid(orb) else null
	var ld: Variant = GameState.orbit.get("lumi")
	if not (globe is Object) or not (globe as Object).has_method("to_dirh") or not (ld is Dictionary):
		return
	(ld as Dictionary)["at"] = (globe as Object).call("to_dirh", _home.origin)
	var f: Vector3 = -_home.basis.z
	(ld as Dictionary)["fwd"] = [f.x, f.y, f.z]


## Where a save puts him now (tests).
func home() -> Transform3D:
	return _home
