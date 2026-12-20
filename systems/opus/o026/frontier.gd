extends RefCounted
## Vendored unchanged from fable/verdance-F016-96cf7d7 (86ace53, systems/fable/f016/) for O026;
## only the preload path differs. Re-run on 6762a034 gives F016's published path bit for bit.
## F016. Compares the next level of every hand-work upgrade from one
## loadout: its real bench price against what the probe says it adds per
## minute, the minutes of hand work until it has paid for itself, and which
## offers are dominated (another offer costs no more and adds no less).
## greedy() walks the cheapest-payback path to show which levels are never
## the best buy before a horizon.

const Probe := preload("res://systems/opus/o026/lumi_probe.gd")

var probe: Probe
var scenario: Dictionary = {}
## Trial prices, id -> {base_cost, growth, first_cost}. Only this object
## reads them: nothing in data/ or the bench changes.
var trial_prices: Dictionary = {}
var runs := 0

var _cache: Dictionary = {}


func _init(p_probe: Probe, p_scenario: Dictionary = {}) -> void:
	probe = p_probe
	scenario = p_scenario


func measure(levels: Dictionary) -> Dictionary:
	var k := Probe.key(levels)
	if not _cache.has(k):
		_cache[k] = probe.run(levels, scenario)
		runs += 1
	return _cache[k]


## What keeps the bench from selling the next level at this loadout, read
## from data/upgrades.json as Economy.is_unlocked does: other upgrades'
## levels (checked against `levels`), then the gates this probe cannot
## earn (a base level, a research plan), which are reported, not enforced.
static func gates(id: String, levels: Dictionary) -> Dictionary:
	var u: Dictionary = Economy.upgrade_defs[id]
	var missing := PackedStringArray()
	for need: String in u.get("requires", {}):
		if int(levels.get(need, 0)) < int(u["requires"][need]):
			missing.append("%s %d" % [need, int(u["requires"][need])])
	var outside := PackedStringArray()
	if u.has("min_base_level"):
		outside.append("base level %d" % int(u["min_base_level"]))
	if u.has("requires_research"):
		outside.append("research %s" % str(u["requires_research"]))
	return {"missing": missing, "outside": outside}


## The bench's own price for buying level `lv + 1` (Economy.upgrade_cost:
## first_cost, growth and whole-cube rounding), or a trial curve run
## through the same formula and rounding.
func price(id: String, lv: int) -> float:
	if not trial_prices.has(id):
		return Economy.upgrade_cost(id, lv).to_float()
	var u: Dictionary = Economy.upgrade_defs[id]
	var t: Dictionary = trial_prices[id]
	var first: Variant = t.get("first_cost", u.get("first_cost"))
	if lv == 0 and first != null:
		return Currencies.price_units(float(first))
	return Currencies.price_units(Economy.cost_at(float(t.get("base_cost", u["base_cost"])), float(t.get("growth", u["growth"])), lv).to_float())


## One row per upgrade whose next level exists. Prices are the bench's own
## (Economy.upgrade_cost: first_cost, growth and whole-cube rounding).
func offers(levels: Dictionary) -> Array[Dictionary]:
	var base := measure(levels)
	var rows: Array[Dictionary] = []
	for id: String in Probe.RATE_UPGRADES:
		var lv := int(levels.get(id, 0))
		var mx := int(Economy.upgrade_defs[id].get("max_level", -1))
		if mx >= 0 and lv >= mx:
			continue
		var g := gates(id, levels)
		if not (g["missing"] as PackedStringArray).is_empty():
			continue
		# Lift Strength pays in two steps: level 1 reaches new pieces, only
		# level 2 lets a block outside the yard come clean. Offer both
		# levels as one purchase too, so a one-step search can see it.
		var spans: Array[int] = [1]
		if id == "lift_strength" and lv == 0 and mx >= 2:
			spans.append(2)
		for span: int in spans:
			var next := levels.duplicate()
			next[id] = lv + span
			var m := measure(next)
			var cost := 0.0
			for i: int in span:
				cost += price(id, lv + i)
			var gain := float(m["per_min"]) - float(base["per_min"])
			rows.append({
				"id": id, "level": lv + span, "span": span, "cost": cost, "gain": gain,
				"payback_min": cost / gain if gain > 0.0001 else INF,
				"time_saved_s": float(base["time_s"]) - float(m["time_s"]),
				"volume_gain": float(m["volume"]) - float(base["volume"]),
				"hexes_gain": int(m["hexes"]) - int(base["hexes"]),
				"kinds_gain": int(m["kinds"]) - int(base["kinds"]),
				"outside": g["outside"], "dominated_by": "",
			})
	mark_dominated(rows)
	return rows


## Pareto over (price, added cubes a minute). A row is dominated when
## another costs no more and adds no less, one of the two strictly. A row
## that adds nothing is dominated by keeping the cubes.
static func mark_dominated(rows: Array[Dictionary]) -> void:
	for a: Dictionary in rows:
		a["dominated_by"] = ""
		if float(a["gain"]) <= 0.0001:
			a["dominated_by"] = "not buying"
			continue
		for b: Dictionary in rows:
			if a == b or float(b["gain"]) <= 0.0001:
				continue
			var no_dearer := float(b["cost"]) <= float(a["cost"])
			var no_weaker := float(b["gain"]) >= float(a["gain"])
			if no_dearer and no_weaker and (float(b["cost"]) < float(a["cost"]) or float(b["gain"]) > float(a["gain"])):
				a["dominated_by"] = "%s %d" % [b["id"], int(b["level"])]
				break


static func frontier(rows: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = rows.filter(func(r: Dictionary) -> bool: return str(r["dominated_by"]) == "")
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["cost"]) < float(b["cost"]))
	return out


## The price at which a row would pay back as fast as the frontier's median
## offer does at this loadout. Above it the level is a worse buy than half
## of what the bench shows beside it.
static func fair_cost(row: Dictionary, rows: Array[Dictionary]) -> float:
	var paybacks: Array[float] = []
	for r: Dictionary in frontier(rows):
		paybacks.append(float(r["payback_min"]))
	if paybacks.is_empty() or float(row["gain"]) <= 0.0001:
		return 0.0
	paybacks.sort()
	return float(row["gain"]) * paybacks[paybacks.size() / 2]


## Buys the fastest payback again and again. Returns one entry per step:
## the loadout's rate, every offer, and the pick. Stops when nothing pays
## back inside stop_payback_min or after `steps`.
func greedy(start: Dictionary, steps: int, stop_payback_min: float = INF, allow_outside: bool = true) -> Array[Dictionary]:
	var levels := start.duplicate()
	var path: Array[Dictionary] = []
	var spent := 0.0
	for step: int in steps:
		var rows := offers(levels)
		var pick := {}
		for r: Dictionary in rows:
			if not allow_outside and not (r["outside"] as PackedStringArray).is_empty():
				continue
			if pick.is_empty() or float(r["payback_min"]) < float(pick["payback_min"]):
				pick = r
		var base := measure(levels)
		var entry := {"step": step, "levels": levels.duplicate(), "per_min": base["per_min"], "spent": spent,
			"offers": rows, "pick": pick.get("id", ""), "pick_level": pick.get("level", 0)}
		path.append(entry)
		if pick.is_empty() or float(pick["payback_min"]) > stop_payback_min:
			entry["pick"] = ""
			break
		levels[pick["id"]] = int(pick["level"])
		spent += float(pick["cost"])
	return path
