extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 75%, the Ore Barge: a shelf of pairs for everybody. Take one, bring one.

const TIER_Y: Array[float] = [0.18, 0.98]

var _pairs: Array[Node3D] = []


func plan() -> void:
	place = on_deck(-5.4, 5.0, 2.32)
	keep_free("shelf", place, Vector2(1.6, 1.0))


func stand() -> void:
	build(_parts)
	solid(place, Vector3(2.7, 2.1, 0.7))
	add(Boots.words(tr("TAKE A PAIR, BRING A PAIR"), 0.16, 2.3), KitMesh.xf(Vector3(0, 1.98, 0.305)))
	for i: int in 6:
		@warning_ignore("integer_division")
		var n: Node3D = pivot(Vector3((i % 3 - 1) * 0.82, TIER_Y[i / 3] + 0.05, 0.02))
		hang(Boots.node(true, Boots.COLORS[i % 5]), n, KitMesh.xf(Vector3(0.14, 0, 0)))
		hang(Boots.node(false, Boots.COLORS[(i * 2 + 1) % 5]), n, KitMesh.xf(Vector3(-0.14, 0, 0)))
		_pairs.append(n)
	toy(tr("%s   tidy the shelf"), _tidy)


func _parts(b: KitMesh.Builder) -> void:
	for x: float in [-1.3, 1.3]:
		b.box_on(Boots.DARK_WOOD, Vector3(0.09, 2.12, 0.62), Vector3(x, 0, 0), Vector3.ZERO, 0.015)
	for y: float in [TIER_Y[0], TIER_Y[1], 1.76]:
		b.box_on(Boots.WOOD, Vector3(2.55, 0.06, 0.64), Vector3(0, y - 0.01, 0), Vector3.ZERO, 0.012)
	for i: int in 3:
		b.box_on(Boots.WOOD, Vector3(2.55, 0.46, 0.03), Vector3(0, 0.25 + i * 0.5, -0.31), Vector3.ZERO, 0.008)
	b.box("paint:" + Boots.CREAM, Vector3(2.62, 0.3, 0.04), KitMesh.xf(Vector3(0, 1.98, 0.28)), 0.01)


func play() -> void:
	busy = true
	for n: Node3D in _pairs:
		n.hide()
	for i: int in _pairs.size():
		await grow(_pairs[i], 0.32).finished
		sound("squeak", 0.85 + 0.07 * i, -10.0)
	sound("ding", 1.0, -9.0)
	busy = false


func _tidy() -> void:
	for i: int in _pairs.size():
		hop(_pairs[i], 0.1, 0.3)
		var tw: Tween = create_tween()
		tw.tween_property(_pairs[i], "rotation:y", 0.25 if i % 2 == 0 else -0.25, 0.14)
		tw.tween_property(_pairs[i], "rotation:y", 0.0, 0.16)
		sound("thunk", 1.2 + 0.05 * i, -13.0)
		await wait(0.18)
	await wait(0.2)
	sound("ding", 1.1, -10.0)
