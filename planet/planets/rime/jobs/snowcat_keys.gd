extends Node
## Dev: the test player at Snowcat Depot with real key presses (--snowcat-keys, beside --rime-jobs): E for
## everything E does, and the walking keys to steer, as a person would: the view stays where it is and the
## keys nearest to the way are held. Half way it climbs off, walks a few steps, checks that Lumi is his own
## again, climbs back on, drives at the shed's wall and turns round. `[snowcat-keys] ok / FAIL` lines.

const KEYS: Array[String] = ["move_forward", "move_back", "move_left", "move_right"]

const WALK: GDScript = preload("res://planet/planets/rime/jobs/jobs_walk.gd")

var job: Node3D
var _wait: float = 0.6
var _tested: bool = false
var _busy: bool = false
var _held: int = 0


func _exit_tree() -> void:
	_let_go()


func _let_go() -> void:
	for k: String in KEYS:
		Input.action_release(k)


func _physics_process(delta: float) -> void:
	if _busy or job.get("cat") == null:
		return
	_wait -= delta
	if bool(job.get("aboard")):
		var k: int = job.call("_next_gate")
		if k < 0:
			_let_go()
			return
		_steer(job.call("way_to", k))
		if not _tested and int(job.call("done_count")) >= 5:
			_test()
		return
	_let_go()
	if _wait <= 0.0:
		_wait = 1.6
		_press_e()


## While its own checks run the walker of jobs_walk.gd must not put Lumi elsewhere or count idle turns:
## the spot that leaves him where he is, under a new name each time.
func hold() -> Dictionary:
	_held += 1
	var at: Vector3 = (job.call("lumi") as Node3D).global_position
	var side: Vector3 = ((job.call("pad") as Vector3) - at).slide(at.normalized()).normalized()
	return {"pos": at - side * float(WALK.get("FREE_M")) - at.normalized() * 0.3, "text": "keys %d" % _held}


func _press_e() -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = down
		Input.parse_input_event(ev)
		await get_tree().create_timer(0.1).timeout


## Holds the keys that point along `way` in the view.
func _steer(way: Vector3) -> void:
	var f: Basis = (job.call("_cam") as SphereCam).frame
	var x: float = way.dot(f.x)
	var z: float = way.dot(f.z)
	for k: int in 4:
		var on: float = [-z, z, -x, x][k]
		if on > 0.38:
			Input.action_press(KEYS[k])
		else:
			Input.action_release(KEYS[k])


func _test() -> void:
	_tested = true
	_busy = true
	_let_go()
	var lumi: Patch = job.call("lumi")
	var m: SphereMotor = lumi.sphere_motor
	var cat: Node3D = job.get("cat")
	await _s(1.6)
	_say("the cat rolls out when the keys are let go", absf(float(cat.get("speed"))) < 0.05)
	Input.action_press("jump")
	await _s(0.3)
	Input.action_release("jump")
	await _s(0.3)
	_say("Space does nothing aboard", lumi.global_position.distance_to(cat.call("seat")) < 0.1)
	var at: Vector3 = cat.global_position
	await _press_e()
	await _s(0.6)
	_say("E climbs off", not bool(job.get("aboard")) and not lumi.has_meta("aboard"))
	_say("Lumi has his own walk back", is_equal_approx(m.speed_mult, 1.0) and is_zero_approx(m.ride_height))
	_say("he stands on the snow beside it, %.1f m off" % lumi.global_position.distance_to(at), lumi.sphere.altitude(lumi.global_position) < 1.0 and lumi.global_position.distance_to(at) > 2.0)
	var from: Vector3 = lumi.global_position
	for k: int in 15:
		_steer((from - at).slide(from.normalized()).normalized())
		await _s(0.1)
	_let_go()
	await _s(0.4)
	_say("he walks off by the keys, %.1f m" % lumi.global_position.distance_to(from), lumi.global_position.distance_to(from) > 1.5)
	_say("the cat stays where it is", cat.global_position.distance_to(at) < 0.1)
	for k: int in 40:
		if lumi.global_position.distance_to(at) < 3.0:
			break
		_steer((at - lumi.global_position).slide(from.normalized()).normalized())
		await _s(0.1)
	_let_go()
	await _press_e()
	await _s(0.5)
	_say("E takes him aboard again", bool(job.get("aboard")))
	# Straight at the base's buildings, then round and away again.
	var old: Vector3 = cat.global_position
	var mid: Vector3 = job.call("_on_snow", Vector2(0, -22))
	for k: int in 160:
		_steer((mid - cat.global_position).slide(old.normalized()).normalized())
		await _s(0.1)
		if k > 60 and absf(float(cat.get("speed"))) < 0.1:
			break
	var b: Vector3 = (job.get("_frame") as Transform3D).affine_inverse() * cat.global_position
	print("[snowcat-keys]   at the buildings: %s, stopped by '%s'" % [b.snapped(Vector3.ONE * 0.1), cat.get("stopped_by")])
	_say("the base's buildings stop it", cat.get("stopped_by") == "solid" and (absf(b.x) > 11.5 or absf(b.z + 22.0) > 5.5))
	var stood: Vector3 = cat.global_position
	for k: int in 200:
		_steer((old - cat.global_position).slide(old.normalized()).normalized())
		await _s(0.1)
		if cat.global_position.distance_to(old) < 5.0:
			break
	print("[snowcat-keys]   now %s, stopped by '%s'" % [((job.get("_frame") as Transform3D).affine_inverse() * cat.global_position).snapped(Vector3.ONE * 0.1), cat.get("stopped_by")])
	_say("it turns round and leaves, %.1f m" % cat.global_position.distance_to(stood), cat.global_position.distance_to(stood) > 5.0)
	_busy = false


func _s(t: float) -> void:
	for k: int in ceili(t * Engine.physics_ticks_per_second):  # steps, not the clock: a busy machine lags
		await get_tree().physics_frame


func _say(what: String, ok: bool) -> void:
	print("[snowcat-keys] %s %s" % ["ok  " if ok else "FAIL", what])
