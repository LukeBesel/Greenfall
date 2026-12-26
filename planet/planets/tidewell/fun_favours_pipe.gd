extends "res://planet/planets/tidewell/fun_favours_play.gd"
## Corran Rig: water comes out of the ground, and somewhere is the valve. Pipes come out of the sand
## here and there, and fork at iron boxes. The one with water in it sweats: moss, drops, a dark ring.
## The dry ones end at a horn, a shower and a wheel that sits on nothing. The right valve is under an
## old tub. Shut, the leak becomes a bath for the birds.

const PropsB := preload("res://planet/planets/tidewell/fun_favours_props_b.gd")
const STEP_M: float = 4.6
## [node, the node it comes from, wet, what stands there]
const NODES: Array = [["j1", "leak", true, "joint"], ["d0", "leak", false, "horn"], ["j2", "j1", true, "joint"], ["d1", "j1", false, "shower"], ["v", "j2", true, "true"], ["d2", "j2", false, "loose"]]
const LEG_NEAR_M: Array = [11.0, 9.0, 11.0, 9.0, 11.0, 9.0]
const LEG_FAR_M: float = 26.0

var _leak: Node3D
var _tub: Node3D
var _valve: Node3D
var _nodes: Dictionary = {"leak": Vector3.ZERO}
var _wets: Array[Vector3] = []
var _drip: float = 0.0
var _busy: bool = false


func moment() -> bool:
	return _busy  # a second or two


func place_keys() -> Array[String]:
	return ["nodes"]


func has_room() -> bool:
	return is_done() or (_valve != null and not _wets.is_empty())


func lay_out() -> void:
	if not st().get("nodes") is Dictionary or not (st()["nodes"] as Dictionary).has("v"):
		var found: Dictionary = await _plan()
		if found.is_empty() and not is_done():
			return
		st()["nodes"] = found
	_nodes = {"leak": at}
	for k: String in st()["nodes"]:
		var v: Array = st()["nodes"][k]
		_nodes[k] = Vector3(v[0], v[1], v[2])
	if is_done():
		put(PropsB.bird_bath(), facing(at, fun.pad(site)))
		_put_valve(false)
		return
	_leak = put(PropsB.leak(), facing(at, at * 2.0 - _nodes[_first_wet()]))
	var n: int = 0
	for e: Array in NODES:
		if not _nodes.has(e[0]):
			continue
		var p: Vector3 = _nodes[e[0]]
		var from: Vector3 = _nodes[_previous(e, _nodes)]
		fun.make_room(p, 2.4)
		host.call("keep_bare", p, 1.8)
		n = _put_leg(from, p, bool(e[2]), n)
		await StoryScene.frame(self)
		if e[0] == "v":
			_put_valve(true)
		elif e[3] == "joint":
			put(PropsB.pipe_joint(true), facing(p, from))
		else:
			var end: Node3D = put(PropsB.valve_end(str(e[3]), n), facing(p, p * 2.0 - from))
			usable(_front(end), 2.1, func() -> String: return tr("turn the wheel"), _wrong.bind(end, str(e[3])), func() -> bool: return not _busy and not is_done())


func _first_wet() -> String:
	return "j1" if _nodes.has("j1") else ("j2" if _nodes.has("j2") else "v")


## A small island can miss a fork. Build the leg from the same earlier
## junction that the planner used, including on a later visit.
static func _previous(edge: Array, nodes: Dictionary) -> String:
	var key: String = edge[1]
	if key == "j2" and not nodes.has(key):
		key = "j1"
	return key if nodes.has(key) else "leak"


func _front(n: Node3D) -> Node3D:
	var foot := Node3D.new()
	n.add_child(foot)
	foot.position = Vector3(0, 0, 0.7)
	return foot


## Forks over the island. A small one has fewer dead ends. {} when there is no place for the valve.
func _plan() -> Dictionary:
	var out: Dictionary = {}
	var pts: Dictionary = {"leak": at}
	for i: int in NODES.size():
		var e: Array = NODES[i]
		var from: String = _previous(e, pts)
		var avoid: Array = pts.values()
		for o: String in pts:
			if o != from:
				avoid.append((pts[from] as Vector3).lerp(pts[o], 0.45).normalized() * at.length())  # not back along another leg
		var p: Vector3 = await host.call("spot", site, pts[from], float(LEG_NEAR_M[i]), LEG_FAR_M, 1.5, avoid)
		if p == Vector3.ZERO and e[0] == "v":
			p = await host.call("spot", site, pts[from], 7.0, 60.0, 1.5, [])
		if p != Vector3.ZERO:
			pts[e[0]] = p
			out[e[0]] = [p.x, p.y, p.z]
	return out if out.has("v") else {}


## Humps of pipe between two places; under water and under the base it stays below.
func _put_leg(from: Vector3, to: Vector3, wet: bool, n: int) -> int:
	var m: float = from.distance_to(to)
	var pieces: int = maxi(1, floori((m - 2.2) / STEP_M))
	for i: int in pieces:
		var p: Vector3 = ground(from.lerp(to, (i + 1.0) / (pieces + 1.0)))
		if not is_open(p):
			continue
		fun.make_room(p, 1.6)
		put(PropsB.pipe_piece(wet, n), facing(p, to))
		if wet:
			_wets.append(p)
		n += 1
	return n


func _put_valve(hidden: bool) -> void:
	if not _nodes.has("v"):
		return
	var p: Vector3 = _nodes["v"]
	var from: Vector3 = _nodes[_previous(NODES[4], _nodes)]
	_valve = put(PropsB.valve_end("true", 90), facing(p, p * 2.0 - from))
	if not hidden:
		return
	usable(_front(_valve), 2.1, func() -> String: return tr("shut the valve"), _shut, func() -> bool: return bool(st().get("bare", false)) and not _busy and not is_done())
	_tub = put(PropsB.tub(), facing(p, fun.pad(site)))
	if bool(st().get("bare", false)):
		_tub.global_transform = _tipped(_tub.global_transform)
		return
	usable(_tub, 2.3, func() -> String: return tr("lift the tub"), _lift_tub, func() -> bool: return not _busy and not bool(st().get("bare", false)))


## Where the tub lies once it is off the valve.
func _tipped(from: Transform3D) -> Transform3D:
	return beside(from, 1.75, -0.2, 0.6) * Transform3D(Basis(Vector3.BACK, -2.0), Vector3(0.0, 0.72, 0))


func _lift_tub() -> void:
	_busy = true
	sound(["tw_fun_tub", "groan"], 1.4, -8.0)
	var from: Transform3D = _tub.global_transform
	var to: Transform3D = _tipped(from)
	st()["bare"] = true
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void:
		var x: Transform3D = from.interpolate_with(to, v)
		x.origin += at.normalized() * sin(v * PI) * 0.8
		_tub.global_transform = x, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		sound(["thud"], 1.2, -4.0)
		Vfx.burst("dust", _tub.global_position, FxPalette.dust(0.3), 0.6)
		_busy = false)


func _turn(n: Node3D, by: float, back: bool) -> void:
	var wheel: Node3D = n.get_node("Wheel") as Node3D
	var tw: Tween = wheel.create_tween()
	tw.tween_property(wheel, "rotation:z", by, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if back:
		tw.tween_property(wheel, "rotation:z", 0.0, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## What the dry pipes were for.
func _wrong(n: Node3D, kind: String) -> void:
	_busy = true
	_turn(n, 2.4, true)
	sound(["tw_fun_valve", "servo"], 0.7, -7.0)
	later(1.5, func() -> void: _busy = false)  # then there may be a word about it
	match kind:
		"horn":
			later(0.7, func() -> void: sound(["tw_fun_fog_horn", "tidewell_bell"], 0.55, -5.0))
			later(1.6, func() -> void: hint("pipe_horn", tr("That one was the lunch horn.")))
		"shower":
			later(0.7, func() -> void:
				sound(["tw_fun_shower", "steam"], 1.3, -7.0)
				for k: int in 3:
					later(k * 0.35, func() -> void: Vfx.burst("puff", n.global_transform * Vector3(0, 1.9, 0.75), Color(0.75, 0.9, 1.0, 0.7), 0.9)))
			later(1.6, func() -> void: hint("pipe_shower", tr("The crew's shower. One puff left. It was for you.")))
		_:
			later(0.7, func() -> void: sound(["clink"], 0.7, -6.0))
			later(1.6, func() -> void: hint("pipe_loose", tr("This wheel isn't on anything. Somebody just liked wheels.")))


func _shut() -> void:
	_busy = true
	_turn(_valve, TAU * 1.5, false)
	sound(["tw_fun_valve", "servo"], 0.6, -4.0)
	later(1.1, func() -> void:
		sound(["thunk"], 0.8, -3.0)
		(_leak.get_node("Spray") as CPUParticles3D).emitting = false
		_busy = false
		host.call("finish", id, _valve.global_position)
		later(2.0, _to_bath))


## The leak is as good as a walk away: he finds the bath when he comes by.
func _to_bath() -> void:
	_leak.queue_free()
	put(PropsB.bird_bath(), facing(at, fun.pad(site)))


func poll(dt: float) -> void:
	_drip -= dt
	if _drip > 0.0 or is_done():
		return
	_drip = 1.6
	for p: Vector3 in _wets:
		if fun.near_m(p) < 6.0:
			sound(["tw_fun_drip", "tick"], 0.7, -14.0, 0.1)
			return


func demo(p: Node) -> void:
	p.call("say", "pipe: forks and ends %s, %d wet humps" % [", ".join(_nodes.keys()), _wets.size()], _nodes.has("v") and _wets.size() >= 1)
	await p.call("stand_at", at, 4.5)
	await p.call("pic", "pipe_leak")
	if not _wets.is_empty():
		await p.call("stand_at", _wets[0], 3.2)
		await p.call("pic", "pipe_wet")
	for e: Array in NODES:
		if e[2] or not _nodes.has(e[0]):
			continue
		await p.call("stand_at", _nodes[e[0]], 1.6, (_nodes[e[0]] as Vector3) * 2.0 - _nodes[_previous(e, _nodes)])
		await p.call("press")
		var turned: bool = _busy  # looked at now: a slow machine is past the second and a half after the picture
		await p.call("seconds", 0.8)
		await p.call("pic", "pipe_" + str(e[3]))
		p.call("say", "pipe: the %s is not it" % e[3], turned and not is_done())
		await p.call("until", func() -> bool: return not _busy, 5.0)
	await p.call("stand_at", _nodes["v"], 1.7, (_nodes["v"] as Vector3) * 2.0 - _nodes[_previous(NODES[4], _nodes)])
	if not bool(st().get("bare", false)):
		await p.call("press")
		await p.call("until", func() -> bool: return bool(st().get("bare", false)) and not _busy, 5.0)
		await p.call("seconds", 0.4)
	p.call("say", "pipe: the valve was under the tub: '%s'" % p.call("prompt"), str(p.call("prompt")).contains(tr("shut the valve")))
	await p.call("pic", "pipe_valve")
	await p.call("press")
	await p.call("until", is_done, 5.0)
	await p.call("seconds", 2.6)
	await p.call("stand_at", at, 3.6)
	await p.call("pic", "pipe_bath")


func half(p: Node) -> void:
	await p.call("stand_at", _nodes["v"], 1.7, (_nodes["v"] as Vector3) * 2.0 - _nodes[_previous(NODES[4], _nodes)])
	await p.call("press")
	await p.call("until", func() -> bool: return not _busy, 5.0)


func half_ok() -> bool:
	return bool(st().get("bare", false)) and _tub.global_position.distance_to(_nodes["v"]) > 1.0 and not _wets.is_empty()
