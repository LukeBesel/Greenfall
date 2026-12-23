extends Node3D
## [late] The root of The Long Wire (long_wire.gd): what the ride asks for (systems/late/late_ride.gd), the trolley on
## the cable, the great wheels that turn as he goes round them, the night, and the lamps that wake as he passes.

const Path := preload("long_wire_path.gd")

const TOWER := Vector3(-15.0, 0.0, 11.0)
const LIFT := Vector3(-15.0, 0.16, 15.9)
const DECK_Y: float = 31.6
const PIVOT: float = 1.82          # over his feet: the bar the hook holds
const AMBER := Color(1.0, 0.6, 0.27)

var stage: int = 1
var lift_car: Node3D
var car: Node3D
var hanger: Node3D                 # the rod, as long as it needs to be
var hook: Node3D
var carriage: Node3D
var wheels: Array[MultiMesh] = []      # the same places in each: iron, panes
var wheel_at: PackedVector3Array = []
var night_mats: Array[ShaderMaterial] = []
var lamp_mat: ShaderMaterial
var washed: Array[GeometryInstance3D] = []
var wash: ShaderMaterial
var lights: Array[OmniLight3D] = []
var _night: float = 0.0
var _turn: float = 0.0
var _spin: float = 0.0
var _want: float = 0.0
var _rider: float = -100.0
var _ride: float = 0.0
var _on: bool = false


func _ready() -> void:
	set_night(_night)
	_pose(0.0)
	set_process(false)


func _process(delta: float) -> void:
	_spin = move_toward(_spin, _want if _on else 0.0, delta * 0.7)
	_ride = move_toward(_ride, 1.0 if _on else 0.0, delta * (1.2 if _on else 0.22))
	if not _on:
		_rider += delta * 5.0  # the last lamps go out one after the other
	_turn = fposmod(_turn + _spin * delta, TAU)
	turn_wheels()
	if lamp_mat:
		lamp_mat.set_shader_parameter("rider", _rider)
		lamp_mat.set_shader_parameter("ride", _ride)
	if not _on and _spin <= 0.0 and _ride <= 0.0:
		set_process(false)


func turn_wheels() -> void:
	for i: int in wheel_at.size():
		var t := Transform3D(Basis(Vector3.UP, _turn + i * 0.4), wheel_at[i])
		for m: MultiMesh in wheels:
			m.set_instance_transform(i, t)


func set_night(k: float) -> void:
	_night = clampf(k, 0.0, 1.0)
	for m: ShaderMaterial in night_mats:
		m.set_shader_parameter("night", _night)
	var dark: bool = _night > 0.02
	for g: GeometryInstance3D in washed:
		g.material_overlay = (g.get_meta("wash", wash) as Material) if dark else null
	for l: OmniLight3D in lights:
		l.light_energy = float(l.get_meta("full")) * _night
		l.visible = dark


func film_cams() -> Array:
	if stage == 1:
		return [[Vector3(20, 12, 80), Vector3(0, 18, -4), 4.5], [Vector3(25, 13, 52), Vector3(-6, 20, 6), 4.0], [Vector3(-11, 5, 32), Vector3(4, 5.5, 0), 4.0]]
	return [[Vector3(46, 12, 70), Vector3(0, 17, 0), 4.5], [Vector3(50, 33, 47), Vector3(27, 26, 16), 4.0], [Vector3(-10, 4.2, 24), Vector3(3, 2.4, -3), 4.0]]


# --- the ride --------------------------------------------------------------------------------------------

func ride_path() -> Curve3D:
	return Path.data()["curve"]


## The lift's platform at the ground and at the deck, then on foot to the seat.
func ride_lift() -> Array[Vector3]:
	var up: float = DECK_Y - LIFT.y
	return [LIFT, LIFT + Vector3(0, up, 0), LIFT + Vector3(-0.3, up, -2.2), LIFT + Vector3(-1.1, up, -4.0), Path.feet(0.0)]


func ride_lift_car() -> Node3D:
	return lift_car


## Out in the open on the yard's side, and round to the right: the nearest wheel is on the left.
func ride_lift_cam(k: float) -> Vector3:
	var a: float = deg_to_rad(lerpf(-8.0, 40.0, smoothstep(0.0, 0.9, k)))
	return LIFT + Vector3(sin(a) * 6.4, lerpf(2.2, DECK_Y + 2.7, k), cos(a) * 6.4)


func ride_car() -> Node3D:
	return car


func ride_speed() -> Dictionary:
	return Path.SPEED


func ride_look() -> Dictionary:
	return {"distance": 5.4, "pitch": -0.27, "fov": 72.0, "ahead": 7.0, "pipe": 0.0}


## How far he swings out at `s` metres (radians, + in a bend to the right).
func ride_bank(s: float) -> float:
	return Path.bank(s)


func ride_prompt() -> String:
	return tr("E   Take the lift and ride the wire")


## Every frame of a ride: where he is on the line; `on` false when it is over.
func ride_at(s: float, speed: float, on: bool) -> void:
	_on = on
	_want = speed / Path.WHEEL_R
	if on:
		_rider = s
		_pose(s)
	else:
		_rest()
	set_process(true)


## The hook and the little carriage: the ride moves the seat, these keep hold of the cable over it.
func _pose(s: float) -> void:
	if car == null:
		return
	var inv: Transform3D = car.transform.affine_inverse()
	var bar: Vector3 = car.transform * Vector3(0, PIVOT, 0)
	# On a slope the bar is a little ahead of his feet: the hook hangs from the cable right over the bar.
	var w: Transform3D = Path.wire(s)
	w = Path.wire(s + (bar - car.position).dot((-w.basis.z * Vector3(1, 0, 1)).normalized()))
	carriage.transform = inv * w
	var up: Vector3 = w.origin - bar
	var l: float = maxf(up.length(), 0.2)
	var y: Vector3 = up / l
	var z: Vector3 = w.basis.z
	var x: Vector3 = y.cross(z).normalized()
	var b := Basis(x, y, x.cross(y))
	hanger.transform = inv * Transform3D(Basis(x, y * (l / (Path.HANG - PIVOT)), b.z), w.origin)
	hook.transform = inv * Transform3D(b, bar)


## As it hangs when the seat stands level under the cable.
func _rest() -> void:
	carriage.transform = Transform3D(Basis(), Vector3(0, Path.HANG, 0))
	hanger.transform = carriage.transform
	hook.transform = Transform3D(Basis(), Vector3(0, PIVOT, 0))
