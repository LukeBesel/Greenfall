extends "res://planet/games/throw_game.gd"
## Snowball Fight: Frost Plows pop up behind four walls of snow. Lumi throws as he does everywhere, and as many
## as he likes; who stays up long enough throws one back. He may move along his line to dodge it: a hit costs
## a point. So many plows pop up, then it is over.

const Snow := preload("res://planet/games/snow_props.gd")
const BEHIND_M: float = 1.35
const DOWN_M: float = -1.7
const MIDDLE_M: float = 0.8      # of a plow over the ground, when it is up
const BODY_R: float = 0.85
const POP_S: float = 0.3
const THROWS_AT: float = 0.6     # of its time up it throws back
const BACK_S: float = 1.15       # how long its snowball is on its way
const LUMI_R: float = 0.75

var _bots: Array[Dictionary] = []   # {def, node, body, up, t, s, on, thrown}
var _left: int = 0
var _come: int = 0
var _wait: float = 1.8
var _last: int = -1
var _mine: Array[Thrown] = []
var _theirs: Array[Thrown] = []


func begin() -> void:
	_left = int(def["plows"])
	super()
	for w: Dictionary in def["walls"]:
		var wall: Node3D = Snow.wall()
		add_child(wall)
		stand(wall, float(w["x"]), float(w["m"]))
		var bot := Node3D.new()
		add_child(bot)
		var body := RobotVisual.new()
		body.build("frost_plow", "modern")
		if body._ground != null:
			body._ground.visible = false
		bot.add_child(body)
		_bots.append({"def": w, "node": bot, "body": body, "up": 0.0, "t": 0.0, "s": 1.0, "on": false, "thrown": false})
		_place(_bots[-1])
	games.hud.note(Objectives.glyphs(tr("Hold {drop}, look, let go. Step aside when one comes back!")), 5.0)


func show_points() -> void:
	var won: bool = YardGames.won(def["id"])
	games.hud.show_points(points, tr("Still to come: %d") % _left, (tr("Master: %d points") if won else tr("To win: %d points")) % int(def["master"] if won else def["pass"]))


func _place(b: Dictionary) -> void:
	var w: Dictionary = b["def"]
	stand(b["node"], float(w["x"]), float(w["m"]) + BEHIND_M, PI, lerpf(DOWN_M, 0.25, smoothstep(0.0, 1.0, float(b["up"]))))
	(b["node"] as Node3D).visible = float(b["up"]) > 0.0


func _middle(b: Dictionary) -> Vector3:
	var n: Node3D = b["node"]
	return n.global_position + n.global_basis.y * MIDDLE_M


func _struck(a: Vector3, b: Vector3) -> Dictionary:
	for bot: Dictionary in _bots:
		if bot["on"] and float(bot["up"]) > 0.4:
			var at: Vector3 = _middle(bot)
			if Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at) < BODY_R:
				return bot
	return {}


func would_hit(a: Vector3, b: Vector3) -> bool:
	return not _struck(a, b).is_empty()


func _piece() -> Thrown:
	return Snow.ball(self, games.so.globe.terrain.ground)


func thrown(p: Thrown) -> void:
	left = int(def["throws"])  # snow there is enough
	_mine.append(p)


func over() -> bool:
	return false


func _pace(key: String) -> float:
	return lerpf(float(def[key][0]), float(def[key][1]), clampf(1.0 - _left / float(def["plows"]), 0.0, 1.0))


func _pop() -> void:
	var idle: Array = range(_bots.size()).filter(func(i: int) -> bool: return float(_bots[i]["up"]) <= 0.0 and i != _last)
	if idle.is_empty():
		return
	_last = idle.pick_random()
	_left -= 1
	var b: Dictionary = _bots[_last]
	b["on"] = true
	b["thrown"] = false
	b["t"] = 0.0
	b["s"] = _pace("up_s")
	Vfx.burst("puff", _middle(b), Color(0.95, 0.98, 1.0, 0.6), 0.6)
	Audio.play("blip", 0.8, -14.0)
	show_points()


func tick(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and _left > 0:
		_pop()
		_wait = _pace("gap_s")
	var busy: bool = not _mine.is_empty() or not _theirs.is_empty()
	for b: Dictionary in _bots:
		b["t"] = float(b["t"]) + delta
		if b["on"] and not b["thrown"] and float(b["t"]) > float(b["s"]) * THROWS_AT:
			_throw_back(b)
		if float(b["t"]) > float(b["s"]):
			b["on"] = false
		b["up"] = move_toward(float(b["up"]), 1.0 if b["on"] else 0.0, delta / POP_S)
		busy = busy or float(b["up"]) > 0.0
		_place(b)
		(b["body"] as RobotVisual).animate(0.0, false, delta)
	super(delta)
	for p: Thrown in _mine.duplicate():
		_fly_mine(p, delta)
	for p: Thrown in _theirs.duplicate():
		_fly_theirs(p, delta)
	if _left <= 0 and not busy:
		done = true


func _fly_mine(p: Thrown, delta: float) -> void:
	var a: Vector3 = p.global_position
	var knocked: bool = p.step(delta)
	var b: Dictionary = _struck(a, p.global_position)
	if not b.is_empty():
		var n: int = int(b["def"]["points"])
		points += n
		b["on"] = false
		(b["body"] as RobotVisual).nod(1.5)
		say_points(_middle(b) + (b["node"] as Node3D).global_basis.y * 1.4, n)
		show_points()
	if knocked or p.still or not b.is_empty():
		_mine.erase(p)
		Snow.burst(p)


## A lob that comes down where Lumi stood when it was thrown.
func _throw_back(b: Dictionary) -> void:
	b["thrown"] = true
	var p: Thrown = Snow.ball(self, games.so.globe.terrain.ground)
	p.scale = Vector3.ONE * 1.5
	var from: Vector3 = _middle(b) + (b["node"] as Node3D).global_basis.y * 1.0
	var to: Vector3 = lumi().global_position + lumi().up() * 0.8
	p.except = [_wall.get_rid()]
	p.throw_from(from, (to - from) / BACK_S + from.normalized() * Thrown.GRAVITY * BACK_S * 0.5, from)
	_theirs.append(p)
	(b["body"] as RobotVisual).nod(1.0)
	Audio.play("whoosh", 0.9, -12.0)


func _fly_theirs(p: Thrown, delta: float) -> void:
	var a: Vector3 = p.global_position
	var knocked: bool = p.step(delta)
	var him: Vector3 = lumi().global_position + lumi().up() * 0.7
	var hit: bool = Geometry3D.get_closest_point_to_segment(him, a, p.global_position).distance_to(him) < LUMI_R
	if hit:
		points = maxi(0, points - 1)
		Vfx.float_text(him + lumi().up() * 1.3, "-1", Color(0.75, 0.88, 1.0), 0.75, 1.0)
		lumi().rumble(0.2, 0.2, 0.12)
		show_points()
	if hit or knocked or p.still:
		_theirs.erase(p)
		Snow.burst(p)
