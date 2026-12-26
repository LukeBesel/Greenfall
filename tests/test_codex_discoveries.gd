extends GutTest
## Both installation orders are supported. Use real entries as soon as the
## book carries them. Before that, exercise the same reader with five stubs.

const IDS := ["yard_games", "races", "weather", "evenings", "favours"]

var _flags: Dictionary
var _stats: Dictionary
var _profile: Dictionary
var _args: Dictionary
var _cfg: Dictionary
var _entries: Array[Dictionary]
var _locale: String


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_profile = CradleMode.profile
	_args = DevHooks.args
	_cfg = Codex.cfg()
	_entries = Codex._entries
	_locale = Codex._entries_locale
	GameState.flags = {}
	GameState.stats = {}
	CradleMode.profile = CradleMode.default_profile()
	DevHooks.args = _args.duplicate()
	Codex._entries = [] as Array[Dictionary]
	Codex._cfg = _cfg.duplicate(true)
	if not Codex.cfg().has("activities"):
		Codex._cfg["categories"].append({"id": "activities", "name": "activities", "hide": true})
		Codex._cfg["activities"] = {}
		for id: String in IDS:
			Codex._cfg["activities"][id] = {"name": id, "hint": id, "desc": id}


func after_each() -> void:
	Codex._cfg = _cfg
	Codex._entries = _entries
	Codex._entries_locale = _locale
	DevHooks.args = _args
	CradleMode.profile = _profile
	GameState.flags = _flags
	GameState.stats = _stats


func _listed() -> bool:
	for category: Dictionary in CodexScreen._listed_categories():
		if category["id"] == "activities":
			return true
	return false


func _once(id: String, world: Node = null) -> void:
	var key := "activities:" + id
	var found := Codex.scan(world)
	assert_eq(found, [key] as Array[String])
	assert_eq(Codex.introduce(found), "", "leave the first find lesson to a find")
	assert_false(GameState.flags.has("codex_lesson"))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_true(Codex.is_unlocked(key))
	assert_eq(Codex.scan(world), [] as Array[String], "already in the book")
	assert_eq(Codex.count("activities"), 1)


func test_book_without_the_section_is_unchanged() -> void:
	Codex._cfg.erase("activities")
	Codex._cfg["categories"] = Codex.categories().filter(func(c: Dictionary) -> bool: return c["id"] != "activities")
	GameState.flags["games_won"] = ["toss"]
	assert_eq(Codex.scan(), [] as Array[String])
	assert_false(_listed())
	assert_eq(Codex.total("activities"), 0)


func test_one_planet_and_open_campaign_list_the_section_only_after_a_find() -> void:
	for closed: bool in [true, false]:
		DevHooks.args.erase("open-planets" if closed else "close-planets")
		DevHooks.args["close-planets" if closed else "open-planets"] = true
		GameState.flags = {}
		assert_eq(OnePlanet.on(), closed)
		assert_false(_listed())
		assert_eq(Codex.total("activities"), 0)
		var before := Codex.total()
		if closed:
			assert_eq(Codex.shown().size(), before)
		else:
			assert_eq(Codex.shown().size(), Codex.entries().size())
		YardGames.saved("toss")["told"] = true
		_once("yard_games")
		assert_true(_listed())
		assert_eq(Codex.total(), before + IDS.size())
		for id: String in IDS:
			var e := Codex.entry("activities:" + id)
			for field: String in ["name", "hint", "desc"]:
				assert_ne(e.get(field, ""), "", id + "/" + field)


func test_lookups_remote_work_and_forecasts_are_not_sightings() -> void:
	YardGames.saved("cans")
	Races.saved("course")
	TownEvenings.state(1).merge({"due": true, "half_due": true, "half": true})
	GameState.flags.merge({
		"weather_verdance": {"spell": "seed_drift", "left": 50.0},
		"tw_fun": {"favours": {"boards": {"1": [6, 7, 8]}, "favs": {"crab": {}}}},
		"anvil_fun": {"favours": {"4": {"called": false}}},
		"rime_fun_favours": {"lamps": {"spot": 4, "row": []}},
		"verdance_favours": {"vf_piano": {"spots": [1, 2, 3, 4], "steps": []}},
		"ochre_favour_2": []
	})
	var before := GameState.flags.duplicate(true)
	assert_eq(Codex.scan(), [] as Array[String])
	assert_eq(GameState.flags, before, "no save writes")
	GameState.flags = {"yard_games": null, "tw_fun": 5, "races": {"course": {"tries": null}}}
	assert_eq(Codex.scan(), [] as Array[String])


func test_returning_saves_include_lost_races_invitations_and_travelling_wins() -> void:
	GameState.flags = {"games_won": ["toss"]}
	_once("yard_games")
	GameState.flags = {}
	Races.saved("course")["tries"] = 1
	_once("races")
	GameState.flags = {}
	TownEvenings.state(2)["told"] = true
	_once("evenings")
	GameState.flags = {}
	GameState.stats["races_won"] = 1.0
	_once("races")
	GameState.flags = {}
	GameState.stats = {"yard_games_won": 1.0}
	_once("yard_games")


func test_the_first_request_on_each_world_counts_before_the_reward() -> void:
	for flags: Dictionary in [
		{"verdance_favours": {"vf_piano": {"steps": ["vf_piano_lid"]}}},
		{"ochre_favour_2": [0, 2, 3, 4]},
		{"tw_fun": {"favours": {"favs": {"crab": {"begun": true}}}}},
		{"rime_fun_favours": {"lamps": {"row": [0, 1, 0]}}},
		{"anvil_fun": {"favours": {"4": {"called": true}}}}
	]:
		GameState.flags = JSON.parse_string(JSON.stringify(flags))
		_once("favours")


class Yard extends Node3D:
	var patch: Node3D


class Starts extends Races:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)


func _prop(parent: Node, label: String) -> Node3D:
	var prop := Node3D.new()
	prop.name = label
	parent.add_child(prop)
	return prop


func test_a_live_start_line_counts_up_close_before_competing() -> void:
	var w := Yard.new()
	add_child_autofree(w)
	w.patch = _prop(w, "Pilot")
	var starts := Starts.new()
	starts.name = "Races"
	w.add_child(starts)
	var stand := _prop(starts, "Stand")
	starts._stands["course"] = stand
	var line := _prop(stand, "Line")
	line.position.x = 250.0
	assert_eq(Codex.scan(w), [] as Array[String])
	line.hide()
	line.position.x = 12.0
	assert_eq(Codex.scan(w), [] as Array[String])
	line.show()
	_once("races", w)
	assert_false(GameState.flags.has("races"))


func test_only_visible_weather_counts_including_rain_and_snow() -> void:
	var w := Yard.new()
	add_child_autofree(w)
	var air := PlanetWeather.new()
	air.name = "PlanetWeather"
	w.add_child(air)
	var layer := WeatherLayer.new()
	air.add_child(layer)
	air.layers["dust"] = layer
	air.coming = "dust_wind"
	assert_eq(Codex.scan(w), [] as Array[String])
	air.spell = air.coming
	air.coming = ""
	layer.amount = 0.6
	layer.hide()
	assert_eq(Codex.scan(w), [] as Array[String])
	layer.show()
	_once("weather", w)
	GameState.flags = {}
	air.hide()
	var rain := Rainfall.new()
	rain.name = "Rainfall"
	w.add_child(rain)
	rain.drops = CPUParticles3D.new()
	rain.add_child(rain.drops)
	rain.drops.emitting = false
	assert_eq(Codex.scan(w), [] as Array[String])
	rain.drops.emitting = true
	_once("weather", w)


func test_bunting_and_a_note_can_be_seen_before_a_word_is_said() -> void:
	var w := Yard.new()
	add_child_autofree(w)
	w.patch = _prop(w, "Pilot")
	var frame := _prop(w, "HubFrame")
	_prop(frame, "PlanetHub")  # the home clock has no favour
	var town := TownEvenings.new()
	town.name = "TownEvenings"
	frame.add_child(town)
	town.set_process(false)
	town.trace = _prop(town, "Bunting")
	town.hide()
	assert_eq(Codex.scan(w), [] as Array[String])
	town.show()
	_once("evenings", w)
	town.hide()
	GameState.flags = {}
	var board := _prop(_prop(_prop(w, "TideFun"), "Favours"), "Board")
	board.position.x = 100.0
	assert_eq(Codex.scan(w), [] as Array[String])
	board.position.x = 3.0
	_once("favours", w)
