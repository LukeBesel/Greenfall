extends GutTest
## Hold the normal thruster animation still and measure the light on the floor
## from the same pickup events as PickupFx. Restore the player's motion setting.

const DT := 1.0 / 60.0
var _reduced: bool
var _model: PatchModel


func before_each() -> void:
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false
	_model = PatchModel.new()
	_model.preview_variant = "aurora"
	add_child_autofree(_model)


func after_each() -> void:
	Settings.reduced_motion = _reduced


func _tick() -> float:
	_model._update_ground(DT)
	_model._update_hopper(DT)
	return _model._pool_mat.albedo_color.get_luminance()


func test_landing_pickups_brighten_the_pool_and_settle() -> void:
	var idle := _tick()
	_model.hopper_pulse(0.4)
	var small := _tick()
	assert_gt(small, idle)
	for i: int in 120:
		_tick()
	assert_almost_eq(_tick(), idle, 0.001)
	_model.hopper_pulse(0.7)
	assert_gt(_tick(), small, "larger pieces should have a stronger response")


func test_reduced_motion_keeps_the_pool_steady() -> void:
	Settings.reduced_motion = true
	var idle := _tick()
	assert_gt(idle, 0.0)
	_model.hopper_pulse(0.7)
	for i: int in 12:
		assert_almost_eq(_tick(), idle, 0.001)
	_model.sleeping = true
	assert_almost_eq(_tick(), 0.0, 0.001)


class BeamRecorder extends PickupFx:
	var traces: Array[float] = []
	var strengths: Array[float] = []

	func _ribbon(_a: Vector3, _b: Vector3, _w: float, col: Color, trace: float) -> void:
		traces.append(trace)
		strengths.append(col.a)


func test_a_full_sweep_highlights_only_the_piece_in_the_claw() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.current = true
	var fx := BeamRecorder.new()
	fx.model = _model
	add_child_autofree(fx)
	fx.set_process(false)
	var can := BoxMesh.new()
	# Three extra flecks have newer sequence numbers than the claw target.
	for k: int in PickupFx.POOL + 3:
		fx.launch(can, Transform3D(Basis.IDENTITY, Vector3(k * 0.12, 0.0, -2.0)), 0.46, false, Color.WHITE)
	fx._process(0.09)
	assert_eq(fx.traces.size(), PickupFx.POOL)
	assert_eq(fx.traces.count(-1.0), PickupFx.POOL - 1)
	var incoming := fx.traces.back() as float
	assert_between(incoming, 0.5, 1.0)
	assert_gt(fx.strengths.back(), fx.strengths.front())
	fx.traces.clear()
	fx._process(0.08)
	assert_between(fx.traces.back(), 0.0, incoming - 0.01, "the light follows the can toward the claw")
	Settings.reduced_motion = true
	fx.traces.clear()
	fx._process(0.01)
	assert_eq(fx.traces.count(-1.0), PickupFx.POOL, "the beam stays steady")
	fx.traces.clear()
	fx._process(0.18)
	assert_true(fx.traces.is_empty(), "the light goes out before the can lands")


func test_magnetic_lift_meets_the_hopper_and_respects_reduced_motion() -> void:
	var saved := GameState.upgrades
	GameState.upgrades = {"magnet_arm": 1}
	var fx := PickupFx.new()
	fx.model = _model
	add_child_autofree(fx)
	fx.set_process(false)
	for reduced in [false, true]:
		Settings.reduced_motion = reduced
		fx.launch(BoxMesh.new(), Transform3D(Basis.IDENTITY, Vector3(0,0,-2)), 0.4, false, Color.WHITE)
		var slot: PickupFx.Slot = fx._slots[0]
		assert_eq(slot.magnetic, not reduced)
		slot.t = 0.13
		fx._animate(slot, DT)
		if not reduced:
			assert_gt(slot.pos.y, 0.5)
			assert_gt(absf(slot.pos.x), 0.05)
		slot.t = slot.dur
		fx._animate(slot, DT)
		assert_lt(slot.pos.distance_to(_model.chest_world()), 0.001)
		fx._finish(slot)
	GameState.upgrades = saved
