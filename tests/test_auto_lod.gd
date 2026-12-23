extends GutTest
## art/auto_lod.gd: meshes made in code get simpler versions for far away, in place.


func before_each() -> void:
	AutoLod.always = true


func after_each() -> void:
	AutoLod.finish()
	AutoLod.always = false


func _ball(rings: int = 32) -> Array:
	var s := SphereMesh.new()
	s.radial_segments = 48
	s.rings = rings
	return s.get_mesh_arrays()


func _mesh(surfaces: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for i: int in surfaces.size():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces[i])
		m.surface_set_name(i, "part%d" % i)
		m.surface_set_material(i, StandardMaterial3D.new())
	return m



func _tris(m: ArrayMesh) -> int:
	return AutoLod.triangles(m.surface_get_arrays(0))


func test_the_full_version_stays_and_simpler_ones_join_it() -> void:
	var a: Array = _ball()
	var got: Dictionary = AutoLod.lods(a)
	assert_gt(got.size(), 1)
	var last: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	for edge: float in got:
		assert_gt(edge, 0.0)
		assert_lt((got[edge] as PackedInt32Array).size(), last, "each version is simpler than the one before")
		last = (got[edge] as PackedInt32Array).size()
	var m := _mesh([a])
	var before: int = _tris(m)
	AutoLod.later(m, [a])
	AutoLod.finish()
	assert_eq(_tris(m), before, "up close nothing changes")


func test_names_materials_and_overrides_stay() -> void:
	var parts: Array = [_ball(), _ball(2)]
	var m := _mesh(parts)
	var mats: Array = [m.surface_get_material(0), m.surface_get_material(1)]
	var node := MeshInstance3D.new()
	node.mesh = m
	var paint := StandardMaterial3D.new()
	node.set_surface_override_material(1, paint)
	add_child_autofree(node)
	AutoLod.later(m, parts)
	AutoLod.finish()
	assert_eq(m.get_surface_count(), 2)
	assert_eq([m.surface_get_name(0), m.surface_get_name(1)], ["part0", "part1"])
	assert_eq([m.surface_get_material(0), m.surface_get_material(1)], mats)
	assert_eq(node.get_surface_override_material(1), paint)
	assert_false(m.is_blocking_signals())


func test_custom_channels_keep_their_packing() -> void:
	var a: Array = _ball()
	var c := PackedFloat32Array()
	c.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4)
	c.fill(0.25)
	a[Mesh.ARRAY_CUSTOM0] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var was: int = m.surface_get_format(0)
	AutoLod.later(m, [a])
	AutoLod.finish()
	assert_eq(m.surface_get_format(0), was)


func test_loose_triangles_get_shared_corners() -> void:
	var st := SurfaceTool.new()
	st.create_from_arrays(_ball())
	st.deindex()
	var loose: Array = st.commit_to_arrays()
	assert_null(loose[Mesh.ARRAY_INDEX])
	var m := _mesh([loose])
	var before: int = _tris(m)
	AutoLod.later(m, [loose])
	AutoLod.finish()
	assert_not_null(m.surface_get_arrays(0)[Mesh.ARRAY_INDEX])
	assert_eq(_tris(m), before)


func test_a_shadow_mesh_may_be_coarse_up_close() -> void:
	var a: Array = _ball()
	var m := _mesh([a])
	AutoLod.later(m, [a], 0.035)
	AutoLod.finish()
	assert_lt(_tris(m), AutoLod.triangles(a))
	assert_almost_eq(m.get_aabb().size.y, 1.0, 0.07)


func test_small_meshes_and_freed_ones_are_left_out() -> void:
	var small: Array = BoxMesh.new().get_mesh_arrays()
	AutoLod.later(_mesh([small]), [small])
	assert_eq(AutoLod._todo.size(), 0)
	var a: Array = _ball()
	AutoLod.later(_mesh([a]), [a])  # nobody keeps it
	AutoLod.finish()
	assert_eq(AutoLod._todo.size(), 0)


func test_it_happens_by_itself_within_a_few_frames() -> void:
	var st := SurfaceTool.new()
	st.create_from_arrays(_ball())
	st.deindex()
	var loose: Array = st.commit_to_arrays()
	var m := _mesh([loose])
	AutoLod.later(m, [loose])
	for i: int in 300:
		if AutoLod._todo.is_empty():
			break
		await get_tree().process_frame
	assert_not_null(m.surface_get_arrays(0)[Mesh.ARRAY_INDEX])
	assert_false(get_tree().process_frame.is_connected(AutoLod.pump), "nothing left to do every frame")


func test_a_merge_in_squares_keeps_every_triangle() -> void:
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = _mesh([BoxMesh.new().get_mesh_arrays()])
	var places: Array = []
	for x: int in 4:
		places.append(Transform3D(Basis.IDENTITY, Vector3(x * 30.0 + 1.0, 0, 0)))
	batch.set_meta(LowMerge.META, places)
	add_child_autofree(batch)
	for square: float in [0.0, 30.0]:
		var low := LowMerge.new()
		low.cell_m = square
		add_child_autofree(low)
		low.add(batch)
		low.build()
		for i: int in 300:
			if low._made.size() and low._made.all(func(n: MeshInstance3D) -> bool: return n.mesh != null):
				break
			await get_tree().process_frame
		assert_eq(low._made.size(), 1 if square == 0.0 else 4)
		var n: int = 0
		for made: MeshInstance3D in low._made:
			n += _tris(made.mesh)
		assert_eq(n, 48)
