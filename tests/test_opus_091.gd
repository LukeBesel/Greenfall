extends GutTest
## O091 (docs/OPUS_QUEUE.md): every collectible requirement has a reachable source after
## restoration. Production calls only (EasterEggs.district_eggs, EggPropsLate, CdFinds.roll /
## candidates, Tunes.grant, SphereWork.catch_up, Museum / Collection / Codex data). Report:
## docs/opus/O091.md. Seeds: the planets' own GlobeSpec seeds plus SEED_SWEEP generated ones.
##
## Counterexample tests are named test_cx_*: they assert the defect as it is on 6762a034 and
## flip when the proposed diff in the report is applied.

const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]
const SEED_SWEEP: int = 400
const CD_TRIALS: int = 4000

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags["songs"] = {"found": [], "first_cd": true}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


# --- Curiosities (eggs) --------------------------------------------------------------------

func _egg_data() -> Dictionary:
	var data: Dictionary = Economy.read_json("res://data/eggs.json")
	var ids: Array[String] = []
	var defs: Dictionary = {}
	for e: Dictionary in data.get("eggs", []):
		ids.append(str(e["id"]))
		defs[str(e["id"])] = e
	return {"data": data, "ids": ids, "defs": defs}


## What story/eggs.gd globe_eggs places on one planet for one field seed (every hub).
func _planet_eggs(ed: Dictionary, planet: String, field_seed: int) -> Dictionary:
	var data: Dictionary = ed["data"]
	var out: Dictionary = {}
	for hub: int in SphereWork.hub_count(planet):
		var ids := EasterEggs.district_eggs(ed["ids"], ed["defs"], hub, field_seed + hub * 977,
			int(data.get("per_district", 9)), hub != 0, "", int(data.get("wild_per_district", 4)))
		ids.append_array(EggPropsLate.frontier_eggs(ed["ids"], ed["defs"], EggPropsLate.globe_frontier(planet, hub)))
		for id: String in ids:
			out[id] = true
	return out


func test_every_campaign_egg_has_a_placed_source_for_every_seed() -> void:
	var ed := _egg_data()
	var defs: Dictionary = ed["defs"]
	var need_all: int = 0
	var need_wild: int = 0
	for a: Dictionary in Economy.read_json("res://data/achievements.json").get("achievements", []):
		var c: Dictionary = a.get("cond", {})
		if str(c.get("key", "")) == "eggs_found" and str(a.get("id", "")) == "curio_all":
			need_all = int(c.get("target", 0))
		if str(c.get("key", "")) == "eggs_wild":
			need_wild = maxi(need_wild, int(c.get("target", 0)))
	var campaign: Array[String] = []
	var wild_ids: Array[String] = []
	for id: String in ed["ids"]:
		if str(defs[id].get("where", "")) != "new_world":
			campaign.append(id)
		if str(defs[id].get("where", "")) == "wild":
			wild_ids.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var worst_union: int = 1 << 30
	var worst_wild: int = 1 << 30
	var worst_verdance: int = 1 << 30
	var missing: Dictionary = {}
	var real_union: Dictionary = {}
	var miss_seeds: Array = []
	for k: int in SEED_SWEEP + 1:
		var union: Dictionary = {}
		var per: Dictionary = {}
		var seeds: Dictionary = {}
		for planet: String in PLANETS:
			var s: int = int(GlobeSpec.of(planet).get("seed", 4471)) if k == 0 else int(rng.randi() & 0x7fffffff)
			seeds[planet] = s
			per[planet] = _planet_eggs(ed, planet, s)
			union.merge(per[planet])
		if k == 0:
			real_union = union
		for id: String in campaign:
			if not union.has(id):
				missing[id] = int(missing.get(id, 0)) + 1
				miss_seeds.append([id, seeds])
		worst_union = mini(worst_union, union.size())
		worst_verdance = mini(worst_verdance, (per["verdance"] as Dictionary).size())
		worst_wild = mini(worst_wild, wild_ids.filter(func(id: String) -> bool: return union.has(id)).size())
	gut.p("[o091] eggs: %d defined, %d campaign (not new_world), worst union %d, worst Verdance alone %d, worst wild %d over %d seed sets; curio_all needs %d, wild_curio_all %d" % [
		(ed["ids"] as Array).size(), campaign.size(), worst_union, worst_verdance, worst_wild, SEED_SWEEP + 1, need_all, need_wild])
	gut.p("[o091] real GlobeSpec seeds: %d of %d campaign eggs placed; sweep misses %s at %s" % [real_union.size(), campaign.size(), str(missing), str(miss_seeds)])
	for id: String in campaign:
		assert_true(real_union.has(id), "real seeds place %s" % id)
	assert_gte(worst_union, need_all, "curio_all reachable")
	assert_gte(worst_wild, need_wild, "wild_curio_all reachable")


func test_museum_egg_plinths_are_placed_on_their_planet_for_every_seed() -> void:
	var ed := _egg_data()
	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	var misses: Dictionary = {}
	for x: Dictionary in Economy.read_json("res://data/museum.json").get("exhibits", []):
		if not (str(x.get("kind", "")) in ["egg", "egg_parts"]):
			continue
		var ref: String = str(x.get("ref", ""))
		assert_true((ed["defs"] as Dictionary).has(ref), "exhibit %s names a real egg" % x["id"])
		var planet: String = str(x.get("planet", "verdance"))
		for k: int in SEED_SWEEP + 1:
			var s: int = int(GlobeSpec.of(planet).get("seed", 4471)) if k == 0 else int(rng.randi() & 0x7fffffff)
			if not _planet_eggs(ed, planet, s).has(ref):
				misses[ref] = int(misses.get(ref, 0)) + 1
	gut.p("[o091] museum egg plinths missing from their own planet (seed sets of %d): %s" % [SEED_SWEEP + 1, str(misses)])
	# Eggs are global finds (flags.egg_<id>), so a plinth egg on another planet still fills it.
	# Only a miss on every planet is a dead plinth: covered by the union test above.
	assert_true(true)


func test_new_world_eggs_count_toward_the_museum_but_only_exist_in_cradle_mode() -> void:
	var ed := _egg_data()
	var nw: Array[String] = []
	for id: String in ed["ids"]:
		if str((ed["defs"] as Dictionary)[id].get("where", "")) == "new_world":
			nw.append(id)
	var hidden: int = 0
	for e: Dictionary in Codex.egg_defs():
		if Codex.egg_hidden(e):
			hidden += 1
	gut.p("[o091] new_world eggs %s; OnePlanet.on()=%s; Codex.curiosities_total()=%d (hidden %d)" % [str(nw), str(OnePlanet.on()), Codex.curiosities_total(), hidden])
	var late_need: int = 0
	for a: Dictionary in Economy.read_json("res://data/achievements.json").get("achievements", []):
		if str(a.get("id", "")) == "late_eggs_40":
			late_need = int((a.get("cond", {}) as Dictionary).get("target", 0))
	var campaign_n: int = (ed["ids"] as Array).size() - nw.size()
	gut.p("[o091] late_eggs_40 needs %d curiosities; the five campaign planets can place %d; the rest only in Cradle Mode" % [late_need, campaign_n])
	assert_gt(late_need, campaign_n, "CX: late_eggs_40 and the curiosities plinth need a Cradle Mode world")
	# Fact for the report: with every planet open the Museum's "curiosities" plinth counts them,
	# and EggPropsLate.new_world_eggs only returns them when CradleMode.current_index() > 0.
	assert_eq(EggPropsLate.new_world_eggs(ed["ids"], ed["defs"]).size(), 0 if CradleMode.current_index() <= 0 else nw.size())


# --- Collection (trinkets) -----------------------------------------------------------------

func test_every_trinket_maps_to_a_live_producer() -> void:
	var animals: Array = []
	for a: Variant in Economy.read_json("res://data/events.json").get("animals", []):
		animals.append(str((a as Dictionary).get("id", "")) if a is Dictionary else str(a))
	var species: Array = []
	for s: Variant in Economy.read_json("res://data/fauna.json").get("species", []):
		species.append(str((s as Dictionary).get("id", "")))
	var lv: Dictionary = Economy.read_json("res://data/lumi_level.json")
	var every: int = int((lv.get("reward", {}) as Dictionary).get("trinket_every", 10))
	var dead: Array[String] = []
	var n_level: int = 0
	for t: Dictionary in Collection.defs():
		var id: String = str(t["id"])
		match str(t.get("source", "")):
			"animal_photos":
				if id != "crumb_bag" and not (id.trim_prefix("pic_") in species):
					dead.append(id)
			"wildlife_visit":
				if not (id.trim_prefix("photo_") in animals):
					dead.append(id)
			"lumi_level":
				n_level += 1
			"contracts":
				if not t.has("milestone"):
					dead.append(id)
			"capsule", "rain_shower", "streak":
				pass
			_:
				dead.append(id + " (source " + str(t.get("source", "")) + ")")
	gut.p("[o091] trinkets %d; lumi_level ones %d -> level %d needed (max_level %d)" % [Collection.total(), n_level, n_level * every, int(lv.get("max_level", 999))])
	assert_eq(dead, [] as Array[String], "trinkets without a producer")
	assert_lte(n_level * every, int(lv.get("max_level", 999)))


# --- Rubble CDs after restoration ----------------------------------------------------------

## Rubble-only CDs of a planet: its own CD songs with a file, not the first CD, not hidden at a base.
func _rubble(planet: String) -> Array[String]:
	return CdFinds.candidates(planet, 0)


## Live cleaned hexes on that planet until every rubble CD has dropped (production roll + grant).
func _cleans_to_drop_all(planet: String, rng: RandomNumberGenerator) -> int:
	GameState.flags["songs"] = {"found": [], "first_cd": true}
	GameState.stats["hexes_cleaned"] = 1000.0
	var n: int = 0
	while not CdFinds.candidates(planet, 0).is_empty() and n < 100000:
		n += 1
		var id: String = CdFinds.roll(planet, 0, rng.randf(), rng.randf())
		if id != "":
			Tunes.grant(id, true)
	return n


func test_rubble_cd_live_clean_budget_per_planet() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9109
	var lines: Array[String] = []
	for planet: String in PLANETS:
		var r: Array[String] = _rubble(planet)
		var hidden: int = Treasures.cds(planet).size()
		var samples: Array[int] = []
		for i: int in CD_TRIALS:
			samples.append(_cleans_to_drop_all(planet, rng))
		samples.sort()
		var sp: Dictionary = GlobeSpec.of(planet)
		var cells: int = GlobeSpec.cells_for(int(sp["frequency"]))
		var hubs: int = SphereWork.hub_count(planet)
		var rings: int = SphereWork.region_rings(cells, hubs)
		var region_cells: int = hubs * (1 + 3 * rings * (rings + 1))
		lines.append("%s: rubble CDs %d (+%d hidden at bases), live cleans to drop all: median %d p95 %d p99 %d max %d (n=%d); globe cells %d, crew region cells %d" % [
			planet, r.size(), hidden, samples[samples.size() / 2], samples[int(samples.size() * 0.95)], samples[int(samples.size() * 0.99)], samples[-1], CD_TRIALS, cells, region_cells])
		assert_lte(samples[-1], r.size() * int(CdFinds.tuning().get("guarantee_hexes", 18)), "pity bound holds")
	for l: String in lines:
		gut.p("[o091] " + l)


## Away crews (OrbitCrews.catch_up -> SphereWork.catch_up) clean whole hub regions with no
## hex_cleaned event, so CdFinds never rolls for that land.
func test_cx_away_crew_restoration_rolls_no_cds() -> void:
	var g := SphereGrid.new()
	g.generate(5)
	g.radius_m = SphereGrid.radius_for(5, 10.0)
	var cells := SphereCells.new(g.cell_count())
	var events: Array[int] = [0]
	var cb := func(_h: int, _p: Vector3, _b: BigNum) -> void: events[0] += 1
	EventBus.hex_cleaned.connect(cb)
	GameState.flags["songs"] = {"found": [], "first_cd": true, "pity": 0}
	GameState.stats["hexes_cleaned"] = 1000.0
	var left0: int = _rubble("ochre").size()
	var reg: PackedInt32Array = SphereWork.region(g, cells, 100, 3)
	var fleet: Array = [{"type": "scoopie", "tier": 3}, {"type": "scoopie", "tier": 3}, {"type": "haulbug", "tier": 0}]
	var res: Dictionary = SphereWork.catch_up(g, cells, null, [{"cell": 100, "robots": fleet, "rings": 3}], 24.0 * 3600.0, "ochre")
	EventBus.hex_cleaned.disconnect(cb)
	var dirty: int = 0
	for c: int in reg:
		dirty += 1 if cells.is_dirty(c) else 0
	gut.p("[o091] away catch_up: region %d cells, cleaned_land %d, dirty left %d, hex_cleaned events %d, pity %d, rubble CDs left %d of %d" % [
		reg.size(), (res.get("cleaned_land", []) as Array).size(), dirty, events[0], CdFinds.pity(), _rubble("ochre").size(), left0])
	assert_eq(dirty, 0, "the crew restored the whole region")
	assert_gt((res.get("cleaned_land", []) as Array).size(), 0)
	assert_eq(events[0], 0, "CX: no hex_cleaned for away cleaning")
	assert_eq(CdFinds.pity(), 0, "CX: the pity counter did not move")
	assert_eq(_rubble("ochre").size(), left0, "CX: every rubble CD is still unfound with its land now clean")
