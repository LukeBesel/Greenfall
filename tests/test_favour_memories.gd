extends GutTest
## Synthetic slot heads and a detached live slot. No player files are opened.
const Memories := preload("res://ui/favour_memories.gd")

var _before: Array


func before_each() -> void:
	_before = [GameState.flags, PlanetCfg.current, CradleMode.profile, SaveManager.slot, DevHooks.args]
	GameState.flags = {"codex": []}
	PlanetCfg.current = "tidewell"
	CradleMode.profile = CradleMode.default_profile()
	SaveManager.slot = -1
	DevHooks.args = DevHooks.args.duplicate()
	DevHooks.args["open-planets"] = true


func after_each() -> void:
	GameState.flags = _before[0]
	PlanetCfg.current = _before[1]
	CradleMode.profile = _before[2]
	SaveManager.slot = _before[3]
	DevHooks.args = _before[4]


func test_completed_work_on_five_planets_uses_the_live_site_and_four_saved_sites() -> void:
	var slots := {"verdance": 1, "ochre": 2, "tidewell": 3, "rime": 4, "anvil": 5}
	var heads := {
		"1": {"flags": {"verdance_favours": {"vf_tap": {"done": true}, "vf_nest": {"done": false}}}},
		"2": {"flags": {"ochre_favour_2": [0, 0, 0, 0], "ochre_favour_3": [3, 3, 2, 4]}},
		"3": {"flags": {"tw_fun": {"favours": {"favs": {"sign": {"done": true}}}}}},
		"4": {"flags": {"rime_fun_favours": {"brood": {"done": true}}}},
		"5": {"flags": {"anvil_fun": {"favours": {"8": {"done": true}, "4": {"called": true}}}}}
	}
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(heads))
	GameState.flags["tw_fun"] = {"favours": {"favs": {"pipe": {"done": true}, "terns": {"read": true}}}}
	var live := GameState.flags.duplicate(true)
	var saved := loaded.duplicate(true)
	var reads: Array[int] = []
	var read := func(slot: int) -> Dictionary:
		reads.append(slot)
		return loaded[str(slot)]
	var done := FavourIndex._collect("tidewell", GameState.flags, 3, slots, read)
	var book: CodexScreen = add_child_autofree(CodexScreen.new())
	book._build_tab()
	var list: VBoxContainer = add_child_autofree(VBoxContainer.new())
	var pick := book._build_favours(list, "favour:rime:brood", done)
	var buttons := list.find_children("*", "Button", true, false)
	assert_eq(buttons.size(), 5)
	if buttons.size() != 5:
		return
	assert_eq(pick.get("button"), buttons[3])
	var sites := [3, 2, 2, 1, 8]
	var answers := [
		"The tap no longer drips, and the window box has had a drink.",
		"All nine mugs are clean, even the one with the bent handle.",
		"The leak is gone. The birds have a bath instead.",
		"Two ducklings have joined the big duck in the tub.",
		"The vine cutting has five leaves and a cane to climb."
	]
	for i: int in buttons.size():
		var planet: String = FavourIndex.PLANETS[i]
		var place := HubPlan.hub_name(planet, sites[i])
		var b := buttons[i] as Button
		assert_eq(b.text, place)
		assert_false(b.clip_text)
		b.focus_entered.emit()
		assert_eq(book._d_cat.text, Homeward.planet_name(Homeward.planet_index(planet)).to_upper())
		assert_eq(book._d_name.text, place)
		assert_eq(book._d_desc.text, tr(answers[i]))
		assert_false(book._d_watch.visible)
		assert_true(book._d_icon.visible)
	assert_eq_deep(reads, [1, 2, 4, 5])
	assert_eq_deep(GameState.flags, live)
	assert_eq_deep(loaded, saved)


func test_opening_the_codex_restores_a_favour_without_changing_discovery_counts() -> void:
	var book: CodexScreen = add_child_autofree(CodexScreen.new())
	var counts := CodexScreen._entry_counts()
	var key := "favour:tidewell:lantern"
	book._last_entry = key
	GameState.flags["tw_fun"] = {"favours": {"favs": {"lantern": {"done": true}}}}
	book._build_tab()
	assert_eq(book._last_entry, key)
	assert_eq(book._d_name.text, HubPlan.hub_name("tidewell", 7))
	assert_eq(book._d_desc.text, tr("A whale’s shadow fills the sail."))
	assert_eq(book._chosen, book._focus_first)
	assert_eq(CodexScreen._entry_counts(), counts)
	assert_eq(GameState.flags["codex"], [])
	# Rebuilding the same screen for different flags must remove the old selection.
	GameState.flags = {"codex": []}
	book._build_tab()
	assert_ne(book._last_entry, key)
	assert_ne(book._d_desc.text, tr("A whale’s shadow fills the sail."))
	assert_eq(CodexScreen._entry_counts(), counts)


func test_no_section_for_a_closed_planet_or_unknown_work() -> void:
	DevHooks.args.erase("open-planets")
	DevHooks.args["close-planets"] = true
	var records: Array[Dictionary] = [
		{"planet": "anvil", "site": 8, "id": "8"},
		{"planet": "verdance", "site": 2, "id": "brood"},
		{"planet": "verdance", "site": 999, "id": "vf_piano"}
	]
	var book: CodexScreen = add_child_autofree(CodexScreen.new())
	var list: VBoxContainer = add_child_autofree(VBoxContainer.new())
	assert_true(book._build_favours(list, "", records).is_empty())
	assert_eq(list.get_child_count(), 0)


func test_every_completed_favour_has_a_distinct_place_and_outcome() -> void:
	var flags := {
		"verdance_favours": {}, "tw_fun": {"favours": {"favs": {}}},
		"rime_fun_favours": {}, "anvil_fun": {"favours": {}},
		"ochre_favour_2": [0, 0, 0, 0], "ochre_favour_3": [3, 3, 3, 3],
		"ochre_favour_4": [2, 2, 2, 2, -1], "ochre_favour_5": [2, 2, 2, 2, -1],
		"ochre_favour_6": [3, 0, 0], "ochre_favour_7": [0, 1, 2, 3, 4, 0, 2, 4, 1, 3, 0]
	}
	for job: Dictionary in Economy.read_json(FavourIndex.VERDANCE.DATA)["favours"].values():
		flags["verdance_favours"][job["id"]] = {"done": true}
	for id: String in Economy.read_json(FavourIndex.TIDEWELL)["plays"]:
		flags["tw_fun"]["favours"]["favs"][id] = {"done": true}
	for id: String in Economy.read_json(FavourIndex.RIME)["sites"]:
		flags["rime_fun_favours"][id] = {"done": true}
	for site: int in FavourIndex.ANVIL.SITES:
		flags["anvil_fun"]["favours"][str(site)] = {"done": true}
	var done: Array[Dictionary] = []
	for planet: String in FavourIndex.PLANETS:
		done.append_array(FavourIndex.on_planet(planet, flags))
	assert_eq(done.size(), 32)
	var notes := Memories.entries(done)
	assert_eq(notes.size(), done.size())
	var places := {}
	var outcomes := {}
	for note: Dictionary in notes:
		var place := "%s/%s" % [note["planet"], note["name"]]
		assert_false(places.has(place), place)
		places[place] = true
		assert_ne(note["desc"], "")
		assert_false(outcomes.has(note["desc"]), place)
		outcomes[note["desc"]] = true
