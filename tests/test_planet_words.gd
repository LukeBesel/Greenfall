extends GutTest
## Verdance's words stay on Verdance: its sentences (core/planet_words.gd), its meadow grass and rain
## (data/plants.json "planets", data/events.json "not_on") and what the Ark Bridge puts back.

const OTHERS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]
const SELL: String = "Carry bales to the scale by the bin for cubes."

var _was_planet: String
var _was_locale: String


func before_each() -> void:
	_was_planet = PlanetCfg.current
	_was_locale = TranslationServer.get_locale()


func after_each() -> void:
	TranslationServer.set_locale(_was_locale)
	PlanetCfg.use_planet(_was_planet)


func test_a_planet_never_hears_of_cubes_or_verdance() -> void:
	TranslationServer.set_locale("en")
	for planet: String in OTHERS:
		PlanetCfg.use_planet(planet)
		for source: String in PlanetWords.table(planet):
			var said: String = tr(source)
			assert_ne(said, source, planet)
			assert_false(said.replace("{cube}", "").containsn("cube") or said.contains("Verdance"), said)
	PlanetCfg.use_planet("verdance")
	assert_eq(tr(SELL), SELL)


func test_every_language_says_it_and_verdance_gets_its_own_back() -> void:
	for entry: Array in Settings.LANGUAGES:
		var locale: String = entry[0]
		if locale in ["", "en"]:  # "": the system's
			continue
		TranslationServer.set_locale(locale)
		PlanetCfg.use_planet("verdance")
		var own: String = tr(SELL)
		var words: String = tr(PlanetWords.table("rime")[SELL])
		PlanetCfg.use_planet("rime")
		assert_eq(tr(SELL), words, locale)
		assert_ne(tr(SELL), own, locale)
		PlanetCfg.use_planet("ochre")
		PlanetCfg.use_planet("verdance")
		assert_eq(tr(SELL), own, locale)


func test_the_words_replace_real_sentences_and_keep_their_keys() -> void:
	var known: String = FileAccess.get_file_as_string("res://locale/greenfall.pot")
	var keys := RegEx.create_from_string("%[sd]|\\{\\w+\\}")
	for planet: String in OTHERS:
		var table: Dictionary = PlanetWords.table(planet)
		assert_true(table.has("Garden Yard"), planet)
		for source: String in table:
			assert_true(known.contains("msgid \"%s\"" % source.replace("\"", "\\\"")), "the game no longer says: " + source)
			var a: Array = keys.search_all(source).map(func(m: RegExMatch) -> String: return m.get_string())
			var b: Array = keys.search_all(table[source]).map(func(m: RegExMatch) -> String: return m.get_string())
			assert_eq(b, a, source)


func test_each_planet_grows_its_own_plants() -> void:
	var cfg: Dictionary = Economy.read_json("res://data/plants.json")
	for planet: String in OTHERS + (["verdance"] as Array[String]):
		var grows: Array = (cfg["species"] as Array).filter(func(sp: Dictionary) -> bool:
			return Frontiers.planet_mult(sp, cfg["planets"], planet, "") > 0.0).map(func(sp: Dictionary) -> String: return sp["id"])
		assert_eq("grass" in grows, planet == "verdance", planet)
		assert_gt(grows.size(), 4, planet)


func test_no_rain_where_water_is_frozen_or_boils() -> void:
	var ctx: Dictionary = {"junk_hexes": 9, "planted": 9, "robots": 2, "max_hex_level": 5}
	for planet: String in OTHERS + (["verdance"] as Array[String]):
		PlanetCfg.use_planet(planet)
		assert_eq(WorldEvents.eligible_ids(ctx)["rain_shower"], planet not in ["rime", "anvil"], planet)


func test_the_ark_bridge_puts_the_pause_and_the_mouse_back() -> void:
	var bridge := ArkBridge.new()
	add_child_autofree(bridge)
	for held: bool in [true, false]:
		get_tree().paused = held
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		bridge.open_bridge()
		assert_true(get_tree().paused)
		bridge.close_bridge()
		assert_eq(get_tree().paused, held)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Keepsakes and CDs travel with Lumi, so a planet's "Find ..." step was met on landing.
func test_a_planets_find_steps_count_only_what_was_found_there() -> void:
	var was := [GameState.flags, GameState.stats]
	GameState.flags = {"treasures": ["tin_rocket", "seed_tin"], "songs": {"found": ["fall_of_lm1"], "first_cd": true}}
	GameState.stats = {"treasures_found": 2, "cds_found": 1}
	var goals := Goals.new()
	autofree(goals)
	goals.chain.assign([{"id": "a", "type": "stat", "key": "treasures_found"}, {"id": "b", "type": "stat", "key": "cds_found"}])
	PlanetCfg.use_planet("verdance")
	assert_eq([goals.value_of(0), goals.value_of(1)], [2.0, 1.0], "Verdance counts as before")
	PlanetCfg.use_planet("ochre")
	assert_eq([goals.value_of(0), goals.value_of(1)], [0.0, 0.0], "nothing found on Ochre yet")
	GameState.flags["treasures"].append("lunch_tin")
	assert_eq(goals.value_of(0), 1.0, "Sam's lunch tin")
	GameState.flags["songs"]["first_cd"] = false
	assert_gt(goals.value_of(1), 0.0, "the hidden CDs don't show before the first one is Lumi's: a step never waits for them")
	GameState.flags = was[0]
	GameState.stats = was[1]
