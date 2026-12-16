extends GutTest

class Span extends BellfordBridge:
	var calls := 0
	func set_fixed(_on: bool, _animate: bool) -> void:
		calls += 1

var old: Array
var town: Bellford
var cells := SphereCells.new(300)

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
	town.west_cells = PackedInt32Array(range(200))
	town.east_cells = PackedInt32Array(range(200,300))
	cells.junk.fill(100.0)
	cells.refresh_all()

func after_each() -> void:
	GameState.flags = old[0]
	GameState.stats = old[1]
	GameState.currencies = old[2]
	Bellford.inst = old[3]

func test_expanding_home() -> void:
	var g := SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ,GlobeSpec.HEX_M)
	for seed_id in [4471,4473,4477]:
		var p := PlanetData.new(seed_id,g.level,GlobeSpec.HEX_M)
		p.generate()
		var heights := p.elevation.duplicate()
		heights.sort()
		var sea := heights[int(heights.size()*0.25)]
		var hub := p.hubs[0]
		JourneyGround.dry_home(p,hub,sea)
		town.geo = BellfordRiver.carve(p,hub,sea,Array(p.hubs.slice(1)))
		assert_false(town.geo.is_empty())
		if town.geo.is_empty(): continue
		town.so.globe.grid = g
		cells = SphereCells.from_planet(p)
		town.so.globe.cells = cells
		town._split_banks()
		for radius in [1,3,5]:
			for c in g.cells_around(hub,radius): cells.set_flag(c,SphereCells.F_HUB)
			town._measure()
			var need := town._blocks_needed(town.totals.west.y,town.west_needed())
			var land := {}
			for c in town.west_cells:
				if cells.state[c]!=5: land[c]=true
			var seen := {hub:true}
			var q := [hub]
			var open := 0
			while not q.is_empty():
				var c: int = q.pop_back()
				for n in g.neighbors(c):
					if seen.has(n) or not land.has(n): continue
					seen[n]=true
					q.append(n)
					if not cells.has_flag(n,SphereCells.F_HUB) and not town._ramp_cells.has(n) and not cells.has_flag(n,SphereCells.F_SITE): open+=1
			print("F198 ",seed_id," radius=",radius," need=",need," surplus=",open-need)
			assert_gt(open,need)
