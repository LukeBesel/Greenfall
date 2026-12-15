extends GutTest
## [art7] The regrowth plant kit (plants/flora_kit.gd, art/models/flora) and how CellVerdure picks
## from it: every mesh the code names exists and carries what the shader reads.


func test_the_kit_has_every_mesh_the_code_names() -> void:
	var names: Array[String] = ["grass_a", "grass_b", "grass_lod", "moss", "weed", "fern"]
	names.append_array(FloraKit.FLOWERS)
	names.append_array(FloraKit.BUSHES)
	for sp: int in FloraKit.TREES.size():
		for age: int in 3:
			names.append(FloraKit.tree(sp, age, false))
			names.append(FloraKit.tree(sp, age, true))
	for nm: String in names:
		var m: Mesh = FloraKit.mesh(nm)
		assert_not_null(m, nm)
		if m == null:
			continue
		var arr: Array = m.surface_get_arrays(0)
		assert_not_null(arr[Mesh.ARRAY_COLOR], nm + ": vertex colours (sway, occlusion, phase, kind)")
		assert_not_null(arr[Mesh.ARRAY_TEX_UV], nm + ": atlas UVs")
		assert_eq(m.get_surface_count(), 1, nm + ": one surface, one draw")


func test_root_shading_is_confined_to_the_ground_plant_atlas_tiles() -> void:
	var owners := {4: ["fern"], 5: ["grass_a", "grass_lod"], 15: ["grass_b"], 12: ["weed"]}
	var seen := {}
	for nm: String in FloraKit.meshes():
		var arr := FloraKit.mesh(nm).surface_get_arrays(0)
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		for i: int in uv.size():
			var tile := int(uv[i].x * 4.0) + 4 * int(uv[i].y * 4.0)
			if not owners.has(tile):
				continue
			seen[nm] = true
			assert_true(nm in owners[tile], nm)
			if tile == 4:
				# The fern's fixed root, moving bend and tip have different
				# wind weights. The shared shader rolls the latter two.
				if uv[i].y > 0.45:
					assert_lt(colours[i].r, 0.01)
					assert_gt(colours[i].g, 0.4)
				elif uv[i].y > 0.3:
					assert_between(colours[i].r, 0.08, 0.29)
				else:
					assert_gt(colours[i].r, 0.3)
			elif tile != 12:
				assert_eq(colours[i].r < 0.01, pos[i].y < 0.01, "only grass roots stay still")
	assert_eq(seen.size(), 5)


func test_far_twins_are_much_lighter_and_saplings_have_none() -> void:
	for sp: int in FloraKit.TREES.size():
		assert_eq(FloraKit.tree(sp, 0, true), FloraKit.tree(sp, 0, false), "a sapling is its own far mesh")
		for age: int in [1, 2]:
			var near: int = (FloraKit.mesh(FloraKit.tree(sp, age, false)).surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			var far: int = (FloraKit.mesh(FloraKit.tree(sp, age, true)).surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			assert_lt(far * 3, near, "%s age %d" % [FloraKit.TREES[sp], age])
			assert_lt(near / 3, 800, "a grown tree stays under 800 triangles")


func test_trees_stay_upright_and_sway_most_at_the_top() -> void:
	var m: Mesh = FloraKit.mesh("tree_oak_2")
	var arr: Array = m.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var top: float = 0.0
	var low_sway: float = 0.0
	var high_sway: float = 0.0
	for i: int in vs.size():
		top = maxf(top, vs[i].y)
	assert_between(top, 4.0, 9.0, "metres, y up")
	for i: int in vs.size():
		if vs[i].y < top * 0.1:
			low_sway = maxf(low_sway, cs[i].r)
		elif vs[i].y > top * 0.8:
			high_sway = maxf(high_sway, cs[i].r)
	assert_lt(low_sway, 0.02, "the foot of the trunk stands still")
	assert_gt(high_sway, 0.2, "the crown moves")


func test_the_material_is_shared_and_has_its_atlas() -> void:
	assert_same(FloraKit.material(), FloraKit.material())
	assert_true(FloraKit.material().get_shader_parameter("atlas") is Texture2D)


func test_area_pick_gives_one_kind_per_area_with_a_few_strays() -> void:
	var same: int = 0
	var p := Vector3(1200.0, 300.0, 1350.0)
	var first: int = CellVerdure._area_pick(p, 0.012, 1.7, 4, 0.5)
	for k: int in 200:
		var i: int = CellVerdure._area_pick(p + Vector3(k % 5, 0.0, k % 7) * 0.8, 0.012, 1.7, 4, fmod(k * 0.618, 1.0))
		assert_between(i, 0, 3)
		same += 1 if i == first else 0
	assert_gt(same, 150, "a grove is mostly one species")
	assert_lt(same, 200, "with a stray now and then")


func test_stages_follow_the_green() -> void:
	# A Clean cell (level 1) carries grass, weeds and moss but no trees; a Thriving one grows them up.
	var T: Array[float] = CellVerdure.TARGET
	assert_eq(CellVerdure.tree_age(T[1], CellVerdure.cover(T[1], 0.0)), -1, "no trees on a merely clean cell")
	assert_eq(CellVerdure.tree_age(T[2], CellVerdure.cover(T[2], 0.0)), -1, "nor on a grassy one")
	assert_eq(CellVerdure.tree_age(T[3], CellVerdure.cover(T[3], 0.35)), 0, "saplings on blooming land")
	assert_eq(CellVerdure.tree_age(T[4], CellVerdure.cover(T[4], 0.35)), 1, "young trees on lush land")
	assert_eq(CellVerdure.tree_age(T[5], CellVerdure.cover(T[5], 0.35)), 2, "grown trees on thriving land")
	for l: int in range(1, 6):
		assert_almost_eq(CellVerdure.stage_of(T[l]), float(l), 0.001, "a level's green is that stage")


## [light] The perf track's budget (docs/PERFORMANCE.md): at most 12 surfaces for the regrowth kit.
func test_the_kit_drawn_stays_inside_the_surface_budget() -> void:
	var surfaces: int = 2 + 2 + 1 + 1 + CellVerdure.WOODS.size() * 2  # grasses, weed and fern, flower, bush, a near and a far crown per species
	assert_lte(surfaces, 12, "regrowth draws at most 12 surfaces")
	for sp: int in CellVerdure.TREE_MIX:
		assert_true(sp in CellVerdure.WOODS, "every species an area can pick has its meshes made")
	assert_not_null(FloraKit.mesh(CellVerdure.FLOWER))
	assert_not_null(FloraKit.mesh(CellVerdure.BUSH))
