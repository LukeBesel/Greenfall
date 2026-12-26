extends GutTest
## Ochre, Tidewell, Rime and Anvil have achievements of their own (data/achievements.json "planet"): what
## they ask for is what the chapters leave in the save, only playing them earns it, the screen can show
## them in every language, and Steam never hears of them. Then what is counted over several planets:
## bases, animals and the Bloom.

const PLANETS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]
const LANGS: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const NEW_WORDS: String = "res://tools/words/new/"
const LastHaul := preload("res://planet/planets/ochre/ochre_last_haul.gd")
const Photos := preload("res://planet/planets/ochre/moments/ochre_moment_photos.gd")
## The boat's chapters, which a save from before them passes by.
const CHAPTERS: Dictionary = {
	"tidewell_whale": preload("res://planet/planets/tidewell/song_run.gd"),
	"tidewell_bell": preload("res://planet/planets/tidewell/lost_run.gd"),
	"tidewell_storm": preload("res://planet/planets/tidewell/wind_run.gd"),
}


## Steam as it answers: no to a name it does not know, and no to all while the user's stats are on the way.
class SteamAnswers extends Object:
	var names: Array[String] = []
	var here: bool = true
	var asked: Array[String] = []
	var earned: Dictionary = {}
	var stored: int = 0

	func setAchievement(n: String) -> bool:
		asked.append(n)
		if not here or not (n in names):
			return false
		earned[n] = true
		return true
	func getAchievement(n: String) -> Dictionary: return {"ret": here and n in names, "achieved": here and earned.has(n)}
	func setStatInt(_n: String, _v: int) -> bool: return here
	func setStatFloat(_n: String, _v: float) -> bool: return here
	func storeStats() -> bool:
		stored += 1
		return true
	func isCloudEnabledForAccount() -> bool: return false
	func isCloudEnabledForApp() -> bool: return false


var _keep: Array
var _steam: SteamAnswers


func before_each() -> void:
	_keep = [GameState.flags, GameState.stats, GameState.orbit, GameState.world, GameState.districts, GameState.currencies,
		CradleMode.profile, CradleMode.persist, HubPlan.active_planet, PlanetCfg.current, Settings.locale_override, TranslationServer.get_locale()]
	CradleMode.persist = false
	TranslationServer.set_locale("en")
	_steam = SteamAnswers.new()
	_stand_on("verdance")


func after_each() -> void:
	SteamService.detach()
	_steam.free()
	DevHooks.args.erase("close-planets")
	GameState.flags = _keep[0]
	GameState.stats = _keep[1]
	GameState.orbit = _keep[2]
	GameState.world = _keep[3]
	GameState.districts = _keep[4]
	GameState.currencies = _keep[5]
	CradleMode.profile = _keep[6]
	CradleMode.persist = _keep[7]
	HubPlan.active_planet = _keep[8]
	PlanetCfg.current = _keep[9]
	Settings.locale_override = _keep[10]
	Settings.apply_language()
	TranslationServer.set_locale(_keep[11])


func after_all() -> void:
	UITheme._theme = null  # as tests/test_achievements.gd after its screens
	UITheme._font = null
	for p: AudioStreamPlayer in Audio._players:
		p.stop()


## A new world on this planet; `been`: the planets Lumi has been to before.
func _stand_on(id: String, been: Array[String] = []) -> void:
	CradleMode.profile = CradleMode.default_profile()
	for other: String in been:
		_add_world(other)
	if id != "verdance":
		_add_world(id)
		CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	HubPlan.active_planet = id
	PlanetCfg.current = id
	GameState.flags = {}
	GameState.stats = {"junk_removed": {}, "cubes_earned_total": [0.0, 0]}
	GameState.currencies = {}
	GameState.orbit = {"schema": 1}
	GameState.world = {}
	GameState.districts = {0: GameState.world}


func _add_world(id: String) -> void:
	CradleMode.worlds().append({"index": Homeward.planet_index(id), "planet": id, "slot": CradleMode.worlds().size()})


func _all_own() -> Array:
	return Achievements.defs().filter(func(a: Dictionary) -> bool: return a.has("planet"))


func _own(planet: String) -> Array:
	return _all_own().filter(func(a: Dictionary) -> bool: return a["planet"] == planet)


func _ids(defs: Array) -> Array:
	return defs.map(func(a: Dictionary) -> String: return str(a["id"]))


func _cond(id: String) -> Dictionary:
	return Achievements.def(id)["cond"]


## Every base but the first is woken by hand; `but` leaves so many of the last asleep.
func _wake(planet: String, but: int = 0) -> void:
	var far: Array = HubPlan.entries(planet).filter(func(e: Dictionary) -> bool: return not HubPlan.is_home(planet, int(e["site"])))
	for e: Dictionary in far.slice(0, far.size() - but):
		HubPlan.state(int(e["site"]))["woken"] = true


## What the save holds once it is done.
func _do(a: Dictionary) -> void:
	var c: Dictionary = a["cond"]
	if c.has("with"):
		GameState.flags[c["with"]] = {}
	match str(c["type"]):
		"bases": _wake(str(c["key"]))
		"flag": GameState.flags[c["key"]] = true
		"stat": GameState.stats[c["key"]] = int(c["target"])


# --- Each planet's own ----------------------------------------------------------------------------

func test_each_planet_has_a_few_that_name_it() -> void:
	for p: String in PLANETS:
		var own: Array = _own(p)
		assert_between(own.size(), 2, 3, p)
		for a: Dictionary in own:
			assert_string_contains(str(a["desc"]), str(Homeward.planet_def(Homeward.planet_index(p))["name"]))
			assert_string_starts_with(str(a["id"]), p + "_")
	assert_eq(_all_own().size(), PLANETS.reduce(func(n: int, p: String) -> int: return n + _own(p).size(), 0), "and no other planet")


func test_each_can_be_earned_and_lasts() -> void:
	for p: String in PLANETS:
		for a: Dictionary in _own(p):
			var id: String = str(a["id"])
			_stand_on(p)
			assert_does_not_have(Achievements.check_all(1.0), id, "not on arrival")
			_do(a)
			assert_eq(Achievements.progress(id), 1.0, id)
			assert_eq(Achievements.check_all(2.0).filter(func(got: String) -> bool: return got in _ids(_all_own())), [id], "%s, and no other with it" % id)
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
			GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
			GameState.orbit = JSON.parse_string(JSON.stringify(GameState.orbit))
			assert_true(Achievements.is_unlocked(id), "%s is still there after a save" % id)
			assert_does_not_have(Achievements.check_all(3.0), id, "once")


## The keys are the ones the game writes, and the targets are reached by the story's own steps.
func test_they_ask_for_what_the_chapters_leave() -> void:
	assert_eq(_cond("ochre_lamp_line")["key"], OchreLampLine.DONE)
	assert_eq(_cond("ochre_load_42")["key"], LastHaul.DONE)
	assert_eq(int(_cond("ochre_photos")["target"]), Photos.N)
	for p: String in PLANETS:
		var route: Dictionary = Economy.read_json("res://data/planets/%s/route.json" % p)
		var steps: Array = (route["objectives"] as Array) + (route.get("goals", []) as Array)
		for a: Dictionary in _own(p):
			var c: Dictionary = a["cond"]
			if str(c["type"]) == "stat":
				assert_true(steps.any(func(s: Dictionary) -> bool: return s.get("key") == c["key"] and int(s.get("target", 0)) == int(c["target"])), "%s: a step of the story asks for the same" % a["id"])
	for id: String in CHAPTERS:
		assert_eq(_cond(id)["with"], (CHAPTERS[id] as GDScript).get_script_constant_map()["STATE"], id)


## Chapters that came later are filled in as done for a save that is past them. That is not playing them.
func test_a_chapter_that_was_passed_by_earns_nothing() -> void:
	_stand_on("tidewell")
	for id: String in CHAPTERS:
		var run: Node = autofree((CHAPTERS[id] as GDScript).new())
		run.call("_skip")
		var c: Dictionary = _cond(id)
		assert_gte(float(GameState.stats.get(c["key"], 0)), float(c["target"]), "%s: the card goes on" % id)
		assert_does_not_have(Achievements.check_all(1.0), id)
		assert_eq(Achievements.progress(id), 0.0, id)


func test_an_old_save_earns_what_it_did_and_nothing_else() -> void:
	_stand_on("ochre")
	GameState.flags = {"achievements": {"hex_1": 5.0}, "ochre_line_lit": true}
	GameState.stats.merge({"hexes_cleaned": 1, "ochre_m_photos": 5, "ochre_load_green": 6, "ochre_haul_4": 10, "hubs_woken": 7})
	_wake("ochre")
	var got: Array = Achievements.check_all(9.0)
	assert_eq(got.filter(func(id: String) -> bool: return id in _ids(_all_own())), ["ochre_lamp_line"], "the lamps were lit; a picture and the garden are missing")
	assert_eq(float(Achievements.unlocked_map()["hex_1"]), 5.0, "the old date stays")


## They tell what happens on a planet, so they are listed from the first landing on it.
func test_they_are_listed_once_lumi_has_been_there() -> void:
	var listed := func() -> Array: return _ids(Achievements.shown_defs().filter(func(a: Dictionary) -> bool: return a.has("planet")))
	assert_eq(listed.call(), [])
	_stand_on("ochre")
	assert_eq(listed.call(), _ids(_own("ochre")))
	_stand_on("verdance", ["ochre"] as Array[String])
	assert_eq(listed.call(), _ids(_own("ochre")), "still there when he is home again")
	GameState.flags["achievements"] = {"rime_lake": 5.0}
	assert_eq(listed.call(), _ids(_own("ochre")) + ["rime_lake"], "what is earned is always shown")
	assert_eq(Achievements.shown_unlocked_count(), 1)
	DevHooks.args["close-planets"] = true
	assert_eq(listed.call(), [], "a closed planet's own stay out of the list")


# --- The screen -----------------------------------------------------------------------------------

func test_the_codex_shows_them_with_a_picture() -> void:
	var drawn: String = FileAccess.get_file_as_string("res://ui/research_icons.gd")
	for a: Dictionary in _all_own():
		assert_true(drawn.contains("\t\t\"%s\":" % a["icon"]), "%s: the picture %s exists" % [a["id"], a["icon"]])
	_stand_on("rime")
	HubPlan.state(3)["woken"] = true
	var texts: Array = _codex_texts()
	assert_has(texts, "Warm Windows")
	assert_has(texts, "2 / 16", "two of Rime's bases are awake")
	assert_does_not_have(texts, "The Whole Works", "nothing about Anvil yet")
	_stand_on("verdance", ["rime"] as Array[String])
	texts = _codex_texts()
	assert_has(texts, "Warm Windows", "still listed at home")
	assert_does_not_have(texts, "0 / 16", "but his count is known on Rime only")


func _codex_texts() -> Array:
	var screen := CodexScreen.new()
	add_child_autofree(screen)
	screen.open_screen("achievements")
	var texts: Array = screen.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text.strip_edges())
	screen.close_screen()
	return texts


## In the language files, or in a file whose words go in there at the merge (docs/LOCALIZATION.md).
func test_every_text_is_translated() -> void:
	var fresh: Dictionary = {}
	for f: String in DirAccess.get_files_at(NEW_WORDS):
		if f.ends_with(".json"):
			fresh.merge(Economy.read_json(NEW_WORDS + f))
	var wrong: Array[String] = []
	for l: String in LANGS:
		var book: Translation = load("res://locale/%s.po" % l)
		Settings.locale_override = l
		Settings.apply_language()
		for a: Dictionary in _all_own():
			for text: String in [str(a["name"]), str(a["desc"])]:
				var out := str(book.get_message(text))
				if out == "":
					out = str((fresh.get(text, {}) as Dictionary).get(l, ""))
				if out == "":
					wrong.append("%s has no words for: %s" % [l, text])
				for i: int in out.length():
					if out[i] != " " and not UITheme.font().has_char(out.unicode_at(i)):
						wrong.append("%s: the font lacks %s in: %s" % [l, out[i], out])
			var planet: String = str(Homeward.planet_def(Homeward.planet_index(a["planet"]))["name"])
			var desc := str(book.get_message(str(a["desc"])))
			if desc == "":
				desc = str((fresh.get(a["desc"], {}) as Dictionary).get(l, ""))
			if not desc.contains(planet):
				wrong.append("%s: %s is not named in: %s" % [l, planet, desc])
	assert_eq(wrong, [] as Array[String])


# --- Steam ---------------------------------------------------------------------------------------

func _steam_names() -> Array[String]:
	var out: Array[String] = []
	var f := FileAccess.open("res://docs/steam/achievements.csv", FileAccess.READ)
	f.get_csv_line()
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line()
		if row[0] != "":
			out.append(row[0])
	return out


func test_steam_gets_the_names_it_knows_and_no_other() -> void:
	var later: Array = Homeward.later_cfg()["achievements"]
	var sent: Array = _ids(Achievements.defs().filter(Achievements.on_steam)).filter(func(id: String) -> bool: return not (id in later)) \
		.map(func(id: String) -> String: return SteamService.api_name(id))
	var listed: Array = _steam_names()
	assert_lte(listed.size(), 100, "as many as Steam allows a new game")
	sent.sort()
	listed.sort()
	assert_eq(sent, listed)
	for a: Dictionary in _all_own():
		assert_false(Achievements.on_steam(a), str(a["id"]))


## Steam says no to a name it does not know, the same no as before the user's stats are there. The game
## asked again and stored again every half minute for as long as it ran.
func test_an_unknown_name_is_let_go() -> void:
	_steam.names = _steam_names()
	_steam.names.erase("RACES_PLANET")
	_stand_on("rime")
	GameState.flags["achievements"] = {"hex_1": 1.0, "races_planet": 2.0, "rime_lake": 3.0}
	_steam.here = false
	SteamService.attach(_steam, false)
	SteamService.store_now()
	assert_true(_steam.earned.is_empty())
	assert_true(SteamService._store_pending, "it waits for the user's stats")
	_steam.here = true
	for i: int in 3:
		SteamService.store_now()
	assert_true(_steam.earned.has("HEX_1"), "and what Steam knows gets there")
	assert_false(SteamService._store_pending, "then it rests")
	var asked: int = _steam.asked.size()
	EventBus.achievement_unlocked.emit("rime_hall")
	assert_eq(_steam.asked.size(), asked, "a planet's own is not sent")
	assert_does_not_have(_steam.asked, "RIME_LAKE")
	EventBus.achievement_unlocked.emit("cube_1")
	assert_true(_steam.earned.has("CUBE_1"))


# --- What is counted over several planets ----------------------------------------------------------

func test_bases_count_on_the_planet_they_stand_on() -> void:
	for p: String in ["rime", "anvil"]:
		_stand_on(p)
		var id: String = p + "_bases"
		assert_eq(int(_cond(id)["target"]), HubPlan.entries(p).size(), "every base of %s" % p)
		assert_eq(Achievements.value_of(_cond(id)), 1.0, "Lumi's first base is awake")
		_wake(p, 1)
		assert_does_not_have(Achievements.check_all(1.0), id, "one still sleeps")
		_wake(p)
		assert_has(Achievements.check_all(1.0), id)
	# Anvil's bases have the numbers of Rime's sixteen, and four more.
	_stand_on("anvil", ["rime"] as Array[String])
	_wake("anvil")
	var got: Array = Achievements.check_all(1.0)
	assert_has(got, "anvil_bases")
	assert_does_not_have(got, "rime_bases")
	assert_eq(Achievements.value_of(_cond("rime_bases")), 0.0)


## The Bloom has the same marks on every planet. These three speak of Verdance.
func test_verdance_blooms_on_verdance() -> void:
	var three: Array[String] = ["bloom_meadow", "bloom_verdance", "bloom_evergreen"]
	for p: String in ["ochre", "verdance"]:
		_stand_on(p)
		for id: String in three:
			assert_string_contains(str(Achievements.def(id)["desc"]), "Verdance")
			GameState.flags[_cond(id)["key"]] = true
			assert_eq(Achievements.met(Achievements.def(id)), p == "verdance", "%s on %s" % [id, p])
	_stand_on("ochre")
	GameState.flags["achievements"] = {"bloom_evergreen": 4.0}
	assert_true(Achievements.is_unlocked("bloom_evergreen"), "who has it keeps it")


## Each world lists its own animals; the Codex pages and the pictures come along.
func test_animals_of_every_planet_count() -> void:
	_stand_on("rime")
	var pages: Array = Codex.entries().filter(func(e: Dictionary) -> bool: return str(e["cat"]) == "animals").map(func(e: Dictionary) -> String: return str(e["key"]))
	GameState.flags["fauna_seen"] = [str(pages[0]).get_slice(":", 1)]
	GameState.flags["codex"] = pages.slice(0, 9)
	assert_eq(Achievements.value_of(_cond("naturalist")), 9.0)
	assert_does_not_have(Achievements.check_all(1.0), "naturalist")
	GameState.flags["codex"] = pages.slice(0, 10)
	assert_has(Achievements.check_all(1.0), "naturalist")
	var pictures: Array = _ids(Collection.defs()).filter(func(id: String) -> bool: return id.begins_with("pic_"))
	GameState.flags["trinkets"] = pictures.slice(0, 5) + _ids(Collection.defs()).filter(func(id: String) -> bool: return id.begins_with("photo_"))
	assert_eq(Achievements.value_of(_cond("wild_photos")), 5.0, "a visitor's photo is not one Lumi took")
	assert_does_not_have(Achievements.check_all(1.0), "wild_photos")
	GameState.flags["trinkets"] = pictures.slice(0, 6)
	assert_has(Achievements.check_all(1.0), "wild_photos")
