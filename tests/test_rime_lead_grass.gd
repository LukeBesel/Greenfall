extends GutTest
## Rime's opened water keeps wild grass off itself: tufts stood in the lead (planet/planets/rime/
## rime_finish.gd grows_at, plants/cell_verdure.gd keep_ground).

const RimeHooks := preload("res://planet/planets/rime/hooks.gd")
const RimeFinish := preload("res://planet/planets/rime/rime_finish.gd")


func _verdure_on(grid: SphereGrid) -> CellVerdure:
	var v := CellVerdure.new()
	v.cells = SphereCells.new(grid.cell_count())
	v.grid = grid
	v.terrain = SphereTerrain.new(grid)
	autofree(v)
	return v


func test_no_grass_on_the_open_water_and_grass_beside_it() -> void:
	var world := Node3D.new()
	add_child_autofree(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var n: Node = RimeHooks.finish(world, {})
	assert_not_null(n)
	var path: PackedVector3Array = n.get("_path")
	var length: float = n.get("_len")
	assert_gt(path.size(), 10, "the lead has a line")
	for p: Vector3 in path:
		for side: float in [-1.0, 0.0, 1.0]:
			assert_false(n.call("grows_at", p + Vector3(side, 0, 0)), "water at %.0f m along" % p.z)
	for side: float in [-30.0, 30.0]:
		assert_true(n.call("grows_at", Vector3(side, 0, length * 0.5)), "the snow beside it")
	for z: float in [-9.0, length + 9.0]:
		assert_true(n.call("grows_at", Vector3(0, 0, z)), "past its ends")


func test_cells_by_kept_ground_choose_their_spots_again_and_far_ones_stay() -> void:
	var grid := SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	var v: CellVerdure = _verdure_on(grid)
	var here: int = 3
	var far: int = grid.cell_at(-grid.centers[here].normalized())
	for c: int in [here, far]:
		v._cache[c] = v._make_cache(c, true)
	assert_gt((v._cache[here]["xf"] as Array).size(), 0, "plants stood there before")
	var water := NoPlants.new()
	add_child_autofree(water)
	water.global_transform = Transform3D(SphereGrid.frame(grid.centers[here]), v.terrain.ground(grid.centers[here]))
	v.keep_ground(water, water.global_position, 5.0)
	v.keep_ground(water, water.global_position, 5.0)
	assert_eq(v._own_ground.size(), 1, "asked once, however often it says so")
	assert_false(v._cache.has(here), "chooses again")
	assert_true(v._cache.has(far), "left as it was")
	assert_eq((v._make_cache(here, true)["xf"] as Array).size(), 0, "nothing on the water")


func _add_plants(world: Node3D, grid: SphereGrid, ground: SphereTerrain) -> CellVerdure:
	var v := CellVerdure.new()
	world.add_child(v)  # slice_orbit adds the node before setting its name and cells
	v.set_process(false)
	v.name = "CellVerdure"
	v.cells = SphereCells.new(grid.cell_count())
	v.grid = grid
	v.terrain = ground
	return v


func test_restored_water_and_plants(order: String = use_parameters(["plants first", "water first", "water left"])) -> void:
	var world := Node3D.new()
	add_child_autofree(world)
	var grid := SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	var ground := SphereTerrain.new(grid)
	var here: int = 3
	var v: CellVerdure
	if order == "plants first":
		v = _add_plants(world, grid, ground)
		v._cache[here] = v._make_cache(here, true)
		assert_gt((v._cache[here]["xf"] as Array).size(), 0, "grass before the water")

	# A saved lead centred on this cell. JSON returns its numbers as floats.
	var b: Basis = SphereGrid.frame(grid.centers[here])
	var at: Vector3 = ground.ground(grid.centers[here]) - b.z * 17.0
	var path: Array = []
	for k: int in 35:
		path.append_array([0.0, 0.0, float(k)])
	var had: bool = GameState.flags.has(RimeFinish.SAVE_KEY)
	var old: Variant = GameState.flags.get(RimeFinish.SAVE_KEY)
	GameState.flags[RimeFinish.SAVE_KEY] = {"site": -1.0, "side": 1.0, "path": path,
		"xf": [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, at.x, at.y, at.z]}
	var water: Node = RimeFinish.restore(world)
	if had:
		GameState.flags[RimeFinish.SAVE_KEY] = old
	else:
		GameState.flags.erase(RimeFinish.SAVE_KEY)
	assert_not_null(water)
	if water == null:
		return
	water.call("_process", 0.51)
	assert_not_null(water.get_node_or_null("Lead"), "the saved water came back")
	if order == "water left":
		world.remove_child(water)
		autofree(water)
	if v == null:
		world.add_child(Node3D.new())  # an unrelated arrival must not end the wait
		v = _add_plants(world, grid, ground)
	else:
		assert_false(v._cache.has(here), "the old spots must be chosen again")
	if order == "water left":
		assert_true(v._own_ground.is_empty(), "detached water no longer reserves ground")
		return
	assert_eq(v._own_ground.size(), 1, "one patch of water")
	assert_eq((v._make_cache(here, true)["xf"] as Array).size(), 0, "nothing grows in the open water")
	var far: int = grid.cell_at(-grid.centers[here].normalized())
	assert_gt((v._make_cache(far, true)["xf"] as Array).size(), 0, "the far side stays green")
	assert_true(water.call("grows_at", Vector3(0, -2.0 * grid.radius_m, 17)), "same x and z, opposite hemisphere")
	var later := CellVerdure.new()
	world.add_child(later)
	later.set_process(false)
	assert_true(later._own_ground.is_empty(), "the wait ended with the first plants")


class NoPlants:
	extends Node3D
	func grows_at(p: Vector3) -> bool:
		return Vector2(p.x, p.z).length() > 60.0
