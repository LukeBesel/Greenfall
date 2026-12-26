extends "res://planet/planets/anvil/fun/events_unit.gd"
## A clockwork lunch trolley still goes its round. It rings, waits politely for anyone who comes near,
## and has one sandwich left.

var _line := PackedVector3Array()
var _cart: Node3D
var _m: float = 0.0
var _way: float = 1.0
var _speed: float = 0.0
var _rounds: int = 0
var _waited: float = 0.0
var _bell: float = 0.5
var _taken: bool = false


func place(kept: Dictionary) -> Variant:
	var a: Vector3 = _kept_point(kept, "from")
	if a != Vector3.ZERO:
		_line = part.call("lane_between", a, _kept_point(kept, "to"))
	else:
		_line = await part.call("lane", float(cfg["way_m"][0]), float(cfg["way_m"][1]), 0.8)
	return AnvilFun.stand(_line[0], _line[1]) if _line.size() > 3 else null


func resume_data() -> Dictionary:
	var a: Vector3 = _line[0]
	var b: Vector3 = _line[_line.size() - 1]
	return {"from": [a.x, a.y, a.z], "to": [b.x, b.y, b.z]}


func leftovers() -> Array[Vector3]:
	return [_cart.global_position]


func start() -> void:
	_cart = Props.trolley()
	add_child(_cart)
	part.on_use(_cart, 2.4, func() -> String: return tr(str(cfg["prompt"])), _take, func() -> bool: return not _taken and not over)
	talk("hello")


func _process(delta: float) -> void:
	if over or _taken:
		return
	var near: bool = lumi_m(_cart.global_position) < 2.6
	_waited = _waited + delta if near else maxf(0.0, _waited - delta)
	# It waits for a guest, but not for ever; and it never runs anyone over.
	var stops: bool = (near and _waited < float(cfg["patience_s"])) or lumi_m(_cart.global_position + _cart.global_basis.z * 0.8) < 1.1
	_speed = move_toward(_speed, 0.0 if stops else float(cfg["speed"]), delta * 0.8)
	_m += _way * _speed * delta
	if _m <= 0.0 or _m >= _line.size() - 1.0:
		_m = clampf(_m, 0.0, _line.size() - 1.0)
		_way = -_way
		_speed = 0.0
		_rounds += 1
		if _rounds > int(cfg["legs"]):
			end(false)
			return
	var at: Vector3 = part.call("along", _line, _m)
	var ahead: Vector3 = (_line[_line.size() - 1] - _line[0]) * _way
	var want: Basis = AnvilFun.stand(at, at + ahead).basis
	var turned: Quaternion = _cart.global_basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), minf(1.0, delta * 2.0))
	_cart.global_transform = Transform3D(Basis(turned), at)
	(_cart.get_node("Key") as Node3D).rotate_x(-delta * (0.4 + _speed * 3.0))
	_bell -= delta
	if _bell <= 0.0:
		_bell = 5.0
		_ring_bell()


func _ring_bell() -> void:
	sound("an_fun_trolley_bell", "ding", _cart.global_position, 1.7, -9.0)


func _take() -> void:
	if _taken:
		return
	_taken = true
	var cover: Node3D = _cart.get_node("Cover")
	var bite: Node3D = _cart.get_node("Sandwich")
	Audio.play_at("ding", cover.global_position, 1.3, -10.0)
	var t: Tween = create_tween()
	t.tween_property(cover, "position", cover.position + Vector3(0.0, 0.3, 0.0), 0.35).set_trans(Tween.TRANS_SINE)
	t.tween_property(cover, "position", Vector3(0.12, 0.33, 0.2), 0.45).set_trans(Tween.TRANS_SINE)
	t.tween_callback(talk.bind("offer", true))
	t.tween_interval(1.2)
	var chest: Vector3 = _cart.to_local(fun.lumi().global_position + fun.lumi().up() * 0.75)
	t.tween_property(bite, "position", bite.position.lerp(chest, 0.5) + Vector3(0, 0.35, 0), 0.3).set_ease(Tween.EASE_OUT)
	t.tween_property(bite, "position", chest, 0.3).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(bite, "scale", Vector3.ONE * 0.4, 0.3)
	t.tween_callback(func() -> void:
		bite.visible = false
		Audio.play("pop", 0.9, -8.0)
		_ring_bell())
	t.tween_interval(0.35)
	t.tween_callback(_ring_bell)
	t.tween_callback(note.bind("taken"))
	t.tween_interval(0.6)
	t.tween_callback(func() -> void:
		end(true)
		solid(_cart.position + Vector3(0, 0.55, 0), Vector3(0.75, 1.0, 0.75)))


func demo(snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var from: float = _m
	await wait(4.0)
	if absf(_m - from) < 1.0:
		bad.append("did not roll")
	await go_to(_cart.global_position, 1.5)
	await wait(1.0)
	var c: Vector3 = _cart.position
	await shoot(snap, "trolley", c + Vector3(2.0, 1.5, 3.0), c + Vector3(0, 0.6, 0))
	if not pressed_e():
		bad.append("no sandwich to take")
	await wait(1.6)
	await shoot(snap, "trolley_offer", c + Vector3(1.6, 1.6, 2.2), c + Vector3(0, 0.7, 0))
	return bad
