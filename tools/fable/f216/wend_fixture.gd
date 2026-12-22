extends RefCounted
## F216-F220 fixture: real Verdance ground (seed 4471), the Wend and the
## Bellford bridge as tests/test_bellford_crew.gd builds them, and a real
## SphereCrew with the home yard's crossing. No game state is replaced
## except the GameState fields saved by hold() and put back by release().

var globe: OrbitPlanet
var town: Bellford
var home: int
var _held := {}


func build(parent: Node) -> void:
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


func hold() -> void:
	_held = {"flags": GameState.flags, "stats": GameState.stats, "money": GameState.currencies,
		"income": GameState._income_log, "active": SphereCrew.active}
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []


func release() -> void:
	GameState.flags = _held["flags"]
	GameState.stats = _held["stats"]
	GameState.currencies = _held["money"]
	GameState._income_log = _held["income"]
	SphereCrew.active = _held["active"]


## A fresh crew on the home yard. The caller adds it to the tree and frees it.
## `kind` is a script that extends SphereCrew (a test double), or null.
func new_crew(bridge_open: bool, rings: int = 16, kind: GDScript = null) -> SphereCrew:
	GameState.flags[Bellford.FLAG_FIXED] = bridge_open
	globe.cells.junk.fill(0.0)
	var crew: SphereCrew = kind.new() if kind else SphereCrew.new()
	crew.visuals = false
	crew.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	crew.rings = rings
	crew.hub_cell = home
	crew.depot_cell = home
	crew.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
	crew.set_banks(5, town)
	return crew


## Water cells of the home region, nearest first.
func waters(crew: SphereCrew) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in globe.grid.cells_within(globe.grid.centers[home], crew.region_m() - 1.0, home):
		if globe.cells.state[c] == 5:
			out.append(c)
	return out
