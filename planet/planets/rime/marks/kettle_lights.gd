extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 40%, Lantern Lake: a target made of ice lamps, for matches at night. E changes which rings are lit. The lamps only
## glow, they are no lights of the engine's.

const RINGS: Array[Vector2] = [Vector2(2.1, 14), Vector2(1.15, 8), Vector2(0.0, 1)]  # radius, lamps
const LIT: Array[Array] = [[0, 1, 2], [0, 2], [1, 2], [2]]

var _glow: Array[MeshInstance3D] = []


func plan() -> void:
	lay(0, 29.5, 0.0, Vector2(2.7, 2.7))


func stand() -> void:
	set_stage()
	_glow.clear()
	var b: KitMesh.Builder = Road.kit(406)
	Props.ring(b, "paint:#a9c6d6", Transform3D(Basis(), Vector3(0, 0.05, 0)), 0.0, 2.45, 36)
	for k: int in RINGS.size():
		var g: KitMesh.Builder = Road.kit(410 + k)
		for i: int in int(RINGS[k].y):
			var a: float = TAU * i / RINGS[k].y
			var p := Vector3(cos(a) * RINGS[k].x, 0.05, sin(a) * RINGS[k].x)
			var t := Transform3D(Basis(Vector3.UP, -a), p)
			# A jar of ice with its wall broken open to the outside, a flame in it.
			Props.turned(b, "paint:#cfe4ee", t, [Vector3(0.13, 0, 0), Vector3(0.15, 0.03, 0), Vector3(0.14, 0.2, 0), Vector3(0.1, 0.25, 0), Vector3(0.075, 0.25, 0), Vector3(0.07, 0.08, 0), Vector3(0, 0.08, 0)], 9)
			Props.turned(g, "trim:warm", t, [Vector3(0.055, 0.08, 0), Vector3(0.075, 0.15, 0), Vector3(0.04, 0.27, 0), Vector3(0, 0.33, 0)], 7)
		_glow.append(shown(g, null, false))
	shown(b, null, false)
	use_at(at, tr("%s   change the lights"), _change, 3.4)
	_light()


func _light() -> void:
	var on: Array = LIT[int(state().get("changes", 0)) % LIT.size()]
	for k: int in _glow.size():
		_glow[k].visible = k in on


func play() -> void:
	for g: MeshInstance3D in _glow:
		g.visible = false
	await rise(0.5, 2.6)
	for k: int in [2, 1, 0]:
		await get_tree().create_timer(0.55).timeout
		_glow[k].visible = true
		knock("chime", 0.8 + 0.2 * (2 - k), -9.0)
	_light()


func _change() -> void:
	used("changes", tr("Small rings for the good ones, big rings for the soup team."))
	_light()
	knock("click", 0.9, -6.0)
