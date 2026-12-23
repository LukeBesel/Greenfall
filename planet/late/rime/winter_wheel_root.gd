extends Node3D
## [late] The Winter Wheel's root: turns it, keeps its cabins upright, and lights it at night.

const Geo := preload("winter_wheel_geo.gd")
const Rim := preload("winter_wheel_rim.gd")
const Frame := preload("winter_wheel_frame.gd")

const TURN: float = TAU / 240.0        # one turn in four minutes
const FAR: float = 700.0               # nobody sees it move from there

var stage: int = 1
var night: float = 0.0
var night_mats: Array[ShaderMaterial] = []
var trim: ShaderMaterial
var night_lights: Array[Dictionary] = []   # {light, day, night}
var spin: Array[Node3D] = []               # turn round the spindle
var cabins: MultiMesh
var tyres: MultiMesh
var angle: float = 0.0
var cams: Array = []

var _look: float = 0.0


func _ready() -> void:
	set_process(cabins != null)
	set_night(night)


func set_night(k: float) -> void:
	night = clampf(k, 0.0, 1.0)
	for m: ShaderMaterial in night_mats:
		m.set_shader_parameter("night", night)
	if trim:
		trim.set_shader_parameter("energy", lerpf(0.9, 3.2, night))
	for d: Dictionary in night_lights:
		var l: Light3D = d["light"]
		l.light_energy = lerpf(d["day"], d["night"], night)
		l.visible = l.light_energy > 0.02


func film_cams() -> Array:
	return cams


func _process(delta: float) -> void:
	angle = fmod(angle + TURN * delta, TAU)
	if _look > 0.0:              # far away: it still knows where it is, nothing is moved
		_look -= delta
		return
	if not is_visible_in_tree():
		_look = 0.5
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position) > FAR * FAR:
		_look = 0.5
		return
	pose()


func pose() -> void:
	for n: Node3D in spin:
		n.rotation.z = -angle
	if cabins:
		for i: int in Rim.CABINS:
			cabins.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, Frame.HUB_Y, 0) + Geo.wp(i * Rim.STEP + rad_to_deg(angle), Rim.R_PIVOT, 0.0)))
	if tyres:
		for i: int in 8:
			tyres.set_instance_transform(i, Rim.tyre_xf(i, angle * Rim.RAIL_R / Rim.TYRE_R))
