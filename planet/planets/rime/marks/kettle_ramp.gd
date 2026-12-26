extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 20%, Derrick Nine: they built a ramp for theirs. E lets the kettle go; the winch at the top fetches it back.
## At the way on the right behind the yard: the front one belongs to the winch job of this base.

const TOP_Y: float = 1.42
const PATH: Array[Vector3] = [Vector3(-2.0, 1.42, 0), Vector3(-1.45, 1.4, 0), Vector3(0.75, 0.16, 0), Vector3(1.35, 0.07, 0), Vector3(3.3, 0.07, 0)]

var _kettle: Node3D
var _busy: bool = false


func plan() -> void:
	lay(1, 30.0, 3.1, Vector2(3.8, 1.2), 0.0)


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(404)
	for x: float in [-2.35, -1.4]:
		for z: float in [-0.42, 0.42]:
			b.rod(Road.m("timber2"), Vector3(x, -0.5, z), Vector3(x, TOP_Y - 0.06, z), 0.06, 7)
	for z: float in [-0.42, 0.42]:
		b.rod(Road.m("timber2"), Vector3(-2.35, 0.15, z), Vector3(-1.4, TOP_Y - 0.2, z), 0.035, 6)
	b.box(Road.m("timber"), Vector3(1.15, 0.07, 1.0), KitMesh.xf(Vector3(-1.87, TOP_Y - 0.04, 0)), 0.015)
	var slope: float = rad_to_deg(atan2(PATH[1].y - PATH[2].y, PATH[2].x - PATH[1].x))
	var long: float = PATH[1].distance_to(PATH[2])
	var mid := KitMesh.xf((PATH[1] + PATH[2]) * 0.5 + Vector3(0, -0.06, 0), Vector3(0, 0, -slope))
	for z: float in [-0.31, 0.0, 0.31]:
		b.box(Road.m("timber"), Vector3(long + 0.25, 0.06, 0.29), mid.translated_local(Vector3(0, 0, z)), 0.012)
	for z: float in [-0.49, 0.49]:
		b.box("paint:#f0b429", Vector3(long + 0.25, 0.14, 0.05), mid.translated_local(Vector3(0, 0.06, z)), 0.012)
	Props.ring(b, "paint:#a9c6d6", Transform3D(Basis.from_scale(Vector3(1.5, 1, 0.62)), Vector3(2.35, 0.055, 0)), 0.0, 1.0)
	# The winch: a drum with a crank on two cheeks.
	for z: float in [-0.3, 0.3]:
		b.box("paint:#2a2f36", Vector3(0.3, 0.42, 0.05), KitMesh.xf(Vector3(-2.25, TOP_Y + 0.2, z)), 0.02)
	b.rod("steel", Vector3(-2.25, TOP_Y + 0.27, -0.44), Vector3(-2.25, TOP_Y + 0.27, 0.44), 0.02)
	b.rod("paint:#c9b58a", Vector3(-2.25, TOP_Y + 0.27, -0.26), Vector3(-2.25, TOP_Y + 0.27, 0.26), 0.1, 10)
	b.rod("steel", Vector3(-2.25, TOP_Y + 0.27, 0.44), Vector3(-2.08, TOP_Y + 0.44, 0.44), 0.016)
	shown(b)
	_kettle = Props.loose(2, body, 1.15)
	_kettle.position = PATH[1] + Vector3(-0.2, 0, 0)
	solid(at.translated_local(Vector3(-1.85, 0, 0)), Vector3(1.1, 1.4, 0.95))
	use_at(at.translated_local(Vector3(-0.9, 0, 0.9)), tr("%s   let the kettle go"), _let_go, 2.8)


func play() -> void:
	await rise(2.2, 2.2)
	await get_tree().create_timer(0.4).timeout
	_slide()
	while _busy:
		await get_tree().process_frame


func _let_go() -> void:
	if _busy:
		return
	used("slides", tr("Whee! And the winch brings it back up, for the next one."))
	_slide()


func _slide() -> void:
	if _busy:
		return
	_busy = true
	knock("clunk", 1.2, -8.0)
	var tw: Tween = create_tween()
	tw.tween_property(_kettle, "position", PATH[1], 0.3)
	tw.tween_callback(knock.bind("sweep", 1.2, -6.0))
	tw.tween_property(_kettle, "position", PATH[2], 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_kettle, "position", PATH[3], 0.16)
	tw.tween_property(_kettle, "position", PATH[4], 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_kettle, "rotation:y", TAU, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.8)
	tw.tween_callback(func() -> void: _kettle.rotation.y = 0.0)
	tw.tween_callback(knock.bind("servo", 0.7, -12.0))
	tw.tween_property(_kettle, "position", PATH[3], 0.9)
	tw.tween_property(_kettle, "position", PATH[2], 0.3)
	tw.tween_property(_kettle, "position", PATH[1], 1.3)
	tw.tween_property(_kettle, "position", PATH[1] + Vector3(-0.2, 0, 0), 0.2)
	tw.tween_callback(func() -> void: _busy = false)
