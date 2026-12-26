extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 10%, the Ore Barge: WREN measures the rain with a left boot. A big one stands on a stump before a board with
## strokes on it, and a stick with a flag floats in it.

const STUMP: float = 0.62
const BIG: float = 2.6

var _stick: Node3D


func plan() -> void:
	place = on_deck(-5.6, -4.6, 0.88)
	keep_free("rain", place, Vector2(1.1, 1.1))


func stand() -> void:
	build(_parts)
	solid(place, Vector3(0.7, 1.5, 0.7))
	_stick = pivot(Vector3(0, STUMP + 0.45, Boots.SHAFT_Z * BIG))
	hang(_flag(), _stick)
	toy(tr("%s   look into the boot"), _look)


func _parts(b: KitMesh.Builder) -> void:
	b.cyl(Boots.DARK_WOOD, 0.36, STUMP, Transform3D.IDENTITY, 0.04, 14)
	Boots.boot(b, KitMesh.xf(Vector3(0, STUMP, 0)), true, Boots.BLUE, BIG)
	# The board behind it, and a stroke for every quarter of a boot.
	for x: float in [-0.36, 0.36]:
		b.box_on(Boots.DARK_WOOD, Vector3(0.08, 1.75, 0.08), Vector3(x, 0, -0.44), Vector3.ZERO, 0.01)
	b.box_on("paint:" + Boots.CREAM, Vector3(0.72, 1.15, 0.05), Vector3(0, 0.6, -0.4), Vector3.ZERO, 0.01)
	for i: int in 9:
		var long: float = 0.24 if i % 4 == 0 else 0.13
		b.box("paint:" + Boots.BLUE, Vector3(long, 0.025, 0.012), KitMesh.xf(Vector3(0.34 - long * 0.5, 0.68 + i * 0.12, -0.37)), 0.004)


func _flag() -> MeshInstance3D:
	var b := KitMesh.Builder.new(5, {}, "restored")
	b.rod(Boots.WOOD, Vector3.ZERO, Vector3(0, 0.95, 0), 0.02)
	b.box("paint:" + Boots.RED, Vector3(0.24, 0.15, 0.02), KitMesh.xf(Vector3(0.13, 0.86, 0)), 0.006)
	var n: MeshInstance3D = KitMesh.instance(b, "restored", true)
	n.visibility_range_end = Boots.FAR_M
	return n


func play() -> void:
	busy = true
	_stick.position.y = -0.45
	drip(Vector3(0, 2.6, 0), 6, 1.2)
	await wait(0.6)
	var tw: Tween = create_tween()
	tw.tween_property(_stick, "position:y", 0.0, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	sound("ding", 0.9, -8.0)
	busy = false


func _look() -> void:
	var tw: Tween = create_tween()
	for y: float in [0.12, -0.08, 0.05, 0.0]:
		tw.tween_property(_stick, "position:y", y, 0.22).set_trans(Tween.TRANS_SINE)
	sound("pop", 0.8, -8.0)
	await tw.finished
	match used() % 3:
		1:
			tell(tr("Rain so far: half a boot."))
		2:
			tell(tr("Rain so far: a third of a boot. Somebody was thirsty."))
		_:
			tell(tr("Rain so far: one boot. There is a hole near the top, so it is never two."))
