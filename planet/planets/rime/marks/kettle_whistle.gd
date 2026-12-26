extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 65%, Pipe Bend: the referee's whistle, three organ pipes on a steam pipe. E pulls the chain.

const PIPES: Array[Vector2] = [Vector2(-0.34, 0.95), Vector2(0.0, 0.7), Vector2(0.34, 0.5)]  # x, how long
const PIPE_Y: float = 1.35

var _grip: Node3D
var _steam: Array[CPUParticles3D] = []
var _busy: bool = false


func plan() -> void:
	lay(0, 27.5, 3.2, Vector2(1.3, 1.0))


func stand() -> void:
	set_stage()
	_steam.clear()
	var b: KitMesh.Builder = Road.kit(430)
	Props.tube(b, "paint:#8b949c", Transform3D.IDENTITY, [Vector3(-0.75, -0.4, 0), Vector3(-0.75, 1.05, 0), Vector3(-0.6, 1.22, 0), Vector3(0.55, 1.22, 0)], 0.1, 12)
	b.rod("paint:#8b949c", Vector3(0.55, 1.22, 0), Vector3(0.62, 1.22, 0), 0.14, 12)
	b.rod(Road.m("timber2"), Vector3(0.45, -0.5, -0.02), Vector3(0.45, 1.13, -0.02), 0.06, 7)
	b.rod("paint:#f0b429", Vector3(-0.75, 0.5, 0), Vector3(-0.75, 0.62, 0), 0.14, 12)
	for p: Vector2 in PIPES:  # brass, with a mouth cut into each
		b.rod("paint:#2a2f36", Vector3(p.x, 1.28, 0), Vector3(p.x, PIPE_Y, 0), 0.045, 8)
		Props.turned(b, "paint:#c9973a", Transform3D(Basis(), Vector3(p.x, PIPE_Y, 0)), [Vector3(0, 0, 0), Vector3(0.05, 0, 0), Vector3(0.105, 0.08, 0), Vector3(0.105, p.y, 0), Vector3(0.12, p.y + 0.02, 0), Vector3(0.05, p.y + 0.07, 0), Vector3(0, p.y + 0.07, 0)], 14)
		b.box("paint:#2a2f36", Vector3(0.13, 0.05, 0.05), KitMesh.xf(Vector3(p.x, PIPE_Y + 0.15, 0.085)), 0.008)
	shown(b)
	_grip = Node3D.new()
	body.add_child(_grip)
	var g: KitMesh.Builder = Road.kit(431)
	g.rod("steel", Vector3(0.62, 1.2, 0.12), Vector3(0.62, 0.78, 0.12), 0.01, 6)
	g.rod("paint:#b5392f", Vector3(0.52, 0.76, 0.12), Vector3(0.72, 0.76, 0.12), 0.03, 8)
	shown(g, _grip)
	for p: Vector2 in PIPES:
		var s: CPUParticles3D = Props.puff(0.75)
		body.add_child(s)
		s.position = Vector3(p.x, PIPE_Y + p.y + 0.08, 0)
		_steam.append(s)
	solid(at.translated_local(Vector3(-0.1, 0, 0)), Vector3(1.4, 1.9, 0.3))
	use_at(at.translated_local(Vector3(0.2, 0, 0.8)), tr("%s   blow the whistle"), _blow, 2.6)


func play() -> void:
	await rise(2.6, 1.6)
	_sound()
	while _busy:
		await get_tree().process_frame


func _blow() -> void:
	if _busy:
		return
	used("blows", tr("Loud enough for the whole moon."))
	_sound()


func _sound() -> void:
	if _busy:
		return
	_busy = true
	knock("steam", 0.8, -4.0)
	var tw: Tween = create_tween()
	tw.tween_property(_grip, "position:y", -0.14, 0.12)
	for k: int in _steam.size():
		tw.tween_callback(_steam[k].restart)
		tw.tween_callback(knock.bind("whoosh", [1.5, 1.9, 2.3][k], -6.0))
		tw.tween_interval(0.16)
	tw.tween_property(_grip, "position:y", 0.0, 0.4)
	tw.tween_interval(0.8)
	tw.tween_callback(func() -> void: _busy = false)
