extends "res://planet/planets/anvil/fun/events_unit.gd"
## An old flue clears its throat twice and blows one perfectly round ring of soot. It grows, drifts
## over the base after Lumi, and settles on the ground around him, or wherever it runs out of breath.

const SMOKE: Shader = preload("res://planet/planets/anvil/fun/events_ring.gdshader")

var _flue: Node3D
var _ring: MeshInstance3D
var _mat: ShaderMaterial
var _t: float = -99.0
var _size: float = 0.3
var _high: float = 0.0  # over the ground
var _landing: float = -1.0


func leftovers() -> Array[Vector3]:
	return [global_position, _ring.global_position]


func start() -> void:
	_flue = Props.flue()
	add_child(_flue)
	solid(Vector3(0, 1.6, 0), Vector3(0.9, 3.2, 0.9))
	var t: Tween = create_tween()
	for k: int in 2:
		t.tween_interval(1.4)
		t.tween_callback(_cough.bind(0.5 + 0.35 * k))
	t.tween_callback(talk.bind("hello"))
	t.tween_interval(2.4)
	t.tween_callback(_blow)


func _top() -> Vector3:
	return _flue.global_transform * Vector3(0, Props.FLUE_Y, 0)


func _cough(much: float) -> void:
	sound("an_fun_flue_cough", "engine_cough", _top(), 0.8, -5.0)
	Vfx.burst("steam", _top(), Color(0.16, 0.14, 0.13, 0.7), much)
	var lid: Node3D = _flue.get_node("Lid")
	var t: Tween = create_tween()
	t.tween_property(lid, "rotation:x", -0.7 * much - 0.2, 0.09)
	t.tween_property(lid, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE)


func _blow() -> void:
	(_flue.get_node("Lid") as Node3D).rotation.x = -1.7
	sound("an_fun_flue_ring", "air_out", _top(), 0.7, -5.0)
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()  # radius 1 to the middle of the smoke
	torus.inner_radius = 0.8
	torus.outer_radius = 1.2
	torus.rings = 48
	torus.ring_segments = 14
	_ring.mesh = torus
	_mat = ShaderMaterial.new()
	_mat.shader = SMOKE
	_ring.material_override = _mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_high = Props.FLUE_Y
	_ring.global_position = _top()
	_ring.scale = Vector3.ONE * _size
	_t = 0.0


func _process(delta: float) -> void:
	if _t < 0.0 or over:
		return
	_t += delta
	var at: Vector3 = _ring.global_position
	var u: Vector3 = at.normalized()
	if _landing < 0.0:
		_size = move_toward(_size, 1.55, delta * 0.16)
		var him: Vector3 = fun.lumi().global_position
		var way: Vector3 = (him - at).slide(u)
		var over_him: bool = way.length() < 0.35
		if _t > 2.0:
			at += way.limit_length(1.0) * minf(float(cfg["drift"]), 0.2 * (_t - 2.0)) * delta
		var tired: bool = _t > float(cfg["float_s"])
		_high = move_toward(_high, 0.12 if (over_him and _t > 6.0) or tired else maxf(2.6, Props.FLUE_Y + 0.6 - _t * 0.05), delta * 0.42)
		var g: Vector3 = part.call("ground_at", at)
		at = g + g.normalized() * (_high + 0.05 * sin(_t * 1.3))
		if _high <= 0.13:
			_landing = 0.0
			_land(at.distance_to(him) < 0.9)
	_ring.global_transform = Transform3D(SphereGrid.frame(at).scaled(Vector3(_size, _size * 0.8, _size)), at)


func _land(round_him: bool) -> void:
	# What stays is the soot: the same circle, flat on the ground.
	var g: Vector3 = part.call("ground_at", _ring.global_position)
	var b := KitMesh.Builder.new(8139, {}, "repaired")
	b.add("paint:#1d1a19", AnvilHubs.ring(_size - 0.1, _size + 0.1, -0.05, 0.022, 48))
	var soot: MeshInstance3D = Props.done(b, "Soot")
	soot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(soot)
	soot.global_transform = Transform3D(SphereGrid.frame(g), g)
	sound("an_fun_soot_lands", "air_out", g, 1.5, -12.0)
	var t: Tween = create_tween()
	t.tween_method(func(k: float) -> void: _mat.set_shader_parameter("thick", k), 1.0, 0.0, 1.6)
	t.tween_callback(func() -> void: _ring.visible = false)
	if round_him:
		talk("round", true)
	end(round_him)


func demo(snap: Callable) -> Array[String]:
	for k: int in 60:
		if _t > 5.0:
			break
		await wait(0.25)
	await shoot(snap, "ring_drifts", Vector3(3.5, 1.4, 8.0), to_local(_ring.global_position) * 0.6 + Vector3(0, 1.0, 0))
	for k: int in 160:
		if over:
			break
		await wait(0.5)
	await shoot(snap, "ring_lands", to_local(fun.lumi().global_position) + Vector3(1.5, 3.2, 3.6), to_local(fun.lumi().global_position) + Vector3(0, 0.3, 0))
	return []
