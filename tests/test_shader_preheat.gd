extends GutTest
## The first-launch shader list (data/shader_preheat.json) and what it records.


func test_list_names_real_shaders_and_settings() -> void:
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ShaderPreheat.LIST))
	assert_gt((list["shaders"] as Array).size(), 20)
	for path: String in list["shaders"]:
		assert_true(ResourceLoader.exists(path), path)
	var plain := StandardMaterial3D.new()
	for kind: Dictionary in list["materials"]:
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
