extends GutTest
## [junk2] A heavy piece is taken in bites (SphereField.bite). The junk view shows each one: the
## piece on the ground is drawn smaller with its base where it was, the pickup starts as a chunk
## off its top, the last take starts as what is left, and swept leftovers sink before they go.
## Only the drawing changes: the field's piece (place, volume ledger) is what bite() made it.

var _grid: SphereGrid
var _field: SphereField
var _view: SphereJunkView
var _cam: Camera3D
var _cells: PackedInt32Array


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	var terrain := SphereTerrain.new(_grid, 4471)
	_field = SphereField.new(_grid, terrain, SphereCells.new(_grid.cell_count()), 4471)
	var c0: int = _grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	_cells = _grid.cells_around(c0, 1)
	for c: int in _cells:
		_field.materialize(c)
	var centre: Vector3 = _field.hex_center(c0)
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.global_position = centre + centre.normalized() * 5.0
	_cam.current = true
	_view = SphereJunkView.new()
	add_child(_view)
	_view.setup(_field)
	_view.rebuild(_cells)
	_view.flush()


func after_all() -> void:
	_view.queue_free()
	_cam.queue_free()


## A near, alive piece heavy enough for several bites.
func _heavy_piece() -> int:
	for c: int in _cells:
		for pid: int in _field.pieces_in(c):
			if _field.piece_alive[pid] == 1 and _view._where[pid] == 1 and _view._worn[pid] == 0.0 \
					and _field.piece_vol[pid] > SphereField.FLAT_BITE_VOL * 3.0:
				return pid
	return -1


func _lowest(pid: int, xf: Transform3D) -> float:
	var up: Vector3 = xf.origin.normalized()
	var box: AABB = _view._g_mm[_view._grp[pid] * 2].mesh.get_aabb()
	var low: float = INF
	for c: int in 8:
		low = minf(low, (xf * box.get_endpoint(c)).dot(up))
	return low


func test_a_bite_shrinks_the_piece_and_a_chunk_flies() -> void:
	var pid: int = _heavy_piece()
	assert_gt(pid, -1, "the field has a piece worth several bites")
	if pid < 0:
		return
	var field_xf: Transform3D = _field.piece_xf[pid]
	var whole: Transform3D = _view.piece_transform(pid)
	var whole_len: float = whole.basis.x.length()
	var took: float = _field.bite(pid)
	assert_almost_eq(took, SphereField.FLAT_BITE_VOL, 0.001)
	assert_false(_field.is_whole_take(pid, took))
	# Patch asks for the pickup's start before the world hears of the bite: a chunk, off the top
	var chunk: Transform3D = _view.piece_transform(pid)
	assert_lt(chunk.basis.x.length(), whole_len * 0.8, "what flies is a chunk")
	assert_gt(chunk.basis.x.length(), whole_len * 0.35, "a chunk you can see")
	assert_gt(chunk.origin.length(), whole.origin.length() - 0.001, "it comes off the top, not out of the ground")
	_view.piece_bitten(pid)
	_view._jolts.clear()  # the settled size, without the dip
	var after: Transform3D = _view.piece_transform(pid)
	assert_lt(after.basis.x.length(), whole_len - 0.01, "the piece on the ground is smaller")
	assert_gt(after.basis.x.length(), whole_len * (1.0 - SphereJunkView.WEAR_SHRINK) - 0.001, "never under the smallest size")
	assert_almost_eq(_lowest(pid, after), _lowest(pid, whole), 0.002, "its base stays on the ground")
	assert_true(_field.piece_xf[pid].is_equal_approx(field_xf), "the field's piece is untouched")
	# every further bite is smaller again; the last take starts as what is left
	var last_len: float = after.basis.x.length()
	var guard: int = 0
	while guard < 40:
		guard += 1
		var v: float = _field.bite(pid)
		if _field.is_whole_take(pid, v):
			break
		_view.piece_bitten(pid)
		_view._jolts.clear()
		var now: float = _view.piece_transform(pid).basis.x.length()
		assert_lt(now, last_len, "smaller with every bite")
		last_len = now
	assert_lt(guard, 40, "the piece ends")
	assert_almost_eq(_view.piece_transform(pid).basis.x.length(), last_len, 0.0001, "the last take is the piece as drawn")


func test_the_dip_ends_at_the_settled_size() -> void:
	var pid: int = _heavy_piece()
	if pid < 0:
		pass_test("no second heavy piece in this ring")
		return
	_field.bite(pid)
	var was: bool = Settings.reduced_motion
	Settings.reduced_motion = false
	_view.piece_bitten(pid)
	Settings.reduced_motion = was
	assert_true(_view._jolts.has(pid), "a bite starts the dip")
	var dipped: float = _view._xf(pid).basis.x.length()
	_view._animate_pieces(SphereJunkView.JOLT_S * 0.5)
	assert_lt(_view._xf(pid).basis.x.length(), dipped + 0.0001, "mid dip it is at its smallest")
	_view._animate_pieces(SphereJunkView.JOLT_S)
	assert_false(_view._jolts.has(pid), "the dip ends")
	assert_gt(_view._xf(pid).basis.x.length(), dipped - 0.0001, "and the piece is back at its settled size")


func test_swept_leftovers_sink_then_go() -> void:
	var cell: int = _cells[0]
	var pids := PackedInt32Array()
	for pid: int in _field.pieces_in(cell):
		if _field.piece_alive[pid] == 1 and _view._where[pid] == 1 and pids.size() < 6:
			pids.append(pid)
	assert_gt(pids.size(), 1, "pieces to sweep")
	var was: bool = Settings.reduced_motion
	Settings.reduced_motion = false
	_view._on_swept(cell, pids)
	assert_eq(_view._sinks.size(), pids.size(), "each leftover starts to sink")
	assert_eq(_view._where[pids[0]], 1, "still drawn while it sinks")
	_view._animate_pieces(SphereJunkView.SINK_S * 0.5)
	assert_lt(_view._xf(pids[0]).basis.x.length(), _field.piece_xf[pids[0]].basis.x.length(), "the first is going down")
	for k: int in 12:
		_view._animate_pieces(0.1)
	assert_true(_view._sinks.is_empty(), "all gone after the spread and the sink")
	for pid: int in pids:
		assert_eq(_view._where[pid], 0, "no leftover stays drawn")
	# reduced motion: at once
	var more := PackedInt32Array()
	for pid: int in _field.pieces_in(cell):
		if _field.piece_alive[pid] == 1 and _view._where[pid] == 1 and more.size() < 3:
			more.append(pid)
	Settings.reduced_motion = true
	_view._on_swept(cell, more)
	Settings.reduced_motion = was
	assert_true(_view._sinks.is_empty())
	for pid: int in more:
		assert_eq(_view._where[pid], 0, "reduced motion hides them at once")
