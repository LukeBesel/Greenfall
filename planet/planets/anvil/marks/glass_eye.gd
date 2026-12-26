extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 35%, Blackglass Cut: a round piece of slag, polished until it is green glass, in an iron ring. Lumi spins it.

const HIGH: float = 1.35
const DULL := Color(0.16, 0.16, 0.15)
const GREEN := Color(0.12, 0.62, 0.36)
const NEAR_M: float = 60.0

var _eye: Node3D
var _skin: StandardMaterial3D
var _speed: float = 0.0


func plan() -> void:
	round_base(-30.0, Vector2(1.5, 1.5))


func make() -> void:
	part(90, _stand)
	_eye = joint(Vector3(0.0, HIGH, 0.0))
	part(91, Parts.eye_ring.bind(0.5), _eye)
	_skin = Parts.glass()
	Parts.lens(_eye, 0.46, _skin)
	wall(Vector3.ZERO, Vector3(0.9, 1.9, 0.6))
	press(Vector3(0.0, 0.0, 0.8), tr("%s   spin the glass"), _spin, 2.3)
	after()


static func _stand(b: KitMesh.Builder) -> void:
	b.box("cobble", Vector3(0.95, 0.75, 0.7), KitMesh.xf(Vector3(0, 0.02, 0)), 0.03)
	b.box("concrete", Vector3(1.05, 0.1, 0.8), KitMesh.xf(Vector3(0, 0.44, 0)), 0.02)
	b.cyl(Parts.IRON, 0.05, 0.32, KitMesh.xf(Vector3(0, 0.48, 0)), 0.01, 9)
	var fork := PackedVector3Array()
	for i: int in 9:
		var a: float = PI + PI * i / 8.0
		fork.append(Vector3(cos(a) * 0.62, HIGH + sin(a) * 0.62, 0.0))
	b.tube(Parts.IRON, fork, 0.035, 7)
	for side: float in [-1.0, 1.0]:
		b.rod(Parts.BRASS, Vector3(side * 0.66, HIGH, 0), Vector3(side * 0.5, HIGH, 0), 0.028, 7)
	var chips: Array[Vector3] = [Vector3(0.7, 0.0, 0.35), Vector3(-0.66, 0.0, 0.42), Vector3(0.5, 0.0, 0.62)]
	Parts.stones(b, "paint:#24222c", chips, 0.17)


func before() -> void:
	_set_skin(0.0)


## Polished: faster and faster, and the soot goes.
func come() -> void:
	var tw: Tween = create_tween()
	tw.tween_method(_set_skin, 0.0, 1.0, 3.0).set_trans(Tween.TRANS_SINE)
	for k: int in 5:
		_speed = 3.0 + 1.6 * k
		knock("sweep", 1.2 + 0.12 * k, -8.0, Vector3(0, HIGH, 0))
		if k < 3:
			dust(Vector3(0, HIGH, 0.3), 0.4)
		await rest(0.6)
	note(5, -8.0, Vector3(0, HIGH, 0))
	await rest(1.2)


func after() -> void:
	_set_skin(1.0)


func _set_skin(v: float) -> void:
	_skin.albedo_color = DULL.lerp(GREEN, v)
	_skin.roughness = lerpf(0.95, 0.07, v)
	_skin.emission_energy_multiplier = 0.35 * v


func tend(lumi: Vector3) -> void:
	super(lumi)
	set_process(not Settings.reduced_motion and _speed > 0.0 and lumi.distance_to(at.origin) < NEAR_M)


## It turns head over heels in its fork, and comes to rest upright.
func _process(delta: float) -> void:
	if _eye == null or Settings.reduced_motion:
		set_process(false)
		return
	_speed = lerpf(_speed, 0.0, 1.0 - exp(-delta * 0.7))
	_eye.rotation.x = wrapf(_eye.rotation.x + _speed * delta, -PI, PI)
	if absf(_speed) < 1.2:
		_eye.rotation.x = lerp_angle(_eye.rotation.x, 0.0, 1.0 - exp(-delta * 1.6))

	if _speed < 0.01 and absf(_eye.rotation.x) < 0.01:
		_speed = 0.0
		_eye.rotation.x = 0.0
		set_process(false)


func _spin() -> void:
	used()
	if not Settings.reduced_motion:
		_speed = minf(_speed + 7.0, 16.0)
		set_process(true)
	note(3, -9.0, Vector3(0, HIGH, 0))
	knock("whoosh", 1.7, -12.0, Vector3(0, HIGH, 0))
