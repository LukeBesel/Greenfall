extends GutTest
## Lumi cannot walk in under the leaning side of an ore wagon (Anvil's sidings), where no camera can see
## him: its guard rails stop him, and where they do he is in the picture from all round.

const R := 1840.0


class Lumi:
	extends Node3D
	var model := Node3D.new()

	func _init() -> void:
		add_child(model)


func _wagon(off: bool, at := Vector3.ZERO) -> void:
	var b := KitMesh.Builder.new()
	(load("res://planet/planets/anvil/anvil_hubs.gd") as GDScript).call("wagon", b, Transform3D.IDENTITY, false, off, "paint:main")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	cs.shape = b.commit().create_trimesh_shape()
	body.add_child(cs)
	add_child_autofree(body)
	body.position = Vector3(0, R + 0.2, 0) + at


func _camera(lumi: Node3D) -> SphereCam:
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = lumi
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	cam.set_physics_process(false)
	return cam


func test_he_is_shown_all_round() -> void:
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	var cam := _camera(lumi)
	var ball := SphereShape3D.new()
	ball.radius = 0.35  # his own, or a little less
	for off: bool in [false, true]:
		var x0 := 40.0 if off else 0.0
		_wagon(off, Vector3(x0, 0, 0))
		await wait_physics_frames(3)
		for x: float in [-2.2, 0.4, 2.0]:
			for side: float in [-1.0, 1.0]:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = ball
				q.collision_mask = 1
				q.transform = Transform3D(Basis(), Vector3(x0 + x, R + 0.7, side * 6.0))
				q.motion = Vector3(0, 0, -side * 6.0)
				var far: float = cam.get_world_3d().direct_space_state.cast_motion(q)[0]
				lumi.global_position = Vector3(x0 + x, R, side * 6.0 * (1.0 - far))
				for k: int in 8:
					cam.reset_frame(Vector3(sin(k * TAU / 8.0), 0, -cos(k * TAU / 8.0)))
					for i: int in 90:
						cam.update_camera(1.0 / 60.0)
					assert_false(cam.hides_target(), "derailed %s, %.1f along, side %d, turned %d: he is shown" % [off, x, int(side), k * 45])


## Two wagons coupled as on the sidings, 9.4 m from middle to middle: no way in between their bodies.
func test_he_cannot_slip_in_between_two() -> void:
	_wagon(false, Vector3(100, 0, 0))
	_wagon(false, Vector3(109.4, 0, 0))
	var here := Node3D.new()
	add_child_autofree(here)
	await wait_physics_frames(3)
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	for side: float in [-1.0, 1.0]:
		for x: float in [104.2, 104.7, 105.2]:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = ball
			q.collision_mask = 1
			q.transform = Transform3D(Basis(), Vector3(x, R + 0.7, side * 6.0))
			q.motion = Vector3(0, 0, -side * 6.0)
			var far: float = here.get_world_3d().direct_space_state.cast_motion(q)[0]
			assert_gt(6.0 * (1.0 - far), 1.6, "side %d, %.1f: he stays outside the rails" % [int(side), x])
