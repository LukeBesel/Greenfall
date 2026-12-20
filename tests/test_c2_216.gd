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

func test_c218_probe() -> void:
	var ctx := _ctx()
	for h: int in [1, 2, 3]:
		for p: Array in [["live", {}], ["age", {"age_m_per_min": 30.0}], ["oldest", {}], ["assign", {}], ["minimax", {"age_m_per_min": 30.0}]]:
			var w := Time.get_ticks_msec()
			var r: Dictionary = Cases.c218(ctx, 4, h, 1800.0, 218, p[0], p[1], 120.0, 12)
			r["wall_ms"] = Time.get_ticks_msec() - w
			gut.p("[c2] " + JSON.stringify(r))
	pass_test("probe")


func test_c219_probe() -> void:
	var a: int = HOME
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
	var bases := PackedInt32Array([a, b, c])
	var ctx := _ctx(bases)
	gut.p("[c2] " + JSON.stringify(Cases.overlap(ctx)))
	for cfg: Array in [["live", true, false], ["live", false, false], ["live", false, true], ["assign", true, false], ["assign", false, true]]:
		var r: Dictionary = Cases.c219(ctx, bases, 60, 219, cfg[0], {"cross_base": true}, 1, cfg[1], cfg[2])
		gut.p("[c2] " + JSON.stringify(r))
	pass_test("probe")


func test_c220_probe() -> void:
	var ctx := _ctx()
	var live: Dictionary = Cases.live_run(ctx, 6, 2, 1800.0, 220)
	(live.crew as Node).free()
	var pols: Array = [["live", {}], ["assign", {}], ["age", {"age_m_per_min": 30.0}], ["minimax", {"age_m_per_min": 30.0}], ["oldest", {}]]
	for r: Dictionary in Cases.c220(ctx, live.feed, 2, 1800.0, 220, pols):
		gut.p("[c2] " + JSON.stringify(r))
	for r: Dictionary in Cases.c220_exact(ctx, live.feed, 2, 8, 8, 220, pols):
		gut.p("[c2] " + JSON.stringify(r))
		assert_eq(int(r.below_optimum), 0, "no policy beats an exact optimum")
	pass_test("probe")
