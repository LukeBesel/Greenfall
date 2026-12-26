extends GutTest
## [planet-anvil] Anvil's env applies headless on a bare stub world (no view, sky or hub), the
## registry entry is complete, the junk set keeps types and counts, and the pure helpers hold.

var field: HexField


func before_each() -> void:
	var layout := CityLayout.new(4471, 150.0, true)
	field = HexField.new(9, 3.2, 4471, layout)


func _types() -> Array:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	return types


func test_registry_entry_is_complete() -> void:
	var e: Dictionary = AnvilEnv.planet_entry()
	for k: String in ["id", "name", "world_type", "env", "sky", "fog", "sun", "ambient", "palette", "junk_tint", "music_mood"]:
		assert_true(e.has(k), "data/planets.json anvil lacks " + k)
	assert_true(ResourceLoader.exists(str(e.get("env", ""))))


func test_junk_swap_keeps_types_and_counts() -> void:
	var plain := HexField.new(9, 3.2, 4471, CityLayout.new(4471, 150.0, true))
	plain.generate(_types(), Vector2i(6, 12))
	AnvilEnv.prepare_field(field)
	field.generate(_types(), Vector2i(6, 12))
	assert_eq(field.biome, AnvilEnv.BIOME)
	assert_eq(field.piece_count(), plain.piece_count())
	var swapped: int = 0
	for pid: int in field.piece_count():
		assert_eq(field.piece_type[pid], plain.piece_type[pid])
		if field.piece_model[pid] != plain.piece_model[pid]:
			swapped += 1
	assert_gt(swapped, 0, "some junk should take Anvil's rusty models")


func test_restore_and_stages() -> void:
	assert_eq(AnvilEnv.restore_of({}), 0.0)
	assert_almost_eq(AnvilEnv.restore_of({1: 5, 2: 0}), 0.5, 0.001)
	assert_almost_eq(AnvilEnv.restore_of({1: 5, 2: 5}), 1.0, 0.001)
	assert_true(AnvilEnv.stage_visible("ruin", 1))
	assert_false(AnvilEnv.stage_visible("ruin", 2))
	assert_false(AnvilEnv.stage_visible("future", 3))
	assert_true(AnvilEnv.stage_visible("future", 5))
	assert_true(AnvilEnv.stage_visible("always", 4))


func test_applies_on_stub_world() -> void:
	field.generate(_types(), Vector2i(6, 12))
	var w := Node3D.new()
	add_child_autofree(w)
	AnvilEnv.apply(w, field, {})
	var env: AnvilEnv = w.get_node_or_null("AnvilEnv")
	assert_not_null(env)
	assert_gt(env.find_children("Terrain*", "MeshInstance3D", true, false).size(), 0)
	assert_not_null(env.find_child("CoreShaft", true, false))
	assert_eq(env.stacks.size(), 7)
	# The pit is a hole in the terrain; the field stays flat.
	assert_lt(env.height(env.pit_c.x, env.pit_c.z), -100.0)
	assert_eq(env.gy(Vector3(5, 0, 5)), 0.0)
	env.set_level(5, false)
	assert_true((env.groups["future"] as Node3D).visible)
	assert_false((env.groups["ruin"] as Node3D).visible)
	var s: Dictionary = env.suns()
	assert_true(s.has("a") and s.has("b"), "two suns")
	assert_lt(float(s["b"]["size"]), float(s["a"]["size"]))


func _visible_trash(site: Node) -> int:
	var n: int = 0
	for mmi: Node in site.find_children("Trash_*", "MultiMeshInstance3D", true, false):
		n += (mmi as MultiMeshInstance3D).multimesh.visible_instance_count
	return n


func test_sites_build_ruined_and_restored() -> void:
	var reg: Array = AnvilEnv.planet_entry().get("sites", [])
	assert_eq(reg.size(), AnvilSites.SITES.size(), "every site is in data/planets.json")
	for id: String in AnvilSites.SITES:
		var a := Node3D.new()
		add_child(a)
		var ruined: Node3D = AnvilSites.build(a, id, 1, 0.0)
		assert_not_null(ruined.get_node_or_null("Ground"), id + " has its own ground patch")
		assert_gt(_visible_trash(ruined), 50, id + " is trashed when ruined")
		assert_eq(ruined.find_children("Plants_*", "", true, false).size(), 0)
		# Release each complete site before constructing the next one.
		a.free()
		var b := Node3D.new()
		add_child(b)
		var fixed: Node3D = AnvilSites.build(b, id, 5, 1.0)
		assert_eq(_visible_trash(fixed), 0, id + " is cleared when restored")
		assert_gt(fixed.find_children("Plants_*", "", true, false).size(), 0, id + " is planted when restored")
		# Locally flat: nothing sits far below the site root.
		for mi: Node in fixed.find_children("*", "MeshInstance3D", true, false):
			assert_gt((mi as MeshInstance3D).global_position.y, -10.0)
		b.free()


func test_canteen_entry_has_grounded_steps_and_no_glass_across_door() -> void:
	var b := KitMesh.Builder.new()
	var root := Node3D.new()
	AnvilHubs.canteen(b, root, Transform3D.IDENTITY, "CANTEEN")
	root.free()
	var front_glass := false
	for v: Vector3 in b.surf["sash"][0]:
		if v.z > 4.49:
			front_glass = true
			assert_true(absf(v.x) > 0.75 or v.y > 3.01, "keep the door and lintel clear")
	assert_true(front_glass)
	var foot := INF
	var top := -INF
	for v: Vector3 in b.surf["concrete"][0]:
		if absf(v.x) <= 0.76 and v.z > 4.7 and v.y < 1.0:
			foot = minf(foot, v.y)
			top = maxf(top, v.y)
	assert_almost_eq(foot, 0.0, 0.01, "steps meet the pavement")
	assert_almost_eq(top, 0.5, 0.01, "steps meet the threshold")


func test_sash_shares_one_material_and_only_lights_intact_powered_rooms() -> void:
	var panes := KitMesh.Builder.new(555)
	for i: int in 2:
		AnvilHubs.window(panes, Transform3D(Basis(), Vector3.RIGHT * i * 3.0), Vector2(1.6, 2.4), false)
	var surface: Array = panes.surf["sash"]
	assert_eq(surface[0].size(), 8, "four vertices per pane")
	assert_eq(surface[4].size(), 12, "two triangles per pane")
	assert_ne(surface[2][0].b, surface[2][4].b, "window shades vary in a single batch")
	var lit := KitMat.for_key("sash", "restored", true) as ShaderMaterial
	assert_same(lit, KitMat.for_key("sash", "repaired", true))
	assert_true(lit.get_shader_parameter("powered"))
	assert_false(KitMat.sash(true, "broken").get_shader_parameter("powered"))
	assert_false(KitMat.sash(false, "restored").get_shader_parameter("powered"))


func test_site_soil_keeps_up_with_plants_without_changing_earned_cleanup() -> void:
	var kit := AnvilEnv.kit()
	AnvilSites._apply_site_recovery(kit, 1, 0.0)
	assert_eq(kit.terrain_mat.get_shader_parameter("restore"), 0.0)
	AnvilSites._apply_site_recovery(kit, 5, 0.0)
	var built: float = kit.terrain_mat.get_shader_parameter("restore")
	assert_gt(built, 0.55, "built yards reach meadow growth alongside planted tufts")
	assert_eq(kit.restore, 0.0)
	var heap: float = kit.slag_mat.get_shader_parameter("restore")
	assert_between(heap, 0.4, built, "the slag heaps come along with the ground, a little behind: left bare they were black patches")
	AnvilSites._apply_site_recovery(kit, 5, 1.0)
	var full: float = kit.terrain_mat.get_shader_parameter("restore")
	assert_gt(full, built)
	assert_lt(full, 1.0)
	assert_eq(kit.restore, 1.0)
	kit.free()


func test_planting_height_matches_triangles_across_the_dust_patch() -> void:
	var kit := AnvilEnv.kit()
	var root := Node3D.new()
	root.set_meta("yard_centre", Vector3(17, 0, 2))
	AnvilSites.ground_patch(kit, root, 48.0, 555)
	var surface: AnvilSites.PlantingSurface = root.get_meta("planting_surface")
	var ground := root.get_node("Ground") as MeshInstance3D
	var faces := ground.mesh.get_faces()
	var error := 0.0
	var flat_error := 0.0
	for i: int in range(0, faces.size(), 3):
		var p := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		error = maxf(error, absf(surface.height(p.x, p.z) - p.y))
		flat_error = maxf(flat_error, absf(-0.02 - p.y))
	assert_lt(error, 0.001)
	assert_gt(flat_error, 0.1)
	assert_false(is_finite(surface.height(60.0, 0.0)))
	AnvilSites.ground_cover(kit, root, 46.0, 13.0, 1.0, 655)
	assert_false(root.has_meta("planting_surface"))
	for name_: String in ["Plants_meadow", "Plants_flowers"]:
		var plants := root.get_node(name_) as MultiMeshInstance3D
		var mm := plants.multimesh
		if name_ == "Plants_flowers":
			assert_true(mm.use_colors, "Compatibility needs white instance color for petals")
		assert_gt(mm.instance_count, 0)
		if DisplayServer.get_name() == "headless":  # Dummy renderer cannot read back transforms.
			continue
		var worst := 0.0
		for i: int in mm.instance_count:
			var pos := mm.get_instance_transform(i).origin
			worst = maxf(worst, absf(surface.height(pos.x, pos.z) - pos.y - 0.035))
		assert_lt(worst, 0.001, name_)
	root.free()
	kit.free()


func test_switchyard_rails_end_at_posts_and_leave_the_gate_open() -> void:
	var b := KitMesh.Builder.new()
	AnvilHubs.switchyard_rail(b, Vector3.ZERO)
	var posts := {}
	for v: Vector3 in b.surf["dark_steel"][0]:
		posts[roundi(v.x)] = true
	assert_eq(posts.size(), 6)
	var joins := {}
	var crosses_gate := false
	var rails: PackedVector3Array = b.surf["steel"][0]
	var indices: PackedInt32Array = b.surf["steel"][4]
	for i: int in range(0, indices.size(), 3):
		var x0 := rails[indices[i]].x
		for k: int in 3:
			var v := rails[indices[i + k]]
			crosses_gate = crosses_gate or v.x * x0 < 0.0 or absf(v.x) < 2.99
			joins[roundi(v.x)] = true
	assert_false(crosses_gate)
	assert_eq(joins, posts, "both ends of each rail meet a post")


func test_quarry_benches_face_the_sky_and_support_lumi() -> void:
	var mesh := AnvilHubs.terraces_mesh([[9.0, 0.0], [15.0, 2.0], [22.0, 2.0], [34.0, 0.0]], deg_to_rad(232.0), 220)
	var faces := mesh.get_faces()
	# Check the actual triangle winding used for one-sided site collision.
	for i in range(0, faces.size(), 3):
		var normal := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		assert_gt(normal.y, 0.0, "Upper face %d points down" % i)


func test_quarry_spill_follows_the_wall_and_buries_its_edges() -> void:
	for height in [8.5, 10.5]:
		var profile := []
		for i in 9:
			profile.append([9.0 + i * 2.0, height * floorf(i / 2.0) / 4.0])
		var wall := AnvilHubs.terraces_mesh(profile, deg_to_rad(AnvilHubs.QUARRY_ARC_DEG), 220)
		var spill := AnvilHubs.slag_spill(wall, profile.size())
		var rock := wall.get_faces()
		var flow := spill.get_faces()
		assert_eq(flow.size(), 140 * 3)
		for j in 11:
			for i in 8:
				var quad := mini(j, 9) * 7 + mini(i, 6)
				var corner := (4 if i == 7 else 2) if j == 10 else (1 if i == 7 else 0)
				var offset := flow[quad * 6 + corner] - rock[((58 + j) * 8 + i) * 6]
				assert_almost_eq(Vector2(offset.x, offset.z).length(), 0.0, 0.001)
				if j == 0 or j == 10 or i == 0 or i == 7:
					assert_lt(offset.y, 0.0)
				elif j == 5:
					assert_gt(offset.y, 0.0)


func test_ship_loader_has_two_tracks_under_all_four_wheels() -> void:
	# Both loader offsets must keep a clear lane beneath the portal.
	for lx: float in [-6.0, 12.0]:
		var b := KitMesh.Builder.new()
		var origin := Vector3(lx, 0, -19)
		AnvilHubs.loader_running_gear(b, Transform3D(Basis.IDENTITY, origin))
		var rail_ends := {}
		var rail_height := 0.0
		for v: Vector3 in b.surf["steel"][0]:
			var p := v - origin
			if absf(p.x) < 19.0:
				continue
			rail_ends[Vector2i(signi(roundi(p.x)), signi(roundi(p.z)))] = true
			rail_height = maxf(rail_height, p.y)
			assert_lt(absf(absf(p.z) - 3.4), 0.101)
		assert_eq(rail_ends.size(), 4)
		assert_almost_eq(rail_height, 0.16, 0.001)
		var wheels := {}
		for v: Vector3 in b.surf["dark_steel"][0]:
			var p := v - origin
			if p.y > rail_height + 0.001:
				continue
			assert_almost_eq(p.y, rail_height, 0.001)
			assert_almost_eq(absf(p.x), 2.6, 0.001)
			assert_lt(absf(absf(p.z) - 3.4), 0.181)
			wheels[Vector2i(signi(roundi(p.x)), signi(roundi(p.z)))] = true
		assert_eq(wheels.size(), 4)


func test_dock_apron_hides_underlying_soil_until_the_outer_skirt() -> void:
	var kit := AnvilEnv.kit()
	var root := Node3D.new()
	AnvilSites.ground_patch(kit, root, 48.0, 666)
	var surface: AnvilSites.PlantingSurface = root.get_meta("planting_surface")
	var lowest := INF
	var skirt := INF
	for i in surface.heights.size():
		var ring := i % AnvilSites.PlantingSurface.RINGS
		if ring <= (AnvilSites.PlantingSurface.RINGS - 1) * 0.85:
			lowest = minf(lowest, surface.heights[i])
		if ring == AnvilSites.PlantingSurface.RINGS - 1:
			skirt = minf(skirt, surface.heights[i])
	assert_gt(lowest, -0.22)
	assert_lt(skirt, -0.22)
	root.free()
	kit.free()
