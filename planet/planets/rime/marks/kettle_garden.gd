extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 70%, Glasshouse Ridge: a kettle full of earth under a bell of glass, and what has grown in it. E turns it to the
## light. Nothing here is planted by Lumi: it has been growing all the time.

var _pot: Node3D
var _step: int = 0


func plan() -> void:
	lay(0, 27.5, 3.1, Vector2(1.3, 1.1))


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(435)
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.3, 0.3]:
			b.rod(Road.m("timber2"), Vector3(x * 1.1, -0.4, z * 1.1), Vector3(x, 0.72, z), 0.035, 6)
	for z: float in [-0.26, 0.0, 0.26]:
		b.box(Road.m("timber"), Vector3(1.15, 0.05, 0.25), KitMesh.xf(Vector3(0, 0.74, z)), 0.012)
	b.cyl("paint:#8f6a47", 0.4, 0.04, KitMesh.xf(Vector3(0, 0.765, 0)), 0.01, 20)
	shown(b)
	_pot = Node3D.new()
	body.add_child(_pot)
	_pot.position.y = 0.8
	var p: KitMesh.Builder = Road.kit(436)
	Props.kettle(p, 6, Transform3D(Basis.from_scale(Vector3.ONE * 1.1), Vector3.ZERO), false)
	p.cyl("paint:#4a3524", 0.105, 0.02, KitMesh.xf(Vector3(0, 0.27, 0)), 0.004, 14)
	for k: int in 7:  # stalks that lean out past the handle, two leaves and a flower on each
		var a: float = TAU * k / 7.0 + 0.25
		var out := Vector3(cos(a), 0, sin(a))
		var high: float = 0.3 + 0.09 * sin(k * 2.7)
		var foot: Vector3 = Vector3(0, 0.28, 0) + out * 0.05
		var head: Vector3 = Vector3(0, 0.28 + high, 0) + out * (0.15 + 0.03 * sin(k * 1.3))
		var mid: Vector3 = foot.lerp(head, 0.55) - out * 0.03
		Props.tube(p, "paint:#4f8a3d", Transform3D.IDENTITY, [foot, mid, head], 0.009, 5)
		for sd: float in [-1.0, 1.0]:
			Road._lay(p, "paint:#6aa84a", k, mid + out.rotated(Vector3.UP, sd * 1.1) * 0.07, Vector3(0.085, 0.014, 0.04), -a + sd * 1.1)
		p.add(["paint:#f2c14e", "paint:#e98aa0", "paint:#f5f2ec"][k % 3], KitMesh.lathe(PackedVector3Array([Vector3(0, -0.012, 0), Vector3(0.03, 0.0, 0), Vector3(0.055, 0.03, 0), Vector3(0.02, 0.02, 0), Vector3(0, 0.03, 0)]), 8), KitMesh.look_y(head, Vector3.UP + out * 0.7))
	shown(p, _pot)
	var g: KitMesh.Builder = Road.kit(437)
	Props.turned(g, "glasshouse", Transform3D(Basis(), Vector3(0, 0.8, 0)), [Vector3(0.39, 0, 0), Vector3(0.39, 0.5, 0), Vector3(0.33, 0.74, 0), Vector3(0.19, 0.89, 0), Vector3(0, 0.94, 0)], 22)
	g.rod("steel", Vector3(0, 1.73, 0), Vector3(0, 1.8, 0), 0.035, 8)
	shown(g, null, false)
	solid(at, Vector3(1.1, 1.6, 0.8))
	use_at(at.translated_local(Vector3(0, 0, 0.7)), tr("%s   turn it to the light"), _turn, 2.6)
	_step = int(state().get("turns", 0))
	_pot.rotation.y = _step * PI / 3.0


func play() -> void:
	await rise(2.2, 1.6)
	knock("chime", 1.2, -10.0)


func _turn() -> void:
	used("turns", tr("The flowers will be busy with that for a week."))
	_step += 1
	create_tween().tween_property(_pot, "rotation:y", _step * PI / 3.0, 0.8).set_trans(Tween.TRANS_SINE)
	knock("clink", 0.9, -12.0)
