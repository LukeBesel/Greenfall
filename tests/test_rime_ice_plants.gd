extends GutTest
## A story chapter's sheet of ice on Rime keeps wild plants off itself (planet/planets/rime/tales/ice.gd
## grows_at). The chapter sweeps the ground, swept ground counts as clean and greens over: grass,
## bushes and pines grew up through the ice.

const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const HERE := 3
const R_M := 14.0

var grid: SphereGrid
var world: Node3D


class Tale:
	extends Node3D
	var terrain: SphereTerrain
	var world: Node
	var swept: Dictionary = {"Ice_test": true}  # its trash is gone already: not looked at here


func before_each() -> void:
	grid = SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	world = Node3D.new()
	add_child_autofree(world)


func _verdure() -> CellVerdure:
	var v := CellVerdure.new()
	v.name = "CellVerdure"
	v.cells = SphereCells.new(grid.cell_count())
	v.grid = grid
	v.terrain = SphereTerrain.new(grid)
	v.set_process(false)
	world.add_child(v)
	v.set_process(false)
	return v


func _lay(terrain: SphereTerrain) -> Node3D:
	var tale := Tale.new()
	tale.terrain = terrain
	tale.world = world
	add_child_autofree(tale)
	var ice: Node3D = Ice.new()
	ice.name = "Ice_test"
	tale.add_child(ice)
	ice.call("lay", tale, grid.centers[HERE].normalized(), R_M)
	return ice


func test_plants_that_stood_there_choose_again_and_none_stands_on_the_ice() -> void:
	var v: CellVerdure = _verdure()
	var far: int = grid.cell_at(-grid.centers[HERE].normalized())
	for c: int in [HERE, far]:
		v._cache[c] = v._make_cache(c, true)
	assert_gt((v._cache[HERE]["xf"] as Array).size(), 0, "plants stood there before the ice")
	var away: int = (v._cache[far]["xf"] as Array).size()
	var ice: Node3D = _lay(v.terrain)
	assert_false(v._cache.has(HERE), "the ground under the ice chooses again")
	assert_true(v._cache.has(far), "the far side of the planet stays as it was")
	assert_eq((v._make_cache(HERE, true)["xf"] as Array).size(), 0, "none in the middle of the ice")
	assert_eq((v._make_cache(far, true)["xf"] as Array).size(), away, "the ground opposite is not shut")
	var seen: int = 0
	for c: int in grid.neighbors(HERE):
		for xf: Transform3D in v._make_cache(c, true)["xf"]:
			seen += 1
			assert_gt((ice.call("on", xf.origin) as Vector2).length(), R_M + Ice.BANK_M, "beside the ice and its bank")
	gut.p("%d plants in the cells round the ice" % seen)


func test_an_ice_laid_before_the_planet_has_its_plants_asks_again() -> void:
	var ice: Node3D = _lay(SphereTerrain.new(grid))
	var v: CellVerdure = _verdure()
	assert_gt((v._make_cache(HERE, true)["xf"] as Array).size(), 0, "not told yet")
	ice.call("_clear_plants")
	assert_eq((v._make_cache(HERE, true)["xf"] as Array).size(), 0, "told")
