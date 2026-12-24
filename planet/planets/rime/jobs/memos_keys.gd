extends Node
## Dev (--memos-keys, with --rime-jobs --rime-jobs-at=8): plays Relay Ridge's memos with real key presses
## instead of use_focus: E, and the walking keys on the dishes and the dial. memos.gd makes it.

const KEYS: Array[String] = ["move_left", "move_right", "move_forward", "move_back"]

var job: Node3D
var _wait: float = 0.0
var _down: bool = false
var _dial_way: float = 1.0
var _said: Dictionary = {}


func _process(delta: float) -> void:
	_wait -= delta
	if _down and _wait <= 0.0:
		Input.action_release("interact")
		_down = false
		_wait = 0.4
	if _down or _wait > 0.0:
		return
	var held: int = job.get("_held")
	if job.call("all_done") or bool(job.call("reading")) or held == 4:
		return _push(Vector2.ZERO)
	var needs: int = job.call("_unset")
	if held >= 0 and not _said.has(held):  # where the game's camera really stands, for the stage's pictures
		_said[held] = true
		_view.call_deferred(held)
	if held < 0:
		_push(Vector2.ZERO)
		_press("take")
	elif held < 3:
		if job.call("_is_good", held):
			_push(Vector2.ZERO)
			_press("let go of dish %d" % (held + 1))
		else:
			var aim: Array = job.call("_aim", held)
			var want: Array = job.call("_want", held)
			var turn: float = rad_to_deg(angle_difference(deg_to_rad(float(aim[0])), deg_to_rad(float(want[0]))))
			var tilt: float = float(want[1]) - float(aim[1])
			_push(Vector2(signf(turn) if absf(turn) > 3.0 else 0.0, signf(tilt) if absf(tilt) > 3.0 else 0.0))
	elif needs < 0:
		# To and fro over the strip as somebody who only listens; let go where words are clear.
		var at: float = job.call("_channel")
		if at >= 99.0:
			_dial_way = -1.0
		elif at <= 1.0:
			_dial_way = 1.0
		_push(Vector2.ZERO if float(job.get("_best")) >= 1.0 else Vector2(_dial_way, 0))


func _press(what: String) -> void:
	if not _said.has(what):
		_said[what] = true
		print("[memos-keys] E: %s" % what)
	Input.action_press("interact")
	_down = true
	_wait = 0.15


func _push(v: Vector2) -> void:
	var want: Array[bool] = [v.x < 0.0, v.x > 0.0, v.y > 0.0, v.y < 0.0]
	for i: int in 4:
		if want[i] and not Input.is_action_pressed(KEYS[i]):
			Input.action_press(KEYS[i])
		elif not want[i] and Input.is_action_pressed(KEYS[i]):
			Input.action_release(KEYS[i])


func _exit_tree() -> void:
	_push(Vector2.ZERO)
	Input.action_release("interact")


func _view(held: int) -> void:
	await get_tree().create_timer(1.2).timeout
	var at: Node3D = (job.get("_desk") if held == 3 else (job.get("_dishes") as Array)[held])["root"]
	var cam: Camera3D = get_viewport().get_camera_3d()
	print("[memos-keys] camera %d: %s looks along %s, fov %.0f; Lumi %s" % [held, at.to_local(cam.global_position), at.global_basis.inverse() * -cam.global_basis.z, cam.fov, at.to_local((job.call("lumi") as Node3D).global_position)])
