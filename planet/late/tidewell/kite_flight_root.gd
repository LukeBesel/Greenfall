extends Node3D
## [late] The root of The Kite Flight (kite_flight.gd): what the ride asks for (systems/late/late_ride.gd), the night,
## and the glider that stays on the landing deck after a flight until the next one starts.

const Path := preload("kite_flight_path.gd")
const Mast := preload("kite_flight_mast.gd")

var stage: int = 1
var glow: ShaderMaterial
var cloth: Array[ShaderMaterial] = []
var lamps: Array[OmniLight3D] = []
var energy: PackedFloat32Array = []
var lift_car: Node3D
var car: Node3D
var landed: Node3D
var spare: Node3D
## The sails of the two patterns (stage 1 has one).
var sails: Array[ArrayMesh] = []
var _night: float = 0.0
var _home := Transform3D.IDENTITY
var _flying: bool = false
var _roll: float = 0.0
var _pattern: int = 0


func _ready() -> void:
	_home = car.transform
	set_process(false)
	set_night(_night)


func set_night(k: float) -> void:
	_night = clampf(k, 0.0, 1.0)
	glow.set_shader_parameter("energy", lerpf(0.25, 1.9, _night))
	for m: ShaderMaterial in cloth:
		m.set_shader_parameter("night", _night)
	for i: int in lamps.size():
		lamps[i].light_energy = energy[i] * _night
		lamps[i].visible = _night > 0.02


func film_cams() -> Array:
	if stage == 1:
		return [[Vector3(38, 7, 46), Vector3(2, 19, 2), 4.5], [Vector3(-11, 36.5, -17), Vector3(0, 33, -1), 4.0], [Vector3(27, 5, 36), Vector3(14, 3, 20), 4.0]]
	return [[Vector3(-34, 6, 48), Vector3(1, 20, 0), 4.5], [Vector3(13, 38, -15), Vector3(0, 32.5, -1), 4.0], [Vector3(26, 6, 40), Vector3(9, 8, 14), 4.0]]


# --- the ride --------------------------------------------------------------------------------------------

func ride_path() -> Curve3D:
	return Path.data()["curve"]


## The lift's floor, the same up at the deck, then on foot between the booms and up the step into the seat.
func ride_lift() -> Array[Vector3]:
	return [Vector3(0, Mast.FLOOR + 0.12, Mast.LIFT_Z), Vector3(0, Mast.DECK + 0.02, Mast.LIFT_Z), Vector3(0, Mast.DECK, 3.4), Vector3(0, Mast.DECK + 0.02, 2.2),
		Vector3(0, Mast.DECK + 0.34, 1.4), Vector3(0, Mast.DECK + 0.65, 0.4)]


func ride_lift_car() -> Node3D:
	return lift_car


## Outside the mast on the yard's side and a little to the right, coming over the deck's edge at the top.
func ride_lift_cam(k: float) -> Vector3:
	return Vector3(lerpf(2.6, 6.2, smoothstep(0.0, 0.7, k)), lerpf(2.7, 35.2, k), lerpf(13.2, 9.4, smoothstep(0.3, 1.0, k)))


func ride_car() -> Node3D:
	return car


func ride_speed() -> Dictionary:
	return Path.SPEED


func ride_look() -> Dictionary:
	return {"distance": 8.4, "pitch": -0.3, "fov": 72.0, "ahead": 9.0, "pipe": 0.0}


func ride_bank(s: float) -> float:
	return Path.bank(s)


func ride_prompt() -> String:
	return tr("E   Take the lift and fly the glider")


## Every frame of a flight; once with `on` false when he gets off and again when the ride has let go of him.
func ride_at(_s: float, _speed: float, on: bool) -> void:
	if on and not _flying:
		_flying = true
		landed.visible = false
		if spare:
			spare.visible = true
		return
	if on or not _flying:
		return
	_flying = false
	# He jumps off forwards and the glider rolls back a little under him. A fresh one stands on the rail.
	landed.transform = _landed_at()
	_dress(landed, _pattern)
	landed.visible = true
	_roll = 0.0
	set_process(true)
	car.transform = _home
	if sails.size() > 1:
		_pattern = 1 - _pattern
		_dress(car, _pattern)
		_dress(spare, 1 - _pattern)


func _landed_at() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Path.END)


func _process(delta: float) -> void:
	_roll = minf(1.0, _roll + delta / 1.3)
	var e: float = 1.0 - pow(1.0 - _roll, 3.0)
	landed.transform = _landed_at() * Transform3D(Basis(), Vector3(0, 0, 1.5 * e))
	if _roll >= 1.0:
		set_process(false)


func wear(pattern: int) -> void:
	_pattern = pattern
	_dress(car, pattern)
	if spare:
		_dress(spare, 1 - pattern)


func _dress(g: Node3D, pattern: int) -> void:
	(g.get_node("Sails") as MeshInstance3D).mesh = sails[pattern % sails.size()]
