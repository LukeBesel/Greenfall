extends "res://planet/games/throw_game.gd"
## Trash Toss: Scoopies roll to and fro across the lane with a basket on their heads. Hold the button, look,
## let go. A hit counts, a throw into the basket counts one more, and the far ones are worth more. No clock:
## twelve throws. The trash is the game's own, nothing comes out of Lumi's chest.

const BIG: float = 1.2             # as big as a Scoopie of the later levels looks beside him
const BODY_HIGH: float = 0.74    # the middle of a Scoopie over the ground
const BODY_R: float = 0.72
const LIES_S: float = 1.6

var hits: int = 0
var _rows: Array[Dictionary] = []
var _air: Array[Thrown] = []
var _lying: Array = []           # [piece, seconds]
var _t: float = 0.0


func begin() -> void:
	super()
	for r: Dictionary in def["rows"]:
		var bot := Node3D.new()
		add_child(bot)
		var body := RobotVisual.new()
		body.build("scoopie", "modern")
		body.scale = Vector3.ONE * BIG
		if body._ground != null:
			body._ground.visible = false
		bot.add_child(body)
		var basket: Node3D = YardProps.basket(int(r["points"]))
		bot.add_child(basket)
		basket.position.y = YardProps.BASKET_FOOT
		_rows.append({"def": r, "node": bot, "body": body, "basket": basket, "x": 0.0, "v": 0.0, "yaw": 0.0, "shake": 0.0})
	_roll(0.0)


## The Scoopies on their way: to and fro, slower where they turn.
func _roll(delta: float) -> void:
	_t += delta
	for r: Dictionary in _rows:
		var d: Dictionary = r["def"]
		var a: float = TAU * (_t / float(d["round_s"]) + float(d["from"]))
		var x: float = float(d["side_m"]) * sin(a)
		var v: float = float(d["side_m"]) * TAU / float(d["round_s"]) * cos(a)
		r["x"] = x
		r["v"] = v
		r["yaw"] = lerp_angle(float(r["yaw"]), -PI * 0.5 * signf(v), 1.0 - exp(-5.0 * delta)) if delta > 0.0 else -PI * 0.5 * signf(v)
		r["shake"] = maxf(0.0, float(r["shake"]) - delta * 2.2)
		var bot: Node3D = r["node"]
		stand(bot, x, float(d["m"]), r["yaw"])
		var k: float = float(r["shake"])
		(r["body"] as Node3D).rotation.z = 0.16 * k * sin(k * 22.0)
		(r["basket"] as Node3D).rotation.z = 0.24 * k * sin(k * 19.0 + 0.6)
		(r["body"] as RobotVisual).animate(absf(v), false, delta)


## Which Scoopie a piece meets between two places: [row, into the basket] or [].
func _meets(a: Vector3, b: Vector3, ahead_s: float = 0.0) -> Array:
	for r: Dictionary in _rows:
		var d: Dictionary = r["def"]
		var x: float = r["x"]
		if ahead_s > 0.0:
			x = float(d["side_m"]) * sin(TAU * ((_t + ahead_s) / float(d["round_s"]) + float(d["from"])))
		var foot: Vector3 = spot(x, float(d["m"]))
		var up: Vector3 = foot.normalized()
		var rim: Vector3 = foot + up * YardProps.RIM_HIGH
		var ha: float = (a - rim).dot(up)
		var hb: float = (b - rim).dot(up)
		if ha > 0.0 and hb <= 0.0:
			var through: Vector3 = a.lerp(b, ha / maxf(ha - hb, 0.0001))
			if (through - rim).slide(up).length() < YardProps.RIM_R:
				return [r, true]
		for part: Array in [[BODY_HIGH, BODY_R], [YardProps.RIM_HIGH - 0.2, YardProps.RIM_R]]:
			var at: Vector3 = foot + up * float(part[0])
			if Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at) < float(part[1]):
				return [r, false]
	return []


## The arc turns green while it would hit one of them as they stand now.
func would_hit(a: Vector3, b: Vector3) -> bool:
	return not _meets(a, b).is_empty()


func thrown(p: Thrown) -> void:
	_air.append(p)


func over() -> bool:
	return _air.is_empty()


func tick(delta: float) -> void:
	_roll(delta)
	super(delta)
	for p: Thrown in _air.duplicate():
		_fly(p, delta)
	for l: Array in _lying.duplicate():
		l[1] -= delta
		if float(l[1]) <= 0.0:
			Vfx.burst("puff", (l[0] as Node3D).global_position, Color(0.85, 0.85, 0.82, 0.5), 0.6)
			(l[0] as Node3D).queue_free()
			_lying.erase(l)


func _fly(p: Thrown, delta: float) -> void:
	var a: Vector3 = p.global_position
	if p.step(delta):
		p.knock(p.vel.length() / 10.0)
	var met: Array = _meets(a, p.global_position) if not p.has_meta("hit") else []
	if not met.is_empty():
		var r: Dictionary = met[0]
		var n: int = int(r["def"]["points"]) + (1 if met[1] else 0)
		points += n
		hits += 1
		r["shake"] = 1.0
		(r["body"] as RobotVisual).nod(1.3)
		var bot: Node3D = r["node"]
		say_points(bot.global_position + bot.global_basis.y * 2.3, n)
		p.set_meta("hit", true)
		if met[1]:
			Audio.play("coin", 1.1, -8.0)
			_air.erase(p)
			p.get_parent().remove_child(p)  # it rides along in the basket
			(r["basket"] as Node3D).add_child(p)
			p.position = Vector3(randf_range(-0.1, 0.1), 0.3, randf_range(-0.1, 0.1))
			p.scale = Vector3.ONE * 0.8
			p.set_physics_process(false)
			show_points()
			return
		p.vel = p.vel.bounce((p.global_position - bot.global_position).slide(p.global_position.normalized()).normalized()) * 0.35 + p.global_position.normalized() * 2.5
		Audio.play("clunk", randf_range(1.0, 1.15), -7.0)
		show_points()
	if p.still:
		_air.erase(p)
		_lying.append([p, LIES_S])
