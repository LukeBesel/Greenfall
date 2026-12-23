extends Node
## Dev (--roadmen-keys, together with --rime-jobs --rime-jobs-at=11): builds the first marker the way a
## player does, with the real walking keys and E, and says how long it took. Takes the place of
## jobs_walk.gd at its first turn.

const Snow := preload("res://planet/planets/rime/jobs/roadmen_snow.gd")
const MOVES: Array[String] = ["move_left", "move_right", "move_forward", "move_back"]

var job: Node3D
var _t: float = 0.0
var _stuck: float = 0.0
var _last := Vector3.ZERO
var _way := Vector2.RIGHT
var _e: float = 0.0
var _over: bool = false
var _side: float = 0.0  # which way round the heap, and round the ball: kept till he is past
var _turn: float = 0.0
var _said: String = ""


static func start(of: Node3D) -> void:
	for n: Node in of.world.get_children():
		if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("jobs_walk.gd"):
			n.queue_free()
	var me: Node = (load("res://planet/planets/rime/jobs/roadmen_keys.gd") as GDScript).new()
	me.set("job", of)
	of.add_child(me)


func _physics_process(delta: float) -> void:
	if _over or job.get("_here") == null:
		return
	_t += delta
	var s: RefCounted = job.get("_here")
	var k: int = s.get("k")
	var lumi: Node3D = job.call("lumi")
	_stuck = 0.0 if lumi.global_position.distance_to(_last) > 0.3 else _stuck + delta
	if _stuck == 0.0:
		_last = lumi.global_position
	if job.call("done", k):
		_end(true)
		return
	if _stuck > 3.0 and _stuck - delta <= 3.0:
		for hit: KinematicCollision3D in (lumi.get("sphere_motor") as SphereMotor).hits:
			var c: Node = hit.get_collider() as Node
			print("[roadmen-keys]    against %s, layer %d" % [c.get_path(), (c as CollisionObject3D).collision_layer])
	if _t > 240.0 or _stuck > 12.0:
		_end(false)
		return
	var now: Dictionary = job.call("focus")
	if now["text"] != _said and not now.has("have"):
		_said = now["text"]
		print("[roadmen-keys] %5.1f s  %s" % [_t, _said])
	_e = maxf(0.0, _e - delta)
	if _e < 0.4:
		Input.action_release("interact")
	var root: Node3D = s.get("root")
	var me: Vector2 = job.call("_flat", s)
	var goal3: Vector3 = root.global_transform.affine_inverse() * (now["pos"] as Vector3)
	var goal := Vector2(goal3.x, goal3.z)
	var next: Dictionary = job.call("_next", s)
	var b: Snow.Ball = job.call("_biggest", s)
	var walk := Vector2.ZERO
	if b != null and not next.is_empty() and job.call("_ready_ball", s) == null:
		if Engine.get_physics_frames() % 20 == 0:
			_way = job.call("aim_for", s, b, _way, float(next["need"]), next["ring"])
		var to: Vector2 = b.p - me
		if to.normalized().dot(_way) > 0.8 and to.length() < b.r + 1.3:
			walk = _way  # the ball goes where he goes
			_turn = 0.0
		else:
			var behind: Vector2 = b.p - _way * (b.r + 1.0)
			walk = (behind - me).normalized()
			if to.length() < b.r + 1.25 and walk.dot(to.normalized()) > 0.2:  # round it, not through it
				var round_ := Vector2(-to.y, to.x).normalized()
				if _turn == 0.0:
					_turn = 1.0 if round_.dot(behind - me) > 0.0 else -1.0
				walk = (round_ * _turn - to.normalized() * 0.2).normalized()
	elif me.distance_to(goal) > (2.6 if job.call("_ready_ball", s) != null or int(job.get("_carries")) >= 0 else 1.9):
		walk = (goal - me).normalized()
	elif _e <= 0.0 and not job.get("_busy"):
		_e = 0.6
		Input.action_press("interact")
	var heap: Vector2 = Vector2(-5.4, 0.6) - me
	if walk != Vector2.ZERO and heap.length() < 1.9 and walk.dot(heap.normalized()) > 0.3:
		var by := Vector2(-heap.y, heap.x).normalized()
		if _side == 0.0:
			_side = 1.0 if by.dot(walk) > 0.0 else -1.0
		walk = (by * _side - heap.normalized() * 0.15).normalized()
	elif heap.length() > 2.1:
		_side = 0.0
	_keys(root.global_basis * Vector3(walk.x, 0.0, walk.y), lumi)
	if DevHooks.has("roadmen-trace") and Engine.get_physics_frames() % 120 == 0:
		print("[roadmen-keys]    me %.1v goal %.1v ball %s walk %.2v speed %.1f keys %s" % [me, goal, "%.1v r %.2f" % [b.p, b.r] if b != null else "none", walk, (lumi.get("sphere_motor") as SphereMotor).hv.length(), (lumi.get("input") as Object).get("enabled")])


func _keys(way: Vector3, lumi: Node3D) -> void:
	var f: Basis = lumi.get("sphere_cam").get("frame")
	var x: float = way.dot(f.x)
	var z: float = way.dot(f.z)
	for pair: Array in [["move_left", -x], ["move_right", x], ["move_forward", -z], ["move_back", z]]:
		if float(pair[1]) > 0.08:
			Input.action_press(pair[0], minf(float(pair[1]), 1.0))
		else:
			Input.action_release(pair[0])


func _end(ok: bool) -> void:
	_over = true
	for a: String in MOVES:
		Input.action_release(a)
	Input.action_release("interact")
	print("[roadmen-keys] %s: one marker with real keys in %.0f s%s" % ["PASS" if ok else "FAIL", _t, "" if ok else ", stood still %.0f s at '%s'" % [_stuck, _said]])
	get_tree().quit(0 if ok else 1)
