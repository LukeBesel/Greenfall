extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 30%, Sunk Pier: a crate of left boots, packed for the other side of the sea, with a right print and a question
## mark on it. It is nearly empty once the shelf at the Ore Barge stands (tw_boot_shelf).

const LEFT_NOW: int = 3
const FULL: int = 8

var _boots: Array[Node3D] = []


func plan() -> void:
	place = on_deck(-5.6, -4.6, 0.88)
	keep_free("crate", place, Vector2(1.4, 1.0))


func stand() -> void:
	build(_parts)
	solid(place, Vector3(1.9, 0.8, 1.0))
	add(Boots.words("?", 0.26, 0.3), KitMesh.xf(Vector3(0.24, 0.31, 0.512)))
	for i: int in (LEFT_NOW if seen("tw_boot_shelf") else FULL):
		var n: Node3D = pivot(_peg(i), 0.2 * ((i * 3) % 4 - 1.5))
		hang(Boots.node(true, Boots.COLORS[(i * 2) % 5]), n, Boots.over_peg())
		_boots.append(n)
	toy(tr("%s   knock on the crate"), _knock)


func _peg(i: int) -> Vector3:
	return Vector3((i % 4 - 1.5) * 0.42, 0.82, 0.2 if i < 4 else -0.24)


func _parts(b: KitMesh.Builder) -> void:
	# The empty pegs stay behind when the shelf at the Ore Barge takes five boots.
	for i: int in FULL:
		var tip := _peg(i)
		b.rod(Boots.WOOD, Vector3(tip.x, 0.1, tip.z), tip, 0.028, 6)
	b.box_on(Boots.DARK_WOOD, Vector3(1.8, 0.08, 0.92), Vector3(0, 0.03, 0), Vector3.ZERO, 0.01)
	for z: float in [-0.47, 0.47]:
		for y: float in [0.05, 0.3]:
			b.box_on(Boots.WOOD, Vector3(1.86, 0.22, 0.05), Vector3(0, y, z), Vector3.ZERO, 0.012)
	for x: float in [-0.92, 0.92]:
		for y: float in [0.05, 0.3]:
			b.box_on(Boots.WOOD, Vector3(0.05, 0.22, 0.9), Vector3(x, y, 0), Vector3.ZERO, 0.012)
		for z: float in [-0.44, 0.44]:
			b.box_on(Boots.DARK_WOOD, Vector3(0.09, 0.56, 0.09), Vector3(x, 0, z), Vector3.ZERO, 0.012)
	b.box("paint:" + Boots.CREAM, Vector3(0.95, 0.42, 0.02), KitMesh.xf(Vector3(0, 0.29, 0.5)), 0.006)
	Boots.print_of(b, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.2, 0.29, 0.514)) * Boots.on_board(Vector3.ZERO), false, Boots.RED, 1.3)


func play() -> void:
	busy = true
	for n: Node3D in _boots:
		n.hide()
	for i: int in _boots.size():
		fall(_boots[i], 1.1, 0.34)
		await wait(0.26)
		sound("squeak", 0.75 + 0.05 * i, -10.0)
	await wait(0.4)
	busy = false


func _knock() -> void:
	sound("thunk", 1.0, -6.0)
	await wait(0.12)
	for i: int in _boots.size():
		hop(_boots[i], 0.16 + 0.05 * (i % 3), 0.34)
	await wait(0.36)
	sound("squeak", 0.8, -8.0)
