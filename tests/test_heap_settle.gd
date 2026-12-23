extends GutTest
## Lucas, 23 Dec 2026: "Trash piles look empty and floating trash. make sure thats not the case".
## The lead, same day: pieces of the first real stacks still hung in the air. So this measures what
## is DRAWN: every piece of every heap, as the mesh it is drawn with at the place it is drawn,
## against the drawn meshes and the ground under it. Nothing may hang more than GAP_M over what is
## under it: with the heap whole, and after a third and two thirds of its pieces are taken.

const N: int = 40
const GAP_M: float = 0.1
const FINE_M: float = 0.06  # the measuring grid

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
		view._shown_cells[c] = true
		view._band[c] = 2
		for pid: int in f.pieces_in(c):
			k += 1
			view._grp[pid] = view._group_for(f.piece_model[pid], f.piece_vol[pid], view._loose_look(pid, c * 4096 + k, 0.0))
			view._street_lift[pid] = 0.0
			view._append(pid, 1)
		view._settle_todo.append(c)
	view.settle_shown(true)
	return view


## Lowest and highest point of every live piece of heap `p` over each cell of a fine grid, from the
## triangles of the mesh it is drawn with: [bottoms, tops] (cell -> height over the ground), a pair
## per piece, in the order of p.pids (empty for one that is gone).
func _drawn(view: SphereJunkView, p: TrashPiles.Pile) -> Array:
	var f: SphereField = view.sfield
	var fi: Basis = SphereGrid.frame(f.grid.centers[p.cell]).inverse()
	var mid := Vector2(p.shape.x, p.shape.y)
	var out: Array = []
	for pid: int in p.pids:
		var bot: Dictionary = {}
		var top: Dictionary = {}
		out.append([bot, top])
		if f.piece_alive[pid] == 0 or f.piece_embed[pid] <= 0.0:
			continue
		var xf: Transform3D = view._xf(pid, true)
		var l: Vector2 = f.cell_local(p.cell, xf.origin) - mid
		var ground: float = f.piece_pos[pid].length() - f.piece_lift[pid] - f.piece_rest[pid]
		var b: Basis = fi * xf.basis
		var o := Vector3(l.x, xf.origin.length() - ground, l.y)
		var faces: PackedVector3Array = view._g_mm[view._grp[pid] * 2].mesh.get_faces()
		for t: int in faces.size() / 3:
			var a: Vector3 = o + b * faces[t * 3]
			var ab: Vector3 = o + b * faces[t * 3 + 1] - a
			var ac: Vector3 = o + b * faces[t * 3 + 2] - a
			var n: int = clampi(int(ceil(maxf(ab.length(), ac.length()) / (FINE_M * 0.7))), 1, 40)
			for i: int in n + 1:
				for j: int in n + 1 - i:
					var q: Vector3 = a + ab * (float(i) / n) + ac * (float(j) / n)
					var k := Vector2i(int(floor(q.x / FINE_M)), int(floor(q.z / FINE_M)))
					if not bot.has(k) or q.y < bot[k]:
						bot[k] = q.y
					if not top.has(k) or q.y > top[k]:
						top[k] = q.y
	return out


## The piece of the heap that hangs highest over what is under it, as text ("" when none hangs
## more than GAP_M). Under a piece is the ground and every other piece that begins lower there.
func _hanging(view: SphereJunkView, p: TrashPiles.Pile) -> String:
	var f: SphereField = view.sfield
	var drawn: Array = _drawn(view, p)
	var worst: float = 0.0
	var who: String = ""
	var hung: int = 0
	for i: int in drawn.size():
		var bot: Dictionary = drawn[i][0]
		if bot.is_empty():
			continue
		var gap: float = INF
		for k: Vector2i in bot:
			var mine: float = bot[k]
			var under: float = 0.0
			for j: int in drawn.size():
				if j == i or not (drawn[j][0] as Dictionary).has(k):
					continue
				# Lower there, or a thin thing it was put on and has sunk into (put down before it, and
				# the two overlap: never one that lies on top of it, which cannot hold it).
				if float(drawn[j][0][k]) < mine or (j < i and float(drawn[j][0][k]) < float(drawn[i][1][k]) and float(drawn[j][1][k]) > mine):
					under = maxf(under, float(drawn[j][1][k]))
			gap = minf(gap, maxf(mine - under, 0.0))
			if gap <= 0.0:
				break
		if gap > GAP_M:
			hung += 1
		if gap > worst:
			worst = gap
			who = "%s (look %s, pose %d, rest %.2f, at %s, shape cells %d)" % [f.piece_model[p.pids[i]], view._g_look[view._grp[p.pids[i]]], f.piece_pose[p.pids[i]], f.piece_rest[p.pids[i]], p.at[i], (p.shapes[i] as HeapSettle.Shape).cells.size() if p.shapes[i] != null else -1]
	return "" if worst <= GAP_M else "%d hang, the worst a %s %.2f m over what is under it (%s %s in cell %d)" % [hung, who, worst, p.kind, p.size, p.cell]


func _heaps(f: SphereField, most: int) -> Array[TrashPiles.Pile]:
	var out: Array[TrashPiles.Pile] = []
	var sizes: Dictionary = {}
	for p: TrashPiles.Pile in f.all_piles:  # some of every size and kind
		var key: String = p.kind + p.size
		if p.total >= 20 and int(sizes.get(key, 0)) < 1 and out.size() < most:
			sizes[key] = int(sizes.get(key, 0)) + 1
			out.append(p)
	return out


func test_no_piece_of_a_whole_heap_hangs_in_the_air() -> void:
	var view := _view()
	var heaps: Array[TrashPiles.Pile] = _heaps(view.sfield, 14)
	assert_gt(heaps.size(), 6)
	for p: TrashPiles.Pile in heaps:
		assert_true(p.exact, "stacked by what is drawn")
		assert_eq(_hanging(view, p), "")


func test_nothing_hangs_after_a_third_and_two_thirds_are_taken() -> void:
	var view := _view()
	var f: SphereField = view.sfield
	for p: TrashPiles.Pile in _heaps(f, 6):
		for step: int in 2:
			var take: int = int(p.total / 3.0)
			# From the bottom of the stack first (the first dropped): the hard case, all above must come down.
			for pid: int in (p.pids if step == 0 else f.pieces_in(p.cell)):
				if take > 0 and f.piece_alive[pid] == 1 and f.pile_of(pid) == p:
					f.remove_piece(pid)
					view.hide_piece(pid)
					view.refresh_hex(p.cell)
					take -= 1
			assert_eq(_hanging(view, p), "", "after %d thirds" % (step + 1))


func test_a_heap_spreads_and_stands_no_thin_tower() -> void:
	var view := _view()
	var f: SphereField = view.sfield
	var moved: int = 0
	for p: TrashPiles.Pile in f.all_piles:
		if p.total < 20:
			continue
		assert_true(p.spread)
		# A tower: a place where the heap stands over 0.9 m higher than it does anywhere half a
		# metre round it on at least six of eight sides.
		var n: int = p.n
		var step: float = p.half * 2.0 / n
		var r: int = int(round(0.5 / step))
		var towers: int = 0
		for z: int in range(r, n - r, 2):
			for x: int in range(r, n - r, 2):
				var h: float = p.heights[z * n + x]
				if h < 1.0:
					continue
				var low: int = 0
				for k: int in 8:
					var a: float = k * TAU / 8.0
					if p.heights[(z + int(round(sin(a) * r))) * n + x + int(round(cos(a) * r))] < h - 0.9:
						low += 1
				if low < 6:
					continue
				var l := Vector2((x + 0.5) * step - p.half, (z + 0.5) * step - p.half)
				for i: int in p.pids.size():  # one tall thing standing low is no tower: what is on top must lie high
					var sh: HeapSettle.Shape = p.shapes[i]
					if p.at[i].distance_to(l) < 0.5 and absf(f.piece_rest[p.pids[i]] + sh.base + sh.high - h) < 0.1 and f.piece_rest[p.pids[i]] > 0.6:
						towers += 1
						gut.p("tower %.2f m: %s rests %.2f m up" % [h, f.piece_model[p.pids[i]], f.piece_rest[p.pids[i]]])
						break
		assert_eq(towers, 0, "%s %s in cell %d" % [p.kind, p.size, p.cell])
		for i: int in p.pids.size():
			assert_lt(p.at[i].length(), p.shape.z + 0.01, "inside the ground kept for it")
			var l: Vector2 = f.cell_local(p.cell, f.piece_pos[p.pids[i]]) - Vector2(p.shape.x, p.shape.y)
			if l.distance_to(p.at[i]) > 0.02:
				moved += 1
	assert_eq(moved, 0, "every piece is where the heap says it lies")


## Lumi scooping without a pause: what lost its hold must be coming down all the while, not wait
## for him to stop (each pickup used to start the fall of all of them again).
func test_pieces_come_down_while_he_keeps_scooping() -> void:
	var was: bool = Settings.reduced_motion
	Settings.reduced_motion = false
	var view := _view()
	var f: SphereField = view.sfield
	var p: TrashPiles.Pile = _heaps(f, 1)[0]
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = f.hex_center(p.cell) * 1.001
	cam.make_current()
	var worst: float = 0.0
	var fell: int = 0
	var ids: PackedInt32Array = p.pids.duplicate()
	for k: int in mini(40, ids.size() - 5):  # from the bottom, eight a second, for five seconds
		f.remove_piece(ids[k])
		view.hide_piece(ids[k])
		view.refresh_hex(p.cell)
		fell = maxi(fell, view._rolls.size())
		for t: int in 8:
			view._animate_pieces(1.0 / 64.0)
		for pid: int in view._rolls:
			worst = maxf(worst, view._xf(pid).origin.length() - view._xf(pid, true).origin.length())
	assert_gt(fell, 3, "pieces came loose")
	assert_lt(worst, 0.6, "none is left behind in the air (%.2f m)" % worst)
	for t: int in 40:
		view._animate_pieces(1.0 / 64.0)
	assert_eq(view._rolls.size(), 0, "all down within 0.6 s")
	Settings.reduced_motion = was


func test_what_lies_on_a_bitten_piece_comes_down_with_it() -> void:
	var view := _view()
	var f: SphereField = view.sfield
	var p: TrashPiles.Pile = _heaps(f, 1)[0]
	var done: int = 0
	for pid: int in p.pids:
		if f.piece_vol[pid] > SphereField.FLAT_BITE_VOL * 2.6 and done < 6:
			f.bite(pid)
			f.bite(pid)
			view.piece_bitten(pid)
			view.refresh_hex(p.cell)
			done += 1
	if done == 0:
		pass_test("no piece of this heap takes two bites")
		return
	assert_eq(_hanging(view, p), "")


func _plain_view() -> SphereJunkView:
	var f := SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()), 4471)
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.solids.set_physics_process(false)
	view.setup(f)
	return view


## Behind the loading screen a worker sets a heap down before it is drawn; in play one does it
## after; flush() does it on the spot. A heap must lie the same whichever way it came.
func test_a_heap_lies_the_same_whichever_way_it_is_set_down() -> void:
	var cells: PackedInt32Array = _cells().slice(0, 16)
	var views: Array[SphereJunkView] = [_plain_view(), _plain_view(), _plain_view()]
	for c: int in cells:
		for v: SphereJunkView in views:
			v.sfield.materialize(c)
		views[0].settle_ahead(c)
	await views[0].rebuild_async(cells)
	views[1].rebuild(cells)
	views[1]._pump(1 << 30)
	var turns: int = 0
	while (not views[1]._settle_todo.is_empty() or not views[1]._settle_jobs.is_empty()) and turns < 2000:
		views[1].settle_shown()  # as _process does
		turns += 1
		OS.delay_msec(1)
	views[2].rebuild(cells)
	views[2].flush()
	assert_true(views[0]._ahead.is_empty(), "nothing is left waiting")
	var heaps: int = 0
	var off: int = 0
	for c: int in cells:
		for p: TrashPiles.Pile in views[2].sfield.piles_of(c):
			heaps += 1
			for v: SphereJunkView in views:
				for q: TrashPiles.Pile in v.sfield.piles_of(c):
					assert_true(q.spread and q.exact, "set down by its drawn shapes")
			for pid: int in p.pids:
				for v: SphereJunkView in [views[0], views[1]]:
					if v.sfield.piece_xf[pid].origin.distance_to(views[2].sfield.piece_xf[pid].origin) > 0.002:
						off += 1
	assert_gt(heaps, 5)
	assert_eq(off, 0, "pieces that lie elsewhere")


## The solid body is the shape of the heap as it is drawn, from the start, not only once a piece
## has been taken.
func test_a_heaps_body_fits_it_from_the_start() -> void:
	var cells: PackedInt32Array = _cells()
	var view: SphereJunkView = _plain_view()
	for c: int in cells:
		view.sfield.materialize(c)
		view.settle_ahead(c)
	await view.rebuild_async(cells)
	var seen: int = 0
	for c: int in cells:
		for s: TrashPileView.Shown in view.piles._cells.get(c, []):
			var want: PackedVector3Array = TrashPiles.hull(s.pile)
			var cs: CollisionShape3D = s.body.get_child(0)
			assert_eq(cs.disabled, want.is_empty())
			if want.is_empty():
				continue
			seen += 1
			var first: PackedVector3Array = (cs.shape as ConvexPolygonShape3D).points
			view.piles._stand(s, true)
			view.piles._stand(s, true)
			assert_eq((cs.shape as ConvexPolygonShape3D).points, first, "made again it is the same, not turned once more")
			var top: float = -INF
			for v: Vector3 in want:
				top = maxf(top, v.y)
			var got: float = -INF
			for v: Vector3 in (cs.shape as ConvexPolygonShape3D).points:
				got = maxf(got, v.y - s.tilt.x * v.x - s.tilt.y * v.z - 0.02)
			assert_almost_eq(got, top, 0.01)
	assert_gt(seen, 5)


## Pieces taken while a worker still sets their heap down: the rest comes to lie without them.
func test_pieces_taken_while_a_heap_is_set_down() -> void:
	var cells: PackedInt32Array = _cells().slice(0, 12)
	var view: SphereJunkView = _plain_view()
	for c: int in cells:
		view.sfield.materialize(c)
	view.rebuild(cells)
	view._pump(1 << 30)
	view.settle_shown(false, 64)
	var f: SphereField = view.sfield
	for c: int in cells:
		for p: TrashPiles.Pile in f.piles_of(c):
			for i: int in range(0, p.pids.size(), 3):
				f.piece_alive[p.pids[i]] = 0
	view.settle_shown(true)
	for c: int in cells:
		for p: TrashPiles.Pile in f.piles_of(c):
			var was := PackedFloat32Array()
			for pid: int in p.pids:
				was.append(f.piece_rest[pid])
			f.restack_cell(c)
			for i: int in p.pids.size():
				if f.piece_alive[p.pids[i]] == 1:
					assert_almost_eq(f.piece_rest[p.pids[i]], was[i], 0.006)


## The shapes of heaps out of sight are let go (they were kept for every heap Lumi had ever been
## near). One he comes back to lies as it did, and still comes down when a piece is taken.
func test_a_heap_out_of_sight_lets_its_shapes_go_and_lies_the_same_after() -> void:
	var cells: PackedInt32Array = _cells().slice(0, 12)
	var stays: SphereJunkView = _plain_view()
	var left: SphereJunkView = _plain_view()
	for v: SphereJunkView in [stays, left]:
		for c: int in cells:
			v.sfield.materialize(c)
		v.rebuild(cells)
		v.flush()
	left.rebuild(PackedInt32Array())
	left.flush()
	var kept: int = 0
	for c: int in cells:
		for p: TrashPiles.Pile in left.sfield.piles_of(c):
			kept += p.shapes.size()
	assert_eq(kept, 0, "shapes kept out of sight")
	left.rebuild(cells)
	left._pump(1 << 30)
	var frames: int = 0
	while not (left._settle_todo.is_empty() and left._settle_jobs.is_empty() and left._read_todo.is_empty()) and frames < 5000:
		left.settle_shown()  # as _process does
		left._read_shapes()
		frames += 1
	assert_between(frames, cells.size(), 4999, "read again over many frames")
	for c: int in cells:
		for p: TrashPiles.Pile in left.sfield.piles_of(c):
			assert_eq(p.shapes.size(), p.pids.size(), "before anything is taken")
	var seen: int = 0
	var off: int = 0
	for turn: int in 2:
		for c: int in cells:
			for k: int in stays.sfield.piles_of(c).size():
				var p: TrashPiles.Pile = stays.sfield.piles_of(c)[k]
				for pid: int in p.pids:
					if stays.sfield.piece_alive[pid] == 0:
						continue
					seen += 1
					var apart: float = stays.sfield.piece_xf[pid].origin.distance_to(left.sfield.piece_xf[pid].origin)
					if apart > (0.002 if turn == 0 else 0.02):  # read again from where it lies: up to a map cell's edge other
						off += 1
			if turn == 0:
				for v: SphereJunkView in [stays, left]:
					for p: TrashPiles.Pile in v.sfield.piles_of(c):
						for i: int in range(0, p.pids.size(), 3):
							v.sfield.remove_piece(p.pids[i])
					for pid: int in v.sfield.resettle(c):
						v._set_xf(pid)
	assert_gt(seen, 200)
	assert_eq(off, 0, "pieces that lie elsewhere")


## into_cell() leaves the grid out for a spot well inside: the answer must be the grid's.
func test_a_spot_well_inside_a_cell_is_its_own() -> void:
	var f := SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()), 4471)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for c: int in _cells():
		var ctr: Vector3 = _grid.centers[c]
		var b: Basis = SphereGrid.frame(ctr)
		for k: int in 40:
			var a: float = rng.randf() * TAU
			var r: float = f._inner_m(c) * rng.randf()
			assert_eq(_grid.cell_at_exact((ctr + (b.x * cos(a) + b.z * sin(a)) * (r / _grid.radius_m)).normalized()), c)
