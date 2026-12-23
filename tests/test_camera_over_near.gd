extends GutTest
## Lumi right beside a machine, a truck or a slag heap, with the camera on its far side: the arm looks
## past what is that near, so he was hidden. The view now rises, in even steps, until it sees him.

const R: float = 1840.0


class CamTarget:
	extends Node3D


func test_the_view_rises_over_what_stands_right_behind_him(tall: float = use_parameters([1.6, 2.6])) -> void:
	var box := StaticBody3D.new()
	box.collision_layer = PhysLayers.PROP
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(4.0, tall, 1.2)
	box.add_child(cs)
	add_child_autofree(box)
	box.global_position = Vector3(0, R + tall * 0.5, 1.25)
	var t := CamTarget.new()
	add_child_autofree(t)
	t.global_position = Vector3(0, R, 0)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = t
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	await wait_physics_frames(3)
	cam.reset_frame(Vector3(0, 0, -1))
	var turn: float = 0.0
	var last: Vector3 = cam.camera.global_basis.z
	for k: int in 120:
		cam.update_camera(1.0 / 60.0)
		turn = maxf(turn, last.angle_to(cam.camera.global_basis.z))
		last = cam.camera.global_basis.z
	var ray := PhysicsRayQueryParameters3D.create(t.global_position + Vector3.UP * 1.05, cam.camera.global_position, PhysLayers.PROP)
	assert_true(cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "his head is in sight")
	assert_lt(turn, 0.06, "no jump on the way")
	box.global_position.z = 30.0
	await wait_physics_frames(3)
	for k: int in 400:
		cam.update_camera(1.0 / 60.0)
	assert_lt(cam._tilt, 0.02, "and it comes down again")
