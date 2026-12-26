extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 20%, Bell Moorings: WREN's chart of the sea. A left boot drifts to the left and a right one to the right, along
## two dashed lines. Two small prints on it show the way each time.

const FACE_Z: float = 0.05    # the front of the board
const MID_Y: float = 1.5

var _small: Array[Node3D] = []   # the left one, the right one


func plan() -> void:
	place = on_deck(-4.7, 4.9, 0.35)
	keep_free("chart", place, Vector2(1.7, 1.0))


func stand() -> void:
	build(_parts)
	solid(place, Vector3(2.9, 2.3, 0.3))
	for left: bool in [true, false]:
		var n: Node3D = Boots.print_node(left, Boots.YELLOW if left else Boots.RED, 1.5)
		add(n, _way(1.0, left))
		_small.append(n)
	toy(tr("%s   send both boots off"), _show_way)


## From the bottom of the chart out to one side, `u` 0..1. Whoever looks at the board has +X on the right.
func _way(u: float, left: bool) -> Transform3D:
	var s: float = -1.0 if left else 1.0
	var p := Vector3(s * (0.12 + 0.88 * u * u), MID_Y - 0.5 + 0.95 * u, FACE_Z + 0.02)
	return Transform3D(Basis(Vector3.BACK, -s * u * 0.9), p) * Boots.on_board(Vector3.ZERO)


func _parts(b: KitMesh.Builder) -> void:
	for x: float in [-1.36, 1.36]:
		b.box_on(Boots.DARK_WOOD, Vector3(0.12, 2.5, 0.12), Vector3(x, 0, -0.06), Vector3.ZERO, 0.02)
	b.box("paint:" + Boots.BLUE, Vector3(2.7, 1.7, 0.07), KitMesh.xf(Vector3(0, MID_Y, 0.01)), 0.01)
	for y: float in [-0.87, 0.87]:
		b.box(Boots.WOOD, Vector3(2.84, 0.09, 0.12), KitMesh.xf(Vector3(0, MID_Y + y, 0.01)), 0.015)
	# The islands, the first base in yellow at the bottom.
	for e: Array in [[0.0, -0.62, 0.1, Boots.YELLOW], [-0.5, -0.5, 0.07, Boots.CREAM], [0.56, -0.42, 0.06, Boots.CREAM], [-0.28, 0.05, 0.08, Boots.CREAM],
			[0.24, 0.2, 0.09, Boots.CREAM], [0.02, 0.62, 0.07, Boots.CREAM], [-0.72, 0.68, 0.06, Boots.CREAM], [0.7, 0.7, 0.06, Boots.CREAM]]:
		b.cyl("paint:" + str(e[3]), e[2], 0.03, KitMesh.xf(Vector3(e[0], MID_Y + float(e[1]), FACE_Z - 0.01), Vector3(90, 0, 0)), 0.008, 12)
	for left: bool in [true, false]:
		for k: int in 7:
			var at: Transform3D = _way(0.1 + k * 0.115, left)
			b.box("paint:" + Boots.CREAM, Vector3(0.035, 0.012, 0.075), at.translated_local(Vector3(0, -0.018, 0)), 0.003)


func play() -> void:
	busy = true
	for n: Node3D in _small:
		n.hide()
	await wait(0.6)
	await _show_way()
	busy = false


func _show_way() -> void:
	for i: int in 2:
		var n: Node3D = _small[i]
		n.show()
		var left: bool = i == 0
		create_tween().tween_method(func(u: float) -> void: n.transform = _way(u, left), 0.0, 1.0, 2.4).set_trans(Tween.TRANS_SINE)
	sound("sweep", 1.1, -12.0)
	await wait(2.5)
	sound("ding", 1.0, -10.0)
