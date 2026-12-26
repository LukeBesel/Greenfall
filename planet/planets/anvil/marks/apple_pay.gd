extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 100%, Cinder Gate. Two baskets under the apple tree, just as the receipt says.
## One yellow apple can be passed between them. Its destination is saved on the press.

const BASKET_X: float = 0.94
const BASKET_Z: float = 1.34
const YELLOW := "paint:#edaf39"

var _fruit: Node3D
var _baskets: Array[Node3D] = []
var _apple: Node3D
var _pass: Tween


func plan() -> void:
	at = yard(0, Parts.TREE_Z)
	claim("pay", at.translated_local(Vector3(0, 0, BASKET_Z)), Vector2(1.67, 0.79))


func make() -> void:
	_fruit = joint(Vector3.ZERO)
	part(150, _on_tree, _fruit)
	for side: float in [-1.0, 1.0]:
		var n: Node3D = joint(Vector3(side * BASKET_X, 0, BASKET_Z))
		part(151 + _baskets.size(), _basket, n)
		_baskets.append(n)
		wall(n.position, Vector3(0.79, 0.48, 0.79), true)
	_apple = joint(_place())
	part(153, _fruit_with_leaf.bind(Vector3.ZERO, YELLOW), _apple)
	press(Vector3(0, 0, 2.35), tr("%s   pass the yellow apple"), _pass_apple, 2.05)
	after()


static func _fruit_with_leaf(b: KitMesh.Builder, pos: Vector3, color: String) -> void:
	Parts.ball(b, color, pos, 0.126, 9)
	b.rod(Parts.BARK, pos + Vector3(0, 0.1, 0), pos + Vector3(0.03, 0.19, 0), 0.012, 4)
	if not Parts.low():
		Parts.leaf(b, "paint:#759542", KitMesh.xf(pos + Vector3(0.02, 0.14, 0), Vector3(0, 10, -58)), 0.12)


static func _on_tree(b: KitMesh.Builder) -> void:
	for i: int in Parts.BOUGHS.size():
		var branch: Vector3 = Parts.BOUGHS[i]
		_fruit_with_leaf(b, branch + Vector3(-0.23, -0.52, 0.39), Parts.APPLE)
		if not Parts.low():
			_fruit_with_leaf(b, branch + Vector3(0.36, -0.52, 0.27), "paint:#c44a22")


static func _basket(b: KitMesh.Builder) -> void:
	var profile := PackedVector3Array([
		Vector3(0, -0.08, 0), Vector3(0.33, -0.08, 0), Vector3(0.45, 0.45, 1),
		Vector3(0.405, 0.45, 1), Vector3(0.38, 0.32, 0), Vector3(0, 0.32, 0)
	])
	b.add(Parts.TIMBER, KitMesh.lathe(profile, 9 if Parts.low() else 16))
	for h: float in [0.07, 0.35]:
		var r: float = 0.36 + h * 0.227
		b.add(Parts.COPPER, AnvilHubs.ring(r - 0.03, r + 0.02, h, h + 0.045, 9 if Parts.low() else 16))
	var handle := PackedVector3Array()
	for i: int in 11:
		var a: float = i * PI * 0.1
		handle.append(Vector3(0.43 * cos(a), 0.38 + 0.51 * sin(a), -0.12 * sin(a)))
	b.tube(Parts.TIMBER, handle, 0.028, 6)
	_fruit_with_leaf(b, Vector3(0, 0.45, 0), Parts.APPLE)
	for i: int in 6:
		var a: float = i * TAU / 6.0
		var p := Vector3(0.268 * cos(a), 0.445 + i % 2 * 0.034, 0.268 * sin(a))
		_fruit_with_leaf(b, p, Parts.APPLE if i % 3 != 0 else "paint:#ce602e")


func _place() -> Vector3:
	var side: float = -1.0 if int(state().get("used", 0)) % 2 == 0 else 1.0
	return Vector3(side * BASKET_X, 0.684, BASKET_Z + 0.1)


func before() -> void:
	_fruit.visible = false
	_apple.visible = false
	for n: Node3D in _baskets:
		n.visible = false
		n.position.y = -0.79


func come() -> void:
	_fruit.visible = true
	knock("sweep", 1.05, -12.0)
	await rest(0.65)
	for n: Node3D in _baskets:
		n.visible = true
		var tw: Tween = create_tween()
		tw.tween_property(n, "position:y", 0.0, 0.84).set_trans(Tween.TRANS_SINE)
		await tw.finished
		knock("thud", 1.13, -10.0, n.position)
		await rest(0.29)
	_apple.position = Parts.BOUGHS[0] + Vector3(0.06, -0.45, 0.51)
	_apple.visible = true
	var fall: Tween = create_tween()
	fall.tween_property(_apple, "position", _place(), 0.78).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await fall.finished
	knock("thud", 1.65, -10.0, _place())
	await rest(0.62)


func after() -> void:
	_fruit.visible = true
	_apple.visible = true
	_apple.position = _place()
	for n: Node3D in _baskets:
		n.visible = true
		n.position.y = 0.0


func _pass_apple() -> void:
	if _pass != null and _pass.is_running():
		return
	used()
	var target: Vector3 = _place()
	if Settings.reduced_motion:
		_apple.position = target
		knock("thud", 1.65, -10.0, target)
		return
	_pass = create_tween().set_parallel()
	_pass.tween_property(_apple, "position:x", target.x, 0.94)
	_pass.tween_property(_apple, "position:y", 1.36, 0.47).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pass.tween_property(_apple, "position:y", target.y, 0.47).from(1.36).set_delay(0.47).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_pass.chain().tween_callback(knock.bind("thud", 1.65, -10.0, target))
