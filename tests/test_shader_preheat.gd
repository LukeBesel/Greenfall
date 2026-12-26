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


## [walkfreeze] Low and Medium draw lakes with another shader than High: the preset in use gets its own
## one ready in the opening, and neither is missing.
func test_each_preset_has_its_lake_ready_first() -> void:
	var was: int = Settings.quality
	for q: int in [0, 2]:
		Settings.quality = q
		var mine: String = ShaderPreheat.lake(q)
		var other: String = ShaderPreheat.lake(2 - q)
		assert_ne(mine, other)
		assert_true(ShaderPreheat._listed("").has(mine), "%s in the opening on preset %d" % [mine, q])
		assert_false(ShaderPreheat._listed("").has(other))
		assert_true(ShaderPreheat._listed("later_").has(other), "%s later on preset %d" % [other, q])
	Settings.quality = was


## [walkfreeze] The cat by the pod, a packed wreck and Low's lakes froze the first frame they were seen:
## their shaders were ready, but not for their kind of vertices.
func test_layouts_make_the_meshes_the_game_draws() -> void:
	var known: Array = (ShaderPreheat._listed("") + ShaderPreheat._listed("later_")).map(ShaderPreheat._key)
	var layouts: Dictionary = ShaderPreheat._layouts()
	assert_gt(layouts.size(), 0)
	for key: String in layouts:
		assert_true(known.has(key), "%s is in the list" % key)
		for text: String in layouts[key]:
			var mesh: ArrayMesh = ShaderPreheat.box_of(text.hex_to_int())
			assert_eq("%x" % (mesh.surface_get_format(0) & 0x7ffffffff), text, key)


func test_what_stands_by_the_pod_is_ready_before_play() -> void:
	var first: Array = ShaderPreheat._listed("").map(ShaderPreheat._key)
	for shader: String in ["fauna_fur", "fauna_eye"]:
		assert_true(first.any(func(k: String) -> bool: return k.ends_with(shader + ".gdshader")), shader)
	assert_true(first.has(JSON.stringify({"emission_enabled": true, "transparency": 1}, "", true)), "the ferry's things")


## A shader the film at 100% makes by itself holds its first picture back behind a black screen (half a
## minute on the third MacBook, Ochre).
func test_every_film_at_the_end_has_its_shaders_made_before_it() -> void:
	var where: Dictionary = {"ochre": ["res://story/finish/", "ochre_finish_"], "tidewell": ["res://planet/planets/tidewell/", "finish_"],
		"rime": ["res://planet/planets/rime/", "rime_finish_"], "anvil": ["res://planet/planets/anvil/", "finish_"],
		"verdance": ["res://story/finish/", "verdance_finish_"]}
	var shared: Array = ShaderPreheat._listed("") + ShaderPreheat._listed("later_")
	for id: String in where:
		var ready: Array = shared + PlanetFiles.read(id, "preload.json").get("shaders", []) + ShaderPreheat._of_film(id)
		var n: int = 0
		for f: String in DirAccess.get_files_at(where[id][0]):
			if f.begins_with(where[id][1]) and f.ends_with(".gdshader"):
				n += 1
				assert_true(ready.has(where[id][0] + f), "%s: %s" % [id, f])
		assert_gt(n, 2, id)


## The first sea turtle stopped a boat race for 5.7 s (third MacBook, 25 Dec 2026).
func test_what_a_planet_shows_later_is_made_in_play() -> void:
	for id: String in ["ochre", "tidewell", "rime", "anvil"]:
		var own: Dictionary = PlanetFiles.read(id, "preload.json")
		var later: Array = own.get("later_shaders", [])
		for f: Variant in later:  # a shader's file, or a plain material's settings
			assert_true(f is Dictionary or ResourceLoader.exists(f), str(f))
			assert_does_not_have(own.get("shaders", []) as Array, f, "not behind the loading screen as well")
		for key: String in own.get("later_layouts", {}):
			assert_has(later, key)
			for text: String in own["later_layouts"][key]:
				assert_eq("%x" % (ShaderPreheat.box_of(text.hex_to_int()).surface_get_format(0) & 0x7ffffffff), text, key)
	assert_has(PlanetFiles.read("tidewell", "preload.json")["later_shaders"] as Array, "res://art/shaders/fauna_sea.gdshader")


func test_a_first_visit_is_said_in_the_line_that_changes_anyway() -> void:
	var was: Array = [ShaderPreheat.first_time, ShaderPreheat.first_visit, TranslationServer.get_locale()]
	ShaderPreheat.first_time = false
	ShaderPreheat.first_visit = false
	var plain: String = Loader._status_text(1)
	ShaderPreheat.first_visit = true
	assert_string_contains(Loader._status_text(1), "First visit")
	assert_false(Loader._status_text(2).contains("First visit"))
	var face: Font = UITheme.face("cond", 3)
	for locale: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(locale)
		var line: String = Loader.status_line(Loader._status_text(1), 0.99, false).to_upper()
		assert_eq(Loader.flight_text_size(face, line, 16.0, 1280.0 * (Loader.Flight.CAPTION_END - 0.09)), 16, "%s keeps its size: %s" % [locale, line])
		assert_eq(Loader.flight_text_size(face, line, 15.0, minf(Loader.BAR_W, 1170.0)), 15, "%s on the plain screen: %s" % [locale, line])
	TranslationServer.set_locale(was[2])
	ShaderPreheat.first_time = true  # the first start of all has its own words already
	assert_eq(Loader._status_text(1), plain)
	var to: String = Loader.flight_destination
	Loader.flight_destination = "Anvil"  # but a flight in that same session is a first visit all the same
	assert_string_contains(Loader._status_text(1), "First visit")
	Loader.flight_destination = to
	ShaderPreheat.first_time = was[0]
	ShaderPreheat.first_visit = was[1]


## The animals' own mesh format is made ready in the background: with the plain box alone the first animals to
## come into view held the picture for 0.75 s once (third MacBook, 25 Dec 2026).
func test_the_animals_mesh_format_is_ready_before_they_come() -> void:
	var ready: Array = ShaderPreheat._layouts("later_layouts").get("res://art/shaders/fauna.gdshader", [])
	for id: String in ["rabbit", "gull_fly", "deer", "duck"]:
		var format: int = int(RenderingServer.mesh_get_surface(FaunaModels.mesh(id).get_rid(), 0)["format"]) & 0xffffffff
		assert_has(ready, "%x" % format, id)
