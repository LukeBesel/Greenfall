extends Node
## Dev: `--shaft-keys` with `--rime-jobs --rime-jobs-at=5` (jobs_walk.gd): once Lumi has the winder's lever,
## real presses of the walking keys and of E, as a player's. Prints `[shaft-keys] ok / FAIL`.

var job: Node3D


func run(of: Node3D) -> void:
	job = of
	name = "ShaftKeys"
	job.add_child(self)
	job.set("_check", self)
	var rules: RefCounted = job.get("rules")
	var lumi: Node3D = job.call("lumi")
	var world: Node = job.get("world")
	var own: Camera3D = (world.get("orbit").get("cam") as SphereCam).camera
	await _s(0.8)
	_say("the view is down the shaft", get_viewport().get_camera_3d() == (job.get("_set") as Node3D).get("cam"))
	var y: float = rules.get("y")
	await _press("move_back", 1.2)
	_say("back lets the lamp down: %.1f to %.1f m" % [y, rules.get("y")], float(rules.get("y")) > y + 2.0)
	y = rules.get("y")
	await _press("move_forward", 0.8)
	_say("forward winds it up: %.1f to %.1f m" % [y, rules.get("y")], float(rules.get("y")) < y - 1.0)
	await _press("move_right", 0.6)
	_say("right turns it: %.0f degrees" % rules.get("turn"), float(rules.get("turn")) > 10.0)
	await _press("jump", 0.1)
	_say("no hop at the lever", not (lumi.get("sphere_motor") as SphereMotor).hopping)
	await _press("interact", 0.1)
	await _s(1.2)
	_say("E lets go", int(job.get("mode")) == 0 and get_viewport().get_camera_3d() == own)
	_say("the sled may have E again", not lumi.has_meta("aboard"))
	# jobs_walk.gd stands him at the marker again and again; here he stands where a player would.
	var stand: Node3D = job.get("_stand")
	var most: float = 0.0
	for way: String in ["move_left", "move_right", "move_back"]:
		lumi.global_position = stand.global_position + stand.global_basis.z * 2.0 + stand.global_basis.y * 0.3
		await _s(0.4)
		var from: Vector3 = lumi.global_position
		Input.action_press(way)
		await _s(0.7)
		Input.action_release(way)
		most = maxf(most, from.distance_to(lumi.global_position))
		print("[shaft-keys]   %s: %.1f m, speed %.1f x %.1f" % [way, from.distance_to(lumi.global_position), (lumi.get("sphere_motor") as SphereMotor).speed, (lumi.get("sphere_motor") as SphereMotor).speed_mult])
	_say("Lumi walks again: %.1f m" % most, most > 1.0)
	queue_free()


func _press(action: String, s: float) -> void:
	Input.action_press(action)
	await _s(s)
	Input.action_release(action)
	await _s(0.3)


func _s(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _say(what: String, ok: bool) -> void:
	print("[shaft-keys] %s %s" % ["ok  " if ok else "FAIL", what])
