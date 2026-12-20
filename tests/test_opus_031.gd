extends GutTest
## O031 (docs/opus/O031.md): a counted land cell must hold something Lumi can clean.
## The real-game probe (tools/opus/o031/count_probe.gd) found Verdance cells wholly inside a
## building keep-out (hinterland and town outskirts footprints): SphereField lays none of their
## pieces, yet their ledger keeps all of its junk and SiteManager keeps counting them. Lumi has
## nothing to scoop, the 95% rule and the leftover rule both read removed_fraction 0, so only a
## crew's final numeric write ever clears them. These tests rebuild that on the real SphereField.

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _setup(cover: int) -> Array:
	var cells := SphereCells.new(_grid.cell_count())
	var f := SphereField.new(_grid, _terrain, cells, 4471)
	var cover_cell := cover
	# A keep-out that covers this one cell entirely, as a hinterland warehouse does.
	f.keep_out = func(d: Vector3) -> bool: return _grid.cell_at(d) == cover_cell
	return [cells, f]


func _cell() -> int:
	return _grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())


## Characterises the shipped behaviour (passes on 6762a034): the defect, step by step.
func test_wholly_covered_cell_lays_nothing_but_keeps_its_junk() -> void:
	var c := _cell()
	var a := _setup(c)
	var cells: SphereCells = a[0]
	var f: SphereField = a[1]
	assert_true(cells.is_dirty(c), "a fresh land cell counts as dirty")
	var laid: PackedInt32Array = f.materialize(c)
	if "empty_cell" in f:
		pass_test("patched build: covered by test_wholly_covered_cell_leaves_the_count")
		return
	assert_eq(laid.size(), 0, "every draw fell in the keep-out")
	assert_almost_eq(f.removed_fraction(c), 0.0, 0.0001, "the ledger still holds all of it")
	assert_false(f.check_clean(c), "neither the 95% rule nor the leftover rule can flip it")
	assert_eq(f.hex_clean[c], 0)
	assert_true(cells.is_dirty(c), "so it stays dirty for Lumi forever")
	# A crew's partial write bounces back to the empty ledger; only a final write clears it.
	SphereWork.write_cell(cells, f, c, 0.5)
	assert_almost_eq(cells.junk[c], 1.0, 0.0001, "partial crew work reads back the untouched ledger")
	SphereWork.write_cell(cells, f, c, 0.0)
	assert_false(cells.is_dirty(c), "the crew's last write is the only way out")


## The invariant (goes green once Codex applies the diff in docs/opus/O031.md): a dirty land cell
## that lays no piece leaves the planet % like other building ground (F_HUB), so nothing counted
## is out of every cleanup method's reach.
func test_wholly_covered_cell_leaves_the_count() -> void:
	var c := _cell()
	var a := _setup(c)
	var cells: SphereCells = a[0]
	var f: SphereField = a[1]
	if not ("empty_cell" in f):
		pending("O031: SphereField has no empty_cell hook yet (diff in docs/opus/O031.md)")
		return
	var hub := {}
	f.set("empty_cell", func(cell: int) -> void:
		hub[cell] = true
		cells.set_junk(cell, 0.0)
		cells.set_flag(cell, SphereCells.F_HUB)
		f.hex_left[cell] = 0.0
		f.hex_hub[cell] = 1
		f.hex_clean[cell] = 1)
	var before := cells.world_counts
	f.materialize(c)
	assert_true(hub.has(c), "the empty cell is reported once it is laid")
	assert_true(cells.has_flag(c, SphereCells.F_HUB), "it is building ground now")
	assert_eq(cells.world_counts.y, before.y - 1, "and no longer counted")


## Partly covered cells keep working: what can be laid is scaled to the whole ledger.
func test_partly_covered_cell_still_cleans_by_hand() -> void:
	var c := _cell()
	var cells := SphereCells.new(_grid.cell_count())
	var f := SphereField.new(_grid, _terrain, cells, 4471)
	var ctr := _grid.centers[c]
	var fr := SphereGrid.frame(ctr)
	f.keep_out = func(d: Vector3) -> bool:
		if _grid.cell_at(d) != c:
			return false
		var v := (d - ctr) * _grid.radius_m
		return v.dot(fr.x) > -2.0  # all but a 2 m sliver on one side
	var laid: PackedInt32Array = f.materialize(c)
	assert_gt(laid.size(), 0, "the sliver still gets pieces")
	for pid: int in laid:
		f.remove_piece(pid)
	f.check_clean(c)
	assert_eq(f.hex_clean[c], 1, "taking every laid piece finishes the cell")
