extends GutTest
## O002 · Legal early purchases that exhaust Verdance's local money before the
## first renewable income (the first Scoopie), and the cheapest recovery.
##
## Part A enumerates, from production data and readers, every one-time build and
## Lumi upgrade a fresh level-1 yard can legally buy before the first robot, and
## the worst-case drain of the Bot Bay kit that is meant to pay for Scoopie.
## Part B drives BenchLists._first_hire_budget (the production trade-off note)
## and shows which ready purchases strand the first hire without any warning.

class World extends Node:
	var objectives: Objectives
	var fleet: SphereFleet

var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary
var _planet: String


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate()
	_planet = PlanetCfg.current
	PlanetCfg.current = "verdance"
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	PlanetCfg.current = _planet


func _camp(id: String) -> Dictionary:
	return (Economy.read_json("res://data/camp.json")["builds"] as Dictionary).get(id, {})


## One-time camp builds whose own gates (data/camp.json read as Camp does) are
## open at yard level 1 with the bench repaired and no flags, plus the ones that
## open by play time alone (or_played_s).
func _early_builds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in HubBuilds.ids():
		var d := _camp(id)
		if d.is_empty() or d.has("requires_flag") or (d.get("cost", {}) as Dictionary).is_empty():
			continue
		var lvl := int(d.get("requires_level", 1))
		if lvl <= 1 or d.has("or_played_s"):
			out.append({"id": id, "cost": d["cost"], "after_s": float(d.get("or_played_s", 0.0)) if lvl > 1 else 0.0})
	return out


func _bill_and_kit() -> Array:
	var bay: Dictionary = (Economy.read_json("res://data/workbench.json")["tiers"] as Array)[1]
	var scoop: Dictionary = {}
	for b: Dictionary in Economy.read_json("res://data/robots.json")["types"]:
		if b["id"] == "scoopie":
			scoop = b
	return [{"cubes": float(scoop.cost), "parts": float(scoop.parts)}, bay.get("grants", {}), bay.get("cost", {})]


func test_a_enumerate_early_parts_sinks_against_the_bay_kit() -> void:
	var bk := _bill_and_kit()
	var bill: Dictionary = bk[0]
	var kit: Dictionary = bk[1]
	var parts_sink := 0.0
	var parts_sink_25m := 0.0
	var rows: Array[String] = []
	for e: Dictionary in _early_builds():
		var p := float((e.cost as Dictionary).get("parts", 0.0))
		if e.after_s > 0.0:
			parts_sink_25m += p
		else:
			parts_sink += p
		rows.append("%s %s%s" % [e.id, str(e.cost), " (after %d min played)" % roundi(e.after_s / 60.0) if e.after_s > 0.0 else ""])
	gut.p("[O002] Scoopie bill %s, Bay kit %s, Bay price %s" % [bill, kit, bk[2]])
	gut.p("[O002] early one-time builds: %s" % ", ".join(rows))
	gut.p("[O002] Parts sinks at level 1: %d now, +%d after 25 min; kit spare Parts %d" % [parts_sink, parts_sink_25m, float(kit.parts) - float(bill.parts)])
	assert_gte(float(kit.cubes), float(bill.cubes), "kit covers Scoopie's cubes")
	assert_gte(float(kit.parts), float(bill.parts), "kit covers Scoopie's Parts")
	# Every Lumi upgrade costs cubes only: Parts can only leave through builds.
	for id: String in Economy.upgrade_defs:
		var d: Dictionary = Economy.upgrade_defs[id]
		assert_false(d.has("parts") or d.has("base_parts"), id + " costs no Parts")
	assert_gt(parts_sink, float(kit.parts) - float(bill.parts), "reproduced: legal level-1 builds can take the kit's Parts below Scoopie's price")


func _robot_world(cubes: float, parts: float) -> World:
	Glim.set_found()
	Research.grant("salvage_logic")
	GameState.flags["bench_tier"] = 2
	GameState.stats = {"hexes_cleaned": 1, "cubes_cashed": 8}
	var w := World.new()
	add_child_autofree(w)
	w.fleet = autofree(SphereFleet.new())
	var chain: Array = Economy.read_json(Objectives.PATH)["objectives"]
	var o: Objectives = autofree(Objectives.new())
	o.world = w
	o.chain = chain.filter(func(d: Dictionary) -> bool: return d.id == "robot")
	o.revealed = true
	w.objectives = o
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.currencies["parts"] = BigNum.from_float(parts)
	return w


## The production note is computed from cubes alone. A ready row that costs only
## Parts, or Parts beyond the kit's spare, never gets the note, although buying
## it leaves Scoopie unaffordable.
func test_b_first_hire_note_ignores_parts() -> void:
	var bk := _bill_and_kit()
	var kit: Dictionary = bk[1]
	var w := _robot_world(float(kit.cubes), float(kit.parts))
	var bill: Dictionary = w.objectives.step_price(w.objectives.current())
	gut.p("[O002] robot step bill %s with wallet %s cubes %s Parts" % [bill, kit.cubes, kit.parts])
	assert_false(bill.is_empty())
	var note_key := "Scoopie"
	for e: Dictionary in _early_builds():
		var price: Dictionary = e.cost
		# Enough cubes for both the build and Scoopie: only the Parts decide.
		var cash := float(kit.cubes) + float(price.get("cubes", 0.0))
		GameState.currencies["cubes"] = BigNum.from_float(cash)
		GameState.currencies["parts"] = BigNum.from_float(float(kit.parts))
		var row := {"id": e.id, "state": "ready", "price": price, "desc": ""}
		BenchLists._first_hire_budget(w, [row])
		var cubes_left := cash - float(price.get("cubes", 0.0))
		var parts_left := float(kit.parts) - float(price.get("parts", 0.0))
		var strands := cubes_left < float(bill.get("cubes", 0.0)) or parts_left < float(bill.get("parts", 0.0))
		var warned := str(row.desc).contains(note_key)
		gut.p("[O002] %-10s strands=%s warned=%s (cubes left %d, Parts left %d)" % [e.id, strands, warned, cubes_left, parts_left])
		if strands and parts_left < float(bill.get("parts", 0.0)) and cubes_left >= float(bill.get("cubes", 0.0)):
			assert_false(warned, "reproduced: a Parts-only shortfall is not warned (%s)" % e.id)
	# And the builds tab never runs the check at all: BenchLists.builds does not call it.
	var src := FileAccess.get_file_as_string("res://ui/bench_lists.gd")
	var builds_fn := src.substr(src.find("static func builds("), src.find("static func builds_counter(") - src.find("static func builds("))
	assert_false(builds_fn.contains("_first_hire_budget"), "reproduced: the Build tab has no first-hire note")
