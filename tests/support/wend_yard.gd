class_name WendYard
extends RefCounted
## The home yard on real Verdance ground (seed 4471) with the Wend, both banks and the bridge, and
## a crew of far records on it. Shared by tests that need the river: painted orders and boat loads.

var globe: OrbitPlanet
var town: Bellford
var home: int
var _held := {}


func build(parent: Node) -> void:
	_held = {"flags": GameState.flags, "stats": GameState.stats, "money": GameState.currencies,
		"income": GameState._income_log, "active": SphereCrew.active}
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	globe = OrbitPlanet.new()
	globe.shore_v = 5
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(4471, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	home = p.hubs[0]
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, 5)
	var geo := BellfordRiver.carve(p, home, sea, Array(p.hubs.slice(1)))
	globe.terrain = SphereTerrain.new(globe.grid, 4471)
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
	GameState.flags = _held["flags"]
	GameState.stats = _held["stats"]
	GameState.currencies = _held["money"]
	GameState._income_log = _held["income"]
	SphereCrew.active = _held["active"]


func set_bridge(open: bool) -> void:
	GameState.flags[Bellford.FLAG_FIXED] = open


## A crew on clean ground. The caller adds it to the tree and frees it.
func crew(bridge_open: bool) -> SphereCrew:
	set_bridge(bridge_open)
	globe.cells.junk.fill(0.0)
	var c := SphereCrew.new()
	c.visuals = false
	c.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	c.rings = 16
	c.hub_cell = home
	c.depot_cell = home
	c.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
	c.set_banks(5, town)
	return c


## Water hexes of the home yard, nearest first.
func waters(c: SphereCrew) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k: int in globe.grid.cells_within(globe.grid.centers[home], c.region_m() - 1.0, home):
		if globe.cells.state[k] == 5:
			out.append(k)
	return out
