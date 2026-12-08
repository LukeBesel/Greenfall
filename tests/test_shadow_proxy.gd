extends GutTest
## [perf] ShadowProxy (art/shadow_proxy.gd): a mesh's shadow drawn from one merged surface casts the
## same triangles (only the draw count changes), surfaces whose material shapes their shadow keep
## it, and Lumi's rig stays inside the art budget's 64 shadow-casting surfaces.


func _two_material_box(second: Material = null) -> ArrayMesh:
	var am := ArrayMesh.new()
	var a := StandardMaterial3D.new()
	var b: Material = second if second else StandardMaterial3D.new()
	var box := BoxMesh.new()
	var pr := PrismMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.surface_get_arrays(0))
	am.surface_set_material(0, a)
	var arr: Array = pr.surface_get_arrays(0)
	var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i: int in pv.size():
		pv[i] += Vector3(0, 1, 0)
	arr[Mesh.ARRAY_VERTEX] = pv
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(1, b)
	return am


func _tri_points(mesh: Mesh, surfaces: Array) -> Array:
	var out: Array = []
	for s: int in surfaces:
		var arr: Array = mesh.surface_get_arrays(s)
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(pv.size()))
		for i: int in range(0, idx.size(), 3):
			var t: Array = [pv[idx[i]].snapped(Vector3.ONE * 0.0001), pv[idx[i + 1]].snapped(Vector3.ONE * 0.0001), pv[idx[i + 2]].snapped(Vector3.ONE * 0.0001)]
			out.append(str(t))
	out.sort()
	return out


func test_merged_shadow_has_the_same_triangles() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _two_material_box()
	mi.layers = 5
	mi.visibility_range_end = 40.0
	add_child_autofree(mi)
	var p: MeshInstance3D = ShadowProxy.apply(mi)
	assert_not_null(p)
	assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the mesh no longer casts itself")
	assert_eq(p.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert_eq(p.get_parent(), mi, "follows its mesh's transform and visibility")
	assert_eq(p.mesh.get_surface_count(), 1, "two opaque materials: one shadow surface")
	assert_eq(p.layers, mi.layers)
	assert_almost_eq(p.visibility_range_end, 40.0, 0.001)
	assert_eq(_tri_points(p.mesh, [0]), _tri_points(mi.mesh, [0, 1]), "same triangles in the same place")
	assert_null(ShadowProxy.apply(mi), "applied once")
	assert_true(PropColliders._see_through(p), "collider fitting skips a proxy")
	ShadowProxy.remove(mi)
	assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "remove() gives the shadow back")


func test_alpha_tested_surface_keeps_its_material() -> void:
	var cut := StandardMaterial3D.new()
	cut.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var mi := MeshInstance3D.new()
	mi.mesh = _two_material_box(cut)
	add_child_autofree(mi)
	# Two surfaces in, two out (merged + kept): nothing gained, so nothing changes.
	assert_null(ShadowProxy.apply(mi))
	assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var pm: ArrayMesh = ShadowProxy.proxy_mesh(mi.mesh, [mi.get_active_material(0), cut] as Array[Material])
	assert_eq(pm.get_surface_count(), 2)
	assert_eq(pm.surface_get_material(1), cut, "the alpha-tested surface casts with its own material")


func test_which_materials_merge() -> void:
	assert_true(ShadowProxy.simple(null))
	assert_true(ShadowProxy.simple(StandardMaterial3D.new()))
	var two := StandardMaterial3D.new()
	two.cull_mode = BaseMaterial3D.CULL_DISABLED
	assert_false(ShadowProxy.simple(two), "double-sided")
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	assert_false(ShadowProxy.simple(glass), "alpha blended (casts nothing now: stays as it is)")
	var hero := ShaderMaterial.new()
	hero.shader = preload("res://art/shaders/hero_paint.gdshader")
	assert_true(ShadowProxy.simple(hero), "the hero paint reads VERTEX but does not move it")
	var head := "shader_type spatial;\n"
	assert_true(ShadowProxy.simple_code(head + "varying vec3 p; void vertex() { p = VERTEX; }"))
	assert_false(ShadowProxy.simple_code(head + "void vertex() { VERTEX.y += 1.0; }"))
	assert_false(ShadowProxy.simple_code(head + "void vertex() { VERTEX = VERTEX * 2.0; }"))
	assert_false(ShadowProxy.simple_code(head + "void vertex() { wobble(VERTEX); }"))
	assert_false(ShadowProxy.simple_code(head + "void fragment() { if (UV.x > 0.5) { discard; } }"))
	assert_false(ShadowProxy.simple_code(head + "void fragment() { ALPHA = 0.5; }"))
	assert_false(ShadowProxy.simple_code("shader_type spatial;\nrender_mode cull_disabled;\nvoid fragment() {}"))
	assert_true(ShadowProxy.simple_code(head + "// ALPHA = 0.5; discard;\nvoid fragment() { ALBEDO = vec3(1.0); }"), "comments don't count")


func test_lumi_rig_shadow_budget() -> void:
	var m := PatchModel.new()
	add_child_autofree(m)
	var casting: int = 0
	var visible_surf: int = 0
	var proxies: int = 0
	for n: Node in m.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casting += mi.mesh.get_surface_count()
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			proxies += 1
			var src: MeshInstance3D = mi.get_parent()
			assert_eq(_tri_points(mi.mesh, range(mi.mesh.get_surface_count())), _tri_points(src.mesh, range(src.mesh.get_surface_count())), "%s: the same triangles cast" % src.name)
		else:
			visible_surf += mi.mesh.get_surface_count()
	assert_gt(proxies, 10, "the multi-material parts have proxies")
	assert_lte(casting, 64, "art budget: at most 64 shadow-casting surfaces (was 95)")
	# The far proxy merges the rig itself, never the shadow proxies.
	var lod := LumiLod.new()
	add_child_autofree(lod)
	lod.setup(m, func() -> Vector3: return Vector3(0, 100, 0))
	assert_eq(int(lod.stats["surfaces_in"]), visible_surf, "LumiFar is built from the visible rig only")
	for n: Node in m.find_children(ShadowProxy.NAME, "MeshInstance3D", true, false):
		assert_almost_eq((n as MeshInstance3D).visibility_range_end, LumiLod.SWITCH_M, 0.01, "no rig shadow past the far switch")
