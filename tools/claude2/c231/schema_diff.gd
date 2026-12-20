extends RefCounted
## C231-C235 Save schema differential: one harness for the block.
## It only calls production code (SaveManager.well_formed / mend / migrate / write_dict / load_game /
## save_game, GameState.from_dict / to_dict, CradleMode.from_dict / to_dict / load_profile,
## OrbitSave.migrate) and compares what a load keeps with what was written ("write projection").
## Used by tests/test_c2_231.gd. Nothing here edits a tracked file or a real save.

## Keys every GameState.to_dict has written since the first commit of the file (d4d8f044, v1):
## git log over autoload/GameState.gd, 22 commits, all listed in docs/claude2/C231.md.
const ALWAYS: Array[String] = ["version", "created_unix", "saved_unix", "currencies", "upgrades", "stats", "flags", "world"]
## Keys added later: key -> first save version that wrote it.
const SINCE: Dictionary = {"parts": 1, "districts": 1, "current_hub": 1, "planet_state": 1, "orbit": 4, "income_ticks": 7, "crew_sale_ticks": 7}
## Keys every CradleMode.default_profile has written since 96cc6c34 (the first profile).
const PROFILE_ALWAYS: Array[String] = ["version", "current", "starseeds", "starseeds_total", "heirlooms", "unlocked", "worlds"]

## Values of the wrong JSON type, one per JSON type.
const WRONG: Array = [null, true, 7.0, "text", [1.0], {"k": 1.0}]
const WRONG_NAMES: Array[String] = ["null", "bool", "num", "str", "arr", "dict"]


# --- plain helpers --------------------------------------------------------------------------

## What a dict looks like after a trip through a save file (ints -> floats, keys -> strings).
static func js(d: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(d))


static func canon(v: Variant) -> String:
	return JSON.stringify(v, "", true)


static func bn(v: Variant) -> float:
	return BigNum.from_serialized(v).to_float()


## path: Array of keys. Returns [found, value].
static func get_at(d: Variant, path: Array) -> Array:
	var cur: Variant = d
	for k: Variant in path:
		if cur is Dictionary and (cur as Dictionary).has(k):
			cur = cur[k]
		elif cur is Array and k is int and int(k) < (cur as Array).size():
			cur = cur[k]
		else:
			return [false, null]
	return [true, cur]


static func set_at(d: Dictionary, path: Array, v: Variant) -> void:
	var cur: Variant = d
	for i: int in path.size() - 1:
		cur = cur[path[i]]
	cur[path[-1]] = v


static func erase_at(d: Dictionary, path: Array) -> void:
	var cur: Variant = d
	for i: int in path.size() - 1:
		cur = cur[path[i]]
	(cur as Dictionary).erase(path[-1])


## Every dictionary key path down to `depth` levels (1 = top-level keys only).
static func key_paths(d: Dictionary, depth: int, prefix: Array = []) -> Array:
	var out: Array = []
	for k: Variant in d:
		var p: Array = prefix + [k]
		out.append(p)
		if depth > 1 and d[k] is Dictionary:
			out.append_array(key_paths(d[k], depth - 1, p))
	return out


## leaf path ("a/b/0") -> canonical value text.
static func flatten(v: Variant, prefix: String, out: Dictionary) -> void:
	if v is Dictionary and not (v as Dictionary).is_empty():
		for k: Variant in v:
			flatten(v[k], "%s/%s" % [prefix, str(k)], out)
	elif v is Array and not (v as Array).is_empty():
		for i: int in (v as Array).size():
			flatten(v[i], "%s/%d" % [prefix, i], out)
	else:
		out[prefix] = canon(v)


## Leaf paths that differ between two dicts: [lost (in a, not in b), changed, gained].
static func diff(a: Dictionary, b: Dictionary) -> Array:
	var fa: Dictionary = {}
	var fb: Dictionary = {}
	flatten(a, "", fa)
	flatten(b, "", fb)
	var lost: Array = []
	var changed: Array = []
	var gained: Array = []
	for k: String in fa:
		if not fb.has(k):
			lost.append(k)
		elif fa[k] != fb[k]:
			changed.append(k)
	for k: String in fb:
		if not fa.has(k):
			gained.append(k)
	return [lost, changed, gained]


# --- production projections ------------------------------------------------------------------

## Dict path of a load, as SaveManager.load_game does it after picking a copy: migrate, from_dict,
## then the next save's dict (saved_unix dropped: it is the system clock).
static func project(d: Dictionary) -> Dictionary:
	GameState.from_dict(SaveManager.migrate(js(d)))
	Pace.sync_flags()
	return snapshot()


static func snapshot() -> Dictionary:
	var out: Dictionary = js(GameState.to_dict())
	out.erase("saved_unix")
	return out


## What a player would call progress, read from the live GameState after a load.
static func fingerprint() -> Dictionary:
	var ups: int = 0
	for k: Variant in GameState.upgrades:
		ups += int(GameState.upgrades[k])
	var world_n: int = 0
	for k: Variant in GameState.districts:
		world_n += (GameState.districts[k] as Dictionary).size()
	return {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"upgrade_levels": ups, "hexes": float(GameState.stats.get("hexes_cleaned", 0.0)) if GameState.stats.get("hexes_cleaned", 0.0) is float or GameState.stats.get("hexes_cleaned", 0.0) is int else -1.0,
		"played": float(GameState.stats.get("time_played", 0.0)) if GameState.stats.get("time_played", 0.0) is float or GameState.stats.get("time_played", 0.0) is int else -1.0,
		"flags": GameState.flags.size(), "districts": world_n, "orbit": GameState.orbit.size(), "items": GameState.parts.size()}


## Which fingerprint measures went down / up against a baseline.
static func fp_delta(base: Dictionary, now: Dictionary) -> Array:
	var down: Array[String] = []
	var up: Array[String] = []
	for k: String in base:
		if float(now[k]) < float(base[k]) - 0.0001:
			down.append(k)
		elif float(now[k]) > float(base[k]) + 0.0001:
			up.append(k)
	return [down, up]


## The five dictionaries every build has written, the pre-release prototype included.
const CORE: Array[String] = ["currencies", "upgrades", "stats", "flags", "world"]


## The completeness rule proposed in C233 (SaveManager.whole in the diff): the core is all there.
static func complete(d: Dictionary) -> bool:
	for k: String in CORE:
		if not d.has(k):
			return false
	return true


# --- a mid-game save made with production calls (forced state) ------------------------------------

static func rich_save() -> Dictionary:
	GameState.new_game()
	GameState.created_unix = 1765000000.0
	GameState.add_currency("cubes", BigNum.from_float(12345.0))
	GameState.add_crew_sale(BigNum.from_float(55.0))
	GameState.spend("cubes", BigNum.from_float(400.0))
	GameState.add_currency("parts", BigNum.from_float(77.5))
	GameState.upgrades = {"scoop_width": 3, "compartment_size": 4, "scoop_speed": 3, "baler": 1, "lift_strength": 2, "tread_speed": 2}
	GameState.inc_stat("hexes_cleaned", 19.0)
	GameState.inc_stat("time_played", 1339.8)
	GameState.add_junk_removed("tyre", 4.5)
	GameState.flags.merge({"rocket_tier": 2, "intro_done": true, "objective_step": 14.0, "goals_done": ["hex_1", "hex_5"],
		"once": {"first_bale": true}, "research": {"done": ["haul_rig"], "active": {}}, "codex": ["sightings:first_light"]})
	GameState.world.merge({"hub_level": 2, "camp": {"bench": 1}})
	GameState.districts[1] = {"hub_level": 1}
	GameState.planet_state = {"seed": 4471.0, "level": 6.0}
	GameState.orbit = {"schema": 2.0, "planet_id": "verdance", "freq": 128.0, "seed": 4471.0, "hubs": {"0": {"level": 2.0}},
		"hub_worlds": {"0": {"hub_level": 2.0}}, "sites": [{"cell": 99758.0, "index": 0.0}], "hexes_paid": {"5": true},
		"robots": {"crew": [{"type": "scoopie", "tier": 1.0, "name": "Pip"}]}}
	var d: Dictionary = js(GameState.to_dict())
	d["saved_unix"] = 1765003600.0
	return d


# --- C232: minimal historical fixtures, one per migration branch ---------------------------------------

## The smallest dict with the key set GameState.to_dict wrote at save version v (0: the
## pre-release prototype, no version key).
static func base(v: int) -> Dictionary:
	var d: Dictionary = {"created_unix": 1762000000.0, "saved_unix": 1762003600.0, "currencies": {}, "upgrades": {}, "stats": {}, "flags": {}, "world": {}}
	if v >= 1:
		d["version"] = float(v)
		d.merge({"parts": [], "districts": {"0": {}}, "current_hub": 0.0, "planet_state": {}})
	if v >= 4:
		d["orbit"] = {}
	if v >= 7:
		d.merge({"income_ticks": [], "crew_sale_ticks": []})
	var zero: Array = [0.0, 0.0]
	if v >= 2:
		d["currencies"] = {"cubes": zero.duplicate(), "parts": zero.duplicate()}
		if v < 7:
			d["currencies"]["seeds"] = zero.duplicate()
	return d


static func _fx(id: String, v: int, sets: Array, expect: Array) -> Dictionary:
	var d: Dictionary = base(v)
	for s: Array in sets:
		var path: Array = s[0]
		# make the parents
		var cur: Dictionary = d
		for i: int in path.size() - 1:
			if not cur.has(path[i]):
				cur[path[i]] = {}
			cur = cur[path[i]]
		cur[path[-1]] = s[1]
	return {"id": id, "v": v, "d": d, "expect": expect}


## Each fixture: {id, v, d, expect}. expect rows: [kind, path, value]
##   "num": a plain number at path, "big": a serialized BigNum's value, "eq": canonical equality,
##   "gone": the path is not there.
static func fixtures() -> Array:
	var world_twice: Dictionary = {"ledger_jammers": 1.0}
	return [
		_fx("v0_float_currency", 0, [[["currencies", "cubes"], 12.5]], [["big", ["currencies", "cubes"], 12.5]]),
		_fx("v0_pair_currency", 0, [[["currencies", "cubes"], [1.25, 1.0]]], [["big", ["currencies", "cubes"], 12.5]]),
		_fx("v1_legacy_to_parts", 1, [[["currencies", "bolts"], [4.0, 0.0]]], [["big", ["currencies", "parts"], 20.0], ["gone", ["currencies", "bolts"], null]]),
		_fx("v1_legacy_to_cubes", 1, [[["currencies", "data"], [3.0, 0.0]]], [["big", ["currencies", "cubes"], 30.0]]),
		_fx("v1_legacy_into_hopper", 1, [[["currencies", "compost"], [4.0, 1.0]]], [["big", ["currencies", "cubes"], 0.0], ["gone", ["flags", "press_hopper"], null]]),
		_fx("v1_unknown_currency", 1, [[["currencies", "zorkmids"], [5.0, 0.0]]], [["gone", ["currencies", "zorkmids"], null], ["big", ["currencies", "cubes"], 0.0]]),
		_fx("v1_builder_fragments", 1, [[["flags", "builder"], {"fragments": 3.0}]], [["big", ["currencies", "parts"], 75.0], ["num", ["flags", "builder", "fragments"], 0.0]]),
		_fx("v1_contract_events", 1, [[["flags", "contracts"], {"slots": [{"tpl": "events"}, {"tpl": "bales"}]}]],
			[["eq", ["flags", "contracts", "slots", 0], {"state": "wait", "wait": 30.0}], ["eq", ["flags", "contracts", "slots", 1], {"tpl": "bales"}]]),
		_fx("v1_fills_currency_ids", 1, [], [["big", ["currencies", "cubes"], 0.0], ["big", ["currencies", "parts"], 0.0], ["eq", ["flags", "money_migrated"], true]]),
		_fx("v2_pace_grant", 2, [], [["num", ["upgrades", "baler"], 1.0], ["num", ["upgrades", "lift_strength"], 2.0], ["num", ["upgrades", "compartment_size"], 4.0],
			["num", ["upgrades", "scoop_speed"], 5.0], ["eq", ["flags", "pace_migrated"], true]]),
		_fx("v2_pace_keeps_levels", 2, [[["upgrades"], {"baler": 3.0, "lift_strength": 1.0, "compartment_size": 2.0}]],
			[["num", ["upgrades", "baler"], 3.0], ["num", ["upgrades", "lift_strength"], 2.0], ["num", ["upgrades", "compartment_size"], 6.0]]),
		_fx("v3_part_items", 3, [[["parts"], [{"type": "core", "rarity": 3.0}, {"type": "arm", "rarity": 0.0}]]],
			[["big", ["currencies", "parts"], 160.0], ["eq", ["parts"], []], ["num", ["flags", "parts_migrated"], 160.0]]),
		_fx("v4_ledger_flags", 4, [[["flags", "ledger_act"], 3.0], [["flags", "ledger_coupons"], [0.0]], [["flags", "once"], {"toast_ledger_note": true, "first_bale": true}],
			[["stats", "ledger_drops"], 6.0]], [["gone", ["flags", "ledger_act"], null], ["gone", ["flags", "ledger_coupons"], null],
			["eq", ["flags", "once"], {"first_bale": true}], ["gone", ["stats", "ledger_drops"], null]]),
		_fx("v4_ledger_codex", 4, [[["flags", "codex"], ["shards:ledger_memo", "sightings:ledger_wreck", "homeward:ledger_system"]], [["flags", "shards_found"], ["ledger_memo"]],
			[["flags", "trinkets"], ["audit_stamp", "streak_medal", "drone_propeller"]]],
			[["eq", ["flags", "codex"], ["shards:pause_memo", "homeward:buried_worlds"]], ["eq", ["flags", "shards_found"], ["pause_memo"]], ["eq", ["flags", "trinkets"], ["streak_medal"]]]),
		_fx("v4_ledger_events", 4, [[["flags", "events"], {"recent": ["ledger_audit", "rain_shower"], "done": {"ledger_audit": 2.0, "rain_shower": 1.0}}]],
			[["eq", ["flags", "events", "recent"], ["rain_shower"]], ["eq", ["flags", "events", "done"], {"rain_shower": 1.0}]]),
		# One Signal Jammer at the district the player stands in. Every build wrote that district
		# twice (to_dict: "world" and districts[str(current_hub)]), so the save holds the key twice.
		_fx("v4_jammer_current_district", 4, [[["world"], world_twice.duplicate()], [["districts", "0"], world_twice.duplicate()]],
			[["gone", ["world", "ledger_jammers"], null], ["gone", ["districts", "0", "ledger_jammers"], null]]),  # the refund: test_c232_jammer_refund_is_paid_once
		_fx("v4_jammer_other_district", 4, [[["districts", "1"], {"ledger_jammers": 2.0}]],
			[["big", ["currencies", "cubes"], 900.0 * 3.2], ["big", ["currencies", "parts"], 134.0], ["num", ["flags", "whole_carry", "parts"], 0.4], ["gone", ["districts", "1", "ledger_jammers"], null]]),
		_fx("v5_offline_keys", 5, [[["stats", "welcome_backs"], 2.0], [["stats", "offline_best_s"], 99.0], [["world"], {"offline_units": 3.0, "junk_left": 9.0}],
			[["districts", "0"], {"offline_units": 3.0, "hub_level": 2.0}], [["orbit"], {"schema": 2.0, "hub_worlds": {"0": {"junk_left": 4.0, "hub_level": 2.0}}}]],
			[["gone", ["stats", "welcome_backs"], null], ["gone", ["stats", "offline_best_s"], null], ["eq", ["world"], {"hub_level": 2.0}],
			["eq", ["districts", "0"], {"hub_level": 2.0}], ["eq", ["orbit", "hub_worlds", "0"], {"hub_level": 2.0}]]),
		_fx("v5_research_clock", 5, [[["stats", "time_played"], 500.0], [["flags", "research"], {"active": {"id": "haul_rig", "dur": 120.0, "start": 1762003600.0 - 30.0}}]],
			[["num", ["flags", "research", "active", "start"], 470.0]]),
		_fx("v5_rocket_cells_left", 5, [[["stats", "time_played"], 500.0], [["flags", "rocket_ready_unix"], 1762003600.0 + 45.0]],
			[["num", ["flags", "rocket_ready_at"], 545.0], ["gone", ["flags", "rocket_ready_unix"], null]]),
		_fx("v5_rocket_cells_full", 5, [[["flags", "rocket_ready_unix"], 1762003600.0 - 45.0]],
			[["gone", ["flags", "rocket_ready_at"], null], ["gone", ["flags", "rocket_ready_unix"], null]]),
		_fx("v6_seeds_to_cubes", 6, [[["currencies", "seeds"], [3.0, 0.0]], [["currencies", "cubes"], [1.0, 2.0]], [["flags", "press_hopper"], 7.0]],
			[["big", ["currencies", "cubes"], 175.0], ["gone", ["currencies", "seeds"], null], ["gone", ["flags", "press_hopper"], null], ["eq", ["flags", "planting_dropped"], true]]),
		_fx("v6_plant_request", 6, [[["flags", "contracts"], {"slots": [{"tpl": "plant"}, {"tpl": "bloom"}, {"tpl": "sustain"}, {"tpl": "bales"}]}]],
			[["eq", ["flags", "contracts", "slots", 0], {"state": "wait", "wait": 30.0}], ["eq", ["flags", "contracts", "slots", 2], {"state": "wait", "wait": 30.0}], ["eq", ["flags", "contracts", "slots", 3], {"tpl": "bales"}]]),
		_fx("v6_planting_robots", 6, [[["orbit"], {"schema": 2.0, "robots": {"crew": [{"type": "seedling", "tier": 2.0}, {"type": "multibot", "tier": 1.0, "role": "water"}, {"type": "drip", "name": "Dew"}]}}]],
			[["eq", ["orbit", "robots", "crew", 0, "type"], "scoopie"], ["eq", ["orbit", "robots", "crew", 1, "role"], "clean"], ["eq", ["orbit", "robots", "crew", 2, "type"], "scoopie"]]),
		_fx("v7_as_written", 7, [], [["num", ["version"], 7.0], ["big", ["currencies", "cubes"], 0.0]]),
		_fx("v7_fraction_of_parts", 7, [[["currencies", "parts"], [2.5, 0.0]]], [["big", ["currencies", "parts"], 2.0], ["num", ["flags", "whole_carry", "parts"], 0.5]]),
		_fx("v7_first_cat", 7, [[["flags", "cat_friend"], true]], [["eq", ["flags", "legacy_cats"], true]]),
		_fx("v7_bad_produced_total", 7, [[["stats", "cubes_earned_total"], [1.0, 2.0]], [["stats", "cubes_produced_total"], [5.0, 3.0]]], [["gone", ["stats", "cubes_produced_total"], null]]),
	]


## "" when the projected save `p` meets every expectation of fixture `fx`, else what differs.
static func check(fx: Dictionary, p: Dictionary) -> String:
	var bad: Array[String] = []
	for e: Array in fx["expect"]:
		var got: Array = get_at(p, e[1])
		var where: String = "/".join(PackedStringArray((e[1] as Array).map(func(x: Variant) -> String: return str(x))))
		match str(e[0]):
			"gone":
				if got[0]:
					bad.append("%s still there (%s)" % [where, canon(got[1])])
			"num":
				if not got[0] or not (got[1] is float or got[1] is int) or absf(float(got[1]) - float(e[2])) > 0.001:
					bad.append("%s is %s, want %s" % [where, canon(got[1]), str(e[2])])
			"big":
				if not got[0] or absf(bn(got[1]) - float(e[2])) > 0.001 * maxf(1.0, absf(float(e[2]))):
					bad.append("%s is %s, want %s" % [where, str(bn(got[1])) if got[0] else "missing", str(e[2])])
			"eq":
				if not got[0] or canon(got[1]) != canon(e[2]):
					bad.append("%s is %s, want %s" % [where, canon(got[1]), canon(e[2])])
	return "; ".join(bad)


# --- C235: shrink a set of mutations to the smallest that still fails -------------------------------------

## mutations: Array of [path, kind, value] with kind "erase" | "set". Applies them in order;
## a mutation whose parent is gone is skipped.
static func mutated(d: Dictionary, muts: Array) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	for m: Array in muts:
		var path: Array = m[0]
		if not get_at(out, path.slice(0, path.size() - 1))[0] or not (get_at(out, path.slice(0, path.size() - 1))[1] is Dictionary):
			continue
		if str(m[1]) == "erase":
			erase_at(out, path)
		else:
			set_at(out, path, m[2])
	return out


## Delta debugging (ddmin, complement removal): the returned subset still makes `failing` true and
## no single mutation can be dropped from it. `failing` is called with an Array of mutations.
static func shrink(muts: Array, failing: Callable, stats: Dictionary = {}) -> Array:
	var cur: Array = muts.duplicate()
	var n: int = 2
	while cur.size() >= 2:
		var size: int = ceili(float(cur.size()) / n)
		var reduced: bool = false
		for i: int in range(0, cur.size(), size):
			var rest: Array = cur.slice(0, i) + cur.slice(i + size)
			stats["calls"] = int(stats.get("calls", 0)) + 1
			if not rest.is_empty() and failing.call(rest):
				cur = rest
				n = maxi(n - 1, 2)
				reduced = true
				break
		if not reduced:
			if n >= cur.size():
				break
			n = mini(cur.size(), n * 2)
	return cur


static func mut_name(m: Array) -> String:
	var where: String = "/".join(PackedStringArray((m[0] as Array).map(func(x: Variant) -> String: return str(x))))
	return "%s %s" % [where, "erased" if str(m[1]) == "erase" else "= " + canon(m[2])]
