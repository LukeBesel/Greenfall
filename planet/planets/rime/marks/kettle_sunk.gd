extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 10%, Thaw Springs: they filled their kettle with hot tea, and it melted its way through the ice. E pulls it up by
## its handle; it hangs there, steams, and goes under again.

const UNDER: float = -0.27

var _kettle: Node3D
var _steam: CPUParticles3D
var _busy: bool = false


func plan() -> void:
	lay(0, 27.0, 2.6, Vector2(1.6, 1.6))


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(403)
	Props.ring(b, "paint:#7fa9bd", Transform3D(Basis(), Vector3(0, 0.05, 0)), 0.6, 1.3)
	Props.bank(b, 1.32, 0.42, 9, 1)
	for k: int in 7:  # the ice it broke
		var a: float = TAU * k / 7.0 + 0.3
		b.box("paint:#b9d6e4", Vector3(0.3, 0.06, 0.2), KitMesh.xf(Vector3(cos(a) * 0.74, 0.1, sin(a) * 0.74), Vector3(12.0 * sin(k * 2.0), -rad_to_deg(a), 14.0)), 0.015)
	shown(b, null, false)
	var water: MeshInstance3D = Props.pool(0.68)
	body.add_child(water)
	water.position.y = 0.055
	_kettle = Props.loose(1, body)
	_kettle.position.y = UNDER
	_kettle.rotation.z = 0.24
	_steam = Props.puff(0.5)
	body.add_child(_steam)
	_steam.position.y = 0.4
	use_at(at, tr("%s   pull the kettle up"), _pull, 2.6)


func play() -> void:
	await rise(0.6, 1.5)
	_steam.restart()
	knock("steam", 1.3, -12.0)


func _pull() -> void:
	if _busy:
		return
	_busy = true
	used("pulls", tr("Up it comes. The water below is still warm, so it will not stay."))
	knock("squeak", 0.8, -10.0)
	var tw: Tween = create_tween()
	tw.tween_property(_kettle, "position:y", 0.14, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_kettle, "rotation:z", -0.08, 0.7)
	tw.tween_callback(_steam.restart)
	tw.tween_callback(knock.bind("steam", 1.2, -10.0))
	tw.tween_interval(1.4)
	tw.tween_property(_kettle, "position:y", UNDER, 2.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_kettle, "rotation:z", 0.24, 2.6)
	tw.tween_callback(knock.bind("pop", 0.6, -10.0))
	tw.tween_callback(func() -> void: _busy = false)
