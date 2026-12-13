extends GutTest
## [orbE] The intro's in-world shots on a round planet: the shot coordinates (flat, around the pod)
## map into the pod anchor's frame, so cameras and Lumi stay level on the local up.


class Pilot extends Node3D:
	var input := PlayerInput.new()
	var cine_hold := true
	var model: PatchModel


class View extends RefCounted:
	var input_enabled := false


class Landing extends Node3D:
	var patch := Pilot.new()
	var cam := View.new()


func test_identity_on_flat() -> void:
	var it := Intro.new()
	var v := Vector3(3, 4, 5)
	assert_eq(it._w(v), v)
	assert_eq(it._v(v), v)
	assert_eq(it._up(), Vector3.UP)
	it.free()


func test_site_frame_on_the_globe() -> void:
	var it := Intro.new()
	var up := Vector3(0.3, 0.5, 0.81).normalized()
	var anchor := Transform3D(SphereGrid.frame(up), up * 1840.0)
	it.site_xf = Intro.site_for_anchor(anchor)
	assert_almost_eq(it._w(Intro.POD_POS).distance_to(anchor.origin), 0.0, 0.01, "the pod spot lands on the anchor")
	assert_almost_eq(it._up().dot(up), 1.0, 0.0001)
	var p := Vector3(10, 3, -4)
	assert_almost_eq(it._v(it._w(p)).distance_to(p), 0.0, 0.001)
	it.free()


func test_pod_frame_points_stay_level() -> void:
	# A point given in the landed pod's frame keeps its height over the pad wherever the door faces.
	var it := Intro.new()
	var up := Vector3(-0.2, 0.9, 0.38).normalized()
	it.site_xf = Intro.site_for_anchor(Transform3D(SphereGrid.frame(up), up * 1840.0))
	for yaw: float in [0.0, 0.5, 1.0, 2.6]:
		it._pod_yaw = yaw
		var q: Vector3 = it._pod_pt(Vector3(1.2, 0.8, -4.0))
		assert_almost_eq(q.y, 0.8, 0.0001)
		assert_almost_eq((q - Intro.POD_POS).length(), Vector3(1.2, 0.8, -4.0).length(), 0.001)
		# -z is out of the door.
		assert_almost_eq((it._pod_pt(Vector3(0, 0, -1)) - Intro.POD_POS).dot(it._door()), 1.0, 0.0001)
		var h: float = (it._w(q) - it._w(Intro.POD_POS)).dot(up)
		assert_almost_eq(h, 0.8, 0.001, "height over the pad along the local up")
	it.free()


func test_pod_falls_base_first() -> void:
	var dir := Vector3(0.7, -0.55, -0.46).normalized()
	for t: float in [0.0, 1.3, 4.0]:
		var b: Basis = Intro.fall_basis(dir, t, 0.0, 0.8)
		assert_almost_eq(b.y.dot(-dir), 1.0, 0.0001, "the base leads, the fire trails up the pod")
		assert_almost_eq(b.determinant(), 1.0, 0.0001)
	# The wobble is small: the base still leads.
	assert_gt(Intro.fall_basis(dir, 2.0, 0.15, 0.8).y.dot(-dir), 0.98)


func test_ground_camera_keeps_the_airborne_pods_position_spin_flame_and_speed() -> void:
	var sequence := Intro.timeline(Intro.load_table())
	var sky: Dictionary = sequence.filter(func(s: Dictionary) -> bool: return s["id"] == "sky")[0]
	var impact: Dictionary = sequence.filter(func(s: Dictionary) -> bool: return s["id"] == "impact")[0]
	for length: float in [float(sky["d"]), 5.25]:
		sky["d"] = length
		var end := float(sky["p"]["k_to"])
		var at_cut := Intro.approach_pose(sky, impact, 0.0)
		assert_almost_eq(at_cut.x, end, 0.00001)
		assert_almost_eq(at_cut.y, length, 0.00001)
		assert_almost_eq(at_cut.z, float(sky["p"]["fire_scale_to"]), 0.00001)
		var after := Intro.approach_pose(sky, impact, 0.001)
		var speed := (float(sky["p"]["k_from"]) - end) / length
		assert_almost_eq((at_cut.x - after.x) / 0.001, speed, 0.0005)
		var hit := float(impact["p"]["hit_at"])
		var previous := at_cut
		for frame: int in range(1, 61):
			var next := Intro.approach_pose(sky, impact, hit * frame / 60.0)
			assert_lt(next.x, previous.x, "always approaching the landing point")
			assert_gt(next.y, previous.y, "spin keeps moving forward")
			previous = next
		assert_almost_eq(previous.x, 0.0, 0.00001, "the pod reaches its actual resting place")


func test_falling_pod_turns_smoothly_into_the_parked_pods_orientation() -> void:
	var film := Intro.new()
	add_child_autofree(film)
	film._shots = Intro.timeline(Intro.load_table())
	film._si = film._shot_index("impact")
	film._pod = Node3D.new()
	film.add_child(film._pod)
	var up := Vector3(-0.2, 0.9, 0.38).normalized()
	var anchor := Transform3D(SphereGrid.frame(up), up * 1840.0)
	film.site_xf = Intro.site_for_anchor(anchor)
	var site := CrashSite.new()
	film.add_child(site)
	site.set_process(false)
	site.global_transform = anchor * Transform3D(Basis(Vector3.UP, 0.5), Vector3.ZERO)
	site.pod = Node3D.new()
	site.add_child(site.pod)
	site.pod.rotation = Vector3(CrashSite.LEAN.x, Intro.POD_YAW, CrashSite.LEAN.z)
	film._real_site = site
	var hit := film._p("hit_at", 1.0)
	film._approach(0.0)
	var last := film._pod.global_basis.get_rotation_quaternion()
	var largest := 0.0
	for frame: int in range(1, 133):
		film._approach(hit * frame / 132.0)
		var now := film._pod.global_basis.get_rotation_quaternion()
		largest = maxf(largest, last.angle_to(now))
		last = now
	assert_lt(largest, deg_to_rad(7.0))
	assert_lt(last.angle_to(site.pod.global_basis.get_rotation_quaternion()), 0.002)


func test_intro_shake_and_handheld_sway_follow_motion_settings() -> void:
	var reduced := Settings.reduced_motion
	var shake := Settings.shake_intensity
	var film := Intro.new()
	add_child_autofree(film)
	film._shots = Intro.timeline(Intro.load_table())
	film._si = film._shot_index("impact")
	var shot: Dictionary = film._shots[film._si]
	film._cam = Camera3D.new()
	film.add_child(film._cam)
	film._rumble = 1.0
	Settings.shake_intensity = 0.0
	Settings.reduced_motion = false
	film._aim_camera(shot, 0.5, 0.016)
	var steady := film._cam.global_transform
	film._t = 2.2
	Settings.shake_intensity = 1.0
	Settings.reduced_motion = true
	film._aim_camera(shot, 0.5, 0.016)
	assert_true(steady.is_equal_approx(film._cam.global_transform))
	Settings.reduced_motion = false
	film._aim_camera(shot, 0.5, 0.016)
	assert_false(steady.is_equal_approx(film._cam.global_transform))
	assert_lt(steady.origin.distance_to(film._cam.global_position), 0.12)
	Settings.shake_intensity = shake
	Settings.reduced_motion = reduced


func test_reentry_cut_keeps_the_burning_pod_and_skip_waits_for_a_visible_yard() -> void:
	var flags := GameState.flags.duplicate(true)
	var hold := Settings.hold_to_scoop
	var prior := Tunes.context()
	var yard := Landing.new()
	add_child_autofree(yard)
	yard.add_child(yard.patch)
	var film := Intro.new()
	yard.add_child(film)
	film.world = yard
	film._set_player_enabled(false)
	film._table = Intro.load_table()
	film._shots = Intro.timeline(film._table)
	film._build_overlay()
	film._fade.color.a = 0
	film._enter(film._shot_index("reentry"), 0.0)
	film._run_reentry(4.45, 0.99, 0.016)
	var pod := film._stage.pod
	var fire := film._stage_fire()
	film._enter(film._shot_index("sky"), 0.0)
	assert_same(film._pod, pod)
	assert_same(film._fire, fire)
	assert_true(fire.visible and pod.visible)
	assert_same(pod.get_parent(), film)
	Settings.hold_to_scoop = true
	Input.action_press("move_forward")
	Input.action_press("scoop")
	film.running = true
	film._set_cloud(1.0)
	film.skip()
	assert_true(film._cloud.visible, "the cloud cut stays covered as Skip fades to black")
	var darkest := 0.0
	var cover := false
	for tick: int in 360:
		await get_tree().physics_frame
		if not film._layer:
			break
		if not cover and film._placed and film._fade.color.a > 0.5:
			cover = true
			assert_false(film._cloud.visible, "the landing is clear under the fade")
		var input := yard.patch.input
		if yard.cam.input_enabled or input.scoop_held() or not input.get_world_move(0.0).is_zero_approx() or not film.busy():
			darkest = maxf(darkest, film._fade.color.a)
	assert_true(cover)
	assert_lte(darkest, 0.251)
	assert_false(film.busy())
	assert_true(yard.cam.input_enabled and yard.patch.input.scoop_held())
	assert_false(yard.patch.input.get_world_move(0.0).is_zero_approx())
	assert_true(film._site.visible and yard.patch.visible and not yard.patch.cine_hold)
	Input.action_release("move_forward")
	Input.action_release("scoop")
	Settings.hold_to_scoop = hold
	GameState.flags = flags
	Tunes.set_context(prior)
