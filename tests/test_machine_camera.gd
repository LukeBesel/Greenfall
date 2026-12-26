extends GutTest
## The machines a player builds never stand between the camera and Lumi (YardArt.view_wall): the
## camera comes in front of one, or climbs over it when he is right up against it.

const R := 1840.0


class Lumi:
	extends Node3D
	var model := Node3D.new()

	func _init() -> void:
		add_child(model)


func _machine(id: String) -> Node3D:
	var holder := Node3D.new()
	add_child_autofree(holder)
	holder.position = Vector3(0, R, 0)
	match id:
		"bot_bay":
			var bay := BotBay.new()
			holder.add_child(bay)
			bay.setup(holder, "77")
			bay.transform = Transform3D.IDENTITY
			bay._show(true)
		"fabricator":
			holder.add_child(FabricatorModel.new())
		"locker":
			YardModels.locker(holder)
			YardArt.view_wall(holder, Vector3(1.4, 2.4, 0.85), Vector3(0, 1.2, 0))
	return holder


func _camera(lumi: Node3D) -> SphereCam:
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = lumi
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	cam.set_physics_process(false)
	return cam


func _look(cam: SphereCam, lumi: Node3D, at: Vector2, yaw: float) -> Vector3:
	lumi.global_position = Vector3(at.x, R, at.y)
	cam.reset_frame(Vector3(sin(yaw), 0, -cos(yaw)))
	for i: int in 130:
		cam.update_camera(1.0 / 60.0)
	return cam.camera.global_position


## How many of nine lines from the eye to Lumi meet the machine's own mesh.
func _hidden(machine: Node3D, cam: SphereCam, lumi: Node3D) -> int:
	var hits := 0
	for sx: float in [-0.35, 0.0, 0.35]:
		for y: float in [0.25, 0.6, 0.95]:
			var to := lumi.global_position + Vector3.UP * y + cam.camera.global_basis.x * sx
			for n: Node in machine.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				if mi.mesh == null or mi.visibility_range_begin > 0.0 or not mi.is_visible_in_tree():
					continue
				var inv := mi.global_transform.affine_inverse()
				var mesh := mi.mesh.generate_triangle_mesh()
				if mesh and not mesh.intersect_segment(inv * cam.camera.global_position, inv * to).is_empty():
					hits += 1
					break
	return hits


func test_no_machine_hides_lumi() -> void:
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	var cam := _camera(lumi)
	for id: String in ["bot_bay", "fabricator", "locker"]:
		var machine := _machine(id)
		await wait_physics_frames(3)
		for at: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 4), Vector2(-3, -3), Vector2(3, 3)]:
			var toward := atan2(at.x, -at.y)  # his back to the machine: it is behind him, where the camera goes
			for off: float in [-0.4, 0.0, 0.4]:
				_look(cam, lumi, at, toward + off)
				assert_lt(_hidden(machine, cam, lumi), 5, "%s at %s, %.1f off: he is in view" % [id, at, off])
		machine.free()


func test_a_close_view_stays_behind_him() -> void:
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	var cam := _camera(lumi)
	_machine("bot_bay")
	await wait_physics_frames(3)
	var eye := _look(cam, lumi, Vector2(0, 3), PI)  # as at Stack Works, (5, 7.5): the bay's mouth behind him
	assert_lt(eye.y - R, 2.4, "not from overhead")
	assert_gt(eye.z, 1.2, "and not from inside the bay")


## Right up against it there is no room behind him: the view goes up, but stays low and near. From the
## full distance (9 m up) he was small and seen from straight above, for a third of a turn.
func test_right_up_against_it_the_view_stays_low() -> void:
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	var cam := _camera(lumi)
	_machine("bot_bay")
	await wait_physics_frames(3)
	var highest := 0.0
	for z: float in [2.3, 2.4, 2.5, 2.6]:
		for off: float in [-0.7, -0.35, 0.0, 0.35, 0.7]:
			var eye := _look(cam, lumi, Vector2(0, z), PI + off)
			highest = maxf(highest, eye.y - R)
			assert_false(cam.hides_target(), "%.1f m off, turned %.2f: he is shown" % [z, off])
	assert_between(highest, 2.0, 5.0, "it did climb, and not far")


func test_a_machine_not_built_is_no_wall() -> void:
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	var cam := _camera(lumi)
	var free_eye := _look(cam, lumi, Vector2(0, 3), PI)
	var bay := _machine("bot_bay").get_child(0) as BotBay
	bay._show(false)
	await wait_physics_frames(3)
	assert_almost_eq(_look(cam, lumi, Vector2(0, 3), PI), free_eye, Vector3.ONE * 0.05, "the view is as with nothing there")
	bay._show(true)
	await wait_physics_frames(3)
	assert_gt(_look(cam, lumi, Vector2(0, 3), PI).distance_to(free_eye), 1.0, "built, it counts")


## Placed there (a landing, Continue) he is in the picture from its first frame: the camera used to start
## level, end in his head and hide him until it had climbed.
func test_he_is_in_the_picture_as_soon_as_he_is_placed_beside_a_machine() -> void:
	_machine("bot_bay")
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	var cam := _camera(lumi)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var close := 0
	for at: Vector2 in [Vector2(2.0, 0.4), Vector2(2.0, -1.6), Vector2(0, 2.4), Vector2(0, -2.4)]:
		for k: int in 8:
			lumi.global_position = Vector3(at.x, R, at.y)
			cam.reset_frame(Vector3(sin(k * TAU / 8.0), 0, -cos(k * TAU / 8.0)))
			assert_false(cam.hides_target(), "Lumi at %s, turn %d" % [at, k])
			if cam._tilt > 0.5:
				close += 1
	assert_gt(close, 0, "some of these places have the machine right behind him")


## After Continue a base's machines come some frames after him: the view climbs at once then too. Once he
## has moved it eases, as ever.
func test_a_machine_that_comes_after_him_does_not_hide_him() -> void:
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	var cam := _camera(lumi)
	var at := Vector2.ZERO
	var yaw := 0.0
	var bay := _machine("bot_bay")
	await get_tree().physics_frame
	await get_tree().physics_frame
	for spot: Vector2 in [Vector2(2.0, 0.4), Vector2(2.0, -1.6), Vector2(0, 2.4), Vector2(0, -2.4)]:
		for k: int in 8:
			lumi.global_position = Vector3(spot.x, R, spot.y)
			cam.reset_frame(Vector3(sin(k * TAU / 8.0), 0, -cos(k * TAU / 8.0)))
			if cam._tilt > 1.0:
				at = spot
				yaw = k * TAU / 8.0
	assert_ne(at, Vector2.ZERO, "one of them has the machine right behind him")
	for moved: bool in [false, true]:
		bay.position.y = R - 50.0
		await get_tree().physics_frame
		await get_tree().physics_frame
		lumi.global_position = Vector3(at.x, R, at.y)
		cam.reset_frame(Vector3(sin(yaw), 0, -cos(yaw)))
		assert_almost_eq(cam._tilt, 0.0, 0.01, "nothing behind him yet")
		if moved:
			lumi.global_position += Vector3(sin(yaw), 0, -cos(yaw)) * 0.4
			cam.update_camera(1.0 / 60.0)
			lumi.global_position = Vector3(at.x, R, at.y)
		bay.position.y = R
		await get_tree().physics_frame
		await get_tree().physics_frame
		cam.update_camera(1.0 / 60.0)
		if moved:
			assert_lt(cam._tilt, 0.3, "he has moved: the view climbs gently")
		else:
			assert_gt(cam._tilt, 1.0, "at once")
			assert_false(cam.hides_target())


## Inside the Bot Bay its shell hid him from every side but the open one.
func test_in_the_bot_bay_the_camera_looks_through_its_shell() -> void:
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	var cam := _camera(lumi)
	var bay := _machine("bot_bay").get_child(0) as BotBay
	await wait_physics_frames(3)
	var before := bay._shell.layers
	var through := 0
	for at: Vector2 in [Vector2(0, 0.2), Vector2(0.5, 0.6), Vector2(0, 1.1)]:
		for k: int in 24:
			_look(cam, lumi, at, k * TAU / 24.0)
			var seen: bool = (cam.camera.cull_mask & bay._shell.layers) != 0
			through += int(not seen)
			if seen:
				assert_lt(_hidden(bay, cam, lumi), 5, "Lumi at %s, turn %d: the shell is shown and doesn't hide him" % [at, k])
	assert_between(through, 30, 66, "shown through its open side only")
	_look(cam, lumi, Vector2(0, 0.2), 0.0)
	assert_eq(bay._shell.layers, before, "from the front it is all there")
	_look(cam, lumi, Vector2(0, 0.2), PI)
	assert_ne(bay._shell.layers, before)
	_look(cam, lumi, Vector2(0, 4), PI)
	assert_eq(bay._shell.layers, before, "and again once he is out")


## A saved game opened with the rocket right behind him: the view turns to a free side, it does not look
## straight down on him. A placement in play keeps the direction it was given.
func test_a_saved_game_opens_on_a_level_view() -> void:
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	var cam := _camera(lumi)
	var rocket := Node3D.new()
	add_child_autofree(rocket)
	rocket.position = Vector3(0, R, 0)
	YardArt.view_wall(rocket, Vector3(3, 9, 3), Vector3(0, 4.5, 0))
	await wait_physics_frames(3)
	lumi.global_position = Vector3(0, R, 2.3)
	cam.reset_frame(Vector3(0, 0, 1))
	assert_lt(cam.frame.z.z, -0.99, "a plain placement looks where it was told to")
	cam.turn_to_room = true
	cam.reset_frame(Vector3(0, 0, 1))
	for i: int in 30:
		cam.update_camera(1.0 / 60.0)
	assert_lt(cam.camera.global_position.y - R, 4.0, "not from overhead")
	assert_gt(cam.camera.global_position.distance_to(lumi.global_position), 2.5, "with room")
	assert_between(-cam.camera.global_basis.z.y, -0.6, 0.0, "and a little down on him")
	lumi.global_position += Vector3(0, 0, 1)
	cam.update_camera(1.0 / 60.0)
	assert_false(cam.turn_to_room, "only until he moves")
