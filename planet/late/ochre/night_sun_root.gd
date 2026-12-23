extends Node3D
## [late] The Night Sun's root: its slow motion and its nights (night_sun.gd builds what it moves).

const Geo := preload("night_sun_geo.gd")
const Crown := preload("night_sun_crown.gd")

const DAY_TILT := Vector2(24.0, 50.0)  # how far a petal may lean out by day, in degrees from upright
const NIGHT_TILT: float = 70.0
const LIFT_SPEED: float = 1.3
const LIFT_WAIT: float = 9.0

var stage: int = 1
var night: float = 0.0
var night_mats: Array[ShaderMaterial] = []   # those with a `night` uniform
var trim: ShaderMaterial
var washed: Array[Array] = []                # stage 4: [material, the light laid over it at night]
var night_lights: Array[Dictionary] = []     # {light, day, night}
var night_only: Array[Node3D] = []
var petals: MultiMesh
var lift: Node3D
var lift_y := Vector2(1.2, 58.0)
## Set to a height to hold the lift there (a ride that takes it over); under 0 it runs by itself.
var lift_hold: float = -1.0
var crane: Node3D
var cams: Array = []

var _tilt := PackedFloat32Array()
var _tick: float = 0.0
var _look: float = 0.0
var _t: float = 0.0
var _sun: DirectionalLight3D
var _dir: int = 1
var _wait: float = 4.0


func _ready() -> void:
	_sun = _find_sun()
	if petals:
		_tilt.resize(Crown.PETALS)
		_aim(1.0)
	set_night(night)


func set_night(k: float) -> void:
	var jump: bool = absf(clampf(k, 0.0, 1.0) - night) > 0.5
	night = clampf(k, 0.0, 1.0)
	if jump and petals and not _tilt.is_empty():
		_aim(1.0)  # a night that starts at once (a load, a sleep) finds the petals already open
	for m: ShaderMaterial in night_mats:
		m.set_shader_parameter("night", night)
	for q: Array in washed:
		var wash: ShaderMaterial = q[1]
		(q[0] as Material).next_pass = wash if night > 0.02 else null
		if is_inside_tree():
			wash.set_shader_parameter("lens_w", global_transform * Crown.LENS)
			wash.set_shader_parameter("up_w", global_transform.basis.y.normalized())
	if trim:
		trim.set_shader_parameter("energy", lerpf(0.7, 1.5, night))
	for d: Dictionary in night_lights:
		var l: Light3D = d["light"]
		l.light_energy = lerpf(d["day"], d["night"], night)
		l.visible = l.light_energy > 0.02
	for n: Node3D in night_only:
		n.visible = night > 0.02


func film_cams() -> Array:
	return cams


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if crane:
		crane.rotation.y = deg_to_rad(35.0 + 28.0 * sin(_t * 0.09))
	if lift:
		_move_lift(delta)
	if petals:
		_tick -= delta
		if _tick <= 0.0:
			_tick = 0.1
			_look -= 0.1
			if _look <= 0.0:  # the stronger sun may have changed
				_look = 15.0
				_sun = _find_sun()
			_aim(0.012)


func _move_lift(delta: float) -> void:
	if lift_hold >= 0.0:
		lift.position.y = lift_hold
		return
	if _wait > 0.0:
		_wait -= delta
		return
	var goal: float = lift_y.y if _dir > 0 else lift_y.x
	var left: float = absf(goal - lift.position.y)
	# Slow away and slow in.
	var v: float = LIFT_SPEED * clampf(minf(left, absf(lift.position.y - (lift_y.x if _dir > 0 else lift_y.y)) + 0.15) * 0.8, 0.12, 1.0)
	lift.position.y = move_toward(lift.position.y, goal, v * delta)
	if left < 0.01:
		_dir = -_dir
		_wait = LIFT_WAIT


## Every petal leans so that its mirrors throw the sun into the lens; at night they lie open.
func _aim(rate: float) -> void:
	var s := Vector3(0.45, 0.67, 0.58)
	var up: bool = true
	if is_instance_valid(_sun) and is_inside_tree():
		s = (global_transform.basis.inverse() * _sun.global_transform.basis.z).normalized()
		up = s.y > 0.05
	var moved: bool = rate >= 1.0
	for i: int in Crown.PETALS:
		var a: float = i * 360.0 / Crown.PETALS
		var out: Vector3 = Geo.at(a, 1.0, 0.0)
		var want: float = NIGHT_TILT
		if up:
			var mid: Vector3 = out * (Crown.HINGE_R + 2.0) + Vector3(0, Crown.HINGE_Y + 2.6, 0)
			var h: Vector3 = (s + (Crown.LENS - mid).normalized()).normalized()
			want = lerpf(clampf(rad_to_deg(atan2(h.y, -h.dot(out))), DAY_TILT.x, DAY_TILT.y), NIGHT_TILT, night)
		if absf(want - _tilt[i]) > 0.02:
			_tilt[i] = lerpf(_tilt[i], want, rate)
			moved = true
	if moved:
		for i: int in Crown.PETALS:
			petals.set_instance_transform(i, petal_xf(i, _tilt[i]))


static func petal_xf(i: int, tilt_deg: float) -> Transform3D:
	var t: float = deg_to_rad(tilt_deg)
	# Local +Y along the petal (up and out), +Z its mirrors (in and up).
	var b := Basis(Vector3.LEFT, Vector3(0, cos(t), sin(t)), Vector3(0, sin(t), -cos(t)))
	return Geo.pol(i * 360.0 / Crown.PETALS) * Transform3D(b, Vector3(0, Crown.HINGE_Y, Crown.HINGE_R))


func _find_sun() -> DirectionalLight3D:
	var best: DirectionalLight3D = null
	for n: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var l: DirectionalLight3D = n
		if l.is_visible_in_tree() and (best == null or l.light_energy > best.light_energy):
			best = l
	return best
