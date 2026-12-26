extends GutTest
## Synthetic slot heads only. No I/O on a player's profile or live state.
const INDEX := preload("res://systems/favour_index.gd")
const OCHRE_INSTALLED := "res://planet/planets/ochre/favours/favours.gd"


func test_one_finished_per_world_after_json_round_trip_uses_live_work() -> void:
	var slots := {"verdance": 1, "ochre": 2, "tidewell": 3, "rime": 4, "anvil": 5}
	var heads := {
		"1": {"flags": {"verdance_favours": {"vf_piano": {"done": true}}}},
		"2": {"flags": {"ochre_favour_7": [0, 1, 2, 3, 4, 0, 2, 4, 1, 3, 0]}},
		"3": {"flags": {"tw_fun": {"favours": {"favs": {"pipe": {"done": true}}}}}},
		"4": {"flags": {"rime_fun_favours": {"lamps": {"done": true}}}},
		"5": {"flags": {"anvil_fun": {"favours": {"14": {"done": true}}}}}
	}
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(heads))
	var live := {"tw_fun": {"favours": {"favs": {"terns": {"done": true}}}}}
	var reads: Array[int] = []
	var preview := func(slot: int) -> Dictionary:
		reads.append(slot)
		return loaded[str(slot)]
	var result := INDEX._collect("tidewell", live, 3, slots, preview)
	var expected: Array[Dictionary] = [
		{"planet": "verdance", "site": 2, "id": "vf_piano"},
		{"planet": "tidewell", "site": 9, "id": "terns"},
		{"planet": "rime", "site": 3, "id": "lamps"},
		{"planet": "anvil", "site": 14, "id": "14"},
	]
	if ResourceLoader.exists(OCHRE_INSTALLED):
		expected.insert(1, {"planet": "ochre", "site": 7, "id": "ochre_favour_7"})
	assert_eq_deep(result, expected)
	assert_eq_deep(reads, [1, 2, 4, 5])


func test_reading_a_note_or_hearing_it_is_not_completion() -> void:
	var flags := {
		"verdance_favours": {"vf_bus": {"done": false}, "unknown": {"done": true}},
		"ochre_favour_2": [0, 0, 0, 1],
		"ochre_favour_7": [0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0],
		"tw_fun": {"favours": {"asked": ["crab"], "open": "crab",
			"favs": {"crab": {"read": true, "begun": true}, "gone": {"done": true}}}},
		"rime_fun_favours": {"beans": {"row": [1]}, "vanes": {"done": "false"}},
		"anvil_fun": {"favours": {"4": {}, "8": null, "13": {"done": true}}}
	}
	var before := flags.duplicate(true)
	for planet: String in INDEX.PLANETS:
		assert_true(INDEX.on_planet(planet, flags).is_empty(), planet)
	assert_eq_deep(flags, before)


func test_no_phantom_jobs_or_duplicate_reads_from_old_slots() -> void:
	var slots := {"verdance": 1.0, "ochre": 1, "tidewell": 6, "rime": -1, "anvil": 2.5}
	var reads: Array[int] = []
	var preview := func(slot: int) -> Dictionary:
		reads.append(slot)
		return {"flags": ["damaged"]}
	var live := {"anvil_fun": {"favours": {"4": {"done": true}}}}
	assert_true(INDEX._collect("rime", live, 6, slots, preview).is_empty())
	assert_eq_deep(reads, [1])
	assert_true(INDEX.on_planet("unknown", live).is_empty())
	assert_true(INDEX.on_planet("tidewell", {"tw_fun": {"favours": 5}}).is_empty())
	assert_true(INDEX.on_planet("rime", {"rime_fun_favours": null}).is_empty())


func test_same_site_numbers_stay_on_their_own_planet_and_never_alias_a_save() -> void:
	var flags := {"verdance_favours": {"vf_clock": {"done": true}},
		"anvil_fun": {"favours": {"4": {"done": true}, "6": {"done": true}}}}
	var before := flags.duplicate(true)
	var rows := INDEX._collect("anvil", flags, 0, {}, Callable())
	assert_eq(rows.size(), 2)
	if rows.size() != 2:
		return
	rows[0]["site"] = 99
	assert_eq_deep(flags, before)
	assert_eq(INDEX.on_planet("anvil", flags)[0]["site"], 4)
	assert_eq(INDEX.on_planet("verdance", flags).size(), 1)


func test_all_six_ochre_jobs_use_the_saved_work_when_available() -> void:
	var flags := {
		"ochre_favour_2": [0, 0, 0, 0],
		"ochre_favour_3": [3, 3, 3, 3],
		"ochre_favour_4": [2, 2, 2, 2, -1],
		"ochre_favour_5": [2, 2, 2, 2, -1],
		"ochre_favour_6": [3, 0, 0],
		"ochre_favour_7": [0, 1, 2, 3, 4, 0, 2, 4, 1, 3, 0]
	}
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(flags))
	var available := ResourceLoader.exists(OCHRE_INSTALLED)
	assert_eq(INDEX.on_planet("ochre", loaded).size(), 6 if available else 0)
	loaded["ochre_favour_6"] = [3, 1, 1]
	loaded["ochre_favour_7"].pop_back()
	assert_eq(INDEX.on_planet("ochre", loaded).size(), 4 if available else 0)
