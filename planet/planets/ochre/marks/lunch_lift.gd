extends CleanMark
## 25%, Bench Cut: the little ropeway that took C shift its lunch, from the yard up to the top bench, has come
## unstuck. A basket with a flask and one sandwich goes up, waits, and comes down again, for good.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const ANGLE: float = PI * 1.74          # which way from the middle the wall is climbed (OchreHubs.bench_wall)
const FOOT_R: float = 29.0
const LOW := Vector3(0, 3.0, 0)          # the rope's two ends, in the frame of its foot; the wall is at -Z
const HIGH := Vector3(0, 15.9, -14.5)
const RIDE_S: float = 17.0
const WAIT_S: float = 6.0
const STUCK: float = 0.35          # where it hung all these years

var _root: Node3D
var _t: float = 0.0
var _held: bool = false


func stand_point() -> Variant:
	return P.spot(self, Vector2(cos(ANGLE), sin(ANGLE)) * FOOT_R)


func plan() -> void:
	P.clear_ground(self, "foot", _foot(), Vector2(2.6, 2.6))


func _foot() -> Transform3D:
	return P.facing(self, cos(ANGLE) * FOOT_R, sin(ANGLE) * FOOT_R)


func stand() -> void:
	var xf: Transform3D = _foot()
	_root = put(model(), xf) as Node3D
	solid(xf.translated_local(Vector3(0, 0, -0.1)), Vector3(1.7, 2.6, 0.9))
	_t = 0.0
	_held = P.fresh(self)
	if _held:
		set_car(_root, STUCK)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


func play() -> void:
	P.arrive(self, _root.global_transform, Vector2(1.6, 1.4))
	_held = true
	_t = 0.0
	var car: Node3D = _root.get_node("Car")
	set_car(_root, STUCK)
	var here: Vector3 = _root.global_position
	P.sound("oc_lift_creak", "groan", here, 1.4, -10.0)
	var t: Tween = _root.create_tween()  # stuck half way up; a shake, a shake, and down it comes
	for k: int in 3:
		t.tween_property(car, "rotation:x", 0.16, 0.16)
		t.tween_property(car, "rotation:x", -0.1, 0.2)
		t.tween_property(car, "rotation:x", 0.0, 0.3)
		t.tween_interval(0.3)
	t.tween_callback(func() -> void: P.sound("oc_lift_go", "clunk", here, 0.9, -6.0))
	t.tween_method(func(f: float) -> void: set_car(_root, f), STUCK, 0.0, 4.5).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		P.sound("oc_digger_bell", "ding", here, 0.9, -10.0)
		_held = false)
	await t.finished


func _process(delta: float) -> void:
	if _root == null or _held:
		return
	_t = fmod(_t + delta, 2.0 * (RIDE_S + WAIT_S))
	set_car(_root, along(_t))


## How far up the basket is at time t: waits, rides up, waits, rides down.
static func along(t: float) -> float:
	var half: float = RIDE_S + WAIT_S
	var k: float = smoothstep(0.0, 1.0, clampf((fmod(t, half) - WAIT_S) / RIDE_S, 0.0, 1.0))
	return k if fmod(t, 2.0 * half) < half else 1.0 - k


static func set_car(root: Node3D, f: float) -> void:
	var car: Node3D = root.get_node("Car")
	var sag := Vector3(0, -0.5 * sin(f * PI), 0)
	car.position = LOW.lerp(HIGH, lerpf(0.075, 0.95, f)) + sag
	(root.get_node("Wheel") as Node3D).rotation.x = f * 60.0


static func model() -> Node3D:
	var root := Node3D.new()
	root.add_child(P.kit(61, func(b: KitMesh.Builder) -> void:
		b.box("concrete", Vector3(1.9, 0.5, 1.3), P.at(Vector3(0, -0.12, -0.2)), 0.05)
		for sx: float in [-1.0, 1.0]:  # the foot: an A-frame, a shelf, the winder
			b.rod("paint:#2f7f7c", Vector3(sx * 0.75, 0.1, 0.25), Vector3(sx * 0.2, 3.15, 0), 0.065, 8)
			b.rod("paint:#2f7f7c", Vector3(sx * 0.75, 0.1, -0.7), Vector3(sx * 0.2, 3.15, 0), 0.065, 8)
			b.rod("paint:#2f7f7c", Vector3(sx * 0.6, 0.95, 0.18), Vector3(sx * 0.6, 0.95, -0.5), 0.04, 6)
		b.box("dark_steel", Vector3(0.6, 0.14, 0.3), P.at(Vector3(0, 3.18, 0)), 0.03)
		b.box(P.TIMBER, Vector3(1.4, 0.07, 0.8), P.at(Vector3(0, 1.0, -0.15)), 0.015)
		b.box("paint:#7e2f25", Vector3(0.5, 0.5, 0.42), P.at(Vector3(-0.38, 0.4, -0.2)), 0.05)
		b.cyl("steel", 0.12, 0.7, P.at(Vector3(-0.1, 0.45, -0.2), Vector3(0, 0, -90)), 0.02, 12)
		b.box("paint:#e9e2d0", Vector3(1.5, 0.5, 0.05), P.at(Vector3(0, 1.75, 0.2)), 0.02)
		# A stack of plates, waiting.
		for k: int in 5:
			b.add("paint:#dfe3e0", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.09, 0, 0), Vector3(0.15, 0.03, 0), Vector3(0.09, 0.012, 0), Vector3(0, 0.012, 0)]), 16), P.at(Vector3(0.42, 1.04 + k * 0.022, -0.1)))
		# The head on the top bench.
		var h := Vector3(0, 12.0, HIGH.z - 0.3)
		for sx: float in [-1.0, 1.0]:
			b.rod("paint:#2f7f7c", h + Vector3(sx * 0.8, -0.4, 0.7), Vector3(sx * 0.2, HIGH.y + 0.15, HIGH.z), 0.075, 8)
			b.rod("paint:#2f7f7c", h + Vector3(sx * 0.8, -0.4, -1.1), Vector3(sx * 0.2, HIGH.y + 0.15, HIGH.z), 0.075, 8)
		b.box("dark_steel", Vector3(0.6, 0.16, 0.34), P.at(HIGH + Vector3(0, 0.2, 0)), 0.03)
		b.add("dark_steel", _sheave(), P.at(HIGH, Vector3(0, 0, 90)))
		b.box("hazard", Vector3(1.5, 0.16, 0.06), P.at(h + Vector3(0, 1.1, 0.55)), 0.02)
		for sx: float in [-0.1, 0.1]:  # out and back
			var pts := PackedVector3Array()
			for k: int in 13:
				pts.append(LOW.lerp(HIGH, k / 12.0) + Vector3(sx, -0.5 * sin(PI * k / 12.0), 0))
			b.tube("dark_steel", pts, 0.022, 5)))
	P.letters(root, TranslationServer.translate("C SHIFT, LUNCH"), P.at(Vector3(0, 1.82, 0.23)), 0.24, P.INK, 1.35)
	P.letters(root, TranslationServer.translate("send the plate back"), P.at(Vector3(0, 1.61, 0.23)), 0.15, P.INK, 1.2, true, P.hand())
	var wheel: MeshInstance3D = P.kit(62, func(b: KitMesh.Builder) -> void:
		b.add("dark_steel", _sheave(), P.at(Vector3.ZERO, Vector3(0, 0, 90)))
		for k: int in 3:
			var a: float = PI * k / 3.0
			b.rod("paint:red", Vector3(0, cos(a), sin(a)) * 0.24, Vector3(0, cos(a), sin(a)) * -0.24, 0.02, 5))
	wheel.name = "Wheel"
	wheel.position = LOW
	root.add_child(wheel)
	var car: MeshInstance3D = P.kit(63, _car)
	car.name = "Car"
	root.add_child(car)
	set_car(root, 0.0)
	return root


static func _sheave() -> Array:
	return KitMesh.lathe(PackedVector3Array([Vector3(0.22, -0.05, 0), Vector3(0.3, -0.05, 0), Vector3(0.26, 0, 0), Vector3(0.3, 0.05, 0), Vector3(0.22, 0.05, 0), Vector3(0.22, -0.05, 0)]), 20)


## The basket, hung from its two rollers at the origin: a tin tray with a rail, a flask, and a sandwich.
static func _car(b: KitMesh.Builder) -> void:
	for sz: float in [-0.22, 0.22]:
		b.cyl("steel", 0.07, 0.3, P.at(Vector3(-0.15, 0.05, sz), Vector3(0, 0, -90)), 0.015, 12)
	b.box("dark_steel", Vector3(0.08, 0.07, 0.6), P.at(Vector3(0, -0.05, 0)), 0.01)
	for sz: float in [-0.5, 0.5]:
		b.tube("steel", PackedVector3Array([Vector3(0, -0.05, sz * 0.4), Vector3(0, -0.4, sz), Vector3(0, -1.3, sz)]), 0.022, 6, 0.1)
	b.box(P.RIG, Vector3(0.95, 0.07, 1.15), P.at(Vector3(0, -1.32, 0)), 0.025)
	for s: Array in [[Vector3(0.95, 0.22, 0.04), Vector3(0, -1.2, 0.56)], [Vector3(0.95, 0.22, 0.04), Vector3(0, -1.2, -0.56)], [Vector3(0.04, 0.22, 1.15), Vector3(0.46, -1.2, 0)], [Vector3(0.04, 0.22, 1.15), Vector3(-0.46, -1.2, 0)]]:
		b.box(P.RIG, s[0], P.at(s[1]), 0.012)
	b.add("paint:#dfe3e0", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.17, 0, 0), Vector3(0.27, 0.05, 0), Vector3(0.17, 0.02, 0), Vector3(0, 0.02, 0)]), 18), P.at(Vector3(0.1, -1.19, 0.18)))
	b.box("paint:#c98a4a", Vector3(0.3, 0.06, 0.28), P.at(Vector3(0.1, -1.13, 0.18), Vector3(0, 20, 0)), 0.025, 2)
	b.box("paint:#6fa03c", Vector3(0.33, 0.025, 0.31), P.at(Vector3(0.1, -1.09, 0.18), Vector3(0, 24, 2)), 0.01)
	b.box("paint:#d8a93a", Vector3(0.31, 0.025, 0.29), P.at(Vector3(0.1, -1.07, 0.18), Vector3(0, 12, 0)), 0.008)
	b.box("paint:#c98a4a", Vector3(0.3, 0.07, 0.28), P.at(Vector3(0.1, -1.02, 0.18), Vector3(0, 20, 3)), 0.03, 2)
	b.cyl("paint:#7e2f25", 0.1, 0.42, P.at(Vector3(-0.2, -1.28, -0.25)), 0.02, 14)
	b.cyl("paint:#e9e2d0", 0.085, 0.12, P.at(Vector3(-0.2, -0.86, -0.25)), 0.02, 14)


static func bench(what: String) -> Array[Node3D]:
	var n: Node3D = model()
	set_car(n, 0.3 if what == "up" else 0.0)
	return [n]
