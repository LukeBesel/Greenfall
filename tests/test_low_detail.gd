extends GutTest
## systems/low_detail.gd and art/low_merge.gd: fewer draw calls on Low, the same picture.


func _box(size: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * size
	m.mesh = box
	add_child_autofree(m)
	return m


func test_small_things_stop_nearer_and_cast_no_shadow() -> void:
	var small := _box(0.3)
	var big := _box(6.0)
	LowDetail.trim(small)
	LowDetail.trim(big)
	assert_between(small.visibility_range_end, LowDetail.LEAST_M, 60.0)
	assert_eq(small.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_gt(big.visibility_range_end, 300.0)
	assert_eq(big.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func test_a_shorter_range_stays() -> void:
	var m := _box(1.0)
	m.visibility_range_end = 20.0
	LowDetail.trim(m)
	assert_eq(m.visibility_range_end, 20.0)


func test_a_batch_of_unknown_places_keeps_its_range() -> void:
	var g := MultiMeshInstance3D.new()
	g.multimesh = MultiMesh.new()
	g.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	g.multimesh.mesh = QuadMesh.new()
	g.visibility_range_end = 200.0
	add_child_autofree(g)
	LowDetail.trim(g)
	assert_eq(g.visibility_range_end, 200.0)


func test_a_part_goes_with_its_whole() -> void:
	var fin := _box(0.3)
	LowDetail.trim(fin, 3.0)
	assert_gt(fin.visibility_range_end, 100.0)
	assert_eq(fin.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _two_sided(second: Material) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for m: Material in [StandardMaterial3D.new(), second]:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	var g := MeshInstance3D.new()
	g.mesh = mesh
	add_child_autofree(g)
	return g


func test_one_shadow_for_all_surfaces_and_back() -> void:
	var g := _two_sided(StandardMaterial3D.new())
	assert_true(LowDetail.join_shadow(g))
	var twin: MeshInstance3D = g.get_node(LowDetail.TWIN)
	assert_eq(twin.mesh.get_surface_count(), 1)
	assert_eq(twin.mesh.get_faces().size(), g.mesh.get_faces().size())
	assert_eq(twin.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert_eq(g.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	LowDetail.part_shadow(g)
	assert_eq(g.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func test_see_through_and_moving_surfaces_keep_their_own() -> void:
	var leaves := StandardMaterial3D.new()
	leaves.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	var bush := MeshInstance3D.new()
	add_child_autofree(bush)
	var mesh := ArrayMesh.new()
	for m: Material in [StandardMaterial3D.new(), leaves]:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, SphereMesh.new().get_mesh_arrays())
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	bush.mesh = mesh
	assert_false(LowDetail.join_shadow(bush))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var lamp := _two_sided(glass)
	assert_true(LowDetail.join_shadow(lamp))
	assert_eq((lamp.get_node(LowDetail.TWIN) as MeshInstance3D).mesh.get_faces().size(), 36, "the glass casts none")
	assert_eq(LowDetail._side_of("shader_type spatial; void vertex() { VERTEX.x += 1.0; }"), -1)
	assert_eq(LowDetail._side_of("shader_type spatial; void vertex() { v = VERTEX; }"), BaseMaterial3D.CULL_BACK)


func test_batches_of_one_material_become_one_mesh() -> void:
	var was: int = Settings.quality
	Settings.quality = Settings.Quality.LOW
	var town := Node3D.new()
	add_child_autofree(town)
	var merged := LowMerge.new()
	town.add_child(merged)
	var paint := StandardMaterial3D.new()
	var batches: Array[MultiMeshInstance3D] = []
	for b: int in 3:
		var places: Array = []
		for i: int in b + 1:
			places.append(Transform3D(Basis.IDENTITY, Vector3(b * 10.0, 0, i * 5.0)))
		var g := MultiMeshInstance3D.new()
		g.multimesh = MultiMesh.new()
		g.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		g.multimesh.mesh = BoxMesh.new()
		g.material_override = paint
		g.set_meta(LowMerge.META, places)
		town.add_child(g)
		merged.add(g)
		batches.append(g)
	merged.build()
	assert_eq(merged.get_child_count(), 1)
	var mesh: Mesh = (merged.get_child(0) as MeshInstance3D).mesh
	assert_eq(mesh.get_faces().size(), 6 * 36)
	assert_eq(mesh.get_aabb(), AABB(Vector3(-0.5, -0.5, -0.5), Vector3(21, 1, 11)))
	assert_false(batches[0].visible)
	# A repair moves a piece: the merged mesh follows.
	(batches[0].get_meta(LowMerge.META) as Array).append(Transform3D(Basis.IDENTITY, Vector3(-20, 0, 0)))
	merged.refresh()
	await wait_until(func() -> bool: return merged._task < 0, 5.0)
	assert_eq((merged.get_child(0) as MeshInstance3D).mesh.get_faces().size(), 7 * 36)
	Settings.quality = Settings.Quality.HIGH
	merged._switch()
	assert_false(merged.visible)
	assert_true(batches[0].visible)
	Settings.quality = was


func test_a_tiny_part_of_the_pod_stays_for_thirty_metres() -> void:
	var cable := MeshInstance3D.new()
	add_child_autofree(cable)
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.05
	cable.mesh = box
	LowDetail.trim(cable, 4.0, LowDetail.NEAR_PART_M)
	assert_gte(cable.visibility_range_end, 30.0)
	assert_eq(cable.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


## Low joins the shadows of what stands in a yard only where a shadow is plainly its triangles. With the
## kit's shader moved into an include that brings another one, all of it counted as cut out.
func test_the_kits_shadows_are_plain_open_for_lumi_or_not() -> void:
	for path: String in ["kit_surface", "kit_surface_open", "kit_trim", "kit_trim_open"]:
		var code: String = (load("res://art/kit/%s.gdshader" % path) as Shader).code
		assert_eq(LowDetail._side_of(code), BaseMaterial3D.CULL_BACK, path)
	assert_eq(LowDetail._side_of("shader_type spatial;\n#define A\nvoid fragment() {\n#ifdef A\n\tdiscard;\n#endif\n}"), LowDetail.OWN)
	assert_eq(LowDetail._side_of("shader_type spatial;\nvoid fragment() {\n#ifdef A\n\tdiscard;\n#endif\n}"), BaseMaterial3D.CULL_BACK)
	assert_eq(LowDetail._side_of("shader_type spatial;\nvoid fragment() {\n\tif (UV.x > 0.5) {\n\t\tdiscard;\n\t}\n}"), LowDetail.OWN)
