extends GutTest
## O150 (docs/opus/O150.md): a base's footprint joins the keep-out after Lumi has already cleaned
## part of a cell. Unit-scale version of tools/opus/o150/bury_probe.gd (--o150-midway=0.5): the
## half-cleaned cell keeps its credit, the pieces left under the new building are out of reach
## until swept, and the existing sweep (SphereField.relocate_blocked, what OrbitSites runs and
## O034's diff wires to site_built) frees the cell without undoing what was already removed.

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _world() -> Array:
	var cells := SphereCells.new(_grid.cell_count())
	for c: int in _grid.cell_count():
		cells.set_junk(c, 1.0)
	var f := SphereField.new(_grid, _terrain, cells, 4471)
	var ko := YardKeepOut.new()
	ko.radius = _grid.radius_m
	ko.xf_inv = Transform3D(Basis.IDENTITY, Vector3(1e6, 1e6, 1e6))
	f.keep_out = ko.blocks
	f.leftover_from = 0.8
	f.leftover_check = func(pid: int) -> bool: return not ko.in_building(f.piece_pos[pid].normalized())
	var c: int = _grid.cell_at(Vector3(0.4, 0.6, -0.7).normalized())
	f.materialize(c)
	return [f, ko, c]


## Lumi takes every other live piece (the probe's midway 0.5).
func _midway(f: SphereField, c: int) -> int:
	var k := 0
	var n := 0
	for pid: int in f.pieces_in(c):
		if f.piece_alive[pid] == 1:
			if k % 2 == 0:
				f.remove_piece(pid)
				n += 1
			k += 1
	return n


func _add_building(ko: YardKeepOut, c: int) -> void:
	var ctr: Vector3 = _grid.centers[c]
	var xf := Transform3D(SphereGrid.frame(ctr), _terrain.ground(ctr))
	ko.add_world("town1", [[xf, Rect2(-2.5, -2.5, 5.0, 5.0)]])


func _inside(f: SphereField, ko: YardKeepOut, c: int) -> int:
	var n := 0
	for pid: int in f.pieces_in(c):
		if f.piece_alive[pid] == 1 and ko.blocks(f.piece_pos[pid].normalized()):
			n += 1
	return n


func _take_reachable(f: SphereField, ko: YardKeepOut, c: int) -> void:
	for pid: int in f.pieces_in(c):
		if f.piece_alive[pid] == 1 and not ko.in_building(f.piece_pos[pid].normalized()):
			f.remove_piece(pid)


func test_building_over_half_cleaned_cell_strands_the_rest() -> void:
	var w := _world()
	var f: SphereField = w[0]
	var ko: YardKeepOut = w[1]
	var c: int = w[2]
	var taken := _midway(f, c)
	var mid := f.removed_fraction(c)
	assert_gt(taken, 0)
	assert_false(f.hex_clean[c] == 1, "half a cell is not clean")
	_add_building(ko, c)
	var inside := _inside(f, ko, c)
	assert_almost_eq(f.removed_fraction(c), mid, 1e-6, "a new footprint does not change the credit")
	_take_reachable(f, ko, c)
	var done: bool = f.hex_clean[c] == 1 or f.check_clean(c)
	print("[o150] unit: midway took %d (%.2f), %d live pieces inside the new footprint, Lumi takes the rest: %.2f clean %s" % [taken, mid, inside, f.removed_fraction(c), str(done)])
	assert_gt(inside, 0, "pieces left after midway cleaning lie inside the building")
	assert_false(done, "without a sweep the cell can never finish by hand")


func test_sweep_after_midway_keeps_credit_and_finishes() -> void:
	var w := _world()
	var f: SphereField = w[0]
	var ko: YardKeepOut = w[1]
	var c: int = w[2]
	_midway(f, c)
	var mid := f.removed_fraction(c)
	_add_building(ko, c)
	var r: Array = f.relocate_blocked(c)
	var after := f.removed_fraction(c)
	assert_eq(_inside(f, ko, c), 0, "moved off or dropped")
	assert_true(after >= mid - 1e-6, "the sweep never takes back credit (%.3f -> %.3f)" % [mid, after])
	assert_true(after <= 1.0 + 1e-6)
	_take_reachable(f, ko, c)
	var done: bool = f.hex_clean[c] == 1 or f.check_clean(c)
	print("[o150] unit: relocate moved %d dropped %d; credit %.3f -> %.3f; Lumi takes all: clean %s" % [(r[0] as PackedInt32Array).size(), (r[1] as PackedInt32Array).size(), mid, after, str(done)])
	assert_true(done)
