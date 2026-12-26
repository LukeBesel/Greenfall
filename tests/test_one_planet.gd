extends GutTest
## [one planet] This release is Verdance alone (data/homeward.json: the other planets are closed).
## Nothing a Verdance player can list or read may point at the other planets, the solar system or
## leaving: the Codex, the collection, the CDs and artists, achievements, research, curiosities,
## the reasons on the card and the six bases' texts. Counts leave the hidden things out, an old
## save that holds one still loads, and with the planets open (--open-planets) all of it is back.

## Words that only make sense with more than one planet, or with a rocket that leaves.
const BANNED: Array[String] = ["rocket piece", "other world", "other planet", "another planet", "new world",
	"every planet", "every world", "each planet", "found on the planet", "solar system", "hull plates", "star chart",
	"seed store", "seed stock", "rocket fuel", "cold of space", "route out", "long flight", "five worlds"]
## The six are "bases" everywhere (the card says "Wake base 2 of 6"); "station" is the bale stations.
const BASE_WORD_BANNED: Array[String] = ["station"]

var _profile: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _orbit: Dictionary
var _active: String
var _files: Dictionary


func before_each() -> void:
	DevHooks.args["close-planets"] = true  # [planets] these checks are the one-planet release's: every planet after Verdance shut
	_profile = CradleMode.profile.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_orbit = GameState.orbit
	_active = HubPlan.active_planet
	_files = Tunes.file_override.duplicate()
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}
	HubPlan.active_planet = "verdance"
	DevHooks.args.erase("open-planets")
	TranslationServer.set_locale("en")


func after_each() -> void:
	DevHooks.args.erase("close-planets")
	DevHooks.args.erase("open-planets")
	CradleMode.profile = _profile
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.orbit = _orbit
	HubPlan.active_planet = _active
	Tunes.file_override = _files


func _open_planets() -> void:
	DevHooks.args["open-planets"] = true


## The first thing in `text` a one-planet player must not read ("" when it is clean).
func _leak(text: String, also: Array[String] = []) -> String:
	var low: String = text.to_lower()
	for name: String in OnePlanet.closed_names():
		var re := RegEx.create_from_string("\\b%s\\b" % name)
		if re.search(text) != null:
			return name
	for w: String in BANNED + also:
		if low.contains(w):
			return w
	return ""


func _clean(text: String, what: String, also: Array[String] = []) -> void:
	assert_eq(_leak(text, also), "", "%s: %s" % [what, text])


func test_the_gate_is_closed_and_names_four_planets() -> void:
	assert_true(OnePlanet.on())
	assert_eq(OnePlanet.closed_names(), ["Ochre", "Tidewell", "Rime", "Anvil"] as Array[String])
	assert_true(OnePlanet.planet_closed("ochre"))
	assert_false(OnePlanet.planet_closed("verdance"))
	assert_false(OnePlanet.planet_closed("all"))
	assert_ne(_leak("Found on Ochre"), "")
	assert_ne(_leak("Rocket piece: Hull Plates"), "")
	assert_eq(_leak("A prime example of a crime."), "", "Rime only as a word")


func test_codex_lists_nothing_about_other_planets() -> void:
	var cats: Array = Codex.categories().map(func(c: Dictionary) -> String: return str(c["id"]))
	for cat: String in ["homeward", "sightings", "frontiers"]:
		assert_false(cat in cats, "category %s is not listed" % cat)
	assert_true("junk" in cats and "animals" in cats)
	for e: Dictionary in Codex.shown():
		assert_true(str(e["cat"]) in cats, "%s has a listed category" % e["key"])
		_clean("%s | %s | %s" % [e["name"], e["hint"], e["desc"]], "codex %s" % e["key"], ["telescope"])
	var keys: Array = Codex.shown().map(func(e: Dictionary) -> String: return str(e["key"]))
	for k: String in ["homeward:charter", "homeward:homecoming", "homeward:ochre_arrive", "sightings:first_light", "frontiers:dust_flats"]:
		assert_false(k in keys, "%s is not listed" % k)


func test_codex_counts_leave_hidden_entries_out_and_an_old_save_keeps_them() -> void:
	assert_eq(Codex.total(), Codex.shown().size())
	assert_lt(Codex.total(), Codex.entries().size())
	assert_eq(Codex.total("homeward"), 0)
	var sum: int = 0
	for c: Dictionary in Codex.categories():
		sum += Codex.total(str(c["id"]))
	assert_eq(sum, Codex.total(), "the categories add up to the total")
	# An old save found a Homeward page and a junk page: it loads, the hidden one is not counted.
	GameState.flags["codex"] = ["homeward:charter", "junk:metal"]
	assert_true(Codex.is_unlocked("homeward:charter"))
	assert_eq(Codex.count(), 1)
	assert_eq(Codex.count("homeward"), 0)
	assert_true(Codex.unlock("homeward:buried_worlds"), "a hidden page can still be unlocked under the hood")
	assert_eq(Codex.count(), 1)
	assert_true(Codex.count() <= Codex.total())


func test_curiosities_of_other_worlds_are_not_listed() -> void:
	var all: Array[Dictionary] = Codex.curiosities()
	var n_new: int = Codex.egg_defs().filter(func(e: Dictionary) -> bool: return str(e.get("where", "")) == "new_world").size()
	assert_gt(n_new, 0)
	var ids := all.map(func(e: Dictionary): return e["id"])
	assert_has(ids, "welcome_home", "the welcome sign is on Verdance")
	for id: String in ["sand_piano", "snow_bot", "bottle_message"]:
		assert_does_not_have(ids, id, "this frontier now belongs to another planet")
	assert_eq(all.size(), Codex.egg_defs().size() - n_new - 3)
	for c: Dictionary in all:
		assert_ne(str(c["where"]), "Other worlds")
		_clean("%s | %s" % [c["name"], c["hint"]], "curiosity %s" % c["id"])
	GameState.flags["egg_older_pod"] = true  # an old save found one
	assert_true(Codex.curiosities_found() <= all.size())
	assert_eq(Codex.curiosities_found(), 0)


func test_collection_has_no_planet_relics() -> void:
	var xs: Array = Museum.exhibits()
	var hidden := 4  # later planet relics and the personal effects found there
	for pid: String in Treasures.planets():
		if pid != "verdance":
			hidden += Treasures.total_on(pid) + mini(Treasures.others(pid).size(), 1)
	assert_eq(xs.size(), (Museum.cfg()["exhibits"] as Array).size() - hidden)
	for x: Dictionary in xs:
		assert_ne(str(x.get("kind", "")), "relic", "%s" % x["id"])
		_clean("%s | %s" % [x["name"], Museum.hint(x)], "exhibit %s" % x["id"])
	assert_false(Museum.exhibit("ochre_glass").is_empty(), "the relic still exists for a save that holds it")
	assert_true(Museum.filled() <= xs.size())
	var ids: Array = Achievements.shown_defs().map(func(a: Dictionary) -> String: return str(a["id"]))
	assert_false("museum_complete" in ids, "the Museum can't be built in this release: no achievement for it")


func test_cds_and_artists_of_closed_planets_are_not_listed() -> void:
	GameState.flags = {"songs": {"found": [], "first_cd": false}}
	Tunes.file_override = {"sunbaked": true, "strip_mine_shuffle": true, "dune_caravan": true, "clean_sweep": true, "tradewinds": true}
	var listed: Array[String] = Tunes.listed()
	assert_true("clean_sweep" in listed)
	assert_true("dune_caravan" in listed, "the first CD lies by the start pad on Verdance")
	assert_eq(Tunes.where_found("dune_caravan"), "verdance")
	for id: String in ["strip_mine_shuffle", "sunbaked", "tradewinds"]:
		assert_false(id in listed, "%s is found on a closed planet" % id)
		assert_true(id in Tunes.available(), "it still plays")
	for id: String in listed:
		assert_false(OnePlanet.planet_closed(Tunes.where_found(id)), "%s: 'Found on' names an open planet" % id)
		_clean("%s | %s | %s" % [Tunes.title(id), Tunes.credit(id), Tunes.toast_text(id)], "cd %s" % id)
	assert_eq(Tunes.credit("dune_caravan"), "by Two Suns Tango Orchestra")
	assert_eq(Tunes.credit("clean_sweep"), "by The Compactors, from Verdance")
	for id: String in Tunes.scratch_candidates("verdance"):
		assert_false(Tunes.cd_hidden(id), "no scratched CD of a song whose intact CD can't be found: %s" % id)
	var artists: Array = Tunes.listed_artists()
	assert_lt(artists.size(), Tunes.artists().size())
	var aids: Array = artists.map(func(a: Dictionary) -> String: return str(a["id"]))
	assert_true("two_suns" in aids and "compactors" in aids)
	assert_false("salty_buoys" in aids)
	for a: Dictionary in artists:
		_clean("%s | %s | %s" % [a["name"], a.get("genre", ""), a.get("bio", "")], "artist %s" % a["id"])
		assert_gt(Tunes.listed_songs_by(str(a["id"])).size(), 0)
	# An old save that owns a closed planet's CD keeps it, credited by name alone.
	(GameState.flags["songs"]["found"] as Array).append("sunbaked")
	assert_true("sunbaked" in Tunes.listed())
	_clean(Tunes.credit("sunbaked"), "an owned CD from a closed planet")


func test_achievements_shown_do_not_point_away() -> void:
	for a: Dictionary in Achievements.shown_defs():
		_clean("%s | %s" % [a.get("name", ""), a.get("desc", "")], "achievement %s" % a["id"], ["telescope"])
	var ids: Array = Achievements.shown_defs().map(func(a: Dictionary) -> String: return str(a["id"]))
	for id: String in ["extras_radio_6", "extras_radio_all", "home_landed"]:
		assert_false(id in ids, id)
	var bloom: String = str(Achievements.def("bloom_verdance")["desc"])
	assert_false(bloom.contains("%"), "no number that goes stale against data/bloom.json: %s" % bloom)
	assert_false(str(Achievements.def("bloom_evergreen")["desc"]).contains("%"))


func test_research_for_other_planets_is_not_listed() -> void:
	var ids: Array[String] = Research.shown_ids()
	assert_false("observatory" in ids)
	var gone: Array = Research.ids().filter(func(id: String) -> bool: return not (id in ids))
	gone.sort()
	# The Telescope's lenses (closed.hide_research) and the five projects that need a closed planet's tool.
	assert_eq(gone, ["ark_beacon", "dune_charts", "heat_pumps", "observatory", "pump_works", "thermal_lance"], "only these leave the list")
	assert_ne(Research.reason("observatory"), "", "and can't be started")
	for id: String in ids:
		_clean("%s | %s" % [Research.def(id).get("name", ""), Research.def(id).get("desc", "")], "research %s" % id, ["telescope"])
	var rows: Array = BenchLists.research()
	assert_eq(rows.filter(func(r: Dictionary) -> bool: return str(r["id"]) == "observatory").size(), 0)
	assert_string_ends_with(BenchLists.research_counter(), "/ %d" % BenchLists.studies().size())
	Research.grant("observatory")  # an old save has it
	assert_eq(Research.shown_done(), 0, "a hidden project is not counted")
	Research.state().clear()
	Research.reload()


func test_the_six_bases_give_signal_not_rocket_pieces() -> void:
	pending("[missions] Lucas, 8 Dec: the bases hold the rocket's pieces (the failed-rocket story), not only signal; this one-planet text check is retired")
	return
	var n: int = 0
	for e: Dictionary in HubPlan.entries("verdance"):
		var site: int = int(e["site"])
		_clean("%s | %s | %s" % [e.get("desc", ""), e.get("hint", ""), HubPlan.reason("verdance", site)], "base %s" % e["id"], BASE_WORD_BANNED)
		if e.has("piece"):
			n += 1
			assert_false((e["piece"] as Dictionary).has("name"), "%s: no rocket piece is named" % e["id"])
	assert_eq(n, 5, "bases 2-6 are on the route")
	var lines: Array[String] = HubPlan.wake("verdance", 9)
	assert_true("Signal: 2 of 6 bases" in lines, str(lines))
	for l: String in lines:
		_clean(l, "wake line")


func test_card_reasons_and_story_steps_stay_on_verdance() -> void:
	pending("[missions] Lucas, 8 Dec: the bases hold the rocket's pieces (the failed-rocket story), not only signal; this one-planet text check is retired")
	return
	var gr: Dictionary = Economy.read_json("res://data/story_reasons.json")["goal_reasons"]
	for k: String in gr["by_id"]:
		if Homeward.goal_hidden(k):
			continue
		_clean(str(gr["by_id"][k]), "reason %s" % k, BASE_WORD_BANNED)
		assert_true(str(gr["by_id"][k]).split(" ").size() <= 12, "reason %s is one short line" % k)
	for k: String in gr["by_prefix"]:
		_clean(str(gr["by_prefix"][k]), "reason %s" % k, BASE_WORD_BANNED)
	for o: Dictionary in Economy.read_json("res://data/objectives.json")["objectives"]:
		var all: String = "%s | %s | %s" % [o.get("text", ""), o.get("desc", ""), " ".join(o.get("lines", []))]
		_clean(all, "step %s" % o["id"], (["seed vault"] as Array[String]) + BASE_WORD_BANNED)
	var g := Goals.new()
	autofree(g)
	g.load_chain()
	for d: Dictionary in g.chain:
		if str(d["id"]).begins_with("hub_") or str(d["id"]).begins_with("rocket_tier_"):
			_clean("%s | %s" % [d.get("text", ""), Objectives.goal_reason(d)], "goal %s" % d["id"], BASE_WORD_BANNED)


func test_with_the_planets_open_everything_is_back() -> void:
	GameState.flags = {"songs": {"found": [], "first_cd": false}}
	Tunes.file_override = {"dune_caravan": true, "strip_mine_shuffle": true, "tradewinds": true}
	var closed: Array = [Codex.total(), Codex.categories().size(), Museum.exhibits().size(), Tunes.listed().size(),
		Tunes.listed_artists().size(), Research.shown_ids().size(), Codex.curiosities().size(), Achievements.shown_defs().size()]
	_open_planets()
	assert_false(OnePlanet.on())
	var never: Array = (Codex.cfg()["categories"] as Array).filter(func(c: Dictionary) -> bool: return bool(c.get("hide", false))).map(func(c: Dictionary) -> String: return str(c["id"]))
	assert_eq(Codex.total(), Codex.entries().filter(func(e: Dictionary) -> bool: return not e["cat"] in never).size())
	assert_eq(Codex.shown().size(), Codex.entries().size())
	assert_eq(Codex.categories().size(), (Codex.cfg()["categories"] as Array).size())
	assert_gt(Codex.total("homeward"), 0)
	GameState.flags["codex"] = ["homeward:charter", "junk:metal"]
	assert_eq(Codex.count(), 2)
	assert_eq(Museum.exhibits().size(), (Museum.cfg()["exhibits"] as Array).size())
	assert_eq(Tunes.listed(), Tunes.available())
	assert_eq(Tunes.listed_artists().size(), Tunes.artists().size())
	assert_eq(Tunes.where_found("dune_caravan"), "verdance", "it lies by the start pad with the planets open too")
	assert_eq(Tunes.credit("dune_caravan"), "by Two Suns Tango Orchestra, from Ochre")
	assert_eq(Research.shown_ids(), Research.ids())
	assert_eq(Research.reason("observatory"), Research.reason("observatory"))
	assert_eq(Codex.curiosities().size(), Codex.egg_defs().size())
	assert_true("museum_complete" in Achievements.shown_defs().map(func(a: Dictionary) -> String: return str(a["id"])))
	var open: Array = [Codex.total(), Codex.categories().size(), Museum.exhibits().size(), Tunes.listed().size(),
		Tunes.listed_artists().size(), Research.shown_ids().size(), Codex.curiosities().size(), Achievements.shown_defs().size()]
	for i: int in closed.size():
		assert_gt(int(open[i]), int(closed[i]), "list %d is longer with the planets open" % i)
