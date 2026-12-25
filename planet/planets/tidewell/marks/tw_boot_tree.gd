extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 40%, Kelp Shallows: the striped boots that went down the slide at Coral Reach (tw_boot_slide) have all come
## ashore here. They dry on a post with arms: three at least, more when the player sent more, six at most.

const ARMS: int = 6

var _boots: Array[Node3D] = []


func plan() -> void:
	place = on_deck(-4.7, 5.4, 0.35)
	keep_free("tree", place, Vector2(1.2, 1.2))


func stand() -> void:
	build(_parts)
	solid(place, Vector3(0.4, 2.0, 0.4))
	var slide := load("res://planet/planets/tidewell/marks/tw_boot_slide.gd") as GDScript
	for i: int in mini(ARMS, int(slide.call("sent"))):
		var n: Node3D = pivot(_tip(i), _turn(i))
		hang(Boots.node(true, Boots.RED, Boots.SIZE, true), n, Boots.over_peg())
		_boots.append(n)
	toy(tr("%s   shake the boot tree"), _shake)


func _turn(i: int) -> float:
	return i * TAU * 2.0 / ARMS + (0.0 if i < 3 else PI / 3.0)


func _tip(i: int) -> Vector3:
	return Vector3(0, 1.25 + 0.75 * float(i % 3) / 2.0 + (0.0 if i < 3 else 0.2), 0) + Vector3(0, 0, 0.66).rotated(Vector3.UP, _turn(i))


func _parts(b: KitMesh.Builder) -> void:
	Boots.post(b, Vector3.ZERO, 2.3, 0.08)
	for yaw: float in [0.0, 90.0]:
		b.box_on(Boots.WOOD, Vector3(1.0, 0.1, 0.14), Vector3.ZERO, Vector3(0, yaw, 0), 0.02)
	for i: int in ARMS:
		var tip: Vector3 = _tip(i)
		var bend := Vector3(tip.x, tip.y - 0.62, tip.z)
		b.rod(Boots.WOOD, Vector3(0, bend.y - 0.14, 0), bend, 0.035)
		b.rod(Boots.WOOD, bend, tip, 0.032)


func play() -> void:
	busy = true
	for n: Node3D in _boots:
		n.hide()
	for i: int in _boots.size():
		await fall(_boots[i], 0.9, 0.4)
		sound("squeak", 0.85 + 0.06 * i, -9.0)
		drip(_tip(i) + Vector3.DOWN * 0.6, 2, 0.6)
	busy = false


func _shake() -> void:
	sound("squeak", 0.8, -8.0)
	for i: int in _boots.size():
		var tw: Tween = create_tween()
		for a: float in [0.3, -0.26, 0.16, -0.08, 0.0]:
			tw.tween_property(_boots[i], "rotation:x", a, 0.16).set_trans(Tween.TRANS_SINE)
		drip(_tip(i) + Vector3.DOWN * 0.6, 3, 0.6)
	await wait(0.85)
