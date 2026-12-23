extends GutTest
## Lucas, 23 Dec 2026: "make sure you cant walk through trash. If you jump on it you can walk on
## it". Big loose junk gets a solid box where Lumi is: only big pieces, only loose ones (a heap has
## its own body), never more than JunkSolids.BODIES, and never one that appears on top of him.

const N: int = 40

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _cells() -> PackedInt32Array:
	return _grid.cells_around(_grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized()), 14).slice(0, N)


func _view() -> SphereJunkView:
	var f := SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()), 4471)
	for c: int in _cells():
		f.materialize(c)
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.solids.set_physics_process(false)
	view.setup(f)
	view._grow_pid_arrays()
	for c: int in _cells():
		var k: int = -1
		for pid: int in f.pieces_in(c):
			k += 1
			view._grp[pid] = view._group_for(f.piece_model[pid], f.piece_vol[pid], view._loose_look(pid, c * 4096 + k, 0.0))
			view._where[pid] = 1
	return view


func _big_loose(view: SphereJunkView) -> int:
	var f: SphereField = view.sfield
	for c: int in _cells():
		for pid: int in f.pieces_in(c):
			if f.piece_embed[pid] <= 0.0 and view.solids.big(view._grp[pid]).size.x > 0.0:
				return pid
	return -1


func test_big_loose_pieces_near_lumi_are_solid_and_small_ones_are_not() -> void:
	var view := _view()
	var f: SphereField = view.sfield
	var s: JunkSolids = view.solids
	var pid: int = _big_loose(view)
	assert_gt(pid, -1, "the field has a big loose piece")
	if pid < 0:
		return
	var up: Vector3 = f.piece_pos[pid].normalized()
	s.place(f.piece_pos[pid] + SphereGrid.frame(up).x * 2.5)
	assert_gt(s.count(), 0)
	assert_lte(s.count(), JunkSolids.BODIES)
	assert_true(pid in s._pid, "the piece beside him has a body")
	for k: int in JunkSolids.BODIES:
		var cs: CollisionShape3D = s._bodies[k].get_child(0)
		var p: int = s._pid[k]
		assert_eq(cs.disabled, p < 0)
		if p < 0:
			continue
		assert_eq(f.piece_alive[p], 1)
		assert_eq(f.piece_embed[p], 0.0, "a heap piece has the heap's body")
		assert_gt(s.big(view._grp[p]).size.x, 0.0, "only big ones")
		assert_lt(s._bodies[k].global_position.distance_to(view._xf(p).origin), 2.0, "the box is where the piece is drawn")
		var size: Vector3 = (cs.shape as BoxShape3D).size
		assert_gt(minf(size.x, minf(size.y, size.z)), 0.05)
		assert_eq(s._bodies[k].collision_layer, PhysLayers.MOUND | PhysLayers.PROP)


func test_a_body_goes_when_its_piece_is_picked_up_or_lumi_leaves() -> void:
	var view := _view()
	var f: SphereField = view.sfield
	var s: JunkSolids = view.solids
	var pid: int = _big_loose(view)
	if pid < 0:
		fail_test("no big loose piece")
		return
	var at: Vector3 = f.piece_pos[pid] + SphereGrid.frame(f.piece_pos[pid].normalized()).x * 2.5
	s.place(at)
	assert_true(pid in s._pid)
	f.remove_piece(pid)
	s.place(at)
	assert_false(pid in s._pid, "picked up: no body left behind")
	s.place(-at)
	assert_eq(s.count(), 0, "nothing solid where he is not")


func test_no_body_appears_on_top_of_lumi() -> void:
	var view := _view()
	var f: SphereField = view.sfield
	var s: JunkSolids = view.solids
	var pid: int = _big_loose(view)
	if pid < 0:
		fail_test("no big loose piece")
		return
	s.place(view._xf(pid) * s.big(view._grp[pid]).get_center())
	assert_false(pid in s._pid, "he stands in it (a landing, a load): solid only once he steps off")
