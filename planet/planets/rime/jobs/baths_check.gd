extends Node
## Dev: plays the baths in the real game with real key presses, and checks that the legs and the view are
## given back. The usual walk (jobs_walk.gd) flies there; --baths-check hands over to this, which then quits:
##   -- --fresh --planet-start=rime --orbit-planet=rime --no-intro --hop-skip --rime-jobs --rime-jobs-at=1 --baths-check

var _fails: int = 0


func _init() -> void:
	name = "Check"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var game: Node3D = get_parent()
	var world: Node = game.get("world")
	for n: Node in world.get_children():
		if n.get_script() == load("res://planet/planets/rime/jobs/jobs_walk.gd"):
			n.queue_free()  # it would carry Lumi off in the middle of this
	await _wait(3.0)
	var lumi: Patch = world.get("patch")
	var cam: SphereCam = (world.get("orbit") as SliceOrbit).cam
	var hold: Node3D = game.get("_baths")[0].hold
	var stand: Transform3D = game.get("_baths")[0].stand.global_transform
	var inv: Transform3D = stand.affine_inverse()
	lumi.place_on_sphere(hold.global_position, stand.basis.x)
	await _wait(1.0)
	var pitch: float = cam.pitch
	await _press("interact")
	_say("E takes hold", int(game.get("_held")) == 0)
	await _wait(1.8)
	var at: Vector3 = inv * lumi.global_position
	var eye: Vector3 = inv * cam.camera.global_position
	_say("he stands at the hot wheel %.2v" % at, absf(at.x - 0.73) < 0.25 and absf(at.z + 1.1) < 0.3)
	_say("the view is behind him and above %.2v" % eye, eye.z < -4.0 and eye.y > 2.5 and absf(eye.x + 0.75) < 1.0)
	await _press("move_right")
	await _wait(0.9)
	at = inv * lumi.global_position
	_say("right: over to the cold wheel %.2v" % at, absf(at.x + 0.73) < 0.25)
	Input.action_press("move_back")
	await _wait(2.0)
	Input.action_release("move_back")
	_say("back, held: shut, and it stops there %s" % [game.get("rules").taps[0]], int(game.get("rules").taps[0][1]) == 0)
	_say("he has not walked off", (inv * lumi.global_position).distance_to(at) < 0.3)
	await _press("jump")
	await _wait(0.3)
	_say("no jump at the taps", (inv * lumi.global_position).y < 0.6)
	await _press("interact")
	_say("E lets go", int(game.get("_held")) < 0 and lumi.sphere_motor.speed_mult > 0.0 and lumi.sphere_motor.can_jump and cam.target == lumi and not lumi.has_meta("aboard"))
	Input.action_press("move_back")
	await _wait(0.8)
	Input.action_release("move_back")
	await _wait(0.4)
	_say("he walks again: %.1f m" % (inv * lumi.global_position).distance_to(at), (inv * lumi.global_position).distance_to(at) > 1.0)
	_say("the view's slope is back", absf(cam.pitch - pitch) < 0.05)
	lumi.place_on_sphere(hold.global_position, stand.basis.z)
	await _wait(0.5)
	await _press("interact")
	lumi.place_on_sphere(stand * Vector3(3.0, 0, -9.0), stand.basis.z)  # carried off (a rescue, the rocket)
	await _wait(0.4)
	_say("carried off: let go by itself", int(game.get("_held")) < 0 and lumi.sphere_motor.speed_mult > 0.0 and cam.target == lumi)
	var turns: int = 0
	while not (game.call("focus") as Dictionary).is_empty() and turns < 90:
		turns += 1
		var k: int = int((game.call("focus") as Dictionary)["bath"])
		if int(game.get("_held")) < 0:
			lumi.place_on_sphere((game.call("focus") as Dictionary)["pos"], stand.basis.z)
			await _wait(0.6)
			await _press("interact")
			print("[baths] E at bath %d: held %d" % [k, int(game.get("_held"))])
			await _wait(0.4)
			continue
		var todo: Array = game.get("rules").call("next_click", int(game.get("_held")))
		if todo.is_empty() or float(game.get("_off")) >= 0.0:
			if todo.is_empty() and k != int(game.get("_held")) and float(game.get("_off")) < 0.0:
				await _press("interact")
			await _wait(0.6)
			continue
		if int(game.get("_tap")) != int(todo[0]):
			await _press("move_left" if int(todo[0]) == 0 else "move_right")
		await _press("move_forward" if int(todo[1]) > 0 else "move_back")
	print("[baths] taps %s" % [game.get("rules").taps])
	_say("all three right with the keys alone", bool(game.call("all_done")))
	await _wait(6.0)
	_say("and he is free at the end", int(game.get("_held")) < 0 and lumi.sphere_motor.speed_mult > 0.0 and cam.target == lumi)
	print("[baths] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _press(action: String) -> void:
	Input.action_press(action)
	await _wait(0.12)
	Input.action_release(action)
	await _wait(0.1)


func _say(what: String, ok: bool) -> void:
	_fails += 0 if ok else 1
	print("[baths] %s %s" % ["ok  " if ok else "FAIL", what])
