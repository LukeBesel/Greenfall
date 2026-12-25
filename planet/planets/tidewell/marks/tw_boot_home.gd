extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 100%, Saltpan Landing: the end of the story. The boot from the post (tw_boot_post) stands next to it with its
## other half, toes to the sea, and a small lamp between them.

const SEAT_Y: float = 0.36

var _left: Node3D
var _right: Node3D


func plan() -> void:
	place = on_deck(4.6, 4.5)
	keep_free("pair", place, Vector2(1.0, 0.9))


func stand() -> void:
	var post: Variant = marks.marks.get("tw_boot_post")
	if post is CleanMark and (post as CleanMark).standing:
		(post as Node).call("give_boot")
	build(_parts)
	solid(place, Vector3(1.3, SEAT_Y, 0.8))
	_left = pivot(Vector3(0.3, SEAT_Y, 0.0), -0.08)
	hang(Boots.node(true, Boots.YELLOW), _left)
	_right = pivot(Vector3(-0.3, SEAT_Y, 0.0), 0.08)
	hang(Boots.node(false, Boots.YELLOW), _right)
	toy(tr("%s   sit with them for a moment"), _sit)


func _parts(b: KitMesh.Builder) -> void:
	b.box_on(Boots.WOOD, Vector3(1.3, 0.08, 0.8), Vector3(0, SEAT_Y - 0.08, 0), Vector3.ZERO, 0.02)
	for x: float in [-0.5, 0.5]:
		b.box_on(Boots.DARK_WOOD, Vector3(0.12, SEAT_Y - 0.08, 0.66), Vector3(x, 0, 0), Vector3.ZERO, 0.02)
	b.cyl("dark_steel", 0.085, 0.05, KitMesh.xf(Vector3(0, SEAT_Y, -0.12)), 0.012, 10)
	b.cyl("trim:warm", 0.06, 0.16, KitMesh.xf(Vector3(0, SEAT_Y + 0.05, -0.12)), 0.02, 10)
	b.cyl("dark_steel", 0.08, 0.04, KitMesh.xf(Vector3(0, SEAT_Y + 0.21, -0.12)), 0.014, 10)


func play() -> void:
	busy = true
	_right.hide()
	await fall(_left, 0.8)
	sound("squeak", 0.85, -8.0)
	await wait(1.2)
	await fall(_right, 0.8)
	sound("squeak", 1.0, -8.0)
	await wait(0.5)
	await _lean()
	sound("chime", 0.9, -8.0)
	busy = false


## Each a little towards the other, and back.
func _lean() -> void:
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(_left, "rotation:z", 0.14, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_right, "rotation:z", -0.14, 0.7).set_trans(Tween.TRANS_SINE)
	await tw.finished
	await wait(0.8)
	tw = create_tween().set_parallel()
	tw.tween_property(_left, "rotation:z", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_right, "rotation:z", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	await tw.finished


func _sit() -> void:
	await _lean()
	tell(tr("Two boots and a clean sea. There is no hurry."))
