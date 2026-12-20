extends GutTest
## O167 (docs/opus/O167.md): a cell changed next to its neighbour, then revisited from the save.
## Production SphereField on a small globe: Lumi takes the pieces on one edge of cell A, a crew
## reduces cell C (reduce_to), the cells' fractions are written (as OrbitPlanet.write_cell does) and
## the field's save record (to_dict) goes through JSON into a fresh field (apply_dict), which makes
## the cells again. The pieces left must be the same ones; the cleared edge must stay clear. On base
## 6762a034 both fail (the revisit lays the first slots of a shorter draw); with the diff they pass.

const SEED: int = 16716


func _globe() -> Array:
	var g := SphereGrid.new()
	g.generate(4)
	g.radius_m = SphereGrid.radius_for(4, 10.0)
	var t := SphereTerrain.new(g, SEED)
	var cells := SphereCells.new(g.cell_count())
	return [g, t, cells]


func _ids(f: SphereField, c: int) -> Array:
	var out: Array = []
	for pid: int in f.pieces_in(c):
		if f.piece_alive[pid] == 1:
			var p: Vector3 = f.piece_pos[pid].normalized() * f.grid.radius_m
			out.append("%s|%d,%d,%d" % [f.piece_model[pid], roundi(p.x * 20), roundi(p.y * 20), roundi(p.z * 20)])
	out.sort()
	return out


func _land(f: SphereField, from: int) -> int:
	for c: int in range(from, f.hex_hub.size()):
		if f.hex_hub[c] == 0 and not f.is_water(c):
			return c
	return -1


func _revisit(gl: Array, f: SphereField) -> SphereField:
	var f2 := SphereField.new(gl[0], gl[1], gl[2], SEED)
	f2.apply_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
	return f2


func _write(f: SphereField, c: int) -> void:
	(f.cells as SphereCells).set_junk(c, 1.0 - f.removed_fraction(c))


func test_lumi_edge_stays_clear_after_a_revisit() -> void:
	var gl: Array = _globe()
	var f := SphereField.new(gl[0], gl[1], gl[2], SEED)
	var a: int = _land(f, 40)
	var b: int = (gl[0] as SphereGrid).neighbors(a)[0]
	f.materialize(a)
	var ca: Vector3 = f.grid.centers[a]
	var cb: Vector3 = f.grid.centers[b]
	var pids: Array = Array(f.pieces_in(a))
	pids.sort_custom(func(p: int, q: int) -> bool: return (f.piece_pos[p].normalized() - ca).dot(cb - ca) > (f.piece_pos[q].normalized() - ca).dot(cb - ca))
	for pid: int in pids:
		if f.removed_fraction(a) >= 0.4:
			break
		f.remove_piece(pid)
	_write(f, a)
	var before: Array = _ids(f, a)
	var f2 := _revisit(gl, f)
	f2.materialize(a)
	assert_gt(before.size(), 50)
	assert_eq(_ids(f2, a), before, "the pieces Lumi left on cell %d are the ones there after a revisit" % a)
	assert_almost_eq(f2.removed_fraction(a), f.removed_fraction(a), 0.001)


func test_crew_part_cleared_cell_keeps_its_pieces_after_a_revisit() -> void:
	var gl: Array = _globe()
	var f := SphereField.new(gl[0], gl[1], gl[2], SEED)
	var c: int = _land(f, 90)
	f.materialize(c)
	f.reduce_to(c, 0.6)
	_write(f, c)
	var before: Array = _ids(f, c)
	var f2 := _revisit(gl, f)
	f2.materialize(c)
	assert_eq(_ids(f2, c), before, "a crew's part-cleared cell %d lays the same pieces on a revisit" % c)
