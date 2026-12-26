extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 90%, Cinder Gate. A two-seat bench made of sleepers, with a little shift bell.

var _wood: Node3D
var _bell: Node3D
var _ringing: Tween


func plan() -> void:
	at = yard(-4.42, -4.34, 0.47)
	claim("bench", at, Vector2(1.8, 1.15))


func make() -> void:
	part(145, _feet)
	_wood = joint(Vector3.ZERO)
	part(146, _slats, _wood)
	_bell = joint(Vector3(1.24, 1.68, -0.11))
	part(147, _cup, _bell)
	wall(Vector3.ZERO, Vector3(2.76, 0.92, 0.78), true)
	press(Vector3(0.82, 0, 1.02), tr("%s   ring for tea"), _ring, 2.0)
	after()


static func _feet(b: KitMesh.Builder) -> void:
	for x: float in [-1.03, 1.03]:
		b.box_on("brick", Vector3(0.3, 0.71, 0.58), Vector3(x, -0.26, 0))
		b.rod("iron", Vector3(x, 0.36, -0.23), Vector3(x, 1.12, -0.36), 0.04)
	b.tube(Parts.IRON, PackedVector3Array([Vector3(1.24, -0.2, -0.37), Vector3(1.24, 1.68, -0.37),
		Vector3(1.24, 1.68, -0.08)]), 0.04, 8, 0.09)
	if not Parts.low():
		Parts.bush(b, Vector3(-1.36, 0, -0.15), 0.33)


static func _slats(b: KitMesh.Builder) -> void:
	for i: int in 3:
		b.box(Parts.TIMBER, Vector3(2.65, 0.088, 0.22), KitMesh.xf(Vector3(0, 0.49, 0.24 * (i - 1))), 0.02)
	for i: int in 2:
		b.box(Parts.TIMBER, Vector3(2.38, 0.18, 0.075), KitMesh.xf(Vector3(0, 0.79 + 0.21 * i, -0.26 - 0.036 * i), Vector3(-10, 0, 0)), 0.015)
		for x: float in [-1.03, 1.03]:
			Parts.ball(b, Parts.IRON, Vector3(x, 0.79 + 0.21 * i, -0.22 - 0.036 * i), 0.024, 6)


static func _cup(b: KitMesh.Builder) -> void:
	var profile := PackedVector3Array([
		Vector3(0.16, -0.28, 1), Vector3(0.17, -0.26, 1), Vector3(0.12, -0.19, 0),
		Vector3(0.09, -0.08, 0), Vector3(0.04, -0.04, 1), Vector3(0, -0.04, 0)
	])
	b.add(Parts.BRASS, KitMesh.lathe(profile, 8 if Parts.low() else 16))
	b.rod("iron", Vector3.ZERO, Vector3(0, -0.36, 0), 0.014)
	Parts.ball(b, Parts.COPPER, Vector3(0, -0.33, 0), 0.055, 8)


func before() -> void:
	_wood.position.y = 0.72
	_wood.visible = false
	_bell.visible = false


func come() -> void:
	_wood.visible = true
	var tw: Tween = create_tween()
	tw.tween_property(_wood, "position:y", 0.0, 0.77).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw.finished
	knock("thud", 0.89, -9.0)
	await rest(0.55)
	_bell.visible = true
	_chime()
	await rest(1.85)


func after() -> void:
	_wood.position.y = 0.0
	_wood.visible = true
	_bell.visible = true


func _ring() -> void:
	used()
	_chime()


func _chime() -> void:
	if _ringing != null and _ringing.is_running():
		return
	knock("chime", 1.07, -8.0, _bell.position)
	if Settings.reduced_motion:
		return
	_ringing = create_tween().set_trans(Tween.TRANS_SINE)
	for angle: float in [-0.55, 0.39, -0.26, 0.13, -0.04, 0.0]:
		_ringing.tween_property(_bell, "rotation:z", angle, 0.23)
