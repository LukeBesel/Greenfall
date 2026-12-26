extends GutTest
## The animals' file (tools/bake_fauna.gd) holds what the code models now. If this fails after a
## change to an animal, run: godot --headless --path . -s tools/bake_fauna.gd


func test_the_file_matches_the_models() -> void:
	_check(FaunaModels.BAKED, Array(FaunaModels.IDS))


func test_each_planets_own_file_matches_its_models() -> void:
	for pid: String in PlanetCfg.ids(true):
		var ids: Array = FaunaModels.own_ids(pid)
		if not ids.is_empty():
			_check(FaunaModels.OWN_BAKED % pid, ids)
	pass_test("every planet with models of its own was read")


func _check(path: String, ids: Array) -> void:
	var made: Dictionary = load(path).get_meta("meshes")
	assert_eq(made.keys(), ids)
	for id: String in ids:
		var got: Mesh = made[id]
		var want: Mesh = FaunaModels.build(id)
		assert_eq(got.get_surface_count(), want.get_surface_count(), id)
		assert_eq(got.surface_get_material(0) == null, want.surface_get_material(0) == null, id + ": material")
		if want is ArrayMesh:
			assert_eq((got as ArrayMesh).surface_get_format(0), (want as ArrayMesh).surface_get_format(0), id)
		assert_true(got.get_aabb().is_equal_approx(want.get_aabb()), id + ": size")
		var a: Array = got.surface_get_arrays(0)
		var b: Array = want.surface_get_arrays(0)
		for k: int in Mesh.ARRAY_MAX:
			assert_true(_same(a[k], b[k]), "%s: array %d" % [id, k])
		for k: String in ["col", "nrm"]:  # without its painted skin an animal is drawn in the colours of its masks
			assert_eq(_picture(got, k), _picture(want, k), "%s: its skin's picture %s" % [id, k])


## The file of a sculpted animal's skin picture, as FaunaModels.skinned leaves it on the mesh ("" none).
func _picture(m: Mesh, key: String) -> String:
	var t: Texture2D = m.get_meta(key, null) as Texture2D
	return t.resource_path if t else ""


## Equal, or apart by a rounding: another processor's sine differs in the last digit.
func _same(a: Variant, b: Variant) -> bool:
	if a == b:
		return true
	if typeof(a) != typeof(b) or a == null or a.size() != b.size() or a is PackedInt32Array:
		return false
	for i: int in a.size():
		var off: float = absf(a[i] - b[i]) if a[i] is float else (0.0 if a[i].is_equal_approx(b[i]) else (1.0 if a[i] is Color else a[i].distance_to(b[i])))
		if off > 0.0005:  # packed normals differ by up to 0.00013 between a Mac and the cloud
			return false
	return true
