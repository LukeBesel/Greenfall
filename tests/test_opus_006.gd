extends GutTest
## O006 · Delay every optional hub until after departure; find required things stranded behind
## optional repairs. Production data and predicates only: HubPlan (entries, is_main, listed,
## wake, wake_cost, at_limit), HubPurpose.needs_supply_upgrade, RocketTiers (blocker, upgrade),
## PlanetSteps.objectives on data/objectives.json, Homeward.repair_blocker.
## A "main-only" player wakes the main path in order and never wakes an optional hub until
## after departure; an "optional-first" player wakes every optional hub before the main path.
## Money is unlimited in both, so a block can only come from a rule, never from price.
## Report: docs/opus/O006.md.

const KEEP_GIFT: Array[String] = ["cubes", "parts", "seeds"]

var _profile: Dictionary
var _gs: Dictionary
var _planet: String
var _persist: bool
var _income: Array
var _active: String


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_gs = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	_planet = PlanetCfg.current
	_persist = CradleMode.persist
	_active = HubPlan.active_planet
	CradleMode.persist = false


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.from_dict(_gs)
	GameState._income_log = _income
	PlanetCfg.current = _planet
	CradleMode.persist = _persist
	HubPlan.active_planet = _active


## The state a first landing on planet k leaves (as test_opus_003 / Homeward.travel_to_planet).
## Verdance starts a new game; later planets carry the Mk III rocket a Verdance departure needs.
func _arrive(k: int, tier: int) -> String:
	CradleMode.profile = CradleMode.default_profile()
	var p := str(Homeward.planet_def(k)["id"])
	PlanetCfg.current = p
	HubPlan.active_planet = p
	if k == 0:
		GameState.new_game()
	else:
		var w := Homeward.make_planet_world(k)
		CradleMode.profile["current"] = CradleMode.worlds().find(w)
		Homeward.state()["drive"] = 6
		CradleMode.prepare_new_world_state({"rocket_tier": tier})
		Homeward.queue_rocket_arrival(k)
		YardBuilds.mark_built("shuttle")
	GameState.orbit["hub_plan"] = {}
	GameState.add_all({"cubes": 1e15, "parts": 1e9})
	return p


func _far(p: String, main: bool) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in HubPlan.entries(p):
		var s := int(e["site"])
		if not HubPlan.is_home(p, s) and HubPlan.is_main(p, s) == main:
			out.append(s)
	return out


## Wakes site s as the game would let a player at its landmark: upgrade the rocket while the
## hub needs it (unlimited money), then HubPlan.wake. Returns "" or why it was stranded.
func _wake(hp: HubPurpose, p: String, s: int, log: Array[String]) -> String:
	var guard := 0
	while hp.needs_supply_upgrade(s):
		var why := RocketTiers.blocker()
		if why != "":
			return "needs a rocket upgrade it cannot buy (%s)" % why
		var cost: Dictionary = RocketTiers.next_def().get("cost", {})
		assert_true(RocketTiers.upgrade())
		log.append("Mk %d %s" % [RocketTiers.tier(), str(cost)])
		guard += 1
		if guard > 5:
			return "rocket upgrades never lift the limit"
	var price: Dictionary = HubPlan.wake_cost(p)
	if HubPlan.wake(p, s).is_empty() and not HubPlan.woken(s):
		return "HubPlan.wake refused"
	log.append("%s %s" % [HubPlan.hub_name(p, s), str(price)])
	if p == "verdance" and bool(HubPlan.entry(p, s).get("first_rocket", false)):
		YardBuilds.mark_built("shuttle")  # Lumi builds Mk I on this pad once it is awake
	return ""


## 1. Nothing a departure, a card step or the ship needs comes from an optional hub's wake.
func test_optional_hubs_give_only_money() -> void:
	var bad: Array[String] = []
	for k: int in Homeward.planets().size():
		var p := str(Homeward.planet_def(k)["id"])
		for s: int in _far(p, false):
			var e := HubPlan.entry(p, s)
			if e.get("piece") is Dictionary and str((e["piece"] as Dictionary).get("id", "")) != "":
				bad.append("%s %s: rocket piece" % [p, e["name"]])
			if e.get("boosts") is Array and not (e["boosts"] as Array).is_empty():
				bad.append("%s %s: boosts" % [p, e["name"]])
			var g: Variant = e.get("gift", {})
			if g is Dictionary:
				for key: String in (g as Dictionary):
					if not KEEP_GIFT.has(key):
						bad.append("%s %s: gift %s" % [p, e["name"], key])
		gut.p("[O006] %s: %d main far hubs, %d optional, main_path %d" % [p, _far(p, true).size(), _far(p, false).size(), HubPlan.main_total(p)])
	assert_eq(bad, [] as Array[String])


## 2. No card step before or at departure counts more hubs than the main path has.
func test_card_hub_steps_stay_on_the_main_path() -> void:
	var base: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var bad: Array[String] = []
	for k: int in Homeward.planets().size():
		var p := str(Homeward.planet_def(k)["id"])
		var main_n := _far(p, true).size()
		var top := 0
		for d: Variant in PlanetSteps.objectives(base, p):
			if not (d is Dictionary):
				continue
			var key := str((d as Dictionary).get("key", ""))
			if key in ["hubs_woken", "hubs_seen"]:
				var t := int((d as Dictionary).get("target", 0))
				top = maxi(top, t)
				if t > main_n:
					bad.append("%s %s: %s >= %d, main path has %d" % [p, d.get("id", "?"), key, t, main_n])
		gut.p("[O006] %s: card asks for at most %d far hubs, main path has %d" % [p, top, main_n])
	assert_eq(bad, [] as Array[String])


## 3. Main-only: every main hub is listed when it comes up, wakes with at most a buyable rocket
## upgrade, the Verdance repair route closes with no optional hub, and after departure every
## optional hub is listed and wakes.
func test_main_only_then_optional_after_departure() -> void:
	var fails: Array[String] = []
	var hp := HubPurpose.new()
	for k: int in Homeward.planets().size():
		var p := _arrive(k, 1 if k == 0 else 3)
		hp.planet = p
		if k == 0:
			GameState.flags["verdance_repair_route"] = true
		var log: Array[String] = []
		for s: int in _far(p, true):
			if not HubPlan.listed(p, s):
				fails.append("%s %s: not on the hop list when it is next" % [p, HubPlan.hub_name(p, s)])
			for o: int in _far(p, false):
				if HubPlan.listed(p, o) and not HubPlan.seen(o):
					fails.append("%s %s: optional listed before the main path is done" % [p, HubPlan.hub_name(p, o)])
			var why := _wake(hp, p, s, log)
			if why != "":
				fails.append("%s %s: %s" % [p, HubPlan.hub_name(p, s), why])
		assert_eq(HubPlan.restored_main(p), HubPlan.main_total(p), p)
		assert_eq(HubPlan.woken_count(p), _far(p, true).size(), "%s: no optional hub woken" % p)
		if k == 0:
			var rb := Homeward.repair_blocker()
			if rb != "":
				fails.append("verdance repair route still blocked with the main path awake: %s" % rb)
		gut.p("[O006] %s main-only: %s" % [p, " | ".join(log)])
		var after: Array[String] = []
		for s: int in _far(p, false):
			if not HubPlan.listed(p, s):
				fails.append("%s %s: optional not listed after the main path" % [p, HubPlan.hub_name(p, s)])
			var why := _wake(hp, p, s, after)
			if why != "":
				fails.append("%s %s (after departure): %s" % [p, HubPlan.hub_name(p, s), why])
		gut.p("[O006] %s optional after: %s" % [p, " | ".join(after)])
	hp.free()
	assert_eq(fails, [] as Array[String])


## 4. Optional-first (a walker who finds the side towns before the path): no MAIN hub is ever
## stranded by the rocket's hub limit; an optional wake the limit refuses is only recorded and
## must succeed once the main path is awake. Parts paid for the main path (net of the optional
## gifts collected on the way) and the cube price in sale terms (price / sell_growth^woken, the
## trade multiplier's growth; pace cancels) are printed for the report.
func test_optional_first_strands_nothing() -> void:
	var fails: Array[String] = []
	var hp := HubPurpose.new()
	var grow: float = float(Hub.far_cfg().get("sell_growth", 1.0))
	for k: int in Homeward.planets().size():
		var opt_n := _far(str(Homeward.planet_def(k)["id"]), false).size()
		var ms: Array[int] = []
		for m: int in [0, 1, 2, opt_n]:
			if m <= opt_n and not ms.has(m):
				ms.append(m)
		for m: int in ms:
			var p := _arrive(k, 1 if k == 0 else 3)
			hp.planet = p
			var opt := _far(p, false)
			var log: Array[String] = []
			var parts_paid := 0.0
			var parts_gift := 0.0
			var sale_units := 0.0
			var refused: Array[int] = []
			for j: int in m:
				var price := HubPlan.wake_cost(p)
				var why := _wake(hp, p, opt[j], log)
				if why != "":
					refused.append(opt[j])
					gut.p("[O006] %s: optional %s refused before the main path: %s" % [p, HubPlan.hub_name(p, opt[j]), why])
					continue
				parts_paid += float(price.get("parts", 0.0))
				parts_gift += float((HubPlan.entry(p, opt[j]).get("gift", {}) as Dictionary).get("parts", 0.0))
				sale_units += float(price.get("cubes", 0.0)) / pow(grow, HubPlan.woken_count(p) - 1)
			var main_log: Array[String] = []
			for s: int in _far(p, true):
				var price := HubPlan.wake_cost(p)
				var n0 := HubPlan.woken_count(p)
				var why := _wake(hp, p, s, main_log)
				if why != "":
					fails.append("%s m=%d %s: %s" % [p, m, HubPlan.hub_name(p, s), why])
					continue
				parts_paid += float(price.get("parts", 0.0))
				sale_units += float(price.get("cubes", 0.0)) / pow(grow, n0)
			assert_eq(HubPlan.restored_main(p), HubPlan.main_total(p), "%s m=%d" % [p, m])
			for s: int in refused:
				var why := _wake(hp, p, s, log)
				if why != "":
					fails.append("%s optional %s still refused after the main path: %s" % [p, HubPlan.hub_name(p, s), why])
			gut.p("[O006] %s, %d optional first (%d refused): Parts paid by main-path close %d, optional Parts gifts %d, net %d; wake cubes in sale units %d; main path: %s" % [
				p, m, refused.size(), int(parts_paid), int(parts_gift), int(parts_paid - parts_gift), int(sale_units), " | ".join(main_log)])
	hp.free()
	assert_eq(fails, [] as Array[String])
