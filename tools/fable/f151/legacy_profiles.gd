extends RefCounted
## [F151] Seeded legacy save dictionaries for migration checks: every old save version (0 to 6)
## with the things that have changed shape since: retired currencies and robot types, robot part
## items, a jammer refund, the Robot Builder's fragments, haulers carrying more than today's cap,
## a Bot Bay that is not built yet with an order on it, orders mid-build and ready, and a
## Fabricator order from before receipts. Plain data only; the game's own SaveManager.migrate,
## GameState and BotFabricator do the work in tests/test_fable_151.gd.
## Test fixture generator. Nothing here is wired into the game.

const OLD_CURRENCIES: Array[String] = ["bolts", "sheet_metal", "plastic_stock", "glass_cullet", "data", "compost", "tokens", "trinkets", "fragments", "starseeds", "seeds"]
const ROBOT_TYPES: Array[String] = ["scoopie", "haulbug", "seedling", "drip", "skimmer", "multibot"]
const ROLES: Array[String] = ["clean", "haul", "plant", "water"]


static func _num(v: float, version: int) -> Variant:
	# v0 stored a balance as a plain number; later versions as [mantissa, exponent].
	return v if version < 1 else BigNum.from_float(v).serialize()


static func _robot(rng: RandomNumberGenerator, i: int) -> Dictionary:
	var type: String = ROBOT_TYPES[rng.randi() % ROBOT_TYPES.size()]
	var carry: Array = []
	if type == "haulbug":
		for _c: int in rng.randi_range(0, 9):  # up to 9 bales: more than any cap since
			carry.append(float(rng.randi_range(40, 400)))
	return {"name": "Unit %d" % i, "type": type, "tier": rng.randi_range(0, 2), "role": ROLES[rng.randi() % ROLES.size()],
		"hub": 0, "dir": [0.0, 1.0, 0.0], "heading": [1.0, 0.0, 0.0], "hopper": rng.randf_range(0.0, 30.0), "carry": carry, "log": {}}


## One legacy save of `version` (0..6). The same seed and version give the same save.
static func make(seed_: int, version: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_, version, 151])
	var cur := {"cubes": _num(float(rng.randi_range(0, 90000)), version), "parts": _num(float(rng.randi_range(0, 900)), version)}
	if version < 7:
		cur["seeds"] = _num(float(rng.randi_range(0, 40)) + 0.5, version)
	if version < 2:
		for id: String in OLD_CURRENCIES:
			if rng.randf() < 0.7 and id != "seeds":
				cur[id] = _num(float(rng.randi_range(1, 500)), version)
	var robots: Array = []
	for i: int in rng.randi_range(1, 7):
		robots.append(_robot(rng, i))
	var far: Array = []
	for i: int in rng.randi_range(0, 3):
		far.append(_robot(rng, 100 + i))
	var flags := {
		"bench_tier": rng.randi_range(0, 3),
		"builder": {"fragments": rng.randi_range(0, 12) if version < 2 else 0, "owned": ["light_frame"]},
		"press_hopper": rng.randf_range(0.0, 20.0),
		"contracts": {"slots": [{"tpl": "plant", "state": "open"}, {"tpl": "haul", "state": "open", "n": 3}]},
		"ledger_act": 2,
		"codex": ["sightings:ledger_wreck", "shards:ledger_memo", "places:old_town"],
		"research": {"active": {"id": "rocket_cargo", "start": 1000.0, "dur": 600.0}},
		"kit": [_robot(rng, 200)],
		# Orders on Bot Bays: one mid-build, one ready, one on a bay that is not built.
		"bay_orders_verdance": {
			"home": {"type": "scoopie", "paid": {"parts": 36.0, "cubes": 135.0}, "left": rng.randf_range(0.5, 59.5)},
			"2": {"type": "haulbug", "paid": {"parts": 40.0, "cubes": 250.0}, "left": 0.0},
			"5": {"type": "scoopie", "paid": {"parts": 30.0, "cubes": 100.0}, "left": 60.0}},
		# A Fabricator order from before receipts: a type in assembly, nothing paid recorded.
		"fabricator": {"verdance": {"built": true, "paused": rng.randf() < 0.5, "mix": {"scoopie": 2, "haulbug": 1},
			"queue": ["haulbug", "scoopie"], "made": {"scoopie": rng.randi_range(0, 5)}, "cur": ["scoopie", "haulbug"][rng.randi() % 2], "t": rng.randf_range(0.0, 119.0)}},
	}
	var items: Array = []
	if version < 4:
		for _i: int in rng.randi_range(0, 6):
			items.append({"type": rng.randi_range(0, 4), "rarity": rng.randi_range(0, 4)})
	var world := {"hub_level": rng.randi_range(1, 3), "robots": robots, "orders": {"groups": {"clean": "0"}, "bots": {"Unit 1": "haul"}},
		"ledger_jammers": rng.randi_range(0, 3) if version < 5 else 0, "offline_s": 120.0}
	return {
		"version": version, "created_unix": 1730000000.0, "saved_unix": 1730003600.0, "current_hub": 0,
		"currencies": cur,
		"upgrades": {"compartment_size": rng.randi_range(0, 6), "scoop_speed": rng.randi_range(0, 6), "baler": rng.randi_range(0, 1)},
		"stats": {"time_played": float(rng.randi_range(600, 90000)), "robots_built": robots.size(), "ledger_drops": 3},
		"flags": flags, "world": world, "districts": {"0": world.duplicate(true), "1": {"hub_level": 2, "robots": far, "ledger_jammers": 1 if version < 5 else 0}},
		"planet_state": {}, "orbit": {"robots": {"v": 1, "robots": robots.duplicate(true), "bales": [], "cashed": 0.0}, "bot_bays": {"2": true}},
		"parts": items}


## Through JSON, as a save file brings it back (whole numbers become floats).
static func from_disk(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


## Cubes and Parts a serialized save holds.
static func wallet(d: Dictionary) -> Dictionary:
	var out := {}
	for id: String in ["cubes", "parts"]:
		var v: Variant = (d.get("currencies", {}) as Dictionary).get(id)
		out[id] = BigNum.from_serialized(v).to_float() if v is Array else float(v if v != null else 0.0)
	return out


## The first path at which two values differ ("" when they are the same; 1 and 1.0 are the same).
static func difference(a: Variant, b: Variant, path: String = "") -> String:
	if a is Dictionary and b is Dictionary:
		for k: Variant in a:
			if not (b as Dictionary).has(k):
				return "%s.%s only in the first" % [path, k]
			var d := difference(a[k], b[k], "%s.%s" % [path, k])
			if d != "":
				return d
		for k: Variant in b:
			if not (a as Dictionary).has(k):
				return "%s.%s only in the second" % [path, k]
		return ""
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			return "%s has %d then %d entries" % [path, (a as Array).size(), (b as Array).size()]
		for i: int in (a as Array).size():
			var d := difference(a[i], b[i], "%s[%d]" % [path, i])
			if d != "":
				return d
		return ""
	if (a is float or a is int) and (b is float or b is int):
		return "" if is_equal_approx(float(a), float(b)) else "%s is %s then %s" % [path, a, b]
	return "" if typeof(a) == typeof(b) and a == b else "%s is %s then %s" % [path, a, b]
