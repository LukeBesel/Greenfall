extends "res://planet/planets/anvil/fun/events_unit.gd"
## A row of steel drums left in a line, and the first one has begun to lean. They go over one after
## another, very slowly; the last one rings the works bell and opens a tin box.

const GAP_M: float = 0.74

var _drums: MultiMeshInstance3D
var _post: Node3D
var _feet: Array[Transform3D] = []
var _fall: float = -99.0  # which drum is falling, with its share: 3.5 is the fourth, half way
var _t: float = 0.0
var _heard: int = 0
var _line := PackedVector3Array()
var _bodies: Array[StaticBody3D] = []


func place(kept: Dictionary) -> Variant:
	var a: Vector3 = _kept_point(kept, "from")
	var need: float = int(cfg["count"]) * GAP_M + 1.5
	if a != Vector3.ZERO:
		_line = part.call("lane_between", a, _kept_point(kept, "to"))
	else:
		_line = await part.call("lane", need, need + 2.0, 0.8)
	return AnvilFun.stand(_line[0], _line[1]) if _line.size() > 3 else null


func resume_data() -> Dictionary:
	var a: Vector3 = _line[0]
	var b: Vector3 = _line[_line.size() - 1]
	return {"from": [a.x, a.y, a.z], "to": [b.x, b.y, b.z]}


func leftovers() -> Array[Vector3]:
	return [global_position, to_global(_feet[5].origin), _post.global_position]


func start() -> void:
	var one: MeshInstance3D = Props.drum()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = one.mesh
	many.instance_count = int(cfg["count"])
	_drums = MultiMeshInstance3D.new()
	_drums.multimesh = many
	_drums.material_override = one.get_active_material(0)
	_drums.visibility_range_end = Props.SEE_M
	one.free()
	add_child(_drums)
	for k: int in many.instance_count:
		var at: Vector3 = to_local(part.call("along", _line, 0.4 + k * GAP_M))
		at.x += 0.22 * sin(k * 0.55)
		_feet.append(Transform3D(Basis(Vector3.UP, 0.12 * cos(k * 0.55)), at))
		_set_drum(k, 0.0)
		_bodies.append(solid(at + Vector3(0, Props.DRUM_H * 0.5, 0), Vector3(0.5, Props.DRUM_H, 0.5)))
	_post = Props.bell_post()
	add_child(_post)
	var last: Vector3 = _feet[_feet.size() - 1].origin
	_post.position = to_local(part.call("ground_at", to_global(last + Vector3(0, 0, Props.DRUM_H + 0.62))))
	solid(_post.position + Vector3(0, 0.8, 0), Vector3(0.3, 1.6, 0.3))
	talk("hello")


## k: 0 stands, 1 lies on the next one's foot (the last: flat).
func _set_drum(k: int, share: float) -> void:
	var most: float = PI * 0.5 if k == _feet.size() - 1 else 1.13
	var lean: float = most * share * share
	var edge := Vector3(0, 0, Props.DRUM_R)  # it tips over the front of its foot
	var tip := Transform3D(Basis(Vector3.RIGHT, lean), edge) * Transform3D(Basis(), -edge)
	_drums.multimesh.set_instance_transform(k, _feet[k] * tip)


func _process(delta: float) -> void:
	if over:
		return
	_t += delta
	if _fall < 0.0:
		# The first one makes up its mind: longer and wider each time.
		var k: float = clampf(_t / float(cfg["lean_s"]), 0.0, 1.0)
		_set_drum(0, 0.32 * k * absf(sin(_t * 1.6)))
		if int(_t / 1.96) > _heard:
			_heard += 1
			sound("an_fun_drum_creak", "groan", global_position, 1.5, -12.0 + 4.0 * k)
		if k >= 1.0:
			_fall = 0.0
			_heard = 0
			talk("goes", true)
		return
	_fall += delta / float(cfg["fall_s"])
	for k: int in _feet.size():
		_set_drum(k, clampf((_fall - k) / 1.35, 0.0, 1.0))
	if int(_fall) > _heard and _heard < _feet.size():
		var at: Vector3 = to_global(_feet[_heard].origin)
		(_bodies[_heard] as StaticBody3D).queue_free()
		sound("an_fun_drum", "thud", at, 0.85 + 0.03 * _heard, -5.0)
		Vfx.burst("dust", at, Color(0.6, 0.4, 0.3, 0.45), 0.4)
		_heard += 1
	if _fall >= _feet.size() + 0.4:
		_ring()


func _ring() -> void:
	var bell: Node3D = _post.get_node("Bell")
	sound("an_fun_works_bell", "tidewell_bell", bell.global_position, 1.3, -4.0)
	var t: Tween = create_tween()
	for k: int in 5:
		t.tween_property(bell, "rotation:x", 0.5 * (1.0 - k * 0.2) * (1.0 if k % 2 else -1.0), 0.28).set_trans(Tween.TRANS_SINE)
	t.tween_property(bell, "rotation:x", 0.0, 0.3)
	create_tween().tween_property(_post.get_node("Tin/Lid"), "rotation:x", -1.9, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Lying drums are solid again, except where Lumi stands among them.
	for k: int in _feet.size():
		var mid: Vector3 = _feet[k].origin + Vector3(0, 0.3, 0.55)
		if lumi_m(to_global(mid)) > 1.3:
			solid(mid, Vector3(0.5, 0.6, 0.6))
	var saw_it: bool = lumi_m(_post.global_position) < float(cfg["near_m"]) or lumi_m(global_position) < float(cfg["near_m"])
	if saw_it:
		pay((_post.get_node("Tin") as Node3D).global_position + up() * 0.3)
		note("rang")
	end(saw_it)


func demo(snap: Callable) -> Array[String]:
	await go_to(to_global(_feet[4].origin + Vector3(2.4, 0, 0)), 0.4)
	for k: int in 120:
		if _fall > 5.0:
			break
		await wait(0.25)
	await shoot(snap, "drums", Vector3(4.6, 2.4, 0.5), Vector3(0, 0.3, 4.2))
	for k: int in 120:
		if over:
			break
		await wait(0.25)
	await shoot(snap, "drums_bell", _post.position + Vector3(3.0, 1.8, 1.8), _post.position + Vector3(0, 0.6, -1.4))
	return []
