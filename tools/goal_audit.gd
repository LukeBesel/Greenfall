class_name GoalAudit
extends RefCounted
## [v9d] Owner, 2026-11-13: "I need to make sure all goals and all that work". The goal chain
## (data/goals.json) runs ONE goal at a time on the objective card once the story is done, so a goal
## that can never complete is a dead end: every goal after it never shows. This proves, for every
## goal and achievement offered on Verdance in this release,
## that the thing its condition reads exists and is written by the round game, and that its target
## can be reached with what Verdance offers.
##   GoalAudit.audit(world)  -> Array[String] of failures (world = null: the data-only checks)
## Runs from tests/test_goal_audit.gd (data) and tools/walk_goals.gd (--walk-goals, on the globe).
## campaign_problems() also reads every open planet and the awards for places not visited yet.
## A new goal whose stat or flag is not listed in SOURCES below fails until its source is named.

## Goal condition types the round game reads (story/goals.gd value_of). "zone" (Command zones,
## removed), "bases_l5", "frontier_base" and "frontier_growing" (flat frontier districts) are gone.
const TYPES: Array[String] = ["stat", "earned", "upgrade", "robot", "tier", "hub_level", "hex_level", "flag", "districts", "research", "planet_pct"]

## Stat / flag key -> where the round game writes it. "core": a system every Verdance game has
## (the story chain or a hook proves it moves); "node:<Class>": a node of that class must be in the
## world; "build:<id>": a build the workbench offers (data/builds.json, not hidden); "fauna:<kind>": the fauna data has that animal; "eggs" / "shards": capped by how many the
## globe places; "closed:<why>": never written on Verdance in this release (a goal must not use it).
const SOURCES: Dictionary = {
	"junk_scooped": "core", "junk_dumps": "core", "upgrades_bought": "core", "cubes_made": "core",
	"cubes_cashed": "core", "hexes_cleaned": "core", "robots_built": "core", "research_done": "core",
	"robot_bales": "core", "hubs_seen": "core", "hubs_woken": "core", "rocket_tier": "core",
	"plants_planted": "closed:planting is gone (owner, 26 Nov)", "plants_bloomed": "core", "perfect_cubes": "core", "pure_cubes": "core",
	"lumpy_cubes": "core", "parts_found": "core", "garden_stipend": "core", "hexes_restored": "core", "plants_sprouted": "core",
	"time_played": "core", "distance_m": "core", "data_earned": "core", "drive_tier": "core",
	"seeds_unlocked": "closed:planting is gone (owner, 26 Nov)", "glim_repaired": "core", "map_seen": "core",
	"shards_found": "shards", "eggs_found": "eggs",
	"cats_petted": "fauna:cat", "fauna_cat_named": "fauna:cat", "album_shots": "node:PhotoAlbum", "seen_deer": "fauna:deer", "seen_fish": "fauna:fish",
	"bales_recycled": "build:recycler", "air_filtered": "build:air_scrubber",
	"radio_plays": "build:radio", "radio_songs": "build:radio",
	"robots_retired": "closed:the nursery needs a planted seed and a flat Robot", "nursery_visits": "closed:no nursery on the round world",
	"builder_parts_fitted": "core", "builder_full_custom": "core", "builder_maker_set": "core", "builder_toppers": "core",
	"decor_placed": "core", "decor_kinds": "core", "decor_charm_best": "core",
	"outposts_repaired": "core", "outpost_pads": "core",
	"planets_visited": "core",  # Homeward.mirror_stats counts distinct campaign worlds, including Verdance.
	"planets_landed": "core",  # [planets] HomewardDirector's arrival beat on every new planet
	"planets_restored": "core",  # [planets] Homeward.mirror_stats: a planet at 100% (the save's HUD %)
	"relics_found": "core",  # [planets] Homeward.mirror_stats: the relic of a planet at 100%
	"homecoming": "core",  # [planets] Homeward.mirror_stats once the Homeward launch ends the game (OrbitSites.launch_home)
	# [o099] Trail achievements (all live writers on the round world):
	"cat_friend": "core", "cat_styled": "core", "cat_metres": "core",  # fauna/trail_cat.gd select / _process
	"races_all_here": "node:Races",
	"races_won": "node:Races", "race_vd_flags": "node:Races",  # Races._finish, first wins and Flag Hunt
	"yard_games_won": "node:YardGames",  # YardGames._finish, first win at each game
	"game_toss_master": "node:YardGames", "game_cans_master": "node:YardGames",  # same finish at the master score
	"has_lift_large": "core",  # Pace.sync_flags, Lift Strength level 2
	"throw_far_m": "node:YardGames", "throw_bin_m": "node:YardGames",  # planet/games/free_throw.gd
	"cds_found": "core",  # systems/tunes.gd grant
	"glim_scans": "core",  # systems/glim/glim_director.gd do_scan
	"lumi_levels": "core",  # systems/lumi_level.gd add
	"bellford_bridge": "core",  # planet/bellford/bellford.gd _fix
	"planet_flights": "core",  # systems/homeward.gd travel_to_planet
	"robots_rescued": "core",  # robots/sphere/sphere_crew.gd _check_rescue
	# The Codex can show these even after flying back to Verdance. Each chapter writes its own
	# world state. See test_planet_achievements.gd for the exact story step and notebook keys.
	"ochre_line_lit": "OchreLampLine", "ochre_load_42": "LastHaul", "ochre_m_photos": "OchreMoment",
	"tw_catches": "tidewell/fun_catch",
	"tw_song_deep": "song_run", "tw_lost_home": "lost_run", "tw_wind_lamp": "wind_run",
	"rime_hall_feast": "hall", "rime_lake_voice": "lake",
	"anvil_nine_book": "engine_nine", "anvil_light_lit": "home_light",
	"animal_photos": "Fauna.record_photo", "animals_spotted": "Fauna.mark_seen",
	"others_found": "Treasures.others_tally", "crew_found": "Treasures.crew_tally",
	"rime_fun_ice_blocks": "rime/fun/ice_blocks", "rime_fun_lights": "rime/fun/lights",
	"ochre_m_mirrors": "OchreMoment", "ochre_m_gates": "OchreMoment", "ochre_m_organ": "OchreMoment",
	"ochre_m_camps": "OchreMoment", "ochre_m_bells": "OchreMoment",
	"water_tanks": "closed:no Water Tanks on the round world (the flat WaterNet; SphereFleet has none)",
}

## Goals and achievements whose key is fed only by content hidden in this release: any key a
## hidden achievement reads (data/homeward.json closed.hide_achievements), at that target or more.
static func closed_keys() -> Dictionary:
	var out: Dictionary = {}
	if not Homeward.next_closed():
		return out
	var hide: Array = Homeward.closed_cfg().get("hide_achievements", [])
	for a: Variant in Achievements.defs():
		var d: Dictionary = a
		if str(d.get("id", "")) in hide:
			var c: Dictionary = d.get("cond", {})
			var k: String = str(c.get("key", ""))
			if k != "":
				out[k] = minf(float(out.get(k, INF)), float(c.get("target", 1)))
	return out


## The goals as the game loads them on Verdance (story/goals.gd load_chain).
static func verdance_goals() -> Array:
	var cfg: Dictionary = Economy.read_json("res://data/goals.json")
	var chain: Array = PlanetSteps.goals(cfg.get("goals", []), "verdance")
	return chain.filter(func(g: Variant) -> bool: return not Homeward.goal_hidden(str((g as Dictionary).get("id", ""))))


static func audit(w: Node = null) -> Array[String]:
	var fails: Array[String] = []
	var closed: Dictionary = closed_keys()
	var seen: Dictionary = {}
	for g: Variant in verdance_goals():
		var d: Dictionary = g
		var id: String = str(d.get("id", ""))
		if seen.has(id):
			fails.append("goal %s: duplicate id" % id)
		seen[id] = true
		var why: String = goal_problem(d, w, closed)
		if why != "":
			fails.append("goal %s (%s): %s" % [id, str(d.get("text", "")), why])
	for a: Variant in Achievements.shown_defs():  # the Codex's list
		var ad: Dictionary = a
		var why2: String = achievement_problem(ad.get("cond", {}), w, closed)
		if why2 != "":
			fails.append("achievement %s (%s): %s" % [str(ad.get("id", "")), str(ad.get("name", "")), why2])
	return fails


## All campaign cards, including those absent from a fresh Codex. Keep the live Verdance
## walk separate: a World from one planet says nothing about another planet's buildings.
static func campaign_problems() -> Array[String]:
	var failures: Array[String] = []
	var closed := closed_keys()
	for p: Dictionary in Homeward.planets():
		var planet := str(p["id"])
		if not Homeward.planet_open(Homeward.planet_index(planet)):
			break
		var goals: Array = verdance_goals() if planet == "verdance" else PlanetSteps.goals([], planet)
		if goals.is_empty():
			failures.append("%s has no goal list" % planet)
		var seen := {}
		for g: Dictionary in goals:
			var id := str(g.get("id", ""))
			if id.is_empty() or seen.has(id):
				failures.append("%s: missing or duplicate goal id '%s'" % [planet, id])
			seen[id] = true
			if Homeward.goal_hidden(id):
				continue
			var why := goal_problem(g, null, closed, planet)
			if why != "":
				failures.append("%s goal %s: %s" % [planet, id, why])
	var retired: Array = Homeward.later_cfg().get("achievements", [])
	var hidden: Array = Homeward.closed_cfg().get("hide_achievements", []) if Homeward.next_closed() else []
	for a: Dictionary in Achievements.defs():
		var planet := str(a.get("planet", ""))
		if a["id"] in retired or a["id"] in hidden or OnePlanet.planet_closed(planet):
			continue
		if planet != "" and Homeward.planet_index(planet) < 0:
			failures.append("achievement %s: no planet '%s'" % [a["id"], planet])
		var why := achievement_problem(a.get("cond", {}), null, closed)
		if why != "":
			failures.append("achievement %s: %s" % [a["id"], why])
	return failures


## Goals on later planets use the local finds rather than the Locker totals. A collection
## carried on the rocket must never make an impossible target look possible.
static func local_limit(key: String, planet: String) -> float:
	match key:
		"hubs_woken", "hubs_seen":
			return float(HubPlan.entries(planet).size() - 1) if HubPlan.has_plan(planet) else INF
		"others_found", "crew_found":
			var ids := {}
			var items: Array = Treasures.others(planet) if key == "others_found" else Treasures.crew(planet)
			for item: Dictionary in items:
				if float(item.get("at", 0.0)) <= 1.0:
					ids[item["id"]] = true
			return float(ids.size())
		"cds_found":
			# Count actual placeable discs. The starter pair and missing audio have no spot here.
			return float(Treasures.cds(planet).size())
		"animals_spotted", "animal_photos":
			var regions: Array = [FaunaRules.planet_tag(planet)]
			for hub: Dictionary in HubPlan.entries(planet):
				regions.append_array(FaunaRules.planet_regions(planet, int(hub["site"])))
			var kinds := 0
			for d: Dictionary in FaunaRules.defs():
				if FaunaRules.in_region(d, regions):
					kinds += 1
			return float(kinds)
	return INF


static func _egg_problem(key: String) -> String:
	var id := key.trim_prefix("egg_")
	for e: Dictionary in Codex.egg_defs():
		if e["id"] == id:
			return ""
	return "no curiosity '%s'" % id


## Empty when no reachability problem is known.
static func goal_problem(d: Dictionary, w: Node, closed: Dictionary, planet: String = "verdance") -> String:
	var typ: String = str(d.get("type", "stat"))
	var key: String = str(d.get("key", ""))
	var tgt: float = float(d.get("target", 1))
	if tgt <= 0.0:
		return "goal needs a positive target"
	if typ == "flag" and tgt > 1.0:
		return "a flag only reaches one"
	if typ in ["tier", "robot"] and key != "any":
		if not Economy.robots.has(key) or not PlanetRobots.allowed_here(key, 0, planet):
			return "cannot build '%s' on %s" % [key, planet]
	if typ == "stat":
		var limit := local_limit(key, planet)
		if tgt > limit:
			return "target %d over %s's %d local '%s'" % [int(tgt), planet, int(limit), key]
	if typ in ["robot", "hex_level"]:
		var cells := GlobeSpec.cells_for(int(GlobeSpec.of(planet)["frequency"]))
		if typ == "robot" and tgt > BotFabricator.cap_for_cells(cells):
			return "more robots than the normal fleet limit on %s" % planet
		if typ == "hex_level" and tgt > cells:
			return "more hexes than the planet has"
	for k: String in (d.get("reward", {}) as Dictionary):
		if not (k in ["cubes", "seeds", "parts"]):
			return "reward in a currency that is gone: %s" % k
	if not (typ in TYPES):
		return "condition type '%s' is not read by the round game" % typ
	match typ:
		"stat", "flag":
			if typ == "flag" and key.begins_with("egg_"):
				return _egg_problem(key)
			return key_problem(key, tgt, w, closed)
		"upgrade":
			if not Economy.upgrade_defs.has(key):
				return "no upgrade '%s'" % key
			if Economy.upgrade_max(key) >= 0 and tgt > float(Economy.upgrade_max(key)):
				return "target %d over the upgrade's max %d" % [int(tgt), Economy.upgrade_max(key)]
		"robot":
			if key in Homeward.hidden_builds():
				return "robot '%s' is hidden in this release" % key
			var rr: String = str((Economy.robots.get(key, {}) as Dictionary).get("requires_research", ""))
			if rr != "" and not Research.exists(rr):
				return "robot '%s' needs research '%s', which does not exist" % [key, rr]
			var cap := Fleet.crew_cap_at(5)
			if key != "any" and tgt > cap:
				return "target %d over the crew cap %d at base level 5" % [int(tgt), int(cap)]
		"tier":
			var tiers: Array = Economy.robot_tiers
			if tgt >= float(tiers.size()):
				return "target Mk %d: only %d tiers" % [int(tgt) + 1, tiers.size()]
		"hub_level":
			if tgt > 5.0:
				return "base levels stop at 5"
			if str(d.get("hub", "")) == "second" and w != null and _hub_count(w) < 2:
				return "one hub only"
		"planet_pct":  # [missions] a share of the HUD's planet %: above 0, never past all of it
			if tgt <= 0.0 or tgt > 1.0:
				return "planet %% target %.2f outside 0..1 (a share, not a percent)" % tgt
		"hex_level":
			if int(d.get("key", 1)) < 1 or int(d.get("key", 1)) > HexLevels.MAX_LEVEL:
				return "hex level %s over the max %d" % [key, HexLevels.MAX_LEVEL]
		"districts":
			if w != null and tgt > float(_hub_count(w)):
				return "target %d hubs: the globe has %d" % [int(tgt), _hub_count(w)]
		"research":
			if not _can_research(key, {}, planet != "verdance"):
				return "research '%s' is unavailable on %s" % [key, planet]
	return ""


static func achievement_problem(c: Dictionary, w: Node, closed: Dictionary) -> String:
	var typ: String = str(c.get("type", ""))
	var key: String = str(c.get("key", ""))
	var tgt: float = float(c.get("target", 1))
	if tgt <= 0.0 or (typ in ["flag", "research_id"] and tgt > 1.0):
		return "target outside the range of '%s'" % typ
	if c.has("on") and Homeward.planet_index(str(c["on"])) < 0:
		return "unknown planet '%s'" % c["on"]
	match typ:
		"stat", "flag":
			if key.begins_with("bloom_") and _finale_milestone(key.trim_prefix("bloom_")) and Homeward.next_closed():
				return "the finale milestone '%s' waits while the next planet is closed (Homeward.finale_closed)" % key.trim_prefix("bloom_")
			if key.begins_with("bloom_"):
				for milestone: Dictionary in Bloom.milestones():
					if str(milestone["id"]) == key.trim_prefix("bloom_"):
						return ""
				return "no Bloom milestone '%s'" % key
			if key.begins_with("egg_"):
				return _egg_problem(key)
			if key == "museum_complete":
				return ""  # systems/museum.gd pays the last exhibit
			return key_problem(key, tgt, w, closed)
		"research":
			if tgt > float(researchable().size()):
				return "target %d: only %d research projects can be started on Verdance" % [int(tgt), researchable().size()]
		"research_id":
			if not researchable().has(key):
				return "research '%s' can't be started on Verdance" % key
		"hub_level":
			if tgt > 5.0:
				return "base levels stop at 5"
		"curiosities":
			if tgt > float(Achievements.curiosities(key).size()):
				return "target %d: only %d such curiosities" % [int(tgt), Achievements.curiosities(key).size()]
		"bases":
			if Homeward.planet_index(key) < 0 or tgt > HubPlan.entries(key).size():
				return "target %d awake bases on '%s', including home" % [int(tgt), key]
		"codex":
			# Count all defined pages, including undiscovered ones. total() omits whole tabs
			# until the player has a first entry in them.
			var pages := 0
			for e: Dictionary in Codex.entries():
				if key in ["", "*"] or str(e["cat"]) == key:
					pages += 1
			if tgt > pages:
				return "target %d: only %d Codex entries for '%s'" % [int(tgt), pages, key]
		"junk_kg":
			if key not in ["", "*"] and (not key in Economy.junk_ids or Codex.kg_per_unit(key) <= 0.0):
				return "no collectible weight for '%s'" % key
		"list":
			match key:
				"biomes_visited":
					if tgt > Homeward.planets().size():
						return "more biomes than worlds"
				"fauna_photos", "fauna_seen":
					if tgt > FaunaRules.defs().size():
						return "more animals than species"
				_:
					return "no known list writer for '%s'" % key
		"achievements":
			var other := 0
			for a: Dictionary in Achievements.defs():
				if a["id"] not in Homeward.later_cfg().get("achievements", []) and a["cond"]["type"] != "achievements":
					other += 1
			if tgt > other:
				return "target %d: only %d other achievements" % [int(tgt), other]
		"cubes_earned":
			pass  # Depot sales, read as a BigNum in Achievements.value_of.
		"currency":
			if not Currencies.is_currency(key):
				return "unknown currency '%s'" % key
		_:
			return "unknown achievement condition '%s'" % typ
	return ""


## A stat or flag key: written on the round world, not closed, target reachable.
static func key_problem(key: String, tgt: float, w: Node, closed: Dictionary) -> String:
	if closed.has(key) and tgt >= float(closed[key]):
		return "'%s' >= %d only comes from content hidden in this release (a hidden achievement reads it)" % [key, int(closed[key])]
	if not SOURCES.has(key):
		return "nothing known writes '%s' on the round world (name its source in tools/goal_audit.gd SOURCES)" % key
	var src: String = str(SOURCES[key])
	if src.begins_with("closed:"):
		return "'%s': %s" % [key, src.substr(7)]
	if src.begins_with("fauna:"):
		var kind: String = src.substr(6)
		if not (kind in _fauna_kinds()):
			return "no '%s' in data/fauna.json" % kind
	if src.begins_with("build:"):
		var bid: String = src.substr(6)
		if not (Economy.read_json("res://data/builds.json").get("builds", []) as Array).any(func(b: Variant) -> bool: return b is Dictionary and str((b as Dictionary).get("id", "")) == bid):
			return "no build '%s' in data/builds.json (writes '%s')" % [bid, key]
		if bid in Homeward.hidden_builds():
			return "build '%s' is hidden in this release (writes '%s')" % [bid, key]
	var cap: float = cap_of(key, w)
	if tgt > cap:
		return "target %d over the available count (%d)" % [int(tgt), int(cap)]
	if w != null and src.begins_with("node:"):
		var cls: String = src.substr(5)
		if not _has_class(w.get_tree().root, cls):
			return "no %s in the round world (writes '%s')" % [cls, key]
	return ""


## The most a key can reach on Verdance (INF when unbounded or unknown without the world).
static func cap_of(key: String, w: Node) -> float:
	if key.begins_with("ochre_m_"):
		# The writers clamp every counter to parts(). No need to build a yard or start a scene.
		var id := key.trim_prefix("ochre_m_")
		if id not in OchreMoments.ALL:
			return 0.0
		var script := load(OchreMoments.DIR + "ochre_moment_%s.gd" % id) as GDScript
		if script == null:
			return 0.0
		var moment: OchreMoment = script.new()
		var n := moment.parts()
		moment.free()
		return float(n)
	match key:
		"planets_restored":
			return cap_of("planets_visited", w)
		"relics_found":
			return float((Homeward.cfg().get("relics", {}) as Dictionary).size())
		"builder_toppers":
			var parts: Array = Economy.read_json("res://data/robot_parts.json")["parts"]
			return float(parts.filter(func(d: Dictionary) -> bool: return d["slot"] == "topper").size())
		"radio_songs":
			return float(Radio.songs().size())
		"decor_kinds":
			return float((Decor.cfg()["types"] as Array).size())
		"cds_found":
			return float(Tunes.available().size())
		"upgrades_bought":
			var levels := 0
			for id: String in Economy.upgrade_defs:
				var highest := Economy.upgrade_max(id)
				if highest < 0:
					return INF
				levels += highest
			return float(levels)
		"planets_visited":
			# Charts unlock in order. A closed stop also blocks the planets beyond it.
			for k: int in Homeward.planets().size():
				if not Homeward.planet_open(k):
					return float(k)
			return float(Homeward.planets().size())
		"research_done":
			return float(researchable().size())
		"shards_found":
			return float((Economy.read_json("res://data/shards.json").get("shards", []) as Array).size())
		"eggs_found":
			return float(reachable_eggs(w).size()) if w != null else INF
		"hubs_seen", "hubs_woken":
			return float(_hub_count(w) - 1) if w != null else INF
		"drive_tier":
			return 0.0 if Homeward.ends_here() else 7.0  # [end] no drive is sold where the game ends
		"rocket_tier":
			return float((Economy.read_json("res://data/rockets.json").get("tiers", []) as Array).size())
	return INF


## Research projects a player can start on Verdance: not story unlocks, no closed planet's tech
## anywhere up their prerequisites.
static func researchable() -> Dictionary:
	var ok: Dictionary = {}
	var memo: Dictionary = {}
	for id: String in Research.ids():
		if _can_research(id, memo):
			ok[id] = true
	return ok


static func _can_research(id: String, memo: Dictionary, after_travel: bool = false) -> bool:
	if memo.has(id):
		return memo[id]
	memo[id] = false
	if not Research.exists(id) or Research.is_story(id):
		return false
	var rt: String = str(Research.def(id).get("requires_tech", ""))
	if rt != "" and not Homeward.has_tech(rt):
		# A later card can ask Lumi to come back with a tool from an open planet.
		var tech := Homeward.tech_def(rt)
		if not after_travel or Homeward.planet_index(str(tech.get("planet", ""))) < 0 or Homeward.tech_closed(rt) or float(tech.get("at", 2.0)) > 1.0:
			return false
	for r: Variant in Research.requires(id):
		if not Research.is_story(str(r)) and not _can_research(str(r), memo, after_travel):
			return false
	memo[id] = true
	return true


## The eggs the globe's hubs place (story/eggs.gd: the starter set at hub 0, a seeded pick at the others).
static func reachable_eggs(w: Node) -> Dictionary:
	var data: Dictionary = Economy.read_json("res://data/eggs.json")
	var ids: Array[String] = []
	var defs: Dictionary = {}
	for e: Dictionary in data.get("eggs", []):
		ids.append(str(e["id"]))
		defs[str(e["id"])] = e
	var out: Dictionary = {}
	var f: Variant = w.get("field") if w else null
	if f == null:
		return out
	for hub: int in _hub_count(w):
		for id: String in EasterEggs.district_eggs(ids, defs, hub, int((f as HexField).seed_value) + hub * 977,
				int(data.get("per_district", 9)), hub != 0, "", int(data.get("wild_per_district", 4))):
			out[id] = true
	return out


static func _hub_count(w: Node) -> int:
	var so: Variant = w.get("orbit") if w else null
	if so == null or (so as Object).get("globe") == null:
		return 1
	return ((so as Object).get("globe") as OrbitPlanet).sites.size()


static func _fauna_kinds() -> Array:
	var out: Array = []
	for s: Variant in Economy.read_json("res://data/fauna.json").get("species", []):
		if s is Dictionary:
			out.append(str((s as Dictionary).get("id", "")))
	return out


static func _has_class(n: Node, cls: String) -> bool:
	var sc: Variant = n.get_script()
	if sc is Script and (sc as Script).get_global_name() == cls:
		return true
	for c: Node in n.get_children():
		if _has_class(c, cls):
			return true
	return false


## [qa] A Bloom milestone that plays the finale (data/bloom.json "finale": true).
static func _finale_milestone(id: String) -> bool:
	for ms: Dictionary in Bloom.milestones():
		if str(ms.get("id", "")) == id:
			return bool(ms.get("finale", false))
	return false
