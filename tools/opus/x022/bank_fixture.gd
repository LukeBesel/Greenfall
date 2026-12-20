extends RefCounted
## [O246] Copied from tools/opus/o154/bank_fixture.gd, itself from tools/opus/o043/bank_fixture.gd (opus/O043-6762a034 c010c0b, O041 thread). [O043] The real Bellford ground for crew probes: the seeded planet, the carved Wend, both banks
## and the bridge, as tests/test_bellford_crew.gd builds them. Copied unchanged from the F110
## fixture (fable/verdance-F109-44b7733, tools/fable/f110/bank_fixture.gd, itself from F036),
## which is not on this base. No game state is written here.

var globe: OrbitPlanet
var town: Bellford
var home: int


func build(parent: Node, planet_seed: int = 4471) -> void:
	globe = OrbitPlanet.new()
	globe.shore_v = 5
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(planet_seed, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	home = p.hubs[0]
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, 5)
	var geo := BellfordRiver.carve(p, home, sea, Array(p.hubs.slice(1)))
	globe.terrain = SphereTerrain.new(globe.grid, planet_seed)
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
	town.bridge = BellfordBridge.new()
	parent.add_child(town.bridge)
	town.bridge.setup(globe, geo, true)


func free_all() -> void:
	town.bridge.free()
	town.so.free()
	town.free()
	globe.free()


## A crew on this ground with nothing dirty and nobody hired.
func crew(parent: Node, kind: GDScript = null) -> SphereCrew:
	var c: SphereCrew = kind.new() if kind != null else SphereCrew.new()
	c.visuals = false
	parent.add_child(c)
	c.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	c.hub_cell = home
	c.depot_cell = home
	c.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
	c.set_banks(5, town)
	return c


func dry(c: int) -> bool:
	return globe.cells.state[c] != 5


## Dry cells of a bank, nearest the home pad first.
func bank_cells(east: bool) -> Array[int]:
	var out: Array[int] = []
	for c: int in (town.east_cells if east else town.west_cells):
		if dry(c):
			out.append(c)
	out.sort_custom(func(a: int, b: int) -> bool: return globe.grid.distance_m(a, home) < globe.grid.distance_m(b, home))
	return out
