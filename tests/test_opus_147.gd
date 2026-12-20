extends GutTest
## O147 (docs/opus/O147.md): hand and crew completion counts across town streaming. The real-world
## rounds are tools/opus/o147/stream_probe.gd (every ledger agrees). This pins the one behaviour
## that moves the planet %: a cell turned into hub ground (SiteManager._clear_cell when a town's
## footprint first lands) leaves the count whether or not it was already cleaned, so work done
## there before the town was built stops counting.

func test_hub_ground_leaves_both_sides_of_the_count() -> void:
	var cells := SphereCells.new(4)
	for c: int in 4:
		cells.set_junk(c, 1.0)
	cells.set_junk(0, 0.0)  # cleaned before the town came
	cells.set_state(0, 1)
	var before: Vector2i = cells.world_counts
	# What SiteManager._clear_cell does to a footprint cell.
	cells.set_junk(0, 0.0)
	cells.set_state(0, 1)
	cells.set_flag(0, SphereCells.F_HUB)
	cells.set_junk(1, 0.0)
	cells.set_state(1, 1)
	cells.set_flag(1, SphereCells.F_HUB)
	var after: Vector2i = cells.world_counts
	print("[o147] unit: world_counts %s -> %s" % [str(before), str(after)])
	assert_eq(before, Vector2i(1, 4))
	assert_eq(after, Vector2i(0, 2), "the cleaned cell's credit goes with it; the dirty one just leaves")


func test_flags_survive_a_save_copy() -> void:
	var cells := SphereCells.new(4)
	for c: int in 4:
		cells.set_junk(c, 1.0)
	cells.set_flag(2, SphereCells.F_HUB)
	cells.set_junk(2, 0.0)
	cells.set_state(2, 1)
	var c2 := SphereCells.new(4)
	assert_true(c2.apply_dict(cells.to_dict()))
	assert_true(c2.has_flag(2, SphereCells.F_HUB))
	assert_eq(c2.world_counts, cells.world_counts)
