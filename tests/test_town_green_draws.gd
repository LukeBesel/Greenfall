extends GutTest
## A town plant batch is hidden while it has never held a plant (it cost its draws all the same) and
## shows in the very frame the first one comes, growing or after a load.


## A town with one lawn spot and one tree spot on cell 3, and every plant batch it has in the game.
func _green(cells: SphereCells) -> TownGreen:
	var g := TownGreen.new()
	autofree(g)
	g.site = autofree(VerdanceSite.new())
	g.site.town_r = 60.0
	g.cells = cells
	g._build_meshes()
	var b := TownGreen.Block.new()
	b.p = PackedVector3Array([Vector3.ZERO, Vector3(4, 0, 0)])
	b.yaw = PackedFloat32Array([0.0, 0.0])
	b.rnd = PackedFloat32Array([0.4, 0.4])
	b.m = PackedFloat32Array([0.1, 0.1])
	b.lim = PackedFloat32Array([2.5, 2.5])
	b.cls = PackedByteArray([TownGreen.S_GRASS, TownGreen.S_TREE])
	b.vr = PackedByteArray([0, 0])
	b.cell = PackedInt32Array([3, 3])
	b.land = PackedInt32Array([3])
	b.woody = PackedInt32Array([1])
	b.sk = [-1, -1]
	b.sl = [0, 0]
	b.sz = [0.0, 0.0]
	b.zone = 0
	b.ready = true
	g._blocks.append(b)
	g._cell_refs[3] = PackedInt32Array([0, 1])
	return g


func _shown_kinds(g: TownGreen) -> int:
	var n: int = 0
	for k: Dictionary in g._kinds:
		var node: MultiMeshInstance3D = k["node"]
		assert_eq(node.visible, int(k["top"]) > 0, "%s shows as soon as it holds a plant" % k["name"])
		if node.visible:
			assert_gt(node.multimesh.visible_instance_count, 0)
			n += 1
	return n


func _dirty_cells() -> SphereCells:
	var cells := SphereCells.new(8)
	cells.set_junk(3, 1.0)
	return cells


func test_town_plants_show_the_moment_the_first_one_grows() -> void:
	var cells := _dirty_cells()
	var g := _green(cells)
	g._todo[0] = true
	g._drain(Time.get_ticks_usec() + 1000000)
	assert_eq(_shown_kinds(g), 0, "nothing grows on trash, so nothing is drawn")
	cells.set_junk(3, 0.0)
	cells.green[3] = 255
	g._dirty_cells[3] = true
	g._dirty_mean[0] = true
	g._means()
	g._drain(Time.get_ticks_usec() + 1000000)
	assert_eq(_shown_kinds(g), 2, "grass and a tree, in the call that wrote them")


func test_town_plants_show_after_a_load() -> void:
	var cells := _dirty_cells()
	cells.set_junk(3, 0.0)
	cells.state[3] = 4  # restored
	cells.level[3] = 5  # a save keeps the level; the green follows from it
	var saved: Dictionary = cells.to_dict()
	var back := SphereCells.new(8)
	assert_true(back.apply_dict(saved))
	assert_gt(back.level[3], 0)
	var g := _green(back)
	var b: TownGreen.Block = g._blocks[0]
	b.st = g._block_stage(b)
	g._todo[0] = true
	g._drain(Time.get_ticks_usec() + 1000000)
	assert_eq(_shown_kinds(g), 2)
