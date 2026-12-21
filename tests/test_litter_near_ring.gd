extends GutTest
## [junk2] The litter carpet lays the cells of the streamer's near ring. A ring that was set before
## the carpet finished loading its meshes must not be missed: it used to be (the set-up scanned for
## a cell flag nothing sets), and a rendered game with the new litter art then showed bare ground
## until Lumi crossed into another cell.


class Globe:
	extends Node
	var grid: SphereGrid
	var terrain: SphereTerrain
	var cells: SphereCells
	var field: SphereField
	var streamer: SphereStreamer


func test_a_ring_set_before_setup_is_laid() -> void:
	var g := Globe.new()
	g.grid = SphereGrid.for_hex_size(7, 10.0)
	g.terrain = SphereTerrain.new(g.grid, 4471)
	g.cells = SphereCells.new(g.grid.cell_count())
	g.field = SphereField.new(g.grid, g.terrain, g.cells, 4471)
	g.streamer = SphereStreamer.new()
	var c0: int = g.grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	var ring: PackedInt32Array = g.grid.cells_around(c0, 2)
	g.streamer._near = ring  # the ring as the streamer holds it once it has been laid
	add_child_autofree(g)
	var lit := SphereLitter.new()
	lit.set_process(false)  # only the set-up is under test: no worker job
	add_child_autofree(lit)
	await lit.setup_globe(g)
	assert_true(lit._ready_meshes, "meshes built")
	assert_eq(lit._near_now.size(), ring.size(), "every cell of the ring that already stood is known")
	assert_eq(lit._pending.size(), ring.size(), "and queued to be laid")
	# a later move of the ring still arrives
	var more: PackedInt32Array = g.grid.cells_around(c0, 3)
	var added := PackedInt32Array()
	for c: int in more:
		if not ring.has(c):
			added.append(c)
	g.streamer.near_changed.emit(added, PackedInt32Array([ring[0]]))
	assert_eq(lit._near_now.size(), more.size() - 1)
	assert_false(lit._pending.has(ring[0]), "a cell that left the ring is not laid")
	g.streamer.free()
