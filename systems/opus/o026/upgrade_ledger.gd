extends RefCounted
## O026. Price ladders and effect sizes of every purchase, read from the real
## tables and price functions on 6762a034, plus the multipliers that stack on a
## sale. Pure: reads Economy, Hub, BotFabricator, TrashBin, CrewRate and
## CradleMode data; never touches the wallet, the save or a scene.
##
## Real calls: Economy.upgrade_cost, Economy.stat / robot_stat with level maps,
## Economy.cost_at, Currencies.price_units, Hub.far_cfg / far_cost / trade_mult
## (at n = 0, where no scene exists), BotFabricator.robot_cost / settings,
## TrashBin.levels, CrewRate.unit_rate.
## Re-stated (instance methods that need a live fleet or scene; the formula is
## copied, cited and checked against the real call where possible):
##   Fleet.build_cost  = price_units(cost * cost_growth ^ owned)   robots/fleet.gd:183
##   Hub.trade_mult(n) = sell_growth ^ n / pace                    automation/hub.gd:149
##   Depot.sell_factor = (TrashBin.value_mult + hub.sell_mult) * trade_mult * frontier  automation/depot.gd:102


## Every level price of one upgrade (Economy.upgrade_cost), level 1..max.
static func ladder(id: String) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var mx := Economy.upgrade_max(id)
	for lv: int in (mx if mx >= 0 else 30):
		out.append(Economy.upgrade_cost(id, lv).to_float())
	return out


static func ladder_total(id: String) -> float:
	var t := 0.0
	for c: float in ladder(id):
		t += c
	return t


## Lumi's portable tools: travel with him to every world (CradleMode._keep_travel_upgrades).
static func travel_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in Economy.upgrade_order:
		var u: Dictionary = Economy.upgrade_defs[id]
		if u.get("travels", false) and not u.get("retired", false):
			out.append(id)
	return out


## Cubes to max every portable tool from nothing (the price is the same number on every planet).
static func travel_total() -> float:
	var t := 0.0
	for id: String in travel_ids():
		t += ladder_total(id)
	return t


# --- trade route (far hubs) ---------------------------------------------------

static func trade_mult(n: int) -> float:
	var c := Hub.far_cfg()
	return pow(float(c.get("sell_growth", 1.0)), float(n)) / maxf(0.05, float(c.get("pace", 1.0)))


## The real wake price of the n-th far hub (n already restored), in the planet's money.
static func far_cost(n: int) -> float:
	return float(Hub.far_cost(n).get("cubes", 0.0))


## One row per far hub: its price, the sale multiplier after it, and the minutes
## a sale-only income of `sale_rate` cubes/min (before the multiplier) needs to save for it.
static func trade_curve(n_max: int, sale_rate: float) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for n: int in n_max:
		var before := trade_mult(n)
		rows.append({"n": n, "cost": far_cost(n), "mult_before": before, "mult_after": trade_mult(n + 1),
			"minutes": far_cost(n) / maxf(sale_rate * before, 0.0001)})
	return rows


## Minutes of sale-only income at `sale_rate` (before multipliers) that buy every
## portable tool at a world with n far hubs woken and trash bin level `bin`.
static func travel_minutes(sale_rate: float, n: int, bin: int = 1, hub_sell: float = 0.0) -> float:
	return travel_total() / maxf(sale_rate * sell_factor(n, bin, hub_sell), 0.0001)


## Depot.sell_factor without a scene: (bin + base level bonus) x trade route. Frontier x1.
static func sell_factor(n: int, bin: int = 1, hub_sell: float = 0.0) -> float:
	var lv: Array = TrashBin.levels()
	var b := float((lv[clampi(bin - 1, 0, lv.size() - 1)] as Dictionary).get("value_mult", 1.0))
	return (b + hub_sell) * trade_mult(n)


# --- crews --------------------------------------------------------------------

## Bot Bay hand price of the (owned+1)-th robot of a type (robots/fleet.gd build_cost).
static func bay_cost(type_id: String, owned: int) -> float:
	var base := float(Economy.robots[type_id].get("cost", 100))
	var g := float(Economy.robot_cfg.get("cost_growth", 1.35))
	return Currencies.price_units(base * pow(g, owned))


static func fab_cost(type_id: String, pid: String) -> float:
	return float(BotFabricator.robot_cost(type_id, pid)["cubes"])


## Cleaning rate (junk units/s) of a fleet of n robots of one type at a tier and upgrade map.
static func fleet_rate(type_id: String, n: int, tier: int, levels: Dictionary) -> float:
	return float(n) * CrewRate.unit_rate(type_id, tier, levels)


## Cheapest way to add cleaning rate to a fleet of `n` Scoopies at `tier` with upgrade
## map `levels`: cubes per added junk unit/s for the next Pick-up level, the next Bay
## hire (`hand` hires so far) and the next Fabricator robot on planet `pid`.
static func crew_offers(type_id: String, n: int, tier: int, levels: Dictionary, hand: int, pid: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var base := fleet_rate(type_id, n, tier, levels)
	var one := CrewRate.unit_rate(type_id, tier, levels)
	var uid := "bot_%s_scoop_rate" % type_id
	if Economy.upgrade_defs.has(uid) and int(levels.get(uid, 0)) < Economy.upgrade_max(uid):
		var nxt := levels.duplicate()
		nxt[uid] = int(levels.get(uid, 0)) + 1
		var gain := fleet_rate(type_id, n, tier, nxt) - base
		var c := Economy.upgrade_cost(uid, int(levels.get(uid, 0))).to_float()
		rows.append({"id": uid, "cost": c, "gain": gain, "per_rate": c / gain})
	var bc := bay_cost(type_id, hand)
	rows.append({"id": "bay_hire", "cost": bc, "gain": one, "per_rate": bc / one})
	if pid != "":
		var fc := fab_cost(type_id, pid)
		rows.append({"id": "fabricator", "cost": fc, "gain": one, "per_rate": fc / one})
	return rows


# --- the stack on one sale ----------------------------------------------------

## Highest bounded multiplier each source can put on `stat_id` (data maxima), and their product.
## Sources: upgrades at max (Economy.stat with a max level map, research/designs/hubs off),
## the best research effects for the stat, heirlooms at max (data/cradle.json).
static func ceiling(stat_id: String) -> Dictionary:
	var maxed := {}
	for id: String in Economy.upgrade_order:
		if str(Economy.upgrade_defs[id].get("stat", "")) == stat_id and Economy.upgrade_max(id) > 0:
			maxed[id] = Economy.upgrade_max(id)
	var base := Economy.base_stat(stat_id)
	var up := 0.0
	if base != 0.0:
		up = _raw(stat_id, maxed) / base
	var research := 1.0
	var rd: Dictionary = Economy.read_json("res://data/research.json")
	for n: Dictionary in rd.get("nodes", []):
		for e: Dictionary in n.get("effects", []):
			if str(e.get("stat", "")) == stat_id and str(e.get("mode", "")) == "mul_pct":
				research *= 1.0 + float(e.get("amount", 0.0))
	var heir := 1.0
	for h: Dictionary in Economy.read_json("res://data/cradle.json").get("heirlooms", []):
		if str(h.get("stat", "")) == stat_id:
			heir *= 1.0 + float(h.get("per_level", 0.0)) * int(h.get("max", 0))
	return {"upgrades": up, "research": research, "heirlooms": heir, "product": up * research * heir, "levels": maxed}


## Economy.stat's own add/mul_pct fold, without the research/design/hub/cradle hooks.
static func _raw(stat_id: String, levels: Dictionary) -> float:
	var value := Economy.base_stat(stat_id)
	var mul := 1.0
	for id: String in levels:
		var u: Dictionary = Economy.upgrade_defs[id]
		if u["mode"] == "add":
			value += float(u["amount"]) * int(levels[id])
		else:
			mul *= 1.0 + float(u["amount"]) * int(levels[id])
	return value * mul
