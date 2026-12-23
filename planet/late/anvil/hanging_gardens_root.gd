extends Node3D
## [late works] The Hanging Gardens' root: day and night, the big fan's slow turn, the purchase film's cameras.

var mats: Array[ShaderMaterial] = []   ## those with a "night"
var lamps: Array[OmniLight3D] = []
var fan: Node3D
var stage := 1


func _process(delta: float) -> void:
	if fan:
		fan.rotate_object_local(Vector3.BACK, delta * 0.32)


func set_night(k: float) -> void:
	var glow: float = smoothstep(0.15, 0.85, clampf(k, 0.0, 1.0))
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("night", glow)
	for l: OmniLight3D in lamps:
		l.light_energy = float(l.get_meta("full", 2.0)) * glow
		l.visible = glow > 0.01


func film_cams() -> Array:
	match stage:
		1:
			return [[Vector3(34, 10, 42), Vector3(0, 8, 0), 3.2], [Vector3(8, 3.4, 29), Vector3(0, 8, 2), 2.8], [Vector3(21, 7, 19), Vector3(9, 3.5, 5), 2.6]]
		2:
			return [[Vector3(30, 17, 38), Vector3(0, 8, 0), 3.2], [Vector3(-3.5, 6.5, 24), Vector3(0, 7, 0), 3.0], [Vector3(-27, 9, 20), Vector3(-4, 8, 2), 2.6]]
	return [[Vector3(33, 13, 40), Vector3(0, 12, -4), 3.2], [Vector3(-13, 21.5, 11), Vector3(1, 17.5, -13), 3.2], [Vector3(7, 5, 30), Vector3(0, 11, 0), 3.0]]
