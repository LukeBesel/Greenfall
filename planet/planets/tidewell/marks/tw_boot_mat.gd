extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 6%, Old Ferry Dock: a bench and a mat with two painted prints. A boot stands on the left one, the right one is
## empty. Once the right boots have been found (tw_right_boots) one of them stands there too, in another colour.

var _left: Node3D
var _right: Node3D


func plan() -> void:
	place = on_deck(7.4, 20.9, -2.156)
	keep_free("mat", place, Vector2(1.3, 1.3))


func stand() -> void:
	build(_parts)
	solid(place.translated_local(Vector3(0, 0, -0.85)), Vector3(1.8, 0.5, 0.45))
	# Whoever stands on it looks to the front: his left foot is at +X.
	_left = pivot(Vector3(0.32, 0.07, 0.1))
	hang(Boots.node(true, Boots.GREEN, 2.0), _left)
	if seen("tw_right_boots"):
		_right = pivot(Vector3(-0.32, 0.07, 0.1))
		hang(Boots.node(false, Boots.PLUM, 2.0), _right)
	toy(tr("%s   try the boot on"), _try)


func _parts(b: KitMesh.Builder) -> void:
	for i: int in 5:
		b.box_on(Boots.DARK_WOOD if i % 2 == 0 else Boots.WOOD, Vector3(0.32, 0.05, 1.15), Vector3((i - 2) * 0.34, 0, 0.12), Vector3.ZERO, 0.01)
	Boots.print_of(b, KitMesh.xf(Vector3(0.32, 0.045, 0.1)), true, Boots.CREAM, 2.25)
	Boots.print_of(b, KitMesh.xf(Vector3(-0.32, 0.045, 0.1)), false, Boots.CREAM, 2.25)
	b.box_on(Boots.WOOD, Vector3(1.8, 0.08, 0.42), Vector3(0, 0.42, -0.85), Vector3.ZERO, 0.02)
	for x: float in [-0.72, 0.72]:
		b.box_on(Boots.DARK_WOOD, Vector3(0.12, 0.42, 0.36), Vector3(x, 0, -0.85), Vector3.ZERO, 0.02)


func play() -> void:
	busy = true
	await fall(_left, 1.2)
	sound("squeak", 0.9)
	drip(Vector3(0.32, 0.6, 0.1), 3, 0.5)
	busy = false


func _try() -> void:
	var boots: Array[Node3D] = [_left]
	if _right != null:
		boots.append(_right)
	for step: int in 4:
		var n: Node3D = boots[step % boots.size()]
		hop(n, 0.22, 0.3)
		sound("squeak", 0.85 + 0.1 * (step % 2), -8.0)
		var tw: Tween = create_tween()
		tw.tween_property(n, "rotation:z", 0.16 if step % 2 == 0 else -0.16, 0.15)
		tw.tween_property(n, "rotation:z", 0.0, 0.15)
		await wait(0.32)
	if _right != null:
		tell(tr("Much too big. But there are two of them now!"))
	else:
		tell(tr("Much too big. And only one of them."))
