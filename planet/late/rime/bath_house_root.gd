extends Node3D
## [late works] The Warm House's root: day and night, and the cameras of the purchase film.

var mats: Array[ShaderMaterial] = []   ## those with a "night"
var lamps: Array[OmniLight3D] = []
var stage := 1


func set_night(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	var glow: float = smoothstep(0.15, 0.85, k)
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("night", glow)
	for l: OmniLight3D in lamps:
		var day: float = l.get_meta("day", 0.0)
		l.light_energy = float(l.get_meta("full", 2.0)) * lerpf(day, 1.0, glow)
		l.visible = l.light_energy > 0.01


func film_cams() -> Array:
	match stage:
		1:
			return [[Vector3(15, 7.5, 31), Vector3(-3.5, 5.4, 4), 3.2], [Vector3(-1.5, 2.6, 27), Vector3(-4.5, 4.2, 12), 2.6], [Vector3(-0.2, 3.7, 8.7), Vector3(-7.4, 2.4, -1), 2.8]]
		2:
			return [[Vector3(19, 11, 27), Vector3(6.5, 3, 1), 3.2], [Vector3(8.4, 2.6, 18.5), Vector3(10.2, 2.6, 2), 2.8], [Vector3(6.4, 4.4, 2.2), Vector3(13, 3.6, -5), 2.6]]
	return [[Vector3(24, 14, 30), Vector3(0, 8, -4), 3.2], [Vector3(10.6, 5.6, 4.2), Vector3(8.4, 5.4, -9), 3.0], [Vector3(11.6, 8.0, -9.5), Vector3(-2, 8.4, -14.5), 3.0]]
