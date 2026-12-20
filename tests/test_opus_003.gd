extends GutTest
## O003 · Every card step's verb against a reachable interaction from the
## checkpoint just before it, with no developer inventory.
##
## For each of the five planets the chain is built by production
## (PlanetSteps.objectives). The state before step i is the minimal witness of
## steps 0..i-1: each earlier step's target written where production reads it
## (Objectives.value_of: stats, upgrade levels, flags.bench_tier,
## flags.signal_tower, world.hub_level, flags.rocket_tier), on top of the real
## new-world state of that planet (CradleMode.prepare_new_world_state with the
## planet current: arrival kit, research tier, carried rocket). No currency is
## given: affordability is O002/O028; here only unlock predicates are judged.
## Then the verb of step i is checked with the production predicate that the
## matching bench/Bay row or card uses.
##
## Verbs judged: upgrade (requires, min_base_level, requires_research), bench
## (BenchTiers.block_reason), robot (Research.robot_unlocked, PlanetRobots.allowed_here,
## a Bay or the card's Bay substitute), rocket_tier (RocketTiers.can_refit,
## requires_research, RocketsPanel.offer_limit), build (requires_flag set by an
## earlier step or the step itself), flag glim_repaired (needs GlimDirector's
## glim_ready: Verdance only). Stat verbs (clean, sell, fly, wake, planet %) are
## open by construction; their sources are GoalAudit's (tests/test_goal_audit.gd).

var _profile: Dictionary
var _gs: Dictionary
var _planet: String
var _persist: bool
var _income: Array


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_gs = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	_planet = PlanetCfg.current
	_persist = CradleMode.persist
	CradleMode.persist = false


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.from_dict(_gs)
	GameState._income_log = _income
	PlanetCfg.current = _planet
	CradleMode.persist = _persist


func _arrive(k: int) -> void:
	CradleMode.profile = CradleMode.default_profile()
	var p := str(Homeward.planet_def(k)["id"])
	PlanetCfg.current = p
	if k == 0:
		GameState.new_game()
		return
	var w := Homeward.make_planet_world(k)
	CradleMode.profile["current"] = CradleMode.worlds().find(w)
	Homeward.state()["drive"] = 6
	CradleMode.prepare_new_world_state({"rocket_tier": 1})
	Homeward.queue_rocket_arrival(k)  # what travel_to_planet does after the new world state


func _apply(d: Dictionary) -> void:
	var t: Variant = d.get("target", 1)
	match str(d.get("type", "")):
		"stat":
			var key := str(d.get("key", ""))
			GameState.stats[key] = maxf(float(GameState.stats.get(key, 0.0)), float(t))
			if key == "rocket_tier":
				GameState.flags["rocket_tier"] = maxi(int(GameState.flags.get("rocket_tier", 1)), int(t))
		"upgrade":
			GameState.upgrades[str(d.key)] = maxi(GameState.level_of(str(d.key)), int(t))
		"bench":
			GameState.flags["bench_tier"] = maxi(BenchTiers.tier(), int(t))
		"tower":
			GameState.flags["signal_tower"] = maxi(int(GameState.flags.get("signal_tower", 0)), int(t))
		"hub_level":
			GameState.world["hub_level"] = maxi(int(GameState.world.get("hub_level", 1)), int(t))
		"robot":
			GameState.stats["robots_built"] = maxf(float(GameState.stats.get("robots_built", 0.0)), float(t))
			YardBuilds.mark_built("bot_bay")  # a robot step done means a Bay stood
			if str(d.get("key")) != "any":
				GameState.stats["built_" + str(d.key)] = float(t)
		"flag":
			GameState.flags[str(d.key)] = true
		"build":
			YardBuilds.mark_built(str(d.key))


## "" when the verb has an open interaction, else why not.
func _verb(d: Dictionary, p: String) -> String:
	var key := str(d.get("key", ""))
	match str(d.get("type", "")):
		"upgrade":
			var u: Dictionary = Economy.upgrade_defs.get(key, {})
			if u.is_empty():
				return "unknown upgrade " + key
			for r: String in u.get("requires", {}):
				if GameState.level_of(r) < int(u.requires[r]):
					return "needs %s %d" % [r, int(u.requires[r])]
			if int(u.get("min_base_level", 1)) > int(GameState.world.get("hub_level", 1)):
				return "needs base level %d" % int(u.min_base_level)
			if str(u.get("requires_research", "")) != "" and not Research.has(str(u.requires_research)):
				return "needs research " + str(u.requires_research)
			return ""
		"bench":
			return BenchTiers.block_reason(null) if BenchTiers.tier() < int(d.get("target", 2)) else ""
		"robot":
			if key != "any":
				if not Research.robot_unlocked(key) and not (d.has("wait_flag") and Research.is_story(Research.robot_requirement(key))):
					return "robot locked: " + Research.robot_requirement(key)
				if not PlanetRobots.allowed_here(key, 0, p):
					return key + " not allowed on " + p
			if not BotBay.built():
				# The card swaps in "Build the Bot Bay" for tw_dredger; otherwise the verb has no target.
				var bay := BenchTiers.block_reason(null)
				return "no Bot Bay (card substitute: %s)" % ("Build the Bot Bay" if bay == "" else bay)
			return ""
		"tower":
			return ""
		"build":
			var b: Dictionary = YardBuilds.def(key)
			var rf := str(b.get("requires_flag", ""))
			if rf != "" and not GameState.flags.get(rf, false):
				return "build %s needs flag %s" % [key, rf]
			return ""
		"flag":
			if key == "glim_repaired" and not GameState.flags.get("glim_ready", false):
				return "Juno not found yet (glim_ready is set by GlimDirector)"
			return ""
		"stat":
			if key == "rocket_tier":
				if not RocketTiers.can_refit():
					return "no rocket to refit"
				if int(d.get("target", 1)) > RocketsPanel.offer_limit():
					return "Mk %d above the offer limit %d" % [int(d.target), RocketsPanel.offer_limit()]
				var nd := RocketTiers.next_def()
				if str(nd.get("requires_research", "")) != "" and not Research.has(str(nd.requires_research)):
					return "needs research " + str(nd.requires_research)
			if key == "research_done" and int(d.get("needs_bench", 0)) > BenchTiers.tier():
				return BenchTiers.block_reason(null)
			return ""
	return ""


func test_every_card_verb_has_an_open_interaction_after_its_previous_step() -> void:
	var base: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var report: Array[String] = []
	var closed: Array[String] = []
	for k: int in Homeward.planets().size():
		_arrive(k)
		var p := str(Homeward.planet_def(k)["id"])
		var chain: Array = PlanetSteps.objectives(base, p)
		for i: int in chain.size():
			var d: Dictionary = chain[i]
			if d.has("sets_flag"):  # Objectives sets it when the step starts
				GameState.flags[str(d.sets_flag)] = true
			var why := _verb(d, p)
			if why != "":
				var line := "%s #%d %s '%s': %s" % [p, i, d.get("id", "?"), d.get("text", ""), why]
				report.append(line)
				# Known, card-handled or story-timed cases are listed, not failed:
				if not (why.begins_with("no Bot Bay (card substitute") and (d.get("id") == "tw_dredger" or p == "verdance")) \
						and not why.begins_with("Juno not found") and not why.begins_with("Build the signal tower"):
					closed.append(line)
			_apply(d)
	for l: String in report:
		gut.p("[O003] " + l)
	gut.p("[O003] %d verbs need an earlier action; %d have no handled route" % [report.size(), closed.size()])
	assert_eq(closed, [] as Array[String], "every card verb is reachable from the previous checkpoint")


## Oracle teeth: steps that production cannot satisfy from a fresh Verdance yard.
func test_audit_flags_impossible_verbs() -> void:
	_arrive(0)
	assert_string_contains(_verb({"type": "upgrade", "key": "magnet_arm", "target": 1}, "verdance"), "needs")
	assert_string_contains(_verb({"type": "robot", "key": "dredger", "target": 1}, "verdance"), "not allowed")
	assert_string_contains(_verb({"type": "stat", "key": "rocket_tier", "target": 2}, "verdance"), "no rocket")
	assert_string_contains(_verb({"type": "build", "key": "shuttle", "target": 1}, "verdance"), "shuttle_plans")
