extends GutTest
## [p_seas] Tidewell + Rime hub-site art pass: the hull loft faces outward, structures carry
## colliders (skimmers and Lumi stop at hulls, legs and cabins), Rime site prefabs build and
## restage with the same API shape as TideSite.


func _outward(m: Mesh) -> Vector2i:
	var a: Array = m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var good: int = 0
	var bad: int = 0
	for t: int in range(0, v.size(), 3):
		var g: Vector3 = (v[t + 2] - v[t]).cross(v[t + 1] - v[t])
		if g.length() < 1e-9:
			continue
		if g.dot(n[t]) > 0.0:
			good += 1
		else:
			bad += 1
	return Vector2i(good, bad)


func test_kit_meshes_face_outward() -> void:
	for m: Mesh in [TideProps.hull_mesh(40.0, 10.0, 5.0), TideProps.hull_mesh(6.5, 2.4, 1.3, 0.5, 1.6, 0.2)]:
		var s: Vector2i = _outward(m)
		assert_gt(s.x, 0)
		assert_eq(s.y, 0, "no inside-out triangles")


func _bodies(n: Node, layer: int) -> int:
	var c: int = 0
	for b: Node in n.find_children("*", "StaticBody3D", true, false):
		if (b as StaticBody3D).collision_layer & layer:
			c += 1
	return c


func test_tidewell_structures_are_solid() -> void:
	for id: String in ["wreck", "dredge_rig", "hub_raft"]:
		var root := Node3D.new()
		add_child_autofree(root)
		var s: TideSite = TideSite.place(id, root, 0, 0.0)
		assert_gt(_bodies(s, PhysLayers.PROP), 2, id + " has PROP colliders")
	var r2 := Node3D.new()
	add_child_autofree(r2)
	var raft: TideSite = TideSite.place("hub_raft", r2, 0, 0.0)
	assert_gt(_bodies(raft, PhysLayers.WORLD), 2, "raft decks and slipway are walkable")


func test_skimmer_ray_hits_the_wreck_hull() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	TideSite.place("wreck", root, 0, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(-40, 0.5, 0), Vector3(40, 0.5, 0), PhysLayers.PROP)
	var hit: Dictionary = space.intersect_ray(q)
	assert_false(hit.is_empty(), "a skimmer at sea level runs into the hull")


func test_rime_sites_build_and_restage() -> void:
	for id: String in RimeHubSite.SITES:
		var root := Node3D.new()
		add_child_autofree(root)
		root.position = Vector3(300, 12, -80)
		var s: RimeHubSite = RimeHubSite.place(id, root, 0, 0.0)
		assert_true((s._groups["ruin"] as Node3D).visible, id + " ruined")
		assert_false((s._groups["green"] as Node3D).visible)
		assert_gt(_bodies(s, PhysLayers.WORLD), 0, id + " ice is walkable")
		assert_gt(_bodies(s, PhysLayers.PROP), 0, id + " structures are solid")
		s.set_state(1, 1.0)
		assert_true((s._groups["green"] as Node3D).visible, id + " restored")
		assert_false((s._groups["ruin"] as Node3D).visible)
		s.set_state(2, 1.0)
		assert_true((s._groups["future"] as Node3D).visible)


func test_kit_state_follows_restoration() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var s: TideSite = TideSite.place("wreck", root, 0, 0.0)
	assert_eq(str(s._mats.get("_kit_state", "")), "broken", "ruined wreck: kit broken state")
	assert_gt((s._mats["_kit_always"] as Array).size(), 0, "structures are kit meshes")
	s.set_state(1, 1.0)
	assert_eq(str(s._mats["_kit_state"]), "restored")
	s.set_state(1, 0.3)
	assert_eq(str(s._mats["_kit_state"]), "repaired")


func test_rime_ice_patch_faces_up() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var s: RimeHubSite = RimeHubSite.place("hub_camp", root, 0, 0.0)
	var mi: MeshInstance3D = s.find_child("SiteIce", true, false) as MeshInstance3D
	var a: Array = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var up: int = 0
	var edges := {}
	for t in range(0, idx.size(), 3):
		var g: Vector3 = (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]])
		if g.y > 0.0:
			up += 1
		for j in 3:
			var u := idx[t + j]
			var w := idx[t + (j + 1) % 3]
			var edge := Vector2i(mini(u, w), maxi(u, w))
			edges[edge] = int(edges.get(edge, 0)) + 1
	assert_eq(up * 3, idx.size(), "all faces point up including ring transitions")
	assert_lte(v.size(), 3841, "stay within original mesh budget")
	var broken := 0
	for edge: Vector2i in edges:
		var on_rim := Vector2(v[edge.x].x, v[edge.x].z).length() > s.radius - 0.01 and Vector2(v[edge.y].x, v[edge.y].z).length() > s.radius - 0.01
		if edges[edge] != (1 if on_rim else 2):
			broken += 1
	assert_eq(broken, 0, "only the outside rim can have unpaired edges")


func test_hull_faces_the_camera_from_outside_on_both_beams_and_stern() -> void:
	# Generated normals agree with winding even on an inside-out surface.
	# Test actual facing at an amidships slice and the flat transom.
	var mesh := TideProps.hull_mesh(52.0, 12.0, 6.0, 3.0, 11.0, 1.4)
	var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var checked := {}
	for i in range(0, v.size(), 3):
		var center := (v[i] + v[i + 1] + v[i + 2]) / 3.0
		var facing := (v[i + 2] - v[i]).cross(v[i + 1] - v[i])
		if facing.length_squared() < 0.000001:
			continue
		if absf(center.z) < 4 and absf(center.x) > 5.9 and center.y > 3:
			assert_gt(facing.x * center.x, 0.0, "hull side faces the sea")
			checked[signf(center.x)] = true
		if is_equal_approx(center.z, -26.0):
			assert_lt(facing.z, 0.0, "transom faces aft")
			checked["stern"] = true
	assert_eq(checked.size(), 3)


func test_tidewell_beds_grow_only_after_restoration_and_share_a_mesh() -> void:
	var blade_mesh: Mesh
	for id: String in ["wreck", "hub_raft"]:
		var root := Node3D.new()
		add_child_autofree(root)
		var site := TideSite.place(id, root, 0, 0.0, {"water_radius": 52.5})
		assert_eq(site.ocean_mat.get_shader_parameter("site_radius"), 52.5)
		var beds := site.find_children("SaltGrass*", "MultiMeshInstance3D", true, false)
		assert_gt(beds.size(), 0)
		for bed: MultiMeshInstance3D in beds:
			assert_false(bed.is_visible_in_tree())
			if not blade_mesh:
				blade_mesh = bed.multimesh.mesh
			assert_same(bed.multimesh.mesh, blade_mesh)
			assert_gt(bed.multimesh.instance_count, 0)
		for stage in [1, 2, 0]:
			site.set_state(stage, float(stage > 0))
			for bed: MultiMeshInstance3D in beds:
				assert_eq(bed.is_visible_in_tree(), stage > 0)


func test_ore_barge_soil_ridges_face_up_and_meet_the_fill() -> void:
	var bed := TideProps.soil_ridges()
	var v: PackedVector3Array = bed[0]
	var n: PackedVector3Array = bed[1]
	var idx: PackedInt32Array = bed[4]
	var bounds := AABB(v[0], Vector3.ZERO)
	for i in v.size():
		bounds = bounds.expand(v[i])
		if n[i].y <= 0 or (absf(v[i].x) > 3.7 or absf(v[i].z) > 2.4) and v[i].y >= 0:
			fail_test("Inverted surface or exposed rim at %s" % v[i])
			return
	for i in range(0, idx.size(), 3):
		var a := v[idx[i]]
		if (v[idx[i + 2]] - a).cross(v[idx[i + 1]] - a).y <= 0:
			fail_test("Soil triangle faces down")
			return
	assert_gt(bounds.size.y, 0.15)
	assert_lt(bounds.size.y, 0.26)
	assert_lt(bounds.size.x, 7.6)
	assert_lt(bounds.size.z, 5.2)


func test_rime_snow_and_cracks_stay_in_the_site_frame() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	root.transform = Transform3D(Basis(Vector3.RIGHT, 1.12), Vector3(80, 20, -200))
	var site := RimeHubSite.place("hub_camp", root)
	for angle in [0.0, 1.57]:
		root.rotate_z(angle)
		site.force_update_transform()
		for key in ["frost", "ice", "clear"]:
			var mat := site._ice_mat(key)
			assert_true(mat.get_shader_parameter("site_local"))
			var frame: Transform3D = mat.get_shader_parameter("site_from_world")
			assert_true((frame * site.global_transform).is_equal_approx(Transform3D.IDENTITY), key)


func test_rime_floes_reuse_closed_outward_facing_geometry() -> void:
	var site := RimeHubSite.new()
	autofree(site)
	for i in 6:
		var mesh := site._floe(i)
		assert_same(mesh, site._floe(i + 6))
		var vertices := mesh.get_faces()
		assert_eq(vertices.size(), 36 * 3)
		for j in range(0, vertices.size(), 3):
			var a := vertices[j]
			var normal := (vertices[j + 2] - a).cross(vertices[j + 1] - a)
			if normal.dot(a) <= 0.0:
				fail_test("Inward or empty face in floe %d" % i)
				return


func test_rime_debris_skips_ice_and_anchor_spaces_without_rerolling_the_layout() -> void:
	var site := RimeHubSite.new()
	autofree(site)
	var heap: Array[Transform3D] = []
	site._ice_bounds.append(AABB(Vector3(-1, 0.4, -1), Vector3(2, 1, 2)))
	site._keep.append(Vector3(5, 0, 1))
	site._rng.seed = 241
	site._place_debris(heap, Vector3(1.2, 0, 0), true)
	site._place_debris(heap, Vector3(5, 0, 0))
	assert_eq(heap.size(), 0)
	site._place_debris(heap, Vector3(10, 0, 0))
	assert_eq(heap.size(), 1)
	var expected := RandomNumberGenerator.new()
	expected.seed = 241
	expected.randf()
	expected.randf_range(-0.5, 0.5)
	expected.randf()
	expected.randf()
	assert_eq(site._rng.state, expected.state)


func test_snow_keeps_a_nonmetallic_surface_when_the_camp_rusts() -> void:
	var key := TideProps.m(null, "snow")
	var fresh := KitMat.for_key(key, "restored", true)
	assert_is(fresh, StandardMaterial3D)
	assert_same(KitMat.for_key(key, "broken", false), fresh)
	assert_same(KitMat.for_key(key, "repaired", true), fresh)
	assert_eq(fresh.get("metallic"), 0.0)
	assert_eq(fresh.get("uv1_triplanar"), true)


func test_rime_roof_snow_stays_inside_the_eaves_and_faces_the_sky() -> void:
	for phase: float in [-14.0, 8.0, 12.0]:
		var drift := RimeHubSite._roof_drift(2.5, 1.6, phase)
		var points: PackedVector3Array = drift[0]
		var normals: PackedVector3Array = drift[1]
		var top := 0.0
		for i in points.size():
			var p := points[i]
			if absf(p.x) >= 2.5 or absf(p.z) >= 1.6 or normals[i].y <= 0.0:
				fail_test("Clipped or inverted roof surface at %s" % p)
				return
			top = maxf(top, p.y)
		assert_gt(top, 0.25)
		assert_lt(top, 0.5)


func test_powering_rime_cabins_leaves_snowcat_glass_unlit() -> void:
	var pane := KitMat.for_key("windscreen", "restored", true)
	assert_same(pane, KitMat.for_key("windscreen", "broken", false))
	assert_eq(pane.get("emission_enabled"), false)
	assert_eq(KitMat.for_key("glass", "restored", true).get("emission_enabled"), true)


func test_rime_tank_shell_faces_out_and_fits_existing_skid_clearance() -> void:
	for size: Vector2 in [Vector2(6, 1), Vector2(5, 0.9), Vector2(4, 0.9)]:
		var shell := RimeHubSite._tank_shell(size.x, size.y)
		var points: PackedVector3Array = shell[0]
		var indices: PackedInt32Array = shell[4]
		var center := Vector3.UP * (size.x * 0.5)
		assert_gt(indices.size(), 0)
		assert_true(points.has(Vector3.ZERO))
		assert_true(points.has(center * 2.0))
		for i in range(0, indices.size(), 3):
			var a := points[indices[i]]
			var b := points[indices[i + 1]]
			var c := points[indices[i + 2]]
			if (c - a).cross(b - a).dot(a - center) <= 0.0:
				fail_test("Inside-out tank face near %s" % a)
				return
			if Vector2(a.x, a.z).length() > size.y + 0.0001 or a.y < 0.0 or a.y > size.x:
				fail_test("Tank shell extends past the skid at %s" % a)
				return


func test_springs_steam_moves_with_the_site_and_shares_its_billboard() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var site := RimeHubSite.place("hub_springs", root, 0, 0.0)
	assert_eq(site._pools_mi.size(), 3)
	assert_gte(site._steam.size(), site._pools_mi.size())
	for plume in site._steam:
		assert_false(plume.emitting)
		assert_true(plume.local_coords)
		assert_eq(plume.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_same(plume.mesh, site._steam[0].mesh)
	site.set_state(1, 1.0)
	for plume in site._steam:
		assert_true(plume.emitting)


func test_lantern_ice_stays_under_the_huts_and_excludes_scattered_junk() -> void:
	for layout in [0, 1]:
		var root := Node3D.new()
		add_child_autofree(root)
		var site := RimeHubSite.place("hub_lake", root, 0, 0.0, {"variant": layout})
		var ice := site.find_child("LanternIce", true, false) as MeshInstance3D
		assert_not_null(ice)
		var mat := ice.material_override as ShaderMaterial
		assert_true(mat.get_shader_parameter("lake_ice"))
		assert_almost_eq(ice.rotation.y, RimeBases.Y(site, 0.0), 0.001)
		var height := ice.position.y + 0.5 * ice.scale.y
		assert_between(height, 0.02, 0.06, "avoid covering Lumi's feet")
		for angle in 12:
			var a := angle * TAU / 12.0
			var edge := ice.transform * Vector3(0.49 * cos(a), 0, 0.49 * sin(a))
			assert_true(site._on_deck(edge), "leave the lake clear")
		site.set_state(1, 1.0)
		assert_false(ice in site._pools_mi, "restoration only thaws the hot springs")


func test_hotbed_leaves_face_out_on_both_sides_of_the_fold() -> void:
	var blade := RimeBases._leaf_blade()
	var v: PackedVector3Array = blade[0]
	var normals: PackedVector3Array = blade[1]
	var indices: PackedInt32Array = blade[4]
	assert_gt(indices.size(), 0)
	for t: int in range(0, indices.size(), 3):
		var i := indices[t]
		var face := (v[indices[t + 2]] - v[i]).cross(v[indices[t + 1]] - v[i])
		assert_gt(face.dot(normals[i]), 0.0, "no collapsed or inverted leaf faces")
	for i: int in range(v.size() >> 1):
		var opposite := i + (v.size() >> 1)
		assert_eq(v[i], v[opposite])
		assert_eq(normals[i], -normals[opposite])
