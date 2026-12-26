extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 25%, Ribbon Mill: a tree of bent pipe with leaves cut from strip steel, as thin as paper. Lumi shakes it, and it rustles.

const CROWNS: Array[Vector3] = [Vector3(-0.75, 2.05, 0.1), Vector3(0.7, 2.25, -0.15), Vector3(0.05, 2.75, 0.1), Vector3(0.15, 1.95, 0.6)]
const LEAVES: int = 17           # on each

var _crowns: Array[Node3D] = []
var _shake: Tween


func plan() -> void:
	round_base(26.0, Vector2(1.9, 1.9))


func make() -> void:
	_crowns.clear()
	part(70, _trunk)
	for k: int in CROWNS.size():
		var n: Node3D = joint(CROWNS[k])
		part(71 + k, _crown.bind(k), n)
		_crowns.append(n)
	wall(Vector3.ZERO, Vector3(0.5, 2.0, 0.5))
	press(Vector3(0.0, 0.0, 0.9), tr("%s   shake the tree"), _shaken, 2.4)
	after()


static func _trunk(b: KitMesh.Builder) -> void:
	b.tube(Parts.RUST, PackedVector3Array([Vector3(0, -0.4, 0), Vector3(0.03, 0.7, 0.02), Vector3(-0.04, 1.4, 0.03), Vector3(0.05, 2.75, 0.1)]), 0.085, 9, 0.2)
	for k: int in CROWNS.size():
		if k != 2:
			b.tube(Parts.RUST, PackedVector3Array([Vector3(0, 1.2 + 0.1 * k, 0.03), CROWNS[k] * Vector3(0.55, 0.88, 0.55), CROWNS[k]]), 0.045, 7, 0.12)
	b.cyl(Parts.IRON, 0.5, 0.06, KitMesh.xf(Vector3(0, -0.02, 0)), 0.02, 16)
	for k: int in 6:
		b.cyl("steel", 0.035, 0.06, KitMesh.xf(Vector3(cos(k * 1.05) * 0.4, 0.04, sin(k * 1.05) * 0.4)), 0.008, 6)


## Leaves on short wires, all round.
static func _crown(b: KitMesh.Builder, k: int) -> void:
	var count: int = 7 if Parts.low() else LEAVES
	for i: int in count:
		var a: float = i * 2.399963 + k
		var up: float = lerpf(-0.45, 1.0, float(i) / (count - 1))
		var d := Vector3(cos(a) * sqrt(maxf(1.0 - up * up, 0.05)), up, sin(a) * sqrt(maxf(1.0 - up * up, 0.05)))
		var tip: Vector3 = d * (0.34 + 0.12 * (i % 3))
		b.rod(Parts.RUST, Vector3.ZERO, tip, 0.009, 4)
		Parts.leaf(b, Parts.LEAF[(i + k) % 3], KitMesh.look_y(tip, d + Vector3(0, -0.35, 0)), 0.3)


func before() -> void:
	for n: Node3D in _crowns:
		n.scale = Vector3.ONE * 0.05


func come() -> void:
	for k: int in _crowns.size():
		var tw: Tween = create_tween()
		tw.tween_property(_crowns[k], "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_rustle(CROWNS[k], 0.6)
		await rest(0.6)
	_shaken_now(0.6)
	await rest(1.4)


func after() -> void:
	for n: Node3D in _crowns:
		n.scale = Vector3.ONE


func _rustle(pos: Vector3, much: float = 1.0) -> void:
	knock("clink", 2.6, -16.0 + 4.0 * much, pos)
	knock("whoosh", 2.2, -18.0 + 4.0 * much, pos)


func _shaken() -> void:
	used()
	if Settings.reduced_motion:
		_rustle(CROWNS[0])
	else:
		_shaken_now(1.0)


func _shaken_now(much: float) -> void:
	if _shake != null and _shake.is_running():
		return
	_shake = create_tween()
	for i: int in 7:
		var s: float = much * (1.0 - i / 7.0) * (1.0 if i % 2 == 0 else -1.0)
		_shake.tween_callback(_rustle.bind(CROWNS[i % CROWNS.size()], much))
		for k: int in _crowns.size():
			var to := Vector3(0.16 * s, 0.3 * s, 0.2 * s) * (1.0 if k % 2 == 0 else -1.0)
			var tweener: PropertyTweener = _shake.tween_property(_crowns[k], "rotation", to, 0.17) if k == 0 else _shake.parallel().tween_property(_crowns[k], "rotation", to, 0.17)
			tweener.set_trans(Tween.TRANS_SINE)
	for k: int in _crowns.size():
		if k == 0:
			_shake.tween_property(_crowns[k], "rotation", Vector3.ZERO, 0.3)
		else:
			_shake.parallel().tween_property(_crowns[k], "rotation", Vector3.ZERO, 0.3)
