extends Node
## Dev: `--fishing-check` with the walk (jobs_walk.gd --rime-jobs-at=3): at the first hole the real keys do the
## work. E lets the magnet down, the view comes down to it, the walking keys take Lumi away, the line comes in
## and the view goes back. The walk goes on when it is done.

var job: Node3D
var over: bool = false


func run(of: Node3D) -> void:
	job = of
	name = "FishingCheck"
	_go.call_deferred()


func _go() -> void:
	var cam: SphereCam = (job.world.get("orbit") as SliceOrbit).cam
	var lumi: Node3D = job.call("lumi")
	while not bool(job.call("_has_rod")):
		await _wait(0.1)
	var pitch: float = cam.pitch
	var far: float = cam.distance
	var down: bool = false
	for i: int in 30:
		await _wait(0.25)
		await _press("interact", 0.1)
		if int(job.get("_hole")) >= 0:
			down = true
			break
	_say("E lets the magnet down", down)
	await _wait(4.0)
	_say("the float is read (phase %d)" % int(job.get("_phase")), int(job.get("_phase")) == 2)
	_say("the view looks into the hole (%.2f, %.1f m)" % [cam.pitch, cam.distance], cam.pitch < -0.95 and cam.distance < 6.5)
	var free: bool = false
	for way: String in ["move_back", "move_left", "move_right", "move_forward", "move_back", "move_left"]:
		var from: Vector3 = lumi.global_position
		await _press(way, 1.1)
		print("[fishing] %s: %.1f m" % [way, from.distance_to(lumi.global_position)])
		if int(job.get("_hole")) < 0:
			free = true
			break
	_say("the walking keys take him away and the line comes in", free)
	await _wait(1.5)
	_say("the view is back (%.2f of %.2f, %.1f of %.1f m)" % [cam.pitch, pitch, cam.distance, far], absf(cam.pitch - pitch) < 0.05 and absf(cam.distance - far) < 0.1)
	over = true


func _press(action: String, s: float) -> void:
	Input.action_press(action)
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(s)
	Input.action_release(action)
	var r := InputEventAction.new()
	r.action = action
	Input.parse_input_event(r)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _say(what: String, ok: bool) -> void:
	print("[fishing] %s %s" % ["ok  " if ok else "FAIL", what])
