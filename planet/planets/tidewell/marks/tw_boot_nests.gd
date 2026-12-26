extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 70%, Tern Rocks: the boots that will never find their other half are nest boxes, on three poles, with straw in them.

const HIGH: Array[float] = [1.5, 2.1, 1.75]

var _boots: Array[Node3D] = []


func plan() -> void:
	place = on_deck(-4.7, 4.9, 0.35)
	keep_free("nests", place, Vector2(1.6, 1.0))


func stand() -> void:
	build(_parts)
	for i: int in 3:
		solid(place.translated_local(Vector3(_x(i), 0, 0)), Vector3(0.24, HIGH[i], 0.24))
		var n: Node3D = pivot(Vector3(_x(i), HIGH[i] + 0.12, 0), 0.25 * (1 - i))
		hang(_nest(i), n)
		_boots.append(n)
	toy(tr("%s   look into the boots"), _look)


func _x(i: int) -> float:
	return (i - 1) * 0.95


func _parts(b: KitMesh.Builder) -> void:
	for i: int in 3:
		Boots.post(b, Vector3(_x(i), 0, 0), HIGH[i], 0.06)
		b.box_on(Boots.WOOD, Vector3(0.5, 0.08, 0.5), Vector3(_x(i), 0, 0), Vector3.ZERO, 0.02)
		b.box_on(Boots.WOOD, Vector3(0.3, 0.05, 0.7), Vector3(_x(i), HIGH[i] - 0.03, 0), Vector3(0, rad_to_deg(0.25 * (1 - i)), 0), 0.012)


## A boot on its back, its opening to the front and its toe up, straw in it and a perch before it.
func _nest(i: int) -> MeshInstance3D:
	var b := KitMesh.Builder.new(11 + i, {}, "restored")
	var size: float = 2.3
	var lying := Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	Boots.boot(b, Transform3D(lying, Vector3(0, 0.128, -0.36)), i != 1, [Boots.GREEN, Boots.PLUM, Boots.BLUE][i], size)
	for k: int in 9:
		var a: float = k * TAU / 9.0
		var from := Vector3(cos(a) * 0.08, 0.05 + sin(a) * 0.09, 0.32)
		b.rod("paint:#d9bf77", from, from + Vector3(cos(a * 2.3) * 0.08, sin(a) * 0.05 - 0.02, 0.13 + 0.03 * (k % 3)), 0.009, 4)
	b.rod(Boots.WOOD, Vector3(0, -0.1, 0.24), Vector3(0, -0.1, 0.6), 0.018)
	var n: MeshInstance3D = KitMesh.instance(b, "restored", true)
	n.visibility_range_end = Boots.FAR_M
	return n


func play() -> void:
	busy = true
	for n: Node3D in _boots:
		n.hide()
	for i: int in 3:
		await fall(_boots[i], 0.8, 0.4)
		sound("squeak", 0.9 + 0.12 * i, -9.0)
	sound("gull", 1.1, -12.0)
	busy = false


func _look() -> void:
	var n: Node3D = _boots[(used() - 1) % 3]
	var tw: Tween = create_tween()
	for a: float in [0.22, -0.12, 0.0]:
		tw.tween_property(n, "rotation:x", a, 0.18).set_trans(Tween.TRANS_SINE)
	sound("squeak", 1.1, -11.0)
	await tw.finished
	match used() % 3:
		1:
			tell(tr("Straw, a white feather, and a very good view."))
		2:
			tell(tr("Straw to the toe. Somebody likes it warm."))
		_:
			tell(tr("Half a shell. Somebody has already moved out."))
