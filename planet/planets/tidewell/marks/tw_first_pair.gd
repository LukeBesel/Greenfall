extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 60%, Sunk Pier, beside the crate: the first pair. One yellow left boot, one red right boot, on a bench of their own.

const SEAT_Y: float = 0.62

var _left: Node3D
var _right: Node3D


func plan() -> void:
	place = on_deck(-5.4, 5.0, 2.32)
	keep_free("bench", place, Vector2(1.2, 1.0))


func stand() -> void:
	build(_parts)
	solid(place, Vector3(1.5, SEAT_Y, 0.8))
	_left = pivot(Vector3(0.19, SEAT_Y, 0.05))
	hang(Boots.node(true, Boots.YELLOW, 2.1), _left)
	_right = pivot(Vector3(-0.19, SEAT_Y, 0.05))
	hang(Boots.node(false, Boots.RED, 2.1), _right)
	toy(tr("%s   click the heels"), _click)


func _parts(b: KitMesh.Builder) -> void:
	b.box_on(Boots.WOOD, Vector3(1.5, 0.1, 0.8), Vector3(0, SEAT_Y - 0.1, 0), Vector3.ZERO, 0.02)
	for x: float in [-0.6, 0.6]:
		b.box_on(Boots.DARK_WOOD, Vector3(0.12, SEAT_Y - 0.1, 0.66), Vector3(x, 0, 0), Vector3.ZERO, 0.02)
	b.box(Boots.DARK_WOOD, Vector3(1.1, 0.08, 0.06), KitMesh.xf(Vector3(0, 0.24, 0)), 0.01)
	# A row of flags behind them: this is a feast day for boots.
	for x: float in [-0.68, 0.68]:
		b.rod(Boots.DARK_WOOD, Vector3(x, SEAT_Y - 0.05, -0.36), Vector3(x, 1.75, -0.36), 0.03)
	b.rod("rubber", Vector3(-0.68, 1.72, -0.36), Vector3(0.68, 1.72, -0.36), 0.01)
	for i: int in 5:
		b.box("paint:" + Boots.COLORS[i], Vector3(0.17, 0.2, 0.012), KitMesh.xf(Vector3((i - 2) * 0.26, 1.61, -0.36), Vector3(0, 0, 4.0 * (i % 3 - 1))), 0.004)


func play() -> void:
	busy = true
	_right.hide()
	await fall(_left, 0.9)
	sound("squeak", 0.85)
	await wait(0.7)
	# The other one comes from the crate's side, in three hops.
	_right.show()
	for i: int in 3:
		_right.position.x = -1.5 + 0.5 * i
		_right.position.y = 0.0
		var tw: Tween = create_tween()
		tw.tween_property(_right, "position:x", -1.0 + 0.5 * i, 0.4)
		hop(_right, 0.35, 0.4)
		await tw.finished
		sound("squeak", 1.0 + 0.1 * i, -7.0)
		await wait(0.08)
	_right.position = Vector3.ZERO
	await wait(0.4)
	await _click()
	sound("chime", 1.0, -9.0)
	busy = false


func _click() -> void:
	for i: int in 3:
		var tw: Tween = create_tween().set_parallel()
		tw.tween_property(_left, "rotation:y", -0.35, 0.12)
		tw.tween_property(_right, "rotation:y", 0.35, 0.12)
		await tw.finished
		tw = create_tween().set_parallel()
		tw.tween_property(_left, "rotation:y", 0.0, 0.08)
		tw.tween_property(_right, "rotation:y", 0.0, 0.08)
		await tw.finished
		sound("thunk", 1.3, -9.0)
		await wait(0.1)
