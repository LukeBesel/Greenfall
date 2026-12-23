extends Node3D
## [late] The root of The Long Slide (long_slide.gd): what the ride asks for (systems/late/late_ride.gd), the night,
## the lights that run ahead of Lumi, and the splash.

const Path := preload("long_slide_path.gd")

const LIFT := Vector3(-6.7, 0.0, 13.6)
const DECK_CORNER := Vector3(-3.24, 0.0, 8.3)
const GANG: float = 6.33  # LIFT to DECK_CORNER

var stage: int = 1
var glass: Array[ShaderMaterial] = []
var lights_mat: ShaderMaterial
var lamps: Array[OmniLight3D] = []
var pool_trim: MeshInstance3D
var water: ShaderMaterial
var splash: CPUParticles3D
var lift_car: Node3D
var _night: float = 0.0
var _rider: float = -100.0
var _t: float = 0.0


func _ready() -> void:
	for m: ShaderMaterial in glass:
		m.set_shader_parameter("lit", 1.0 if stage >= 2 else 0.0)
	set_night(_night)
	set_process(water != null)


func _process(delta: float) -> void:
	_t += delta
	water.set_shader_parameter("time_s", _t)


func set_night(k: float) -> void:
	_night = clampf(k, 0.0, 1.0)
	for m: ShaderMaterial in glass:
		m.set_shader_parameter("night", _night)
	if lights_mat:
		lights_mat.set_shader_parameter("night", _night)
	for l: OmniLight3D in lamps:
		l.light_energy = 1.5 * _night
		l.visible = _night > 0.02


func film_cams() -> Array:
	if stage == 1:
		return [[Vector3(34, 5, 58), Vector3(0, 26, 6), 4.5], [Vector3(27, 44, 30), Vector3(2, 34, 12), 4.0], [Vector3(-9, 3.2, 44), Vector3(-6, 6, 14), 4.0]]
	return [[Vector3(-32, 7, 52), Vector3(0, 24, 4), 4.5], [Vector3(29, 55, 12), Vector3(14, 51.5, 0), 3.5], [Vector3(6.5, 2.4, 50), Vector3(-1.5, 1.6, 38), 4.0]]


# --- the ride --------------------------------------------------------------------------------------------

func ride_path() -> Curve3D:
	return Path.data()["curve"]


## The stand, the top of the lift, then on foot along the gangway to the mouth of the glass.
func ride_lift() -> Array[Vector3]:
	return [LIFT + Vector3(0, 0.12, 0), LIFT + Vector3(0, 58, 0), DECK_CORNER + Vector3(-0.3, 58, 0.45), Vector3(-1.75, 58.0, 6.95), Vector3(-0.8, 58.12, 6.2), Vector3(0.0, 58.2, 6.0)]


## The lift's own frame: the car at the origin, the gangway towards -z.
static func lift_frame() -> Transform3D:
	return Transform3D(Basis.looking_at((DECK_CORNER - LIFT).normalized(), Vector3.UP), LIFT)


## Goes up with him between the first two points of the lift.
func ride_lift_car() -> Node3D:
	return lift_car


## Where the camera is while the lift goes up (k 0 to 1): on its open side, inside the wide turn of the glass.
func ride_lift_cam(k: float) -> Vector3:
	var e: float = smoothstep(0.0, 1.0, k)
	var a: float = deg_to_rad(lerpf(4.0, -84.0, smoothstep(0.0, 0.45, k)))
	return LIFT + Vector3(0, lerpf(2.4, 60.6, k), 0) + Vector3(sin(a), 0, cos(a)) * lerpf(4.9, 4.4, e)


func ride_speed() -> Dictionary:
	return {"min": 4.0, "max": 16.0, "gravity": 0.6, "drag": 0.009, "end": 2.4}


func ride_look() -> Dictionary:
	return {"distance": 4.9, "pitch": -0.37, "fov": 68.0, "pipe": 0.95, "ahead": 4.5}


## How far the glass leans at `s` metres (radians, + to the right): he leans with it.
func ride_bank(s: float) -> float:
	return Path.bank(s)


func ride_prompt() -> String:
	return tr("E   Take the lift and slide down")


## Every frame of a ride: where he is on the line; `on` false when it is over.
func ride_at(s: float, _speed: float, on: bool) -> void:
	_rider = s if on else -100.0
	for m: ShaderMaterial in glass:
		m.set_shader_parameter("rider", _rider)
	if lights_mat:
		lights_mat.set_shader_parameter("rider", _rider)
	if splash:
		var left: float = Path.length() - s
		splash.emitting = on and left < 5.6 and left > 1.4
		if splash.emitting:
			splash.position = Path.frame(s).origin
