extends RefCounted
## [C271-C275] Anvil finish lab. A compact fixture on production statics: it lands Lumi on a fresh
## Anvil world through the real new-world path (CradleMode.prepare_new_world_state: Heirloom kit,
## locker and travel gear, Homeward.apply_arrival, CampaignParts.restore) with a chosen carried
## Parts balance and travel gear, then reads the workbench rows the game would list
## (BenchLists.upgrades / builds / research) and the far-hub wake prices (HubPlan.wake_cost).
## No scene boots, nothing is written to disk (CradleMode.persist = false). Callers snapshot and
## restore global state (see tests/test_c2_271.gd).

const ANVIL := 4

## Gear sets for Lumi's travelling tools (profile travel_upgrades).
static func gear(kind: String) -> Dictionary:
	var out := {}
	for id: String in Economy.upgrade_defs:
		var d: Dictionary = Economy.upgrade_defs[id]
		if not d.get("travels", false) or d.get("retired", false):
			continue
		var mx := Economy.upgrade_max(id)
		match kind:
			"bare":
				pass
			"half":
				out[id] = maxi(0, mx / 2) if mx > 0 else 5
			"max":
				out[id] = mx if mx > 0 else 30
	for id: String in out.keys():
		if int(out[id]) <= 0:
			out.erase(id)
	return out


## A minimal campaign profile: Verdance..Rime visited and each left at exactly its local gate,
## no Heirloom picks, the drive at Anvil's nav. carried_parts = the shared Parts balance that
## leaves Rime (0 = everything spent before the flight).
static func arrive(travel: Dictionary, carried_parts: float = 0.0, heirlooms: Dictionary = {}, rocket_tier: int = 3) -> Dictionary:
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.profile["worlds"] = []
	for k: int in ANVIL:
		var w := Homeward.make_planet_world(k)
		w["slot"] = k
		w["index"] = k
		Homeward.state()["pct"][str(Homeward.planet_def(k)["id"])] = Homeward.leave_pct(k)
	Homeward.state()["drive"] = int(Homeward.planet_def(ANVIL).get("nav", 6))
	Homeward.state()["rocket_tier"] = rocket_tier
	if not travel.is_empty():
		CradleMode.profile["travel_upgrades"] = travel.duplicate()
	if not heirlooms.is_empty():
		CradleMode.profile["heirlooms"] = heirlooms.duplicate()
	if carried_parts > 0.0:
		CradleMode.profile[CradleMode.CampaignParts.KEY] = {"rev": 1, "amount": BigNum.from_float(carried_parts).serialize(),
			"carry": 0.0, "slots": [3]}
	var aw := Homeward.make_planet_world(ANVIL)
	aw["slot"] = ANVIL
	aw["index"] = ANVIL
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	PlanetCfg.current = "anvil"
	HubPlan.active_planet = "anvil"
	CradleMode.apply_current()
	CradleMode.prepare_new_world_state({"rocket_tier": rocket_tier})
	return wallet()


static func wallet() -> Dictionary:
	return {"ingots": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float()}


## Every workbench row the bench lists with a price, flattened: {tab, id, price, state, cost_ingots, cost_parts}.
static func rows() -> Array:
	var out: Array = []
	for r: Dictionary in BenchLists.upgrades(null):
		out.append(_row("upgrades", r))
	for r: Dictionary in BenchLists.builds(null):
		out.append(_row("builds", r))
	for r: Dictionary in BenchLists.research():
		out.append(_row("research", r))
	return out.filter(func(r: Dictionary) -> bool: return not (r.price as Dictionary).is_empty())


static func _row(tab: String, r: Dictionary) -> Dictionary:
	var p: Dictionary = r.get("price", {}) if r.get("price") is Dictionary else {}
	return {"tab": tab, "id": str(r.get("id", "")), "price": p, "state": str(r.get("state", "")),
		"requires": str(r.get("requires", "")),
		"cost_ingots": float(p.get("cubes", 0.0)), "cost_parts": float(p.get("parts", 0.0))}


## The far-hub wake ladder for n = 0..count-1 already woken (production Hub.far_cost on Anvil).
static func wake_ladder(count: int) -> Array:
	var out: Array = []
	for n: int in count:
		var c := Hub.far_cost(n)
		out.append({"n": n, "ingots": float(c.get("cubes", 0.0)), "parts": float(c.get("parts", 0.0))})
	return out


static func fmt(rows_: Array) -> String:
	var lines: PackedStringArray = []
	for r: Dictionary in rows_:
		lines.append("%s/%s %s ingots=%d parts=%d %s" % [r.tab, r.id, r.state, int(r.cost_ingots), int(r.cost_parts), r.requires])
	return "\n".join(lines)


# --- Spending adversary (C271) ------------------------------------------------------------------

static var _done: Dictionary = {}


## Rows the bench lists plus the two yard purchases the bench reaches through other screens: the
## signal tower (E at the mast) and the next base level (Hub.level_def, listed by _base with a world).
static func shop() -> Array:
	var out: Array = rows().filter(func(r: Dictionary) -> bool: return not _done.has(r.tab + "/" + r.id))
	if SignalTower.tier() == 0:
		out.append({"tab": "yard", "id": "signal_tower", "price": {"cubes": 50.0}, "state": _st({"cubes": 50.0}),
			"requires": "", "cost_ingots": 50.0, "cost_parts": 0.0})
	var levels: Array = Economy.read_json("res://data/hub.json").get("levels", [])
	var lv := int(GameState.world.get("hub_level", 1))
	if lv < levels.size():
		var c: Dictionary = levels[lv].get("cost", {})
		out.append({"tab": "yard", "id": "hub_level_%d" % (lv + 1), "price": c, "state": _st(c), "requires": "",
			"cost_ingots": float(c.get("cubes", 0.0)), "cost_parts": float(c.get("parts", 0.0))})
	return out


static func _st(c: Dictionary) -> String:
	return "ready" if GameState.can_afford_all(c) else "short"


## Buys one row through the production call where it needs no scene (upgrades, research, the
## workbench tiers), else charges the listed price with GameState.spend_all and records it
## (simulated build). Returns {ok, charged_ingots, charged_parts, via}.
static func buy(r: Dictionary) -> Dictionary:
	var before := wallet()
	var via := "production"
	var ok := false
	var id: String = r.id
	if r.tab == "upgrades" and Economy.upgrade_defs.has(id):
		ok = Economy.buy_upgrade(id, 1) > 0
	elif r.tab == "research":
		ok = Research.start(id)
		if ok:
			# Finish it through the production clock path (Research.update), so the paid project
			# completes like a played one. Research.grant on a running project cancels it and
			# refunds the fee (the Garden Row case), which an earlier draft of this lab tripped.
			Research.update(Research.now() + Research.duration(id) + 1.0)
	elif id == "bench_tier" or id == "bot_bay":
		ok = BenchTiers.buy(null)
	else:
		via = "simulated"
		ok = GameState.spend_all(r.price)
		if ok:
			if id == "signal_tower":
				GameState.flags["signal_tower"] = 1
			elif id.begins_with("hub_level_"):
				GameState.world["hub_level"] = int(GameState.world.get("hub_level", 1)) + 1
			elif YardBuilds.def(id).size() > 0:
				YardBuilds.mark_built(id)
			_done[r.tab + "/" + id] = true
	var after := wallet()
	return {"ok": ok, "via": via, "charged_ingots": before.ingots - after.ingots, "charged_parts": before.parts - after.parts}


## Spends the arrival wallet on optional rows until nothing listed is affordable.
## order "cheap": lowest ingot price first. "parts": highest Parts price first (drains Parts).
static func spend_all(order: String, keep: Callable = Callable(), limit: int = 400) -> Array:
	_done = {}
	var log_: Array = []
	for i: int in limit:
		var ready := shop().filter(func(r: Dictionary) -> bool: return r.state == "ready" and (not keep.is_valid() or keep.call(r)))
		if ready.is_empty():
			break
		if order == "parts":
			ready.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return a.cost_parts > b.cost_parts or (a.cost_parts == b.cost_parts and a.cost_ingots < b.cost_ingots))
		else:
			ready.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost_ingots < b.cost_ingots)
		var r: Dictionary = ready[0]
		var res := buy(r)
		res["row"] = r
		log_.append(res)
		if not res.ok:
			_done[r.tab + "/" + r.id] = true  # listed ready but refused: record and skip
	return log_


# --- Wake ladder in finds (C272) ----------------------------------------------------------------

## Far hubs of `planet` in wake order (home excluded): HubPlan.entries sorted by order.
static func far_sites(planet: String = "anvil") -> Array:
	var out: Array = []
	for e: Dictionary in HubPlan.entries(planet):
		if not HubPlan.is_home(planet, int(e["site"])):
			out.append(int(e["site"]))
	return out


## Hexes the wake chain asks Lumi to clean for `site` (largest clean target in the chain).
static func chain_hexes(planet: String, site: int) -> int:
	var h := 0
	for s: Dictionary in HubPlan.chain(planet, site):
		if str(s.get("do", "")) == "clean":
			h = maxi(h, int(s.get("hexes", 0)))
	return h


## Pins Hub.far_restored() for the rest of this frame (its own per-frame cache), as O030 did.
static func pin_far(n: int) -> void:
	Hub._far_n = n
	Hub._far_frame = Engine.get_process_frames()


## Parts one finder search pays at n far hubs restored, per the production line
## (robots/sphere/sphere_crew.gd _work, role "find"). `uncapped` = the O030 proposal.
static func find_yield(n: int, uncapped: bool = false) -> float:
	return 2.0 * (1 + (n if uncapped else mini(5, n)))


## Walks Anvil's whole far-hub ladder from the current wallet through production HubPlan.wake
## (gifts paid by the game), buying each wake with GameState.spend_all at HubPlan.wake_cost.
## Parts income between wakes comes from finds only (finder_only) or from the chain's own
## first-clear salvage plus finds (HexSalvage.per_hex at that wake's hubs_woken). Cubes are
## topped up to the price (cube income is out of scope: they are counted, not earned).
## Returns one row per wake.
static func wake_finds(uncapped: bool = false, with_salvage: bool = true, planet: String = "anvil") -> Array:
	var out: Array = []
	var sites := far_sites(planet)
	for n: int in sites.size():
		var site: int = sites[n]
		var cost := HubPlan.wake_cost(planet)
		var p := float(cost.get("parts", 0.0))
		var y := find_yield(n, uncapped)
		var hexes := chain_hexes(planet, site)
		var salv := 0
		if with_salvage:
			for i: int in hexes:
				salv += HexSalvage.pay()
			GameState.add_currency("parts", BigNum.from_float(float(salv)))
		var have := GameState.get_currency("parts").to_float()
		var deficit := maxf(0.0, p - have)
		var finds := int(ceil(deficit / y - 0.000001))
		if finds > 0:
			GameState.add_currency("parts", BigNum.from_float(float(finds) * y))
		var cubes_short := maxf(0.0, float(cost.get("cubes", 0.0)) - GameState.get_currency("cubes").to_float())
		if cubes_short > 0.0:
			GameState.add_currency("cubes", BigNum.from_float(cubes_short))
		var before := GameState.get_currency("parts").to_float()
		var paid := GameState.spend_all(cost)
		var lines := HubPlan.wake(planet, site) if paid else ([] as Array[String])
		var gift := GameState.get_currency("parts").to_float() - (before - p)
		out.append({"n": n, "site": site, "name": HubPlan.hub_name(planet, site), "main": HubPlan.is_main(planet, site),
			"parts": p, "cubes": float(cost.get("cubes", 0.0)), "yield": y, "hexes": hexes, "salvage": salv,
			"have": have, "finds": finds, "solo_finds": int(ceil(p / y - 0.000001)), "gift_parts": gift, "paid": paid,
			"woken": HubPlan.woken(site), "lines": lines})
	return out


# --- C273 · finder (base / O030) vs Lumi manual harvest ------------------------------------------

## Walks the Anvil wake ladder like wake_finds, but closes each Parts deficit with ONE source only:
## "finder" (base cap), "o030" (uncapped finder) or "lumi" (HexSalvage.pay per first-clear hex,
## production accumulator with carried fractions). Returns one row per wake with the action count.
static func wake_actions(source: String, planet: String = "anvil") -> Array:
	var out: Array = []
	var sites := far_sites(planet)
	for n: int in sites.size():
		var site: int = sites[n]
		var cost := HubPlan.wake_cost(planet)
		var p := float(cost.get("parts", 0.0))
		var acts := 0
		var per := 0.0
		if source == "lumi":
			per = HexSalvage.per_hex()
			while GameState.get_currency("parts").to_float() < p - 0.000001:
				HexSalvage.pay()
				acts += 1
		else:
			per = find_yield(n, source == "o030")
			var deficit := maxf(0.0, p - GameState.get_currency("parts").to_float())
			acts = int(ceil(deficit / per - 0.000001))
			if acts > 0:
				GameState.add_currency("parts", BigNum.from_float(float(acts) * per))
		var cubes_short := maxf(0.0, float(cost.get("cubes", 0.0)) - GameState.get_currency("cubes").to_float())
		if cubes_short > 0.0:
			GameState.add_currency("cubes", BigNum.from_float(cubes_short))
		var paid := GameState.spend_all(cost)
		if paid:
			HubPlan.wake(planet, site)
		out.append({"n": n, "name": HubPlan.hub_name(planet, site), "parts": p, "per": per, "acts": acts, "paid": paid})
	return out
