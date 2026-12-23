extends GutTest
## Playtest 4 (Windows laptop): walking past behind the start yard's "OLD TOWN" sign with the camera
## facing the street, the camera stayed behind the board, which filled the view and hid Lumi. The
## board has nothing to bump into, so no sweep of the arm saw it. The follow camera now comes in
## front of it, as it does for a bus stop's panels; the same for the holo sign of the later yard.

const R: float = 1840.0


class CamTarget:
	extends Node3D
	var model := Node3D.new()

	func _init() -> void:
		add_child(model)


func _yard(level: int) -> StreetDressing:
	var layout := CityLayout.new(4471, 150.0, false)
	var d := StreetDressing.new()
	add_child_autofree(d)
	d.position = Vector3(0, R, 0)  # the top of the globe: the yard's own frame is the world's
	await d.build(layout, null, 0, "Old Town", "", level)
	return d


## The board's face in the yard's frame (planet/street_dressing.gd: _build_name_sign, _build_holo_sign).
func _board(d: StreetDressing, level: int) -> AABB:
	var z: float = d._sign_z + 0.1
	if level >= 3:
		return AABB(Vector3(d._sign_x - 2.5, 3.7 - 0.675, z - 0.03), Vector3(5.0, 1.35, 0.06))
	return AABB(Vector3(d._sign_x - 2.4, 2.85 - 0.65, z - 0.04), Vector3(4.8, 1.3, 0.08))


func test_the_camera_never_sits_behind_the_yard_sign(level: int = use_parameters([1, 3])) -> void:
	var d: StreetDressing = await _yard(level)
	var board: AABB = _board(d, level)
	var panels: Array = d.find_children("ViewPanel", "CollisionShape3D", true, false).filter(func(n: Node) -> bool: return (n as Node3D).is_visible_in_tree())
	assert_eq(panels.size(), 1, "the sign that shows has a panel for the camera")
	if panels.size() == 1:
		var cs: CollisionShape3D = panels[0]
		assert_null(cs.get_parent() as CollisionObject3D, "and it is nothing to bump into")
		assert_almost_eq(d.to_local(cs.global_position), board.get_center(), Vector3.ONE * 0.05)
	var t := CamTarget.new()
	add_child_autofree(t)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = t
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	await wait_physics_frames(3)
	var behind: Array[String] = []
	var checked: int = 0
	# He walks along the street side of the sign, past it and on; the camera looks out of the yard.
	for back: float in [2.5, 3.5, 4.5, 5.5, 6.5, 7.5]:
		for along: float in [-3.5, -2.0, 0.0, 2.0, 3.5]:
			t.global_position = Vector3(d._sign_x + along, R, board.get_center().z - back)
			cam.reset_frame(Vector3(0, 0, -1))  # looking at the street: the camera is on the yard's side of him
			for k: int in 90:
				cam.update_camera(1.0 / 60.0)
			var chest: Vector3 = d.to_local(t.global_position + Vector3.UP * 0.6)
			var eye: Vector3 = d.to_local(cam.camera.global_position)
			checked += 1
			if board.intersects_segment(chest, eye) != null:
				behind.append("%.1f m behind, %.1f m along: eye %s" % [back, along, eye])
	assert_eq(behind, [] as Array[String], "the board is between the camera and Lumi at %d of %d spots" % [behind.size(), checked])


func test_a_hidden_layers_sign_does_not_hold_the_camera() -> void:
	var d: StreetDressing = await _yard(1)
	var shown: int = 0
	for n: Node in d.find_children("ViewPanel", "CollisionShape3D", true, false):
		assert_true(n.is_in_group(&"shelter_panel"))
		shown += 1 if (n as Node3D).is_visible_in_tree() else 0
	assert_eq(shown, 1, "level 1: the painted board alone (the holo sign comes with level 3)")
	var t := CamTarget.new()
	add_child_autofree(t)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = t
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	await wait_physics_frames(3)
	# Well clear of the yard nothing shortens the arm.
	t.global_position = Vector3(d._sign_x, R, -40.0)
	cam.reset_frame(Vector3(0, 0, -1))
	for k: int in 60:
		cam.update_camera(1.0 / 60.0)
	assert_false(is_finite(cam._shelter_reach), "no panel in reach")


## The ship runs up on the pad and leaves over the street: the sign stood between it and the camera.
func test_the_departing_ship_is_not_behind_the_yard_sign() -> void:
	var d: StreetDressing = await _yard(1)
	var board: AABB = _board(d, 1)
	var ship := SphereCam.ChaseFocus.new()
	add_child_autofree(ship)
	ship.global_position = Vector3(d._sign_x, R + 2.0, 0)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = ship
	cam.max_distance = 40.0
	add_child_autofree(cam)
	cam.set_process(false)
	cam.distance = 16.0
	cam.pitch = -0.13
	await wait_physics_frames(3)
	for on: bool in [false, true]:
		ship.boards = on
		cam.reset_frame(Vector3(0, 0, 1))
		for k: int in 60:
			cam.update_camera(1.0 / 60.0)
		var eye: Vector3 = d.to_local(cam.camera.global_position)
		if on:
			assert_gt(eye.z, board.get_center().z, "in front of the board")
		else:
			assert_lt(eye.z, board.get_center().z, "the case: 16 m back is behind it")
