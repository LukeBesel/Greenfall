extends GutTest
## [money] Three currencies (core/currencies.gd, data/currencies.json): the alias layer for the
## retired ids, cost folding, the v1 -> v2 save migration, and that every data file only prices
## things in cubes / parts / seeds.

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.currencies = {}
	Currencies.warn_legacy = false


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	Currencies.warn_legacy = true


func _f(id: String) -> float:
	return GameState.get_currency(id).to_float()


func test_exactly_three_currencies() -> void:  # [v13goals] two now: seeds went with planting
	assert_eq(Currencies.ids(), ["cubes", "parts"] as Array[String])
	var ids: Array = []
	for c: Dictionary in Currencies.cfg()["currencies"]:
		ids.append(str(c["id"]))
		assert_ne(str(c.get("icon", "")), "", "%s has an icon" % c["id"])
	assert_eq(ids, ["cubes", "parts"])
	for k: String in (Currencies.cfg()["legacy"] as Dictionary):
		assert_true(Currencies.canonical(k) in Currencies.IDS, "%s maps onto one of the three" % k)
	var fresh = autofree(preload("res://autoload/GameState.gd").new())
	fresh.new_game()
	assert_eq(fresh.currencies.keys().size(), 2, "a new game starts with the two")


func test_legacy_alias_adds_and_reads_at_rate() -> void:
	GameState.add_currency("bolts", BigNum.from_float(4))
	assert_almost_eq(_f("parts"), 4.0 * Currencies.rate("bolts"), 0.001, "bolts become parts")
	assert_almost_eq(_f("bolts"), 4.0, 0.001, "reading the old id gives old units back")
	GameState.add_currency("sheet_metal", BigNum.from_float(10))
	assert_almost_eq(_f("parts"), 20.0 + 10.0, 0.001)
	GameState.add_currency("data", BigNum.from_float(3))
	assert_almost_eq(_f("cubes"), 30.0, 0.001, "Data pays cubes")
	GameState.add_currency("compost", BigNum.from_float(8))
	assert_almost_eq(_f("cubes"), 30.0, 0.001, "compost (and seeds) are worth nothing now")
	assert_false(GameState.currencies.has("bolts"), "no legacy key is ever stored")
	assert_false(GameState.currencies.has("data"))


func test_legacy_alias_spends_and_affords() -> void:
	GameState.add_currency("parts", BigNum.from_float(50))
	assert_true(GameState.can_afford("bolts", BigNum.from_float(10)))
	assert_false(GameState.can_afford("bolts", BigNum.from_float(11)))
	assert_true(GameState.spend("bolts", BigNum.from_float(6)))
	assert_almost_eq(_f("parts"), 20.0, 0.001)
	assert_false(GameState.spend("glass_cullet", BigNum.from_float(21)))
	assert_almost_eq(_f("parts"), 20.0, 0.001, "a failed spend takes nothing")


func test_legacy_alias_warns_once_in_debug() -> void:
	Currencies.warn_legacy = true
	Currencies._warned.erase("tokens")
	GameState.add_currency("tokens", BigNum.from_float(1))
	assert_true(Currencies._warned.has("tokens") or not OS.is_debug_build(), "warned")
	assert_almost_eq(_f("parts"), Currencies.rate("tokens"), 0.001)


func test_fold_and_cost_dicts() -> void:
	var f: Dictionary = Currencies.fold({"cubes": 100, "sheet_metal": 20, "plastic_stock": 5, "bolts": 2, "research_tier": 3})
	assert_almost_eq(float(f["cubes"]), 100.0, 0.001)
	assert_almost_eq(float(f["parts"]), 35.0, 0.001)
	assert_eq(int(f["research_tier"]), 3, "non-currency keys are kept")
	assert_false(f.has("sheet_metal"))
	assert_false(GameState.can_afford_all({"cubes": 10, "parts": 5}))
	GameState.add_currency("cubes", BigNum.from_float(10))
	GameState.add_currency("parts", BigNum.from_float(5))
	assert_true(GameState.can_afford_all({"cubes": 10, "sheet_metal": 5}))
	assert_true(GameState.spend_all({"cubes": 10, "sheet_metal": 5}))
	assert_almost_eq(_f("cubes") + _f("parts"), 0.0, 0.001)
	assert_eq(Currencies.cost_text({"parts": 40, "cubes": 1500}), "1,500 cubes  ·  40 parts".replace("1,500", Settings.fmt(BigNum.from_float(1500))))


func test_migrate_v1_save_to_three_currencies() -> void:
	var old: Dictionary = {"version": 1, "currencies": {
		"cubes": BigNum.from_float(1000).serialize(), "seeds": BigNum.from_float(7).serialize(),
		"bolts": BigNum.from_float(10).serialize(), "sheet_metal": BigNum.from_float(30).serialize(),
		"plastic_stock": BigNum.from_float(20).serialize(), "glass_cullet": BigNum.from_float(5).serialize(),
		"data": BigNum.from_float(45).serialize(), "compost": BigNum.from_float(12).serialize(),
		"tokens": BigNum.from_float(6).serialize(), "trinkets": BigNum.from_float(2).serialize()},
		"flags": {"builder": {"fragments": 3, "inv": {}}, "contracts": {"slots": [{"state": "active", "tpl": "events", "tokens": 5}], "done_total": 3}}}
	var m: Dictionary = SaveManager.migrate(old)
	assert_eq(int(m["version"]), GameState.SAVE_VERSION)
	var cur: Dictionary = m["currencies"]
	assert_eq(cur.keys().size(), 2, "only cubes and parts are left")
	var cubes: float = BigNum.from_serialized(cur["cubes"]).to_float()
	var parts: float = BigNum.from_serialized(cur["parts"]).to_float()
	assert_almost_eq(cubes, 1000.0 + 45.0 * 10.0 + 2.0 * 150.0 + 7.0 * 25.0, 0.01, "Data x10, trinkets x150, and (v6) seeds x25")
	assert_almost_eq(parts, 10.0 * 5.0 + 30.0 + 20.0 + 5.0 + 6.0 * 5.0 + 3.0 * 25.0, 0.01, "bolts x5, stock x1, tokens x5, fragments x25")
	assert_false((m["flags"] as Dictionary).has("press_hopper"), "compost went into the press hopper (v2), which v6 drops with the press")
	assert_eq(int(m["flags"]["builder"]["fragments"]), 0)
	assert_eq(str(m["flags"]["contracts"]["slots"][0]["state"]), "wait", "the retired events contract is cleared")
	assert_eq(int(m["flags"]["contracts"]["done_total"]), 3, "finished contracts count toward the Requests track")
	# The migrated profile owns legacy lift levels. Keep them out of
	# the live pilot so later pickup and guidance tests start fresh.
	var migrated = autofree(preload("res://autoload/GameState.gd").new())
	migrated.from_dict(m)
	GameState.flags = migrated.flags
	assert_almost_eq(migrated.get_currency("parts").to_float(), parts, 0.01)
	assert_almost_eq(Composter.hopper(), 0.0, 0.01)


func test_migrate_is_idempotent_for_v2() -> void:
	var d: Dictionary = {"version": 2, "currencies": {"cubes": BigNum.from_float(5).serialize(), "parts": BigNum.from_float(9).serialize()}}
	var m: Dictionary = SaveManager.migrate(d.duplicate(true))
	assert_almost_eq(BigNum.from_serialized(m["currencies"]["parts"]).to_float(), 9.0, 0.001)


## Every cost and reward in the data files is priced in the three currencies only.
func test_data_files_use_only_the_three() -> void:
	var legacy: Dictionary = Currencies.cfg()["legacy"]
	var bad: Array[String] = []
	for f: String in ["hub", "stations", "outposts", "rockets", "goals", "decor", "eggs", "bloom", "hex_levels", "events", "upgrades", "research", "designs", "lumi_level", "robot_parts", "parts"]:
		var d: Dictionary = Economy.read_json("res://data/%s.json" % f)
		_scan(d, f, legacy, bad)
	assert_eq(bad, [] as Array[String], "legacy currency keys in data: %s" % ", ".join(bad))


## WREN promised tokens for a finished request long after they had turned into Parts, and later read
## out what the notice had just said ("Request complete ... Claim it at the workbench."). She has no
## line for it any more; what is left of her pool in the file names no dropped money.
func test_wren_names_requests_and_no_dropped_money() -> void:
	var wren: Dictionary = (Economy.read_json("res://data/events.json") as Dictionary).get("wren", {})
	assert_gt(wren.size(), 0)
	assert_false(wren.has("contract_done"), "the notice says it")
	for pool: Array in wren.values():
		for line: Array in pool:
			var low := str(line[0]).to_lower()
			assert_false("token" in low or "contract" in low, str(line[0]))


func _scan(v: Variant, where: String, legacy: Dictionary, bad: Array[String]) -> void:
	if v is Dictionary:
		for k: Variant in v:
			var key: String = str(k)
			if key in ["cost", "repair_cost", "relocate_cost", "reward", "resolve_reward", "source"] and v[k] is Dictionary:
				for ck: Variant in v[k]:
					if legacy.has(str(ck)):
						bad.append("%s %s.%s" % [where, key, str(ck)])
			_scan(v[k], where, legacy, bad)
	elif v is Array:
		for x: Variant in v:
			_scan(x, where, legacy, bad)
