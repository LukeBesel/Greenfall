class_name ShoreField
extends RefCounted
## Where a Skimmer's load comes ashore at a base with two banks (Bellford). The bank nearest the
## boat can be the far one, several hundred metres of road from the scale once the bridge is open,
## while the home bank is one hex further over water. Every water hex gets the bank with the
## fewest metres over water plus metres of road to the scale and back.
## SphereCrew drops it when the roads or the bridge change; new buildings only redo the banks.

const ROAD_WEIGHT := 2.0  # the driver goes there and back

var _crew: SphereCrew
var _hub: int
var _road: Dictionary = {}  # land hex -> metres of road to the scale
var _bank: Dictionary = {}  # water hex -> land hex


func _init(crew: SphereCrew, hub: int) -> void:
	_crew = crew
	_hub = hub
	_measure_roads()
	find_banks()


## The bank for a load pressed on `water`; -1 when no bank of that water is on the base's roads.
func bank(water: int) -> int:
	return int(_bank.get(water, -1))


func _measure_roads() -> void:
	var grid := _crew.grid
	var land := _crew.haul_land(_hub)
	var ends := {}  # the bridge joins two hexes that do not touch
	if Bellford.bridge_fixed():
		ends = {_crew.crossing.west_end: _crew.crossing.east_end, _crew.crossing.east_end: _crew.crossing.west_end}
	var start := _crew.land_cell(_crew.depot_of(_hub))
	_road = {start: 0.0}
	# Rounds of improvements: hexes are about one step wide, so few are visited twice.
	var front := PackedInt32Array([start])
	while not front.is_empty():
		var next := {}
		for c: int in front:
			var so_far: float = _road[c]
			var steps := grid.neighbors(c)
			if ends.has(c):
				steps.append(ends[c])
			for nb: int in steps:
				if not land.has(nb):
					continue
				var m := so_far + grid.distance_m(c, nb)
				if m < float(_road.get(nb, INF)) - 0.001:
					_road[nb] = m
					next[nb] = true
		front = PackedInt32Array(next.keys())


func find_banks() -> void:
	var grid := _crew.grid
	var state := _crew.cells.state
	var cost := {}
	_bank.clear()
	for k: int in _road:
		var usable := -1  # asked only for hexes on the water
		for nb: int in grid.neighbors(k):
			if state[nb] != 5:
				continue
			if usable < 0:
				usable = 1 if _crew.shore_usable(k, _hub) else 0
			if usable == 0:
				break
			var m := ROAD_WEIGHT * float(_road[k]) + grid.distance_m(k, nb)
			if m < float(cost.get(nb, INF)):
				cost[nb] = m
				_bank[nb] = k
	var front := PackedInt32Array(cost.keys())
	while not front.is_empty():
		var next := {}
		for c: int in front:
			for nb: int in grid.neighbors(c):
				if state[nb] != 5:
					continue
				var m := float(cost[c]) + grid.distance_m(c, nb)
				if m < float(cost.get(nb, INF)) - 0.001:
					cost[nb] = m
					_bank[nb] = _bank[c]
					next[nb] = true
		front = PackedInt32Array(next.keys())
