extends GutTest
## [F083] The scanner-bot prototype (systems/fable/f083/scanner_bot.gd) against unlocking
## the Skimmer next: Parts, what is left for the player, crew places, and what a missing
## Skimmer locks. Real SphereFields, the game's own rates. F083_SEEDS sets the sample.

const Bot := preload("res://systems/fable/f083/scanner_bot.gd")
const Supply := preload("res://systems/fable/f081/parts_supply.gd")
const PartLedger := preload("res://systems/fable/f082/part_ledger.gd")
const HOME := 100
const HOUR := 3600.0

var grid: SphereGrid
var _old: Array


func before_all() -> void:
	grid = SphereGrid.for_freq(32, GlobeSpec.HEX_M)


func before_each() -> void:
	_old = [GameState.stats, GameState.orbit, GameState.currencies.duplicate()]
	GameState.stats = {}
	GameState.orbit = {}


func after_each() -> void:
	GameState.stats = _old[0]
	GameState.orbit = _old[1]
	GameState.currencies = _old[2]


func _field(world_seed: int) -> SphereField:
	var cells := SphereCells.new(grid.cell_count())
	return autofree(SphereField.new(grid, SphereTerrain.new(grid), cells, world_seed)) as SphereField


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _seeds() -> int:
	return int(OS.get_environment("F083_SEEDS")) if OS.has_environment("F083_SEEDS") else 12


func _mean(a: Array) -> float:
	var t := 0.0
	for v: float in a:
		t += v
	return t / maxf(a.size(), 1.0)


## The hour after the Skimmer plans arrive, with the first yard's crew (2 Scoopies and a
## Haul Bug) at work: what a scanner under each policy, a Skimmer, or one more Scoopie adds.
func test_the_hour_after_the_unlock_compared() -> void:
	var cleaners := 2
	var rows := {}
	for policy: String in [Bot.DIG_ALL, Bot.DIG_COMMON, Bot.MARK_ONLY]:
		var dug: Array = []
		var marked: Array = []
		var unseen: Array = []
		var busy: Array = []
		var hexes := 0
		for s: int in _seeds():
			var f := _field(8300 + s)
			var before := _parts()
			var r := Bot.follow(f, Supply.order(f, HOME, 200), cleaners, HOUR, policy)
			assert_almost_eq(_parts() - before, float(r["dug_parts"]), 0.001, "the wallet got exactly what the scanner dug")
			dug.append(r["dug_parts"])
			marked.append(r["marked"])
			unseen.append(r["unseen"])
			busy.append(float(r["busy_s"]) / HOUR)
			hexes = int(r["hexes_cleaned"])
			assert_eq(int(r["hexes_scanned"]), hexes, "the scanner keeps up with two Scoopies")
		rows[policy] = {"dug": _mean(dug), "marked": _mean(marked), "unseen": _mean(unseen), "busy": _mean(busy), "hexes": hexes}
		gut.p("F083 scanner %-10s: %3d hexes cleaned by the crew | scanner digs %4.0f Parts | leaves %4.0f Parts marked for Lumi | busy %2.0f%% of the hour" % [
			policy, hexes, rows[policy]["dug"], rows[policy]["marked"], 100.0 * float(rows[policy]["busy"])])
	var salvage: float = float(rows[Bot.DIG_ALL]["hexes"]) * HexSalvage.per_hex()
	gut.p("F083 for scale: the crew's own salvage in that hour is %.0f Parts (%d hexes); one Scoopie needs %.0f s per hex" % [salvage, rows[Bot.DIG_ALL]["hexes"], Bot.clean_hex_s()])
	for lakes: int in [0, 5, 15, 40]:
		var k := Bot.skimmer(lakes, HOUR)
		gut.p("F083 Skimmer with %2d lake hexes in range: cleans %2d, pays %2.0f Parts, nets %4.0f junk units, idle %2.0f%% of the hour" % [
			lakes, k["hexes"], k["parts"], k["units"], 100.0 * float(k["idle_s"]) / HOUR])
	var extra := Bot.scoopie(HOUR)
	gut.p("F083 one more Scoopie: cleans %d land hexes, pays %.0f Parts, %.0f junk units" % [extra["hexes"], extra["parts"], extra["units"]])
	# What the numbers have to show for the recommendation to stand.
	assert_gt(float(rows[Bot.DIG_ALL]["dug"]), 5.0 * salvage, "a scanner that digs everything pays several times the crew's salvage")
	assert_almost_eq(float(rows[Bot.DIG_ALL]["marked"]), 0.0, 0.001, "and leaves the player nothing to find on cleaned ground")
	assert_gt(float(rows[Bot.DIG_COMMON]["marked"]), 1.5 * float(rows[Bot.DIG_COMMON]["dug"]), "digging only common parts leaves most of the value to the player")
	assert_lt(float(rows[Bot.DIG_COMMON]["dug"]), 0.4 * float(rows[Bot.DIG_ALL]["dug"]), "and pays well under half of dig-everything")
	assert_eq(float(rows[Bot.MARK_ONLY]["dug"]), 0.0, "marking pays nothing by itself")
	assert_lt(float(rows[Bot.DIG_ALL]["busy"]), 0.5, "one scanner is idle over half the time behind two Scoopies")
	var best_skim := Bot.skimmer(40, HOUR)
	assert_lt(float(best_skim["parts"]), float(rows[Bot.DIG_COMMON]["dug"]), "even a Skimmer with a full lake pays fewer Parts than the mildest digging scanner")


## A scanner's digs are real claims: paid once, kept by a save, and a marked part is
## still there for Lumi afterwards and pays him its full value once.
func test_scanner_claims_are_paid_once_and_marked_parts_stay_for_the_player() -> void:
	for world_seed: int in [8351, 8352, 8353]:
		var f := _field(world_seed)
		var order := Supply.order(f, HOME, 60)
		var r := Bot.follow(f, order, 2, 1800.0, Bot.DIG_COMMON)
		var again := Bot.follow(f, order, 2, 1800.0, Bot.DIG_COMMON)
		assert_eq(float(again["dug_parts"]), 0.0, "a second pass digs nothing new")
		assert_almost_eq(float(again["marked"]), float(r["marked"]), 0.001, "and marks the same parts")
		var reloaded := _field(world_seed)
		reloaded.apply_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
		var cleaned := order.slice(0, int(r["hexes_cleaned"]))
		for c: int in cleaned:
			reloaded.materialize(c)
		assert_eq(PartLedger.differences(PartLedger.ledger(f, cleaned), PartLedger.ledger(reloaded, cleaned)), "", "the save keeps every claim")
		var before := _parts()
		var got := 0.0
		for key: int in r["marked_keys"]:
			assert_gt(f.part_rarity[PartLedger.index_of(f, key)], Bot.COMMON_MAX_RARITY, "only better parts are marked")
			got += PartLedger.claim(reloaded, key)
			assert_eq(PartLedger.claim(reloaded, key), 0.0, "once")
		assert_almost_eq(got, float(r["marked"]), 0.001, "Lumi gets every marked part at full value")
		assert_almost_eq(_parts() - before, got, 0.001)
		gut.p("F083 seed %d: scanner dug %d parts for %.0f Parts, marked %d worth %.0f for Lumi" % [world_seed, r["dug_n"], r["dug_parts"], r["marked_n"], r["marked"]])


## Crew places: every role has its own crew of the same size, so neither a scanner crew
## nor the Skimmer takes a cleaner's place. Read from the game's own cap function.
func test_a_new_role_takes_no_cleaner_place() -> void:
	for level: int in [1, 2, 3]:
		var cap := Fleet.crew_cap_at(level)
		gut.p("F083 base level %d: %d robots per crew (cleaners, haulers, skimmers each)" % [level, cap])
		assert_gt(cap, 0)
	assert_eq(str(Economy.robots["skimmer"].get("role", "")), "skim", "the Skimmer is its own crew")
	assert_ne(str(Economy.robots["skimmer"].get("role", "")), str(Economy.robots["scoopie"].get("role", "")))


## What a missing Skimmer locks: lake hexes do not count for the planet percentage, so
## the next-planet gate does not need it. Checked on the real counting function.
func test_lake_hexes_do_not_count_for_the_planet_percentage() -> void:
	var sm := SiteManager.new()
	add_child_autofree(sm)
	var cells := SphereCells.new(grid.cell_count())
	cells.state[200] = 5
	cells.state[201] = 0
	sm.cells = cells
	sm._region_of = {200: 0, 201: 0}
	sm.built = PackedByteArray([1])
	assert_false(sm.counts_for_pct(200, false), "a lake hex is outside the planet percentage")
	assert_true(sm.counts_for_pct(201, false), "a land hex in a woken region counts")
	var water_goals: Array[String] = []
	for g: Dictionary in Economy.read_json("res://data/goals.json").get("goals", []):
		if str(g.get("key", "")) == "skimmer":
			water_goals.append("%s (%s)" % [g["id"], g.get("reward", {})])
	var water_research: Array[String] = []
	for n: Dictionary in Economy.read_json("res://data/research.json").get("nodes", []):
		for e: Dictionary in n.get("effects", []):
			if str(e.get("stat", "")).begins_with("skimmer."):
				if not water_research.has(str(n["id"])):
					water_research.append(str(n["id"]))
	gut.p("F083 without a Skimmer these stay closed: goals %s; research that only helps Skimmers %s" % [water_goals, water_research])
	assert_gt(water_goals.size(), 0, "there is a Skimmer goal")
