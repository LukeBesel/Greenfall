extends GutTest
## [planet-split] Each planet's own data folder (core/planet_files.gd, data/planets/<id>/).

const NEW_PLANETS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]


func test_every_planet_file_reaches_the_game() -> void:
	for id: String in NEW_PLANETS:
		var own: Dictionary = PlanetFiles.read(id, "planet.json")
		assert_false(own.is_empty(), "%s has its planet.json" % id)
		_assert_holds(PlanetCfg.entry(id), own, "%s planet.json" % id)
		var k: int = Homeward.planet_index(id)
		assert_gt(k, 0, "%s keeps its place in the campaign" % id)
		_assert_holds(Homeward.planet_def(k), PlanetFiles.read(id, "homeward.json"), "%s homeward.json" % id)
		_assert_holds(StoryArc.block(k), PlanetFiles.read(id, "story.json"), "%s story.json" % id)
		assert_false(PlanetSteps.own_chain(id).is_empty(), "%s has its own card route" % id)
		if PlanetFiles.path_of(id, "chapters.json") != "":
			assert_eq(Chapters.list(id), PlanetFiles.read(id, "chapters.json").get("chapters"), "%s chapters.json" % id)


func test_campaign_order_is_the_shared_lists() -> void:
	var order: Array = Homeward.planets().map(func(p: Dictionary) -> String: return str(p["id"]))
	assert_eq(order, ["verdance", "ochre", "tidewell", "rime", "anvil"])


func test_a_planet_without_a_folder_keeps_the_shared_block() -> void:
	assert_eq(PlanetFiles.read("verdance", "planet.json"), {}, "no error for a missing file")
	assert_true(PlanetCfg.uses_towns("verdance"))
	assert_true(PlanetSteps.own_chain("verdance").is_empty(), "Verdance uses the shared card")
	assert_gt(Chapters.list("verdance").size(), 0)


func test_folders_hold_only_known_files_of_known_planets() -> void:
	for id: String in DirAccess.get_directories_at(PlanetFiles.DIR):
		assert_true(PlanetCfg.has(id), "data/planets/%s is a planet in data/planets.json" % id)
		for f: String in DirAccess.get_files_at(PlanetFiles.DIR + id):
			assert_has(["planet.json", "homeward.json", "story.json", "chapters.json", "route.json", "life.json", "finish_shots.json", "preload.json", "museum.json", "finish.json", "visions.json", "treasures.json", "finds.json", "evenings.json", "odd_finds.json", "base_lines.json", "fauna.json", "robots_character.json", "road_folk.json", "marks.json"], f, "%s/%s is read by the game" % [id, f])


func test_every_export_ships_the_planet_folders() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	for s: String in cfg.get_sections():
		if not cfg.has_section_key(s, "include_filter"):
			continue
		var hit: bool = false
		for pat: String in str(cfg.get_value(s, "include_filter")).split(","):
			hit = hit or "data/planets/ochre/planet.json".matchn(pat.strip_edges())
		assert_true(hit, "%s ships data/planets/" % str(cfg.get_value(s, "name", s)))


## Everything in `part` is in `whole`, dictionaries key by key.
func _assert_holds(whole: Dictionary, part: Dictionary, what: String) -> void:
	for k: Variant in part:
		if part[k] is Dictionary and whole.get(k) is Dictionary:
			_assert_holds(whole[k], part[k], "%s.%s" % [what, k])
		else:
			assert_eq(whole.get(k), part[k], "%s.%s" % [what, k])


## [planet-world] No planet is a copy of another's map, and each has the sea its story says.
func test_every_planet_has_its_own_map() -> void:
	var seeds: Dictionary = {}
	for id: String in ["verdance"] + NEW_PLANETS:
		seeds[int(GlobeSpec.of(id).get("seed", 4471))] = id
	assert_eq(seeds.size(), 5, "five seeds")
	var wet: Dictionary = {}
	var grid := GeoSphere.cached(5)
	for id: String in ["verdance"] + NEW_PLANETS:
		var p := PlanetData.new(int(GlobeSpec.of(id).get("seed", 4471)), 5, GlobeSpec.HEX_M, grid)
		p.mix = PlanetCfg.block(id, "mix")
		p.generate()
		wet[id] = float(p.state.count(PlanetData.State.WATER)) / p.cell_count()
		if id == "rime":
			assert_gt(p.biome.count(PlanetData.BIOMES.find("frostcap")), int(p.land_count() * 0.6), "Rime is frozen from pole to pole, but for its towns")
	assert_almost_eq(float(wet["verdance"]), 0.25, 0.01, "Verdance as before")
	assert_gt(float(wet["tidewell"]), 0.5, "Tidewell is mostly sea")
	assert_lt(float(wet["ochre"]), 0.12, "Ochre is dry")


func test_a_planets_preload_list_names_real_files() -> void:
	for id: String in NEW_PLANETS:
		var own: Dictionary = PlanetFiles.read(id, "preload.json")
		for sh: String in own.get("shaders", []):
			assert_true(ResourceLoader.exists(sh), "%s: %s" % [id, sh])
		for sh: String in own.get("film_shaders", []):
			assert_true(ResourceLoader.exists(sh), "%s: %s" % [id, sh])
		for m: String in own.get("models", []):
			if m.begins_with("tex:"):
				assert_true(ResourceLoader.exists(m.substr(4)), "%s: %s" % [id, m])
			else:
				assert_true(AssetLib.has_model(m.trim_prefix("lite:").trim_prefix("part:").get_slice("@", 0).get_slice("::", 0)), "%s: %s" % [id, m])
	var was: String = OrbitPreload.planet
	OrbitPreload.planet = "verdance"
	var shared: int = OrbitPreload.listed().size()
	OrbitPreload.planet = "anvil"
	assert_gt(OrbitPreload.listed().size(), shared, "Anvil's own models are read ahead on Anvil only")
	OrbitPreload.planet = was


## Every colour a planet gives its ground is one the shaders have (a typo would show Verdance's).
func test_the_ground_colours_reach_a_shader() -> void:
	var names: Dictionary = {}
	for path: String in ["res://planet/sphere/sphere_ground.gdshader", "res://planet/sphere/sphere_shell.gdshader"]:
		for u: Dictionary in (load(path) as Shader).get_shader_uniform_list():
			names[path.get_file() + str(u["name"])] = true
	for id: String in NEW_PLANETS:
		var lg: Dictionary = PlanetCfg.look(id).get("ground", {})
		for k: String in lg.get("far", {}):
			assert_true(names.has("sphere_shell.gdshaderfar_" + k), "%s far.%s" % [id, k])
		for k: String in lg.get("orbit", {}):
			assert_true(names.has("sphere_shell.gdshader" + ("far_" if k in SphereStreamer.FAR_KEYS else "orbit_") + k), "%s orbit.%s" % [id, k])
		for k: String in lg:
			assert_true(k in ["far", "orbit", "dirt", "clean", "grass"] or k.ends_with("_tex") or names.has("sphere_ground.gdshader" + str({"moss": "moss_col", "drift": "ground_drift", "stain": "ground_stain", "scrub": "ground_scrub"}.get(k, k))), "%s %s" % [id, k])


## What each planet reads before its land is built (PlanetHooks.make_ready), a script a step.
func test_the_scripts_read_ahead_are_there() -> void:
	for id: String in ["ochre", "tidewell", "rime", "anvil"]:
		var list: Array = PlanetHooks._list(id)
		assert_gt(list.size(), 10, id)
		for f: String in list:
			assert_true(ResourceLoader.exists("res://planet/planets/%s/%s" % [id, f]), "%s/%s" % [id, f])
	assert_eq(PlanetHooks._list("verdance"), [])
