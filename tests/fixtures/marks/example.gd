extends CleanMark
## The smallest whole mark (docs/CLEAN_MARKS.md), used by tests/test_clean_marks.gd and to try the system in
## the real game. A lamp on a post: it stands dark for a moment, then comes on.

var _at: Transform3D
var _lamp: MeshInstance3D


func plan() -> void:
	_at = on_ground(16.0, 14.0)
	keep_free("post", _at, Vector2(1.5, 1.5))


func stand_point() -> Variant:
	return _at.origin


func stand() -> void:
	var post := MeshInstance3D.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.09
	pole.height = 3.0
	post.mesh = pole
	put(post, _at.translated_local(Vector3(0.0, 1.5, 0.0)))
	_lamp = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.22
	ball.height = 0.44
	_lamp.mesh = ball
	put(_lamp, _at.translated_local(Vector3(0.0, 3.1, 0.0)))
	solid(_at, Vector3(0.3, 3.0, 0.3))
	use_at(_at, "E   Ring the post (%s)", _ring)


func play() -> void:
	_lamp.scale = Vector3.ONE * 0.05
	await get_tree().create_timer(0.8).timeout
	var tw: Tween = create_tween()
	tw.tween_property(_lamp, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_SINE)
	await tw.finished
	state()["lit"] = int(state().get("lit", 0)) + 1


func _ring() -> void:
	state()["rung"] = int(state().get("rung", 0)) + 1
	Audio.play_at("chime", _at.origin, 1.0, -8.0)


## tools/mark_preview.gd: what to try once it stands.
func demo(p: Node) -> void:
	await p.go(_at.origin)
	await p.press()
	p.check("E rings it", int(state().get("rung", 0)) == 1)
	await p.picture()
