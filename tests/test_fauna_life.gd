extends GutTest
## Sleep, drink, play, herds and robots (fauna/fauna_life.gd), and each planet's own animals.


func test_bedtime_has_a_gap_between_lying_down_and_getting_up() -> void:
	var day: Dictionary = {"sleep": "night"}
	assert_false(FaunaLife.bedtime(day, 0.5, false), "dusk: still up")
	assert_true(FaunaLife.bedtime(day, 0.5, true), "the same light at dawn: still asleep")
	assert_true(FaunaLife.bedtime(day, 0.9, false))
	assert_false(FaunaLife.bedtime(day, 0.1, true))
	var owl: Dictionary = {"sleep": "day"}
	assert_true(FaunaLife.bedtime(owl, 0.0, false))
	assert_false(FaunaLife.bedtime(owl, 1.0, true))
	assert_false(FaunaLife.bedtime({}, 1.0, false), "a species with no habits never lies down")


func test_a_planet_can_send_a_shared_animal_away_and_recolour_it() -> void:
	FaunaRules.cfg()
	FaunaRules._off["planet:nowhere"] = ["rabbit"]
	assert_true(FaunaRules.in_region(FaunaRules.def("rabbit"), ["wild"]))
	assert_false(FaunaRules.in_region(FaunaRules.def("rabbit"), ["wild", "planet:nowhere"]))
	assert_true(FaunaRules.in_region(FaunaRules.def("fox"), ["wild", "planet:nowhere"]))
	FaunaRules._off.erase("planet:nowhere")


func test_min_planet_waits_for_the_whole_planet() -> void:
	var d: Dictionary = {"id": "x", "regions": ["wild"], "where": "land", "levels": [1, 5], "min_planet": 0.4}
	var ctx: Dictionary = {"hex": 1, "level": 3, "clean": true, "area": 1.0}
	FaunaRules.planet_clean = 0.2
	assert_false(FaunaRules.suits(d, ctx, ["wild"], false))
	FaunaRules.planet_clean = 0.4
	assert_true(FaunaRules.suits(d, ctx, ["wild"], false))
	FaunaRules.planet_clean = 1.0


## Every animal on every planet: a model, a page in the Codex, a photo in the Collection, sane habits.
func test_every_animal_is_complete() -> void:
	var known: Array = ["sleep", "lie", "nod", "drink", "play", "watch", "watch_m", "herd", "shy", "run"]
	var seen: Dictionary = {}
	for d: Dictionary in FaunaRules.defs():
		var id: String = str(d["id"])
		assert_false(seen.has(id), id + " is listed once")
		seen[id] = true
		assert_true(FaunaModels.has(id) or FaunaModels.has(id + "_fly"), id + " has a model")
		assert_false(Codex.entry("animals:" + id).is_empty(), id + " has a Codex page")
		assert_false(Collection.def("pic_" + id).is_empty(), id + " has a photo")
		for k: String in d.get("life", {}):
			assert_has(known, k, id)
		if d.has("rig"):
			assert_true(FaunaRig.available(str(d["rig"])), id + " has its skinned model")
	for pid: String in PlanetCfg.ids():
		for gone: String in PlanetFiles.read(pid, "fauna.json").get("not_here", []):
			assert_true(seen.has(gone), "%s sends away %s, which exists" % [pid, gone])
		for one: String in PlanetFiles.read(pid, "fauna.json").get("looks", {}):
			assert_true(seen.has(one), "%s recolours %s, which exists" % [pid, one])
