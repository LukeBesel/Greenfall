extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 90%, Bell Moorings: a pair in every size, from a thumb to a giant. The smallest but one would fit Lumi, if he
## had feet.

const SIZES: Array[float] = [0.7, 1.2, 1.8, 2.6, 3.6]
const X: Array[float] = [-1.42, -1.05, -0.5, 0.25, 1.2]
const LUMIS: int = 1

var _pairs: Array[Node3D] = []


func plan() -> void:
	place = on_deck(4.7, 4.9, -0.35)
	keep_free("sizes", place, Vector2(1.9, 1.0))


func stand() -> void:
	build(_parts)
	solid(place.translated_local(Vector3(0.72, 0, -0.05)), Vector3(1.9, 0.9, 0.6))
	for i: int in SIZES.size():
		var n: Node3D = pivot(Vector3(X[i], 0.12, 0.0))
		var apart: float = SIZES[i] * 0.075
		hang(Boots.node(true, Boots.COLORS[i], SIZES[i]), n, KitMesh.xf(Vector3(apart, 0, 0)))
		hang(Boots.node(false, Boots.COLORS[i], SIZES[i]), n, KitMesh.xf(Vector3(-apart, 0, 0)))
		_pairs.append(n)
	toy(tr("%s   try your size"), _try)


func _parts(b: KitMesh.Builder) -> void:
	for z: float in [-0.36, 0.0, 0.36]:
		b.box_on(Boots.WOOD, Vector3(3.5, 0.1, 0.34), Vector3(0, 0.02, z), Vector3.ZERO, 0.015)
	for x: float in [-1.5, 0.0, 1.5]:
		b.box_on(Boots.DARK_WOOD, Vector3(0.14, 0.05, 1.1), Vector3(x, 0, 0), Vector3.ZERO, 0.01)


func play() -> void:
	busy = true
	for n: Node3D in _pairs:
		n.hide()
	for i: int in _pairs.size():
		await grow(_pairs[i], 0.4).finished
		sound("squeak", 1.45 - 0.2 * i, -9.0)
	await _march(LUMIS)
	busy = false


## Once along the row and back, left, right, left, right.
func _march(i: int) -> void:
	var n: Node3D = _pairs[i]
	for step: int in 6:
		var foot: Node3D = n.get_child(step % 2) as Node3D
		hop(foot, 0.14, 0.2)
		var tw: Tween = create_tween()
		tw.tween_property(n, "position:z", 0.12 * (step + 1 if step < 3 else 5 - step), 0.2)
		sound("squeak", 1.2 + 0.1 * (step % 2), -11.0)
		await wait(0.24)
	n.position.z = 0.0


func _try() -> void:
	await _march(LUMIS)
	hop(_pairs[SIZES.size() - 1], 0.12, 0.5)
	await wait(0.5)
	sound("thud", 0.9, -8.0)
	tell(tr("The second pair is your size. The last one fits nobody yet."))
