extends GutTest
## Trash piles (planet/orbit/trash_piles.gd, trash_pile_view.gd): what a hex holds never changes,
## heaps go down as they are cleaned, pieces roll off them, and nothing is left behind.

const N: int = 160
var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _field(small: bool = false) -> SphereField:
	var f := SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()), 4471)
	if small:
		for c: int in _cells():
			f.small_only[c] = true
	for c: int in _cells():
		f.materialize(c)
	return f


func _cells() -> PackedInt32Array:
	return _grid.cells_around(_grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized()), 14).slice(0, N)


func _heap(f: SphereField, size: String = "") -> TrashPiles.Pile:
	for p: TrashPiles.Pile in f.all_piles:
		if p.total > 20 and (size == "" or p.size == size):
			return p
	return null


func test_every_kind_and_size_turns_up_and_fits_its_hex() -> void:
	var f := _field()
	var kinds: Dictionary = {}
	var sizes: Dictionary = {}
	for p: TrashPiles.Pile in f.all_piles:
		kinds[p.kind] = true
		sizes[p.size] = true
		assert_lt(Vector2(p.shape.x, p.shape.y).length() + p.shape.z, f.hex_size, "inside its hex")
	assert_eq(kinds.size(), TrashPiles.data()["kinds"].size(), str(kinds.keys()))
	assert_eq(sizes.size(), 4, str(sizes.keys()))


func test_the_landing_yard_has_only_light_heaps() -> void:
	for p: TrashPiles.Pile in _field(true).all_piles:
		assert_true(bool(p.spec()["start"]), p.kind)
		assert_ne(p.size, "huge")


func test_piles_never_change_what_a_hex_holds() -> void:
	var f := _field()
	for c: int in _cells().slice(0, 40):
		var sum: float = 0.0
		for pid: int in f.pieces_in(c):
			sum += f.piece_vol[pid]
		if not f.pieces_in(c).is_empty():
			assert_almost_eq(sum, SphereField.FLAT_HEX_VOL, 0.1)
			assert_almost_eq(f.hex_left[c], SphereField.FLAT_HEX_VOL, 0.1)


func test_same_seed_same_heaps() -> void:
	var a := _field()
	var b := _field()
	assert_eq(a.hex_piles, b.hex_piles)
	assert_eq(a.piece_pos, b.piece_pos)


func test_a_heap_goes_down_with_its_pieces_and_ends_flat() -> void:
	var f := _field()
	var p: TrashPiles.Pile = _heap(f)
	var mid := Vector2(p.shape.x, p.shape.y)
	var last: float = TrashPiles.height_at(p, mid)
	assert_almost_eq(last, p.shape.w, 0.001)
	var mine: Array = f.pieces_in(p.cell).duplicate()
	mine = mine.filter(func(pid: int) -> bool: return f.pile_of(pid) == p)
	assert_eq(mine.size(), p.total)
	for pid: int in mine:
		f.piece_alive[pid] = 0
		f.resettle(p.cell)
		var h: float = TrashPiles.height_at(p, mid)
		assert_lt(h, last)
		last = h
	assert_eq(last, 0.0)


func test_taking_a_piece_lets_others_roll_down_inside_the_hex() -> void:
	var f := _field()
	var p: TrashPiles.Pile = _heap(f, "large")
	var up: Vector3 = f.hex_center(p.cell).normalized()
	var mid: Vector3 = f.pile_transform(p.cell, p.shape).origin
	var foot: int = -1
	for pid: int in f.pieces_in(p.cell):
		if f.pile_of(pid) == p and (foot < 0 or f.piece_pos[pid].dot(up) < f.piece_pos[foot].dot(up)):
			foot = pid
	var rolled: int = 0
	for pid: int in f.pieces_in(p.cell).duplicate():
		if f.pile_of(pid) != p or f.piece_alive[pid] == 0:
			continue
		var before: PackedVector3Array = PackedVector3Array(f.piece_pos)
		f.remove_piece(pid)
		f.resettle(p.cell)
		for q: int in f.loosen(pid, before[pid]):
			rolled += 1
			assert_eq(f.piece_alive[q], 1)
			assert_lt(f.cell_local(p.cell, f.piece_pos[q]).length(), f.hex_size)
			assert_gt(f.piece_pos[q].distance_to(before[q]), 0.05, "it moved")
		if rolled > 12:
			break
	assert_gt(rolled, 5, "pieces roll")
	assert_true(mid.is_finite())


func test_the_view_follows_a_heap_down_and_leaves_nothing() -> void:
	var f := _field()
	var p: TrashPiles.Pile = _heap(f, "medium")
	var view := TrashPileView.new()
	add_child_autofree(view)
	view.setup(f, 1)
	view.show_cell(p.cell, true)
	var full: int = view.fill_count()
	assert_gt(full, 10)
	view.set_near(p.cell, false)
	assert_eq(view.fill_count(), full, "the same heap from afar")
	for pid: int in f.pieces_in(p.cell).slice(0, 120):
		f.piece_alive[pid] = 0
	f.resettle(p.cell)
	view.refresh(p.cell)
	assert_lt(view.fill_count(), full, "padding goes with the pieces")
	for pid: int in f.pieces_in(p.cell):
		f.piece_alive[pid] = 0
	f.resettle(p.cell)
	view.refresh(p.cell)
	assert_eq(view.count(), 0)
	assert_eq(view.fill_count(), 0)
	view.show_cell(p.cell, true)
	view.drop_cell(p.cell)
	assert_eq(view.fill_count(), 0)


func test_instance_pool_keeps_handles_when_copies_go() -> void:
	var pool := InstancePool.new()
	add_child_autofree(pool)
	var g: int = pool.group("box", func() -> Mesh: return BoxMesh.new(), func() -> Mesh: return QuadMesh.new())
	var hs: Array[int] = []
	for i: int in 70:
		hs.append(pool.add(g, Transform3D(Basis(), Vector3(i, 0, 0))))
	pool.drop(hs[3])
	pool.drop(hs[69])
	pool.move(hs[40], Transform3D(Basis(), Vector3(400, 0, 0)))
	assert_eq(pool.live(), 68)
	assert_eq(pool._xf[hs[40]].origin.x, 400.0)
	assert_eq(pool._ids[g].size(), 68)
	assert_eq(pool._cast[g].visible_instance_count, 68, "every copy keeps its shadow")
	assert_eq(pool._cast[g].instance_count, pool._mm[g].instance_count)
	for h: int in [hs[0], hs[40], hs[68]]:
		assert_eq(pool._ids[g][pool._slot[h]], h, "slot and handle agree")
