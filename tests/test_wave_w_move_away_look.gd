extends GutTest
## A controller goes on sending while another window is in front. Lumi's keys rest then
## (SphereInput.keys_withheld); the camera went on turning with the right stick.

var _away: bool


func before_each() -> void:
	_away = InputGuard.away


func after_each() -> void:
	Input.action_release("look_right")
	InputGuard.away = _away


func test_the_stick_turns_the_camera_only_with_the_window_in_front() -> void:
	var target := Node3D.new()
	var cam := SphereCam.new()
	add_child_autofree(target)
	add_child_autofree(cam)
	cam.set_process(false)
	target.position = Vector3.UP * cam.surface.radius
	cam.target = target
	cam.reset_frame(Vector3.FORWARD)
	Input.action_press("look_right")
	InputGuard.away = true
	var yaw: float = cam.look_yaw
	for i: int in 10:
		cam.update_camera(0.05)
	assert_almost_eq(cam.look_yaw, yaw, 0.0001, "another window is in front")
	InputGuard.away = false
	for i: int in 10:
		cam.update_camera(0.05)
	assert_gt(absf(cam.look_yaw - yaw), 0.3, "back in the game: it turns again")
