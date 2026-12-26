extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 10%, Furnace Row: an old signpost with two arms, "Cinder Gate" and "The garden". Both point the same way: to Cinder
## Gate, over the edge of the world. Lumi swings them, and they come back.

const ARM_Y: Array[float] = [2.28, 1.92]
const INK := Color(0.16, 0.13, 0.11)

var _post: Node3D
var _arms: Array[Node3D] = []
var _way: float = 0.0            # the turn of an arm that points to Cinder Gate
var _swing: Tween


func plan() -> void:
	round_base(32.0, Vector2(1.9, 1.9))


func make() -> void:
	_arms.clear()
	var home: Vector3 = at.basis.inverse() * (site_xf(0).origin - at.origin)
	_way = atan2(-home.z, home.x)
	_post = joint(Vector3.ZERO)
	part(40, func(b: KitMesh.Builder) -> void:
		b.rod(Parts.TIMBER, Vector3(0, -0.5, 0), Vector3(0, 2.62, 0), 0.08, 9)
		b.add(Parts.IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.13, 0, 0), Vector3(0.11, 0.05, 0), Vector3(0, 0.2, 0)]), 9), KitMesh.xf(Vector3(0, 2.6, 0)))
		for y: float in ARM_Y:
			b.cyl(Parts.IRON, 0.1, 0.05, KitMesh.xf(Vector3(0, y - 0.17, 0)), 0.01, 10), _post)
	for k: int in 2:
		var arm: Node3D = joint(Vector3(0.0, ARM_Y[k], 0.0), _post)
		part(41 + k, _arm, arm)
		var text: String = tr("Cinder Gate") if k == 0 else tr("The garden")
		Parts.words(text, arm, Vector3(0.82, 0.0, 0.055), 0.2, 1.15, INK)
		Parts.words(text, arm, Vector3(0.82, 0.0, -0.055), 0.2, 1.15, INK, Vector3(0, PI, 0))
		_arms.append(arm)
	part(43, func(b: KitMesh.Builder) -> void:
		var round_it: Array[Vector3] = []
		for k: int in 6:
			round_it.append(Vector3(cos(k * 1.05) * 0.32, 0.0, sin(k * 1.05) * 0.32))
		Parts.stones(b, "paint:#5b514b", round_it, 0.2))
	wall(Vector3.ZERO, Vector3(0.4, 2.4, 0.4), true)
	press(Vector3(0.0, 0.0, 0.7), tr("%s   turn the arms"), _turn, 2.4)
	after()


## An arm along +X, its end cut to a point.
static func _arm(b: KitMesh.Builder) -> void:
	b.box(Parts.CREAM, Vector3(1.45, 0.29, 0.06), KitMesh.xf(Vector3(0.75, 0, 0)), 0.01)
	b.box(Parts.CREAM, Vector3(0.205, 0.205, 0.06), KitMesh.xf(Vector3(1.475, 0, 0), Vector3(0, 0, 45)), 0.01)
	b.box(Parts.RUST, Vector3(1.45, 0.03, 0.07), KitMesh.xf(Vector3(0.75, 0.145, 0)), 0.005)
	b.box(Parts.RUST, Vector3(1.45, 0.03, 0.07), KitMesh.xf(Vector3(0.75, -0.145, 0)), 0.005)
	for x: float in [0.0, 0.14]:
		b.cyl("steel", 0.022, 0.09, KitMesh.xf(Vector3(x + 0.04, 0, -0.045), Vector3(90, 0, 0)), 0.004, 6)


## It lies on its side, the arms hang.
func before() -> void:
	_post.rotation = Vector3(0.0, 0.0, 1.22)
	_post.position.y = 0.12
	_arms[0].rotation = Vector3(0.0, _way, -0.7)
	_arms[1].rotation = Vector3(0.0, _way + PI, 0.5)


## Up it comes. One arm points right at once, the other one has to think.
func come() -> void:
	dust(Vector3(-1.2, 0.2, 0.0), 1.2)
	knock("groan", 1.3, -8.0)
	var tw: Tween = create_tween()
	tw.tween_property(_post, "rotation:z", 0.0, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_post, "position:y", 0.0, 1.4)
	await tw.finished
	knock("thud", 0.9, -6.0)
	tw = create_tween()
	tw.tween_property(_arms[0], "rotation:z", 0.0, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_arms[1], "rotation:z", 0.0, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await rest(1.7)
	knock("squeak", 0.55, -5.0, Vector3(0, 2, 0))
	tw = create_tween()
	tw.tween_property(_arms[1], "rotation:y", _way + 1.7, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.4)
	tw.tween_property(_arms[1], "rotation:y", _way, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	knock("clink", 0.7, -8.0, Vector3(0, 2, 0))


func after() -> void:
	_post.rotation = Vector3.ZERO
	_post.position.y = 0.0
	for arm: Node3D in _arms:
		arm.rotation = Vector3(0.0, _way, 0.0)


func _turn() -> void:
	used(tr("Both point to Cinder Gate."))
	if Settings.reduced_motion:
		knock("clink", 0.75, -8.0)
		return
	if _swing != null and _swing.is_running():
		return
	knock("squeak", 0.6, -6.0, Vector3(0, 2, 0))
	_swing = create_tween()
	_swing.tween_property(_arms[0], "rotation:y", _way + 2.4, 0.7).set_trans(Tween.TRANS_SINE)
	_swing.parallel().tween_property(_arms[1], "rotation:y", _way - 1.9, 0.8).set_trans(Tween.TRANS_SINE)
	_swing.tween_interval(0.3)
	_swing.tween_property(_arms[0], "rotation:y", _way, 1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_swing.parallel().tween_property(_arms[1], "rotation:y", _way, 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_swing.tween_callback(knock.bind("clink", 0.75, -8.0, Vector3(0, 2, 0)))
