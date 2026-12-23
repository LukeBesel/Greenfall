extends Node3D
## [late] The Rain Tree's root: its nights and its film (rain_tree.gd builds it; the water moves in its shaders).

var night: float = 0.0
var night_mats: Array[ShaderMaterial] = []   # those with a `night` uniform
var trim: ShaderMaterial
var night_lights: Array[Dictionary] = []     # {light, day, night}
var cams: Array = []


func set_night(k: float) -> void:
	night = clampf(k, 0.0, 1.0)
	for m: ShaderMaterial in night_mats:
		m.set_shader_parameter("night", night)
	if trim:
		trim.set_shader_parameter("energy", lerpf(0.5, 1.2, night))
	for d: Dictionary in night_lights:
		var l: Light3D = d["light"]
		l.light_energy = lerpf(d["day"], d["night"], night)
		l.visible = l.light_energy > 0.02


func film_cams() -> Array:
	return cams
