extends Node3D
## [late works] The Reef Hall's root: day and night, and the cameras of the purchase film.

var mats: Array[ShaderMaterial] = []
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
			return [[Vector3(23, 7, 31), Vector3(0, 4.5, 2), 3.2], [Vector3(5.5, 3.2, 24), Vector3(0, 4.5, 8), 2.6], [Vector3(0, 3.0, 7.2), Vector3(0, 3.2, -6), 3.0]]
		2:
			return [[Vector3(30, 15, -20), Vector3(0, 5.5, -7), 3.2], [Vector3(0, 2.7, 1.6), Vector3(0, 2.6, -8), 2.8], [Vector3(0.7, 2.2, -11.6), Vector3(-0.6, 3.6, -5.5), 3.0]]
	return [[Vector3(25, 8.5, 31), Vector3(0, 7.5, 2), 3.2], [Vector3(-4.4, 2.8, 8.0), Vector3(1.6, 4.4, 1.5), 3.0], [Vector3(13, 5, 27), Vector3(0, 7, 6), 3.0]]
