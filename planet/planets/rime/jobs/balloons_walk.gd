extends Node
## Dev: Lumi plays the weather balloons (balloons.gd) on foot with the real keys, and says how long it took:
##   godot --headless --path . -- --fresh --save-dir=job_balloons --planet-start=rime --orbit-planet=rime \
##       --no-intro --hop-skip --rime-jobs --rime-jobs-at=14 --balloons-walk
## jobs_walk.gd sets the base up to the job; this takes over from there.

const NEAR_M: float = 1.1

var _t: float = 0.0
var _moved: float = 0.0
var _last := Vector3.ZERO
var _stuck: float = 0.0
var _seen: String = ""
var _far: float = 0.0
var _on_foot: bool = false
var _aside: float = 0.0  # walks sideways round a thing in the way
var _side: float = 1.0
var _hop_wait: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # an open page pauses the game
	_run.call_deferred()


func _run() -> void:
	var job: Node = get_parent()
	var world: Node = job.get("world")
	while not bool(job.call("due")):
		await get_tree().process_frame
	for n: Node in world.find_children("*", "Node", true, false):
		if n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with("jobs_walk.gd"):
			n.queue_free()
	await get_tree().create_timer(2.0).timeout
	print("[balloons-walk] starts on foot")
	_last = (job.call("lumi") as Node3D).global_position
	_on_foot = true


func _physics_process(delta: float) -> void:
	if not _on_foot:
		return
	var job: Node = get_parent()
	var lumi: Node3D = job.call("lumi")
	var viewer: DocumentView = job.get("world").get("doc_view") as DocumentView
	if viewer.is_open:
		viewer.close_doc()
	var at: Dictionary = job.call("focus")
	if at.is_empty():
		_end(true)
		return
	_t += delta
	var here: Vector3 = lumi.global_position
	var step_m: float = here.distance_to(_last)
	_moved += step_m
	_last = here
	var act: String = at["act"]
	if act != _seen:
		print("[balloons-walk] %5.0f s  %4.0f m  %s" % [_t, _moved, act])
		_seen = act
		_stuck = 0.0
	var up: Vector3 = here.normalized()
	var to: Vector3 = ((at["pos"] as Vector3) - here).slide(up)
	if act == "fly":
		_far = maxf(_far, to.length())
	var stop: float = 9.0 if act == "fly" else NEAR_M
	if act == "coil":  # once near, round the pole
		stop = 0.0
		if to.length() < 2.6:
			to = to.cross(up) + to.normalized() * (to.length() - 1.6)
	var go: bool = to.length() > stop
	if go:
		_aside -= delta
		if _aside < -0.5 and step_m < 0.4 * delta:
			_aside = 1.3
			_side = -_side if fmod(_stuck, 6.0) < 3.0 else _side
		if _aside > 0.0:
			to = to.rotated(up, _side * 1.5)
		var cam: SphereCam = job.call("_cam")
		cam.add_yaw((-cam.view_frame().z).slide(up).signed_angle_to(to, up))
		Input.action_press("move_forward")
		_hop_wait -= delta  # loose junk in the way: he hops onto it, as a person would
		if _hop_wait <= 0.0 and JunkSolids.ahead(lumi as CharacterBody3D, to):
			_hop_wait = 0.9
			Input.action_press("jump")
		elif _hop_wait < 0.55:
			Input.action_release("jump")
		_stuck = _stuck + delta if step_m < 0.4 * delta else maxf(_stuck - delta * 0.2, 0.0)
	else:
		Input.action_release("move_forward")
		if act in ["fill", "box", "tie", "wind", "go", "snag", "look", "read"] and Engine.get_physics_frames() % 40 == 0:
			_press()
	if _stuck > 25.0 or _t > 900.0:
		_say_why(here, up, to)
		print("[balloons-walk] stuck at %s, %.1f m to go" % [act, to.length()])
		_end(false)


## What is round Lumi where he can't go on.
func _say_why(here: Vector3, up: Vector3, to: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = (get_parent() as Node3D).get_world_3d().direct_space_state
	for k: int in 8:
		var way: Vector3 = to.normalized().rotated(up, TAU * k / 8.0)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(here + up * 0.4, here + up * 0.4 + way * 4.0, 0xFFFFFFFF & ~PhysLayers.PATCH))
		print("[balloons-walk]   %d: %s" % [k * 45, "free" if hit.is_empty() else "%s layer %d at %.1f m" % [(hit["collider"] as Node).get_path(), int((hit["collider"] as CollisionObject3D).collision_layer), here.distance_to(hit["position"])]])


func _press() -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = "interact"
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().physics_frame
		await get_tree().physics_frame


func _end(ok: bool) -> void:
	_on_foot = false
	Input.action_release("move_forward")
	Input.action_release("jump")
	print("[balloons-walk] %s: %.0f s, %.0f m on foot, never more than %.0f m behind a balloon" % ["PASS" if ok else "FAIL", _t, _moved, _far])
	get_tree().quit(0 if ok else 1)
