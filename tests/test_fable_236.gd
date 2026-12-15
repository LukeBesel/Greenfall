extends GutTest
## [F236] Made-up starter, bridge and return saves in the shapes of save versions 4 to 7
## (tools/fable/f236/corpus.gd), replayed through the game's own SaveManager.migrate,
## GameState.from_dict and GameState.to_dict, and compared by meaning
## (systems/fable/f236/save_semantics.gd). docs/fable/F236.md.

const Sem := preload("res://systems/fable/f236/save_semantics.gd")
const Corpus := preload("res://tools/fable/f236/corpus.gd")

var _state: Dictionary = {}


func before_all() -> void:
	_state = GameState.to_dict()


func after_all() -> void:
	GameState.from_dict(_state)


func _json(v: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(v))


## One pass through the game: bring up to date, load, write.
func _replay(save: Dictionary) -> Dictionary:
	var d: Dictionary = SaveManager.migrate(_json(save))
	GameState.from_dict(d)
	return _json(GameState.to_dict())


## The facts an aged save must mean after the replay, from the hand-written rules.
func _expected(stage: String, version: int) -> Dictionary:
	var want: Dictionary = Sem.facts(_json(Corpus.current(stage)))
	var owed: Dictionary = Corpus.owed(version)
	want["wallet/cubes"] = float(want["wallet/cubes"]) + float(owed["cubes"])
	want["wallet/parts"] = float(want["wallet/parts"]) + float(owed["parts"])
	return want


func test_key_order_and_number_type_do_not_change_the_fingerprint() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 236
	var n := 0
	for stage: String in Corpus.STAGES:
		for v: int in Corpus.VERSIONS:
			var save: Dictionary = Corpus.aged(stage, v)
			var print0: String = Sem.fingerprint(save)
			assert_eq(Sem.fingerprint(_json(save)), print0, "%s v%d: ints read back as floats" % [stage, v])
			for i: int in 5:
				var other: Variant = Sem.shuffled(save, rng)
				if JSON.stringify(other, "", false) != JSON.stringify(save, "", false):
					n += 1
				assert_eq(Sem.fingerprint(other), print0, "%s v%d shuffle %d" % [stage, v, i])
				assert_eq(Sem.drift(Sem.facts(save), Sem.facts(other)), [], "%s v%d shuffle %d facts" % [stage, v, i])
	assert_gt(n, 50, "the shuffles really wrote the keys in another order (%d of 60)" % n)


func test_every_version_of_every_moment_means_the_same_after_the_game_loads_it() -> void:
	var lines: PackedStringArray = []
	for stage: String in Corpus.STAGES:
		for v: int in Corpus.VERSIONS:
			var got: Dictionary = Sem.facts(_replay(Corpus.aged(stage, v)))
			var d: Array = Sem.drift(_expected(stage, v), got, [], 1e-9)
			lines.append("%s v%d: %d drifted %s" % [stage, v, d.size(), str(d).left(300)])
			assert_eq(d, [], "%s written by version %d" % [stage, v])
	gut.p("\n".join(lines))
	# The Ledger refund of a version 4 save is 134.4 Parts: 134 show, 0.4 is carried.
	var v4: Dictionary = _replay(Corpus.aged("starter", 4))
	assert_almost_eq(Sem._amount(v4["currencies"]["parts"]), 134.0, 1e-9, "Parts show whole")
	assert_almost_eq(float(v4["flags"]["whole_carry"]["parts"]), 0.4, 1e-6, "the fraction is carried, not lost")


func test_shuffled_old_saves_replay_to_the_same_meaning() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2360
	for stage: String in Corpus.STAGES:
		for v: int in Corpus.VERSIONS:
			var plain: Dictionary = _replay(Corpus.aged(stage, v))
			for i: int in 3:
				var mixed: Dictionary = _replay(Sem.shuffled(Corpus.aged(stage, v), rng))
				mixed["saved_unix"] = plain["saved_unix"]
				assert_eq(Sem.fingerprint(mixed), Sem.fingerprint(plain), "%s v%d shuffle %d: the whole written save" % [stage, v, i])


func test_a_second_and_third_replay_change_nothing() -> void:
	for stage: String in Corpus.STAGES:
		for v: int in Corpus.VERSIONS:
			var once: Dictionary = _replay(Corpus.aged(stage, v))
			var twice: Dictionary = _replay(once)
			var thrice: Dictionary = _replay(twice)
			for d: Dictionary in [twice, thrice]:
				d["saved_unix"] = once["saved_unix"]
			assert_eq(Sem.fingerprint(twice), Sem.fingerprint(once), "%s v%d second replay" % [stage, v])
			assert_eq(Sem.fingerprint(thrice), Sem.fingerprint(once), "%s v%d third replay" % [stage, v])


func test_old_only_things_are_gone_and_clocks_are_on_play_time() -> void:
	for stage: String in Corpus.STAGES:
		for v: int in Corpus.VERSIONS:
			var out: Dictionary = _replay(Corpus.aged(stage, v))
			var text: String = JSON.stringify(out)
			for word: String in ["seedling", "\"drip\"", "ledger", "offline_units", "junk_left", "welcome_backs", "press_hopper", "\"seeds\""]:
				assert_false(text.contains(word), "%s v%d still holds %s" % [stage, v, word])
			var rs: Variant = (out["flags"] as Dictionary).get("research")
			if rs is Dictionary:
				var a: Dictionary = (rs as Dictionary)["active"]
				var played: float = float(out["stats"]["time_played"])
				assert_almost_eq(played - float(a["start"]), Corpus.RESEARCH_DONE_S, 1e-6, "%s v%d: the running research keeps its %d s done" % [stage, v, int(Corpus.RESEARCH_DONE_S)])


func test_the_detector_sees_one_changed_fact_and_ignores_reordered_lists() -> void:
	var base: Dictionary = _json(Corpus.current("return"))
	var facts: Dictionary = Sem.facts(base)
	var changes: Dictionary = {
		"one cube": func(d: Dictionary) -> void: d["currencies"]["cubes"] = Corpus._big(2364801.0),
		"a robot's tier": func(d: Dictionary) -> void: d["orbit"]["robots"]["robots"][2]["tier"] = 1,
		"a robot's role": func(d: Dictionary) -> void: d["orbit"]["robots"]["robots"][0]["role"] = "haul",
		"a robot gone": func(d: Dictionary) -> void: (d["orbit"]["robots"]["robots"] as Array).remove_at(1),
		"a painted cell gone": func(d: Dictionary) -> void: (d["orbit"]["robots"]["zones"]["clean"] as Array).pop_back(),
		"a bale's value": func(d: Dictionary) -> void: d["orbit"]["robots"]["bales"][0]["value"] = 37.0,
		"a base level": func(d: Dictionary) -> void: d["orbit"]["site_state"]["levels"][7] = 2,
		"two base levels swapped": func(d: Dictionary) -> void: d["orbit"]["site_state"]["levels"] = [2, 4, 1, 2, 1, 1, 1, 3, 1, 1],
		"flight order": func(d: Dictionary) -> void: d["orbit"]["hubs_flown"] = [3, 7, 0],
		"an upgrade level": func(d: Dictionary) -> void: d["upgrades"]["baler"] = 2,
		"an achievement gone": func(d: Dictionary) -> void: (d["flags"]["achievements"] as Dictionary).erase("bridge"),
		"a codex page gone": func(d: Dictionary) -> void: (d["flags"]["codex"] as Array).pop_back(),
		"the story step": func(d: Dictionary) -> void: d["flags"]["objective_step"] = 23,
		"the paid landing": func(d: Dictionary) -> void: d["flags"]["landing_claim_id"] = 1,
	}
	for name: String in changes:
		var d: Dictionary = base.duplicate(true)
		(changes[name] as Callable).call(d)
		assert_eq(Sem.drift(facts, Sem.facts(d)).size(), 1, "%s shows as exactly one drifted fact" % name)
	var same: Dictionary = base.duplicate(true)
	(same["orbit"]["robots"]["robots"] as Array).reverse()
	(same["orbit"]["robots"]["zones"]["clean"] as Array).reverse()
	(same["flags"]["codex"] as Array).reverse()
	(same["flags"]["goals_done"] as Array).reverse()
	assert_ne(Sem.fingerprint(same), Sem.fingerprint(base), "the text differs")
	assert_eq(Sem.drift(facts, Sem.facts(same)), [], "lists without an order of their own may be written in any order")
