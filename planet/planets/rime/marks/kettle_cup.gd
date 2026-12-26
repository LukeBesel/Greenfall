extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 100%, Drill Camp: the cup itself, on a block of ice beside the start of the lane. Two names are on it, and there is
## room for one more: Lumi's, once the last kettle has been played (kettle_last.gd).

var _cup: Node3D
var _third: Label3D


func plan() -> void:
	lay(0, 25.2, 3.3, Vector2(1.4, 1.1))


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(480)
	b.box("paint:#b9d6e4", Vector3(1.0, 1.0, 0.8), KitMesh.xf(Vector3(0, 0.38, 0)), 0.09)
	b.box("paint:#cfe4ee", Vector3(0.84, 0.16, 0.66), KitMesh.xf(Vector3(0, 0.94, 0)), 0.05)
	b.box("paint:#8f5a2f", Vector3(0.76, 0.5, 0.04), KitMesh.xf(Vector3(0, 0.46, 0.405)), 0.012)
	Props.bank(b, 0.86, 0.34, 9, 3)
	shown(b)
	words(tr("Drill Camp"), Vector3(0, 0.62, 0.43), 0.13, 0.68)
	words(tr("Mess Hall"), Vector3(0, 0.47, 0.43), 0.13, 0.68)
	_third = words("Lumi", Vector3(0, 0.32, 0.43), 0.13, 0.68, Color(0.98, 0.82, 0.42))
	# A kettle that was made a cup: two handles, and a very small kettle on its lid.
	_cup = Node3D.new()
	body.add_child(_cup)
	_cup.position.y = 1.02
	var c: KitMesh.Builder = Road.kit(481)
	var gold: String = "paint:#e0a92e"
	Props.turned(c, gold, Transform3D.IDENTITY, [Vector3(0, 0, 0), Vector3(0.2, 0, 0), Vector3(0.21, 0.04, 0), Vector3(0.09, 0.1, 0), Vector3(0.05, 0.18, 0), Vector3(0.07, 0.25, 0), Vector3(0.2, 0.33, 0), Vector3(0.27, 0.48, 0), Vector3(0.28, 0.66, 0), Vector3(0.295, 0.68, 0), Vector3(0.24, 0.68, 0), Vector3(0.23, 0.6, 0), Vector3(0, 0.6, 0)], 26)
	Props.turned(c, gold, Transform3D.IDENTITY, [Vector3(0.26, 0.685, 0), Vector3(0.24, 0.72, 0), Vector3(0.1, 0.78, 0), Vector3(0, 0.785, 0)], 26)
	for sd: float in [-1.0, 1.0]:
		Props.tube(c, gold, Transform3D.IDENTITY, [Vector3(sd * 0.26, 0.6, 0), Vector3(sd * 0.4, 0.62, 0), Vector3(sd * 0.43, 0.5, 0), Vector3(sd * 0.36, 0.4, 0), Vector3(sd * 0.22, 0.37, 0)], 0.022, 8)
	Props.turned(c, "paint:#b5392f", Transform3D.IDENTITY, [Vector3(0.272, 0.47, 0), Vector3(0.282, 0.48, 0), Vector3(0.287, 0.56, 0), Vector3(0.28, 0.57, 0)], 26)
	Props.kettle(c, 0, Transform3D(Basis.from_scale(Vector3.ONE * 0.62), Vector3(0, 0.78, 0)))
	shown(c, _cup)
	solid(at, Vector3(1.0, 1.9, 0.8))
	use_at(at.translated_local(Vector3(0, 0, 0.8)), tr("%s   polish the cup"), _polish, 2.6)
	tend(Vector3.ZERO)


func play() -> void:
	await rise(2.6, 1.7)
	knock("fanfare", 1.1, -9.0)


func tend(_lumi: Vector3) -> void:
	_third.visible = has_state("kettle_last", "played")


func _polish() -> void:
	used("polished", tr("It shines. You can see your own eye in it."))
	create_tween().tween_property(_cup, "rotation:y", _cup.rotation.y + TAU, 1.4).set_trans(Tween.TRANS_SINE)
	knock("chime", 1.4, -8.0)
