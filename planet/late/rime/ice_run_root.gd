extends Node3D
## [late] The root of The Ice Run (ice_run.gd): what the ride asks for (systems/late/late_ride.gd) and the night.

const Path := preload("ice_run_path.gd")

const TOWER := Vector3(-40.0, 0.0, 16.3)
const DECK_Y: float = 30.2
const LIFT := Vector3(-34.15, 0.2, 17.0)   # the middle of the cage's floor, down
const GATE_Z: float = 17.0

var stage: int = 1
var ice: ShaderMaterial
var block: ShaderMaterial
var lights: ShaderMaterial
var cloth: ShaderMaterial
var lamps: Array[OmniLight3D] = []
var lift_car: Node3D
var sled: Node3D
var wheel: Node3D
var _night: float = 0.0


func _ready() -> void:
	set_night(_night)


func set_night(k: float) -> void:
	_night = clampf(k, 0.0, 1.0)
	for m: ShaderMaterial in [ice, lights, cloth]:
		if m:
			m.set_shader_parameter("night", _night)
	if block:
		block.set_shader_parameter("glow", lerpf(0.02, 0.34 if stage >= 2 else 0.24, _night))
	for l: OmniLight3D in lamps:
		l.light_energy = float(l.get_meta("e")) * lerpf(float(l.get_meta("day", 0.0)), 1.0, _night)
		l.visible = l.light_energy > 0.02


func film_cams() -> Array:
	if stage == 1:
		return [[Vector3(58, 13, 66), Vector3(-4, 11, 2), 4.5], [Vector3(-14, 34, 4), Vector3(-36, 27, 2), 4.0], [Vector3(-13, 9.5, -14), Vector3(8, 7.5, -22), 4.0]]
	return [[Vector3(-14, 9, 62), Vector3(2, 9, 6), 4.5], [Vector3(-5.5, 3.9, 33.4), Vector3(2.4, 2.9, 24.6), 3.5], [Vector3(-58, 20, 46), Vector3(-20, 15, 4), 4.0]]


# --- the ride --------------------------------------------------------------------------------------------

func ride_path() -> Curve3D:
	return Path.data()["curve"]


## The cage, the top of the lift, over the gangway into the start house, round to the sled.
func ride_lift() -> Array[Vector3]:
	return [LIFT, Vector3(LIFT.x, DECK_Y, LIFT.z), Vector3(-36.6, DECK_Y, GATE_Z), Vector3(-38.3, DECK_Y, 16.0), Vector3(-39.0, DECK_Y + 0.05, 13.6)]


func ride_lift_car() -> Node3D:
	return lift_car


## Outside the cage, from the yard's side slowly round to where the start house stands open.
func ride_lift_cam(k: float) -> Vector3:
	var a: float = deg_to_rad(lerpf(48.0, 128.0, smoothstep(0.1, 1.0, k)))
	return Vector3(LIFT.x, lerpf(2.3, DECK_Y + 2.3, k), LIFT.z) + Vector3(sin(a), 0, cos(a)) * 5.2


func ride_car() -> Node3D:
	return sled


func ride_speed() -> Dictionary:
	return {"min": Path.V_MIN, "max": Path.V_MAX, "gravity": Path.GRAVITY, "drag": Path.DRAG, "friction": Path.FRICTION, "end": Path.V_END}


func ride_look() -> Dictionary:
	return {"distance": 5.6, "pitch": -0.33, "fov": 74.0, "pipe": 1.7, "ahead": 7.0}


## How far the ice leans at `s` metres (radians, + to the right).
func ride_bank(s: float) -> float:
	return Path.bank(s)


func ride_prompt() -> String:
	return tr("E   Take the lift and ride the bobsled")


## Every frame of a ride: the lights in the ice swell softly ahead of the sled.
func ride_at(s: float, _speed: float, on: bool) -> void:
	for m: ShaderMaterial in [ice, lights]:
		if m:
			m.set_shader_parameter("rider", s if on else -100.0)
