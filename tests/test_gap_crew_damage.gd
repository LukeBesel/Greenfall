extends GutTest
## A robot with a number no script can use, from an older save (JSON writes NaN as null), costs that number
## and not the robots after it.

const HOME := 100

var _grid: SphereGrid
var _crew: SphereCrew
var _keep: Array


func before_each() -> void:
	_keep = [GameState.currencies, GameState.stats, GameState.flags, GameState._income_log, SphereCrew.active]
	GameState.currencies = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []
	_grid = SphereGrid.for_freq(24, GlobeSpec.HEX_M)
	var surface := SphereSurface.new(_grid.radius_m)
	_crew = SphereCrew.new()
	_crew.visuals = false
	add_child_autofree(_crew)
	_crew.setup(_grid, SphereCells.new(_grid.cell_count()), null, surface, SphereSwarm.new(surface))
	_crew.hub_cell = HOME
	_crew.depot_cell = HOME
	_crew.hubs = PackedInt32Array([HOME])


func after_each() -> void:
	GameState.currencies = _keep[0]
	GameState.stats = _keep[1]
	GameState.flags = _keep[2]
	GameState._income_log = _keep[3]
	SphereCrew.active = _keep[4]


func test_one_bad_number_does_not_cost_the_robots_after_it() -> void:
	for i: int in 3:
		_crew.spawn("scoopie", 0, HOME, HOME, "Bot %d" % i)
	_crew.bales.append({"id": 1, "cell": HOME, "dir": _grid.centers[HOME], "value": 12.0, "units": 3.0, "claimed": ""})
	var d: Dictionary = SaveManager.migrate({"version": GameState.SAVE_VERSION, "orbit": {"robots": JSON.parse_string(JSON.stringify(_crew.to_dict()))}})
	var saved: Dictionary = d["orbit"]["robots"]
	saved["robots"][1]["hopper"] = null
	saved["robots"][1]["heading"] = [null, 0.0, 1.0]
	saved["robots"][1]["dir"] = [null, null, null]
	saved["robots"][1]["log"] = {"cells": null}
	saved["bales"].append({"cell": HOME, "dir": [0.0, 1.0, 0.0], "value": null})
	d = SaveManager.migrate(d)
	_crew.from_dict(d["orbit"]["robots"])
	assert_eq(_crew.units.map(func(u: Dictionary) -> String: return u["name"]), ["Bot 0", "Bot 1", "Bot 2"])
	assert_eq(_crew.bales.size(), 2, "and the bales are there")
	var at: Vector3 = _crew.units[1]["rec"]["dir"]
	assert_true(at.is_finite() and _grid.cell_at(at) == HOME, "a robot without a place stands at its own base")
