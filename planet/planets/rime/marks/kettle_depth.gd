extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 75%, The Borehole: their kettle went down the shaft. A listening pipe goes down after it: E drops a pebble in, it
## clinks from wall to wall, and at the very bottom it hits a kettle.

const FALL_S: float = 4.2

var _pebble: MeshInstance3D
var _busy: bool = false


func plan() -> void:
	lay(0, 27.5, 3.1, Vector2(1.6, 1.1))


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(440)
	b.rod("paint:#3a4048", Vector3(0, -0.5, 0), Vector3(0, 0.92, 0), 0.09, 14)
	Props.turned(b, "paint:#d9772e", Transform3D(Basis(), Vector3(0, 0.88, 0)), [Vector3(0.1, 0, 0), Vector3(0.13, 0.04, 0), Vector3(0.28, 0.24, 0), Vector3(0.3, 0.25, 0), Vector3(0.28, 0.225, 0), Vector3(0.09, 0.03, 0), Vector3(0, 0.02, 0)], 18)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		b.rod("steel", Vector3(cos(a) * 0.42, 0.0, sin(a) * 0.42), Vector3(cos(a) * 0.09, 0.55, sin(a) * 0.09), 0.022, 6)
	# A bowl of pebbles on a post, and the point they were given.
	b.rod(Road.m("timber2"), Vector3(0.75, -0.4, 0.05), Vector3(0.75, 0.62, 0.05), 0.05, 7)
	Props.turned(b, "paint:#8f6a47", Transform3D(Basis(), Vector3(0.75, 0.62, 0.05)), [Vector3(0, 0, 0), Vector3(0.12, 0, 0), Vector3(0.21, 0.11, 0), Vector3(0.19, 0.11, 0), Vector3(0, 0.07, 0)], 14)
	for k: int in 7:
		Road._lay(b, "paint:#6b747e" if k % 2 else "paint:#8a929a", k, Vector3(0.75 + 0.09 * cos(k * 2.4), 0.735, 0.05 + 0.09 * sin(k * 2.4)), Vector3(0.042, 0.032, 0.038), k)
	sign_post(b, Vector3(-0.95, 0, 0.05), 1.05, 0.5, 1.1, "paint:#f3ead6")
	shown(b)
	words(tr("1 point\nfor distance"), Vector3(-0.95, 1.1, 0.09), 0.19, 0.92, Color(0.16, 0.18, 0.22))
	var p: KitMesh.Builder = Road.kit(441)
	Road._lay(p, "paint:#8a929a", 2, Vector3.ZERO, Vector3(0.045, 0.036, 0.04))
	_pebble = shown(p, null, false)
	_pebble.visible = false
	use_at(at.translated_local(Vector3(0.2, 0, 0.5)), tr("%s   drop a pebble in"), _drop, 2.6)


func play() -> void:
	await rise(1.9, 1.8)


func _drop() -> void:
	if _busy:
		return
	_busy = true
	var first: bool = used("pebbles") == 1
	_pebble.visible = true
	_pebble.position = Vector3(0.2, 1.5, 0.02)
	var tw: Tween = create_tween()
	tw.tween_property(_pebble, "position", Vector3(0.02, 1.0, 0), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: _pebble.visible = false)
	for k: int in 7:  # farther and farther down
		tw.tween_callback(knock.bind("clink", 1.7 - k * 0.12, -6.0 - k * 3.2))
		tw.tween_interval(FALL_S / 7.0 * (1.25 - k * 0.08))
	tw.tween_callback(knock.bind("clink", 0.5, -9.0))
	tw.tween_callback(knock.bind("thud", 0.6, -14.0))
	if first:
		tw.tween_callback(tell.bind(tr("Clonk, from very far down. That is the kettle.")))
	tw.tween_callback(func() -> void: _busy = false)
