extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 80%, Cinder Gate. A gnarled tree comes into blossom behind the gate.

var _crowns: Array[Node3D] = []
var _petals: Array[Node3D] = []
var _drift: Tween


func plan() -> void:
	at = yard(0.0, Parts.TREE_Z)
	claim("tree", at, Vector2(2.35, 1.5))


func make() -> void:
	part(130, _trunk)
	for i: int in Parts.BOUGHS.size():
		var n: Node3D = joint(Parts.BOUGHS[i])
		part(131 + i, _crown.bind(i), n)
		_crowns.append(n)
		if not Parts.low() or i < 2:
			var petals: Node3D = joint(Parts.BOUGHS[i])
			part(136 + i, _petal_cluster, petals, false)
			petals.visible = false
			_petals.append(petals)
	wall(Vector3.ZERO, Vector3(0.45, 1.75, 0.45))
	press(Vector3(-1.72, 0, 0.15), tr("%s   brush the blossom"), _brush, 1.9)
	after()


static func _trunk(b: KitMesh.Builder) -> void:
	var fork := Vector3(-0.08, 1.53, 0.0)
	b.tube(Parts.BARK, PackedVector3Array([Vector3(0, -0.45, 0), Vector3(0.08, 0.9, 0.04), fork]), 0.17, 10, 0.2)
	for i: int in Parts.BOUGHS.size():
		var tip: Vector3 = Parts.BOUGHS[i]
		var elbow: Vector3 = fork.lerp(tip, 0.66) - Vector3.UP * 0.24
		b.tube(Parts.BARK, PackedVector3Array([fork, elbow, tip]), 0.072, 8, 0.14)
		var root := Vector3(cos(i * 1.26), 0.0, sin(i * 1.26))
		b.rod(Parts.BARK, Vector3(0, 0.25, 0), root * 0.67, 0.054, 6)
		if not Parts.low():
			Parts.bush(b, root * 0.53, 0.22)
	b.cyl(Parts.SOIL, 0.78, 0.18, KitMesh.xf(Vector3(0, -0.13, 0)), 0.056, 16)


static func _crown(b: KitMesh.Builder, branch: int) -> void:
	AnvilKit.planting(b, Vector3(1.62, 1.28, 1.51), KitMesh.xf(Vector3.ZERO, Vector3(0, branch * 38, 0)))
	var count: int = 3 if Parts.low() else 8
	for i: int in count:
		var a: float = TAU * i / count + branch
		var p := Vector3(cos(a) * 0.71, sin(2.0 * a) * 0.26, sin(a) * 0.71)
		Parts.ball(b, Parts.BLOOM[2 if i % 3 == 0 else 0], p, 0.084, 6)


static func _petal_cluster(b: KitMesh.Builder) -> void:
	for i: int in 3:
		var p := Vector3(i * 0.23 - 0.16, 0.11 * i, 0.22 * sin(i * 2.3))
		Parts.leaf(b, Parts.BLOOM[i], KitMesh.xf(p, Vector3(24, 20, i * 42)), 0.09)


func before() -> void:
	for n: Node3D in _crowns:
		n.scale = Vector3.ONE * 0.04


func come() -> void:
	for n: Node3D in _crowns:
		var tw: Tween = create_tween()
		tw.tween_property(n, "scale", Vector3.ONE, 1.08).set_trans(Tween.TRANS_SINE)
		await rest(0.38)
	await rest(0.8)
	_scatter()
	await rest(2.6)


func after() -> void:
	for n: Node3D in _crowns:
		n.scale = Vector3.ONE


func _brush() -> void:
	used()
	_scatter()


func _scatter() -> void:
	if _drift != null and _drift.is_running():
		return
	knock("sweep", 1.38, -13.0)
	if Settings.reduced_motion:
		return
	_drift = create_tween().set_parallel()
	for i: int in _petals.size():
		var n: Node3D = _petals[i]
		n.position = Parts.BOUGHS[i] + Vector3(0, -0.4, 0.31)
		n.rotation = Vector3.ZERO
		n.visible = true
		var end := Vector3(n.position.x - 0.7, 0.07, n.position.z + 0.52)
		_drift.tween_property(n, "position", end, 1.8 + 0.15 * i).set_trans(Tween.TRANS_SINE)
		_drift.tween_property(n, "rotation", Vector3(2.2, 0.1, 3.8), 1.8 + 0.15 * i)
	_drift.chain().tween_callback(_settle)


func _settle() -> void:
	for n: Node3D in _petals:
		n.visible = false
