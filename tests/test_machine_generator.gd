extends GutTest
## The yard's generator and street lantern (tools/yard_build/machines/generator.py and yard_lamp.py,
## systems/camp/machines/generator_model.gd and yard_lamp_model.gd): the meshes are the files', they
## hang under the nodes the yard made, the lamps and the lantern's glass follow power, Low draws the
## light meshes, and the models stand where the game's solids and lights expect them.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


func _tris(m: Mesh) -> int:
	var t: int = 0
	for s: int in m.get_surface_count():
		@warning_ignore("integer_division")
		t += m.surface_get_array_index_len(s) / 3
	return t


func _lit(node: MeshInstance3D) -> bool:
	for s: int in node.mesh.get_surface_count():
		if node.mesh.surface_get_material(s).resource_name in ["Lamp", "Pilot"]:
			return node.get_surface_override_material(s) == null
	return false


## The yard's nodes as scenes/slice.gd and tools/yard_lineup.gd make them, dressed by YardArt.
func _board() -> Dictionary:
	var bits: Dictionary = {}
	var sl := MeshInstance3D.new()
	sl.name = "StreetLamp"
	add_child_autofree(sl)
	var light := SpotLight3D.new()
	add_child_autofree(light)
	var gen := MeshInstance3D.new()
	gen.name = "Generator"
	add_child_autofree(gen)
	bits["street_lamp"] = sl
	bits["street_light"] = light
	bits["generator"] = gen
	await YardArt.dress_board(bits)
	return bits


func test_the_generator_is_the_files_mesh_on_the_yards_node() -> void:
	var bits: Dictionary = await _board()
	var gen := bits["generator"] as MeshInstance3D
	assert_eq(gen.name, &"Generator", "the yard's node keeps its name")
	assert_null(gen.mesh, "the holder draws nothing itself")
	assert_almost_eq(gen.position, Vector3(-5.2, 0.0, -0.7), Vector3.ONE * 0.001, "where dress_board stands it")
	var body := gen.get_node("Generator") as MeshInstance3D
	assert_eq(body.mesh, YardModels.mesh(GeneratorModel.GLB, "Generator"))
	assert_eq((body.get_node("GeneratorFar") as MeshInstance3D).mesh, YardModels.mesh(GeneratorModel.GLB, "GeneratorFar"))
	assert_not_null(gen.get_node_or_null("GeneratorBody"), "its solid")
	assert_true(_lit(body), "built means running: the pilot lamp is lit")
	var lights: Array[Node] = body.find_children("*", "OmniLight3D", false, false)
	assert_eq(lights.size(), 1, "its small status light")
	assert_true((lights[0] as Light3D).visible)
	YardArt.set_powered(gen, false)
	assert_false(_lit(body))
	assert_false((lights[0] as Light3D).visible)
	assert_eq(GeneratorModel.mount(gen), body, "mounting twice makes one model")


func test_the_generator_stands_inside_its_solid() -> void:
	var box: AABB = YardModels.mesh(GeneratorModel.GLB, "Generator").get_aabb()
	assert_almost_eq(box.position.y, 0.0, 0.01, "on the ground")
	assert_lt(box.end.y, 1.6, "the exhaust's rain cap")
	assert_gt(box.end.y, 1.3)
	assert_gt(box.position.z, -0.45, "the back (the solid is 0.85 deep)")
	assert_lt(box.end.z, 0.65, "only the cable trails out in front")
	assert_gt(box.position.x, -1.7, "only its cable runs off toward the lean-to")
	assert_between(box.end.x, 0.6, 0.8, "the radiator end stays in the solid (1.45 long)")
	var far: AABB = YardModels.mesh(GeneratorModel.GLB, "GeneratorFar").get_aabb()
	assert_between(far.size.x, 1.3, 1.6, "far: the set without its cable")


func test_the_lantern_keeps_its_glass_and_carries_the_model() -> void:
	var bits: Dictionary = await _board()
	var sl := bits["street_lamp"] as MeshInstance3D
	var light := bits["street_light"] as Light3D
	assert_eq(sl.name, &"StreetLamp")
	assert_almost_eq(light.position.y, YardArt.LAMP_HEAD_Y - 0.3, 0.001, "the yard's light hangs under the lantern")
	# The yard's node is still the Kit mesh with the lit-glass shader on its "trim" surface.
	var mesh := sl.mesh as ArrayMesh
	assert_true(mesh.has_meta("yard_lantern"))
	assert_true(sl.is_in_group(&"yard_sight_post"))
	var trim: int = mesh.surface_find_by_name("trim")
	var glass := sl.get_surface_override_material(trim) as ShaderMaterial
	assert_eq(glass.shader.resource_path, "res://art/shaders/street_glass.gdshader")
	assert_almost_eq(float(glass.get_shader_parameter("power")), 1.0, 0.001, "the light is on: so is the glass")
	var drum: AABB = mesh.get_aabb()
	assert_almost_eq(drum.get_center().y, YardArt.LAMP_GLASS_Y, 0.02, "only the glass drum (and the burner's foot under it)")
	assert_lt(drum.size.x, 0.32)
	# The post and the lantern's frame are the file's, under it.
	var post := sl.get_node("YardLamp") as MeshInstance3D
	assert_eq(post.mesh, YardModels.mesh(YardLampModel.GLB, "YardLamp"))
	var far := post.get_node("YardLampFar") as MeshInstance3D
	assert_eq(far.mesh, YardModels.mesh(YardLampModel.GLB, "YardLampFar"))
	assert_true(post.is_in_group(&"yard_sight_post") and far.is_in_group(&"yard_sight_post"), "the camera's sight rule takes the whole post")
	assert_true(_lit(post), "the relay box's pilot light")
	# The yard's light switches the lantern (Camp shows and hides it; PowerFx flickers it).
	light.visible = false
	assert_false(_lit(post))
	assert_false(_lit(far))
	assert_almost_eq(float((sl.get_surface_override_material(trim) as ShaderMaterial).get_shader_parameter("power")), 0.0, 0.001)
	light.visible = true
	assert_true(_lit(post))
	assert_almost_eq(float((sl.get_surface_override_material(trim) as ShaderMaterial).get_shader_parameter("power")), 1.0, 0.001)
	YardArt.set_wear(sl, 0.72)
	assert_almost_eq(float((sl.get_surface_override_material(trim) as ShaderMaterial).get_shader_parameter("power")), 0.0, 0.001, "a broken lantern's glass is dark")
	YardArt.set_wear(sl, 0.15)
	assert_eq(YardLampModel.mount(sl), post, "mounting twice makes one model")


func test_the_lantern_fits_the_glass_and_the_posts_solid() -> void:
	var box: AABB = YardModels.mesh(YardLampModel.GLB, "YardLamp").get_aabb()
	assert_almost_eq(box.position.y, 0.0, 0.01)
	assert_between(box.end.y, YardArt.LAMP_HEAD_Y + 0.3, YardArt.LAMP_HEAD_Y + 0.5, "about as tall as the lantern it replaces")
	assert_almost_eq(box.get_center().x, 0.0, 0.03, "on the post's axis")
	assert_between(box.size.x, 0.6, 0.8, "the ladder arm is the widest thing")
	# No iron inside the glass drum, so the lit glass is not covered: every vertex between the
	# lantern's floor and hood is outside the drum's radius or on its axis's rings.
	var glass_r: float = 0.15
	var inside: int = 0
	for v: Vector3 in YardModels.mesh(YardLampModel.GLB, "YardLamp").get_faces():
		if v.y > YardLampModel.FLOOR_Y + 0.02 and v.y < YardArt.LAMP_GLASS_Y + 0.1 and Vector2(v.x, v.z).length() < glass_r - 0.005:
			inside += 1
	assert_eq(inside, 0, "nothing of the model stands inside the glass")
	# The bin bay's post: the same lantern with the bin's sign, its solid and its own light.
	var bay := YardSite.bin_bay(Vector3(-8, 0, 2), Vector3(-8, 0, -1.3))
	add_child_autofree(bay)
	var post := bay.get_node("BayLamp/Post") as MeshInstance3D
	var model := post.get_node("YardLamp") as MeshInstance3D
	assert_eq(model.mesh, YardModels.mesh(YardLampModel.GLB, "YardLamp"))
	assert_false(_lit(model), "dark until the base has power")
	YardSite.bay_power(bay, true)
	assert_true(_lit(model))
	assert_true((bay.get_node("BayLamp/BayLight") as Light3D).visible)
	assert_gt((post.mesh as ArrayMesh).get_aabb().size.x, 0.32, "the bin's picture sign still hangs on the post's mesh")


func test_levels_of_detail() -> void:
	for of: Array in [[GeneratorModel.GLB, "Generator"], [YardLampModel.GLB, "YardLamp"]]:
		var near: int = _tris(YardModels.mesh(of[0], of[1]))
		var low: int = _tris(YardModels.mesh(of[0], of[1] + "Low"))
		var far: int = _tris(YardModels.mesh(of[0], of[1] + "Far"))
		assert_between(near, 3000, 9000, "%s near (%d)" % [of[1], near])
		assert_between(float(low) / near, 0.1, 0.42, "%s Low is a quarter to four tenths (%d of %d)" % [of[1], low, near])
		assert_lt(far, 700, "%s far (%d)" % [of[1], far])
		for end: String in ["", "Low", "Far"]:
			var mat := YardModels.mesh(of[0], of[1] + end).surface_get_material(0) as BaseMaterial3D
			assert_true(mat.vertex_color_use_as_albedo, "%s%s is painted by its vertex colours" % [of[1], end])


func test_low_graphics_draws_the_light_meshes() -> void:
	var bits: Dictionary = await _board()
	var body := (bits["generator"] as Node).get_node("Generator") as MeshInstance3D
	var post := (bits["street_lamp"] as Node).get_node("YardLamp") as MeshInstance3D
	assert_eq((body.get_node("GeneratorFar") as MeshInstance3D).visibility_range_begin, body.visibility_range_end, "one takes over where the other stops")
	assert_almost_eq(post.visibility_range_end, YardLampModel.NEAR_M, 0.01)
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_eq(body.mesh, YardModels.mesh(GeneratorModel.GLB, "GeneratorLow"))
	assert_eq(post.mesh, YardModels.mesh(YardLampModel.GLB, "YardLampLow"))
	assert_true(_lit(body) and _lit(post), "and they are still lit")
	assert_almost_eq(body.visibility_range_end, YardModels.MACHINE_NEAR_M * YardModels.LOW_K, 0.01)
