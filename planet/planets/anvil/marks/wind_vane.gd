extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 5%, Tipple Junction: an old wind vane, rusted fast until the crew has oiled it. Somebody cut a garden gate and a tree
## out of its plate. It follows the wind by itself; Lumi gives it a spin.

const HIGH: float = 4.6
const NEAR_M: float = 90.0

var _vane: Node3D
var _speed: float = 0.0          # radians a second
var _t: float = 0.0
var _wind: float = 0.0           # how much it follows the wind, 0 to 1


func plan() -> void:
	round_base(-28.0, Vector2(1.6, 1.6))


func make() -> void:
	part(30, _pole)
	_vane = joint(Vector3(0.0, HIGH, 0.0))
	part(31, _plate, _vane)
	wall(Vector3.ZERO, Vector3(0.5, 3.0, 0.5))
	press(Vector3(0.0, 0.0, 0.7), tr("%s   give it a spin"), _spin, 2.4)
	after()


static func _pole(b: KitMesh.Builder) -> void:
	b.cyl("concrete", 0.46, 0.5, KitMesh.xf(Vector3(0, -0.35, 0)), 0.03, 14)
	b.cyl(Parts.IRON, 0.075, 2.4, KitMesh.xf(Vector3.ZERO), 0.01, 10)
	b.cyl(Parts.IRON, 0.05, HIGH - 2.3, KitMesh.xf(Vector3(0, 2.3, 0)), 0.01, 10)
	b.cyl(Parts.BRASS, 0.1, 0.12, KitMesh.xf(Vector3(0, 2.32, 0)), 0.02, 12)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		b.rod(Parts.RUST, Vector3(cos(a) * 0.4, 0.1, sin(a) * 0.4), Vector3(0, 1.1, 0), 0.03, 6)
	for k: int in 2:  # a cross of arms without letters: nobody knows any more which way is which
		var d := Vector3(cos(PI * 0.5 * k), 0, sin(PI * 0.5 * k)) * 0.5
		b.rod(Parts.IRON, Vector3(0, HIGH - 0.4, 0) - d, Vector3(0, HIGH - 0.4, 0) + d, 0.02, 6)


## Its plate, seen from the side: an arrow, and on it the gate with the tree behind it.
static func _plate(b: KitMesh.Builder) -> void:
	var thin: float = 0.03
	b.cyl(Parts.BRASS, 0.07, 0.2, KitMesh.xf(Vector3(0, -0.08, 0)), 0.02, 12)
	b.box(Parts.IRON, Vector3(2.3, 0.07, thin), KitMesh.xf(Vector3(0.05, 0.16, 0)), 0.005)
	b.box(Parts.RED, Vector3(0.26, 0.26, thin), KitMesh.xf(Vector3(1.22, 0.16, 0), Vector3(0, 0, 45)), 0.005)
	b.box(Parts.RED, Vector3(0.36, 0.34, thin), KitMesh.xf(Vector3(-1.1, 0.16, 0), Vector3(0, 0, 45)), 0.005)
	for x: float in [-0.52, 0.2]:  # two posts, each with its ball
		b.box(Parts.COPPER, Vector3(0.12, 0.62, thin * 1.4), KitMesh.xf(Vector3(x, 0.48, 0)), 0.005)
		b.cyl(Parts.COPPER, 0.09, thin * 1.4, KitMesh.xf(Vector3(x, 0.86, -thin * 0.7), Vector3(90, 0, 0)), 0.005, 12)
	for k: int in 4:
		b.box(Parts.COPPER, Vector3(0.03, 0.3 + 0.05 * k, thin), KitMesh.xf(Vector3(-0.38 + 0.13 * k, 0.36 + 0.025 * k, 0)), 0.003)
	b.box(Parts.COPPER, Vector3(0.5, 0.035, thin), KitMesh.xf(Vector3(-0.18, 0.32, 0)), 0.003)
	b.box(Parts.LEAF[0], Vector3(0.09, 0.6, thin), KitMesh.xf(Vector3(0.62, 0.48, 0)), 0.004)
	for c: Vector3 in [Vector3(0.62, 1.0, 0.27), Vector3(0.4, 0.86, 0.2), Vector3(0.84, 0.86, 0.2)]:  # x, y, how wide
		b.cyl(Parts.LEAF[0], c.z, thin, KitMesh.xf(Vector3(c.x, c.y, -thin * 0.5), Vector3(90, 0, 0)), 0.005, 14)


## Stuck, and a little askew.
func before() -> void:
	set_process(false)
	_wind = 0.0
	_vane.rotation = Vector3(0.0, 0.9, 0.16)


func come() -> void:
	for k: int in 3:
		knock("squeak", 0.5 + 0.06 * k, -3.0, Vector3(0, HIGH, 0))
		var tw: Tween = create_tween()
		tw.tween_property(_vane, "rotation:y", 0.9 + [0.25, 0.1, 0.8][k], 0.35).set_trans(Tween.TRANS_BACK)
		tw.parallel().tween_property(_vane, "rotation:z", [0.12, 0.08, 0.0][k], 0.35)
		await rest(0.75)
	knock("whoosh", 1.2, -8.0, Vector3(0, HIGH, 0))
	_speed = 7.0
	set_process(true)
	await rest(3.0)


func after() -> void:
	_vane.rotation = Vector3(0.0, _vane.rotation.y, 0.0)
	set_process(not Settings.reduced_motion)


func tend(lumi: Vector3) -> void:
	super(lumi)
	if not _old and marks.playing_id != id:
		set_process(not Settings.reduced_motion and lumi.distance_to(at.origin) < NEAR_M)


func _process(delta: float) -> void:
	if _vane == null or Settings.reduced_motion:
		set_process(false)
		return
	_t += delta
	_wind = move_toward(_wind, 1.0 if absf(_speed) < 0.4 else 0.0, delta * 0.5)
	_speed = lerpf(_speed, 0.0, 1.0 - exp(-delta * 0.55))
	var sway: float = 0.5 * sin(_t * 0.31) + 0.22 * sin(_t * 0.83 + 1.0)
	_vane.rotation.y += (_speed + _wind * 0.3 * sway) * delta


func _spin() -> void:
	used(tr("Round it goes. The little gate stays shut."))
	if not Settings.reduced_motion:
		_speed = minf(_speed + 6.5, 14.0)
		set_process(true)
	knock("squeak", 0.8, -8.0, Vector3(0, HIGH, 0))
	knock("whoosh", 1.4, -9.0, Vector3(0, HIGH, 0))
