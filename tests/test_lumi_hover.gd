extends GutTest
## A landing is short enough that the display rate matters. Exercise render
## steps directly, with the same physics ground and carry hook as the game.

const DT := 1.0 / 60.0
var _reduced: bool


func before_each() -> void:
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false


func after_each() -> void:
	Settings.reduced_motion = _reduced


func _model() -> PatchModel:
	var m := PatchModel.new()
	m.preview_variant = "aurora"
	add_child_autofree(m)
	m.set_process(false)
	m._glance_t = 10.0
	return m


func test_light_stays_on_the_road_through_a_hop() -> void:
	var road := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 0.2, 8)
	shape.shape = box
	shape.position.y = -0.1
	road.add_child(shape)
	add_child_autofree(road)
	road.rotation.z = 0.12
	await get_tree().physics_frame
	await get_tree().physics_frame
	var m := _model()
	for height: float in [0.0, 0.35, 0.8, 0.5, 0.0]:
		m.position.y = height
		m._process(DT)
		assert_almost_eq(m._ground.global_position.dot(road.basis.y), PatchModel.GROUND_Y, 0.001)
		assert_gt(m._ground.global_basis.y.dot(road.basis.y), 0.9999)
		if height > 0.5:
			assert_lt(m._shade_mat.albedo_color.a, 0.4)
			assert_gt((m._ground.get_child(0) as Node3D).scale.x, 1.3)
	assert_almost_eq(m._shade_mat.albedo_color.a, 0.5, 0.001)


func test_shell_and_thruster_keep_clear_during_a_banked_crouch() -> void:
	var m := _model()
	m._float.position.y = -0.06
	m._float.rotation = Vector3(-0.4, 0, 0.18)
	m._root.scale = Vector3(1.08, 0.85, 1.08)
	m._floor_n = Vector3(0.24, 1.0, 0.22).normalized()
	m._clear_street()
	var xf := m._root.transform * m._float.transform
	for rim: Vector2 in [Vector2(0.171, 0.113), Vector2(0.27, 0.143)]:
		for i: int in 24:
			var a := TAU * i / 24.0
			var p := xf * Vector3(cos(a) * rim.x, rim.y, sin(a) * rim.x)
			assert_gt(p.dot(m._floor_n), 0.06)


func test_hop_leads_the_arc_and_landing_has_the_same_weight_across_displays() -> void:
	var lows: Array[float] = []
	for fps: int in [30, 60, 120]:
		var m := _model()
		var dt := 1.0 / fps
		m.position.y = 0.25
		m._process(dt)
		m.hop()
		var frames := roundi(0.4 * fps)
		var crest := 0.0
		for i: int in range(1, frames + 1):
			var t := float(i) / frames
			m.position.y = 0.25 + 2.2 * t * (1.0 - t)
			m._process(dt)
			crest = maxf(crest, m._float.rotation.x)
		assert_gt(crest, 0.04)
		assert_lt(m._float.rotation.x, -0.04)
		m.land()
		var low := 1.0
		for i: int in roundi(fps * 0.55):
			m._process(dt)
			low = minf(low, m._root.scale.y)
		lows.append(low)
		assert_lt(low, 0.96)
		assert_almost_eq(m._root.scale.y, 1.0, 0.01)
		assert_lt(m._thrust, 0.02)
	assert_lt(float(lows.max()) - float(lows.min()), 0.025)


func test_bale_catch_is_timed_to_the_real_stack() -> void:
	var player := Patch.new()
	add_child_autofree(player)
	player.set_physics_process(false)
	var m: PatchModel = player.model
	m.set_process(false)
	var cube := JunkCube.new()
	add_child_autofree(cube)
	cube.position = Vector3(0.8, 0.3, -0.7)
	player.pick_up(cube)
	for i: int in 8:
		player._update_stack(DT)
		m._process(DT)
	assert_gt(m._head.rotation.x, 0.04)
	assert_gt(m._look.y, 0.1)
	assert_eq(m._catch_load, 0.0)
	for i: int in 12:
		player._update_stack(DT)
		m._process(DT)
	assert_gt(m._catch_load, 0.4)
	assert_gt(m._thrust, 0.4)
	assert_lt(m._bob, -0.01)
	var caught_y := m._float.to_local(m.claw_point()).y
	assert_gt(caught_y, 0.69)
	for i: int in 60:
		player._update_stack(DT)
		m._process(DT)
	assert_lt(m._catch_load, 0.001)
	assert_almost_eq(m._bob, 0.0, 0.001)
	assert_gt(m._float.to_local(m.claw_point()).y, caught_y + 0.01)


func test_reduced_motion_preserves_the_pose_without_impact_pulses() -> void:
	var m := _model()
	Settings.reduced_motion = true
	m.shudder()
	m.squash(0.5)
	m.hop()
	assert_true(m.air)
	m._process(DT)
	m.land()
	assert_false(m.air)
	m.bale_seated(0.55)
	m._process(DT)
	assert_eq(m._root.scale, Vector3.ONE)
	assert_eq(m._root.position, Vector3.ZERO)
	assert_eq(m._thrust, 0.0)
	assert_eq(m._catch_load, 0.0)
