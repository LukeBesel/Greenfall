extends GutTest
## Trash piles (planet/orbit/trash_piles.gd, trash_pile_view.gd): what a hex holds never changes,
## a heap is its own pieces stacked on each other, nothing hangs in the air or is hidden, what
## lay on a piece comes down when it goes, and nothing is left behind.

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


func _mine(f: SphereField, p: TrashPiles.Pile) -> Array:
	return Array(p.pids).filter(func(pid: int) -> bool: return f.piece_alive[pid] == 1 and f.piece_embed[pid] > 0.0)


## Every piece of the heap lies on the ground or on a piece under it: "" or what hangs.
func _hangs(f: SphereField, p: TrashPiles.Pile) -> String:
	for i: int in p.pids.size():
		var pid: int = p.pids[i]
		if f.piece_alive[pid] == 0 or f.piece_embed[pid] <= 0.0 or f.piece_rest[pid] <= 0.0:
			continue
		var held: bool = false
		for j: int in i:
			var q: int = p.pids[j]
			if f.piece_alive[q] == 1 and f.piece_embed[q] > 0.0 and p.at[i].distance_to(p.at[j]) < maxf(p.foot[i], 0.2) + maxf(p.foot[j], 0.15) \
					and f.piece_rest[q] + p.thick[j] * TrashPiles.PRESS >= f.piece_rest[pid] - 0.002:
				held = true
				break
		if not held:
			return "%s %.2f m up with nothing under it" % [f.piece_model[pid], f.piece_rest[pid]]
	return ""


func test_a_heap_is_its_own_pieces_stacked_on_each_other() -> void:
	var f := _field()
	var high: int = 0
	for p: TrashPiles.Pile in f.all_piles:
		if p.total < 20:
			continue
		assert_eq(p.pids.size(), p.total, "every piece of it is stacked")
		assert_eq(_hangs(f, p), "")
		assert_lt(p.reach, p.shape.z + 0.01, "inside the ground kept for it")
		assert_gt(p.top, 0.3, "%s %s of %d stands up" % [p.kind, p.size, p.total])
		assert_almost_eq(TrashPiles.height_at(p, Vector2(p.shape.x, p.shape.y) + p.at[0]), f.piece_rest[p.pids[0]] + p.thick[0] * TrashPiles.PRESS, 2.5, "the map is the stack")
		high += 1 if p.top > 1.0 else 0
		var up: Vector3 = f.hex_center(p.cell).normalized()
		for i: int in p.pids.size():
			var pid: int = p.pids[i]
			var want: float = f.terrain.ground(f.piece_pos[pid].normalized()).length() + f.piece_lift[pid] + f.piece_rest[pid]
			assert_almost_eq(f.piece_pos[pid].length(), want, 0.002, "on the ground under it plus the stack")
	assert_gt(high, 5, "heaps over a metre")


func test_no_loose_piece_lies_hidden_under_a_heap() -> void:
	var f := _field()
	var under: int = 0
	var seen: int = 0
	for p: TrashPiles.Pile in f.all_piles:
		var mid := Vector2(p.shape.x, p.shape.y)
		for pid: int in f.pieces_in(p.cell):
			if f.piece_embed[pid] <= 0.0:
				seen += 1
				if TrashPiles.height_at(p, f.cell_local(p.cell, f.piece_pos[pid])) > 0.25 and f.cell_local(p.cell, f.piece_pos[pid]).distance_to(mid) < p.reach * 0.7:
					under += 1
	assert_gt(seen, 1000)
	assert_lt(float(under) / seen, 0.002, "%d of %d" % [under, seen])


func test_a_heap_goes_down_with_its_pieces_and_ends_flat() -> void:
	var f := _field()
	var p: TrashPiles.Pile = _heap(f)
	var before: PackedFloat32Array = p.heights.duplicate()
	assert_gt(p.top, 0.3)
	for pid: int in _mine(f, p):
		f.remove_piece(pid)
		f.resettle(p.cell)
		for k: int in p.heights.size():
			if p.heights[k] > before[k] + 0.001:
				fail_test("a heap never rises where a piece went")
				return
		before = p.heights.duplicate()
	assert_eq(p.top, 0.0)
	assert_eq(TrashPiles.hull(p).size(), 0, "nothing solid left")


func test_taking_a_piece_lets_what_lay_on_it_come_down() -> void:
	var f := _field()
	var p: TrashPiles.Pile = _heap(f, "large")
	var fell: int = 0
	for i: int in 40:  # from the bottom: the pieces dropped first
		var pid: int = p.pids[i]
		if f.piece_alive[pid] == 0:
			continue
		var before: PackedVector3Array = PackedVector3Array(f.piece_pos)
		f.remove_piece(pid)
		for q: int in f.loosen(pid):
			fell += 1
			assert_eq(f.piece_alive[q], 1)
			assert_lt(f.piece_pos[q].length(), before[q].length() + 0.001, "down, never up")
			assert_lt(f.piece_pos[q].normalized().distance_to(before[q].normalized()) * f.grid.radius_m, 0.01, "straight down")
		assert_eq(_hangs(f, p), "", "after piece %d went" % i)
		assert_eq(f.resettle(p.cell).size(), 0, "settled already")
	assert_gt(fell, 10, "pieces come down")


func test_pieces_taken_out_of_sight_are_settled_when_asked() -> void:
	var f := _field()
	var p: TrashPiles.Pile = _heap(f, "medium")
	for i: int in 10:
		f.remove_piece(p.pids[i])
	assert_true(f.piles_dirty(p.cell))
	assert_gt(f.resettle(p.cell).size(), 0)
	assert_false(f.piles_dirty(p.cell))
	assert_eq(_hangs(f, p), "")


func test_a_heaps_solid_body_can_be_climbed() -> void:
	# One hop reaches 0.85 m, and he walks up 42 degrees.
	var f: SphereField = _field()
	var seen: int = 0
	for p: TrashPiles.Pile in f.all_piles:
		var body: PackedVector3Array = TrashPiles.hull(p)
		if body.is_empty():
			continue
		seen += 1
		var foot: float = 0.0
		for v: Vector3 in body:
			foot = maxf(foot, Vector2(v.x, v.z).length())
		for v: Vector3 in body:
			var far_in: float = foot - Vector2(v.x, v.z).length()
			if v.y > 0.51 + far_in * tan(deg_to_rad(36.5)):
				fail_test("cell %d: %.2f m high %.2f m in from its edge" % [p.cell, v.y, far_in])
				return
	assert_gt(seen, 10, "heaps measured")


func test_the_view_adds_no_padding_and_its_body_goes_with_the_heap() -> void:
	var f := _field()
	var p: TrashPiles.Pile = _heap(f, "medium")
	p.kind = "bags"  # no wreck
	var view := TrashPileView.new()
	add_child_autofree(view)
	view.setup(f, 1)
	view.show_cell(p.cell, true)
	assert_eq(view.fill_count(), 0, "a heap is only its pieces")
	var s: TrashPileView.Shown = null
	for it: TrashPileView.Shown in view._cells[p.cell]:
		if it.pile == p:
			s = it
	var shape: CollisionShape3D = s.body.get_child(0)
	assert_false(shape.disabled, "solid")
	var tall: float = 0.0
	for v: Vector3 in (shape.shape as ConvexPolygonShape3D).points:
		tall = maxf(tall, v.y)
	assert_almost_eq(tall, p.top, 0.45, "as high as the stack")
	for pid: int in _mine(f, p).slice(0, p.total - 3):
		f.remove_piece(pid)
	f.resettle(p.cell)
	view.refresh(p.cell)
	var low: float = 0.0
	for v: Vector3 in (shape.shape as ConvexPolygonShape3D).points:
		low = maxf(low, v.y)
	assert_true(shape.disabled or low < tall, "the body comes down with it")
	for pid: int in f.pieces_in(p.cell):
		if f.piece_alive[pid] == 1:
			f.remove_piece(pid)
	f.resettle(p.cell)
	view.refresh(p.cell)
	assert_eq(view.count(), 0)
	view.show_cell(p.cell, true)
	view.drop_cell(p.cell)
	assert_eq(view.fill_count(), 0)


func test_a_barrel_landmark_wears_a_litter_drum() -> void:
	var f := _field()
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.setup(f)
	var seen: Dictionary = {}
	for cell: int in 40:
		var root: Node3D = view._build_landmark({"model": "Barrel_01", "hex": cell, "basis": SphereGrid.frame(_grid.centers[cell]), "pos": _terrain.ground(_grid.centers[cell])})
		var mesh: Mesh = (root.get_child(0) as MeshInstance3D).mesh
		seen[mesh] = true
		assert_true((root.get_child(0) as MeshInstance3D).material_override is ShaderMaterial)
		assert_not_null(root.get_node_or_null("PropBody"), "still solid")
	assert_eq(seen.size(), 3, "all three drums")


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


## A car stands at the foot of a wide scrap heap: solid, on the ground the heap keeps free, where it
## was until the heap is gone, and never in the way of the heap's own pieces.
func test_a_wreck_stands_solid_at_the_foot_of_a_wide_heap() -> void:
	var f := _field()
	var view := TrashPileView.new()
	add_child_autofree(view)
	view.setup(f, 2)
	var seen: Dictionary = {}
	var reach: float = Economy.base_stat("scoop_reach") + Patch.SCOOP_AHEAD
	for heap: TrashPiles.Pile in f.all_piles.duplicate():
		if heap.shape.z < 3.3 or heap.total == 0:
			continue
		heap.kind = "scrap"
		view.show_cell(heap.cell, true)
		for s: TrashPileView.Shown in view._cells[heap.cell]:
			var body: StaticBody3D = s.root.get_node_or_null("WreckBody")
			if s.pile != heap or body == null:
				continue
			var car: TrashPileView.Fill = s.fill.back()
			assert_true(car.wreck)
			seen[car.look] = true
			var box: AABB = JunkLooks.look_aabb(car.look, car.model)
			for k: int in 4:
				var foot: Vector3 = car.place * Vector3(box.position.x + box.size.x * (k % 2), box.position.y, box.position.z + box.size.z * float(k > 1))
				assert_lt(f.grid.great_circle_m(foot.normalized(), s.root.global_position.normalized()), heap.shape.z * 1.1, "inside the heap's own ground")
				assert_lt(absf(foot.length() - f.terrain.ground(foot.normalized()).length()), 0.3, "a corner on the ground")
			for pid: int in f.pieces_in(heap.cell):
				var at: Vector3 = car.place.affine_inverse() * f.piece_pos[pid]
				if f.pile_of(pid) == heap and box.has_point(at):
					var edge: float = minf(box.size.x * 0.5 - absf(at.x - box.get_center().x), box.size.z * 0.5 - absf(at.z - box.get_center().z))
					assert_lt(edge + Patch.BODY_R, reach, "a piece inside the car is in reach from beside it")
			var stood: Transform3D = car.place
			heap.left = 0.3
			view.refresh(heap.cell)
			assert_true(view._pool._xf[car.handle].is_equal_approx(stood), "the car does not sink with the heap")
			heap.left = 0.0
			view.refresh(heap.cell)
			await get_tree().process_frame
			assert_false(is_instance_valid(body), "gone with its heap")
		view.drop_cell(heap.cell)
	assert_gt(seen.size(), 2, "different cars: " + str(seen.keys()))
	assert_eq(view.fill_count(), 0)


func test_car_landmarks_are_solid_grounded_and_differ_from_their_neighbours() -> void:
	var was: int = Settings.quality
	for q: int in 4:
		Settings.quality = q
		var f := SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()), 4471)
		f.landmark_defs = [{"id": "covered_car", "count": int(SphereField.FLAT_DISTRICT_HEXES) + 1}]
		var view := SphereJunkView.new()
		add_child_autofree(view)
		view.set_process(false)
		view.setup(f)
		var looks: Dictionary = {}
		for c: int in _cells().slice(0, 40):
			f.materialize(c)
			if looks.size() == 5 or not f._cell_landmark.has(c):
				continue
			var lm: Dictionary = f.landmarks[f._cell_landmark[c]]
			var root: Node3D = view._build_landmark(lm)
			view._cell_props[c] = root
			assert_false(looks.has(lm["look"]), "the first five cars all differ")
			looks[lm["look"]] = true
			assert_not_null(root.get_node_or_null("PropBody"), "solid")
			if lm["look"] == "":
				continue
			var mi: MeshInstance3D = root.get_child(0)
			assert_lte(JunkLod._tris(mi.mesh), SphereJunkView.LANDMARK_TRIS[q])
			var arrays: Array = mi.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var used: Dictionary = {}
			for i: int in arrays[Mesh.ARRAY_INDEX]:
				used[i] = true
			var heights: Array = used.keys().map(func(i: int) -> float: return (mi.transform * points[i]).y)
			heights.sort()
			if JunkLooks.spec(lm["look"]).has("quat"):  # on its flank: only the folded mirror goes into the ground
				assert_lt((mi.transform.basis.y.normalized()).y, 0.0, "past a quarter turn, never up on an edge")
				assert_between(heights[heights.size() / 20], -0.03, 0.06, "%s rests on its side" % lm["look"])
			else:
				assert_almost_eq(heights[0], 0.0, 0.012, "%s rests on its lowest point" % lm["look"])
		assert_eq(looks.size(), 5, str(looks.keys()))
	Settings.quality = was


func test_a_wreck_moves_off_a_wall_or_is_left_out() -> void:
	var f := _field()
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.setup(f)
	var moved: int = 0
	for c: int in _cells().slice(0, 12):
		var frame: Basis = SphereGrid.frame(_grid.centers[c])
		var home: Vector3 = _terrain.ground(_grid.centers[c])
		var wall := func(d: Vector3) -> bool: return (d * home.length() - home).dot(frame.x) < 0.5
		f.keep_out = wall
		var lm: Dictionary = {"model": "covered_car", "hex": c, "basis": frame, "pos": home, "look": "covered_car#0"}
		var root: Node3D = view._build_landmark(lm)
		var body: Node3D = root.get_node_or_null("PropBody")
		if body != null:
			moved += 1
			var box: AABB = JunkLooks.landmark("covered_car#0", 3000)["box"]
			for k: int in 4:
				assert_false(wall.call((root.global_transform * box.get_endpoint([0, 1, 4, 5][k])).normalized()), "clear of the wall")
		f.keep_out = func(_d: Vector3) -> bool: return true
		lm.erase("room")
		assert_eq(view._build_landmark(lm).get_child_count(), 0, "no room: no wreck")
	assert_gt(moved, 3, "most find room")


## A dumpster stands with its back to a side wall, off the front (the doors), lanes and other buildings.
func test_a_dumpster_stands_at_a_side_wall_or_not_at_all() -> void:
	var f := _field()
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.setup(f)
	var stood: int = 0
	for c: int in _cells().slice(0, 12):
		var ko := YardKeepOut.new()
		ko.radius = _grid.radius_m
		ko.xf_inv = Transform3D(Basis(), Vector3(0, -1e6, 0))
		f.keep_out = ko.blocks
		var ground: Vector3 = _terrain.ground(_grid.centers[c])
		var home := Transform3D(SphereGrid.frame(_grid.centers[c]), ground)
		var house := Rect2(-6.0, -5.0, 12.0, 10.0)
		ko.add_world("house", [[home, house]])
		var lm: Dictionary = {"model": "metal_trash_can", "hex": c, "basis": home.basis, "pos": ground, "look": "metal_trash_can#0"}
		var root: Node3D = view._build_landmark(lm)
		if lm["look"] == "":
			continue
		stood += 1
		assert_not_null(root.get_node_or_null("PropBody"), "solid")
		var at: Vector3 = home.affine_inverse() * root.global_position
		assert_gt(absf(at.x), 6.0, "beside a side wall")
		assert_lt(absf(at.x), 7.6, "against it")
		assert_lt(absf(at.z), 5.0, "not round the corner, in front of the door")
		assert_gt((home.basis.inverse() * root.global_basis.z).x * signf(at.x), 0.95, "its back to the wall")
		var lane := Transform3D(home.basis, home * Vector3(at.x, 0.0, 0.0))
		ko.add_world("lane", [[lane, Rect2(-1.0, -9.0, 2.0, 18.0)], [Transform3D(home.basis, home * Vector3(-at.x, 0.0, 0.0)), Rect2(-1.0, -9.0, 2.0, 18.0)]], true)
		var other: Dictionary = {"model": "metal_trash_can", "hex": c, "basis": home.basis, "pos": ground, "look": "metal_trash_can#0"}
		view._build_landmark(other)
		assert_eq(other["look"], "", "lanes on both sides: no dumpster")
	assert_gt(stood, 3, "most find a wall")


func test_loose_large_junk_takes_free_ground_or_stays_small() -> void:
	var f := _field()
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.setup(f)
	var large: int = 0
	var small: int = 0
	for c: int in _cells():
		f.materialize(c)
	view._grow_pid_arrays()
	for c: int in _cells():
		var k: int = -1
		for pid: int in f.pieces_in(c):
			k += 1
			var model: String = f.piece_model[pid]
			var key: int = c * 4096 + k
			var look: String = view._loose_look(pid, key, 0.0)
			view._grp[pid] = view._group_for(model, f.piece_vol[pid], look)
			assert_false(JunkLooks.spec(look).has("landmark"))
			if JunkLooks.spec(JunkLooks.pick(model, key)).has("room"):
				large += 1
				if not JunkLooks.spec(look).has("room"):
					small += 1
				elif f.pile_of(pid) == null:
					assert_false(JunkLooks.spec(look).has("works"), "no works near")
					assert_false(view._piece_within(f.piece_xf[pid] if f.piece_pose[pid] == 0 else f.piece_xf[pid] * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), JunkLooks.look_aabb(look, model), c, pid), look + " lies clear")
	gut.p("large %d, kept small %d" % [large, small])
	assert_gt(large, small, "some have room")
	assert_gt(small, 0)


func test_no_two_yellow_hatchbacks_in_one_district() -> void:
	var f := _field()
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.setup(f)
	var keys: Array = range(4000).filter(func(k: int) -> bool: return JunkLooks.is_rare(JunkLooks.pick("covered_car", k, 0.0, true)))
	assert_gt(keys.size(), 100)
	var at: Vector3 = _terrain.ground(_grid.centers[0])
	var side: Vector3 = SphereGrid.frame(_grid.centers[0]).x
	var looks: Array[bool] = []
	for m: float in [0.0, 60.0, 240.0, 270.0]:
		var lm: Dictionary = {"model": "covered_car", "hex": keys[looks.size()], "pos": at + side * m}
		looks.append(JunkLooks.is_rare(view._landmark_look(lm)))
		f.landmarks.append(lm)
	assert_eq(looks, [true, false, false, true] as Array[bool])
