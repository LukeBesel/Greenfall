extends "res://planet/planets/anvil/fun/events_unit.gd"
## A dead vending machine warms up, thinks it over, and drops something nobody paid for.

var _box: Node3D
var _light: OmniLight3D
var _gift: Node3D
var _t: float = 0.0
var _state: String = "warm"  # warm, ready, given


func start() -> void:
	_box = Props.vending()
	add_child(_box)
	_gift = _box.get_node("Gift")
	_light = Props.lamp(Vector3(0, 1.5, 0.9), Color(1.0, 0.78, 0.5), 0.0, 4.5)
	add_child(_light)
	solid(Vector3(0, 0.95, 0), Vector3(1.05, 1.9, 0.8))
	part.on_use(_box, 2.2, func() -> String: return tr(str(cfg["prompt"])), _take, func() -> bool: return _state == "ready")
	sound("an_fun_vending_on", "charge", global_position, 0.6, -10.0)
	talk("hello")


func _glow(k: float) -> void:
	Props.lit(_box.get_node("Panel") as MeshInstance3D).set_shader_parameter("energy", 1.25 * k)
	_light.light_energy = 1.1 * k


func _process(delta: float) -> void:
	if over:
		return
	_t += delta
	match _state:
		"warm":
			_glow(smoothstep(0.0, 4.0, _t))
			if _t > float(cfg["think_s"]):
				_state = "ready"
				_t = 0.0
				_gift.visible = true
				var rest: Vector3 = _gift.position
				_gift.position += Vector3(0, 0.16, -0.12)
				create_tween().tween_property(_gift, "position", rest, 0.22).set_ease(Tween.EASE_IN)
				sound("an_fun_vending_drop", "clunk", global_position, 1.1, -3.0)
		"ready":
			if _t > float(cfg["wait_s"]):
				_state = "given"
				_fade()
				end(false)


func _take() -> void:
	if _state != "ready":
		return
	_state = "given"
	Audio.play("pop", 1.1, -7.0)
	_gift.visible = false
	pay(_gift.global_position)
	var things: Array = cfg["things"]
	fun.say(tr(str(things[int(part.call("times", id)) % things.size()]["line"])))
	var t: Tween = create_tween()
	t.tween_interval(3.0)
	t.tween_callback(talk.bind("got", true))
	t.tween_callback(_fade)
	end(true)


## Lights out, slowly: it has done what it wanted.
func _fade() -> void:
	create_tween().tween_method(_glow, 1.0, 0.0, 6.0)


func demo(snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	for k: int in 60:
		if _state == "ready":
			break
		await wait(0.5)
	await wait(0.5)
	await go_to(global_transform * Vector3(0, 0, 1.3), 0.2)
	await shoot(snap, "vending", Vector3(2.0, 1.6, 3.8), Vector3(0, 0.95, 0.3))
	if not pressed_e():
		bad.append("nothing to take")
	return bad
