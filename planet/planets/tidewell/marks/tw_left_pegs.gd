extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 4%, North Quay: a drying rack with ten pegs and five boots, every one a left one. Once the first pair has been
## made (tw_first_pair) the five right ones hang behind them.

const BEAM_Y: float = 0.5
const TIP_Y: float = 1.1
const FRONT_Z: float = 0.24
const BEHIND_Z: float = -0.4

var _boots: Array[Node3D] = []


func plan() -> void:
	place = on_deck(-4.4, 20.9, 2.15)
	keep_free("rack", place, Vector2(1.9, 1.0))


func stand() -> void:
	build(_parts)
	solid(place, Vector3(3.3, 0.9, 1.1))
	for i: int in 5:
		_boots.append(_hung(i, true))
	if seen("tw_first_pair"):
		for i: int in 5:
			_boots.append(_hung(i, false))
	toy(tr("%s   count the boots"), _count)


func _peg_x(i: int) -> float:
	return (i - 2) * 0.62


func _hung(i: int, left: bool) -> Node3D:
	var n: Node3D = pivot(Vector3(_peg_x(i), TIP_Y, FRONT_Z if left else BEHIND_Z), 0.12 * (i % 3 - 1))
	return hang(Boots.node(left, Boots.COLORS[i]), n, Boots.over_peg()).get_parent() as Node3D


func _parts(b: KitMesh.Builder) -> void:
	for z: float in [FRONT_Z, BEHIND_Z]:
		b.box_on(Boots.WOOD, Vector3(3.3, 0.1, 0.16), Vector3(0, BEAM_Y - 0.1, z), Vector3.ZERO, 0.015)
		for i: int in 5:
			b.rod(Boots.DARK_WOOD, Vector3(_peg_x(i), BEAM_Y - 0.02, z), Vector3(_peg_x(i), TIP_Y, z), 0.032)
	for x: float in [-1.45, 1.45]:
		b.box_on(Boots.DARK_WOOD, Vector3(0.14, 0.4, 0.95), Vector3(x, 0, -0.08), Vector3.ZERO, 0.02)


func play() -> void:
	busy = true
	for n: Node3D in _boots:
		n.hide()
	for i: int in _boots.size():
		fall(_boots[i], 1.0, 0.4)
		await wait(0.38)
		sound("squeak", 0.8 + 0.07 * i, -9.0)
	await wait(0.4)
	busy = false


func _count() -> void:
	for i: int in _boots.size():
		hop(_boots[i], 0.2)
		sound("squeak", 0.8 + 0.06 * i, -10.0)
		await wait(0.2)
	await wait(0.3)
	if _boots.size() > 5:
		tell(tr("Five left ones and five right ones. Nobody has to hop home."))
	else:
		tell(tr("Left, left, left, left and left."))
