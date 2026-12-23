extends Node3D
## [late works] The Palm House's root: day and night, and the cameras of the purchase film.

var mats: Array[ShaderMaterial] = []   ## those with a "night"
var lamps: Array[OmniLight3D] = []
var stage := 1


func set_night(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	var glow: float = smoothstep(0.15, 0.85, k)
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("night", glow)
	for l: OmniLight3D in lamps:
		l.light_energy = float(l.get_meta("full", 2.0)) * glow
		l.visible = glow > 0.01


func film_cams() -> Array:
	match stage:
		1:
			return [[Vector3(30, 9, 44), Vector3(0, 7.5, 0), 3.2], [Vector3(6, 3.4, 27), Vector3(0, 7, 4), 2.6], [Vector3(0, 3.6, 12.5), Vector3(0, 5.5, -8), 2.6]]
		2:
			return [[Vector3(3.2, 2.6, 11.5), Vector3(0, 1.4, 0), 3.0], [Vector3(3.0, 2.4, -5.0), Vector3(0, 2.0, -14), 3.0], [Vector3(16, 6, 34), Vector3(0, 6, 4), 2.4]]
	return [[Vector3(0, 4.2, 12.8), Vector3(0, 5.6, -8), 3.2], [Vector3(-8.6, 5.6, -11.5), Vector3(2, 4.0, 4), 3.0], [Vector3(26, 7, 40), Vector3(0, 7.5, 2), 3.2]]
