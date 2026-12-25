extends "res://planet/planets/anvil/fun/events_unit.gd"
## A scrap magnet on a yard crane has switched itself on and swings about with whatever is made of
## metal: a bucket, a stove pipe and, when one of the crew is near, that robot too. The lever on its
## foot lets go. It gives up by itself after a while.
##
## The robot is asked over in the crew's own "hello" (sphere_crew.gd: it rolls up, then looks about,
## then works on). While it hangs, a double hangs in its place and the real one waits below, unseen.

const CALL_S: float = 8.0

var _crane: Node3D
var _jib: Node3D
var _magnet: Node3D
var _lever: Node3D
var _scrap: Node3D
var _double: RobotVisual
var _robot: Dictionary = {}
var _t: float = 0.0
var _state: String = "call"  # call, lift, hang, drop


func start() -> void:
	_crane = Props.crane()
	add_child(_crane)
	_jib = _crane.get_node("Jib")
	_magnet = _jib.get_node("Magnet")
	_lever = _crane.get_node("Lever")
	_scrap = Props.scrap()
	_magnet.add_child(_scrap)
	_scrap.position.y = -0.04
	solid(Vector3(0, 1.6, 0), Vector3(1.1, 3.2, 1.1))
	solid(Vector3(1.0, 0.5, 0), Vector3(0.4, 1.0, 0.4))
	part.on_use(_lever, 2.3, func() -> String: return tr(str(cfg["prompt"])), _let_go, func() -> bool: return _state == "hang")
	sound("an_fun_magnet_on", "charge", _magnet.global_position, 0.7, -8.0)
	_call_robot()
	if _robot.is_empty():
		_lift()
	else:
		talk("hello")


## Where the magnet hangs when it is not swinging, on the ground below it.
func _below() -> Vector3:
	return part.call("ground_at", global_transform * Vector3(0, 0, Props.JIB_M))


func _call_robot() -> void:
	var crew: SphereCrew = fun.crew()
	if crew == null:
		return
	var best: float = float(cfg["robot_m"])
	for u: Dictionary in crew.near_units():
		var bot: SphereBot = u["bot"]
		if bot == null or str(u["role"]) == "skim" or not (u["carry"] as Array).is_empty() or str(u["mode"]) not in ["idle", "go", "work"]:
			continue
		var m: float = OrbitUp.ground_dist(bot.global_position, _below())
		if m < best and not crew.is_stuck(u):
			best = m
			_robot = u
	if _robot.is_empty():
		return
	crew.greet(_robot)
	_robot["work_t"] = 1.6 - CALL_S
	(_robot["bot"] as SphereBot).go_to_point(_below())


func _has_robot() -> bool:
	return not _robot.is_empty() and is_instance_valid(_robot["bot"])


func _process(delta: float) -> void:
	if over:
		return
	_t += delta
	match _state:
		"call":
			if not _has_robot():
				_lift()
			elif OrbitUp.ground_dist((_robot["bot"] as SphereBot).global_position, _below()) < 1.0:
				_grab()
			elif _t > CALL_S - 1.0:
				_robot = {}  # it had other plans
				_lift()
		"hang":
			_jib.rotation.y = 0.55 * sin(_t * 0.5)
			_magnet.rotation.x = 0.05 * sin(_t * 1.9)
			_magnet.rotation.z = 0.06 * sin(_t * 1.5 + 1.0)
			# Something else has called the robot: it can't be in two places.
			if _t > float(cfg["hold_s"]) or (_double != null and (not _has_robot() or str(_robot["mode"]) != "hello")):
				_drop(false)


func _grab() -> void:
	var bot: SphereBot = _robot["bot"]
	_robot["work_t"] = -2.0 * float(cfg["hold_s"])  # its hello lasts until the magnet lets go
	bot.goal = Vector3.ZERO
	bot.path.clear()
	var seen: RobotVisual = bot.visual as RobotVisual
	if seen != null:
		_double = RobotVisual.new()
		_magnet.add_child(_double)
		_double.build(seen.type_id, seen.look)
		_double.global_transform = seen.global_transform
		bot.visible = false
	_lift()


func _lift() -> void:
	_state = "lift"
	sound("an_fun_magnet_clank", "clunk", _magnet.global_position, 0.7, -2.0)
	var t: Tween = create_tween()
	if _double != null:
		# Its back to the plate, a little crooked.
		t.tween_property(_double, "transform", Transform3D(Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, 0.16), Vector3(0.1, -1.32, 0.05)), 1.6) \
			.set_trans(Tween.TRANS_SINE)
	else:
		t.tween_interval(0.6)
	t.tween_callback(func() -> void:
		_state = "hang"
		_t = 0.0
		talk("robot" if _double != null else "scrap", true))


func _let_go() -> void:
	_drop(true)


func _drop(by_lumi: bool) -> void:
	if _state != "hang":
		return
	_state = "drop"
	Audio.play_at("thunk", _lever.global_position, 0.8, -3.0)
	var t: Tween = create_tween()
	t.tween_property(_lever, "rotation_degrees:x", 28.0, 0.3)
	t.parallel().tween_property(_jib, "rotation:y", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_magnet, "rotation", Vector3.ZERO, 0.6)
	var floor_y: float = (_magnet.global_transform.affine_inverse() * _below()).y
	if _double != null:
		t.tween_property(_double, "position", Vector3(0, floor_y, 0), 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.parallel().tween_property(_double, "rotation", Vector3.ZERO, 0.5)
	t.parallel().tween_property(_scrap, "position", Vector3(0.55, floor_y + 0.42, 0.75), 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func() -> void:
		_free_robot()
		sound("an_fun_scrap_drop", "impact", _below(), 1.3, -8.0)
		Vfx.burst("dust", _below(), Color(0.6, 0.4, 0.3, 0.6), 0.7)
		if by_lumi:
			pay(_below() + up() * 0.5)
			note("free_robot" if _double != null else "free")
		end(by_lumi))


func _free_robot() -> void:
	if _double != null:
		_double.visible = false
	if _has_robot():
		(_robot["bot"] as SphereBot).visible = true
		if str(_robot["mode"]) == "hello":
			_robot["work_t"] = 1.6  # shakes its head, then back to work


func _exit_tree() -> void:
	_free_robot()


func demo(snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	for k: int in 40:
		if _state == "hang":
			break
		await wait(0.5)
	print("[fun]       the magnet holds %s" % ("a " + str(_robot["type"]) if _double != null else "scrap only"))
	await wait(1.0)
	await go_to(_lever.global_position, 1.3)
	await shoot(snap, "magnet", Vector3(4.6, 2.6, 6.4), Vector3(0.2, 1.7, 1.2))
	if not pressed_e():
		bad.append("no lever to pull")
	await wait(2.5)
	if _has_robot() and not (_robot["bot"] as SphereBot).visible:
		bad.append("the robot is still hidden")
	return bad
