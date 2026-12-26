extends GutTest
## The camera's options: invert look X, vertical look speed, camera follow, boost camera, and what
## Reduced motion does to the view. The defaults are the numbers from before the options.

const DT: float = 1.0 / 60.0
const R: float = 1840.0
const FIELDS: Array[String] = ["invert_x", "invert_y", "look_y_scale", "look_deadzone", "camera_follow", "boost_camera",
	"mouse_sensitivity", "stick_sensitivity", "reduced_motion", "reduce_flashing", "shake_intensity"]

var _kept: Dictionary = {}


class Keys:
	extends InputSource
	var v := Vector3.ZERO  # x right, z back, read in the camera's frame

	func get_world_move(_cam_yaw: float) -> Vector3:
		return v


class Walker:
	extends Node3D
	var model := Node3D.new()
	var sphere_motor := SphereMotor.new(SphereSurface.new(R))
	var input: InputSource = Keys.new()

	func _init() -> void:
		add_child(model)


func before_each() -> void:
	for key: String in FIELDS:
		_kept[key] = Settings.get(key)
	Settings.invert_x = false
	Settings.invert_y = false
	Settings.look_y_scale = 1.0
	Settings.camera_follow = 1.0
	Settings.boost_camera = 1.0
	Settings.mouse_sensitivity = 0.0035
	Settings.stick_sensitivity = 1.0
	Settings.reduced_motion = false
	Settings.reduce_flashing = false
	Settings.shake_intensity = 1.0


func after_each() -> void:
	for action: StringName in [&"look_left", &"look_right", &"look_up", &"look_down"]:
		Input.action_release(action)
	for key: String in _kept:
		Settings.set(key, _kept[key])


func _rig() -> Array:
	var t := Walker.new()
	add_child_autofree(t)
	t.global_position = Vector3(0, R, 0)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = t
	add_child_autofree(cam)
	cam.set_process(false)
	cam.set_physics_process(false)
	cam.input_enabled = true
	await wait_physics_frames(2)
	cam.reset_frame(Vector3(0, 0, -1))
	return [cam, t]


func _drag(px: Vector2) -> InputEventMouseMotion:
	var m := InputEventMouseMotion.new()
	m.relative = px
	return m


## He goes the way his keys say in the camera's frame at `speed`, for `seconds`. Returns how far the
## view turned about him (degrees).
func _go(cam: SphereCam, t: Walker, keys: Vector3, speed: float, seconds: float) -> float:
	(t.input as Keys).v = keys
	var turned: float = 0.0
	var was: Vector3 = -cam.view_frame().z
	for i: int in int(seconds / DT):
		cam._physics_process(DT)
		var u: Vector3 = t.global_position.normalized()
		var wish: Vector3 = SphereMath.tangent(cam.frame.x * keys.x + cam.frame.z * keys.z, u)
		t.sphere_motor.hv = wish.normalized() * speed
		t.global_position = (t.global_position + t.sphere_motor.hv * DT).normalized() * R
		cam.update_camera(DT)
		u = t.global_position.normalized()
		var now: Vector3 = -cam.view_frame().z
		turned += SphereMath.tangent(was, u).signed_angle_to(SphereMath.tangent(now, u), u)
		was = now
	return absf(rad_to_deg(turned))


# --- Turning it by hand ----------------------------------------------------------------------------

func test_the_defaults_change_nothing() -> void:
	assert_eq(SphereInput.look_signs(), Vector2.ONE)
	assert_eq(SphereInput.mouse_look(_drag(Vector2(3, 4)), 1.0), Vector2(3, 4))
	assert_almost_eq(PhotoMode.drag_turn(_drag(Vector2(10, 5))).x, 10 * 0.0035 * 1.2, 0.00001)
	assert_almost_eq(PhotoMode.drag_turn(_drag(Vector2(10, 5))).y, 5 * 0.0035 * 1.2, 0.00001)
	assert_almost_eq(TelescopeView.drag_turn(_drag(Vector2(10, 0))), 0.05, 0.00001)
	assert_eq(GlobeView.stick_turn(Vector2(0.4, -0.7)), Vector2(0.4, -0.7))


func test_inverts_turn_the_sign_everywhere() -> void:
	Settings.invert_x = true
	assert_eq(SphereInput.look_signs(), Vector2(-1, 1))
	assert_lt(PhotoMode.drag_turn(_drag(Vector2(10, 5))).x, 0.0)
	assert_gt(PhotoMode.drag_turn(_drag(Vector2(10, 5))).y, 0.0)
	assert_almost_eq(TelescopeView.drag_turn(_drag(Vector2(10, 0))), -0.05, 0.00001)
	assert_eq(GlobeView.stick_turn(Vector2(0.4, -0.7)), Vector2(-0.4, -0.7))
	Settings.invert_x = false
	Settings.invert_y = true
	Settings.look_y_scale = 0.5
	assert_eq(SphereInput.look_signs(), Vector2(1, -0.5))
	assert_eq(GlobeView.stick_turn(Vector2(0.4, -0.8)), Vector2(0.4, 0.4))


func test_every_view_follows_the_look_speed() -> void:
	Settings.mouse_sensitivity = 0.007
	Settings.stick_sensitivity = 2.0
	assert_almost_eq(TelescopeView.drag_turn(_drag(Vector2(10, 0))), 0.1, 0.00001)
	assert_almost_eq(PhotoMode.drag_turn(_drag(Vector2(10, 0))).x, 10 * 0.007 * 1.2, 0.00001)
	assert_eq(GlobeView.stick_turn(Vector2(0.25, 0.0)), Vector2(0.5, 0.0))


func test_the_telescope_turns_the_same_at_any_ui_scale() -> void:
	var at1 := _drag(Vector2(24, 0))
	at1.screen_relative = Vector2(24, 0)
	var at15 := _drag(Vector2(16, 0))
	at15.screen_relative = Vector2(24, 0)
	assert_eq(TelescopeView.drag_turn(at1), TelescopeView.drag_turn(at15))


func test_the_stick_turns_the_walk_camera_the_way_the_options_say() -> void:
	var rig: Array = await _rig()
	var cam: SphereCam = rig[0]
	var turn := func(action: StringName) -> Vector2:
		cam._clear_look()
		cam.pitch = -0.5
		cam.look_yaw = 0.0
		Input.action_press(action)
		for i: int in 10:
			cam.update_camera(DT)
		Input.action_release(action)
		return Vector2(cam.look_yaw, cam.pitch + 0.5)
	var right: Vector2 = turn.call(&"look_right")
	var down: Vector2 = turn.call(&"look_down")
	assert_lt(right.x, 0.0, "right turns right")
	assert_lt(down.y, 0.0, "down looks down")
	Settings.invert_x = true
	Settings.look_y_scale = 1.5
	assert_almost_eq((turn.call(&"look_right") as Vector2).x, -right.x, 0.0001, "inverted")
	assert_almost_eq((turn.call(&"look_down") as Vector2).y, down.y * 1.5, 0.0001, "half as fast again")


func test_the_stick_curve_starts_from_nothing() -> void:
	Settings.look_deadzone = 0.05
	assert_almost_eq(InputMap.action_get_deadzone("look_left"), 0.05, 0.0001)
	assert_eq(SphereInput.look_curve(Vector2.ZERO), Vector2.ZERO)
	assert_almost_eq(SphereInput.look_curve(Vector2.RIGHT).x, 1.0, 0.0001)
	var last: float = 0.0
	for i: int in range(1, 101):
		var v: float = SphereInput.look_curve(Vector2(i * 0.01, 0)).x
		assert_between(v - last, 0.0, 0.02, "no step at %d%%" % i)
		last = v


# --- What the view does by itself -------------------------------------------------------------------

func test_follow_off_never_turns_the_view() -> void:
	for boost: float in [0.0, 1.0]:
		var speed: float = 18.0 if boost > 0.0 else 4.6
		var keys := Vector3(0.7071, 0, -0.7071)
		var rig: Array = await _rig()
		(rig[1] as Walker).sphere_motor.boost_t = boost
		assert_gt(_turned(rig, keys, speed), 15.0, "(as it is, the view comes round behind him)")
		Settings.camera_follow = 0.0
		rig = await _rig()
		(rig[1] as Walker).sphere_motor.boost_t = boost
		assert_lt(_turned(rig, keys, speed), 1.0, "off: it stays where the player left it")
		assert_eq((rig[0] as SphereCam)._auto_off, 0.0)
		Settings.camera_follow = 1.0


func _turned(rig: Array, keys: Vector3, speed: float) -> float:
	return _go(rig[0], rig[1], keys, speed, 8.0)


func test_boost_camera_and_reduced_motion_keep_the_picture_still() -> void:
	var back: Dictionary = {}
	for kind: String in ["as it is", "half", "off", "reduced"]:
		Settings.boost_camera = {"as it is": 1.0, "half": 0.5, "off": 0.0, "reduced": 1.0}[kind]
		Settings.reduced_motion = kind == "reduced"
		var rig: Array = await _rig()
		var cam: SphereCam = rig[0]
		var fov0: float = cam.camera.fov
		(rig[1] as Walker).sphere_motor.boost_t = 1.0
		(rig[1] as Walker).sphere_motor.hv = Vector3(0, 0, -18.0)
		for i: int in 240:
			cam.update_camera(DT)
		back[kind] = [cam._arm / cam.distance - 1.0, cam.camera.fov - fov0]
	assert_almost_eq(float(back["as it is"][0]), SphereCam.BOOST_BACK, 0.01)
	assert_almost_eq(float(back["as it is"][1]), SphereCam.BOOST_LENS, 0.1)
	assert_almost_eq(float(back["half"][0]), SphereCam.BOOST_BACK * 0.5, 0.01)
	assert_almost_eq(float(back["half"][1]), SphereCam.BOOST_LENS * 0.5, 0.1)
	for kind: String in ["off", "reduced"]:
		assert_almost_eq(float(back[kind][0]), 0.0, 0.01, kind)
		assert_almost_eq(float(back[kind][1]), 0.0, 0.05, kind)


func test_reduced_motion_has_no_boost_swing() -> void:
	Settings.reduced_motion = true
	var rig: Array = await _rig()
	(rig[1] as Walker).sphere_motor.boost_t = 1.0
	assert_lt(_turned(rig, Vector3(0.7071, 0, -0.7071), 18.0), 1.0)


func test_the_command_view_is_a_cut_with_reduced_motion() -> void:
	var rig: Array = await _rig()
	var cam: SphereCam = rig[0]
	cam.view = "command"
	cam.update_camera(DT)
	assert_lt(cam._mode_t, 0.05, "it flies up")
	cam.view = "follow"
	Settings.reduced_motion = true
	cam.snap()
	cam.view = "command"
	cam.update_camera(DT)
	assert_eq(cam._mode_t, 1.0, "at once")
	var at: Vector3 = cam.global_position
	cam.update_camera(DT)
	assert_lt(at.distance_to(cam.global_position), 0.05, "and it is still there")
	cam.view = "follow"
	cam.update_camera(DT)
	assert_eq(cam._mode_t, 0.0, "and back")


# --- Films and bursts ------------------------------------------------------------------------------

func test_the_film_shake_asks_both_options() -> void:
	assert_eq(SpaceStage.shake_share(), 1.0)
	Settings.shake_intensity = 0.4
	assert_almost_eq(SpaceStage.shake_share(), 0.4, 0.0001)
	Settings.reduced_motion = true
	assert_eq(SpaceStage.shake_share(), 0.0)


func test_the_star_telescope_does_not_zoom_with_reduced_motion() -> void:
	assert_eq(StarPeek.fov_at(0.0, false), StarPeek.FOV_FROM)
	assert_eq(StarPeek.fov_at(3.0, false), StarPeek.FOV_TO)
	assert_eq(StarPeek.fov_at(0.0, true), StarPeek.FOV_TO)


func test_a_burst_is_scaled_once() -> void:
	var burst := func() -> int:
		var i: int = Vfx._pool_idx["dust"]
		Vfx.burst("dust", Vector3.ZERO)
		return (Vfx._pools["dust"][i] as CPUParticles3D).amount
	assert_eq(int(burst.call()), maxi(1, int(10 * Settings.particle_scale())))
	Settings.reduced_motion = true
	assert_eq(int(burst.call()), maxi(1, int(10 * Vfx.STILL_SHARE * Settings.particle_scale())))
