extends Node
## Small gestures of the robots near Lumi (awards.gd): a look up, a nod, a wave passed on. One
## at a time. It speaks only to RobotVisual's own gestures (attend, salute, nod), after
## the robot's BotLife has had its say, and never touches a robot's job. A robot is held still for
## HOLD_S at most, and only while Lumi honours him.

const HOLD_S: float = 1.8

var crew: SphereCrew
var _beats: Array[Dictionary] = []


func _init() -> void:
	name = "Moves"
	process_priority = 10  # after BotLife, which sets attend and salute each frame
	set_process(false)


func busy() -> bool:
	return not _beats.is_empty()


## beats: [{u, wait, long, look (Vector3 or Node3D), nods: [s, ..], strength, salute, hold}]
func play(beats: Array[Dictionary]) -> void:
	clear()
	for beat: Dictionary in beats:
		beat["t"] = -float(beat.get("wait", 0.0))
		beat["bot"] = beat["u"]["bot"]
		beat["nods"] = (beat.get("nods", []) as Array).duplicate()
		_beats.append(beat)
	set_process(busy())


func clear() -> void:
	for beat: Dictionary in _beats:
		_let_go(beat)
	_beats.clear()
	set_process(false)


func _process(delta: float) -> void:
	for beat: Dictionary in _beats.duplicate():
		beat["t"] = float(beat["t"]) + delta
		var t: float = beat["t"]
		if t < 0.0:
			continue
		if t > float(beat["long"]) or not is_instance_valid(beat["bot"]) or not is_same(beat["u"]["bot"], beat["bot"]):
			_let_go(beat)
			_beats.erase(beat)
			continue
		_show(beat, t)
	set_process(busy())


func _show(beat: Dictionary, t: float) -> void:
	var bot: SphereBot = beat["bot"]
	var rv: RobotVisual = bot.visual as RobotVisual
	if rv == null:
		return
	var long: float = beat["long"]
	var look: Variant = beat.get("look")
	if look is Vector3:
		rv.attend = look
	elif is_instance_valid(look):
		rv.attend = (look as Node3D).global_position + (look as Node3D).global_basis.y.normalized() * BotLife.LOOK_UP_M
	if beat.get("salute", false) and not Settings.reduced_motion:
		rv.salute = smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(long - 0.45, long, t))
	if beat.get("hold", false) and str(beat["u"]["mode"]) != "work":
		beat["held"] = true
		bot.speed = 0.0
		if not Settings.reduced_motion:
			bot.look_turn = sin(t / long * TAU * 1.5) * 1.6
	var nods: Array = beat["nods"]
	if not nods.is_empty() and t >= float(nods[0]):
		nods.pop_front()
		rv.nod((0.4 if Settings.reduced_motion else 1.0) * float(beat.get("strength", 1.0)))


## Gives a held robot his speed back, also when he lost his body or began to sweep meanwhile.
func _let_go(beat: Dictionary) -> void:
	if not beat.get("held", false):
		return
	var u: Dictionary = beat["u"]
	var speed: float = SphereRobotKinds.speed(str(u["type"]), int(u["tier"]))
	if float(u.get("spd0", 1.0)) <= 0.01:
		u["spd0"] = speed
	if is_instance_valid(beat["bot"]):
		var bot: SphereBot = beat["bot"]
		bot.look_turn = 0.0
		if bot.speed <= 0.01:
			bot.speed = speed
	if float((u["rec"] as Dictionary).get("speed", speed)) <= 0.01:
		u["rec"]["speed"] = speed
