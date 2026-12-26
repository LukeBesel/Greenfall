extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 1%, Cinder Gate: two gateposts come up out of the cinders, with a bit of garden wall on each side and nothing
## between them. Everything else in the yard is built round them.

const POST_X: float = 2.1
const DOWN: float = 0.45

var _posts: Array[Node3D] = []
var _heaps: Array[Node3D] = []


func plan() -> void:
	at = yard(0.0, 0.0)
	claim("posts", at, Vector2(5.4, 2.2))


func make() -> void:
	_posts.clear()
	_heaps.clear()
	for k: int in 2:
		var side: float = -1.0 if k == 0 else 1.0
		var n: Node3D = joint(Vector3(side * POST_X, 0.0, 0.0))
		part(k, func(b: KitMesh.Builder) -> void:
			Parts.post(b, -side)
			Parts.wall_stub(b, side), n)
		_posts.append(n)
		var h: Node3D = joint(Vector3(side * (POST_X + 0.7), 0.0, 0.0))
		part(2 + k, func(b: KitMesh.Builder) -> void:
			Parts.heap(b, Vector3(-side * 0.7, -0.05, 0.0), 1.9, 2.3, k)
			Parts.heap(b, Vector3(side * 0.9, -0.05, 0.2), 1.7, 1.5, k + 2), h)
		_heaps.append(h)
		wall(Vector3(side * POST_X, 0.0, 0.0), Vector3(0.95, 2.5, 0.95))
		wall(Vector3(side * (POST_X + 1.2), 0.0, 0.0), Vector3(1.5, 1.2, 0.5))
	press(Vector3(-3.15, 0.0, 1.0), tr("%s   check the hinge"), _check, 1.8)
	after()


func _check() -> void:
	used(tr("There's fresh oil on the pin."))
	knock("clink", 0.8, -8.0, Vector3(-1.62, 1.62, 0.0))


## Only the two caps stick out.
func before() -> void:
	for k: int in 2:
		_heaps[k].scale = Vector3.ONE
		_posts[k].position.y = -DOWN
		_posts[k].rotation.z = 0.06 if k == 0 else -0.05


func come() -> void:
	for k: int in 2:
		var x: float = _posts[k].position.x
		dust(Vector3(x, 1.6, 0.0), 1.2)
		knock("crunch", 0.7, -5.0, Vector3(x, 1.0, 0.0))
		var tw: Tween = create_tween().set_parallel()
		tw.tween_property(_heaps[k], "scale", Vector3(1.12, 0.07, 1.12), 2.2).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_posts[k], "position:y", 0.0, 1.7).set_delay(0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_posts[k], "rotation:z", 0.0, 1.7).set_delay(0.5).set_trans(Tween.TRANS_SINE)
		await rest(1.1)
		dust(Vector3(x, 0.4, 0.9), 1.4)
	await rest(1.5)
	knock("thud", 0.8, -4.0)


## The cinders lie flat round their feet.
func after() -> void:
	for k: int in 2:
		_heaps[k].scale = Vector3(1.12, 0.07, 1.12)
		_posts[k].position.y = 0.0
		_posts[k].rotation.z = 0.0
