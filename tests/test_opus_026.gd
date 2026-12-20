extends GutTest
## O026: upgrades measured by minutes saved over the current world plus two
## return trips; dominated purchases; runaway compounding.
## Report: docs/opus/O026.md. Tables: tools/opus/o026/horizon.py over the
## [o026] lines this file prints (sweep behind O026_SWEEP=1).
##
## Fixture-free: every number comes from the real tables and price functions on
## the loaded build (Economy, Hub, BotFabricator, TrashBin, CrewRate). The
## Lumi probe is F016's (86ace53), vendored into systems/opus/o026/.

const Ledger := preload("res://systems/opus/o026/upgrade_ledger.gd")
const Probe := preload("res://systems/opus/o026/lumi_probe.gd")
const Frontier := preload("res://systems/opus/o026/frontier.gd")

const START := {"baler": 1, "compartment_size": 1}


func _line(tag: String, d: Dictionary) -> void:
	print("[o026] ", JSON.stringify({"tag": tag}.merged(d)))


# --- prices are the bench's own -----------------------------------------------

func test_ladders_are_the_bench_prices() -> void:
	for id: String in Ledger.travel_ids():
		var l := Ledger.ladder(id)
		assert_eq(l.size(), Economy.upgrade_max(id), id)
		for lv: int in l.size():
			assert_eq(l[lv], Economy.upgrade_cost(id, lv).to_float(), "%s %d" % [id, lv + 1])
	var rows := {}
	for id: String in Ledger.travel_ids():
		rows[id] = Ledger.ladder_total(id)
	_line("travel", {"ids": rows, "total": Ledger.travel_total()})
	assert_false("detector_range" in Ledger.travel_ids(), "retired rows are not for sale")
	assert_true("compactor_pressure" in Ledger.travel_ids())
	assert_false("belt_speed" in Ledger.travel_ids(), "yard machine upgrades stay on their world")


# --- compounding: the trade route against fixed tool prices -----------------

func test_trade_formula_matches_the_game_with_no_far_hub() -> void:
	assert_almost_eq(Ledger.trade_mult(0), Hub.trade_mult(), 0.000001, "no scene: far_restored() = 0")
	assert_almost_eq(Ledger.trade_mult(0), 1.0 / 3.2, 0.000001, "Verdance opens at 1/pace")


func test_far_hubs_outgrow_their_own_income_but_not_tool_prices() -> void:
	var curve := Ledger.trade_curve(19, 100.0)
	for r: Dictionary in curve:
		_line("trade", r)
	# Each far hub's price grows x4 while what it multiplies grows x3.5, so the
	# minutes to save for the next hub creep up (never down): no runaway there.
	for n: int in range(1, 19):
		if n == 4 or n == 5:
			continue  # the cost_override step
		assert_gt(float(curve[n]["minutes"]), float(curve[n - 1]["minutes"]), "hub %d" % n)
	# Portable tools have one fixed price everywhere, so their price in minutes
	# falls x3.5 per woken hub of the world Lumi pays on.
	var m0 := Ledger.travel_minutes(100.0, 0)
	var m9 := Ledger.travel_minutes(100.0, 9)
	_line("travel_minutes", {"rate": 100.0, "by_n": range(0, 20).map(func(n: int) -> float: return Ledger.travel_minutes(100.0, n))})
	assert_almost_eq(m0 / m9, pow(3.5, 9), m0 / m9 * 0.001)


# --- crews: Bot Bay hire, Fabricator robot, Pick-up level ---------------------

func test_bay_hires_against_the_fabricator_and_the_pickup_upgrade() -> void:
	for pid: String in ["verdance", "tidewell"]:
		var fab := Ledger.fab_cost("scoopie", pid)
		_line("fab", {"planet": pid, "scoopie": fab, "haulbug": Ledger.fab_cost("haulbug", pid)})
	assert_eq(Ledger.fab_cost("scoopie", "verdance"), 150.0, "Verdance line: cost_mult 1.0, no growth")
	assert_eq(Ledger.fab_cost("scoopie", "tidewell"), 53.0, "other worlds: cost_mult 0.35, rounded up")
	assert_eq(Ledger.bay_cost("scoopie", 0), 150.0)
	assert_eq(Ledger.bay_cost("scoopie", 1), 203.0)
	# From the second hand hire on, a Bay Scoopie costs more than a Fabricator one for the same robot.
	for hand: int in range(1, 30):
		assert_gt(Ledger.bay_cost("scoopie", hand), Ledger.fab_cost("scoopie", "verdance"))
	# Fleet sizes against the Pick-up upgrade (bot_scoopie_scoop_rate).
	for n: int in [3, 6, 12, 24, 48]:
		var lv := {}
		for step: int in 15:
			var rows := Ledger.crew_offers("scoopie", n, 1, lv, n, "verdance")
			_line("crew", {"n": n, "pickup_level": int(lv.get("bot_scoopie_scoop_rate", 0)), "rows": rows})
			lv["bot_scoopie_scoop_rate"] = int(lv.get("bot_scoopie_scoop_rate", 0)) + 1
	assert_true(true)


func test_unit_rate_reads_the_pickup_upgrade_and_the_tier() -> void:
	var r0 := CrewRate.unit_rate("scoopie", 0, {})
	assert_almost_eq(CrewRate.unit_rate("scoopie", 0, {"bot_scoopie_scoop_rate": 2}), r0 * 1.3, 0.0001)
	assert_almost_eq(CrewRate.unit_rate("scoopie", 3, {}), r0 * 4.0, 0.0001, "Mk IV x4")


# --- ceilings: every multiplier is bounded -----------------------------------

func test_every_stat_source_is_bounded() -> void:
	for id: String in Economy.upgrade_order:
		assert_gt(Economy.upgrade_max(id), 0, "%s has a max level" % id)
	for s: String in ["cube_value_mult", "scoop_rate", "capacity", "move_speed", "scoopie.scoop_rate", "scoopie.efficiency"]:
		var c := Ledger.ceiling(s)
		_line("ceiling", {"stat": s, "upgrades": c["upgrades"], "research": c["research"], "heirlooms": c["heirlooms"], "product": c["product"]})
		assert_true(is_finite(float(c["product"])))
	var bins := TrashBin.levels()
	_line("bin", {"levels": bins.map(func(l: Dictionary) -> Array: return [l.get("cost", {}).get("cubes", 0), l.get("value_mult", 1.0)])})


# --- the Lumi path, with sales and the clean-block reward kept apart ----------

func test_sweep() -> void:
	if OS.get_environment("O026_SWEEP") == "":
		pending("set O026_SWEEP=1 (tools/opus/o026/sweep.sh)")
		return
	var boost := float(Economy.read_json("res://data/patch.json")["move"]["boost_mult"])
	var scenarios := {
		"lanes_boost_60m": {"haul_m": 60.0, "haul_speed": boost},
		"nearest_boost_60m": {"haul_m": 60.0, "haul_speed": boost, "policy": "nearest"},
	}
	var only := OS.get_environment("O026_SCENARIO")
	var steps := int(OS.get_environment("O026_STEPS")) if OS.get_environment("O026_STEPS") != "" else 30
	var probe := Probe.new()
	probe.open()
	for name: String in scenarios:
		if only != "" and name != only:
			continue
		var f := Frontier.new(probe, scenarios[name])
		for e: Dictionary in f.greedy(START, steps):
			var base := f.measure(e["levels"])
			var offers: Array = []
			for r: Dictionary in e["offers"]:
				var nxt: Dictionary = (e["levels"] as Dictionary).duplicate()
				nxt[r["id"]] = int(r["level"])
				var m := f.measure(nxt)
				offers.append({"id": r["id"], "level": r["level"], "cost": r["cost"], "sales": m["sales"], "bonus": m["bonus"],
					"time_s": m["time_s"], "hexes": m["hexes"], "volume": m["volume"], "outside": ",".join(r["outside"])})
			_line("step", {"scenario": name, "step": e["step"], "levels": e["levels"], "pick": e["pick"], "pick_level": e["pick_level"],
				"sales": base["sales"], "bonus": base["bonus"], "time_s": base["time_s"], "hexes": base["hexes"],
				"volume": base["volume"], "per_min": base["per_min"], "offers": offers})
	probe.close()
	assert_true(true)


# --- Bot Bay price after a Fabricator line, by planet ---------------------------

class _Globe extends RefCounted:
	var spec := {}

class _Orbit extends RefCounted:
	var globe := _Globe.new()

class _World extends Node:
	var orbit := _Orbit.new()

class _Fleet extends Fleet:
	var owned := 0
	func count(_type_id: String) -> int:
		return owned


func _fleet_on(pid: String, owned: int) -> _Fleet:
	var w := _World.new()
	w.orbit.globe.spec = {"id": pid}
	var f := _Fleet.new()
	f.world = w
	f.owned = owned
	autofree(w)
	autofree(f)
	return f


## robots/fleet.gd _priced_count leaves the Fabricator's own robots out of the
## Bot Bay price on Verdance only. On Tidewell, Rime and Anvil every robot the
## line has made raises the next hand hire by x1.35. Reproduces the asymmetry
## (state: current behaviour; the proposed diff in docs/opus/O026.md flips the
## second assertion).
func test_bay_price_after_forty_line_robots() -> void:
	var saved: Variant = GameState.flags.get("fabricator")
	for pid: String in ["verdance", "tidewell"]:
		GameState.flags["fabricator"] = {pid: {"built": true, "made": {"scoopie": 40}}}
		var price := _fleet_on(pid, 40).build_cost("scoopie").to_float()
		_line("bay_after_line", {"planet": pid, "owned": 40, "made_by_line": 40, "bay_price": price})
		if pid == "verdance":
			assert_eq(price, 150.0, "Verdance: line robots do not raise the hand price")
		else:
			assert_eq(price, Ledger.bay_cost("scoopie", 40), "Tidewell: 40 line robots make the next hand Scoopie cost 150 x 1.35^40")
	if saved == null:
		GameState.flags.erase("fabricator")
	else:
		GameState.flags["fabricator"] = saved
