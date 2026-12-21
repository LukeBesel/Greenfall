extends GutTest
## The air round Lumi follows the land round Lumi (planet/local_air.gd): a cleaned neighbourhood
## lifts part of the haze by itself, the dump keeps its haze, and the old planet-wide rule still
## holds where nothing near is clean.

var grid: SphereGrid
var cells: SphereCells


func before_all() -> void:
	grid = SphereGrid.for_hex_size(4, 10.0)


func before_each() -> void:
	cells = SphereCells.new(grid.cell_count())


func test_junk_all_round_is_zero() -> void:
	assert_eq(LocalAir.clean_share(grid, cells, grid.centers[40], 75.0), 0.0)


func test_all_clean_is_one() -> void:
	for c: int in grid.cells_within(grid.centers[40], 120.0):
		cells.set_junk(c, 0.0)
	assert_almost_eq(LocalAir.clean_share(grid, cells, grid.centers[40], 75.0), 1.0, 0.0001)


func test_near_cells_count_more_than_far_ones() -> void:
	var d: Vector3 = grid.centers[40]
	var near: PackedInt32Array = grid.cells_within(d, 25.0)
	for c: int in near:
		cells.set_junk(c, 0.0)
	var share: float = LocalAir.clean_share(grid, cells, d, 75.0)
	var by_count: float = float(near.size()) / grid.cells_within(d, 75.0).size()
	assert_gt(share, by_count, "the cells under Lumi weigh more than their number")
	assert_lt(share, 1.0)


func test_the_95_percent_rule_counts_as_clean() -> void:
	var d: Vector3 = grid.centers[40]
	for c: int in grid.cells_within(d, 120.0):
		cells.set_junk(c, SphereCells.CLEAN_LEFT * 0.9)  # the packed array holds 32-bit floats
	assert_almost_eq(LocalAir.clean_share(grid, cells, d, 75.0), 1.0, 0.0001)


func test_water_and_hub_ground_are_left_out() -> void:
	var d: Vector3 = grid.centers[40]
	var all: PackedInt32Array = grid.cells_within(d, 75.0)
	for i: int in all.size():
		if i % 2 == 0:
			cells.set_state(all[i], 5)
		elif i % 3 == 0:
			cells.set_flag(all[i], SphereCells.F_HUB)
	assert_eq(LocalAir.clean_share(grid, cells, d, 75.0), 0.0, "water and yards do not clear the air")
	for c: int in all:
		cells.set_state(c, 5)
	assert_eq(LocalAir.clean_share(grid, cells, d, 75.0), 0.0, "no land in reach: the planet's air")


func test_haze_target() -> void:
	assert_eq(LocalAir.haze_target(0.0, 0.0, 0.0, 0.0), 1.0, "Act 1 in the dump: full haze")
	assert_almost_eq(LocalAir.haze_target(0.0, 0.0, 0.0, 1.0), 1.0 - LocalAir.LOCAL_LIFT, 0.0001)
	assert_almost_eq(LocalAir.haze_target(0.05, 0.0, 0.0, 0.0), 0.6, 0.0001, "the planet-wide rule is unchanged")
	assert_almost_eq(LocalAir.haze_target(1.0, 9999.0, 1.0, 1.0), 0.15, 0.0001, "never below the clear floor")
	assert_gt(LocalAir.haze_target(0.0, 0.0, 0.0, 1.0), LocalAir.haze_target(0.06, 0.0, 0.0, 1.0),
		"a clean patch is clearer still once the planet is cleaner")
