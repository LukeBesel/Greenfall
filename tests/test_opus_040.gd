extends GutTest
## O040 (docs/opus/O040.md): a cleaned cell must stay clean while the near ring lays it.
## SphereField lays one cell across frames (materialize_step, [v5load]); until it finishes, the
## cell reads materialized 0, so SphereWork.write_cell (the crews' writer), OrbitCrews.work_cell
## and SiteManager.grow take their "not made" branch: they write SphereCells and the ledger only.
## _mz_run then finishes from the junk it read at _mz_begin and lays the full cell on top.
## These tests drive the real SphereField / SphereCells / SphereWork.

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _setup() -> Array:
	var cells := SphereCells.new(_grid.cell_count())
	var f := SphereField.new(_grid, _terrain, cells, 4471)
	return [cells, f]


func _cell() -> int:
	return _grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())


func _live(f: SphereField, c: int) -> int:
	var n := 0
	for pid: int in f.pieces_in(c):
		n += f.piece_alive[pid]
	return n


## Starts laying c and stops part-way (a 1 us budget lays a handful of pieces per call).
func _half_lay(f: SphereField, c: int) -> void:
	assert_false(f.materialize_step(c, 1), "the cell is not laid in one tiny step")
	assert_eq(f.materialized[c], 0, "mid-lay the cell reads as not made")


## Control: a crew write before the lay starts leaves nothing to draw.
func test_clean_before_lay_lays_nothing() -> void:
	var c := _cell()
	var a := _setup()
	var cells: SphereCells = a[0]
	var f: SphereField = a[1]
	SphereWork.write_cell(cells, f, c, 0.0)
	f.materialize(c)
	assert_false(cells.is_dirty(c))
	assert_eq(_live(f, c), 0, "a clean cell lays no pieces")


## Characterises the shipped defect (passes on 6762a034): the crew's clean write mid-lay is
## overwritten by the lay; the survey says clean while 200 live pieces lie on the cell.
func test_shipped_clean_during_lay_lays_full_cell() -> void:
	var c := _cell()
	var a := _setup()
	var cells: SphereCells = a[0]
	var f: SphereField = a[1]
	if f.has_method("_lay_catch_up"):
		pass_test("patched build: covered by test_clean_during_lay_stays_clean")
		return
	_half_lay(f, c)
	SphereWork.write_cell(cells, f, c, 0.0)
	while not f.materialize_step(c, 1000):
		pass
	assert_false(cells.is_dirty(c), "the survey (planet %) calls it clean")
	assert_eq(f.hex_clean[c], 1, "the ledger's clean flag too")
	assert_gt(_live(f, c), 100, "yet the whole cell's junk lies there (visible, scoopable)")
	assert_almost_eq(f.removed_fraction(c), 0.0, 0.001, "and the ledger is back at full")


## The invariant: the cell a crew finished while it was being laid stays clean on the ground.
## Pending on 6762a034; goes green with the diff in docs/opus/O040.md (SphereField._lay_catch_up).
func test_clean_during_lay_stays_clean() -> void:
	var c := _cell()
	var a := _setup()
	var cells: SphereCells = a[0]
	var f: SphereField = a[1]
	if not f.has_method("_lay_catch_up"):
		pending("O040: SphereField._lay_catch_up not in this build (diff in docs/opus/O040.md)")
		return
	_half_lay(f, c)
	SphereWork.write_cell(cells, f, c, 0.0)
	assert_false(cells.is_dirty(c), "the survey calls it clean")
	while not f.materialize_step(c, 1000):
		pass
	assert_eq(f.materialized[c], 1)
	assert_eq(_live(f, c), 0, "no junk is laid on a cell the crews just finished")
	assert_almost_eq(f.removed_fraction(c), 1.0, 0.001, "the ledger agrees with the cells")


## Same for partial work: what the crew took must not come back (no junk regrowth).
func test_partial_work_during_lay_is_kept() -> void:
	var c := _cell()
	var a := _setup()
	var cells: SphereCells = a[0]
	var f: SphereField = a[1]
	if not f.has_method("_lay_catch_up"):
		pending("O040: SphereField._lay_catch_up not in this build (diff in docs/opus/O040.md)")
		return
	_half_lay(f, c)
	SphereWork.write_cell(cells, f, c, 0.4)
	assert_almost_eq(cells.junk[c], 0.4, 0.001)
	while not f.materialize_step(c, 1000):
		pass
	assert_almost_eq(1.0 - f.removed_fraction(c), 0.4, 0.02, "the laid ledger holds what the crew left")
	SphereWork.write_cell(cells, f, c, 0.3)  # the crew's next bite reads the ledger back
	assert_lt(cells.junk[c], 0.41, "junk never climbs back above what the crew left")
