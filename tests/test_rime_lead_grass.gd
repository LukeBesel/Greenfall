extends GutTest
## Rime's opened water keeps wild grass off itself: tufts stood in the lead (planet/planets/rime/
## rime_finish.gd grows_at, plants/cell_verdure.gd keep_ground).

const RimeHooks := preload("res://planet/planets/rime/hooks.gd")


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


class NoPlants:
	extends Node3D
	func grows_at(p: Vector3) -> bool:
		return Vector2(p.x, p.z).length() > 60.0
