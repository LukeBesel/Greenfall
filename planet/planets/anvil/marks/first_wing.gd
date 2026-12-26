extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 40%, Cinder Gate. The six twisted bars from Coilworks hang on the left post.
## The other half uses the same hinges and opens the other way.

const HINGE_X: float = 1.62     # the pin on Parts.post
const OPEN: float = 1.35

var _hinge: Node3D
var _motion: Tween


func plan() -> void:
	at = yard(0.0, 0.0)  # inside the ground reserved by gateposts


func inward() -> float:
	return 1.0


func make() -> void:
	var d: float = inward()
	_hinge = joint(Vector3(-HINGE_X * d, 0.0, 0.0))
	part(100, _iron.bind(d), _hinge)
	var eye: Node3D = joint(Vector3(d * 0.78, 1.12, 0.09), _hinge)
	part(101, Parts.eye_ring.bind(0.24), eye)
	Parts.lens(eye, 0.22, Parts.glass())
	# Both panels stay open into the garden. No collision across the path.
	if d > 0.0:
		press(Vector3(-1.1, 0, 0.94), tr("%s   tap the gate"), _tap, 1.7)
	else:
		press(Vector3(1.1, 0, 0.94), tr("%s   swing the gate"), _swing_both, 1.7)
	after()


static func _iron(b: KitMesh.Builder, d: float) -> void:
	for y: float in [0.5, 1.62]:
		b.cyl(Parts.COPPER, 0.052, 0.14, KitMesh.xf(Vector3(0, y - 0.07, 0)), 0.008, 9)
		b.box("iron", Vector3(1.57, 0.085, 0.066), KitMesh.xf(Vector3(d * 0.785, y, 0)), 0.008)
	for i: int in 6:
		var x: float = d * (0.15 + 0.274 * i)
		var h: float = 1.73 + 0.07 * i
		b.box(Parts.IRON, Vector3(0.062, h - 0.18, 0.062), KitMesh.xf(Vector3(x, (h + 0.18) * 0.5, 0)), 0.008)
		b.box(Parts.IRON, Vector3(0.078, 0.26, 0.078), KitMesh.xf(Vector3(x, 1.12, 0), Vector3(0, 45, 0)), 0.008)
		var stem := Vector3(x, h, 0)
		Parts.leaf(b, Parts.LEAF[i % 3], KitMesh.xf(stem, Vector3(0, 0, -22.0 * d)), 0.2)
	b.rod(Parts.COPPER, Vector3(d * 0.16, 0.51, 0.05), Vector3(d * 1.49, 1.6, 0.05), 0.02)


func before() -> void:
	_hinge.scale.y = 0.04
	_hinge.position.y = 0.34
	_hinge.rotation.y = inward() * 0.65


func come() -> void:
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(_hinge, "scale:y", 1.0, 1.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_hinge, "position:y", 0.0, 1.3)
	await tw.finished
	knock("clink", 0.9)
	await rest(0.35)
	knock("squeak", 0.74, -10.0)
	tw = create_tween()
	tw.tween_property(_hinge, "rotation:y", inward() * OPEN, 1.3).set_trans(Tween.TRANS_SINE)
	await tw.finished
	note(3, -10.0)


func after() -> void:
	_hinge.scale = Vector3.ONE
	_hinge.position.y = 0.0
	_hinge.rotation.y = inward() * OPEN


func _tap() -> void:
	var n: int = used()
	note((n - 1) % 6, -7.0, Vector3(-1.3, 1.1, -0.8))


func _swing_both() -> void:
	used()
	knock("squeak", 0.8, -10.0)
	var other: CleanMark = marks.marks.get("first_wing")
	if other != null and other.standing and done("first_wing") and other.has_method("swing"):
		other.call("swing")
	swing()


func swing() -> void:
	if Settings.reduced_motion or (_motion != null and _motion.is_running()):
		return
	_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_motion.tween_property(_hinge, "rotation:y", inward() * 1.02, 0.85)
	_motion.tween_property(_hinge, "rotation:y", inward() * 1.46, 0.7)
	_motion.tween_property(_hinge, "rotation:y", inward() * OPEN, 0.55)
