extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 55%, Weather Hut: their kettle is a wind vane, with four mugs for wind cups. E gives the mugs a spin.

const TOP: float = 3.3

var _cups: Node3D
var _vane: Node3D
var _speed: float = 0.7
var _t: float = 0.0


func plan() -> void:
	lay(0, 28.0, 3.2, Vector2(1.2, 1.2))


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(420)
	b.rod(Road.m("timber2"), Vector3(0, -0.6, 0), Vector3(0, 2.1, 0), 0.08, 8)
	b.rod("steel", Vector3(0, 2.05, 0), Vector3(0, TOP, 0), 0.028, 6)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.4
		b.rod(Road.m("timber2"), Vector3(cos(a) * 0.75, -0.2, sin(a) * 0.75), Vector3(0, 0.85, 0), 0.04, 6)
	shown(b)
	_cups = Node3D.new()
	body.add_child(_cups)
	_cups.position.y = 2.35
	var c: KitMesh.Builder = Road.kit(421)
	for k: int in 4:
		var turn := Basis(Vector3.UP, TAU * k / 4.0)
		c.rod("steel", Vector3.ZERO, turn * Vector3(0.62, 0, 0), 0.014, 6)
		# A mug on its side, its mouth into the turn.
		var t := Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), turn * Vector3(0.7, 0, -0.08))
		Props.turned(c, ["paint:#d9772e", "paint:#e9dfc6", "paint:#3f7fb0", "paint:#b5392f"][k], t, [Vector3(0, 0, 0), Vector3(0.075, 0, 0), Vector3(0.085, 0.02, 0), Vector3(0.085, 0.18, 0), Vector3(0.07, 0.18, 0), Vector3(0.065, 0.03, 0), Vector3(0, 0.03, 0)], 12)
		Props.tube(c, "paint:#2a2f36", t, [Vector3(0.08, 0.15, 0), Vector3(0.135, 0.12, 0), Vector3(0.135, 0.07, 0), Vector3(0.08, 0.04, 0)], 0.012, 6)
	shown(c, _cups)
	_vane = Node3D.new()
	body.add_child(_vane)
	_vane.position.y = TOP - 0.02
	Props.loose(14, _vane, 1.25)
	var v: KitMesh.Builder = Road.kit(422)
	v.box("paint:#3f7fb0", Vector3(0.42, 0.3, 0.02), KitMesh.xf(Vector3(-0.62, 0.16, 0)), 0.006)
	v.rod("steel", Vector3(-0.2, 0.14, 0), Vector3(-0.5, 0.16, 0), 0.016, 6)
	shown(v, _vane)
	use_at(at, tr("%s   spin the mugs"), _spin, 2.6)


func _process(delta: float) -> void:
	if _cups == null:
		return
	_t += delta
	_speed = lerpf(_speed, 0.7 + 0.35 * sin(_t * 0.37), minf(delta * 0.45, 1.0))
	_cups.rotate_y(_speed * delta)
	_vane.rotation.y = 0.8 + 0.3 * sin(_t * 0.31) + 0.12 * sin(_t * 0.83)


func play() -> void:
	await rise(3.9, 1.5)
	_speed = 9.0
	knock("whoosh", 1.2, -10.0)


func _spin() -> void:
	used("spins", tr("Four mugs to catch the wind. One of them still has a tea bag in it."))
	_speed = minf(_speed + 8.0, 18.0)
	knock("whoosh", 1.4, -9.0)
	knock("clink", 1.3, -10.0)
