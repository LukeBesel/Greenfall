extends "res://planet/planets/anvil/fun/events_unit.gd"
## At dusk the slag that lay in the sun cools and rings: seven stones, seven notes. Each answers when
## Lumi comes up to it; once most of them have, they sound together, and go dark.

var _stones: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _flare: Array[float] = []
var _met: Dictionary = {}
var _near: int = -1
var _t: float = 0.0
var _next: float = 2.0
var _light: OmniLight3D
var _chord: bool = false


func can_start(_site: int) -> bool:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	return sky != null and (sky.time_of_day > 0.72 or sky.time_of_day < 0.1)


func start() -> void:
	var notes: Array = cfg["notes"]
	for k: int in notes.size():
		var stone: MeshInstance3D = Props.slag(k, 0.2 + 0.045 * (notes.size() - k))
		var a: float = TAU * k / notes.size() + 0.3 * sin(k * 2.0)
		var spot: Vector3 = Vector3(cos(a), 0, sin(a)) * (1.45 + 0.4 * (k % 2))
		add_child(stone)
		stone.position = to_local(part.call("ground_at", to_global(spot)))
		_stones.append(stone)
		_mats.append(Props.lit(stone))
		_flare.append(0.0)
	_light = Props.lamp(Vector3(0, 0.7, 0), Color(1.0, 0.45, 0.16), 1.2, 6.0)
	add_child(_light)
	talk("hello")


func _sing(k: int, db: float) -> void:
	_flare[k] = 1.0
	var own: bool = Audio.has_sound("an_fun_slag_ring")
	Audio.play_at("an_fun_slag_ring" if own else "ochre_glint", _stones[k].global_position, semi(float(cfg["notes"][k])), db, 0.0, "", 8.0, 60.0)


func _process(delta: float) -> void:
	_t += delta
	var heat: float = clampf(1.0 - _t / float(cfg["cool_s"]), 0.0, 1.0)
	for k: int in _stones.size():
		_flare[k] = maxf(0.0, _flare[k] - delta * 0.7)
		_mats[k].set_shader_parameter("energy", 0.75 * heat + 0.9 * _flare[k] * (0.3 + heat))
	_light.light_energy = 1.3 * heat
	if heat <= 0.0:
		_light.visible = false
		set_process(false)
		end(false)
		return
	if _chord:
		return
	var now: int = -1
	for k: int in _stones.size():
		if lumi_m(_stones[k].global_position) < 0.95:
			now = k
	if now >= 0 and now != _near:
		_sing(now, -3.0)
		_met[now] = true
		if _met.size() >= int(cfg["enough"]):
			_together()
	_near = now
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(1.6, 3.4)
		_sing(randi() % _stones.size(), -12.0)


func _together() -> void:
	_chord = true
	var t: Tween = create_tween()
	t.tween_interval(1.2)
	for k: int in _stones.size():
		t.tween_callback(_sing.bind(k, -6.0))
		t.tween_interval(0.2)
	t.tween_interval(1.4)
	t.tween_callback(func() -> void:
		_t = maxf(_t, float(cfg["cool_s"]) * 0.7)
		talk("sang", true)
		end(true))


func demo(snap: Callable) -> Array[String]:
	await wait(1.0)
	await shoot(snap, "slag", Vector3(1.5, 2.2, 5.0), Vector3(0, 0.3, 0))
	for k: int in _stones.size():
		if _chord:
			break
		fun.lumi().place_on_sphere(_stones[k].global_position, global_basis.z)
		await wait(0.4)
	return ([] as Array[String]) if _chord else (["heard %d stones" % _met.size()] as Array[String])
