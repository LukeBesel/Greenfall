extends GutTest
## F016: dominated Lumi upgrades. A probe plays one loadout on real junk
## with the real scoop zone, chest, press and bale value; the frontier
## compares every next level by bench price and added cubes a minute.
## Findings and tables: docs/fable/F016.md. Full sweep: tools/fable/f016/sweep.sh.

const Probe := preload("res://systems/fable/f016/lumi_probe.gd")
const Frontier := preload("res://systems/fable/f016/frontier.gd")

const START := {"baler": 1, "compartment_size": 1}
## The loadout the cheapest-payback path holds after eleven purchases.
const MID := {"baler": 1, "carry_stack": 1, "compactor_pressure": 1, "compartment_size": 3, "lift_strength": 2,
	"multi_lock": 1, "scoop_speed": 2, "tread_speed": 2}
## Trial curves of docs/fable/F016.md. Nothing in data/ uses them.
const TRIAL := {"laser_reach": {"base_cost": 40}, "multi_lock": {"growth": 1.8}, "carry_stack": {"base_cost": 100, "growth": 1.6}}

var _probe: Probe
var _boost: float


func before_each() -> void:
	_probe = Probe.new()
	_probe.open()
	_boost = float(Economy.read_json("res://data/patch.json")["move"]["boost_mult"])


func after_each() -> void:
	_probe.close()


func _line(tag: String, d: Dictionary) -> void:
	print("[f016] ", JSON.stringify({"tag": tag}.merged(d)))


func _row(rows: Array[Dictionary], id: String, level: int) -> Dictionary:
	for r: Dictionary in rows:
		if r["id"] == id and int(r["level"]) == level:
			return r
	return {}


# --- the probe is honest -------------------------------------------------------

func _save_text() -> String:
	var d := GameState.to_dict()
	d.erase("saved_unix")
	return JSON.stringify(d)


func test_the_probe_leaves_the_save_and_the_wallet_alone() -> void:
	_probe.close()
	var untouched := GameState.to_dict()
	GameState.add_currency("cubes", BigNum.from_float(321.0))
	GameState.upgrades["tread_speed"] = 2
	var before := _save_text()
	var p := Probe.new()
	p.open()
	var wallet := GameState.get_currency("cubes").to_float()
	var r := p.run(MID, {"cells": 1})
	assert_eq(GameState.get_currency("cubes").to_float(), wallet, "income is reported, never credited")
	assert_eq(GameState.level_of("lift_strength"), 0, "the loadout is a level map, not the save's upgrades")
	assert_gt(float(r["income"]), 0.0)
	p.close()
	assert_eq(_save_text(), before, "the loaded game comes back as it was")
	GameState.from_dict(untouched)
	_probe.open()


func test_the_probe_credits_no_currency_in_its_source() -> void:
	for path: String in ["res://systems/fable/f016/lumi_probe.gd", "res://systems/fable/f016/frontier.gd"]:
		var src := FileAccess.get_file_as_string(path)
		for call: String in ["add_currency", "GameState.spend", "buy_upgrade", "GameState.upgrades["]:
			assert_false(call in src, "%s must not call %s" % [path, call])


func test_the_same_loadout_gives_the_same_report() -> void:
	var a := _probe.run(MID, {"cells": 1})
	var b := _probe.run(MID, {"cells": 1})
	assert_eq(JSON.stringify(a), JSON.stringify(b))
	var other := Probe.new()
	other.grid = _probe.grid
	other.world_seed = 9001
	other.terrain = SphereTerrain.new(_probe.grid, 9001)
	assert_ne(JSON.stringify(other.run(MID, {"cells": 1})), JSON.stringify(a), "another seed is another workload")


func test_volume_time_and_sales_add_up() -> void:
	for levels: Dictionary in [START, MID]:
		for policy: String in ["lanes", "nearest"]:
			var r := _probe.run(levels, {"cells": 2, "policy": policy})
			var left := 0.0
			for v: float in r["left_by_size"]:
				left += v
			var taken := 0.0
			for kind: String in r["materials"]:
				taken += float(r["materials"][kind])
			assert_almost_eq(taken, float(r["volume"]), 0.01, "every bite is booked to a material")
			# A block that reaches 95% sweeps its crumbs away, so a clean
			# block may hold up to 5% that was neither taken nor left.
			assert_lte(float(r["volume"]) + left, float(r["total"]) + 0.5)
			assert_gte(float(r["volume"]) + left, float(r["total"]) * 0.95 - 0.5, "no junk vanished beyond the 95% rule")
			assert_almost_eq(float(r["time_s"]), float(r["scoop_s"]) + float(r["seek_s"]) + float(r["press_s"]) + float(r["haul_s"]), 0.001)
			assert_almost_eq(float(r["income"]), float(r["sales"]) + float(r["bonus"]), 0.001)
			assert_almost_eq(float(r["scoop_s"]), int(r["pulses"]) / Economy.stat("scoop_rate", levels), 0.01, "one scoop period per pulse")
			assert_eq(int(r["penalized"]), 0, "a hand press on the cue never overfills")
			assert_gte(int(r["perfect"]), int(r["bales"]) - 1, "every bale but the last part load is Perfect")


func test_prices_are_the_bench_rows_own() -> void:
	var saved := GameState.upgrades.duplicate()
	for levels: Dictionary in [START, MID]:
		GameState.upgrades = levels.duplicate()
		var f := Frontier.new(_probe, {"cells": 1})
		for r: Dictionary in f.offers(levels):
			if int(r["span"]) != 1:
				continue
			var row := BenchLists._upgrade_item(str(r["id"]), "lumi")
			assert_eq(float(r["cost"]), float(row["price"]["cubes"]), "%s %d costs what the bench charges" % [r["id"], int(r["level"])])
			assert_eq(int(row["lv"]) + 1, int(r["level"]))
	GameState.upgrades = saved


func test_offers_follow_the_bench_locks() -> void:
	var f := Frontier.new(_probe, {"cells": 1})
	var ids: Array = f.offers({"compartment_size": 1}).map(func(r: Dictionary) -> String: return r["id"])
	assert_does_not_have(ids, "carry_stack", "Carry Stack waits for the Baler")
	assert_does_not_have(ids, "laser_reach", "Scoop Reach waits for Scoop Speed 1")
	assert_does_not_have(ids, "magnet_arm")
	ids = f.offers(MID.merged({"scoop_width": 3})).map(func(r: Dictionary) -> String: return r["id"])
	assert_has(ids, "magnet_arm", "Scoop Width 3 and Lift 2 open the Magnet Arm")
	assert_has(_row(f.offers(MID.merged({"scoop_width": 3})), "magnet_arm", 1)["outside"], "base level 2")
	var maxed := MID.merged({"multi_lock": 4}, true)
	ids = f.offers(maxed).map(func(r: Dictionary) -> String: return r["id"])
	assert_does_not_have(ids, "multi_lock", "a maxed upgrade is no offer")


func test_dominance_is_pareto_over_price_and_gain() -> void:
	var rows: Array[Dictionary] = [
		{"id": "a", "level": 1, "cost": 10.0, "gain": 5.0, "payback_min": 2.0},
		{"id": "b", "level": 1, "cost": 20.0, "gain": 4.0, "payback_min": 5.0},
		{"id": "c", "level": 1, "cost": 30.0, "gain": 9.0, "payback_min": 3.3},
		{"id": "d", "level": 1, "cost": 5.0, "gain": 0.0, "payback_min": INF},
		{"id": "e", "level": 1, "cost": 10.0, "gain": 5.0, "payback_min": 2.0},
	]
	Frontier.mark_dominated(rows)
	assert_eq(rows[0]["dominated_by"], "", "the cheapest gain stands")
	assert_eq(rows[1]["dominated_by"], "a 1", "dearer and weaker")
	assert_eq(rows[2]["dominated_by"], "", "dearer but stronger stays on the frontier")
	assert_eq(rows[3]["dominated_by"], "not buying")
	assert_eq(rows[4]["dominated_by"], "", "a tie dominates nobody")
	assert_eq(Frontier.frontier(rows).map(func(r: Dictionary) -> String: return r["id"]), ["a", "e", "c"])
	assert_almost_eq(Frontier.fair_cost(rows[1], rows), 4.0 * 2.0, 0.001, "the frontier's median payback prices the gain")


# --- findings (docs/fable/F016.md) --------------------------------------------

func test_only_lift_two_cleans_a_block_outside_the_yard() -> void:
	var opt := {"cells": 2, "haul_speed": _boost}
	var none := _probe.run(MID.merged({"lift_strength": 0}, true), opt)
	var one := _probe.run(MID.merged({"lift_strength": 1}, true), opt)
	var two := _probe.run(MID, opt)
	assert_eq(int(none["hexes"]), 0)
	assert_eq(int(one["hexes"]), 0, "Lift 1 reaches new pieces but leaves every block unfinished")
	assert_gt(float(one["by_size"][Pace.SIZE_MEDIUM]), 0.0)
	assert_eq(float(one["by_size"][Pace.SIZE_LARGE]), 0.0)
	assert_eq(int(two["hexes"]), 2, "Lift 2 finishes both")
	assert_gt(float(two["bonus"]), 0.0)
	assert_gt(float(two["per_min"]), float(one["per_min"]) * 1.2, "the clean-block reward makes Lift 2 the largest single step")
	var yard := opt.merged({"small_only": true, "haul_m": 20.0})
	var yard_none := _probe.run(START, yard)
	assert_eq(int(yard_none["hexes"]), 2, "the starter yard comes clean without Lift")
	assert_almost_eq(float(_probe.run(START.merged({"lift_strength": 2}), yard)["per_min"]), float(yard_none["per_min"]), 0.001,
		"Lift adds nothing while Lumi works the starter yard")


func test_auto_bale_trades_the_perfect_bonus_for_no_time() -> void:
	var levels := MID.merged({"compartment_size": 6}, true)
	var opt := {"cells": 2, "haul_speed": _boost}
	var hand := _probe.run(levels, opt)
	var auto := _probe.run(levels.merged({"auto_compactor": 1}), opt)
	assert_eq(int(auto["perfect"]), 0, "a full chest is past the Perfect band")
	assert_eq(int(auto["penalized"]), 0, "and inside the overfill grace")
	assert_lt(float(auto["per_min"]), float(hand["per_min"]) * 0.85, "a careful hand presser earns more a minute")
	assert_gt(float(auto["per_min"]), float(hand["per_min"]) * 0.6)


func test_no_level_lowers_income_except_auto_bale() -> void:
	for policy: String in ["lanes", "nearest"]:
		var f := Frontier.new(_probe, {"cells": 2, "haul_speed": _boost, "policy": policy})
		var base := float(f.measure(MID)["per_min"])
		for r: Dictionary in f.offers(MID.merged({"scoop_width": 3, "compartment_size": 6}, true)):
			if r["id"] == "auto_compactor":
				continue
			var from := float(f.measure(MID.merged({"scoop_width": 3, "compartment_size": 6}, true))["per_min"])
			assert_gt(float(r["gain"]), -0.02 * from, "%s %d must not cost income (%s)" % [r["id"], int(r["level"]), policy])
		assert_gt(base, 0.0)


func test_scoop_reach_is_dominated_at_its_price_and_fair_on_the_trial_curve() -> void:
	var opt := {"haul_speed": _boost}
	var shipped := Frontier.new(_probe, opt)
	var row := _row(shipped.offers(MID), "laser_reach", 1)
	assert_eq(float(row["cost"]), 180.0, "the shipped price this finding was measured at (re-measure if it changed)")
	assert_ne(str(row["dominated_by"]), "", "another offer costs less and adds more")
	assert_gt(float(row["payback_min"]), 35.0, "it does not pay back inside one base's share of the 210 minute target")
	assert_gt(float(row["cost"]), 3.0 * Frontier.fair_cost(row, shipped.offers(MID)))
	var trial := Frontier.new(_probe, opt)
	trial.trial_prices = TRIAL
	var fixed := _row(trial.offers(MID), "laser_reach", 1)
	assert_eq(float(fixed["cost"]), 40.0)
	assert_almost_eq(float(fixed["gain"]), float(row["gain"]), 0.0001, "a trial price changes no stat")
	assert_lt(float(fixed["payback_min"]), 35.0)
	_line("reach", {"shipped": row, "trial": fixed})


# --- the sweep (tools/fable/f016/sweep.sh) --------------------------------------

func test_sweep() -> void:
	if OS.get_environment("F016_SWEEP") == "":
		pending("set F016_SWEEP=1 (tools/fable/f016/sweep.sh)")
		return
	var scenarios := {
		"lanes_boost_60m": {"haul_m": 60.0, "haul_speed": _boost},
		"nearest_boost_60m": {"haul_m": 60.0, "haul_speed": _boost, "policy": "nearest"},
		"lanes_walk_60m": {"haul_m": 60.0, "haul_speed": 1.0},
		"lanes_boost_150m": {"haul_m": 150.0, "haul_speed": _boost},
		"lanes_boost_yard": {"haul_m": 20.0, "haul_speed": _boost, "small_only": true},
		"trial_lanes_boost_60m": {"haul_m": 60.0, "haul_speed": _boost},
		"trial_lanes_walk_60m": {"haul_m": 60.0, "haul_speed": 1.0},
		"seed9001_lanes_boost_60m": {"haul_m": 60.0, "haul_speed": _boost},
	}
	var steps := int(OS.get_environment("F016_STEPS")) if OS.get_environment("F016_STEPS") != "" else 30
	for name: String in scenarios:
		if name.begins_with("seed9001"):
			_probe.close()
			_probe.open(9001)
		var f := Frontier.new(_probe, scenarios[name])
		if name.begins_with("trial"):
			f.trial_prices = TRIAL
		for e: Dictionary in f.greedy(START, steps):
			var rows: Array = []
			for r: Dictionary in e["offers"]:
				rows.append([r["id"], r["level"], r["cost"], snappedf(r["gain"], 0.01),
					snappedf(r["payback_min"], 0.1) if is_finite(r["payback_min"]) else -1.0, r["dominated_by"],
					snappedf(Frontier.fair_cost(r, e["offers"]), 1.0), ",".join(r["outside"]),
					snappedf(r["time_saved_s"], 1.0), snappedf(r["volume_gain"], 1.0), r["hexes_gain"]])
			_line("step", {"scenario": name, "step": e["step"], "loadout": Probe.key(e["levels"]),
				"per_min": snappedf(e["per_min"], 0.01), "spent": e["spent"], "pick": e["pick"], "pick_level": e["pick_level"], "offers": rows})
		_line("runs", {"scenario": name, "runs": f.runs})
	assert_true(true)
