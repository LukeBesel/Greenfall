extends GutTest
## O038 (docs/opus/O038.md): land and water ledgers when Lumi, the crew and the unloaded catch-up
## finish the same or neighbouring cells in one frame. Real SphereGrid/SphereCells/SphereField/
## SphereCrew; nothing stubbed. The full-game version is tools/opus/o038/probe.gd.
##
## Characterisation tests pass on base 6762a034 and pin the shipped defect (a lake Lumi empties is
## counted in field.cleaned_count; junk_hex_count drops lakes only on reload). The *_after_fix tests
## are pending on base and go green once the diff in the report is applied (SphereField.counts_hex).

const HOME := 100

var grid: SphereGrid
var terrain: SphereTerrain


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)


func _cells() -> SphereCells:
	return SphereCells.new(grid.cell_count())


## A lake next to HOME, plus its field (all land dirty, the lake full of floaters).
func _lake_world() -> Array:
	var cells := _cells()
	var lake: int = grid.neighbors(HOME)[0]
	cells.state[lake] = 5
	cells.junk[lake] = 1.0
	var field := SphereField.new(grid, terrain, cells, 7)
	return [cells, field, lake]


func _empty_by_hand(field: SphereField, c: int) -> int:
	var flips := 0
	for p: int in field.pieces_in(c):
		if field.piece_alive[p] == 1 and field.remove_piece(p):
			flips += 1
	return flips


func _reload(cells: SphereCells) -> SphereField:
	var c2 := _cells()
	assert_true(c2.apply_dict(cells.to_dict()))
	return SphereField.new(grid, terrain, c2, 7)


func _fixed(field: SphereField) -> bool:
	return field.has_method("counts_hex")


# --- characterisation of base 6762a034 -----------------------------------------------------------

func test_lumi_emptying_a_lake_counts_it_as_cleaned_land_on_base() -> void:
	var w := _lake_world()
	var cells: SphereCells = w[0]
	var field: SphereField = w[1]
	var lake: int = w[2]
	if _fixed(field):
		pass_test("fix applied: see the *_after_fix tests")
		return
	assert_gt(field.materialize(lake).size(), 0)
	var before := field.cleaned_count
	assert_eq(_empty_by_hand(field, lake), 1, "the last floater flips the lake (Lumi's collect_piece path)")
	SphereWork.write_cell(cells, field, lake, 0.0)  # OrbitPlanet.write_cell's effect on SphereCells
	assert_eq(field.cleaned_count - before, 1, "SHIPPED DEFECT: the lake is counted as a cleaned land hex")
	assert_eq(_reload(cells).cleaned_count, before, "a reload does not count it")


func test_crew_and_catch_up_lakes_already_stay_out_of_the_count() -> void:
	var w := _lake_world()
	var cells: SphereCells = w[0]
	var field: SphereField = w[1]
	var lake: int = w[2]
	field.materialize(lake)
	var before := field.cleaned_count
	SphereWork.take_units(cells, field, PackedInt32Array([lake]), SphereWork.UNITS_PER_WATER_CELL)
	assert_eq(field.hex_clean[lake], 1)
	assert_eq(field.cleaned_count, before)
	assert_eq(_reload(cells).cleaned_count, field.cleaned_count)


func test_junk_hex_count_drops_a_cleaned_lake_only_after_reload_on_base() -> void:
	var w := _lake_world()
	var cells: SphereCells = w[0]
	var field: SphereField = w[1]
	var lake: int = w[2]
	if _fixed(field):
		pass_test("fix applied")
		return
	var live := field.junk_hex_count
	SphereWork.write_cell(cells, field, lake, 0.0)
	assert_eq(field.junk_hex_count, live, "live: the cleaned lake stays in the denominator")
	assert_eq(_reload(cells).junk_hex_count, live - 1, "SHIPPED DEFECT: reload drops it (ratio jumps on Continue)")


# --- same-frame races that already reconcile (pass on base and after the fix) --------------------

func _crew(cells: SphereCells, field: SphereField) -> SphereCrew:
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, field, surface, SphereSwarm.new(surface))
	return crew


func test_lumi_then_crew_then_away_on_one_land_cell_count_and_signal_once() -> void:
	var cells := _cells()
	var field := SphereField.new(grid, terrain, cells, 7)
	var crew := _crew(cells, field)
	var c: int = grid.neighbors(HOME)[1]
	field.materialize(c)
	watch_signals(crew)
	var before := field.cleaned_count
	# One frame: Lumi takes the last piece, the crew writes the cell clean, the catch-up passes over it.
	assert_eq(_empty_by_hand(field, c), 1)
	SphereWork.write_cell(cells, field, c, 0.0)
	crew.work_cell(c, 0.0)
	SphereWork.take_units(cells, field, PackedInt32Array([c]), SphereWork.UNITS_PER_CELL)
	assert_eq(field.cleaned_count - before, 1)
	assert_signal_emit_count(crew, "cell_cleaned", 0, "Lumi's flip already paid; the crew must not")
	assert_eq(_reload(cells).cleaned_count, field.cleaned_count)


func test_crew_first_then_lumi_on_neighbours_each_counted_once() -> void:
	var cells := _cells()
	var field := SphereField.new(grid, terrain, cells, 7)
	var crew := _crew(cells, field)
	var a: int = grid.neighbors(HOME)[1]
	var b: int = grid.neighbors(HOME)[2]
	field.materialize(a)
	field.materialize(b)
	watch_signals(crew)
	var before := field.cleaned_count
	crew.work_cell(a, 0.0)          # the crew finishes a
	_empty_by_hand(field, a)        # Lumi's stale target in a: nothing alive, no flip
	_empty_by_hand(field, b)        # Lumi finishes b
	SphereWork.write_cell(cells, field, b, 0.0)
	crew.work_cell(b, 0.0)          # the crew's stale job on b
	SphereWork.take_units(cells, field, PackedInt32Array([a, b]), SphereWork.UNITS_PER_CELL * 2.0)
	assert_eq(field.cleaned_count - before, 2)
	assert_signal_emit_count(crew, "cell_cleaned", 1, "only a, which the crew finished")
	assert_eq(field.hex_left[a], 0.0)
	assert_eq(field.hex_left[b], 0.0)
	assert_eq(_reload(cells).cleaned_count, field.cleaned_count)


func test_unmade_neighbours_crew_and_away_same_frame() -> void:
	var cells := _cells()
	var field := SphereField.new(grid, terrain, cells, 7)
	var crew := _crew(cells, field)
	var far: int = 3000
	var nb: int = grid.neighbors(far)[0]
	watch_signals(crew)
	crew.work_cell(far, 0.3)
	var r := SphereWork.take_units(cells, field, PackedInt32Array([far, nb]), SphereWork.UNITS_PER_CELL * 0.8)
	crew.work_cell(far, 0.0)  # stale target: already clean
	assert_eq(int(r["cells"]), 1)
	assert_signal_emit_count(crew, "cell_cleaned", 0, "the away pass finished far; the crew found it clean")
	assert_almost_eq(cells.junk[nb], 0.5, 1e-5, "0.8 cell of work: 0.3 finishes far, 0.5 goes to nb")
	assert_almost_eq(field.hex_left[nb], cells.junk[nb], 1e-6)
	assert_eq(_reload(cells).cleaned_count, field.cleaned_count)


# --- after the fix -------------------------------------------------------------------------------

func test_lumi_emptying_a_lake_after_fix() -> void:
	var w := _lake_world()
	var cells: SphereCells = w[0]
	var field: SphereField = w[1]
	var lake: int = w[2]
	if not _fixed(field):
		pending("needs the O038 diff (SphereField.counts_hex)")
		return
	field.materialize(lake)
	var before := field.cleaned_count
	assert_eq(_empty_by_hand(field, lake), 1)
	SphereWork.write_cell(cells, field, lake, 0.0)
	assert_eq(field.hex_clean[lake], 1, "the lake is clean")
	assert_eq(field.cleaned_count, before, "but not a cleaned land hex")
	assert_eq(_reload(cells).cleaned_count, field.cleaned_count)


func test_bitten_lake_tyre_after_fix() -> void:
	var w := _lake_world()
	var cells: SphereCells = w[0]
	var field: SphereField = w[1]
	var lake: int = w[2]
	if not _fixed(field):
		pending("needs the O038 diff")
		return
	field.materialize(lake)
	var before := field.cleaned_count
	# Lumi's bite path (piece_bitten -> check_clean -> _flip_clean) to past 95%.
	for guard: int in 400:
		if field.hex_clean[lake] == 1:
			break
		for p: int in field.pieces_in(lake):
			if field.piece_alive[p] == 1:
				var v := field.bite(p)
				if field.is_whole_take(p, v):
					field.remove_piece(p)
				else:
					field.check_clean(lake)
				break
	assert_eq(field.hex_clean[lake], 1)
	assert_eq(field.cleaned_count, before)


func test_junk_hex_count_same_live_and_reloaded_after_fix() -> void:
	var w := _lake_world()
	var cells: SphereCells = w[0]
	var field: SphereField = w[1]
	var lake: int = w[2]
	if not _fixed(field):
		pending("needs the O038 diff")
		return
	var live := field.junk_hex_count
	SphereWork.write_cell(cells, field, lake, 0.0)
	assert_eq(field.junk_hex_count, live)
	assert_eq(_reload(cells).junk_hex_count, live, "lakes are never in the denominator")
