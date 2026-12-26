extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 60%, Ferry Cut: the ferry crew put skates on their kettle. It goes round its post on a rope; E gives it a push.

const ROUND: float = 1.35

var _arm: Node3D
var _speed: float = 0.0


func plan() -> void:
	lay(0, 28.5, 2.6, Vector2(2.1, 2.1))


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(425)
	Props.ring(b, "paint:#a9c6d6", Transform3D(Basis(), Vector3(0, 0.06, 0)), 0.0, 1.75, 32)
	Props.ring(b, "paint:#dcebf2", Transform3D(Basis(), Vector3(0, 0.066, 0)), ROUND - 0.05, ROUND - 0.01, 32)
	Props.ring(b, "paint:#dcebf2", Transform3D(Basis(), Vector3(0, 0.066, 0)), ROUND + 0.05, ROUND + 0.09, 32)
	Props.bank(b, 1.85, 0.4, 13, 2)
	b.rod(Road.m("timber2"), Vector3(0, -0.5, 0), Vector3(0, 0.95, 0), 0.07, 8)
	b.rod("paint:#b5392f", Vector3(0, 0.6, 0), Vector3(0, 0.74, 0), 0.085, 10)
	shown(b)
	_arm = Node3D.new()
	body.add_child(_arm)
	var c: KitMesh.Builder = Road.kit(426)
	Props.tube(c, "paint:#c9b58a", Transform3D.IDENTITY, [Vector3(0.08, 0.67, 0), Vector3(0.6, 0.56, 0), Vector3(ROUND - 0.12, 0.72, 0)], 0.014, 6)
	for x: float in [-0.13, 0.13]:  # two old skates, their tips curled up
		Props.tube(c, "steel", Transform3D(Basis(), Vector3(ROUND + x, 0, 0)), [Vector3(0, 0.08, 0.26), Vector3(0, 0.08, -0.22), Vector3(0, 0.11, -0.32), Vector3(0, 0.19, -0.35)], 0.013, 6)
		c.box("paint:#6b4a2f", Vector3(0.07, 0.06, 0.4), KitMesh.xf(Vector3(ROUND + x, 0.14, 0)), 0.02)
	shown(c, _arm)
	var kettle: Node3D = Props.loose(13, _arm, 1.2)
	kettle.position = Vector3(ROUND, 0.16, 0)
	kettle.rotation.y = PI * 0.5  # spout first
	use_at(at, tr("%s   give it a push"), _push, 3.2)


func _process(delta: float) -> void:
	if _arm == null or _speed <= 0.0:
		return
	_speed = maxf(_speed - delta * (0.1 + _speed * 0.16), 0.0)
	_arm.rotate_y(_speed * delta)


func play() -> void:
	await rise(1.5, 2.2)
	_speed = 3.0
	knock("sweep", 1.3, -8.0)


func _push() -> void:
	used("pushes", tr("Off it goes. Nobody knows how many points it would get."))
	_speed = minf(_speed + 2.6, 6.0)
	knock("sweep", 1.4, -6.0)
