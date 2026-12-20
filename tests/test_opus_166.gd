extends GutTest
## O166 (docs/opus/O166.md): a cell's junk must not depend on the order cells are made in.
## Two production SphereFields on the same small globe and seed make the same cells in opposite
## orders. Every cell slot must hold the same model, place, size and volume, before and after the
## keep-out / collider tidy (SphereField.relocate_blocked). On base 6762a034 the small_only swap
## (_tiny_model) and the tidy's new spots are seeded by the global piece id, so both tests fail;
## with the O166.md diff they pass.

const SEED: int = 16616


func _pair() -> Array:
	var g := SphereGrid.new()
	g.generate(4)
	g.radius_m = SphereGrid.radius_for(4, 10.0)
	var t := SphereTerrain.new(g, SEED)
	var cells := SphereCells.new(g.cell_count())
	return [SphereField.new(g, t, cells, SEED), SphereField.new(g, t, cells, SEED)]


func _cells() -> Array:
	var out: Array = []
	for c: int in range(0, 600, 5):
		out.append(c)
	return out


func _sig(f: SphereField, c: int) -> PackedStringArray:
	var out: PackedStringArray = []
	for pid: int in f.pieces_in(c):
		var p: Vector3 = f.piece_pos[pid]
		out.append("%s|%d,%d,%d|%d|%.4f|%d" % [f.piece_model[pid], roundi(p.x * 100), roundi(p.y * 100), roundi(p.z * 100), f.piece_size[pid], f.piece_vol[pid], f.piece_alive[pid]])
	return out


func _lay(f: SphereField, order: Array) -> void:
	for c: int in order:
		f.small_only[c] = true
	for c: int in order:
		f.materialize(c)


func _diff(a: SphereField, b: SphereField, cells: Array) -> int:
	var n: int = 0
	for c: int in cells:
		if _sig(a, c) != _sig(b, c):
			n += 1
	return n


func test_small_only_swap_ignores_load_order() -> void:
	var p: Array = _pair()
	var cs: Array = _cells()
	var rev: Array = cs.duplicate()
	rev.reverse()
	_lay(p[0], cs)
	_lay(p[1], rev)
	var pieces: int = 0
	for c: int in cs:
		pieces += (p[0] as SphereField).pieces_in(c).size()
	assert_gt(pieces, 1000)
	assert_eq(_diff(p[0], p[1], cs), 0, "same cell, same slot, same piece whichever cell was made first")


func test_tidy_spots_ignore_load_order() -> void:
	var p: Array = _pair()
	var cs: Array = _cells()
	var rev: Array = cs.duplicate()
	rev.reverse()
	var hidden := func(q: Vector3) -> bool:  # a fixed collider stand-in: 20% of 0.5 m squares
		var k: Vector3i = Vector3i((q / 0.5).floor())
		return absi(hash([k.x, k.y, k.z, 166])) % 5 == 0
	for i: int in 2:
		var f: SphereField = p[i]
		var order: Array = cs if i == 0 else rev
		for c: int in order:
			f.materialize(c)
		for c: int in order:
			f.relocate_blocked(c, hidden)
	var moved_any: bool = false
	for c: int in cs:
		moved_any = moved_any or (p[0] as SphereField).piece_embed.size() > 0
	assert_true(moved_any)
	assert_eq(_diff(p[0], p[1], cs), 0, "a piece moved off a collider lands on the same spot whichever cell was made first")
	for c: int in cs:
		assert_almost_eq((p[0] as SphereField).hex_total[c], (p[1] as SphereField).hex_total[c], 0.0001, "cell %d ledger total" % c)
