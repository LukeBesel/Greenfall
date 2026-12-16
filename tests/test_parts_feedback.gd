extends GutTest

var _stats: Dictionary
var _planet: String
var _motion: bool
var _patch: Patch


func before_each() -> void:
	_stats = GameState.stats
	GameState.stats = {"parts_found": 7}
	_planet = PlanetCfg.current
	_motion = Settings.reduced_motion
	PlanetCfg.current = "verdance"
	Settings.reduced_motion = false
	_patch = Patch.new()
	_patch.set_physics_process(false)
	add_child_autofree(_patch)


func after_each() -> void:
	GameState.stats = _stats
	PlanetCfg.current = _planet
	Settings.reduced_motion = _motion


func test_only_paid_verdance_salvage_shows_a_single_gear_per_burst() -> void:
	var balance := GameState.get_currency("parts").to_float()
	var count := _patch.get_child_count()
	assert_null(FeelFx.parts_paid(_patch, 0.0))
	PlanetCfg.current = "ochre"
	assert_null(FeelFx.parts_paid(_patch, 5.0))
	assert_eq(_patch.get_child_count(), count)
	PlanetCfg.current = "verdance"
	var tw := FeelFx.parts_paid(_patch, 5.0)
	assert_null(FeelFx.parts_paid(_patch, 12.0))
	assert_eq(_patch.get_child_count(), count + 1)
	var gear := _patch.get_child(-1) as MeshInstance3D
	assert_same(gear.mesh, FeelFx._parts_gear())
	assert_eq(gear.mesh.get_surface_count(), 1)
	assert_eq(gear.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	tw.custom_step(0.7)
	assert_true(gear.is_queued_for_deletion())
	assert_eq(GameState.get_currency("parts").to_float(), balance, "effects cannot pay the find again")


func test_only_lumis_legendary_scoop_shows_its_own_parts_gain(still: bool = use_parameters([false, true])) -> void:
	var saved := GameState.currencies
	GameState.currencies = {}
	Settings.reduced_motion = still
	_patch.global_position = Vector3(55, 0, 70)
	var next := Vfx._text_idx
	assert_false(_patch.detector.is_processing())
	_patch._maybe_salvage_part("no_drop")
	assert_eq(GameState.stats.parts_found, 7)
	_patch._pay_scoop_part(0, 3)
	RobotParts.salvage(0, 4)  # A remote find shares the wallet.
	assert_eq(GameState.stats.parts_found, 8.0, "one scoop find, no remote reward credit")
	PlanetCfg.current = "ochre"
	_patch._pay_scoop_part(0, 4)
	assert_eq(Vfx._text_idx, next, "ordinary scoops, other worlds and remote finds stay quiet")
	PlanetCfg.current = "verdance"
	var before := GameState.get_currency("parts").to_float()
	_patch._pay_scoop_part(0, 4)
	assert_eq(GameState.get_currency("parts").to_float() - before, RobotParts.value(4))
	assert_eq(GameState.stats.parts_found, 10.0)
	GameState.currencies = saved
	assert_eq(Vfx._text_idx, (next + 1) % Vfx._texts.size())
	var label := Vfx._texts[next]
	assert_eq(label.text, RobotParts.gain_text(4))
	assert_eq(Color(label.modulate, 1.0), UITheme.rarity_color(4))
	var start := label.global_position
	var tw := label.get_meta("tween") as Tween
	tw.custom_step(0.7)
	assert_eq(label.global_position.is_equal_approx(start), still)
	tw.custom_step(1.0)


func test_dig_reveals_the_find_then_returns_the_gear_to_the_moving_chest() -> void:
	var item := BoxMesh.new()
	var at := Vector3(1, 0, -1)
	var spot := at + Vector3.UP * 0.6
	var tw := FeelFx.parts_paid(_patch, 12.0, item, at)
	var prop := _patch.get_child(-1) as MeshInstance3D
	tw.custom_step(0.7)
	assert_same(prop.mesh, item)
	assert_true(prop.global_position.is_equal_approx(spot))
	_patch.position.x += 1.0
	tw.custom_step(0.4)
	assert_same(prop.mesh, FeelFx._parts_gear())
	_patch.rotate_y(PI * 0.5)
	_patch.position.x += 2.0
	tw.custom_step(0.1)
	assert_true(prop.global_position.is_equal_approx(spot), "the gear waits over the dig site through a turn")
	tw.custom_step(0.25)
	var chest := _patch.to_global(_patch.model.chest_point)
	assert_true(prop.global_position.distance_to(chest) < spot.distance_to(chest))
	assert_false(prop.global_position.is_equal_approx(chest))
	_patch.rotate_y(PI * 0.5)
	_patch.position.x += 1.0
	tw.custom_step(0.3)
	assert_true(prop.global_position.is_equal_approx(_patch.to_global(_patch.model.chest_point)))
	assert_true(prop.is_queued_for_deletion())


func test_leaving_during_the_return_cancels_the_effect_without_touching_the_wallet() -> void:
	var balance := GameState.get_currency("parts").to_float()
	var tw := FeelFx.parts_paid(_patch, 200.0, BoxMesh.new(), Vector3.LEFT)
	var prop := _patch.get_child(-1) as MeshInstance3D
	tw.custom_step(1.4)
	assert_same(prop.mesh, FeelFx._parts_gear())
	_patch.free()
	assert_false(is_instance_valid(prop))
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(tw.is_valid())
	assert_eq(GameState.get_currency("parts").to_float(), balance)


func test_reduced_motion_shows_the_find_and_payment_in_place() -> void:
	Settings.reduced_motion = true
	var item := BoxMesh.new()
	var tw := FeelFx.parts_paid(_patch, 12.0, item, Vector3.LEFT)
	var prop := _patch.get_child(-1) as MeshInstance3D
	var spot := prop.global_position
	tw.custom_step(0.6)
	assert_same(prop.mesh, item)
	assert_true(prop.global_position.is_equal_approx(spot))
	_patch.rotate_y(PI)
	_patch.position.x += 1.0
	tw.custom_step(0.6)
	assert_same(prop.mesh, FeelFx._parts_gear())
	assert_true(prop.global_position.is_equal_approx(spot))
	tw.custom_step(0.3)
	assert_true(prop.is_queued_for_deletion())


func test_regular_metal_shows_the_first_spendable_part_and_keeps_the_fraction() -> void:
	var saved := GameState.currencies
	var flags := GameState.flags
	GameState.flags = {}
	GameState.currencies = {}
	var yard = autofree(preload("res://scenes/slice.gd").new())
	yard.hub = autofree(Hub.new())
	yard.hub.data = Economy.read_json("res://data/hub.json")
	_patch.world = yard
	for i in 3:
		_patch._salvage_materials("metal", 1.0)
		assert_false(_patch.has_node("SalvagePayment"))
	_patch._salvage_materials("metal", 1.0)
	assert_true(_patch.has_node("SalvagePayment"))
	assert_eq(GameState.get_currency("parts").to_float(), 1.0)
	assert_almost_eq(float(GameState.flags.whole_carry.parts), 0.2, 0.00001)
	_patch.get_node("SalvagePayment").free()
	yard.salvage_materials("metal", 3.0)
	assert_eq(GameState.get_currency("parts").to_float(), 2.0)
	assert_almost_eq(float(GameState.flags.whole_carry.parts), 0.1, 0.00001)
	assert_false(_patch.has_node("SalvagePayment"), "a remote worker cannot put a gear over Lumi")
	assert_eq(GameState.stats.parts_found, 7, "fractional salvage does not count as a find")
	GameState.currencies = saved
	GameState.flags = flags
