extends GutTest
## The first-launch shader list (data/shader_preheat.json) and what it records.


func test_list_names_real_shaders_and_settings() -> void:
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ShaderPreheat.LIST))
	assert_gt((list["shaders"] as Array).size(), 20)
	for path: String in list["shaders"] + list["later_shaders"]:
		assert_true(ResourceLoader.exists(path), path)
	var plain := StandardMaterial3D.new()
	for kind: Dictionary in list["materials"] + list["later_materials"]:
		for p: String in kind:
			assert_true(p == "orm" or p in plain, p)


func test_settings_keep_only_what_changes_the_shader() -> void:
	var m := StandardMaterial3D.new()
	assert_eq(ShaderPreheat.settings_of(m), {})
	m.albedo_color = Color.RED
	m.render_priority = 3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.normal_enabled = true
	assert_eq(ShaderPreheat.settings_of(m), {"cull_mode": BaseMaterial3D.CULL_DISABLED, "normal_enabled": true})


func test_nothing_is_listed_both_for_the_start_and_for_later() -> void:
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ShaderPreheat.LIST))
	for part: String in ["shaders", "materials"]:
		for item: Variant in list["later_" + part]:
			assert_does_not_have(list[part], item)


func test_first_launch_share_never_moves_the_bar_back() -> void:
	var b := BuildBudget.new()
	b.reserve(0.6)
	assert_eq(b.progress(), 0.0)
	b.reserved(0.5)
	assert_almost_eq(b.progress(), 0.3, 0.001)
	b.reserved(0.2)
	assert_almost_eq(b.progress(), 0.3, 0.001)
	b.reserved(1.2)
	b._from = 0.5
	b._to = 1.0
	assert_almost_eq(b.progress(), 0.8, 0.001)


## SDFGI makes Godot build the same second set of every shader as motion vectors do. On the title
## alone it held the first picture back by 67 s.
func test_no_preset_switches_sdfgi_on() -> void:
	assert_eq(RenderingServer.get_current_rendering_method(), "forward_plus", "or every preset counts as Low here")
	var was: int = Settings.quality
	for q: int in 4:
		Settings.quality = q
		var env := Environment.new()
		Settings.apply_render_quality(env, null)
		assert_false(env.sdfgi_enabled, "preset %d" % q)
	Settings.quality = was


func test_the_title_has_its_own_part_of_the_list() -> void:
	var title: Array = ShaderPreheat._listed("title_")
	assert_gt(title.size(), 20)
	for item: Variant in title:
		if item is String:
			assert_true(ResourceLoader.exists(item), item)


## The tests run on Forward+; the Mobile renderer's shaders are in a folder of their own.
func test_the_cache_folder_is_the_running_renderers() -> void:
	assert_eq(RenderingServer.get_current_rendering_method(), "forward_plus")
	assert_eq(ShaderPreheat._folder(), "SceneForwardClusteredShaderRD")


func test_an_empty_cache_is_quiet() -> void:
	ShaderPreheat._cached()
	assert_engine_error_count(0)
