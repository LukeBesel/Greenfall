extends Node
## Dev: plays the first two blocks of Melt Works' ice line with real key presses (walk, E) in the real game,
## then quits: up the steps, points, lever, a stand on the rollers, down the other side, through the gap
## between two hoppers. belts.gd adds it with --belts-keys, on top of the --rime-jobs start:
##   -- --fresh --save-dir=job_belts_keys --planet-start=rime --orbit-planet=rime --no-intro --hop-skip
##      --rime-jobs --rime-jobs-at=4 --belts-keys

const Build := preload("res://planet/planets/rime/jobs/belts_build.gd")

var job: Node3D
var _bad: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	while not job.call("due"):
		await _wait(0.5)
	for n: Node in (job.get("world") as Node).get_children():  # it has set the base up; from here on this plays
		if n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with("jobs_walk.gd"):
			n.queue_free()
	await _wait(1.0)
	var root: Node3D = job.get("_root")
	var lumi: Node3D = job.call("lumi")
	lumi.global_position = root.to_global(Vector3(0.95, 0.4, 7.5))
	await _wait(0.8)
	await _walk(Vector2(0.95, 1.6))
	_say("up the front steps with the keys, now %.2f m up" % _here().y, _here().y > 0.8)
	await _walk(Vector2(1.6, -1.2))
	var was: Array = (job.get("_turn") as Array).duplicate()
	await _press()
	_say("E turned the clear and blue arrow", (job.get("_turn") as Array)[1] != was[1])
	await _walk(Vector2(-0.8, 0.5))
	await _press()
	_say("E pulled the lever", (job.get("_on") as Array).size() == 1)
	await _until_done(1)
	_say("the first block is in", int(job.call("done_count")) == 1)
	await _walk(Vector2(1.6, -1.2))
	await _press()
	await _walk(Vector2(-0.8, 0.5))
	for k: int in 20:
		if job.call("_can_feed"):
			break
		await _wait(0.25)
	await _press()
	await _walk(Vector2(-1.3, -2.9))
	await _wait(6.0)
	var on: Array = job.get("_on")
	_say("the block waits while he stands on the rollers", on.size() == 1 and int(job.call("done_count")) == 1)
	if on.size() == 1:
		var gap: float = Vector2(on[0].node.position.x - _here().x, on[0].node.position.z - _here().z).length()
		_say("%.2f m before him" % gap, gap > 0.6)
	await _walk(Vector2(0.95, -1.0))
	await _until_done(2)
	_say("and goes on when he is off them", int(job.call("done_count")) == 2)
	await _walk(Vector2(0.95, -7.0))
	_say("down the back steps, %.2f m up" % _here().y, _here().y < 0.7 and _here().z < -6.0)
	await _walk(Vector2(8.3, -6.6))
	await _walk(Vector2(8.3, -2.2))
	await _walk(Vector2(4.9, -2.3))
	await _walk(Vector2(8.3, -2.2))
	_say("in and out between two hoppers", _here().x > 7.6)
	print("[belts-keys] %s" % ("PASS" if _bad == 0 else "%d FAILED" % _bad))
	get_tree().quit(mini(_bad, 1))


func _here() -> Vector3:
	return (job.get("_root") as Node3D).to_local((job.call("lumi") as Node3D).global_position)


func _walk(to: Vector2) -> void:
	var root: Node3D = job.get("_root")
	var cam: Node3D = ((job.get("world") as Node).get("orbit") as Node).get("cam")
	for k: int in 600:
		var h: Vector3 = _here()
		var off := Vector2(to.x - h.x, to.y - h.z)
		if off.length() < 0.35:
			break
		cam.call("reset_frame", (root.global_basis * Vector3(off.x, 0, off.y)).normalized())
		Input.action_press("move_forward", 1.0 if off.length() > 1.2 else 0.5)
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await _wait(0.5)
	print("[belts-keys]   at %s, wanted %s" % [str(_here().snapped(Vector3.ONE * 0.01)), to])


func _press() -> void:
	Input.action_press("interact")
	await _wait(0.12)
	Input.action_release("interact")
	await _wait(0.4)


func _until_done(n: int) -> void:
	for k: int in 80:
		if int(job.call("done_count")) >= n:
			return
		await _wait(0.25)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _say(what: String, ok: bool) -> void:
	_bad += 0 if ok else 1
	print("[belts-keys] %s %s" % ["ok  " if ok else "FAIL", what])
