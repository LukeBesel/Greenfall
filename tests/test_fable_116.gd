extends GutTest
## F116: the detector's straight-line reading against a walking-distance reading on the real
## Verdance ground (tools/fable/f116/compare.gd), and the prototype's own guarantees
## (systems/fable/f116/reach_clue.gd). The full run is tools/fable/f116/compare.tscn.

const Compare := preload("res://tools/fable/f116/compare.gd")
const ReachClue := preload("res://systems/fable/f116/reach_clue.gd")

var c: Compare


func before_all() -> void:
	c = Compare.new()
	c.build()


func after_all() -> void:
	c.free_all()
	c = null


func test_the_ground_is_the_one_the_game_builds() -> void:
	assert_true(bool(c.g.globe.stats.get("river_side_flipped", false)))
	assert_false(c.g.east(c.g.hubs[FarYard.rocket_base("verdance")]), "Garden Row on the home side")
	assert_gt(c.shore.size(), 300, "shore blocks within 700 m of the pad")
	assert_gt(c.parts_rolled, 1500)
	assert_almost_eq(c.range_at(0) * 1.25, c.range_at(1), 0.01, "each Detector Coil level adds a quarter")


## Measured bound, not a defect: on the real ground no reading the HUD calls out (50% or more)
## belongs to a part Lumi cannot walk to within that part's own signal reach.
func test_no_strong_reading_points_over_water_on_the_real_ground() -> void:
	for level: int in [0, 2, 4]:
		var r := c.run(level, 5)
		gut.p(Compare.line(r))
		assert_gt(int(r.reading), 300)
		assert_eq(int(r.false_hot), 0, "coil %d" % level)
		assert_lt(float(r.false_max), _strong(), "weak far-side readings stay under the call-out")
		assert_eq(int(r.only_far_side_strong), 0, "even with every reachable part dug out")


func _strong() -> float:
	return Compare.STRONG


func test_a_walking_reading_is_never_stronger_than_the_straight_one() -> void:
	var r := c.range_at(4)
	var checked := 0
	for k: int in range(0, c.shore.size(), 9):
		for pos: Vector3 in c.points(c.shore[k]):
			var game := c.clue.direct(pos, r)
			var mine := c.clue.reachable(pos, r)
			if int(game.part) < 0:
				assert_eq(int(mine.part), -1, "silence stays silence")
				continue
			checked += 1
			assert_lte(float(mine.strength), float(game.strength) + 0.0001)
			if int(mine.part) == int(game.part):
				assert_gte(float(mine.d), float(game.d) - 0.0001, "a walk is never shorter than the straight line")
	assert_gt(checked, 200)


func test_away_from_water_both_readings_agree() -> void:
	var grid := c.g.globe.grid
	var r := c.range_at(2)
	var checked := 0
	for cell: int in c.area:
		if checked >= 150:
			break
		var dry := true
		for n: int in grid.cells_around(cell, 5):
			if c.g.globe.cells.state[n] == ReachClue.WATER:
				dry = false
				break
		if not dry or c.g.globe.cells.state[cell] == ReachClue.WATER:
			continue
		var pos := c.g.globe.terrain.ground(grid.centers[cell])
		var game := c.clue.direct(pos, r)
		var mine := c.clue.reachable(pos, r)
		if int(game.part) < 0:
			continue
		checked += 1
		assert_eq(int(mine.part), int(game.part))
		assert_almost_eq(float(mine.strength), float(game.strength), 0.0001, "a dry straight line reads the same")
	assert_gt(checked, 100)


## Counterexample by construction: a channel one block wide. The game reads a strong signal
## across it; the walking reading is silent there and finds the part Lumi can reach.
func test_across_a_one_block_channel_the_game_reads_strong_and_the_walk_reads_none() -> void:
	var grid := c.g.globe.grid
	var cells := SphereCells.new(grid.cell_count())
	var field := SphereField.new(grid, c.g.globe.terrain, cells, 7)
	var clue := ReachClue.new(grid, cells, field)
	var a := c.g.home
	var m := grid.neighbors(a)[0]
	var b := -1
	var best := -INF
	for n: int in grid.neighbors(m):  # the block straight across m from a
		var d := grid.centers[n].dot((grid.centers[m] * 2.0 - grid.centers[a]).normalized())
		if n != a and d > best:
			best = d
			b = n
	for n: int in grid.cells_around(a, 6):
		if n != a and n != b:
			cells.set_state(n, ReachClue.WATER)
	var legendary := 4
	var far_side := c.g.globe.terrain.ground((grid.centers[b] * 0.6 + grid.centers[m] * 0.4).normalized())
	_plant(field, b, far_side, legendary)
	var pos := c.g.globe.terrain.ground((grid.centers[a] * 0.52 + grid.centers[m] * 0.48).normalized())
	assert_eq(grid.cell_at_exact(pos), a)
	var r := c.range_at(4)
	var game := clue.direct(pos, r)
	assert_eq(int(game.part), 0)
	assert_gte(float(game.strength), Compare.STRONG, "the game calls out a part over the water (%.1f m)" % float(game.d))
	var mine := clue.reachable(pos, r)
	assert_eq(int(mine.part), -1, "no walk reaches it: the detector stays quiet")
	# A second, weaker part on Lumi's own block wins once walking decides.
	var near := c.g.globe.terrain.ground((grid.centers[a] * 0.8 - grid.centers[m] * 0.2 + grid.centers[a] * 0.4).normalized())
	_plant(field, a, near, 0)
	mine = clue.reachable(pos, r)
	assert_eq(int(mine.part), 1, "the reachable part is the one to follow")
	assert_gt(float(mine.strength), 0.0)
	# With a bridge over the channel the far part is in reach again.
	clue.bridge[m] = true
	field.part_found[1] = 1
	mine = clue.reachable(pos, r)
	assert_eq(int(mine.part), 0)
	assert_gte(float(mine.d), float(game.d))


func _plant(field: SphereField, cell: int, pos: Vector3, rarity: int) -> void:
	var ids: PackedInt32Array = field._cell_parts.get(cell, PackedInt32Array())
	ids.append(field.part_pos.size())
	field.part_pos.append(pos)
	field.part_type.append(0)
	field.part_rarity.append(rarity)
	field.part_found.append(0)
	field._part_key.append(cell * 4 + ids.size() - 1)
	field._cell_parts[cell] = ids


func test_the_search_stays_small() -> void:
	var r := c.run(4, 12)
	assert_lt(int(r.max_expanded), 120, "blocks searched per reading at the longest range")
	gut.p("%.0f us a reading at coil 4" % (float(r.usec) / maxf(1.0, float(r.reading))))
