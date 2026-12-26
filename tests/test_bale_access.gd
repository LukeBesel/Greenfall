extends GutTest
## A full bank of crew bales still leaves the pile beside Lumi within reach.

const HOME := 100
const SLOTS := SphereBales.MAX_CUBES

var crew: SphereCrew
var view: SphereBales
var player: Patch
var controls: FeelProbe.FeelInput
var _saved: Array


func before_each() -> void:
	_saved = [GameState.stats, GameState.upgrades, SphereCrew.active, JunkCube.planet_radius]
	GameState.stats = {}
	GameState.upgrades = {"baler": 1}
	var grid := SphereGrid.for_freq(32, GlobeSpec.HEX_M)
	JunkCube.planet_radius = grid.radius_m
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, SphereSurface.new(grid.radius_m))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	view = SphereBales.new()
	crew.add_child(view)
	crew.bale_view = view
	view.crew = crew
	player = Patch.new()
	controls = FeelProbe.FeelInput.new()
	player.input = controls
	add_child_autofree(player)
	player.set_physics_process(false)
	player.sphere = crew.surface
	crew.focus = player
	_stand(0.0)
	for i: int in SLOTS:
		_add(-35.0 - 0.5 * i)


func after_each() -> void:
	GameState.stats = _saved[0]
	GameState.upgrades = _saved[1]
	SphereCrew.active = _saved[2]
	JunkCube.planet_radius = _saved[3]


func _point(metres: float) -> Vector3:
	var start := crew.grid.centers[HOME]
	return SphereMath.advance(start, SphereGrid.frame(start).x, metres / crew.surface.radius)[0]


func _stand(metres: float) -> void:
	var d := _point(metres)
	player.global_transform = Transform3D(SphereGrid.frame(d), crew.surface.ground(d))


func _add(metres: float) -> void:
	var d := _point(metres)
	crew._bale_seq += 1
	crew.bales.append({"id": crew._bale_seq, "dir": d, "cell": crew.grid.cell_at(d),
		"value": 11.0, "units": 10.0, "claimed": ""})


func _finish(mat: ShaderMaterial) -> Array:
	return [mat.get_shader_parameter("color_a"), mat.get_shader_parameter("kinds"), mat.get_shader_parameter("seed")]


func test_the_same_legacy_bale_keeps_its_material_through_retirement_a_roll_and_continue() -> void:
	crew.bales.clear()
	_add(1.0)
	var old: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	assert_false(old.bales[0].has("crew_tint"))
	var first: Array = []
	for pass_i: int in 2:
		crew.from_dict(old.duplicate(true))
		var id := int(crew.bales[0].id)
		_stand(0.0)
		view.sync()
		var cube := view.cube_of(id)
		if pass_i == 0:
			first = _finish(cube._mat)
		assert_eq(_finish(cube._mat), first, "the same old save gives the same bale")
		_stand(SphereBales.FAR_M + 20.0)
		view.sync()
		assert_null(view.cube_of(id))
		_stand(0.0)
		view.sync()
		assert_eq(_finish(view.cube_of(id)._mat), first, "the body was built again")
	var rolled := view.cube_of(int(crew.bales[0].id))
	rolled.global_position = crew.surface.ground(_point(45.0))
	view.sync()
	assert_ne(crew.bales[0].cell, HOME)
	var moved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	assert_eq(moved.bales[0].get("crew_tint", ""), rolled.info.dominant)
	crew.from_dict(moved)
	view.sync()
	assert_eq(_finish(view.cube_of(int(crew.bales[0].id))._mat), first)
	assert_eq(crew.bales[0].value, 11.0)


func test_the_crew_load_keeps_its_grain_on_a_rebuilt_fork_without_a_manual_price() -> void:
	crew.bales.clear()
	var driver := crew.spawn("haulbug", 0, HOME, HOME)
	_add(0.0)
	crew.bales[0].dir = crew.unit_dir(driver)
	view.sync()
	var id := int(crew.bales[0].id)
	var marks := _finish(view.cube_of(id)._mat)
	driver.mode = "to_bale"
	driver.bale = id
	crew._arrive(driver)
	assert_eq(driver.carry, [11.0])
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	var loaded := crew.units[0]
	assert_false(loaded.has("manual_raw"))
	assert_eq(loaded.carry, [11.0])
	var holder := (loaded.bot as SphereBot).get_node("Cargo")
	var top := holder.get_child(0) as MeshInstance3D
	assert_eq(_finish(top.material_override as ShaderMaterial), marks)
	assert_eq(crew.cashed, 0.0)


func test_continue_allows_a_real_pickup_before_the_hauler_without_a_second_owner() -> void:
	_add(1.0)
	crew.bales[-1]["raw"] = 7.0
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	var record := crew.bales.back() as Dictionary
	var id := int(record.id)
	view.sync()
	assert_eq(view._cubes.size(), SLOTS)
	var nearby := player.pickup_target()
	assert_not_null(nearby)
	if nearby == null:
		return
	assert_eq(nearby, view.cube_of(id))
	var driver := crew.spawn("haulbug", 0, HOME, HOME)
	assert_true(crew._find_haul(driver, HOME))
	assert_eq(driver.bale, id)
	controls.interact = true
	player._handle_interact()
	assert_eq(player.carried.size(), 1)
	assert_eq(nearby.value.to_float(), 7.0)
	assert_eq(player.to_dict().carried.size(), 1)
	assert_eq(crew.to_dict().bales.size(), SLOTS, "saving before sync has only one owner")
	crew._arrive(driver)
	view.sync()
	assert_true(driver.carry.is_empty())
	assert_eq(crew.bales.size(), SLOTS)
	assert_eq(crew.cashed, 0.0)
	assert_false(nearby.is_queued_for_deletion())


func test_walking_to_a_new_pile_releases_only_distant_free_slots_and_never_rotates_idle_bales() -> void:
	view.sync()
	var first := view._cubes.duplicate()
	crew.bales[SLOTS - 1].claimed = "on the way"
	view.cube_of(SLOTS - 1).set_meta("reserved", true)
	view.cube_of(SLOTS - 2).linear_velocity = Vector3.RIGHT
	_add(39.0)
	_add(41.0)
	view.sync()
	assert_true(first == view._cubes, "a distant pile can remain records")
	_stand(40.0)
	view.sync()
	assert_eq(view._cubes.size(), SLOTS)
	for id: int in [SLOTS, SLOTS - 1, SLOTS - 2]:
		assert_eq(view.cube_of(id), first[id], "reserved or rolling bodies stay put")
	for id: int in [SLOTS + 1, SLOTS + 2]:
		assert_not_null(view.cube_of(id))
	assert_not_null(player.pickup_target())
	var stable := view._cubes.duplicate()
	for step: int in 20:
		view.sync()
	assert_true(stable == view._cubes, "same physical bales after twenty more updates")
	assert_eq(crew.to_dict().bales.size(), SLOTS + 2)
	var ids := crew.bales.map(func(b: Dictionary) -> int: return b.id)
	assert_eq(ids, range(1, SLOTS + 3), "the hauler queue remains ordered")


func test_return_shows_the_bale_before_the_driver_reaches_it(crowded: bool = use_parameters([false, true])) -> void:
	if not crowded:
		crew.bales.clear()
	_add(25.0)
	var id := int(crew.bales.back().id)
	var driver := crew.spawn("haulbug", 0, HOME, HOME)
	view.sync()
	assert_true(crew._find_haul(driver, HOME))
	assert_eq(driver.bale, id)
	# The worker still has a route, and the target stays on the street.
	_stand(SphereCrew.DEMOTE_M + 100.0)
	crew.tick(0.3)
	view.sync()
	assert_null(driver.bot)
	assert_null(view.cube_of(id))
	assert_true(driver.carry.is_empty())
	_stand(25.0)
	crew.tick(0.3)
	view.sync()
	assert_not_null(driver.bot)
	assert_eq(driver.bale, id)
	assert_eq(view._cubes.size(), SLOTS if crowded else 1)
	var target := view.cube_of(id)
	assert_not_null(target)
	if not target:
		return
	assert_same(player.pickup_target(), target, "the trip alone gives the driver no ownership")
	if crowded:
		controls.interact = true
		player._handle_interact()
		assert_eq(player.carried.size(), 1)
		view.sync()
		assert_eq(driver.bale, -1)
		assert_true(driver.carry.is_empty())
		assert_false(target.is_queued_for_deletion())
		assert_eq(crew.to_dict().bales.size(), SLOTS)
	else:
		for step: int in 300:
			(driver.bot as SphereBot).step(0.05)
			crew.tick(0.05)
			if not driver.carry.is_empty():
				break
		assert_true(target.is_queued_for_deletion())
		assert_true(crew.to_dict().bales.is_empty())
		assert_eq(driver.carry, [11.0])
		_stand(SphereCrew.DEMOTE_M + 100.0)
		view.sync()
		_stand(25.0)
		view.sync()
		assert_null(player.pickup_target(), "a bale now on the forks cannot respawn")
	assert_eq(crew.cashed, 0.0)


func test_settled_bales_on_the_same_street_leave_the_bale_at_lumis_feet_accessible() -> void:
	for i: int in SLOTS:
		var d := _point(14.0).rotated(crew.grid.centers[HOME], TAU * i / SLOTS)
		crew.bales[i].dir = d
		crew.bales[i].cell = crew.grid.cell_at(d)
	view.sync()
	_add(1.0)
	_add(-7.0)
	view.sync()
	assert_eq(view._cubes.size(), SLOTS)
	var target := view.cube_of(SLOTS + 1)
	assert_not_null(target)
	assert_same(player.pickup_target(), target)
	assert_eq(crew.to_dict().bales.size(), SLOTS + 2)
	var parked := view._cubes.duplicate()
	for frame: int in 40:
		view.sync()
	assert_true(parked == view._cubes, "a nearby crowd does not keep recycling settled bodies")
