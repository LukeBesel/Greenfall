extends GutTest
## [camp2] Everything but the bench and the bin is a Hub build (systems/camp/hub_builds.gd,
## data/builds.json): one-time builds drop off once built, tiered ones offer only their next tier,
## each base level opens its own (the rest wait), nothing is listed before its story, and old saves keep what already stood.

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _districts: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_world = GameState.world
	_districts = GameState.districts
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	GameState.districts = _districts


func _ids(kind: String) -> Array:
	return HubBuilds.available(null, kind).map(func(e: Dictionary) -> String: return str(e["id"]))


func test_every_build_has_a_kind_and_a_name() -> void:
	assert_gte(HubBuilds.ids().size(), 12)
	for id: String in HubBuilds.ids():
		assert_true(str(HubBuilds.def(id).get("kind", "")) in ["one_time", "tiered"], "%s has a kind" % id)
	for id: String in YardBuilds.IDS:
		assert_true(id in HubBuilds.ids(), "%s is in data/builds.json" % id)
		assert_ne(str(HubBuilds.entry(null, id)["name"]), id, "%s has a display name" % id)


func test_fresh_base_offers_only_unlocked_things() -> void:
	var once: Array = _ids("one_time")
	for id: String in ["shack", "generator", "lamps"]:
		assert_has(once, id)
	for id: String in ["composter", "nursery", "conveyor", "telescope", "museum"]:
		assert_does_not_have(once, id, "%s isn't offered before it is unlocked" % id)
	assert_eq(_ids("tiered"), [], "no upgrade for a bin that isn't built yet")
	Camp.set_bin_ok(true)
	assert_eq(_ids("tiered"), ["trash_bin"], "the bin's next level is the only upgrade")
	GameState.flags["first_sprout"] = true
	assert_does_not_have(_ids("one_time"), "composter", "[v13goals] no seeds to press: the compost press never opens, even for an old save's flag")


## The base levels, in one table (data/builds.json; the machines' research in data/research.json).
func test_each_base_level_opens_its_builds() -> void:
	var levels := {"signal_tower": 1, "glim": 1, "bot_bay": 1, "shuttle": 1, "shack": 1, "generator": 1, "lamps": 1,
		"locker": 2, "radio": 2, "camera_bot": 2, "air_scrubber": 2, "conveyor": 2, "auto_baler": 3, "recycler": 4, "telescope": 4}
	for id: String in levels:
		assert_eq(HubBuilds.base_level(id), levels[id], id)
	assert_eq(range(1, TrashBin.max_level() + 1).map(func(t: int) -> int: return HubBuilds.base_level("trash_bin", t)), [1, 1, 2, 3, 4])
	assert_eq(range(1, SignalTower.max_tier() + 1).map(func(t: int) -> int: return HubBuilds.base_level("signal_tower", t)), [1, 1, 3, 5])
	assert_eq([BenchTiers.base_level(2), BenchTiers.base_level(3), BenchTiers.base_level(4)], [1, 2, 3])
	for level: int in range(2, 6):
		var fresh: Array = HubBuilds.opens(null, level) + HubBuilds.opens_research(level)
		assert_true(level == 5 or not fresh.is_empty(), "base level %d opens something" % level)
	assert_has(HubBuilds.opens(null, 2), "Locker")
	assert_has(HubBuilds.opens(null, 2), "Research Desk", "without the workbench's own name")
	assert_has(HubBuilds.opens_research(3), "Auto-Baler")


func _base_ids() -> Array:
	return BenchLists.upgrades(null).filter(func(r: Dictionary) -> bool: return r["cat"] == "base").map(func(r: Dictionary) -> String: return str(r["id"]))


func test_a_build_above_the_base_level_waits_and_takes_no_money() -> void:
	GameState.add_currency("cubes", BigNum.from_float(1.0e6))
	GameState.add_currency("parts", BigNum.from_float(1.0e4))
	Camp.set_bench_ok(true)
	var before: Dictionary = GameState.currencies.duplicate()
	assert_eq(str(HubBuilds.entry(null, "locker")["reason"]), "Requires base level 2.")
	assert_false(HubBuilds.build(null, "locker"))
	assert_eq(GameState.get_currency("cubes").to_float(), (before["cubes"] as BigNum).to_float())
	GameState.world["hub_level"] = 2
	assert_eq(str(HubBuilds.entry(null, "locker")["reason"]), "")
	assert_true(HubBuilds.build(null, "locker"))


## One list: what the level allows, then at most two things of the next level, nothing further off.
func test_the_base_list_holds_the_builds() -> void:
	Camp.set_bin_ok(true)
	Camp.set_bench_ok(true)
	var ids: Array = _base_ids()
	for id: String in ["shack", "generator", "lamps", "bot_bay", "hb_trash_bin"]:
		assert_has(ids, id)
	assert_has(ids, "locker", "a look at the next level")
	assert_does_not_have(ids, "camera_bot", "Blink stays a surprise")
	assert_gt(ids.find("locker"), ids.find("lamps"), "after what can be built now")
	GameState.world["hub_level"] = 2
	assert_has(_base_ids(), "camera_bot")
	assert_does_not_have(_base_ids(), "radio", "the start radio is the CD player here: nothing to buy")
	assert_does_not_have(HubBuilds.opens(null, 2), "CD Player", "nor announced")


## A save from before the levels: what stands above the base's level stays, and is not sold again.
func test_old_saves_keep_builds_above_their_level() -> void:
	GameState.world = {"hub_level": 1, "camp": {"bench": true, "built": {"locker": true, "radio": true}},
		"stations": {"recycler": true}, "trash_bin": {"level": 4}}
	GameState.flags["signal_tower"] = 3
	GameState.add_currency("cubes", BigNum.from_float(1.0e7))
	GameState.add_currency("parts", BigNum.from_float(1.0e5))
	for id: String in ["locker", "radio", "recycler"]:
		assert_true(HubBuilds.is_built(null, id), id)
		assert_false(HubBuilds.listed(null, id), "%s is not offered twice" % id)
		assert_false(HubBuilds.build(null, id))
	assert_eq(SignalTower.tier(), 3)
	assert_eq(TrashBin.level(), 4)
	assert_eq(GameState.get_currency("cubes").to_float(), 1.0e7, "nothing was charged")
	assert_false(HubBuilds.opens(null, 2).has("Locker"), "nor announced again")


## Research a save has already paid for stays usable, whatever the base's level.
func test_a_researched_machine_never_waits_for_a_level() -> void:
	GameState.world["hub_level"] = 1
	GameState.flags["research_done"] = {}
	Research.grant("recycler")
	assert_false(HubBuilds.level_locked(null, "recycler"))


func test_one_time_builds_drop_off_and_need_the_bench() -> void:
	GameState.add_currency("cubes", BigNum.from_float(1.0e5))
	GameState.add_currency("parts", BigNum.from_float(1.0e3))
	assert_ne(str(HubBuilds.entry(null, "shack")["reason"]), "", "the bench comes first")
	assert_false(HubBuilds.build(null, "shack"))
	Camp.set_bench_ok(true)
	assert_true(HubBuilds.build(null, "shack"))
	assert_does_not_have(_ids("one_time"), "shack", "built: off the list")
	assert_has(HubBuilds.built_names(null), "Lean-to")
	assert_false(HubBuilds.build(null, "shack"), "only once")


func test_tiered_shows_only_the_next_tier() -> void:
	Camp.set_bin_ok(true)
	GameState.add_currency("cubes", BigNum.from_float(1.0e6))
	var e: Dictionary = HubBuilds.entry(null, "trash_bin")
	assert_eq(str(e["kind"]), "tiered")
	assert_eq(str(e["name"]), str(TrashBin.level_def(2)["name"]))
	assert_true(HubBuilds.build(null, "trash_bin"))
	assert_eq(str(HubBuilds.entry(null, "trash_bin")["name"]), str(TrashBin.level_def(3)["name"]), "then the one after")
	assert_eq(HubBuilds.kind_now("signal_tower"), "one_time", "the first tower is a building")
	GameState.flags["signal_tower"] = 1
	assert_eq(HubBuilds.kind_now("signal_tower"), "tiered", "its next tiers are upgrades")


func test_old_saves_keep_what_stood() -> void:
	GameState.world = {"field": {}, "hub_level": 2}
	GameState.flags["first_sprout"] = true
	Camp.migrate2()
	for id: String in ["shack", "generator", "lamps", "composter"]:
		assert_true(YardBuilds.built(id), "%s already stood: built" % id)
	GameState.world = {}
	GameState.flags = {}
	Camp.migrate2()
	for id: String in ["shack", "generator", "lamps", "composter"]:
		assert_false(YardBuilds.built(id), "a fresh base has no %s" % id)
	var comp := Composter.new()
	assert_false(comp.active(), "an unbuilt compost press does nothing")
	comp.free()
