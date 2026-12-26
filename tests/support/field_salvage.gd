extends GutTest
## Check the same packed meshes that the planet registers, including the
## worker's reduced budgets. The pickup keeps its slot and old economy data.


func check_field_mix(planet: String, district: Dictionary, ids: Array) -> void:
	var globe: Dictionary = PlanetLook.register_junk(planet)
	var expected := district.duplicate(true)
	var found := {}
	for pool: String in ["models", "shore"]:
		var kinds: Dictionary = expected.get(pool, {})
		for kind: String in kinds:
			for row: Dictionary in kinds[kind]:
				if not row.has("field_model"):
					continue
				var item := str(row["field_model"])
				found[item] = true
				row["id"] = item
				if row.has("field_lie"):
					row["lie"] = row["field_lie"]
	assert_eq_deep(globe, expected)
	assert_eq(found.size(), ids.size())
	for item: String in ids:
		assert_true(found.has(item), item + " is in the planet roll")


func check_field_meshes(planet: String, ids: Array) -> void:
	PlanetLook.register_junk(planet)
	var material: Material = JunkLooks.kit_mesh("wave_radio", 0).surface_get_material(0)
	assert_true(material is ShaderMaterial)
	var seen := {}
	for item: String in ids:
		assert_true(AssetLib.has_mesh(item), item)
		if not AssetLib.has_mesh(item):
			continue
		var bounds: AABB = AssetLib.model_aabb(item)
		assert_almost_eq(bounds.position.y, 0.0, 0.001, item + " touches ground")
		assert_almost_eq(bounds.get_center().x, 0.0, 0.001)
		assert_almost_eq(bounds.get_center().z, 0.0, 0.001, item + " side pose lift")
		seen[item] = AssetLib.model_mesh(item)
		assert_same(AssetLib.model_mesh_lite(item, 700), seen[item])
		var last := 701
		for limit: int in [700, 500, 320, 80]:
			var model: Mesh = AssetLib.model_mesh_lite(item, limit)
			assert_eq(model.get_surface_count(), 1, item)
			assert_same(model.surface_get_material(0), material)
			var count: int = JunkLod._tris(model)
			assert_between(count, 1, limit, item)
			assert_lt(count, last, item + " gets cheaper")
			last = count
			assert_true(model.get_aabb().is_equal_approx(bounds), item + " support stays put")
			var arrays := model.surface_get_arrays(0)
			var size: int = arrays[Mesh.ARRAY_VERTEX].size()
			assert_eq(arrays[Mesh.ARRAY_INDEX].size(), count * 3)
			for slot: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
				assert_not_null(arrays[slot], item)
				if arrays[slot] != null:
					assert_eq(arrays[slot].size(), size, item)
		for quality: int in 4:
			var far: Mesh = JunkLod.far_for(item, quality)
			assert_between(JunkLod._tris(far), 1, 80, item + " distant")
			assert_same(far.surface_get_material(0), material)
	PlanetLook.register_junk("verdance")
	PlanetLook.register_junk(planet)
	for item: String in seen:
		assert_same(AssetLib.model_mesh(item), seen[item], item + " reused on re-registration")
