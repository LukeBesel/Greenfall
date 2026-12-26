extends GutTest
## Hand-written slices of each writer. No current defaults in the input and
## no disk access or profile changes. References name the historical revisions.
## test_old_saves.gd separately exercises whole scenes and compressed files.


## OrbitMigrate reads these four references from the active world.
var _live: Array


func before_each() -> void:
	_live = [GameState.world, GameState.flat_world, GameState.planet_state, GameState.orbit]


func after_each() -> void:
	GameState.world = _live[0]
	GameState.flat_world = _live[1]
	GameState.planet_state = _live[2]
	GameState.orbit = _live[3]


func _wire(value: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(value))


## The same JSON numbers as a file, then the same migration and state reader
## as Continue. Save it as today's game would and read that version too.
func _twice(old: Dictionary) -> Dictionary:
	var raw := _wire(old)
	assert_true(SaveManager.well_formed(raw))
	var upgraded := SaveManager.migrate(raw)
	assert_eq(int(upgraded["version"]), GameState.SAVE_VERSION)
	assert_eq_deep(SaveManager.migrate(upgraded.duplicate(true)), upgraded)
	var first = autofree(preload("res://autoload/GameState.gd").new())
	first.from_dict(upgraded)
	var saved := _wire(first.to_dict())
	assert_true(SaveManager.well_formed(saved))
	var second = autofree(preload("res://autoload/GameState.gd").new())
	second.from_dict(SaveManager.migrate(saved))
	return second.to_dict()


func _balance(d: Dictionary, id: String) -> float:
	var pair: Variant = d["currencies"][id]
	assert_true(pair is Array)
	return BigNum.from_serialized(pair).to_float()


## The first importer and test (d4d8f0446) document the unversioned prototype.
func test_v0_plain_fractional_cubes_become_a_serialized_balance() -> void:
	var d := _twice({"currencies": {"cubes": 487.625}})
	assert_almost_eq(_balance(d, "cubes"), 487.625, 0.00001)
	assert_eq(int(d["currencies"]["cubes"][1]), 2)
	assert_eq(_balance(d, "parts"), 0.0)


## ed48201a6, BigNum.serialize, Contracts.slots and RobotBuilder.st.
func test_v1_fold_stock_and_fragments_without_spending_the_builder_inventory() -> void:
	var d := _twice({"version": 1,
		"currencies": {"cubes": [1.25, 2], "data": [3, 0], "trinkets": [2, 0], "seeds": [2, 0],
			"bolts": [1.1, 1], "sheet_metal": [7, 0], "plastic_stock": [2, 0],
			"glass_cullet": [3, 0], "tokens": [4, 0]},
		"flags": {"builder": {"inv": {"light_frame": 2}, "fragments": 2},
			"contracts": {"done_total": 7, "slots": [{"tpl": "events", "state": "active", "tokens": 5},
				{"tpl": "clean_hexes", "state": "active", "left": 35.0}]}}})
	assert_eq(d["currencies"].size(), 2)
	assert_almost_eq(_balance(d, "cubes"), 505.0, 0.0001)  # 125 + 30 + 300 + 50
	assert_almost_eq(_balance(d, "parts"), 137.0, 0.0001)  # 55 + 7 + 2 + 3 + 20 + 50
	var flags: Dictionary = d["flags"]
	assert_true(flags["money_migrated"])
	assert_eq(int(flags["builder"]["fragments"]), 0)
	assert_eq(int(flags["builder"]["inv"]["light_frame"]), 2)
	var book: Dictionary = flags["contracts"]
	assert_eq(int(book["done_total"]), 7)
	assert_eq(book["slots"][0]["state"], "wait")
	assert_eq(float(book["slots"][0]["wait"]), 30.0)
	assert_eq(book["slots"][1]["tpl"], "clean_hexes")
	assert_eq(float(book["slots"][1]["left"]), 35.0)


## 5db7ed80a upgrades and de5d2e60a's old_save_grant. The last paid
## levels plus the grant exceed both current caps. All levels must survive.
func test_v2_baler_lift_and_pace_grant_keep_the_paid_levels() -> void:
	var d := _twice({"version": 2,
		"upgrades": {"compartment_size": 24, "scoop_speed": 13, "tread_speed": 2}})
	assert_true(d["flags"]["pace_migrated"])
	var levels: Dictionary = d["upgrades"]
	assert_eq(int(levels["baler"]), 1)
	assert_eq(int(levels["lift_strength"]), 2)
	assert_eq(int(levels["tread_speed"]), 2)
	for id: String in ["compartment_size", "scoop_speed"]:
		var paid := 28 if id == "compartment_size" else 18
		var cap := Economy.upgrade_max(id)
		assert_eq(int(levels[id]), mini(paid, cap))
		var kept: Dictionary = d["flags"].get("levels_over", {})
		assert_eq(int(kept.get(id, levels[id])), paid)


## de5d2e60a robots/fleet.gd and data/parts.json. Use the old five
## salvage values, even though today's pickups pay different amounts.
func test_v3_turn_all_rarities_including_two_identical_cores_into_parts_once() -> void:
	var d := _twice({"version": 3, "currencies": {"parts": [4.2, 1]},
		"upgrades": {"baler": 1, "lift_strength": 1, "compartment_size": 2},
		"parts": [{"type": 0, "rarity": 0}, {"type": 1, "rarity": 1},
			{"type": 2, "rarity": 2}, {"type": 3, "rarity": 3},
			{"type": 3, "rarity": 3}, {"type": 4, "rarity": 4}]})
	assert_true(d["parts"].is_empty())
	assert_eq(float(d["flags"]["parts_migrated"]), 845.0)
	assert_almost_eq(_balance(d, "parts"), 887.0, 0.0001)
	assert_eq(int(d["upgrades"]["lift_strength"]), 1)
	assert_eq(int(d["upgrades"]["compartment_size"]), 2)


## The parallel UI2 writer f13319e79 also wrote 3, but had already paid
## for its item list. Its receipt must never be spent as a second balance.
func test_v3_with_items_already_paid_keeps_the_wallet() -> void:
	var d := _twice({"version": 3, "currencies": {"parts": [1.56, 2]}, "parts": [],
		"flags": {"parts_migrated": 150.0}})
	assert_almost_eq(_balance(d, "parts"), 156.0, 0.0001)
	assert_true(d["parts"].is_empty())


## 10a876649 GameState._districts_for_save mirrors the current district
## in "world". Two jammers at a different base cost 1 + 2.2 times 900/42.
func test_v4_refund_a_remote_base_and_keep_the_fraction_of_a_part() -> void:
	var d := _twice({"version": 4, "current_hub": 0, "world": {"hub_level": 3},
		"districts": {"0": {"hub_level": 3}, "1": {"hub_level": 2, "ledger_jammers": 2}},
		"currencies": {"cubes": [2, 1], "parts": [6, 0]},
		"flags": {"ledger_act": 3, "wren_awake": true, "shards_found": ["maint_log", "ledger_memo"],
			"codex": ["shards:ledger_memo", "sightings:ledger_wreck", "homeward:ledger_system"]}})
	assert_almost_eq(_balance(d, "cubes"), 2900.0, 0.0001)
	assert_almost_eq(_balance(d, "parts"), 140.0, 0.0001)
	var flags: Dictionary = d["flags"]
	assert_almost_eq(float(flags["whole_carry"]["parts"]), 0.4, 0.0001)
	assert_false(d["districts"]["1"].has("ledger_jammers"))
	assert_eq(int(d["districts"]["1"]["hub_level"]), 2)
	assert_false(flags.has("ledger_act"))
	assert_true(flags["wren_awake"])
	assert_eq_deep(flags["shards_found"], ["maint_log", "pause_memo"])
	assert_eq_deep(flags["codex"], ["shards:pause_memo", "homeward:buried_worlds"])


## ded0ea2bf systems/research.gd, automation/rocket_tiers.gd and
## core/offline.gd. No call to the system clock should affect these debts.
func test_v5_preserve_only_the_play_time_remaining_at_the_save() -> void:
	var d := _twice({"version": 5, "saved_unix": 1795000100,
		"stats": {"time_played": 340, "welcome_backs": 3, "offline_best_s": 7200},
		"world": {"hub_level": 5, "junk_left": 36.5, "offline_units": 4.5},
		"flags": {"rocket_tier": 1, "rocket_ready_unix": 1795000115,
			"research": {"done": ["scoop_beam"], "queue": [],
				"active": {"id": "salvage_logic", "start": 1795000088, "dur": 240}}}})
	var flags: Dictionary = d["flags"]
	assert_false(flags.has("rocket_ready_unix"))
	assert_eq(float(flags["rocket_ready_at"]), 355.0)
	var active: Dictionary = flags["research"]["active"]
	assert_eq(active["id"], "salvage_logic")
	assert_eq(float(active["start"]), 328.0)
	assert_eq(float(active["dur"]), 240.0)
	assert_eq_deep(flags["research"]["done"], ["scoop_beam"])
	assert_false(d["world"].has("offline_units"))
	assert_false(d["world"].has("junk_left"))
	assert_eq(int(d["world"]["hub_level"]), 5)
	assert_false(d["stats"].has("welcome_backs"))
	assert_false(d["stats"].has("offline_best_s"))
	assert_eq(float(d["stats"]["time_played"]), 340.0)


## a24e19f80, SphereCrew.to_dict inside OrbitCrews.save_crew and
## Garden.persist_sparse. The timer in this build is already on play time.
func test_v6_change_planting_robots_and_keep_the_garden_and_play_clock() -> void:
	var bed := ["AQ==", "Ag==", "AACAPw==", "AAAAPw=="]
	var d := _twice({"version": 6, "saved_unix": 1796500000,
		"currencies": {"cubes": [3.5, 1], "seeds": [3, 0], "parts": [1.8, 1]},
		"stats": {"time_played": 700, "plants_planted": 1},
		"flags": {"press_hopper": 0.75, "rocket_ready_at": 730,
			"research": {"done": [], "queue": [],
				"active": {"id": "scoop_beam", "start": 688, "dur": 30}},
			"contracts": {"slots": [{"state": "offer", "tpl": "plant"},
				{"state": "active", "tpl": "streak", "left": 18}, {"state": "active", "tpl": "sustain"}]}},
		"orbit": {"schema": 2, "hub_worlds": {"0": {"garden": {"cells": {"100": bed}}}},
			"robots": {"v": 1, "robots": [
				{"name": "S-2", "type": "seedling", "tier": 2, "hub": 90, "dir": [0, 1, 0]},
				{"name": "D-7", "type": "drip", "tier": 1, "hub": 22, "dir": [0, 0, 1]}]}}})
	assert_false(d["currencies"].has("seeds"))
	assert_almost_eq(_balance(d, "cubes"), 110.0, 0.0001)
	assert_almost_eq(_balance(d, "parts"), 18.0, 0.0001)
	var flags: Dictionary = d["flags"]
	assert_true(flags["planting_dropped"])
	assert_false(flags.has("press_hopper"))
	assert_eq(float(flags["research"]["active"]["start"]), 688.0)
	assert_eq(float(flags["rocket_ready_at"]), 730.0)
	var slots: Array = flags["contracts"]["slots"]
	assert_eq(slots[0]["state"], "wait")
	assert_eq(slots[2]["state"], "wait")
	assert_eq(slots[1]["tpl"], "streak")
	assert_eq(float(slots[1]["left"]), 18.0)
	var crew: Array = d["orbit"]["robots"]["robots"]
	assert_eq(crew.size(), 2)
	for i: int in 2:
		assert_eq(crew[i]["type"], "scoopie")
		assert_eq(crew[i]["name"], ["S-2", "D-7"][i])
		assert_eq(int(crew[i]["tier"]), 2 - i)
		assert_eq(int(crew[i]["hub"]), [90, 22][i])
	assert_eq_deep(d["orbit"]["hub_worlds"]["0"]["garden"]["cells"]["100"], bed)
	assert_eq(int(d["stats"]["plants_planted"]), 1)


## 8ea18108f also writes 6, after planting was removed but before clock
## conversion. No rocket key here, so only the active project gives it away.
func test_other_v6_research_alone_marks_the_system_clock() -> void:
	var d := _twice({"version": 6, "saved_unix": 1796500000, "stats": {"time_played": 700},
		"flags": {"planting_dropped": true, "research": {"done": [], "queue": [],
			"active": {"id": "scoop_beam", "start": 1796499988, "dur": 30}}}})
	var flags: Dictionary = d["flags"]
	assert_eq(float(flags["research"]["active"]["start"]), 688.0)
	assert_false(flags.has("rocket_ready_at"))


## 7f72200bc SliceOrbit.persist_save and SphereField.to_dict. The globe
## schema advances independently of the world version, on entering orbit.
func test_orbit_schema_one_keeps_the_explicit_planet_cargo_and_survey() -> void:
	var orbit := {"schema": 1, "planet_id": "rime", "freq": 154,
		"seed": 4471, "cells_n": 237162, "day_t": 33.5, "hexes_paid": {"23": true},
		"field": {"seed": 4471, "parts_found": "AQAAAA==", "unlocked": "AgAAAA=="},
		"lumi": {"at": [0, 1, 0, 0.5], "fwd": [1, 0, 0],
			"cargo": {"compartment": {"fill": 0.5, "contents": {"metal": 0.5}}, "carried": []}}}
	var d := _twice({"version": 4, "orbit": orbit})
	var expected := _wire(orbit)
	expected["schema"] = OrbitSave.SCHEMA
	expected["hubs"] = {}
	expected["hub_worlds"] = {}
	var upgraded := OrbitSave.migrate(d["orbit"])
	assert_eq_deep(upgraded, expected)
	assert_true(OrbitSave.site_cells(upgraded).is_empty())
	assert_eq(OrbitSave.hub_level(upgraded, 0), 1)
	assert_eq_deep(OrbitSave.migrate(_wire(upgraded)), expected)


## The level-6 flat survey in de5d2e60a (PlanetData.to_dict) is a
## separate import. Check the portable part without building a full globe.
func test_flat_survey_moves_the_bin_and_cargo_but_leaves_flat_positions() -> void:
	var compartment := {"contents": {"metal": 0.35}, "fill": 0.35}
	var bale := {"value": [3.25, 1], "dominant": "metal", "volume": 2.5}
	var d := _twice({"version": 3, "planet_state": {"level": 6, "seed": 4471},
		"world": {"hub_level": 3, "field": {"seed": 4471, "radius": 8}, "camp": {},
			"patch": {"pos": [12, 0, 2], "yaw": 0.5, "compartment": compartment, "carried": [bale]}}})
	GameState.world = d["world"]
	GameState.flat_world = null
	GameState.planet_state = d["planet_state"]
	GameState.orbit = d["orbit"]
	assert_true(OrbitMigrate.can_migrate(128))
	assert_false(OrbitMigrate.can_migrate(154))
	var home := OrbitMigrate.hub_world()
	assert_true(home["camp"]["bin"])
	assert_eq(int(home["hub_level"]), 3)
	assert_false(home.has("field"))
	assert_false(GameState.world["camp"].has("bin"), "the old district is still independent")
	assert_eq_deep(OrbitMigrate.lumi_cargo(), _wire({"compartment": compartment, "carried": [bale]}))
	GameState.orbit = {"schema": 2}
	assert_false(OrbitMigrate.can_migrate(128), "a second landing does not import the district again")
