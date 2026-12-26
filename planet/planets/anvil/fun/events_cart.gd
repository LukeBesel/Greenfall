extends "res://planet/planets/anvil/fun/events_unit.gd"
## A loose ore cart rolls slowly across the base. Whoever comes up to it or stands in its way has
## caught it: a few Parts between the ore, and a kettle for a passenger. Nobody there: it stops at
## the far end by itself and waits a while longer.

var _line := PackedVector3Array()
var _m: float = 0.0
var _speed: float = 0.0
var _squeak: float = 0.0
var _cart: Node3D
var _left_s: float = 0.0


func place(kept: Dictionary) -> Variant:
	var a: Vector3 = _kept_point(kept, "from")
	if a != Vector3.ZERO:
		_line = part.call("lane_between", a, _kept_point(kept, "to"))
	else:
		_line = await part.call("lane", float(cfg["way_m"][0]), float(cfg["way_m"][1]), 0.95)
	return AnvilFun.stand(_line[0], _line[1]) if _line.size() > 3 else null


func resume_data() -> Dictionary:
	var a: Vector3 = _line[0]
	var b: Vector3 = _line[_line.size() - 1]
	return {"from": [a.x, a.y, a.z], "to": [b.x, b.y, b.z]}


func leftovers() -> Array[Vector3]:
	return [_cart.global_position]


func start() -> void:
	_cart = Props.cart()
	add_child(_cart)
	_left_s = float(cfg["wait_s"])
	sound("an_fun_cart_loose", "groan", _line[0], 1.2, -6.0)
	talk("hello")


func _process(delta: float) -> void:
	if over:
		return
	var at: Vector3 = _cart.global_position
	if lumi_m(at) < 1.75:
		_caught()
		return
	var left: float = _line.size() - 1.0 - _m
	if left <= 0.02:
		if _speed > 0.0:
			_speed = 0.0
			sound("an_fun_cart_stop", "clunk", at, 0.8, -4.0)
		_left_s -= delta
		if _left_s <= 0.0:
			end(false)
		return
	_speed = move_toward(_speed, minf(float(cfg["speed"]), 0.12 + left * 0.5), delta * 0.25)
	_m += _speed * delta
	var next: Vector3 = events_along(_m)
	_cart.global_transform = AnvilFun.stand(next, events_along(_m + 1.0) if left > 1.0 else next + (next - _line[0]))
	for k: int in 2:
		(_cart.get_node("Axle%d" % k) as Node3D).rotate_x(_speed * delta / 0.29)
	(_cart.get_node("Kettle") as Node3D).rotation.z = 0.05 * sin(_m * 7.0)
	_squeak -= _speed * delta
	if _squeak <= 0.0:
		_squeak = 1.82  # once a turn of the wheels
		sound("an_fun_cart_squeak", "servo", next, 1.5, -15.0)


func events_along(m: float) -> Vector3:
	return part.call("along", _line, m)


func _caught() -> void:
	end(true)
	var at: Vector3 = _cart.global_position
	sound("an_fun_cart_stop", "clunk", at, 0.8, -3.0)
	pay(at + up() * 1.2)
	note("found")
	var kettle: Node3D = _cart.get_node("Kettle")
	var hop: Tween = create_tween()
	hop.tween_property(kettle, "position:y", kettle.position.y + 0.14, 0.16).set_ease(Tween.EASE_OUT)
	hop.tween_property(kettle, "position:y", kettle.position.y, 0.2).set_ease(Tween.EASE_IN)
	hop.tween_callback(func() -> void:
		sound("an_fun_kettle", "steam_breath", kettle.global_position, 1.5, -10.0)
		Vfx.burst("steam", kettle.to_global(Vector3(0.43, 0.34, 0)), Color(1, 1, 1, 0.5), 0.3))
	hop.tween_interval(2.0)
	hop.tween_callback(talk.bind("met", true))
	var body: StaticBody3D = PropColliders.body(self, "CartBody")
	PropColliders.add_box(body, _cart.global_transform * Transform3D(Basis(), Vector3(0, 0.6, 0)), Vector3(1.1, 1.2, 1.7))


func demo(snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var from: Vector3 = _cart.global_position
	await wait(4.0)
	if _cart.global_position.distance_to(from) < 0.8:
		bad.append("did not roll")
	await shoot(snap, "cart_rolls", Vector3(3.2, 2.0, 5.5), Vector3(0, 0.7, 1.5))
	await go_to(events_along(_m + 1.5), 0.3)  # in its way
	await wait(1.0)
	await shoot(snap, "cart_caught", Vector3(-3.0, 1.8, 5.5), Vector3(0, 0.8, 2.2))
	return bad
