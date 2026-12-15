extends RefCounted
## F062: what a personal upgrade really costs to reach, and what it gives, before the Wend bridge.
##
## Reads only live tables through the game's own functions (Economy, Glim, Research,
## BenchTiers, data/hub.json). Nothing is bought and nothing is written.
##
## The bench shows one price per row. The first level of a row can also need other rows,
## a base level, a research project or the research desk. `entry()` adds all of that up.

const BRIDGE_PARTS_KEY := "bridge"

## What each stat is for. "gather" = how fast trash goes into the chest, "capacity" = how much
## is carried per trip, "scanner" = how far Lumi or Juno can find things.
const AXIS := {
	"scoop_rate": "gather", "pickup_count": "gather", "scoop_width": "gather", "scoop_reach": "gather",
	"magnet_radius": "gather", "lift_class": "gather",
	"capacity": "capacity", "carry_stack": "capacity",
	"detector_range": "scanner", "signal_finder": "scanner",
	"move_speed": "travel", "hover_water": "travel",
	"cube_value_mult": "value", "baler_unlocked": "value", "auto_compactor": "comfort",
}


## Lumi's own upgrades that exist on Verdance (the two climate tools belong to other planets).
static func personal_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in Economy.upgrade_order:
		var u: Dictionary = Economy.upgrade_defs[id]
		if str(u.get("tab", "patch")) == "patch" and not u.has("chart_levels"):
			out.append(id)
	return out


static func axis(id: String) -> String:
	return str(AXIS.get(str(Economy.upgrade_defs[id].get("stat", "")), "other"))


static func _add(into: Dictionary, cost: Dictionary) -> void:
	for k: String in cost:
		into[k] = float(into.get(k, 0.0)) + float(cost[k])


static func base_level_cost(level: int) -> Dictionary:
	var total := {}
	for row: Dictionary in Economy.read_json("res://data/hub.json").get("levels", []):
		if int(row.get("level", 0)) >= 2 and int(row.get("level", 0)) <= level:
			_add(total, row.get("cost", {}))
	return total


## Everything a fresh save still has to pay before `id` can reach `level`:
## {cubes, parts, steps: [text], base_level, research: [ids], desk: bool}.
## `owned` (id -> level) is what the player already has; a level already owned is never charged.
static func entry(id: String, level: int = 1, owned: Dictionary = {}) -> Dictionary:
	var plan := {"cubes": 0.0, "parts": 0.0, "steps": [], "base_level": 1, "research": [], "desk": false}
	var have: Dictionary = owned.duplicate()
	_need_upgrade(id, level, have, plan)
	var base_cost := base_level_cost(int(plan.base_level))
	if not base_cost.is_empty():
		_add(plan, base_cost)
		(plan.steps as Array).append("base level %d" % int(plan.base_level))
	if bool(plan.desk):
		_add(plan, BenchTiers.def(2).get("cost", {}))
		_add(plan, BenchTiers.def(3).get("cost", {}))
		(plan.steps as Array).append("Bot Bay and research desk")
	return plan


static func _need_upgrade(id: String, level: int, have: Dictionary, plan: Dictionary) -> void:
	var u: Dictionary = Economy.upgrade_defs[id]
	var req: Dictionary = u.get("requires", {})
	for rid: String in req:
		_need_upgrade(rid, int(req[rid]), have, plan)
	plan.base_level = maxi(int(plan.base_level), int(u.get("min_base_level", 0)))
	var research := str(u.get("requires_research", ""))
	if research != "":
		_need_research(research, plan)
	for lv: int in range(int(have.get(id, 0)), level):
		plan.cubes = float(plan.cubes) + Economy.upgrade_cost(id, lv).to_float()
		(plan.steps as Array).append("%s %d" % [id, lv + 1])
	have[id] = maxi(int(have.get(id, 0)), level)


static func _need_research(rid: String, plan: Dictionary) -> void:
	if rid in (plan.research as Array) or Research.has(rid):
		return
	for pre: Variant in Research.requires(rid):
		_need_research(str(pre), plan)
	(plan.research as Array).append(rid)
	plan.desk = true
	plan.cubes = float(plan.cubes) + Research.cost(rid).to_float()
	plan.base_level = maxi(int(plan.base_level), int(Research.def(rid).get("min_base_level", 0)))
	# The desk itself needs base level 2 (data/workbench.json tier 3).
	for c: Variant in BenchTiers.def(3).get("requires", []):
		if c is Array and str(c[0]) == "hub_level":
			plan.base_level = maxi(int(plan.base_level), int(c[1]))
	(plan.steps as Array).append("research " + rid)


## One row per level: {level, cost, value, gain_pct, cubes_per_pct}. Values come from
## Economy.stat with only this upgrade changed (the bench's own "Now / Next" numbers).
static func ladder(id: String, levels: int) -> Array:
	var out: Array = []
	var top := Economy.upgrade_max(id)
	for lv: int in range(0, levels if top < 0 else mini(levels, top)):
		var now := Economy.stat_with_upgrade_level(id, lv)
		var nxt := Economy.stat_with_upgrade_level(id, lv + 1)
		var cost := Economy.upgrade_cost(id, lv).to_float()
		var gain := (nxt - now) / now * 100.0 if now > 0.0 else 0.0
		out.append({"level": lv + 1, "cost": cost, "value": nxt, "gain_pct": gain,
			"cubes_per_pct": cost / gain if gain > 0.0 else INF})
	return out


## Juno's tracks, tier by tier, with what must be bought first: {id, tier, cubes, parts, values, needs}.
static func juno_rows() -> Array:
	var out: Array = []
	for t: Dictionary in Glim.tracks():
		var id := str(t.get("id", ""))
		var tiers: Array = t.get("tiers", [])
		for i: int in tiers.size():
			var cost: Dictionary = (tiers[i] as Dictionary).get("cost", {})
			out.append({"id": id, "tier": i + 1, "cubes": float(cost.get("cubes", 0.0)), "parts": float(cost.get("parts", 0.0)),
				"values": (t.get("values", []) as Array)[i + 1], "needs": t.get("requires", {})})
	return out


## Juno's cumulative price to reach `tier` of `id`, prerequisites included.
static func juno_entry(id: String, tier: int, have: Dictionary = {}) -> Dictionary:
	var plan := {"cubes": 0.0, "parts": 0.0}
	var owned := have.duplicate()
	_need_juno(id, tier, owned, plan)
	return plan


static func _need_juno(id: String, tier: int, owned: Dictionary, plan: Dictionary) -> void:
	var t := Glim.track(id)
	var req: Dictionary = t.get("requires", {})
	for k: String in req:
		_need_juno(k, int(req[k]), owned, plan)
	var tiers: Array = t.get("tiers", [])
	for i: int in range(int(owned.get(id, 0)), mini(tier, tiers.size())):
		_add(plan, (tiers[i] as Dictionary).get("cost", {}))
	owned[id] = maxi(int(owned.get(id, 0)), tier)


## The bridge's own price (Parts), from data/bellford.json.
static func bridge_cost() -> Dictionary:
	return (Economy.read_json("res://data/bellford.json").get("bridge", {}) as Dictionary).get("cost", {})


## Which first levels fit a budget once the bridge's Parts are set aside.
## Returns [{id, cubes, parts, fits, why}] in bench order.
static func before_bridge(cubes: float, parts: float) -> Array:
	var spare := parts - float(bridge_cost().get("parts", 0.0))
	var out: Array = []
	for id: String in personal_ids():
		var e := entry(id, 1)
		var why := ""
		if float(e.cubes) > cubes:
			why = "cubes"
		elif float(e.parts) > spare:
			why = "parts"
		out.append({"id": id, "cubes": float(e.cubes), "parts": float(e.parts), "fits": why == "", "why": why,
			"base_level": int(e.base_level), "research": e.research, "steps": e.steps})
	return out
