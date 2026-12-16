extends GutTest
## Contact shade shares the swept strip's map and lifetime.


func _trail() -> CleanTrail:
	var grid := SphereGrid.for_freq(2)
	var f := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	f.materialized[3] = 1
	f.hex_left[3] = 2.0
	f.hex_pieces[3] = PackedInt32Array([0, 1])
	f.piece_pos.append(Vector3(0, 100, 0))
	f.piece_pos.append(Vector3(6, 100, 0))
	f.piece_alive.append_array(PackedByteArray([1, 1]))
	f.piece_model_vol.append_array(PackedFloat32Array([1.3, 1.3]))
	f.piece_size.resize(2)
	var t := CleanTrail.new()
	autofree(t)
	t._field = f
	t._dir = Vector3.UP
	t._cells = PackedInt32Array([3])
	t._data.resize(CleanTrail.TEX * CleanTrail.TEX * 2)
	return t


func _shade(t: CleanTrail, metres: float) -> int:
	var x: int = floori((metres / CleanTrail.SIZE_M + 0.5) * CleanTrail.TEX)
	var y: int = floori(CleanTrail.TEX * 0.5)
	return t._data[(y * CleanTrail.TEX + x) * 2 + 1]


func test_streamed_road_uses_the_current_sweep_without_waiting_for_lumi_to_move() -> void:
	var t := CleanTrail.new()
	t.set_process(false)
	add_child_autofree(t)
	t._tex = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RG8))
	t._dir = Vector3.FORWARD
	t._ax = Vector3.RIGHT
	t._az = Vector3.UP
	t._n_dir = Vector3.UP  # the next map is still being drawn
	var anchor := Node3D.new()
	var road := TownRoad.material(SphereCells.new(1), SphereCells.TEX_W, false, 0, anchor)
	assert_false(CleanTrail.extra_mats.has(road))
	add_child_autofree(anchor)
	assert_same(road.get_shader_parameter("trail_tex"), t._tex)
	assert_eq(road.get_shader_parameter("trail_dir"), t._dir)
	assert_eq(road.get_shader_parameter("trail_az"), t._az)
	assert_almost_eq(float(road.get_shader_parameter("trail_size")), CleanTrail.SIZE_M, 0.001)
	remove_child(anchor)
	assert_false(CleanTrail.extra_mats.has(road))
	t._dir = Vector3.UP
	t._az = Vector3.BACK
	add_child(anchor)
	assert_eq(road.get_shader_parameter("trail_dir"), t._dir)
	assert_eq(road.get_shader_parameter("trail_az"), t._az)
	assert_false(t._dirty, "a late road reuses the texture without another upload")


func test_removed_piece_leaves_no_shade_or_second_upload() -> void:
	var t := _trail()
	t._look()
	assert_gt(_shade(t, 0.0), 100)
	assert_eq(t.swept_at(Vector3(0, 100, 0)), 0.0)
	t._field.piece_alive[0] = 0
	t._field.hex_left[3] = 1.0
	t._look()
	assert_eq(_shade(t, 0.0), 0)
	assert_eq(t.swept_at(Vector3(0, 100, 0)), 1.0)
	assert_gt(_shade(t, 6.0), 100)
	t._dirty = false
	t._look()
	assert_false(t._dirty)
	assert_eq(t.stamps, 1)


func test_small_street_pickups_have_a_tighter_contact_and_leave_no_mark_after_reload() -> void:
	var t := _trail()
	t._field.piece_model_vol[0] = 0.3  # a spray can beside a box
	t._look()
	assert_gt(_shade(t, 0.0), 0)
	assert_lt(_shade(t, 0.0), _shade(t, 6.0))
	assert_eq(_shade(t, 0.6), 0, "no large halo round a can")
	assert_eq(t.swept_at(Vector3(0, 100, 0)), 0.0, "contact changes only the green channel")
	t._dirty = false
	t._look()
	assert_false(t._dirty)
	t._field.piece_alive[0] = 0
	t._field.hex_left[3] = 1.7
	t._look()
	assert_eq(_shade(t, 0.0), 0)
	assert_gt(_shade(t, 6.0), 0)
	var rebuilt := PackedByteArray()
	rebuilt.resize(t._data.size())
	t._stamp_cell(3, rebuilt, t._ax, t._az, CleanTrail.Footprints.new())
	assert_true(rebuilt == t._data, "rebuilding after a save leaves the same swept strip")


func test_sweeping_a_strip_keeps_the_feet_of_late_and_heavy_pieces() -> void:
	var t := _trail()
	t._lay(Vector3(-1, 100, 0), Vector3(1, 100, 0), 1.1)
	t._look()
	assert_gt(_shade(t, 0.0), 100)
	var heavy := _shade(t, 6.0)
	assert_gt(heavy, 100)
	t._lay(Vector3(5, 100, 0), Vector3(7, 100, 0), 1.1)
	assert_eq(_shade(t, 6.0), heavy)
	assert_eq(t.swept_at(Vector3(6, 100, 0)), 1.0)


class StreetWorld extends Node:
	var litter: SphereLitter


## A short row of scraps in the actual carpet bins. Check alive slots
## directly since headless MultiMeshes do not retain their transforms.
func _lane_litter(crew: SphereCrew, xf: Transform3D) -> SphereLitter:
	var world := StreetWorld.new()
	crew.add_child(world)
	crew.world = world
	var lit := SphereLitter.new()
	world.add_child(lit)
	world.litter = lit
	lit.set_process(false)
	lit.sfield = crew.field
	lit.grid = crew.grid
	var points := PackedVector3Array()
	var bins := {}
	for p: Vector3 in [Vector3(-1.3, 0, 1), Vector3(0, 0, 1.8), Vector3(1.3, 0, 1),
			Vector3(0, 0, 1.96), Vector3(2.5, 0, 1)]:
		var key := Vector2i(floori(p.x / SphereLitter.BIN_M), floori(p.z / SphereLitter.BIN_M))
		if not bins.has(key):
			bins[key] = []
		bins[key].append(points.size())
		points.append(xf * p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = points.size()
	lit._cell[3] = {"node": lit, "mms": [mm], "pos": points, "mm": PackedInt32Array([0, 0, 0, 0, 0]),
		"slot": PackedInt32Array([0, 1, 2, 3, 4]), "alive": PackedByteArray([1, 1, 1, 1, 1]),
		"bins": bins, "inv": xf.affine_inverse(), "n": points.size()}
	return lit


func test_scoopie_joins_only_the_worked_part_of_one_visible_lane() -> void:
	var t := _trail()
	t.set_process(false)
	add_child(t)
	t.patch = Node3D.new()
	t.add_child(t.patch)
	t._mat = ShaderMaterial.new()
	t._tex = ImageTexture.create_from_image(Image.create(CleanTrail.TEX, CleanTrail.TEX, false, Image.FORMAT_RG8))
	var crew := SphereCrew.new()
	t.add_child(crew)
	crew.set_process(false)
	var f := t._field
	crew.field = f
	crew.grid = f.grid
	crew.cells = f.cells
	crew.surface = SphereSurface.new(100.0)
	crew.swarm = SphereSwarm.new(crew.surface)
	var bot := SphereBot.new()
	crew.add_child(bot)
	bot.set_process(false)
	bot.visual = Node3D.new()
	bot.add_child(bot.visual)
	t._dir = f.grid.centers[3]
	var frame := SphereGrid.frame(t._dir)
	t._ax = frame.x
	t._az = frame.z
	t.patch.position = t._dir * 100.0
	var lit := _lane_litter(crew, Transform3D(frame, t.patch.position))
	var mid := t.patch.position + frame.z
	var left := mid - frame.x * 1.3
	var right := mid + frame.x * 1.3
	f.piece_pos[0] = left
	f.piece_pos[1] = right
	f.piece_hex.append_array(PackedInt32Array([3, 3]))
	f.piece_vol.append_array(PackedFloat32Array([1, 1]))
	f.hex_total[3] = 200
	f.hex_left[3] = 200
	var u := {"bot": bot, "type": "scoopie", "role": "clean", "tier": 0, "job": 3, "hopper": 0.0, "log": {"junk": 0.0}}
	for pid in 2:
		bot.position = f.piece_pos[pid]
		u["pid"] = pid
		u["reach_at"] = bot.position
		u["acc"] = 2.0
		crew._work_pieces(u, 3, 0.1)
		assert_eq(f.piece_alive[pid], 0)
		assert_eq(lit.piece_count(), 5 if pid == 0 else 2)
		t._process(0.01)
		assert_eq(t.swept_at(mid), 0.0, "neither pickup disc spans the gap")
	t._process(CleanTrail.LAG_S)
	assert_gt(t.swept_at(mid), 0.95)
	assert_eq(t.swept_at(mid - frame.z * SphereCrew.LANE_M), 0.0, "next lane stays dirty")
	assert_eq(t.swept_at(right + frame.x * 1.8), 0.0, "no brush ahead of the last pickup")
	assert_eq(f.hex_left[3], 198.0)
	assert_true(crew.cells.is_dirty(3))
	assert_eq(lit._cell[3].alive, PackedByteArray([0, 0, 0, 1, 1]), "scraps beside and beyond the strip stay put")
	assert_eq(lit.sweep_lane(right, left, 0.9), 0, "an overlapping pass cannot take the same scraps twice")
	assert_eq(lit._sweep_pos, Vector3.INF, "the crew leaves Lumi's finishing wave alone")

	crew._brush_lane(u, 3, left, left, false)
	crew._brush_lane(u, 3, right, right, true)
	assert_true(t._pending.is_empty(), "a timed-out reach breaks the strip")
	crew._finish_job(u)
	u["job"] = 3
	crew._brush_lane(u, 3, left, left, true)
	assert_true(t._pending.is_empty(), "a new job starts a fresh pass")
	var jump := right + frame.x
	crew._brush_lane(u, 3, jump, jump, true)
	crew._brush_lane(u, 3, left, left, true)
	assert_true(t._pending.is_empty(), "a long gap on the same lane stays dirty")
	var turn := left - frame.z * SphereCrew.LANE_M
	crew._brush_lane(u, 3, turn, turn, true)
	assert_true(t._pending.is_empty(), "no line across a turn")
	crew._brush_lane(u, 3, right, right, true)
	crew.swarm.obstacles.append([mid.normalized(), 0.35])
	crew._brush_lane(u, 3, left, left, true)
	assert_true(t._pending.is_empty(), "no shortcut through a post")
	crew.swarm.obstacles.clear()
	bot.visible = false
	crew._brush_lane(u, 3, right, right, true)
	bot.visible = true
	crew._brush_lane(u, 3, left, left, true)
	assert_true(t._pending.is_empty(), "a hidden worker cannot join pickups")
	t.patch.position = -t.patch.position
	crew._brush_lane(u, 3, right, right, true)
	crew._brush_lane(u, 3, left, left, true)
	assert_true(t._pending.is_empty(), "away work leaves the local trail alone")
	t.patch.position = -t.patch.position
	lit.sfield = null
	crew._brush_lane(u, 3, left, left, true)
	crew._brush_lane(u, 3, right + frame.x * 0.35, right + frame.x * 0.35, true)
	assert_eq(t._pending.size(), 1)
	assert_eq(lit.piece_count(), 2, "a carpet from another field stays untouched")
	assert_eq(lit.sweep(right + frame.x * 1.2, 0.5), 1, "Lumi can still sweep a point beyond the lane")
	remove_child(t)


func test_lifting_a_can_keeps_the_box_beside_it_grounded() -> void:
	var t := _trail()
	t._field.piece_model_vol[0] = 0.15
	t._field.piece_pos[1] = Vector3(0.6, 100, 0)
	t._look()
	var box := _shade(t, 0.6)
	assert_gt(box, 100)
	t._field.piece_alive[0] = 0
	t._field.hex_left[3] = 1.85
	t._look()
	assert_eq(_shade(t, 0), 0)
	assert_eq(_shade(t, 0.6), box)
	# Compare the same can in open space. Only the contact should differ.
	var clear := _trail()
	clear._field.piece_alive[0] = 0
	clear._field.hex_left[3] = 1.85
	clear._look()
	var under := Vector3(0.6, 100, 0)
	assert_gt(clear.swept_at(under), 0.6)
	assert_eq(t.swept_at(under), clear.swept_at(under))
	var before := t._data.duplicate()
	_recenter(t, Vector3.UP * 100.0)
	assert_true(before == t._data, "same footprints after replaying a partial clear")


func test_overlapping_pieces_at_a_cell_border_leave_the_survivors_exact_shade() -> void:
	var t := _trail()
	var f := t._field
	f.hex_pieces[3] = PackedInt32Array([0])
	f.materialized[4] = 1
	f.hex_left[4] = 1.0
	f.hex_pieces[4] = PackedInt32Array([1])
	f.piece_pos[1] = f.piece_pos[0]
	f.piece_model_vol[0] = 3.0
	f.piece_model_vol[1] = 1.3
	t._cells.append(4)
	t._look()
	var single := _trail()
	single._look()
	f.piece_alive[0] = 0
	f.hex_left[3] = 0.0
	t._look()
	assert_eq(_shade(t, 0.0), _shade(single, 0.0))
	assert_gt(_shade(t, 0.0), 100)
	f.piece_alive[1] = 0
	f.hex_left[4] = 0.0
	t._look()
	assert_eq(_shade(t, 0.0), 0)
	assert_eq(t.stamps, 2)


func test_removal_uses_the_last_visible_position_if_a_pile_moved() -> void:
	var t := _trail()
	t._look()
	t._field.piece_pos[0] = Vector3(2, 100, 0)
	t._field.hex_left[3] = 1.9
	t._look()
	assert_eq(_shade(t, 0.0), 0)
	assert_gt(_shade(t, 2.0), 100)
	t._field.piece_pos[0] = Vector3(3, 100, 0)
	t._field.piece_alive[0] = 0
	t._field.hex_left[3] = 1.0
	t._look()
	assert_eq(_shade(t, 2.0), 0)
	assert_gt(_shade(t, 6.0), 100)


func test_magnet_motion_without_a_pickup_moves_the_contact_on_both_maps() -> void:
	var t := _trail()
	var f := t._field
	f.piece_hex.append_array(PackedInt32Array([3, 3]))
	f.piece_xf.append(Transform3D(Basis.IDENTITY, f.piece_pos[0]))
	var view: SphereJunkView = autofree(SphereJunkView.new())
	view.sfield = f
	t._look()
	t._n_i = 1
	t._n_data.resize(t._data.size())
	t._n_feet = CleanTrail.Footprints.new()
	t._stamp_cell(3, t._n_data, t._n_ax, t._n_az, t._n_feet)
	t._n_left = t._left.duplicate()
	var previous := CleanTrail.live
	CleanTrail.live = t
	t._dirty = false
	for step: int in 5:
		view.move_piece(0, Vector3(0.2 * (step + 1), 100, 0))
	t._look()
	assert_true(t._dirty)
	assert_true(t._data == t._n_data)
	assert_eq(_shade(t, 0), 0)
	assert_gt(_shade(t, 1.0), 100)
	assert_eq(t.swept_at(f.piece_pos[0]), 0.0)
	assert_eq(f.hex_left[3], 2.0)
	t._dirty = false
	view.move_piece(0, f.piece_pos[0])
	t._look()
	assert_false(t._dirty, "unchanged positions cause no upload")
	view.move_piece(0, Vector3(1.2, 100, 0))
	f.piece_alive[0] = 0
	f.hex_left[3] = 1.0
	t._look()
	assert_eq(_shade(t, 1.0), 0)
	assert_gt(_shade(t, 6.0), 100)
	assert_eq(t.swept_at(f.piece_pos[0]), 1.0)
	assert_true(t._data == t._n_data)
	CleanTrail.live = previous


func test_collider_tidy_removes_only_missing_footprints_without_counting_a_sweep() -> void:
	var t := _trail()
	t._look()
	var box := _shade(t, 6.0)
	t._field.hex_left[3] = 1.0
	t._field.hex_pieces[3] = PackedInt32Array([1])
	t._field.piece_alive[0] = 0
	t._look()
	assert_eq(_shade(t, 0.0), 0)
	assert_eq(_shade(t, 6.0), box)
	t._field.hex_left[3] = 0.0
	t._field.hex_pieces[3] = PackedInt32Array()
	t._field.piece_alive[1] = 0
	t._look()
	assert_eq(_shade(t, 6.0), 0)
	assert_eq(t.stamps, 0)


func test_scooping_during_recentering_updates_both_maps() -> void:
	var t := _trail()
	t._look()
	t._n_i = 1
	t._n_data.resize(t._data.size())
	t._n_feet = CleanTrail.Footprints.new()
	t._stamp_cell(3, t._n_data, t._n_ax, t._n_az, t._n_feet)
	t._n_left = t._left.duplicate()
	t._field.piece_alive[0] = 0
	t._field.hex_left[3] = 1.0
	t._look()
	t._lay(Vector3(5, 100, 0), Vector3(7, 100, 0), 1.1)
	assert_eq(t._n_data, t._data)
	assert_eq(_shade(t, 0.0), 0)
	assert_gt(_shade(t, 6.0), 100)


func _recenter(t: CleanTrail, p: Vector3) -> void:
	t._mat = ShaderMaterial.new()
	t._begin(p)
	# This fixture only materialised cell 3. No newly dead pieces can
	# explain a painted strip here.
	t._n_cells = PackedInt32Array([3])
	for frame: int in 300:
		t._draw_next(Time.get_ticks_usec())
		if t._n_i < 0:
			break
	assert_eq(t._n_i, -1)


func test_turning_back_keeps_the_washed_street_between_pickups() -> void:
	var t := _trail()
	t._look()
	t._lay(Vector3(-5, 100, 0), Vector3(2, 100, 0), 0.7)
	t._lay(Vector3(10, 100, 0), Vector3(13, 100, 0), 1.9)
	_recenter(t, Vector3(16, 100, 0))
	for x: float in [-4.9, -3.4, -2.1, -0.3, 1.85]:
		assert_gt(t.swept_at(Vector3(x, 100, 0)), 0.94)
	assert_eq(t.swept_at(Vector3(6, 100, 0)), 0.0, "an unworked stretch between two passes")
	assert_eq(t.swept_at(Vector3(0, 100, 1.3)), 0.0, "earlier work stays its original width")
	assert_gt(t.swept_at(Vector3(11, 100, 1.3)), 0.9, "the wider attachment")
	_recenter(t, Vector3.UP * 100.0)
	assert_gt(_shade(t, 0.0), 100)
	assert_gt(_shade(t, 6.0), 100)
	assert_eq(t._field.hex_left[3], 2.0, "soil feedback never awards work")
	assert_eq(t.stamps, 0)


func test_sweep_history_is_bounded_and_skips_the_far_side_of_the_planet() -> void:
	var t := _trail()
	for i: int in 640:
		var at := Vector3((i % 11) - 5, 100, 0)
		t._lay(at, at + Vector3.RIGHT, 0.7)
	assert_lte(t._path.size(), CleanTrail.BRUSH_LIMIT)
	_recenter(t, Vector3.DOWN * 100.0)
	assert_eq(t.swept_at(Vector3(0, -100, 0)), 0.0)
	_recenter(t, Vector3.UP * 100.0)
	assert_gt(t.swept_at(Vector3(0, 100, 0)), 0.94)


func test_far_piece_takes_its_colour_from_the_whole_atlas() -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.18, 0.18, 0.18))
	img.fill_rect(Rect2i(7, 7, 2, 2), Color.WHITE)
	for mipmapped: bool in [false, true]:
		if mipmapped:
			img.generate_mipmaps()
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = ImageTexture.create_from_image(img)
		assert_between(JunkFarSingle.average_color(mat).r, 0.16, 0.24)
		assert_eq(mat.albedo_texture.get_size(), Vector2(16, 16))


func test_saved_flags_keep_the_town_surface_without_paving_other_planets() -> void:
	var original := SphereCells.new(2)
	original.level[0] = 3
	original.set_flag(0, SphereCells.F_HUB)
	original.set_flag(0, SphereCells.F_SITE)
	original.set_flag(1, SphereCells.F_HUB)
	var cells := SphereCells.new(2)
	assert_true(cells.apply_dict(original.to_dict()))
	# The ground shader reads bit zero of the packed alpha byte, even under a hub.
	assert_eq(cells.image.get_pixel(0, 0).a8 & 1, 1)
	assert_eq(cells.image.get_pixel(1, 0).a8 & 1, 0)
	var old := PlanetCfg.current
	PlanetCfg.current = "verdance"
	var town := SphereStreamer.default_material(cells)
	PlanetCfg.current = "rime"
	var ice := SphereStreamer.default_material(cells)
	PlanetCfg.current = old
	assert_true(town.get_shader_parameter("town_paving"))
	assert_false(ice.get_shader_parameter("town_paving"))
	assert_same(town.get_shader_parameter("state_tex"), cells.texture)


func test_walk_slabs_use_one_joint_grid_and_their_own_concrete_pair() -> void:
	var walk := TownRoad.material(null, 1, true, 4471)
	# A brick pattern baked into either map would cross the planted joints.
	assert_same(walk.get_shader_parameter("surf_alb"), AssetLib.tex("concrete_floor_worn_001", "diff"))
	assert_same(walk.get_shader_parameter("surf_nrm"), AssetLib.tex("concrete_floor_worn_001", "nor_gl"))
	assert_almost_eq(float(walk.get_shader_parameter("walk_ring").w), TownRoad.SLAB_M, 0.0001)
	var road := TownRoad.material(null, 1, false, 4471)
	assert_same(road.get_shader_parameter("surf_alb"), AssetLib.tex("asphalt_02", "diff"))
	assert_same(road.get_shader_parameter("surf_nrm"), AssetLib.tex("asphalt_02", "nor_gl"))


func test_crossing_is_a_single_continuous_surface_with_matching_lane_cuts() -> void:
	var site := VerdanceSite.new()
	add_child_autofree(site)
	site.layout = CityLayout.new(4471, VerdanceSite.START_EXTENT)
	site._roads()
	var road := site.get_node("Roads") as MeshInstance3D
	var faces := road.mesh.get_faces()
	var centre := Vector2(-18.0, 18.0)
	var half_w: float = road.material_override.get_shader_parameter("street_grid").y
	var area := 0.0
	var faces_inside := 0
	var edge_uses := {}
	for i: int in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var mid := (a + b + c) / 3.0
		var dist := (Vector2(mid.x, mid.z) - centre).abs()
		if maxf(dist.x, dist.y) > half_w + 3.2:
			continue
		if maxf(dist.x, dist.y) < half_w:
			area -= (b - a).cross(c - a).y * 0.5
			faces_inside += 1
		# Every edge on the junction perimeter must have an exact partner
		# on the approach. A T-junction can open a crack on the rotated globe.
		for j: int in 3:
			var u := faces[i + j]
			var v := faces[i + (j + 1) % 3]
			var d := (Vector2(u.x + v.x, u.z + v.z) * 0.5 - centre).abs()
			if is_equal_approx(maxf(d.x, d.y), half_w):
				var edge := [u, v] if u < v else [v, u]
				edge_uses[edge] = int(edge_uses.get(edge, 0)) + 1
	assert_eq(faces_inside, 18, "three by three quads")
	assert_almost_eq(area, 4.0 * half_w * half_w, 0.001, "one street width squared")
	assert_eq(edge_uses.size(), 12, "three edges along each side")
	for edge: Array in edge_uses:
		assert_eq(edge_uses[edge], 2)


func test_repainting_retains_the_missing_stripes_and_shares_one_centre_dash() -> void:
	var furniture := StreetFurniture.new()
	add_child_autofree(furniture)
	furniture.layout = CityLayout.new(4471, 36.0)
	furniture._rng.seed = 4471 + 9091
	furniture._paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	await furniture._road_paint()
	await furniture._flush()
	var paint := furniture.get_node("RoadPaint") as MeshInstance3D
	var mat := paint.material_override as ShaderMaterial
	assert_same(mat.shader, preload("res://art/shaders/road_paint.gdshader"))
	assert_eq(paint.mesh.get_surface_count(), 1)
	var data := paint.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var paint_uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	assert_eq(paint_uv.size(), vertices.size())
	var missing := 0
	var stripes := 0
	var stripe_width := 0.0
	for j: int in range(0, vertices.size(), 3):
		var face := (vertices[j + 1] - vertices[j]).cross(vertices[j + 2] - vertices[j])
		assert_lt(face.y, 0.0, "markings face the sun on the clockwise side")
	for i: int in range(0, vertices.size(), 6):
		var p := (vertices[i] + vertices[i + 1]) * 0.5
		if colors[i].a == 0.0:
			missing += 1
		if absf(p.x + 18.0) < 0.1 and absf(p.z) < 1.0:
			stripe_width += absf(vertices[i].z - vertices[i + 1].z)
			assert_eq(paint_uv[i], Vector2(-1, -1))
			assert_eq(paint_uv[i + 1], Vector2(0, 1), "the centre join has no worn end")
			assert_eq(paint_uv[i + 2], Vector2(-1, 1))
		if absf(p.x + 18.0) < 4.0 and is_equal_approx(p.z, 11.4):
			stripes += 1
			assert_eq(uv[i] * 2.0, Vector2(vertices[i].x, vertices[i].z))
			assert_eq(paint_uv[i], Vector2(-1, -1))
			assert_eq(paint_uv[i + 1], Vector2(1, 1), "both ends of a crossing stripe can wear")
	assert_gt(missing, 0, "worn paint starts transparent")
	assert_eq(stripes, 8, "all eight stripes can return on the approach")
	assert_almost_eq(stripe_width, 2.2, 0.001, "both approaches meet without overlapping")


func test_repair_retires_the_lot_film_and_keeps_its_cached_mesh_intact() -> void:
	var grid := SphereGrid.for_freq(8)
	var cells := SphereCells.new(grid.cell_count())
	var site := VerdanceSite.new()
	add_child_autofree(site)
	site.site_id = "start_yard"
	site.globe_ctx = {"grid": grid, "cells": cells, "xf": Transform3D(Basis(), Vector3.UP * grid.radius_m)}
	site._lots.append({"c": Vector2(0, -36), "kind": "landfill", "seed": 2})
	site._kit_state = "broken"
	await site._build_lots()
	var plates := site.get_node("Lots/KitGroundPatch/Plates") as MeshInstance3D
	var shared := KitMesh.ground_patch(Vector2(18, 18), "broken", 2)
	autofree(shared)
	var other := shared.get_node("Plates") as MeshInstance3D
	assert_same(plates.mesh, other.mesh)
	var index: int = (plates.mesh as ArrayMesh).surface_find_by_name("concrete")
	var worn := plates.get_surface_override_material(index) as ShaderMaterial
	assert_ne(worn, other.get_surface_override_material(index))
	assert_true(worn.get_shader_parameter("forecourt"))
	assert_same(worn.get_shader_parameter("state_tex"), cells.texture)
	assert_same(worn.get_shader_parameter("surf_alb"), AssetLib.tex("concrete_floor_worn_001", "diff"))
	assert_almost_eq(float(worn.get_shader_parameter("tex_scale")), 0.45, 0.001)
	var owners: PackedInt32Array = worn.get_shader_parameter("court_cells")
	assert_eq(owners.size(), 16)
	assert_eq(owners[0], site._cell_at(Vector3(-6.75, 0, -42.75)))
	assert_eq(owners[15], site._cell_at(Vector3(6.75, 0, -29.25)))
	assert_true(CleanTrail.extra_mats.has(worn))
	site._kit_state = "repaired"
	await site._build_lots()
	assert_false(CleanTrail.extra_mats.has(worn))


func test_reflecting_streets_share_real_roof_heights_and_keep_open_sky_over_gaps() -> void:
	var layout := CityLayout.new(4471, VerdanceSite.START_EXTENT)
	var img := TownRoad.roof_image(layout)
	var mid := Vector2i.ONE * (TownRoad.ROOF_M / 2)
	var n := 0
	assert_eq(img.get_data_size(), TownRoad.ROOF_M * TownRoad.ROOF_M)
	for block: Dictionary in layout.blocks.values():
		for bd: Dictionary in block["buildings"]:
			var rect: Rect2 = bd["rect"]
			var pixel := Vector2i(rect.get_center().floor()) + mid
			assert_almost_eq(img.get_pixelv(pixel).r * 127.5, bd["floors"] * CityView.FLOOR_H, 0.26)
			n += 1
	assert_gt(n, 1)
	assert_eq(img.get_pixelv(mid).r, 0.0, "the open landing yard")
	assert_eq(img.get_pixel(0, mid.y).r, 0.0, "a reflected ray can leave the map")
	var site := VerdanceSite.new()
	add_child_autofree(site)
	site.layout = layout
	var street := site._street_material(false, site)
	var walk := site._street_material(true, site)
	assert_not_null(site._roofs)
	assert_eq(street.get_shader_parameter("town_roofs"), site._roofs)
	assert_eq(walk.get_shader_parameter("town_roofs"), site._roofs)
	var strip := TownRoad.material(null, 1, false, 0, site)
	assert_false(strip.has_meta("has_roofs"), "a bridge cannot pick up an unrelated town")
	var prev := Settings.quality
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://planet/orbit/orbit_sky.gdshader")
	for q: int in [Settings.Quality.MEDIUM, Settings.Quality.HIGH, Settings.Quality.ULTRA, Settings.Quality.LOW, prev]:
		Settings.quality = q
		SphereWater._sync_streets(SphereWater.sky_params(sky, null))
		assert_eq(street.get_shader_parameter("mirror_roofs"), q >= Settings.Quality.HIGH)
		assert_eq(walk.get_shader_parameter("mirror_roofs"), q >= Settings.Quality.HIGH)


func test_wet_streets_quay_and_windows_share_the_rivers_sunset_and_night_sky() -> void:
	var anchor := Node3D.new()
	add_child_autofree(anchor)
	var road := TownRoad.material(SphereCells.new(1), SphereCells.TEX_W, false, 0, anchor)
	var pad := OutpostPad.deck_material()
	const Parked := preload("res://planet/street_vehicles.gd")
	var paint := Parked._model(0).surface_get_material(0) as ShaderMaterial
	var wear := paint.get_shader_parameter("wear_map") as Texture2D
	assert_not_null(wear, "dirty car panels need the shared corrosion mask")
	assert_same(wear, AssetLib.tex("rusty_metal_02", "diff"))
	for k: int in [1, 2, Parked.SALOON_WRECK]:
		assert_same(Parked._model(k).surface_get_material(0), paint)
	var city := BuildingDetail.material()
	var fringe := TownOutskirts.material()
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://planet/orbit/orbit_sky.gdshader")
	sky.set_shader_parameter("harbour_sky", 1.0)
	var defaults: Dictionary = {}
	for surface: ShaderMaterial in OutpostPad.loaded_decks() + [city, fringe, paint]:
		defaults[surface] = {}
		for key: String in ["pavement_horizon", "pavement_zenith", "pavement_sun"]:
			defaults[surface][key] = surface.get_shader_parameter(key)
	# The welcome lights can be on in daylight and sweep out to the fringe later.
	defaults[city]["life_night"] = city.get_shader_parameter("life_night")
	defaults[fringe]["life_night"] = fringe.get_shader_parameter("life_night")
	city.set_shader_parameter("life_night", 1.0)
	fringe.set_shader_parameter("life_night", 0.25)
	for elevation: float in [0.12, -0.46]:
		var sun := Vector3(1, elevation, 0).normalized()
		sky.set_shader_parameter("day", 1.0 if elevation > 0.0 else 0.0)
		sky.set_shader_parameter("sun1_dir", sun)
		var p := SphereWater.sky_params(sky, null)
		SphereWater._sync_streets(p)
		for surface: ShaderMaterial in [road, pad, city, fringe, paint]:
			var hor: Color = surface.get_shader_parameter("pavement_horizon")
			var zen: Color = surface.get_shader_parameter("pavement_zenith")
			var dir: Vector4 = surface.get_shader_parameter("pavement_sun")
			assert_almost_eq(hor.r, (p["sky_hor"] as Vector3).x, 0.00001)
			assert_almost_eq(hor.a, float(p["sky_low"]), 0.00001)
			assert_almost_eq(zen.b, (p["sky_zen"] as Vector3).z, 0.00001)
			assert_almost_eq(zen.a, float(p["sky_day"]), 0.00001)
			assert_almost_eq(dir.y, sun.y, 0.00001)
			assert_almost_eq(dir.w, float(p["sun_vis"]), 0.00001)
	sky.set_shader_parameter("day", 1.0)
	sky.set_shader_parameter("sun1_dir", Vector3(1, 0.12, 0).normalized())
	sky.set_shader_parameter("storm", 1.0)
	SphereWater._sync_streets(SphereWater.sky_params(sky, null))
	for surface: ShaderMaterial in [road, pad, city, fringe, paint]:
		assert_eq((surface.get_shader_parameter("pavement_sun") as Vector4).w, 0.0)
	assert_eq(city.get_shader_parameter("life_night"), 1.0)
	assert_eq(fringe.get_shader_parameter("life_night"), 0.25)
	for surface: ShaderMaterial in defaults:
		for key: String in defaults[surface]:
			surface.set_shader_parameter(key, defaults[surface][key])


func test_wend_road_stops_at_the_break_and_retires_its_old_sky_on_repair() -> void:
	var bridge := BellfordBridge.new()
	add_child_autofree(bridge)
	bridge.repair_anchor = Node3D.new()
	bridge.add_child(bridge.repair_anchor)
	var previous: ShaderMaterial
	for fixed: bool in [false, true]:
		bridge.set_fixed(fixed, false)
		if previous:
			await get_tree().process_frame
			assert_false(CleanTrail.extra_mats.has(previous))
		var visual := bridge._parts.get_node("Span") as MeshInstance3D
		var span := visual.mesh as ArrayMesh
		assert_lte(span.get_surface_count(), 6)
		var paint := span.surface_find_by_name("paint")
		assert_gte(paint, 0)
		var lamp := visual.get_active_material(span.surface_find_by_name("lamp")) as StandardMaterial3D
		assert_eq(lamp.emission_enabled, fixed)
		if fixed:
			assert_gt(lamp.emission.r, lamp.emission.g, "warm glass comes back with the crossing")
			var clear := true
			for key: String in ["paint", "concrete", "concrete_dark"]:
				var surface := span.surface_find_by_name(key)
				for v: Vector3 in span.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					if absf(v.z) < bridge.width * 0.5 - 0.7 and v.y > bridge.deck_h(v.x) + 0.03:
						clear = false
			assert_true(clear, "the masonry stays below both ramps and all fittings outside the lane")
		var indices := 0
		for i: int in span.get_surface_count():
			indices += span.surface_get_array_index_len(i)
		assert_lte(indices, 236 * 36, "within the original 40 m span's geometry budget")
		var index := span.surface_find_by_name("asphalt")
		var street := visual.get_active_material(index) as ShaderMaterial
		assert_eq(street.shader.resource_path, TownRoad.SHADER)
		assert_true(CleanTrail.extra_mats.has(street))
		assert_almost_eq(float(street.get_shader_parameter("bridge_half_width")), 2.8, 0.0001)
		assert_eq(street.get_shader_parameter("wend_fixed"), fixed, "only a rebuilt span gets fresh asphalt")
		var vertices: PackedVector3Array = span.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
		var across_gap := false
		var bounds := AABB(vertices[0], Vector3.ZERO)
		for v: Vector3 in vertices:
			bounds = bounds.expand(v)
			if absf(v.x - bridge.length * 0.5) < 0.1:
				across_gap = true
		assert_eq(across_gap, fixed)
		assert_almost_eq(bounds.size.z, bridge.width - 1.4, 0.0001)
		assert_almost_eq(bounds.size.x, bridge.length + 0.04, 0.02)
		previous = street


## Sample the actual visible surface. The ground and railing collision strips
## have no bearing on whether a barricade or arch appears suspended in air.
func _bridge_hit(mesh: ArrayMesh, key: String, top: Vector3, depth: float) -> bool:
	var data := mesh.surface_get_arrays(mesh.surface_find_by_name(key))
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var end := top - Vector3.UP * depth
	for i: int in range(0, idx.size(), 3):
		if Geometry3D.segment_intersects_triangle(top, end, v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]) != null:
			return true
	return false


func test_wend_breaker_and_missing_deck_move_only_on_the_paid_repair() -> void:
	var bridge := BellfordBridge.new()
	add_child_autofree(bridge)
	bridge.repair_anchor = Node3D.new()
	bridge.repair_anchor.position = Vector3(-1.5, 0, 5.7)
	bridge.add_child(bridge.repair_anchor)
	bridge.control_bay = Rect2(-4.15, 2.8, 5.3, 4.9)
	var reduced := Settings.reduced_motion
	Settings.reduced_motion = false
	bridge.set_fixed(false, false)
	var at: Vector3 = bridge._parts.get_node("Controls").position
	assert_true(bridge.control_bay.has_point(Vector2(at.x, at.z)))
	assert_gt(at.z - 0.75, bridge.width * 0.5, "controls clear of traffic")
	assert_gt(at.x - bridge.repair_anchor.position.x - 0.38, 1.0, "room at the interaction point")
	assert_lt(bridge._parts.get_node("Controls/Breaker").rotation.x, 0.0)
	bridge.set_fixed(true, true)
	var deck := bridge._parts.get_node("Splice") as MeshInstance3D
	var lever := bridge._parts.get_node("Controls/Breaker") as MeshInstance3D
	var span := bridge._parts.get_node("Span") as MeshInstance3D
	var mesh := span.mesh as ArrayMesh
	var lamp := mesh.surface_get_material(mesh.surface_find_by_name("lamp")) as StandardMaterial3D
	var middle := Vector3(bridge.length * 0.5 + 0.3, bridge.deck_y + 0.1, 0)
	assert_false(_bridge_hit(mesh, "asphalt", middle, 0.2))
	assert_true(_bridge_hit(deck.mesh, "asphalt", middle, 0.2))
	assert_lt(deck.position.y, -1.0)
	assert_eq(span.global_position, Vector3.ZERO)
	assert_eq(lever.get_parent().global_position, at)
	assert_eq(lamp.emission_energy_multiplier, 0.0)
	await get_tree().create_timer(2.1).timeout
	assert_almost_eq(deck.position.y, 0.0, 0.001)
	assert_gt(lever.rotation.x, 0.9)
	assert_gt(lamp.emission_energy_multiplier, 1.0)
	for instant: bool in [false, true]:
		Settings.reduced_motion = instant
		bridge.set_fixed(true, instant)
		assert_false(bridge._parts.has_node("Splice"), "no animation on Continue or with reduced motion")
		assert_gt(bridge._parts.get_node("Controls/Breaker").rotation.x, 0.9)
		assert_true(_bridge_hit(bridge._parts.get_node("Span").mesh, "asphalt", middle, 0.2))
	Settings.reduced_motion = reduced


func test_wend_footings_and_barricades_land_on_visible_masonry() -> void:
	# The original Verdance crossing. At 64.5 m rounding to 2.5 m sections
	# previously left the west barricade nearly half a metre over the water.
	var bridge := BellfordBridge.new()
	add_child_autofree(bridge)
	bridge.repair_anchor = Node3D.new()
	bridge.add_child(bridge.repair_anchor)
	bridge.length = 64.537
	bridge.water_a = 7.0
	bridge.water_b = 57.5
	bridge._y_b = -0.4
	# Lower the river bed to catch rubble left at a fixed distance below
	# the road. A smaller sphere exaggerates the slope under the debris.
	bridge._terrain = SphereTerrain.new(SphereGrid.for_freq(5, 100.0))
	bridge._terrain.set_noise(0.0, 0.1, 0.0, 0.1)
	bridge.position = Vector3.UP * (bridge._terrain.R + 2.0)
	bridge.repair_anchor.position = Vector3(-1.5, 0, 5.7)
	for fixed: bool in [false, true]:
		bridge.set_fixed(fixed, false)
		var visual := bridge._parts.get_node("Span") as MeshInstance3D
		var mesh := visual.mesh as ArrayMesh
		assert_eq(bridge._bodies.get_child_count(), 28 if fixed else 8)
		for x: float in [2.1, bridge.length - 2.1]:
			var ramp := Vector3(x, bridge.deck_h(x), 3.36)
			assert_true(_bridge_hit(mesh, "concrete_dark", ramp, 0.57), "bank supports the approach")
		for x: float in [bridge.water_a - 1.5, bridge.water_b + 1.5]:
			for side: float in [-1.0, 1.0]:
				var arch := Vector3(x, bridge.deck_h(x), side * 3.7)
				assert_true(_bridge_hit(mesh, "concrete", arch, 0.38), "masonry ledge under each springing")
				assert_true(_bridge_hit(mesh, "concrete_dark", arch, 0.65), "cap rests on the sloping foundation")
		var edge := Vector3(bridge.length * 0.5 + 0.41, bridge.deck_y - 0.07, 3.62)
		assert_eq(_bridge_hit(mesh, "paint", edge, 0.4), fixed, "tie restored between arch feet")
		if not fixed:
			var gap := bridge._gap()
			for x: float in [gap.x - 0.47, gap.y + 0.47]:
				var bar := Vector3(x, bridge.deck_h(x) + 0.04, 2.6)
				assert_true(_bridge_hit(mesh, "asphalt", bar, 0.08), "full width of the posts rests on the deck")
				assert_true(_bridge_hit(mesh, "concrete", bar, 0.08), "a lip remains beneath the barricade")
			var rust := mesh.surface_get_arrays(mesh.surface_find_by_name("rust"))
			var crate := INF
			var crate_x := INF
			var beam := INF
			for point: Vector3 in rust[Mesh.ARRAY_VERTEX]:
				var above := bridge._terrain.altitude(bridge.to_global(point))
				if point.x < 0.0:
					crate = minf(crate, above)
					crate_x = minf(crate_x, point.x)
				else:
					beam = minf(beam, above)
			assert_between(crate, -0.12, 0.01, "the repair crate rests on the bank")
			assert_lt(beam, -SphereWater.BELOW_LAND, "the broken beam reaches the river")
			var stone := mesh.surface_get_arrays(mesh.surface_find_by_name("concrete_dark"))
			var corner := Vector2(-INF, INF)
			for point: Vector3 in stone[Mesh.ARRAY_VERTEX]:
				if point.x < 0.0:
					corner.x = maxf(corner.x, point.x)
					corner.y = minf(corner.y, point.z)
			var steel := mesh.surface_get_arrays(mesh.surface_find_by_name("paint"))
			var edge_z := -INF
			for point: Vector3 in steel[Mesh.ARRAY_VERTEX]:
				# Sample the long beam west of the strapped chest.
				if point.x < crate_x - 0.1:
					edge_z = maxf(edge_z, point.z)
			assert_gt(crate_x, corner.x, "daylight between the two repair blocks")
			assert_between(edge_z, 4.5, corner.y, "spare beam lies behind both blocks")


class Street:
	extends Node3D

	var field: SphereField
	var view: SphereJunkView
	var bed: Dictionary
	var c: int

	func collect_piece(pid: int) -> void:
		field.remove_piece(pid)
		view.hide_piece(pid)

	func build_town() -> SitePrefab:
		var p := SitePrefab.new()
		p.site = bed
		p.transform = bed["transform"]
		add_child(p)
		p.content = Node3D.new()
		p.add_child(p.content)
		var town := VerdanceSite.new()
		town.layout = CityLayout.new(4471, 36.0)
		town.town_r = 68.0
		p.content.add_child(town)
		view.town_built(0, p)
		view.flush()
		return p


func _last_bottle() -> Street:
	var street := Street.new()
	add_child_autofree(street)
	var grid := SphereGrid.for_freq(2)
	grid.radius_m = 1840.0
	var terrain := SphereTerrain.new(grid)
	var c := 0
	while c < grid.cell_count() - 1 and JunkLooks.pick("bleach_bottle", c * 4096) != "bleach_bottle#0":
		c += 1
	street.c = c
	street.bed = terrain.reserve_site(c, 72.0, 14.0)
	var field := SphereField.new(grid, terrain, SphereCells.new(grid.cell_count()))
	street.field = field
	var pad: Transform3D = street.bed["transform"]
	var dir := (pad * Vector3(18, 0, 0)).normalized()
	var b := SphereGrid.frame(dir) * Basis(Vector3.RIGHT, PI * 0.5)
	var lift := float(field._lifts("bleach_bottle")[1]) - 0.02
	field._add_piece(c, dir, b, lift, Economy.junk_ids.find("plastic"), "bleach_bottle", 1, 0.3, 1.0, 0.0)
	field.materialized[c] = 1
	field.hex_water[c] = 0
	field.hex_clean[c] = 0
	field.hex_left[c] = 0.3
	field.hex_total[c] = 0.3
	field.hex_pieces[c] = PackedInt32Array([0])
	street.view = SphereJunkView.new()
	street.add_child(street.view)
	street.view.set_process(false)
	street.view.setup(field)
	street.view.rebuild(PackedInt32Array([c]))
	street.view.flush()
	return street


func test_last_bottle_stays_visible_through_a_band_change_and_lifts_from_the_aim_cue() -> void:
	var street := _last_bottle()
	var view := street.view
	var base := street.field.piece_xf[0]
	var pad: Transform3D = street.bed["transform"]
	var inv := pad.affine_inverse()
	var group := view._grp[0]
	var near := view.piece_mesh(0)
	assert_eq(view._g_look[group], "bleach_bottle#0")
	var buried: AABB = inv * view.piece_transform(0) * near.get_aabb()
	assert_lt(buried.end.y - 0.012, 0.035, "at most 5 mm cleared the road before the town arrived")
	street.build_town()
	var pose := view.piece_transform(0)
	view._build_far(group)
	for band: int in [2, 1]:
		view.update_bands(pad * Vector3(18, 1, 100 if band == 2 else 1))
		assert_eq(view._where[0], band)
		assert_eq(view.piece_transform(0), pose)
		var mesh := view._g_mm[2 * group + band - 1].mesh
		var bounds: AABB = inv * pose * mesh.get_aabb()
		var bottom := bounds.position.y - 0.012 - 0.03  # shader sink and road height
		assert_between(bottom, -0.012, 0.001)
		assert_gt(bounds.size.y + bottom, bounds.size.y * 0.8, "the bottle reads above the asphalt")
	assert_eq(street.field.piece_xf[0], base)
	assert_eq(street.field.piece_pos[0], base.origin)
	var lumi := Patch.new()
	street.add_child(lumi)
	lumi.set_physics_process(false)
	lumi.world = street
	lumi.sphere = SphereSurface.new(1840.0)
	lumi.global_transform = pad.translated_local(Vector3(18, 0.1, 1.25))
	lumi._update_aim()
	assert_eq(lumi.pickup_fx.aim, pose.origin)
	lumi._take_piece(0)
	var flight := lumi.pickup_fx._slots[0]
	assert_true(flight.active)
	assert_same(flight.flyer.mesh, near)
	assert_eq(Transform3D(flight.start_basis, flight.start), pose)
	lumi._update_aim()
	assert_null(lumi.pickup_fx.aim)
	assert_eq(view.counts(), Vector2i.ZERO)
	assert_eq(street.field.hex_clean[street.c], 1)


func test_street_surface_changes_only_follow_live_town_paving() -> void:
	var street := _last_bottle()
	var view := street.view
	var pad: Transform3D = street.bed["transform"]
	var base := view.piece_transform(0)
	var first := street.build_town()
	var raised := view.piece_transform(0)
	assert_gt(raised.origin.distance_to(base.origin), 0.04)
	first.free()
	view.flush()
	assert_eq(view.piece_transform(0), base)
	street.build_town()
	view.rebuild(PackedInt32Array())
	view.flush()
	view.rebuild(PackedInt32Array([street.c]))
	view.flush()
	assert_eq(view.piece_transform(0), raised, "same seat after streaming back")
	var pavement := pad * Vector3(12, 0, 0)
	view.move_piece(0, pavement + pavement.normalized() * street.field.piece_lift[0])
	assert_almost_eq(view._street_lift[0], raised.origin.distance_to(base.origin) - 0.01, 0.002, "pavement is 1 cm lower")
	for x: float in [8.0, 90.0]:
		view.move_piece(0, pad * Vector3(x, 0, 0))
		assert_eq(view._street_lift[0], 0.0, "off the paving or beyond the flat pad")
	street.field.hex_water[street.c] = 1
	view.move_piece(0, street.field.terrain.ground(pavement.normalized()))
	assert_eq(view._street_lift[0], 0.0, "water")
	street.field.hex_water[street.c] = 0
	street.field.piece_embed[0] = 0.5
	view.move_piece(0, pavement)
	assert_eq(view._street_lift[0], 0.0, "on a heap")


func test_street_and_soil_finish_together_while_other_yards_work() -> void:
	var reduced := Settings.reduced_motion
	Settings.reduced_motion = false
	var t := _trail()
	t.set_process(false)
	add_child(t)
	t.patch = Node3D.new()
	t.add_child(t.patch)
	t.patch.position = Vector3(0.0, 100.0, 0.0)
	t._mat = ShaderMaterial.new()
	t._mat.shader = preload("res://planet/sphere/sphere_ground.gdshader")
	t._tex = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RG8))
	var anchor := Node3D.new()
	t.add_child(anchor)
	var road := TownRoad.material(SphereCells.new(64), SphereCells.TEX_W, false, 0, anchor)
	var center := t.patch.position + Vector3.RIGHT * 4.0
	t._on_hex_cleaned(3, center, BigNum.zero())
	t._advance_wipe(0.25)
	# A late pavement upload must join the front, even if the next event
	# is the sale from a robot half a world away.
	var slab := TownRoad.material(SphereCells.new(64), SphereCells.TEX_W, true, 0, anchor)
	t._on_hex_cleaned(31, -center, BigNum.zero())
	t._on_hex_cleaned(9, center + Vector3.RIGHT * 16.0, BigNum.zero())
	for m: ShaderMaterial in [t._mat, road, slab]:
		assert_eq(m.get_shader_parameter("reveal_cell"), 3.0)
		assert_eq(m.get_shader_parameter("reveal_from"), t.patch.position)
		assert_almost_eq(float(m.get_shader_parameter("reveal_r")), 2.25, 0.001)
	t._advance_wipe(3.0)
	for m: ShaderMaterial in [t._mat, road, slab]:
		assert_eq(m.get_shader_parameter("reveal_cell"), -1.0)
	t._on_hex_cleaned(31, -center, BigNum.zero())
	assert_eq(t._wipe_cell, -1)
	var crew := center + Vector3.RIGHT * 16.0
	t._on_hex_cleaned(9, crew, BigNum.zero())
	assert_eq(slab.get_shader_parameter("reveal_from"), crew)
	t._on_hex_cleaned(5, center, BigNum.zero())
	assert_eq(road.get_shader_parameter("reveal_cell"), 5.0)
	Settings.reduced_motion = true
	t._advance_wipe(0.03)
	t._on_hex_cleaned(8, center, BigNum.zero())
	assert_eq(t._wipe_cell, -1)
	assert_eq(slab.get_shader_parameter("reveal_cell"), -1.0)
	Settings.reduced_motion = reduced
	remove_child(t)
