extends GutTest
## O148 (docs/opus/O148.md): the last pile on an island. The real save/Continue run is
## tools/opus/o148/isle_probe.gd (Rime: the ledgers, the cell's junk and its volume come back
## exactly). This pins what TargetReach says about a pile on an island big enough to "escape" on:
## reachable, though no walk from a base gets there (Hover Jets or the hover-sled needed).

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func test_island_pile_reads_reachable_on_foot() -> void:
	var cells := SphereCells.new(_grid.cell_count())
	for c: int in _grid.cell_count():
		cells.set_junk(c, 1.0)
	var mid: int = _grid.cell_at(Vector3(0.4, 0.6, -0.7).normalized())
	var island: PackedInt32Array = _grid.cells_around(mid, 3)
	for c: int in _grid.cells_around(mid, 7):
		if not island.has(c):
			cells.set_state(c, 5)  # a lake ring four cells wide round the island
	var f := SphereField.new(_grid, _terrain, cells, 4471)
	var tr := TargetReach.for_field(f)
	var edge: int = -1
	for c: int in island:
		for nb: int in _grid.neighbors(c):
			if not island.has(nb):
				edge = c
	assert_ne(edge, -1)
	var r: String = tr.reach(_grid.centers[edge] * _grid.radius_m)
	var outside: int = _grid.cells_around(mid, 9)[_grid.cells_around(mid, 9).size() - 1]
	print("[o148] unit: island of %d cells in a 4-cell lake ring; TargetReach at its edge = '%s'; mainland cell %d is %s" % [island.size(), r, outside, "land" if cells.state[outside] != 5 else "water"])
	assert_eq(r, "", "TargetReach only asks for 26 m of open ground, not a way to a base")
