extends RefCounted
## The real Verdance starter ground (seed 4471, inland landing, the Wend carved), built the way
## tests/test_bellford_crew.gd builds it, with no scene and no save. Read only.

const SEED := 4471

var globe: OrbitPlanet
var town: Bellford
var geo: Dictionary
var home: int
var hubs: PackedInt32Array


func build() -> void:
	globe = OrbitPlanet.new()
	globe.shore_v = JourneyGround.VERSION
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(SEED, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	home = p.hubs[0]
	hubs = PackedInt32Array(p.hubs)
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, JourneyGround.VERSION)
	geo = BellfordRiver.carve(p, home, sea, Array(p.hubs.slice(1)))
	globe.terrain = SphereTerrain.new(globe.grid, SEED)
	globe.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	globe.surface = SphereSurface.new(globe.grid.radius_m)
	globe.surface.height_fn = globe.terrain.height
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.cells.state = p.state.duplicate()
	town = Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = globe
	town.geo = geo
	town._split_banks()


func free_all() -> void:
	town.so.free()
	town.free()
	globe.free()


func east(cell: int) -> bool:
	return not BellfordRiver.west(geo, BellfordRiver.to_site(geo, globe.grid.centers[cell]))


## Land path that never uses the bridge deck (water cells are state 5). Empty when there is none.
func dry_path(from: int, to: int, limit: int = 200000) -> PackedInt32Array:
	var land := func(h: int) -> bool: return globe.cells.state[h] != 5
	return SpherePath.astar_grid(globe.grid, from, to, land, limit)


func path_m(path: PackedInt32Array) -> float:
	var m := 0.0
	for i: int in range(1, path.size()):
		m += globe.grid.distance_m(path[i - 1], path[i])
	return m


func report() -> Array[String]:
	var out: Array[String] = []
	out.append("banks: west %d blocks, east %d blocks" % [town.west_cells.size(), town.east_cells.size()])
	var core := globe.grid.cell_at_exact(BellfordRiver.to_dir(geo, BellfordRiver.east_core(geo)) * globe.grid.radius_m)
	var around := dry_path(home, core)
	out.append("east town core: straight %.0f m, on foot with no bridge %s" % [globe.grid.distance_m(home, core),
		("%.0f m" % path_m(around)) if around.size() > 1 else "NO PATH"])
	for e: Dictionary in HubPlan.entries("verdance"):
		var site := int(e["site"])
		if site <= 0 or site >= hubs.size() or int(e["order"]) > 6:
			continue
		var cell := hubs[site]
		var walk := dry_path(home, cell)
		out.append("order %d %s (site %d): %s bank, straight %.0f m, on foot with no bridge %s" % [int(e["order"]), str(e["name"]), site,
			"east" if east(cell) else "west", globe.grid.distance_m(home, cell),
			("%.0f m" % path_m(walk)) if walk.size() > 1 else "NO PATH"])
	return out
