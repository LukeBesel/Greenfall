extends GutTest
## Playtest 4 (Windows laptop): walking past behind the start yard's "OLD TOWN" sign with the camera
## facing the street, the camera stayed behind the board, which filled the view and hid Lumi. The
## board has nothing to bump into, so no sweep of the arm saw it. It now drops out of the play
## camera's view while it is in the way (planet/sight_board.gd), at every base and for the holo
## sign of the later yard too, and the camera never jumps for it: pulled in front of the board
## instead, it cut 2.85 m off the view in one frame at each pass.

const R: float = 1840.0


class CamTarget:
	extends Node3D
	var model := Node3D.new()

	func _init() -> void:
		add_child(model)


func _yard(level: int, hub: int = 0) -> StreetDressing:
	var layout := CityLayout.new(4471, 150.0, false)
	var d := StreetDressing.new()
	add_child_autofree(d)
	d.position = Vector3(0, R, 0)  # the top of the globe: the yard's own frame is the world's
	await d.build(layout, null, hub, "Old Town", "", level)
	d.set_process(false)  # the holo sign stops bobbing
	return d


func _camera() -> SphereCam:
	var t := CamTarget.new()
	add_child_autofree(t)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = t
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	return cam


## The board's face in the yard's frame (planet/street_dressing.gd: _build_name_sign, _build_holo_sign).
func _board(d: StreetDressing, level: int) -> AABB:
	var z: float = d._sign_z + 0.1
	if level >= 3:
		return AABB(Vector3(d._sign_x - 2.5, 3.7 - 0.675, z - 0.03), Vector3(5.0, 1.35, 0.06))
	return AABB(Vector3(d._sign_x - 2.4, 2.85 - 0.65, z - 0.04), Vector3(4.8, 1.3, 0.08))


## What `cam` still draws of the sign's board: its face and its words.
func _drawn(d: StreetDressing, board: AABB, cam: SphereCam) -> Array[String]:
	var out: Array[String] = []
	var inv: Transform3D = d.global_transform.affine_inverse()
	for n: Node in d.find_children("*", "VisualInstance3D", true, false):
		var v := n as VisualInstance3D
		if not v.is_visible_in_tree() or (v.layers & cam.camera.cull_mask) == 0:
			continue
		if v is Label3D:
			if board.grow(0.2).has_point(inv * v.global_position):
				out.append((v as Label3D).text)
		elif v is MeshInstance3D and (v as MeshInstance3D).mesh:
			var f: PackedVector3Array = (v as MeshInstance3D).mesh.get_faces()
			var xf: Transform3D = inv * v.global_transform
			for i: int in range(0, f.size(), 3):  # a face of it, not a festoon wire that runs past
				var big: bool = (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).length() > 0.05
				if big and range(3).all(func(k: int) -> bool: return board.grow(0.03).has_point(xf * f[i + k])):
					out.append(String(v.name))
					break
	return out


func _refresh(d: StreetDressing) -> void:
	for n: Node in d.find_children("*", "Node3D", true, false):
		if n.has_method(&"refresh") and n.has_method(&"is_masked"):
			n.call(&"refresh")


## [base, its level]: the painted board and the holo sign, at the start yard and at far bases.
func test_the_yard_sign_never_hides_lumi_nor_moves_the_camera(p: Array = use_parameters([[0, 1], [0, 3], [1, 2], [1, 3], [4, 2]])) -> void:
	var level: int = p[1]
	var d: StreetDressing = await _yard(level, p[0])
	var board: AABB = _board(d, level)
	var cam: SphereCam = _camera()
	await wait_physics_frames(3)
	assert_gt(_drawn(d, board, cam).size(), 2, "seen from elsewhere the sign has its face and its words")
	var hidden: Array[String] = []
	var crossed: int = 0
	var shortest: float = INF
	# Along both sides of the sign, past it and on; the camera looks across it, away from Lumi's back.
	for side: float in [-1.0, 1.0]:
		for off: float in [2.5, 3.5, 4.5, 5.5, 6.5, 7.5]:
			for along: float in [-3.5, -2.0, 0.0, 2.0, 3.5]:
				cam.target.global_position = Vector3(d._sign_x + along, R, board.get_center().z + side * off)
				cam.reset_frame(Vector3(0, 0, side))
				for k: int in 90:
					cam.update_camera(1.0 / 60.0)
				_refresh(d)
				var chest: Vector3 = d.to_local(cam.target.global_position + Vector3.UP * 0.6)
				var eye: Vector3 = d.to_local(cam.camera.global_position)
				if side < 0.0:  # nothing else stands on this side: only the sign could shorten the arm
					shortest = minf(shortest, eye.distance_to(chest))
				if board.intersects_segment(chest, eye) == null:
					continue
				crossed += 1
				var seen: Array[String] = _drawn(d, board, cam)
				if not seen.is_empty():
					hidden.append("%.1f m off, %.1f m along: %s" % [side * off, along, seen])
	assert_gt(crossed, 5, "the walk takes the board between them")
	assert_eq(hidden, [] as Array[String], "the board hides Lumi at %d of %d spots" % [hidden.size(), crossed])
	assert_gt(shortest, 7.0, "the camera keeps its place")


func test_the_sign_comes_back_and_other_cameras_always_see_it() -> void:
	var d: StreetDressing = await _yard(1)
	var board: AABB = _board(d, 1)
	var cam: SphereCam = _camera()
	await wait_physics_frames(3)
	var all: Array[String] = _drawn(d, board, cam)
	var behind := Vector3(d._sign_x, R, board.get_center().z - 5.5)
	cam.target.global_position = behind
	cam.reset_frame(Vector3(0, 0, -1))
	_refresh(d)
	assert_eq(_drawn(d, board, cam), [] as Array[String], "out of the way")
	var film := Camera3D.new()
	add_child_autofree(film)
	film.global_position = behind + Vector3(0, 3, 12)
	film.make_current()
	_refresh(d)
	assert_eq(_drawn(d, board, cam), all, "a film's camera sees the sign")
	cam.camera.make_current()
	_refresh(d)
	assert_eq(_drawn(d, board, cam), [] as Array[String])
	cam.target.global_position = Vector3(d._sign_x, R, -40.0)  # well clear of the yard
	cam.reset_frame(Vector3(0, 0, -1))
	_refresh(d)
	assert_eq(_drawn(d, board, cam), all, "back once he is past it, words and all")
	d.set_level(3, false)  # the painted board's layer goes
	cam.target.global_position = behind
	cam.reset_frame(Vector3(0, 0, -1))
	_refresh(d)
	assert_false(is_finite(cam._shelter_reach), "and it never holds the camera")
