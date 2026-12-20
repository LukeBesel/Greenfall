extends GutTest
## C216-C220 (docs/claude2/C216.md): crew logistics optimization. Production SphereCrew on the
## level-5 fixture grid (as tests/test_crew_scale.gd), driven as far records, with the lab's
## independent ledger. Simulated results: no earned play here.

const Lab := preload("res://tools/claude2/c216/logi_lab.gd")
const Cases := preload("res://tools/claude2/c216/logi_cases.gd")
const HOME := 100
const AWAY := 3000

var grid: SphereGrid
var _currency: Dictionary
var _stats: Dictionary
var _flags: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_currency = GameState.currencies
	_stats = GameState.stats
	_flags = GameState.flags
	_income = GameState._income_log
	_active = SphereCrew.active
	GameState.currencies = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _currency
	GameState.stats = _stats
	GameState.flags = _flags
	GameState._income_log = _income
	SphereCrew.active = _active


func _ctx(hubs: PackedInt32Array = PackedInt32Array([HOME, AWAY]), hub: int = HOME) -> Dictionary:
	return {"grid": grid, "cells": SphereCells.new(grid.cell_count()), "surface": Lab.flat_surface(grid),
		"world": {"hubs": hubs, "home": hubs[0], "rings": 8}, "hub": hub}


# --- C216 ----------------------------------------------------------------------------------------

func test_c216_network_holds_the_production_trace() -> void:
	var r: Dictionary = Cases.c216(_ctx(), 3, 2, 600.0, 216, 5.0)
	gut.p("[c2] " + JSON.stringify(r))
	assert_gt(int(r.bales), 40, "three cleaners press bales for ten minutes")
	assert_eq(int(r.unreachable_legs), 0)
	assert_eq(int(r.bad_arcs), 0, "arcs go forward in time and respect bale birth")
	assert_gt(int(r.trace_legs), 40)
	assert_eq(int(r.missing), 0, "every production drive is an arc of the network")
	assert_eq(int(r.faster), 0, "no production drive beats its arc: the network is a valid relaxation")
	assert_gt(float(r.exact) / float(r.trace_legs), 0.5, "most drives take exactly the arc's time")
	assert_almost_eq(float(r.model_m), float(r.odo_m), 0.02 * float(r.odo_m), "arc metres add up to the odometer")


# --- C217 ----------------------------------------------------------------------------------------

func test_c217_exact_solver_bounds_the_live_crew() -> void:
	var ctx := _ctx()
	var live: Dictionary = Cases.live_run(ctx, 6, 1, 600.0, 217)
	(live.crew as Node).free()
	for h: int in [1, 2]:
		var r: Dictionary = Cases.c217(ctx, live.feed, h, 8, 6, 217)
		var s: Dictionary = Cases.c217_summary(r)
		gut.p("[c2] " + JSON.stringify(s))
		assert_eq(int(s.undelivered), 0, "the live crew delivers every window")
		assert_eq(int(s.live_below_optimum), 0, "the exact optimum is never worse than the live crew")
		assert_lt(float(s.model_err_frac), 0.03, "the live schedule priced on the network equals its odometer within 3%")


# --- C218 ----------------------------------------------------------------------------------------

## Six seeds x drivers 1..3 x five dispatch policies, the same painted patch and cleaners.
## Prints one aggregate row per (drivers, policy). Asserts only what held on every seed.
func test_c218_starvation_by_policy() -> void:
	var ctx := _ctx()
	var pols: Array = [["live", {}], ["age", {"age_m_per_min": 30.0}], ["oldest", {}], ["assign", {}], ["minimax", {"age_m_per_min": 30.0}]]
	var agg := {}
	for sd: int in range(218, 224):
		for h: int in [1, 2, 3]:
			for p: Array in pols:
				var r: Dictionary = Cases.c218(ctx, 4, h, 1800.0, sd, p[0], p[1], 120.0, 12)
				assert_eq(int(r.stranded), 0, "every bale lies inside the base's haul reach (not O027's D1)")
				assert_eq(int(r.patch_dirty_left), 0, "the cleaners finish the painted patch")
				var k := "%d/%s" % [h, p[0]]
				if not agg.has(k):
					agg[k] = {"case": "c218agg", "h": h, "policy": p[0], "seeds": 0, "born": 0, "delivered": 0, "starved_600": 0, "worst": [], "wait_p95": [], "wait_med": [], "empty_m": 0.0, "loaded_m": 0.0}
				var a: Dictionary = agg[k]
				a.seeds += 1
				a.born += int(r.born)
				a.delivered += int(r.delivered)
				a.starved_600 += int(r.starved_600)
				a.empty_m += float(r.empty_m)
				a.loaded_m += float(r.loaded_m)
				(a.worst as Array).append(float(r.worst))
				(a.wait_p95 as Array).append(float(r.wait_p95))
				(a.wait_med as Array).append(float(r.wait_med))
	for k: String in agg:
		var a: Dictionary = agg[k]
		a.worst = Lab.summary(a.worst)
		a.wait_p95 = Lab.summary(a.wait_p95)
		a.wait_med = Lab.summary(a.wait_med)
		gut.p("[c2] " + JSON.stringify(a))
	# Two drivers against four cleaners is the regime where dispatch decides starvation.
	assert_gt(int(agg["2/live"].starved_600), 0, "production dispatch leaves bales lying over ten minutes")
	assert_lt(int(agg["2/minimax"].starved_600), int(agg["2/live"].starved_600), "matching with age credit starves fewer bales")
	assert_lt(float(agg["2/minimax"].worst.peak), float(agg["2/live"].worst.peak), "and its worst wait is shorter")
	assert_gt(float(agg["2/minimax"].delivered), 0.95 * float(agg["2/live"].delivered), "without delivering fewer bales")


# --- C219 ----------------------------------------------------------------------------------------

func _three_bases() -> PackedInt32Array:
	var ring: PackedInt32Array = grid.cells_around(HOME, 10)
	var b := -1
	var c := -1
	for x: int in ring:
		var d := grid.distance_m(x, HOME)
		if d > 150.0 and d < 170.0:
			if b < 0:
				b = x
			elif grid.distance_m(x, b) > 150.0 and grid.distance_m(x, b) < 175.0:
				c = x
				break
	return PackedInt32Array([HOME, b, c])


func test_c219_final_bale_between_bases() -> void:
	var bases := _three_bases()
	var ctx := _ctx(bases)
	var ov: Dictionary = Cases.overlap(ctx)
	gut.p("[c2] " + JSON.stringify(ov))
	var rows := {}
	for cfg: Array in [["live", true, false], ["live", false, false], ["live", false, true], ["assign", true, false], ["assign", false, true]]:
		var r: Dictionary = Cases.c219(ctx, bases, 60, 219, cfg[0], {"cross_base": true}, 1, cfg[1], cfg[2])
		gut.p("[c2] " + JSON.stringify(r))
		rows["%s/%s/%s" % cfg] = r
		assert_eq(int(r.done), 60, "the final bale is always delivered: no starvation, no deadlock")
		assert_lte(float(r.extra_round_trip_m.peak), 2.0 * float(ov.reach_m), "bound: the detour never exceeds one haul reach each way")
	var live: Dictionary = rows["live/true/false"]
	var tied: Dictionary = rows["live/false/true"]
	assert_lt(int(live.nearest_won), 30, "production: the nearest base wins under half the time")
	assert_eq(int(tied.first_in_roster_won), 60, "production: when every driver looks on the same tick, roster order decides")
	assert_eq(int(rows["assign/true/false"].nearest_won), 60, "matching across bases: the nearest driver always wins")
	assert_eq(int(rows["assign/false/true"].nearest_won), 60)


# --- C220 ----------------------------------------------------------------------------------------

func test_c220_policies_on_one_ledger() -> void:
	var ctx := _ctx()
	var live: Dictionary = Cases.live_run(ctx, 6, 2, 1800.0, 220)
	(live.crew as Node).free()
	var pols: Array = [["live", {}], ["assign", {}], ["age", {"age_m_per_min": 30.0}], ["minimax", {"age_m_per_min": 30.0}], ["oldest", {}]]
	var n := (live.feed as Array).size()
	assert_gt(n, 200)
	for r: Dictionary in Cases.c220(ctx, live.feed, 2, 1800.0, 220, pols):
		gut.p("[c2] " + JSON.stringify(r))
		assert_eq(int(r.born), n, "every policy is fed the identical ledger")
		assert_eq(int(r.delivered) + int(r.lying) + int(r.picked) - int(r.delivered), int(r.born), "no bale is lost or doubled: picked + lying = born")
	for r: Dictionary in Cases.c220_exact(ctx, live.feed, 2, 8, 8, 220, pols):
		gut.p("[c2] " + JSON.stringify(r))
		assert_eq(int(r.below_optimum), 0, "no policy beats an exact optimum")
		assert_eq(int(r.undelivered), 0)
