extends RefCounted
## [F236] A small set of made-up saves: three moments of a Verdance game (starter, bridge,
## return) written in the shape of save versions 4 to 7. Nothing here comes from a player: every
## name and number is invented. Each entry carries the save and the facts it must still mean
## after the game has brought it up to date (worked out here by hand from the rules in
## autoload/SaveManager.gd, not by calling them). docs/fable/F236.md.

const STAGES: PackedStringArray = ["starter", "bridge", "return"]
const VERSIONS: PackedInt32Array = [4, 5, 6, 7]
const SAVED_UNIX: float = 1700000000.0
const SEEDS: float = 40.0            # v6 and older: seeds in the wallet
const SEED_RATE: float = 25.0        # data/currencies.json legacy.seeds.save
const JAMMERS: int = 2               # v4: Ledger jammers bought at the home base
const JAMMER_CUBES: float = 900.0
const JAMMER_PARTS: float = 42.0
const RESEARCH_DONE_S: float = 100.0  # v5 and older: seconds of the running research already done


static func _big(v: float) -> Array:
	if v == 0.0:
		return [0.0, 0]
	var e: int = int(floor(log(absf(v)) / log(10.0)))
	return [v / pow(10.0, e), e]


static func _robot(name: String, type: String, tier: int, role: String, hopper: float = 0.0) -> Dictionary:
	return {"name": name, "type": type, "tier": tier, "hub": 99758, "dir": [0.71, 0.16, -0.68], "role": role, "unit_rate": 1.0,
		"efficiency": 1.0, "heading": [0.5, 0.58, 0.64], "hopper": hopper, "carry": [], "log": {"idle_s": 3.5}}


## The current-version save for a stage.
static func current(stage: String) -> Dictionary:
	var robots: Array = []
	var bales: Array = []
	var zones: Dictionary = {}
	var d: Dictionary = {
		"version": 7, "created_unix": SAVED_UNIX - 86400.0, "saved_unix": SAVED_UNIX,
		"currencies": {"cubes": _big(282.0), "parts": _big(0.0)},
		"upgrades": {"baler": 1, "scoop_speed": 2},
		"stats": {"time_played": 600.0, "cubes_earned_total": _big(600.0), "hubs_seen": 0, "hexes_cleaned": 4},
		"flags": {"objective_step": 3, "codex": ["plants:grass", "shards:pause_memo"], "achievements": {"hex_1": SAVED_UNIX - 500.0},
			"trinkets": ["tin_whistle"], "shards_found": ["pause_memo"], "goals_done": []},
		"world": {}, "parts": [], "districts": {}, "current_hub": 0, "planet_state": {},
		"orbit": {"planet_id": "verdance", "seed": 4471, "rocket_site": 0, "rocket_owned": false, "hubs_flown": [],
			"site_state": {"built": [1, 0, 0, 0, 0, 0, 0, 0, 0, 0], "levels": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1], "growth": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]},
			"hubs": [{"cell": 99758, "name": "Landing Yard"}],
			"robots": {"v": 1, "robots": robots, "bales": bales, "cashed": 0.0, "zones": zones, "finished_area": [], "zone_n": {}, "hub_log": {}}},
	}
	if stage == "starter":
		return d
	# The bridge is open: a small crew, painted work, bales on the bank, two bases seen.
	d["currencies"] = {"cubes": _big(18450.0), "parts": _big(37.0)}
	d["upgrades"] = {"baler": 3, "scoop_speed": 4, "lift_strength": 1, "tread_speed": 2, "bot_scoopie_speed": 1}
	d["stats"]["time_played"] = 7200.0
	d["stats"]["cubes_earned_total"] = _big(64000.0)
	d["stats"]["hubs_seen"] = 1
	d["stats"]["hexes_cleaned"] = 92
	d["flags"]["objective_step"] = 11
	d["flags"]["goals_done"] = ["bridge_open", "first_robot"]
	d["flags"]["codex"] = ["plants:grass", "plants:fern", "shards:pause_memo", "homeward:buried_worlds"]
	d["flags"]["achievements"] = {"hex_1": SAVED_UNIX - 6000.0, "bridge": SAVED_UNIX - 900.0}
	d["flags"]["research"] = {"done": ["scan_1"], "active": {"id": "haul_1", "dur": 300.0, "start": 7200.0 - RESEARCH_DONE_S}}
	robots.append_array([_robot("Bolt-0", "scoopie", 0, "clean", 4.5), _robot("Fern-1", "scoopie", 1, "clean"), _robot("Rivet-2", "haulbug", 0, "haul"), _robot("Reed-3", "skimmer", 0, "skim", 2.0)])
	bales.append_array([{"cell": 99766, "dir": [0.7, 0.1, -0.6], "value": 37.25, "units": 5.0}, {"cell": 99761, "dir": [0.7, 0.2, -0.6], "value": 12.5, "units": 2.0}])
	zones["clean"] = [6299, 25025, 25318, 99761]
	zones["skim"] = [100875, 100878]
	d["orbit"]["robots"]["cashed"] = 5120.0
	d["orbit"]["site_state"]["built"] = [1, 1, 0, 0, 0, 0, 0, 0, 0, 0]
	d["orbit"]["site_state"]["levels"] = [3, 1, 1, 1, 1, 1, 1, 1, 1, 1]
	d["orbit"]["hubs"].append({"cell": 25318, "name": "Garden Row"})
	if stage == "bridge":
		return d
	# Back from the next planet: a full crew, the rocket, three bases flown, a paid landing.
	d["currencies"] = {"cubes": _big(2364800.0), "parts": _big(412.0)}
	d["upgrades"]["bot_haulbug_carry"] = 3
	d["upgrades"]["signal_finder"] = 2
	d["stats"]["time_played"] = 21600.0
	d["stats"]["cubes_earned_total"] = _big(5120000.0)
	d["stats"]["hubs_seen"] = 3
	d["stats"]["planets_visited"] = 2
	d["stats"]["remote_cubes"] = 1705.8
	d["stats"]["drive_upgrades"] = 1
	d["flags"]["objective_step"] = 24
	d["flags"]["landing_claim_id"] = 2
	d["flags"]["goals_done"] = ["bridge_open", "first_robot", "leave_verdance"]
	d["flags"]["treasures"] = ["tin_rocket"]
	d["flags"]["research"] = {"done": ["scan_1", "haul_1", "observatory"], "active": {"id": "haul_2", "dur": 300.0, "start": 21600.0 - RESEARCH_DONE_S}}
	for i: int in 8:
		robots.append(_robot("Unit-%d" % (i + 4), ["scoopie", "haulbug"][i % 2], i % 3, ["clean", "haul"][i % 2], float(i)))
	d["orbit"]["rocket_owned"] = true
	d["orbit"]["rocket_site"] = 0
	d["orbit"]["hubs_flown"] = [7, 3, 0]
	d["orbit"]["site_state"]["built"] = [1, 1, 0, 1, 0, 0, 0, 1, 0, 0]
	d["orbit"]["site_state"]["levels"] = [4, 2, 1, 2, 1, 1, 1, 3, 1, 1]
	return d


## The same moment as an older version would have written it.
static func aged(stage: String, version: int) -> Dictionary:
	var d: Dictionary = current(stage)
	d["version"] = version
	var robots: Array = d["orbit"]["robots"]["robots"]
	if version < 7:  # planting still exists
		d["currencies"]["seeds"] = _big(SEEDS)
		d["flags"]["press_hopper"] = 12.0
		if robots.size() >= 2:
			robots[1]["type"] = "seedling"
			robots[1]["role"] = "plant"
		if robots.size() >= 5:
			robots[4]["type"] = "drip"  # Unit-4, a tier 0 Scoopie in the current save
			robots[4]["role"] = "water"
	if version < 6:  # work while the game is closed still exists, clocks are wall clocks
		d["stats"]["welcome_backs"] = 3
		d["stats"]["offline_best_s"] = 900.0
		d["orbit"]["hubs"][0]["offline_units"] = 41.0
		d["orbit"]["hubs"][0]["junk_left"] = 1200.0
		if d["flags"].has("research"):
			d["flags"]["research"]["active"]["start"] = SAVED_UNIX - RESEARCH_DONE_S
	if version < 5:  # the Ledger still exists
		d["flags"]["ledger_act"] = 2
		d["flags"]["ledger_coupons"] = 1
		d["stats"]["ledger_drops"] = 5
		d["world"]["ledger_jammers"] = JAMMERS
		var codex: Array = d["flags"]["codex"]
		codex[codex.find("shards:pause_memo")] = "shards:ledger_memo"
		if codex.has("homeward:buried_worlds"):
			codex[codex.find("homeward:buried_worlds")] = "homeward:ledger_system"
		codex.append("sightings:ledger_wreck")
		d["flags"]["shards_found"] = ["ledger_memo"]
		d["flags"]["trinkets"] = ["tin_whistle", "audit_stamp"]
	return d


## How the wallet must differ from the current-version save once an aged save is brought up to
## date: {"cubes": extra, "parts": extra}.
static func owed(version: int) -> Dictionary:
	var cubes := 0.0
	var parts := 0.0
	if version < 7:
		cubes += SEEDS * SEED_RATE
	if version < 5:
		var mult := 0.0
		for i: int in JAMMERS:
			mult += pow(2.2, i)
		cubes += JAMMER_CUBES * mult
		parts += JAMMER_PARTS * mult
	return {"cubes": cubes, "parts": parts}
