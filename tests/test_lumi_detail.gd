extends GutTest
## Lumi's rear gauge and the animated response to a target must agree with the real hopper,
## the current Locker look and the local up direction on the globe.

const DT := 1.0 / 60.0
var _reduced: bool
var _model: PatchModel


func before_each() -> void:
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false
	_model = PatchModel.new()
	_model.preview_variant = "aurora"
	add_child_autofree(_model)
	_model._spark_t = 10.0  # Exercise the beam pose without emitting external particles.


func after_each() -> void:
	Settings.reduced_motion = _reduced


func test_rear_readout_tracks_both_band_limits_and_survives_changing_look() -> void:
	var hatch: MeshInstance3D = _model._hatch.get_child(0)
	var on_door: bool = false
	for s: int in hatch.mesh.get_surface_count():
		if hatch.get_active_material(s) == _model._hatch_screen:
			on_door = true
	assert_true(on_door, "the display uses the existing door glass")
	for ratio: float in [0.0, 0.4, 0.8, 0.96, 1.1]:
		_model.set_fill(ratio, [0.8, 0.95])
		var front: StandardMaterial3D = _model._fill_bar.material_override
		var rear: ShaderMaterial = _model._hatch_screen
		assert_almost_eq(float(rear.get_shader_parameter("fill")), minf(1.0, ratio), 0.001)
		assert_true(LumiStyle._close(rear.get_shader_parameter("gauge_color"), front.emission))
		assert_eq(_model._vent.get_shader_parameter("fill"), rear.get_shader_parameter("fill"))
		assert_true(LumiStyle._close(_model._vent.get_shader_parameter("gauge_color"), front.emission))
	_model.set_fill(0.82, [0.8, 0.95])
	_model.set_variant("nova")
	assert_almost_eq(float(_model._hatch_screen.get_shader_parameter("fill")), 0.82, 0.001)
	assert_true(LumiStyle._close(_model._hatch_screen.get_shader_parameter("gauge_color"), Color(1.0, 0.8, 0.3)))
	assert_almost_eq(float(_model._vent.get_shader_parameter("fill")), 0.82, 0.001)


func test_auto_and_hand_meters_reserve_the_warning_for_lost_value() -> void:
	var previous := GameState.upgrades
	var profile := CradleMode.profile
	var writing := CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.upgrades = {"baler": 1, "compartment_size": 6, "auto_compactor": 1}
	var cap := Economy.stat("capacity")
	var band: Array = Economy.cube_rules["perfect_band"]
	var bar: Hotbar = autofree(Hotbar.new())
	var plain := LumiStyle.glow_of_model(_model)
	var pal := UITheme.meter_colors()
	var gauge: StandardMaterial3D = _model._fill_bar.material_override
	assert_true(Pace.automatic_press())
	bar.set_hopper(cap, cap)
	_model.set_fill(1.0, band)
	assert_true(bar._in_band(), "an exact automatic press can still earn Perfect")
	assert_false(bar._show_perfect_check(), "no hand timing while the ram is automatic")
	assert_eq(bar._hopper_color(), UITheme.CREAM)
	assert_true(LumiStyle._close(gauge.emission, plain))

	assert_true(Pace.set_automatic_press(false))
	EventBus.ui_modal_changed.emit(false)
	assert_true(bar._show_perfect_check())
	assert_eq(bar._hopper_color(), pal["good"])
	assert_true(LumiStyle._close(gauge.emission, Color(1.0, 0.8, 0.3)), "same load on closing the bench")
	for automatic: bool in [false, true]:
		if automatic:
			bar.set_hopper(cap, cap)
			_model.set_fill(1.0, band)
			assert_true(Pace.set_automatic_press(true))
			EventBus.ui_modal_changed.emit(false)
			assert_false(bar._show_perfect_check())
			assert_true(LumiStyle._close(gauge.emission, plain))
		# The last bite of a sphere pile can include its crumbs. Even the
		# largest such bite should keep the normal price and normal ink.
		for extra: float in [1.12754, SphereField.FLAT_BITE_VOL * 1.25, 1.54]:
			var total := cap + extra
			var bale := Economy.evaluate_cube({"metal": cap, "plastic": extra}, cap, 1.0)
			bar.set_hopper(total, cap)
			_model.set_fill(total / cap, band)
			assert_true(bale.lumpy)
			assert_false(bar._show_perfect_check())
			assert_eq(bale.penalized, extra > 1.53)
			assert_eq(bar._hopper_color(), pal["over"] if bale.penalized else UITheme.CREAM)
			var expected := Color(1.0, 0.3, 0.25) if bale.penalized else plain
			assert_true(LumiStyle._close(gauge.emission, expected))
			assert_true(LumiStyle._close(_model._hatch_screen.get_shader_parameter("gauge_color"), expected))
	GameState.upgrades = previous
	CradleMode.profile = profile
	CradleMode.persist = writing


func test_hover_colour_reaches_the_light_without_changing_the_gauge() -> void:
	var style: Dictionary = LumiStyle.preset("aurora")
	var lamp: OmniLight3D = _model._idl_hover
	var hover := Color("#ff4680")
	LumiStyle.set_value(style, "hover", hover)
	LumiStyle.apply(_model, style)
	_model._process(DT)
	assert_eq(lamp, _model._idl_hover, "a colour edit uses the same lamp")
	assert_true(LumiStyle._close(lamp.light_color, hover))
	assert_true(LumiStyle._close(Color(_model._plume_mat.get_shader_parameter("jet"), 1.0), hover))
	assert_true(LumiStyle._close(_model._hatch_screen.get_shader_parameter("gauge_color"), LumiStyle.col(style, "glow")))


func test_hover_stream_shortens_before_the_street_in_a_banked_crouch() -> void:
	assert_eq(_model._plume.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(_model._plume.mesh.get_surface_count(), 1)
	_model._floor_d = 0.32
	_model._clear_street()
	var hovering := _model._plume.scale.y
	_model._floor_d = 0.0
	_model._float.position.y = -0.065
	_model._root.scale = Vector3(1.09, 0.86, 1.09)
	_model._float.rotation = Vector3(-0.39, 0.0, 0.22)
	_model._floor_n = Vector3(0.25, 1.0, 0.32).normalized()
	_model._clear_street()
	var plume := _model._plume
	assert_true(plume.visible)
	assert_lt(plume.scale.y, hovering)
	for i: int in 16:
		var a := TAU * i / 16.0
		var edge := Vector3(cos(a) * 0.056, -0.5, sin(a) * 0.056)
		assert_gt(_model.to_local(plume.to_global(edge)).dot(_model._floor_n), 0.0)
	_model.sleeping = true
	_model._process(DT)
	assert_false(plume.visible)


func test_eyes_lead_the_helmet_to_a_piece_on_the_far_side_of_the_globe() -> void:
	_model.global_transform = Transform3D(Basis(Vector3.FORWARD, PI), Vector3.DOWN * 1840.0)
	_model.beam_at(_model.to_global(Vector3(0.9, 0.12, -1.5)))
	_model._process(DT)
	assert_gt(_model._look.x, absf(_model._head_yaw))
	assert_lt(_model._look.y, 0.0)
	for i: int in 12:
		_model._process(DT)
	assert_lt(_model._head.rotation.y, -0.15)
	assert_lt(_model._head.rotation.x, -0.1)
	_model.beam_at(null)
	_model.hopper_pulse(0.7)
	_model._process(DT)
	assert_gt(float(_model._hatch_screen.get_shader_parameter("pulse")), 0.1)
	for i: int in 90:
		_model._process(DT)
	assert_almost_eq(_model._head.rotation.x, 0.0, 0.01)
	assert_almost_eq(float(_model._hatch_screen.get_shader_parameter("pulse")), 0.0, 0.001)


func test_reduced_motion_keeps_the_readout_without_new_glints_or_head_turns() -> void:
	Settings.reduced_motion = true
	_model.set_fill(0.55, [0.9, 1.0])
	_model.beam_at(Vector3.LEFT + Vector3.FORWARD)
	_model.hopper_pulse(0.7)
	_model.press(1.0)
	_model.open_hatch(1.0)
	_model.load_released(0.5)
	for i: int in 24:
		_model.set_motion(10.0, 1.6, Vector2.ZERO, DT)
		_model._process(DT)
		assert_almost_eq(_model._ring_mat.emission_energy_multiplier, PatchModel.RING_E, 0.001)
		assert_eq(float(_model._hatch_screen.get_shader_parameter("pulse")), 0.0)
		assert_eq(_model._head_yaw, 0.0)
	assert_almost_eq(float(_model._hatch_screen.get_shader_parameter("fill")), 0.55, 0.001)
	assert_eq(_model._vent.get_shader_parameter("action"), Vector4(0, 0, 0, 1))
	assert_eq(_model._unload, 0.0)
	assert_lt(_model._hatch.rotation.x, -1.0, "the physical opening remains visible")


func test_single_visor_and_rear_lamps_follow_the_locker_look() -> void:
	for v: String in PatchModel.VARIANTS:
		_model.set_variant(v)
		assert_null(_model._face_mat.next_pass)
		var lenses := 0
		for n: Node in _model._head.get_children():
			if n is MeshInstance3D:
				var mi := n as MeshInstance3D
				for i: int in mi.mesh.get_surface_count():
					if mi.get_active_material(i) == _model._vent:
						assert_eq(mi.mesh.surface_get_material(i).resource_name, "lamp_accent")
						lenses += 1
		assert_eq(lenses, 1, v)
		_model.set_fill(0.42, [0.9, 1.0])
		assert_true(LumiStyle._close(_model._vent.get_shader_parameter("gauge_color"), LumiStyle.glow_of_model(_model)))


func test_press_braces_before_the_door_opens_then_returns_to_rest() -> void:
	_model._glance_t = 10.0
	_model._blink_timer = 10.0
	_model.press(1.0)
	for i: int in 32:
		_model._process(DT)
	assert_gt(_model._arm_r.rotation.z, 0.55)
	assert_lt(_model._arm_l.rotation.z, -0.55)
	assert_lt(_model._head.rotation.x, -0.1)
	assert_gt(float(_model._face_mat.get_shader_parameter("blink")), 0.25)
	assert_eq((_model._vent.get_shader_parameter("action") as Vector4).y, 1.0)
	_model.press(0.0)
	_model.open_hatch(1.0)
	for i: int in 18:
		_model._process(DT)
	assert_gt(_model._head.rotation.y, 0.2)
	assert_gt(_model._claw_l.x, 0.7)
	assert_gt(_model._claw_r.x, 0.7)
	assert_eq((_model._vent.get_shader_parameter("action") as Vector4).z, 1.0)
	_model.open_hatch(0.0)
	for i: int in 72:
		_model._process(DT)
	assert_almost_eq(_model._head.rotation.y, 0.0, 0.005)
	assert_almost_eq(_model._pose_r.length(), 0.0, 0.001)
	assert_almost_eq(_model._claw_l.x, 0.2, 0.01)
	assert_almost_eq(_model._claw_r.x, 0.2, 0.01)


func test_loose_scraps_lift_the_empty_chest_only_when_motion_is_on() -> void:
	var player := Patch.new()
	add_child_autofree(player)
	player.set_physics_process(false)
	var m := player.model
	m.set_process(false)
	Settings.reduced_motion = true
	FeelFx.loose_sold(player, Vector3.FORWARD, {"metal": 0.3}, 0.0)
	assert_eq(m._bob_v, 0.0)
	Settings.reduced_motion = false
	FeelFx.loose_sold(player, Vector3.FORWARD, {"metal": 0.3}, 0.0)
	assert_gt(m._bob_v, 0.0)
	for i: int in 6:
		m._process(DT)
	assert_gt(m._unload, 0.5)


func test_two_real_transfers_share_a_single_release_without_a_reach() -> void:
	var world := Node3D.new()
	var cubes := Node3D.new()
	cubes.name = "Cubes"
	world.add_child(cubes)
	add_child_autofree(world)
	var player := Patch.new()
	player.world = world
	world.add_child(player)
	player.set_physics_process(false)
	var m := player.model
	m.set_process(false)
	for i: int in 2:
		var cube := JunkCube.new()
		cubes.add_child(cube)
		cube.position = Vector3(0.75, 0.3, 0.0)
		player.pick_up(cube)
	for i: int in 55:
		player._update_stack(DT)
		m._process(DT)
	for point: Vector3 in [m.claw_point(), m.claw_point_l()]:
		var palm := m._float.to_local(point)
		assert_almost_eq(palm.z, -CarryPoint.FORWARD, 0.025)
		assert_gt(absf(palm.x), 0.47)
	assert_not_null(player.pop_carried_cube())
	for i: int in 6:
		player._update_stack(DT)
		m._process(DT)
	assert_true(m.carrying)
	assert_gt(m._unload, 0.5)
	assert_gt(float(m._face_mat.get_shader_parameter("smile")), 0.5)
	var age := m._unload_age
	var speed := m._bob_v
	assert_not_null(player.pop_carried_cube())
	assert_null(player.pop_carried_cube())
	assert_eq(m._unload_age, age)
	assert_eq(m._bob_v, speed)
	var reach := 0.0
	for i: int in 60:
		player._update_stack(DT)
		m._process(DT)
		reach = maxf(reach, -m._float.to_local(m.claw_point()).z)
	assert_lt(reach, Patch.BODY_R)
	assert_false(m.carrying)
	assert_eq(m._unload, 0.0)
	assert_eq(cubes.get_child_count(), 2)
