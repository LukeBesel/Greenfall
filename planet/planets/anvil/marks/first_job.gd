extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 50%, Cinder Gate. A face-down order plate beside the path turns over.
## The receipt stays legible after the moment and after Continue.

const INK := Color(0.15, 0.1, 0.06)
const HEIGHT: float = 1.14

var _plate: Node3D


func plan() -> void:
	at = yard(-5.9, 3.45, 0.4)
	claim("plate", at, Vector2(1.4, 1.1))


func make() -> void:
	part(110, _stand)
	_plate = joint(Vector3(0, HEIGHT, 0))
	part(111, _panel, _plate)
	Parts.words(tr("Order 1"), _plate, Vector3(0, 0.15, 0.047), 0.15, 1.42, INK)
	Parts.words(tr("Garden gate"), _plate, Vector3(0, -0.1, 0.047), 0.21, 1.42, INK)
	wall(Vector3.ZERO, Vector3(2.1, 1.5, 0.55))
	press(Vector3(0, 0, 1.0), tr("%s   read the receipt"), _read)
	after()


static func _stand(b: KitMesh.Builder) -> void:
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.99
		b.box_on("cobble", Vector3(0.4, 0.57, 0.55), Vector3(x, -0.33, 0))
		b.box_on(Parts.TIMBER, Vector3(0.14, 1.05, 0.14), Vector3(x, 0.24, 0))
		b.rod(Parts.IRON, Vector3(x * 0.84, HEIGHT, 0), Vector3(x * 1.1, HEIGHT, 0), 0.046)


static func _panel(b: KitMesh.Builder) -> void:
	b.box(Parts.BRASS, Vector3(1.76, 0.68, 0.07), KitMesh.xf(Vector3.ZERO), 0.026)
	for x: float in [-0.79, 0.79]:
		for y: float in [-0.26, 0.26]:
			Parts.ball(b, Parts.IRON, Vector3(x, y, 0.037), 0.034, 6)


func before() -> void:
	_plate.rotation.x = PI * 0.5


func come() -> void:
	knock("groan", 1.4, -11.0)
	var tw: Tween = create_tween()
	tw.tween_property(_plate, "rotation:x", -0.46, 1.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_plate, "rotation:x", -0.29, 0.48).set_trans(Tween.TRANS_SINE)
	await tw.finished
	knock("clink", 1.05, -10.0)
	await rest(0.65)


func after() -> void:
	_plate.rotation.x = -0.29


func _read() -> void:
	used()
	tell(tr("One garden gate. Paid in full with two baskets of apples."))
