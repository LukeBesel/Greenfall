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


func _cam(walls: Array = [], tgt: Target = null) -> Array:
	var t: Target = tgt if tgt != null else Target.new()
	add_child_autofree(t)
	t.global_position = Vector3(0, R, 0)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = t
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	for wl: Array in walls:  # [centre (x, z), size, layer (WORLD if left out)]
		var b := StaticBody3D.new()
		b.collision_layer = int(wl[2]) if wl.size() > 2 else PhysLayers.WORLD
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


# --- [lumicam] the look point's lead and the lazy follow -------------------------------------------

class Keys:
	extends InputSource
	var v := Vector3.ZERO  # as the player's keys: x right, z back, read in the camera's frame
	var scoop: bool = false

	func get_world_move(_cam_yaw: float) -> Vector3:
		return v

	func scoop_held() -> bool:
		return scoop


class Mover:
	extends Target
	var input: InputSource = Keys.new()


func _mover() -> Array:
	var t := Mover.new()
	t.sphere_motor = SphereMotor.new(SphereSurface.new(R))
	var rig: Array = await _cam([], t)
	(rig[0] as SphereCam).input_enabled = true  # the keys are read in its frame (no look is held here)
	return rig


## One frame of Patch's rule: the camera folds first (its physics step comes before his), the keys are
## read in its frame, he speeds up / slows down toward that way (as data/patch.json, roughly), then the
## camera follows.
func _step(cam: SphereCam, t: Mover, speed: float = 4.6) -> void:
	cam._physics_process(DT)
	var u: Vector3 = t.global_position.normalized()
	var k: Vector3 = (t.input as Keys).v
	var wish: Vector3 = SphereMath.tangent(cam.frame.x * k.x + cam.frame.z * k.z, u)
	var to: Vector3 = wish.normalized() * speed if wish.length() > 0.01 else Vector3.ZERO
	var m: SphereMotor = t.sphere_motor
	m.hv = SphereMath.tangent(m.hv, u).move_toward(to, (15.0 if to.length() > m.hv.length() else 20.0) * DT)
	t.global_position = (t.global_position + m.hv * DT).normalized() * R
	cam.update_camera(DT)


## Signed angle (radians, + = left) from the way the view faces to `v`, along the ground under him.
func _view_to(cam: SphereCam, t: Node3D, v: Vector3) -> float:
	var u: Vector3 = t.global_position.normalized()
	return SphereMath.tangent(-cam.view_frame().z, u).signed_angle_to(SphereMath.tangent(v, u), u)


# Walking, the view looks a little ahead of him (eased in); stopping, it settles back on him with no
# swing past, and the camera itself never runs back: only the look point moves.
func test_the_view_leads_a_walk_and_settles_back() -> void:
	var rig: Array = await _mover()
	var cam: SphereCam = rig[0]
	var t: Mover = rig[1]
	(t.input as Keys).v = Vector3(0, 0, -1)
	var worst_turn: float = 0.0
	var last_f: Vector3 = -cam.camera.global_basis.z
	var early: float = 0.0
	for i: int in 180:
		_step(cam, t)
		if i == 12:
			early = cam.lead.length()
		worst_turn = maxf(worst_turn, last_f.angle_to(-cam.camera.global_basis.z) / DT)
		last_f = -cam.camera.global_basis.z
	var way: Vector3 = t.sphere_motor.hv.normalized()
	assert_lt(early, 0.3, "0.2 s in the view has hardly started to lead (%.2f m): a beat of weight" % early)
	assert_between(cam.lead.length(), 1.0, SphereCam.LEAD_AHEAD + 0.01, "at a walk it looks %.2f m ahead of him" % cam.lead.length())
	assert_gt(cam.lead.normalized().dot(way), 0.98, "the way he goes")
	(t.input as Keys).v = Vector3.ZERO
	var along0: float = cam.camera.global_position.dot(way)
	var furthest: float = along0
	var back: float = 0.0
	var behind: float = 0.0
	var settled_at: int = -1
	for i: int in 150:
		_step(cam, t)
		var al: float = cam.camera.global_position.dot(way)
		furthest = maxf(furthest, al)
		back = maxf(back, furthest - al)
		behind = minf(behind, cam.lead.dot(way))
		if settled_at < 0 and cam.lead.length() < 0.03:
			settled_at = i
		worst_turn = maxf(worst_turn, last_f.angle_to(-cam.camera.global_basis.z) / DT)
		last_f = -cam.camera.global_basis.z
	assert_lt(back, 0.01, "the camera never runs back once he stops (%.3f m)" % back)
	assert_gt(behind, -0.01, "the look point never swings past him (%.3f m)" % behind)
	assert_between(settled_at * DT, 0.5, 1.6, "it is back on him %.2f s after letting go" % (settled_at * DT))
	assert_lt(rad_to_deg(worst_turn), 8.0, "and the view never turns faster than %.1f degrees/s doing it" % rad_to_deg(worst_turn))


# Keys held on a diagonal, look untouched: the view comes round behind his heading, slowly, and his
# path does not bend (the keys stay read in the frame they were pressed in). A key change then reads
# the keys in the view on screen, and the picture does not jump.
func test_lazy_follow_turns_the_view_not_his_path() -> void:
	var rig: Array = await _mover()
	var cam: SphereCam = rig[0]
	var t: Mover = rig[1]
	(t.input as Keys).v = Vector3(0.7071, 0, -0.7071)  # W+D
	for i: int in 60:
		_step(cam, t)
	var head0: Vector3 = t.sphere_motor.hv.normalized()
	var a0: float = _view_to(cam, t, head0)
	assert_almost_eq(rad_to_deg(a0), -45.0, 2.0, "he heads 45 degrees right of the view (%.1f)" % rad_to_deg(a0))
	var fastest: float = 0.0
	var last: float = a0
	var at3: float = 0.0
	for i: int in 480:
		_step(cam, t)
		var a: float = _view_to(cam, t, t.sphere_motor.hv)
		fastest = maxf(fastest, absf(a - last) / DT)
		last = a
		if i == 60:
			at3 = a
	var u: Vector3 = t.global_position.normalized()
	var bend: float = rad_to_deg(SphereMath.tangent(head0, u).angle_to(SphereMath.tangent(t.sphere_motor.hv, u)))
	assert_almost_eq(rad_to_deg(at3), rad_to_deg(a0), 1.0, "nothing for the first 3 s without a look")
	assert_lt(absf(rad_to_deg(last)), 15.0, "then the view comes round behind him (%.1f degrees off at 9 s)" % rad_to_deg(last))
	assert_lt(fastest, SphereCam.FOLLOW_MAX * 1.02, "slowly (at most %.2f rad/s)" % fastest)
	assert_lt(bend, 0.5, "and his path does not bend (%.2f degrees)" % bend)
	var vf0: Vector3 = -cam.view_frame().z
	(t.input as Keys).v = Vector3(0, 0, -1)  # let go of D
	_step(cam, t)
	assert_lt(absf(cam._auto_off), 0.01, "the key change hands the turn to the keys' frame (%.4f rad left)" % cam._auto_off)
	assert_lt(rad_to_deg(vf0.angle_to(-cam.view_frame().z)), 0.5, "without a jump on screen")
	var w: Vector3 = SphereMath.tangent(-cam.frame.z, t.global_position.normalized())
	assert_lt(rad_to_deg(w.angle_to(SphereMath.tangent(head0, t.global_position.normalized()))), 15.0, "W is now the way the view faces, near enough the way he was going")


# The lazy follow keeps out of the way: not with the scoop held, not while the player looks round,
# not walking sideways, not in the Command view; the boost's swing no longer spins the view when he
# boosts toward the camera.
func test_lazy_follow_holds_off() -> void:
	for kind: String in ["scoop", "look", "sideways", "command", "boost back"]:
		var rig: Array = await _mover()
		var cam: SphereCam = rig[0]
		var t: Mover = rig[1]
		var keys: Keys = t.input
		keys.v = Vector3(0.7071, 0, -0.7071)
		keys.scoop = kind == "scoop"
		if kind == "sideways":
			keys.v = Vector3(1, 0, 0)
		if kind == "command":
			cam.view = "command"
		if kind == "boost back":
			keys.v = Vector3(0, 0, 1)
			t.sphere_motor.boost_t = 1.0
		var yaw0: Vector3 = -cam.view_frame().z
		var turned: float = 0.0
		for i: int in 540:
			if kind == "look" and i % 120 == 0:
				cam._looked()
			_step(cam, t, 18.0 if kind == "boost back" else 4.6)
			var u: Vector3 = t.global_position.normalized()
			var f: Vector3 = -cam.view_frame().z
			turned += SphereMath.tangent(yaw0, u).signed_angle_to(SphereMath.tangent(f, u), u)
			yaw0 = f
		assert_lt(absf(rad_to_deg(turned)), 2.0, "%s: the view turned %.1f degrees in 9 s" % [kind, rad_to_deg(turned)])


# [lumicam] Street props (PROP layer): a parked van the view turns onto brings the arm in front of it,
# over several frames (no pop), and Lumi stays in view.
func test_a_prop_coming_round_shortens_the_arm_gently() -> void:
	# The van stands to his right; the view turns left, which swings the camera round to that side.
	var rig: Array = await _cam([[Vector2(3.6, 0.0), Vector3(2.0, 2.2, 4.5), PhysLayers.PROP]])
	var cam: SphereCam = rig[0]
	for i: int in 30:
		cam.update_camera(DT)
	assert_gt(cam._arm, cam.distance - 0.05, "facing away from it, the arm is long (%.2f m)" % cam._arm)
	var worst: float = 0.0
	var last: float = cam._arm
	var turned: float = 0.0
	while turned < PI * 0.5:
		cam.add_yaw(1.4 * DT)
		turned += 1.4 * DT
		cam.update_camera(DT)
		worst = maxf(worst, last - cam._arm)
		last = cam._arm
	for i: int in 90:
		cam.update_camera(DT)
	await wait_physics_frames(1)
	# Over the van (the wall climb) or in front of it: either way he is in sight.
	var t: Node3D = rig[1]
	var to: Vector3 = t.global_position + t.global_position.normalized() * 0.7
	var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.camera.global_position, to, PhysLayers.PROP))
	assert_true(hit.is_empty(), "with the van behind him, the view to him is clear (arm %.2f m, tilt %.2f)" % [cam._arm, cam._tilt])
	assert_true(cam._free_at(cam.camera.global_position, 0.2), "and the camera is not in the van")
	assert_lt(worst, 0.45, "the arm never came in more than %.2f m in a frame" % worst)
	assert_false(cam.hides_target(), "and he is drawn")


func test_follow_camera_stays_in_front_of_the_bus_shelter_roof() -> void:
	var street := StreetFurniture.new()
	add_child_autofree(street)
	street._rng.seed = 4471
	street._body = PropColliders.body(street)
	street._body.global_position = Vector3.UP * R
	street._bus_stop(Vector2(0, 6), Vector2.UP)
	var rig: Array = await _cam()
	var cam: SphereCam = rig[0]
	# From the open side, the full arm crosses the roof above the bench
	# and passes over the back wall. Neither side post blocks the view.
	cam.pitch = -atan(0.25)
	cam.snap()
	var space := cam.get_world_3d().direct_space_state
	var eye := cam._focus + Vector3(0, 0.25, 1).normalized() * cam.distance
	var sight := PhysicsRayQueryParameters3D.create(cam._focus, eye, PhysLayers.PROP)
	assert_false(space.intersect_ray(sight).is_empty(), "the full view would cross the roof")
	sight.to = cam.camera.global_position
	assert_true(space.intersect_ray(sight).is_empty(), "the adjusted arm keeps Lumi visible")
	assert_between(cam._arm, 4.0, 5.3)
	var hop := PhysicsShapeQueryParameters3D.new()
	hop.shape = PropColliders.cyl_shape(Patch.BODY_R, 0.95)
	hop.collision_mask = PhysLayers.PROP
	hop.transform.origin = Vector3(0, R + 0.725 + JumpReach.hop_height(), 5.6)
	assert_true(space.intersect_shape(hop).is_empty(), "Lumi fits under the roof at the top of a hop")


func test_backing_under_a_shelter_keeps_the_eye_clear_through_a_hop_and_exit() -> void:
	var street := StreetFurniture.new()
	add_child_autofree(street)
	street._rng.seed = 4471
	street._body = PropColliders.body(street)
	street._body.global_position = Vector3.UP * R
	street._bus_stop(Vector2(0, 3), Vector2.UP)
	var rig := await _cam()
	var cam: SphereCam = rig[0]
	var pilot: Target = rig[1]
	var space := cam.get_world_3d().direct_space_state
	cam.pitch = -0.27
	cam.snap()
	var clipped := 0
	var closest := INF
	var blocked := 0
	var hidden_at_rest := false
	for i in 240:
		var t := float(i) / 30.0
		var z := minf(2.98, t * 3.8) - clampf((t - 3.3) * 3.8, 0.0, 7.6)
		var hop := sin(clampf((t - 0.25) / 0.54, 0, 1) * PI) * 0.7
		pilot.global_position = Vector3(0, R + hop, z)
		cam.update_camera(1.0 / 30.0)
		var eye := cam.camera.global_position
		if not cam._free_at(eye, 0.15, PhysLayers.PROP):
			clipped += 1
		var chest := pilot.global_position + Vector3.UP * 0.6
		if hop < 0.1:
			closest = minf(closest, eye.distance_to(pilot.global_position + Vector3.UP * 1.2))
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, eye, PhysLayers.PROP)).is_empty():
			blocked += 1
		if t > 1.8 and t < 3.3 and cam.hides_target():
			hidden_at_rest = true
	assert_gt(closest, 0.85, "the wall should not squeeze the camera into Lumi")
	assert_eq(clipped, 0, "no frames inside the back panel or canopy")
	assert_eq(blocked, 0, "the camera stays on Lumi’s side of the roof")
	assert_false(hidden_at_rest, "standing under the roof should still show Lumi")
	var live := cam.camera.global_position
	cam.snap()
	assert_lt(live.distance_to(cam.camera.global_position), 0.3, "the arm returns after walking out")


# [lumicam] A post across the arm is looked past, as a wall post is.
func test_a_prop_post_is_looked_past() -> void:
	var rig: Array = await _cam([[Vector2(0.0, 3.0), Vector3(0.3, 5.0, 0.3), PhysLayers.PROP]])
	var cam: SphereCam = rig[0]
	for i: int in 60:
		cam.update_camera(DT)
	assert_gt(cam._arm, cam.distance - 0.3, "arm %.2f m" % cam._arm)


# [lumicam] A low prop right behind him (nearer than PROP_NEAR along the arm) is looked past: pulling in
# front of it would put the camera in his head.
func test_a_prop_beside_him_is_looked_past() -> void:
	var rig: Array = await _cam([[Vector2(0.0, 1.0), Vector3(2.0, 1.6, 0.6), PhysLayers.PROP]])
	var cam: SphereCam = rig[0]
	for i: int in 60:
		cam.update_camera(DT)
	assert_gt(cam._arm, cam.distance - 0.3, "arm %.2f m" % cam._arm)
	assert_false(cam.hides_target())


# [lumicam] Zooming out on open ground is not held back by the prop rule (it waits only after a prop).
func test_zoom_out_is_not_held_back() -> void:
	var rig: Array = await _cam()
	var cam: SphereCam = rig[0]
	for i: int in 30:
		cam.update_camera(DT)
	cam.distance = 10.0
	for i: int in 30:
		cam.update_camera(DT)
	assert_gt(cam._arm, 8.5, "half a second after zooming out the arm is %.2f m of 10" % cam._arm)


# --- the scoop's pace ------------------------------------------------------------------------------

class View:
	extends Node3D
	var frame := Basis()
	var look_yaw: float = 0.0


func _real_lumi() -> Array:
	var surf := SphereSurface.new(R)
	var lumi := Patch.new()
	var inp := FeelProbe.FeelInput.new()
	lumi.input = inp
	var view := View.new()
	add_child_autofree(view)
	lumi.enable_sphere(surf, view)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3.UP * R, Vector3.FORWARD)
	view.frame = lumi.global_basis
	for k: int in 4:
		await get_tree().physics_frame
	return [lumi, inp, view]


# With the scoop running he walks slower, and slower still while it is taking trash in.
func test_scoop_slows_him_more_while_it_works() -> void:
	var rig: Array = await _real_lumi()
	var lumi: Patch = rig[0]
	var inp: FeelProbe.FeelInput = rig[1]
	var walk: float = lumi.stat("move_speed")
	inp.scoop = true
	inp.stick = Vector3(0, 0, -1)
	for k: int in int(Engine.physics_ticks_per_second * 0.8):
		await get_tree().physics_frame
	assert_almost_eq(lumi.sphere_motor.hv.length(), walk * lumi.scoop_walk, 0.05, "nothing in reach: the scoop walk")
	for k: int in int(Engine.physics_ticks_per_second * 0.8):
		lumi._scoop_busy = 0.3  # as after each take
		await get_tree().physics_frame
	assert_lt(lumi.scoop_work, lumi.scoop_walk - 0.1, "data/patch.json move.scoop_work is the slower one")
	assert_almost_eq(lumi.sphere_motor.hv.length(), walk * lumi.scoop_work, 0.05, "taking trash in: he works it before he moves on")
	for k: int in int(Engine.physics_ticks_per_second * 1.0):
		await get_tree().physics_frame
	assert_almost_eq(lumi.sphere_motor.hv.length(), walk * lumi.scoop_walk, 0.05, "and picks his pace up again a moment after the last take")


func _heading(lumi: Patch) -> float:
	return rad_to_deg(Vector3.FORWARD.signed_angle_to(lumi.forward(), Vector3.UP))


func test_the_scoop_can_turn_to_the_next_pile_while_crawling(loaded: bool = use_parameters([false, true])) -> void:
	var rig: Array = await _real_lumi()
	var lumi: Patch = rig[0]
	var inp: FeelProbe.FeelInput = rig[1]
	lumi.set_physics_process(false)
	# Use the starting treads even if an earlier test bought upgrades.
	lumi.scoop_crawl *= Economy.base_stat("move_speed") / lumi.stat("move_speed")
	# Hold the same close-pile result for a 350 ms press, with either a
	# half-stick turn or a full key press carrying three bales.
	lumi._scoop_near = true
	lumi._scoop_look = 1.0
	inp.scoop = true
	inp.stick = Vector3.RIGHT * (1.0 if loaded else 0.5)
	if loaded:
		for i: int in 3:
			lumi.carried.append(autofree(JunkCube.new()))
	for i: int in 42:
		lumi._move(1.0 / 120.0)
		if i == 11:
			assert_between(absf(_heading(lumi)), 15.0, 60.0, "the turn has started without snapping")
	assert_lt(lumi.sphere_motor.hv.length(), 0.3, "the scoop keeps its deliberate crawl")
	var turned := _heading(lumi)
	assert_almost_eq(turned, -90.0, 5.0, "he faces the next pile when the player lets go")
	inp.stick = Vector3.ZERO
	for i: int in 18:
		lumi._move(1.0 / 120.0)
	assert_almost_eq(_heading(lumi), turned, 0.2, "the scoop stays aimed during braking")


func test_stick_release_keeps_the_scoop_steady_during_slow_drift() -> void:
	var w := _lumi(Stick.new())
	var move: Dictionary = Economy.read_json("res://data/patch.json").move
	w.motor.speed = Economy.base_stat("move_speed") * float(move.scoop_crawl)
	w.motor.hv = Vector3.RIGHT * 0.24
	for tick: int in 15:
		w.step(DT)
	assert_lt(rad_to_deg(w.motor.fwd.angle_to(Vector3.FORWARD)), 0.1)


# Standing with the scoop running, turning the view by hand turns him with it; steadily, not in a snap.
func test_scoop_turns_with_the_view_while_standing() -> void:
	var rig: Array = await _real_lumi()
	var lumi: Patch = rig[0]
	var inp: FeelProbe.FeelInput = rig[1]
	var view: View = rig[2]
	inp.scoop = true
	view.look_yaw = deg_to_rad(60.0)  # one quick sweep of the mouse to the left
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_lt(absf(_heading(lumi)), 30.0, "not all at once (%.0f degrees after two ticks)" % _heading(lumi))
	for k: int in int(Engine.physics_ticks_per_second * 0.5):
		await get_tree().physics_frame
	assert_almost_eq(_heading(lumi), 60.0, 1.5, "he has turned the 60 degrees the view turned")
	assert_lt(lumi.global_position.distance_to(Vector3.UP * (R + lumi.sphere_motor.ride_height)), 0.05, "and has not left his spot")


# Not without the scoop, and not while he walks: then his feet decide where he faces.
func test_view_does_not_turn_him_otherwise() -> void:
	var rig: Array = await _real_lumi()
	var lumi: Patch = rig[0]
	var inp: FeelProbe.FeelInput = rig[1]
	var view: View = rig[2]
	view.look_yaw = deg_to_rad(60.0)
	for k: int in 30:
		await get_tree().physics_frame
	assert_almost_eq(_heading(lumi), 0.0, 0.5, "scoop off: he keeps facing where he did")
	inp.scoop = true
	inp.stick = Vector3(0, 0, -1)  # walking forward (camera frame)
	for k: int in 30:
		view.look_yaw = deg_to_rad(2.0)
		await get_tree().physics_frame
	assert_almost_eq(_heading(lumi), 0.0, 2.0, "walking with the scoop: he faces the way he walks")
	inp.stick = Vector3.ZERO
	for k: int in int(Engine.physics_ticks_per_second * 0.6):
		await get_tree().physics_frame
	assert_almost_eq(_heading(lumi), 0.0, 2.0, "and what the view turned while he walked is not made up afterwards")
