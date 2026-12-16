extends GutTest

class Span extends BellfordBridge:
	var calls := 0
	func set_fixed(_on: bool, _animate: bool) -> void:
		calls += 1

var old: Array
var town: Bellford
var cells := SphereCells.new(1700)

func before_each() -> void:
	old = [GameState.flags,GameState.stats,GameState.currencies,Bellford.inst]
	GameState.stats = {}
	GameState.currencies = {}
	GameState.flags = {"wend_local_route":true}
	town = autofree(Bellford.new())
	Bellford.inst = town
	town.so = autofree(SliceOrbit.new())
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.so.globe.cells = cells
	town.bridge = autofree(Span.new())
	town.west_cells = PackedInt32Array(range(1600))
	town.east_cells = PackedInt32Array(range(1600,1700))
	cells.junk.fill(100.0)
	cells.refresh_all()

func after_each() -> void:
	GameState.flags = old[0]
	GameState.stats = old[1]
	GameState.currencies = old[2]
	Bellford.inst = old[3]

func test_bank_resume() -> void:
	for east_first in [true,false]:
		cells.junk.fill(100.0)
		cells.state.fill(0)
		cells.refresh_all()
		GameState.flags={"wend_local_route":true}
		town._measure()
		var need := int(town.crossing_task().need)
		for c in need: cells.set_junk(c,0)
		GameState.flags[Bellford.FLAG_FIXED] = true
		var phases := []
		for group in [0,1,2]:
			if group:
				var east: bool = (group==1)==east_first
				for c in range(1600,1700) if east else range(1600): cells.set_junk(c,0)
			for resume in 3:
				GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
				town._measure()
				var phase = town.crossing_task().get("id","done")
				if not phases.has(phase) or phases.back()!=phase: phases.append(phase)
		print("F200 east first=",east_first," phases=",phases)
		assert_eq(phases.back(),"done")
		assert_lte(phases.size(),3)
