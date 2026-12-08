extends GutTest
## [g9] How Lumi handles and what the camera does: the numbers of data/patch.json "move" on the
## motor (a little mass at the start and the stop, a body that does not whip round), and the follow
## camera's manners (the boost reaches it, the wall tilt never swings, a wall coming round never
## cuts the arm in one frame, a trackpad zooms).

const DT: float = 1.0 / 60.0
const R: float = 1840.0


class Stick:
	extends InputSource
	var v := Vector3.ZERO

	func get_world_move(_cam_yaw: float) -> Vector3:
		return v


func _lumi(inp: InputSource) -> SphereWalker:
	var root := Node3D.new()
	add_child_autofree(root)
	var w := SphereWalker.new(SphereSurface.new(R))
	w.with_model = false
	w.input = inp
	root.add_child(w)
	# The game's own numbers, set the way the game sets them.
	var p := Patch.new()
	p.sphere_motor = w.motor
	p.apply_move_cfg(Economy.read_json("res://data/patch.json").get("move", {}))
	p.free()
	w.place(Vector3(0, R, 0), Vector3.FORWARD)
	return w


func test_move_numbers_are_in_the_data() -> void:
	var mv: Dictionary = Economy.read_json("res://data/patch.json").get("move", {})
	for k: String in ["accel", "decel", "ease_rate", "ease_floor", "turn_rate", "turn_max", "boost_mult", "boost_ramp", "scoop_walk"]:
		assert_true(mv.has(k), "data/patch.json move.%s" % k)
	var w: SphereWalker = _lumi(Stick.new())
	assert_almost_eq(w.motor.ease_rate, float(mv["ease_rate"]), 0.001, "the motor takes them")
	assert_almost_eq(w.motor.turn_max, float(mv["turn_max"]), 0.001)


# He eases onto his top speed: brisk off the mark, soft at the top, never over it.
func test_start_has_a_little_mass() -> void:
	var inp := Stick.new()
	var w: SphereWalker = _lumi(inp)
	inp.v = Vector3(0, 0, -1)
	var top: float = 0.0
	var at: Dictionary = {}
	for i: int in 60:
		w.step(DT)
		top = maxf(top, w.motor.hv.length())
		at[i + 1] = w.motor.hv.length()
	assert_gt(float(at[6]), 1.2, "0.1 s in he is clearly moving (%.2f m/s)" % float(at[6]))
	assert_lt(float(at[15]), 4.6 * 0.9, "at 0.25 s he is not at speed yet (%.2f m/s): no switch" % float(at[15]))
	assert_gt(float(at[24]), 4.6 * 0.9, "by 0.4 s he is (%.2f m/s): not sluggish" % float(at[24]))
	assert_almost_eq(float(at[60]), 4.6, 0.02, "and he settles on his walking speed")
	assert_lt(top, 4.6 + 0.001, "never over it")


# Letting go: he settles to a stop in a little over half a metre, with no creeping on.
func test_stop_settles_and_stays_short() -> void:
	var inp := Stick.new()
	var w: SphereWalker = _lumi(inp)
	inp.v = Vector3(0, 0, -1)
	for i: int in 90:
		w.step(DT)
	var p0: Vector3 = w.global_position
	inp.v = Vector3.ZERO
	var still_at: int = -1
	var half_at: int = -1
	for i: int in 60:
		w.step(DT)
		if half_at < 0 and w.motor.hv.length() < 2.3:
			half_at = i + 1
		if still_at < 0 and w.motor.hv.length() < 0.02:
			still_at = i + 1
	var d: float = w.global_position.distance_to(p0)
	assert_between(d, 0.5, 0.7, "he stops in %.2f m" % d)
	assert_lt(half_at * DT, 0.16, "most of his speed is gone at once (half in %.2f s)" % (half_at * DT))
	assert_between(still_at * DT, 0.3, 0.55, "and he is still in %.2f s" % (still_at * DT))


# A quick tap is a small step: he can be placed.
func test_a_tap_is_a_small_step() -> void:
	var inp := Stick.new()
	var w: SphereWalker = _lumi(inp)
	var p0: Vector3 = w.global_position
	inp.v = Vector3(0, 0, -1)
	for i: int in 6:
		w.step(DT)
	inp.v = Vector3.ZERO
	for i: int in 60:
		w.step(DT)
	var d: float = w.global_position.distance_to(p0)
	assert_between(d, 0.1, 0.3, "a 0.1 s tap moves him %.2f m" % d)


# An about-face: his body comes round quickly but does not snap.
func test_body_turns_with_weight() -> void:
	var inp := Stick.new()
	var w: SphereWalker = _lumi(inp)
	inp.v = Vector3(0, 0, 1)  # straight back
	var turned: Dictionary = {}
	var worst: float = 0.0
	var last: Vector3 = w.motor.fwd
	for i: int in 36:
		w.step(DT)
		worst = maxf(worst, last.angle_to(w.motor.fwd) / DT)
		last = w.motor.fwd
		turned[i + 1] = rad_to_deg(w.motor.fwd.angle_to(Vector3.FORWARD))
	assert_lt(worst, w.motor.turn_max * 1.05, "never faster than turn_max (%.1f rad/s)" % worst)
	assert_lt(float(turned[6]), 65.0, "0.1 s in he has turned %.0f degrees (it was 99)" % float(turned[6]))
	assert_gt(float(turned[30]), 165.0, "and he faces the new way within half a second (%.0f degrees)" % float(turned[30]))


# --- the camera ---------------------------------------------------------------------------------

class Target:
	extends Node3D
	var model := Node3D.new()
	var sphere_motor: SphereMotor  # Lumi's name for it (the walker demo calls it `motor`)

	func _init() -> void:
		add_child(model)


func _cam(walls: Array = []) -> Array:
	var t := Target.new()
	add_child_autofree(t)
	t.global_position = Vector3(0, R, 0)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = t
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	for wl: Array in walls:  # [centre (x, z), size]
		var b := StaticBody3D.new()
		b.collision_layer = PhysLayers.WORLD
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wl[1]
		cs.shape = box
		b.add_child(cs)
		add_child_autofree(b)
		b.global_position = Vector3((wl[0] as Vector2).x, R + (wl[1] as Vector3).y * 0.5, (wl[0] as Vector2).y)
	await wait_physics_frames(3)
	cam.reset_frame(Vector3(0, 0, -1))
	return [cam, t]


# The boost's camera work reaches Lumi (it looked for the demo walker's `motor` and found nothing).
func test_boost_reaches_the_camera() -> void:
	var rig: Array = await _cam()
	var cam: SphereCam = rig[0]
	var m := SphereMotor.new(cam.surface)
	m.boost_t = 1.0
	m.hv = Vector3(0, 0, -18.0)
	(rig[1] as Target).sphere_motor = m
	var fov0: float = cam.camera.fov
	for i: int in 120:
		cam.update_camera(DT)
	assert_gt(cam._arm, cam.distance * 1.15, "it pulls back a little (%.2f m)" % cam._arm)
	assert_lt(cam._arm, cam.distance * 1.3, "and only a little")
	assert_between(cam.camera.fov - fov0, 3.0, 7.0, "the lens widens a little (%.1f degrees)" % (cam.camera.fov - fov0))


# Backed against a wall the view tilts down over him: steadily, never as a swing.
func test_wall_tilt_never_swings() -> void:
	var rig: Array = await _cam([[Vector2(0, 3.5), Vector3(30, 30, 4)]])
	var cam: SphereCam = rig[0]
	var worst: float = 0.0
	var last: float = cam._tilt
	for i: int in 240:
		cam.update_camera(DT)
		worst = maxf(worst, absf(cam._tilt - last) / DT)
		last = cam._tilt
	assert_gt(cam._tilt, 0.5, "it does tilt (%.2f rad)" % cam._tilt)
	assert_lt(worst, SphereCam.TILT_IN_RATE * 1.02, "at no more than %.1f rad/s (worst %.2f)" % [SphereCam.TILT_IN_RATE, worst])
	assert_false(cam.hides_target(), "and he is in view at the end")


# Looking all the way round beside a building's corner: the arm is in before the wall arrives.
func test_a_wall_coming_round_never_cuts_the_arm_in_a_frame() -> void:
	# A building whose corner is 1.2 m to his side and 1 m behind him.
	var rig: Array = await _cam([[Vector2(6.2, 6.0), Vector3(10, 20, 10)]])
	var cam: SphereCam = rig[0]
	for i: int in 30:
		cam.update_camera(DT)
	for rate: float in [1.4, -1.4, 3.0, -3.0]:  # a steady look round, and a quick one, both ways
		var worst: float = 0.0
		var shortest: float = cam._arm
		var last: float = cam._arm
		var turned: float = 0.0
		while turned < TAU:
			cam.add_yaw(rate * DT)
			turned += absf(rate) * DT
			cam.update_camera(DT)
			worst = maxf(worst, last - cam._arm)
			shortest = minf(shortest, cam._arm)
			last = cam._arm
		assert_lt(shortest, 4.0, "the wall does shorten the arm (%.2f m) at %.1f rad/s" % [shortest, rate])
		# A quick turn has to bring the arm in faster; it is still spread over many frames.
		var most: float = 0.45 if absf(rate) < 2.0 else 0.6
		assert_lt(worst, most, "by no more than %.2f m in any one frame at %.1f rad/s" % [worst, rate])


# Walking along a wall a metre to his side, not turning: the arm stays long.
func test_arm_stays_long_beside_a_wall() -> void:
	var rig: Array = await _cam([[Vector2(6.0, 0.0), Vector3(10, 20, 60)]])  # its face at x = 1
	var cam: SphereCam = rig[0]
	for i: int in 120:
		cam.update_camera(DT)
	assert_gt(cam._arm, 4.6, "arm %.2f m of %.2f (it was cut to about 3.9)" % [cam._arm, cam.distance])


# A MacBook trackpad: two fingers and a pinch zoom, as the wheel does; the engine's second copy of a
# gesture is dropped.
func test_trackpad_zooms() -> void:
	var rig: Array = await _cam()
	var cam: SphereCam = rig[0]
	cam.input_enabled = true
	var d0: float = cam.distance
	var pan := InputEventPanGesture.new()
	pan.delta = Vector2(0, 2.0)
	cam._unhandled_input(pan)
	var d1: float = cam.distance
	assert_gt(d1, d0 * 1.05, "two fingers down zooms out (%.2f -> %.2f m)" % [d0, d1])
	cam._unhandled_input(pan)
	assert_almost_eq(cam.distance, d1, 0.0001, "the same gesture handed over twice in a frame counts once")
	pan.delta = Vector2(0, -2.0)
	cam._unhandled_input(pan)
	assert_almost_eq(cam.distance, d0, 0.01, "two fingers up zooms back in")
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 1.25
	cam._unhandled_input(pinch)
	assert_almost_eq(cam.distance, d0 / 1.25, 0.01, "a pinch out zooms in")
	for i: int in 200:
		pan.delta = Vector2(0, 4.0 + i * 0.001)
		cam._unhandled_input(pan)
	assert_almost_eq(cam.distance, cam.max_distance, 0.001, "never past the far limit")
