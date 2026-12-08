extends GutTest
## [loader2] The loading screen's picture has colours for every planet of the system, and any
## planet without them (or a bad data override) still paints a valid picture.

const KEYS: Array[String] = ["land_a", "land_b", "land_dark", "sea_shallow", "sea_deep", "sea_level",
	"green_sea", "cloud", "cloud_amt", "haze", "sun_col", "sky_low"]


func test_every_system_planet_has_loader_colours() -> void:
	for p: Dictionary in Homeward.planets():
		var id: String = str(p.get("id", ""))
		assert_true(LoadingScreen.PLANET_LOOKS.has(id), "the loader has colours for %s" % id)


func test_every_look_sets_every_uniform() -> void:
	var src: String = FileAccess.get_file_as_string("res://ui/loading_planet.gdshader")
	for id: String in LoadingScreen.PLANET_LOOKS:
		var look: Dictionary = LoadingScreen.PLANET_LOOKS[id]
		for k: String in KEYS:
			assert_true(look.has(k), "%s sets %s (a switch back from another planet resets it)" % [id, k])
			var re := RegEx.create_from_string("uniform\\s+\\w+\\s+%s\\b" % k)
			assert_not_null(re.search(src), "the shader has a uniform %s" % k)


func test_unknown_planet_falls_back_to_verdance() -> void:
	var ld: LoadingScreen = get_tree().root.get_node_or_null("Loader") as LoadingScreen
	if ld == null:
		pending("no Loader autoload in this run")
		return
	var was: String = ld.planet_id
	ld.set_planet("no_such_planet")
	assert_eq(ld.planet_id, "verdance")
	ld.set_planet("ochre")
	assert_eq(ld.planet_id, "ochre")
	ld.set_planet(was if was != "" else "verdance")


func test_data_look_tolerates_any_shape() -> void:
	assert_true(LoadingScreen._data_look("verdance") is Dictionary)
	assert_true(LoadingScreen._data_look("no_such_planet").is_empty())
