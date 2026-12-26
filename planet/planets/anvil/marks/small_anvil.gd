extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 2%, Cinder Gate: a small anvil on a tree stump comes up beside the gateposts. Lumi strikes it, and stroke by stroke it
## gives a little tune.

const TUNE: Array[int] = [0, 2, 4, 2, 3, 1, 2, 0]
const LIFT := Vector3(0.0, 0.62, 0.0)   # the hammer over the face

var _all: Node3D
var _heap: Node3D
var _hammer: Node3D
var _stroke: Tween


func plan() -> void:
	at = yard(5.2, 3.2, -0.35)
	claim("anvil", at, Vector2(1.6, 1.5))


func make() -> void:
	_all = joint(Vector3.ZERO)
	part(10, _shape, _all)
	_hammer = joint(Vector3(0.05, 1.13, 0.0), _all)
	part(11, func(b: KitMesh.Builder) -> void:
		b.rod(Parts.TIMBER, Vector3(0.0, 0.05, 0.0), Vector3(0.0, 0.05, 0.62), 0.022, 7)
		b.box("steel", Vector3(0.2, 0.1, 0.1), KitMesh.xf(Vector3(0.0, 0.05, 0.0)), 0.015), _hammer)
	_heap = joint(Vector3.ZERO)
	part(12, func(b: KitMesh.Builder) -> void: Parts.heap(b, Vector3(0, -0.05, 0), 1.3, 1.25, 1), _heap)
	wall(Vector3.ZERO, Vector3(0.95, 1.1, 0.8))
	press(Vector3(0.0, 0.0, 0.9), tr("%s   ring the anvil"), _ring, 2.0)
	after()


static func _shape(b: KitMesh.Builder) -> void:
	b.cyl(Parts.BARK, 0.42, 1.0, KitMesh.xf(Vector3(0, -0.4, 0)), 0.03, 14)
	b.cyl(Parts.TIMBER, 0.37, 0.02, KitMesh.xf(Vector3(0, 0.595, 0)), 0.004, 14)
	b.box(Parts.DARK, Vector3(0.56, 0.1, 0.34), KitMesh.xf(Vector3(0, 0.67, 0)), 0.02)
	b.box(Parts.DARK, Vector3(0.28, 0.2, 0.2), KitMesh.xf(Vector3(0, 0.81, 0)), 0.03)
	b.box(Parts.DARK, Vector3(0.62, 0.19, 0.27), KitMesh.xf(Vector3(-0.04, 0.99, 0)), 0.02)
	b.box("steel", Vector3(0.6, 0.03, 0.25), KitMesh.xf(Vector3(-0.04, 1.095, 0)), 0.006)
	b.add(Parts.DARK, KitMesh.lathe(PackedVector3Array([Vector3(0.115, 0, 0), Vector3(0.1, 0.14, 0), Vector3(0.05, 0.31, 0), Vector3(0, 0.4, 0)]), 12), KitMesh.xf(Vector3(0.26, 1.0, 0), Vector3(0, 0, -84)))


func before() -> void:
	_heap.scale = Vector3.ONE
	_all.position.y = -0.95
	_all.rotation.x = 0.2


func come() -> void:
	dust(Vector3(0, 1.0, 0))
	knock("crunch", 0.85, -6.0)
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(_heap, "scale", Vector3(1.1, 0.1, 1.1), 1.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_all, "position:y", 0.0, 1.5).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_all, "rotation:x", 0.0, 1.5).set_delay(0.3)
	await rest(2.1)
	knock("thud", 1.0, -6.0)
	for k: int in 3:
		_strike(k * 2)
		await rest(0.6)


func after() -> void:
	_heap.scale = Vector3(1.1, 0.1, 1.1)
	_all.position.y = 0.0
	_all.rotation.x = 0.0


func _ring() -> void:
	var n: int = used()
	_strike(TUNE[(n - 1) % TUNE.size()])


func _strike(step: int) -> void:
	if Settings.reduced_motion:
		note(step, -4.0, Vector3(0, 1.1, 0))
		return
	if _stroke != null and _stroke.is_running():
		_stroke.kill()
	var down := Vector3(0.05, 1.13, 0.0)
	_stroke = create_tween()
	_stroke.tween_property(_hammer, "position", down + LIFT, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_stroke.parallel().tween_property(_hammer, "rotation:x", -0.7, 0.14)
	_stroke.tween_property(_hammer, "position", down, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_stroke.parallel().tween_property(_hammer, "rotation:x", 0.0, 0.09)
	_stroke.tween_callback(note.bind(step, -4.0, Vector3(0, 1.1, 0)))
	_stroke.tween_callback(sparks.bind(Vector3(0, 1.15, 0), 0.4))
