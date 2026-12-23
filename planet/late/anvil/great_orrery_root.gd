extends Node3D
## [late] The Great Orrery's root: the slow turning and the nights (great_orrery.gd builds what it moves).
## Everything stands where the clock says it stands, so it may stop when nobody is near and go on later.

const Parts := preload("great_orrery_parts.gd")

const FAR: float = 520.0        # beyond this nothing turns
const NEAR: float = 140.0       # beyond this the wheels in the housings rest

var stage: int = 1
var night: float = 0.0
var night_mats: Array[ShaderMaterial] = []   # those with a `night` uniform
var night_lights: Array[Dictionary] = []     # {light, day, night}
var turning: Array[Dictionary] = []          # {node, rate (radians a second), phase}
var wheels: MultiMesh
var cams: Array = []

var _t: float = 0.0
var _look: float = 0.0
var _dist: float = 0.0


func _ready() -> void:
	set_night(night)


func set_night(k: float) -> void:
	night = clampf(k, 0.0, 1.0)
	for m: ShaderMaterial in night_mats:
		m.set_shader_parameter("night", night)
	for d: Dictionary in night_lights:
		var l: Light3D = d["light"]
		l.light_energy = lerpf(d["day"], d["night"], night)
		l.visible = l.light_energy > 0.02


func film_cams() -> Array:
	return cams


func _process(delta: float) -> void:
	if stage < 2 or not is_visible_in_tree():
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		var cam: Camera3D = get_viewport().get_camera_3d()
		_dist = cam.global_position.distance_to(global_position) if cam else 0.0
	if _dist > FAR:
		return
	_t += delta
	for d: Dictionary in turning:
		(d["node"] as Node3D).rotation.y = fposmod(float(d["phase"]) + float(d["rate"]) * _t, TAU)
	if wheels and _dist < NEAR:
		var xfs: Array[Transform3D] = Parts.house_wheels(_t * 0.12)
		for i: int in xfs.size():
			wheels.set_instance_transform(i, xfs[i])
