extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 85%, Mess Hall: their first kettle, a soup pot with a spout sawn on (that is why the rules say "Soup is not tea").
## E lifts the lid.

const LID_Y: float = 1.13

var _lid: Node3D
var _steam: CPUParticles3D
var _busy: bool = false


func plan() -> void:
	lay(0, 28.0, 3.2, Vector2(1.4, 1.2))


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(450)
	# A crate for a table, a saw still leaning on it.
	b.box(Road.m("timber"), Vector3(1.25, 0.5, 0.95), KitMesh.xf(Vector3(0, 0.22, 0)), 0.03)
	for x: float in [-0.55, 0.55]:
		b.box(Road.m("timber2"), Vector3(0.1, 0.52, 0.99), KitMesh.xf(Vector3(x, 0.22, 0)), 0.02)
	b.box("steel", Vector3(0.62, 0.15, 0.012), KitMesh.xf(Vector3(0.24, 0.36, 0.55), Vector3(-14, 0, 58)), 0.002)
	b.box("paint:#b5392f", Vector3(0.18, 0.17, 0.05), KitMesh.xf(Vector3(0.44, 0.68, 0.51), Vector3(-14, 0, 58)), 0.03)
	Props.turned(b, "paint:#e9dfc6", Transform3D(Basis(), Vector3(0, 0.48, 0)), [Vector3(0, 0, 0), Vector3(0.36, 0, 0), Vector3(0.39, 0.04, 0), Vector3(0.39, 0.6, 0), Vector3(0.42, 0.63, 0), Vector3(0.37, 0.63, 0), Vector3(0.35, 0.5, 0), Vector3(0, 0.5, 0)], 24)
	b.cyl("paint:#c9572e", 0.35, 0.02, KitMesh.xf(Vector3(0, 0.98, 0)), 0.004, 20)
	Props.turned(b, "paint:#b5392f", Transform3D(Basis(), Vector3(0, 0.48, 0)), [Vector3(0.391, 0.44, 0), Vector3(0.397, 0.45, 0), Vector3(0.397, 0.52, 0), Vector3(0.391, 0.53, 0)], 24)
	for sd: float in [-1.0, 1.0]:
		Props.tube(b, "steel", Transform3D(Basis(), Vector3(0, 0.95, sd * 0.39)), [Vector3(-0.12, 0, 0), Vector3(-0.1, 0, sd * 0.09), Vector3(0.1, 0, sd * 0.09), Vector3(0.12, 0, 0)], 0.018, 6)
	# The spout: a bit of stove pipe that does not match, held with far too many rivets.
	Props.tube(b, "paint:#59636e", Transform3D.IDENTITY, [Vector3(0.34, 0.66, 0), Vector3(0.52, 0.76, 0), Vector3(0.6, 0.95, 0), Vector3(0.75, 1.05, 0)], 0.066, 10)
	for k: int in 9:
		var a: float = TAU * k / 9.0
		b.rod("steel", Vector3(0.37, 0.68 + sin(a) * 0.11, cos(a) * 0.11), Vector3(0.42, 0.68 + sin(a) * 0.11, cos(a) * 0.11), 0.014, 6)
	shown(b)
	_lid = Node3D.new()
	body.add_child(_lid)
	_lid.position.y = LID_Y
	var l: KitMesh.Builder = Road.kit(451)
	Props.turned(l, "paint:#e9dfc6", Transform3D.IDENTITY, [Vector3(0, -0.01, 0), Vector3(0.41, -0.01, 0), Vector3(0.41, 0.015, 0), Vector3(0.24, 0.07, 0), Vector3(0, 0.09, 0)], 24)
	l.rod("paint:#2a2f36", Vector3(0, 0.08, 0), Vector3(0, 0.15, 0), 0.045, 10)
	shown(l, _lid)
	_steam = Props.puff(0.7)
	body.add_child(_steam)
	_steam.position.y = 1.15
	solid(at, Vector3(1.25, 1.15, 0.95))
	use_at(at.translated_local(Vector3(0, 0, 0.8)), tr("%s   lift the lid"), _lift, 2.6)


func play() -> void:
	await rise(1.7, 1.8)
	knock("thud", 1.2, -8.0)


func _lift() -> void:
	if _busy:
		return
	_busy = true
	used("lifts", tr("Pea soup, by the smell. It is a very old smell."))
	_steam.restart()
	knock("steam", 1.2, -10.0)
	var tw: Tween = create_tween()
	tw.tween_property(_lid, "position", Vector3(-0.2, LID_Y + 0.4, 0), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_lid, "rotation:z", 0.7, 0.45)
	tw.tween_interval(1.6)
	tw.tween_property(_lid, "position", Vector3(0, LID_Y, 0), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_lid, "rotation:z", 0.0, 0.35)
	tw.tween_callback(knock.bind("clunk", 1.3, -6.0))
	tw.tween_callback(func() -> void: _busy = false)
