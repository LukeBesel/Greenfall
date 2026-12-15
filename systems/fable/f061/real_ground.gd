extends RefCounted
## The real Verdance starter ground (seed 4471, inland landing, the Wend carved), built with
## OrbitPlanet's own survey steps (the river side and the shore base as the game places them),
## with no scene and no save. Read only. An earlier version carved the river directly and put
## Garden Row on the wrong bank; the F036 thread's ground_probe.gd caught it.

const SEED := 4471

var globe: OrbitPlanet
var town: Bellford
var geo: Dictionary
var home: int
var hubs: PackedInt32Array


func build() -> void:
	# The globe's own survey steps, in OrbitPlanet.build's order: the river is carved on the side
	# that leaves the shore base a dry straight walk from home, and that base is then moved there.
	globe = OrbitPlanet.new()
	globe.seed_value = SEED
	globe.spec = GlobeSpec.of("verdance")
	globe.shore_v = JourneyGround.VERSION
	globe.bellford_v = BellfordRiver.VERSION
	var f := int(globe.spec.get("frequency", GlobeSpec.VERDANCE_FREQ))
	var count := int(globe.spec.get("hub_count", 10))
	globe.grid = SphereGrid.for_freq(f, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(SEED, SphereGrid.level_of_freq(f), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, p.hubs[0], sea, globe.shore_v)
	var second := globe._shore_site(count)
	globe._prepare_wend(sea, count, second, {})
	geo = globe.bellford
	var picks := globe._hub_picks(count)
	globe._second_on_shore(picks)
	home = picks[0]
	hubs = PackedInt32Array(picks)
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
