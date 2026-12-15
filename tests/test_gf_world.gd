extends GutTest
## Lucas, 11 Dec (docs/LUCAS_PLAN.md), world items:
## [GF-078] "Watering and care are done by robots and refill tanks, never sprinklers."


func _files(dir: String, exts: Array[String], out: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.get_extension() in exts:
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d != "addons" and d != "tests":
			_files(dir.path_join(d), exts, out)


func test_no_sprinklers_anywhere() -> void:
	var files: Array[String] = []
	_files("res://data", ["json"] as Array[String], files)
	for d: String in ["res://systems", "res://plants", "res://robots", "res://automation", "res://planet", "res://ui"]:
		_files(d, ["gd"] as Array[String], files)
	assert_gt(files.size(), 100)
	for f: String in files:
		var src := FileAccess.get_file_as_string(f).to_lower()
		for line: String in src.split("\n"):
			if line.contains("sprinkler") and not line.contains("sprinkler-free"):
				fail_test("%s mentions a sprinkler: %s" % [f, line.strip_edges()])


func test_plants_need_no_player_watering() -> void:
	assert_true(AutoGrow.on(), "plants come up by themselves on clean ground")
	var tank: Dictionary = Economy.robot_cfg.get("water_tank", {})
	assert_gt(float(tank.get("regen", 0.0)), 0.0, "refill tanks fill themselves (rain catcher + condenser)")


## [GF-009] "Everything easy to tune per planet without code: songs, prices, pacing, looks."
## Each of the five planets has its own entries in the data files: songs (data/songs.json planets.<id>
## or a song folder named after it), money, departure pacing (data/homeward.json), sky and looks.
func test_each_planet_is_tuned_in_data() -> void:
	var looks: Dictionary = Economy.read_json("res://data/planets.json")
	var n := Homeward.planets().size()
	assert_eq(n, 5)
	for k: int in n:
		var id: String = str(Homeward.planet_def(k).get("id", ""))
		var songs: int = 0
		for s: Variant in Tunes.songs():
			if s is Dictionary and Tunes.on_planet(str(s.get("id", "")), id):
				songs += 1
		assert_gt(songs + Tunes.planet_list(id).size(), 0, "%s has songs of its own" % id)
		assert_ne(Currencies.local_money(id), "", "%s has its money" % id)
		if k < n - 1:  # the last planet has no next one to leave for
			assert_gt(Homeward.leave_pct(k) + float(Homeward.leave_hubs(k).y), 0.0, "%s has its departure pacing in homeward.json" % id)
		assert_true(FileAccess.file_exists("res://data/globe_skies/%s.json" % id), "%s has its own sky file" % id)
		assert_true(looks.get(id) is Dictionary and not (looks[id] as Dictionary).get("hubs", []).is_empty(), "%s has its bases and looks in planets.json" % id)


## [GF-013] "Planets are big, so you never set foot on most hexes: your robots clean those."
## Hexes stay 10 m across and every planet has at least Verdance's 10·128²+2 cells; even counting the
## whole station ring (85 m) around every base as ground Lumi walks, that is under 5% of a planet.
func test_planets_are_mostly_robot_ground() -> void:
	var ring_m: float = float(Economy.read_json("res://data/start_area.json").get("station_radius_m", 85.0))
	for id: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var spec: Dictionary = GlobeSpec.of(id)
		var cells: int = GlobeSpec.cells_for(int(spec["frequency"]))
		var hubs: int = (Economy.read_json("res://data/planets.json")[id]["hubs"] as Array).size()
		var cell_area: float = GlobeSpec.HEX_M * GlobeSpec.HEX_M * sqrt(3.0) * 0.5
		var walked: float = hubs * PI * ring_m * ring_m / cell_area
		assert_gt(cells, 50000, "%s is big (%d hexes)" % [id, cells])
		assert_lt(walked / cells, 0.05, "%s: the base rings are %.1f%% of its hexes" % [id, 100.0 * walked / cells])


## [GF-025] "Travel: a speed boost, a buyable vehicle later, and the rocket between bases. No vehicle
## at the start." Lucas, 15 Dec: the hover-sled "should probably be more like 10000".
func test_hover_sled_is_a_later_buy() -> void:
	var had: bool = Economy.upgrade_defs.has(HoverSled.UPGRADE_ID)
	HoverSled.register_upgrade()
	var def: Dictionary = Economy.upgrade_defs[HoverSled.UPGRADE_ID]
	assert_gte(float(def["base_cost"]), 10000.0, "the sled costs about 10,000 cubes")
	var saved: Variant = GameState.upgrades.get(HoverSled.UPGRADE_ID)
	GameState.upgrades.erase(HoverSled.UPGRADE_ID)
	assert_eq(HoverSled.owned_tier(), 0, "no vehicle at the start")
	if saved != null:
		GameState.upgrades[HoverSled.UPGRADE_ID] = saved
	if not had:
		Economy.upgrade_defs.erase(HoverSled.UPGRADE_ID)
		Economy.upgrade_order.erase(HoverSled.UPGRADE_ID)
		Economy._index_upgrades()
