extends "res://planet/games/yard_game.gd"
## Beetle Bop: beetles look out of six pipes and Lumi bumps them back down by gliding up to them. Every beetle
## is a point. Now and then a rubber duck comes up: leave it be, a bump costs a point. They get quicker, but
## there is no clock: so many come up, then it is over.

const YardProps := preload("res://planet/games/yard_props.gd")
const BEETLE: String = "res://assets/critters/beetle/beetle.glb"
const DUCK: String = "rubber_duck_toy"
const MIDDLE_M: float = 5.6      # the ring's middle, past the line
const RING_M: float = 3.5
const PIPES: int = 6
const REACH_M: float = 1.5       # from a pipe's middle to Lumi's
const RISE_S: float = 0.22
const HIGH: float = 0.12         # where the beetle's feet are when it is up, over the mouth
const DEEP: float = -0.95
const BEETLE_SIZE: float = 0.8
const DUCK_EVERY: int = 6

var _pipes: Array[Dictionary] = []   # {node, up: 0..1, t: seconds left, duck, in, look}
var _left: int = 0
var _come: int = 0
var _wait: float = 1.4
var _last: int = -1


func begin() -> void:
	_left = int(def["beetles"])
	for i: int in PIPES:
		var pipe: Node3D = YardProps.pipe(i)
		add_child(pipe)
		var a: float = TAU * (i + 0.5) / PIPES
		stand(pipe, sin(a) * RING_M, MIDDLE_M - cos(a) * RING_M)
		_pipes.append({"node": pipe, "up": 0.0, "t": 0.0, "duck": false, "in": null, "open": false})
	to_line(-MIDDLE_M, -0.62, 9.0)
	games.hud.note(tr("Bump the beetles back into their pipes. Leave the ducks alone."), 4.5)
	_show()


func room_m() -> float:
	return 15.0


func _show() -> void:
	var won: bool = YardGames.won(def["id"])
	games.hud.show_points(points, tr("Beetles left: %d") % _left, (tr("Master: %d points") if won else tr("To win: %d points")) % int(def["master"] if won else def["pass"]))


## What looks out: a beetle or a duck, its feet at the origin.
func _guest(duck: bool) -> Node3D:
	var root := Node3D.new()
	if duck:
		var m := MeshInstance3D.new()
		m.mesh = AssetLib.model_mesh(DUCK)
		var box: AABB = m.mesh.get_aabb()
		var k: float = 0.8 / maxf(box.get_longest_axis_size(), 0.01)
		m.scale = Vector3.ONE * k
		m.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
		root.add_child(m)
	else:
		var body: Node3D = (load(BEETLE) as PackedScene).instantiate()
		body.scale = Vector3.ONE * BEETLE_SIZE
		body.rotation.x = 0.5  # it sits up to look about
		body.position.y = 0.35
		root.add_child(body)
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		n.set_meta("no_collide", true)
	return root


func _pop() -> void:
	var free_: Array = range(PIPES).filter(func(i: int) -> bool: return _pipes[i]["in"] == null and i != _last)
	if free_.is_empty():
		return
	var i: int = free_.pick_random()
	_last = i
	_come += 1
	var p: Dictionary = _pipes[i]
	p["duck"] = _come % DUCK_EVERY == 0
	if not p["duck"]:
		_left -= 1
	var g: Node3D = _guest(p["duck"])
	(p["node"] as Node3D).add_child(g)
	var way: Vector3 = (p["node"] as Node3D).to_local(lumi().global_position)
	g.rotation.y = atan2(-way.x, -way.z)  # it looks at him
	p["in"] = g
	p["open"] = true
	p["up"] = 0.0
	p["t"] = _pace("up_s") + RISE_S
	g.position.y = DEEP
	Audio.play("clunk", 1.5 if not p["duck"] else 1.9, -17.0)
	_show()


## From the slow first ones to the quick last ones.
func _pace(key: String) -> float:
	return lerpf(float(def[key][0]), float(def[key][1]), clampf(1.0 - _left / float(def["beetles"]), 0.0, 1.0))


func tick(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and _left > 0:
		_pop()
		_wait = _pace("gap_s")
	var busy: bool = false
	for p: Dictionary in _pipes:
		if p["in"] == null:
			continue
		busy = true
		p["t"] = float(p["t"]) - delta
		var out: bool = p["open"] and float(p["t"]) > 0.0
		p["up"] = move_toward(float(p["up"]), 1.0 if out else 0.0, delta / RISE_S * (1.0 if out else 1.4))
		var g: Node3D = p["in"]
		g.position.y = lerpf(DEEP, HIGH, smoothstep(0.0, 1.0, float(p["up"]))) + 0.03 * sin(float(p["t"]) * 7.0) * float(p["up"])
		if p["open"] and float(p["up"]) > 0.45 and _touches(p["node"]):
			_bump(p)
		if float(p["up"]) <= 0.0 and not out:
			g.queue_free()
			p["in"] = null
	if _left <= 0 and not busy:
		done = true


func _touches(pipe: Node3D) -> bool:
	return (lumi().global_position - pipe.global_position).slide(pipe.global_basis.y).length() < REACH_M


func _bump(p: Dictionary) -> void:
	p["open"] = false
	var at: Vector3 = (p["node"] as Node3D).global_position + (p["node"] as Node3D).global_basis.y * 1.5
	if p["duck"]:
		points = maxi(0, points - 1)
		Vfx.float_text(at, "-1", Color(0.96, 0.62, 0.5), 0.75, 1.0)
		Audio.play("clunk", 2.0, -8.0)
	else:
		points += 1
		say_points(at, 1)
		Audio.play("clunk", 1.2, -9.0)
	Vfx.burst("puff", at, Color(0.85, 0.85, 0.82, 0.5), 0.6)
	_show()
