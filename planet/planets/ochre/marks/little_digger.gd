extends CleanMark
## 2%, the Fallen Wheel: a ride-on digger the size of a sofa, made after the giant that lies behind it. It has
## started again: when somebody comes near it digs away at nothing, and stops a while after they have gone.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const SPOT := Vector2(19.0, 5.0)
const NEAR_M: float = 16.0
const BUCKETS: int = 8
const WHEEL_AT := Vector3(0, 1.18, 1.72)

var _root: Node3D
var _t: float = 0.0
var _go: float = 0.0      # 0 still, 1 at work
var _wants: bool = false
var _asleep: bool = false  # its moment is still to come


func stand_point() -> Variant:
	return P.spot(self, SPOT)


func plan() -> void:
	P.clear_ground(self, "ride", P.facing(self, SPOT.x, SPOT.y), Vector2(2.6, 4.0))


func stand() -> void:
	var xf: Transform3D = P.facing(self, SPOT.x, SPOT.y)
	_root = put(model(), xf) as Node3D
	solid(xf, Vector3(1.5, 1.6, 2.6))
	_wants = false
	_go = 0.0
	_asleep = P.fresh(self)


func play() -> void:
	P.arrive(self, _root.global_transform, Vector2(1.4, 1.8))
	_asleep = true
	var here: Vector3 = _root.global_position
	P.sound("oc_digger_start", "engine_cough", here, 1.7, -8.0)
	var t: Tween = _root.create_tween()
	for k: int in 3:  # it tries, and tries, and goes
		t.tween_property(_root.get_node("Body"), "rotation:x", -0.05, 0.12)
		t.tween_property(_root.get_node("Body"), "rotation:x", 0.0, 0.3)
		t.tween_interval(0.35)
	t.tween_callback(func() -> void:
		_asleep = false
		_wants = true
		P.dust(_root.to_global(Vector3(0, 0.2, -0.9)), 0.5)
		P.sound("oc_digger_bell", "ding", here, 1.2, -10.0))
	await t.finished


func tend(lumi: Vector3) -> void:
	if not P.swept(self):
		plan()
	_wants = _root != null and not _asleep and lumi.distance_to(_root.global_position) < NEAR_M


func _process(delta: float) -> void:
	if _root == null:
		return
	_go = move_toward(_go, 1.0 if _wants else 0.0, delta / 2.5)
	if _go <= 0.0:
		return
	_t += delta * _go
	pose(_root, _t, _go)


static func pose(root: Node3D, t: float, go: float) -> void:
	(root.get_node("Body") as Node3D).rotation.x = sin(t * 1.9) * 0.075 * go
	(root.get_node("Body/Wheel") as Node3D).rotation.x = t * 0.9
	((root.get_node("Body/Lamp") as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 0.2 + go * (1.1 + 0.5 * sin(t * 1.9))


static func model() -> Node3D:
	var root := Node3D.new()
	# The stand: a pressed steel foot, a rocker spring, and a post with one big button nobody needs.
	root.add_child(P.kit(21, func(b: KitMesh.Builder) -> void:
		b.box("paint:#7e2f25", Vector3(1.7, 0.26, 2.5), P.at(Vector3(0, 0.1, -0.1)), 0.09)
		b.box("hazard", Vector3(1.74, 0.08, 2.54), P.at(Vector3(0, 0.06, -0.1)), 0.03)
		b.box("dark_steel", Vector3(0.7, 0.05, 1.3), P.at(Vector3(0, 0.25, -0.1)), 0.02)
		for k: int in 4:
			b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.12, 0, 0), Vector3(0.17, 0.02, 0), Vector3(0.12, 0.045, 0)]), 12), P.at(Vector3(0, 0.27 + k * 0.06, -0.1)))
		b.rod("steel", Vector3(0.98, 0, -0.95), Vector3(0.98, 1.25, -0.95), 0.04, 8)
		b.box("paint:#2f7f7c", Vector3(0.4, 0.5, 0.14), P.at(Vector3(0.98, 1.4, -0.95)), 0.04)
		b.add("paint:red", KitMesh.lathe(PackedVector3Array([Vector3(0.1, 0, 0), Vector3(0.1, 0.03, 0), Vector3(0.06, 0.07, 0), Vector3(0, 0.08, 0)]), 14), P.at(Vector3(0.98, 1.32, -0.87), Vector3(90, 0, 0)))))
	P.letters(root, TranslationServer.translate("ONE AT A TIME"), P.at(Vector3(0.98, 1.55, -0.875)), 0.09, Color(0.95, 0.9, 0.78), 0.34)
	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0, 0.45, -0.1)
	root.add_child(body)
	var up := P.at(Vector3(0, -0.45, 0.1))  # the body is drawn in the stand's frame
	var mi: MeshInstance3D = P.kit(22, func(b: KitMesh.Builder) -> void:
		var x := func(p: Vector3, r: Vector3 = Vector3.ZERO) -> Transform3D: return up * P.at(p, r)
		for sx: float in [-1.0, 1.0]:  # crawlers: a belt with its wheels
			b.box("rubber", Vector3(0.26, 0.34, 1.5), x.call(Vector3(sx * 0.52, 0.63, -0.15)), 0.13, 3)
			for k: int in 4:
				b.cyl("paint:#c9c2b0", 0.1, 0.05, x.call(Vector3(sx * 0.64, 0.63, -0.68 + k * 0.36), Vector3(0, 0, -90.0 * sx)), 0.015, 12)
		b.box("dark_steel", Vector3(0.9, 0.14, 1.1), x.call(Vector3(0, 0.78, -0.15)), 0.03)
		b.cyl("steel", 0.34, 0.1, x.call(Vector3(0, 0.84, -0.15)), 0.02, 18)
		b.box(P.RIG, Vector3(1.02, 0.42, 1.25), x.call(Vector3(0, 1.14, -0.3)), 0.07, 2)
		b.box("paint:#7e2f25", Vector3(1.04, 0.08, 1.27), x.call(Vector3(0, 1.0, -0.3)), 0.02)
		# The seat, and the cab's hoop over it.
		b.box("paint:#3a2a22", Vector3(0.56, 0.12, 0.46), x.call(Vector3(0, 1.4, -0.3)), 0.05, 2)
		b.box("paint:#3a2a22", Vector3(0.56, 0.42, 0.1), x.call(Vector3(0, 1.62, -0.56), Vector3(-10, 0, 0)), 0.04, 2)
		for sx: float in [-1.0, 1.0]:
			b.tube(P.RIG, PackedVector3Array([up * Vector3(sx * 0.46, 1.32, -0.76), up * Vector3(sx * 0.46, 2.1, -0.76), up * Vector3(sx * 0.46, 2.1, 0.02), up * Vector3(sx * 0.46, 1.32, 0.16)]), 0.035, 8, 0.12)
			b.rod("steel", up * Vector3(sx * 0.16, 1.32, 0.12), up * Vector3(sx * 0.18, 1.62, 0.02), 0.018, 6)  # two levers
			b.add("paint:red" if sx < 0.0 else "paint:#2f7f7c", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.045, 0), Vector3(0.04, -0.02, 0), Vector3(0.045, 0, 0), Vector3(0.04, 0.02, 0), Vector3(0, 0.045, 0)]), 10), x.call(Vector3(sx * 0.18, 1.65, 0.01)))
		b.box("paint:#e9e2d0", Vector3(1.06, 0.05, 0.96), x.call(Vector3(0, 2.13, -0.37)), 0.02)
		# The arm to the wheel and the counterweight's arm behind, as the big one has them.
		for sx: float in [-0.2, 0.2]:
			b.rod(P.RIG, up * Vector3(sx, 1.2, 0.3), up * Vector3(sx, 1.18, 1.75), 0.045, 8)
			b.rod(P.RIG, up * Vector3(sx, 1.95, -0.02), up * Vector3(sx, 1.24, 1.6), 0.025, 6)
			b.rod(P.RIG, up * Vector3(sx, 1.95, -0.7), up * Vector3(sx, 1.5, -1.45), 0.025, 6)
			b.rod(P.RIG, up * Vector3(sx, 1.2, -0.9), up * Vector3(sx, 1.4, -1.5), 0.04, 8)
			for k: int in 3:
				b.rod(P.RIG, up * Vector3(sx, 1.19, 0.4 + k * 0.4), up * Vector3(sx, 1.72 - k * 0.2, 0.6 + k * 0.4), 0.016, 5)
		b.box("paint:#6d675e", Vector3(0.62, 0.36, 0.34), x.call(Vector3(0, 1.42, -1.55)), 0.04)
		b.box("paint:#e9e2d0", Vector3(0.02, 0.26, 0.6), x.call(Vector3(0.515, 1.18, -0.3)), 0.004)
		b.cyl("steel", 0.05, 0.56, x.call(WHEEL_AT + Vector3(-0.28, 0, 0), Vector3(0, 0, -90)), 0.01, 10))
	body.add_child(mi)
	P.letters(body, TranslationServer.translate("LITTLE"), up * P.at(Vector3(0.53, 1.18, -0.3), Vector3(0, 90, 0)), 0.2, P.INK, 0.52)
	var wheel: MeshInstance3D = P.kit(23, _wheel)
	wheel.name = "Wheel"
	wheel.position = up * WHEEL_AT
	body.add_child(wheel)
	var ball := SphereMesh.new()
	ball.radius = 0.07
	ball.height = 0.14
	ball.radial_segments = 12
	ball.rings = 6
	var lamp: MeshInstance3D = P.node(ball, P.lamp(Color(1.0, 0.55, 0.16), 0.2), up * P.at(Vector3(0.3, 2.2, -0.1)), false)
	lamp.name = "Lamp"
	body.add_child(lamp)
	return root


## The digging wheel, its axle along X: a rim, spokes and buckets with teeth.
static func _wheel(b: KitMesh.Builder) -> void:
	var side := Vector3(0, 0, 90)
	for sx: float in [-0.12, 0.12]:
		b.add("paint:red", KitMesh.lathe(PackedVector3Array([Vector3(0.43, -0.02, 0), Vector3(0.5, -0.02, 0), Vector3(0.5, 0.02, 0), Vector3(0.43, 0.02, 0), Vector3(0.43, -0.02, 0)]), 24), P.at(Vector3(sx, 0, 0), side))
	b.cyl("paint:#e9e2d0", 0.13, 0.34, P.at(Vector3(0.17, 0, 0), side), 0.02, 14)
	for k: int in BUCKETS:
		var t: Transform3D = P.at(Vector3.ZERO, Vector3(360.0 * k / BUCKETS, 0, 0))
		for sx: float in [-0.12, 0.12]:
			b.rod("paint:#e9e2d0", t * Vector3(sx, 0.1, 0), t * Vector3(sx, 0.45, 0), 0.02, 6)
		b.box(P.RIG if k % 2 == 0 else "paint:#e9e2d0", Vector3(0.32, 0.17, 0.2), t * P.at(Vector3(0, 0.56, 0), Vector3(14, 0, 0)), 0.03)
		for j: int in 3:
			b.box("steel", Vector3(0.05, 0.05, 0.1), t * P.at(Vector3((j - 1) * 0.1, 0.62, 0.12), Vector3(-14, 0, 0)), 0.01)


static func bench(_what: String) -> Array[Node3D]:
	var a: Node3D = model()
	pose(a, 0.6, 1.0)
	var c: Node3D = model()
	c.rotation.y = 0.9
	return [a, c]
