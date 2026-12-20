extends RefCounted
## [O072] Copied unchanged from Fable F146 (fable/verdance-F146-e263ed9, systems/fable/f146/journey_fixture.gd).
## The real opening ground for walking checks: the seeded Verdance survey, the dried home
## town, the carved Wend with the side the game chose, both banks, the bridge and the Garden Row
## service lane, built with the same calls OrbitPlanet makes (as tests/test_bellford_crew.gd's
## _opening_town does). No buildings and no physics: this is the ground the bearing logic reads.
## Nothing is written to GameState except through open_bridge(), which restore() undoes.

var globe: OrbitPlanet
var town: Bellford
var home: int
var pad_cell: int = -1
var pad: Vector3
var has_lane: bool = false
var _previous: Bellford
var _flags: Dictionary


func build(parent: Node, planet_seed: int = 4471) -> void:
	globe = OrbitPlanet.new()
	globe.shore_v = JourneyGround.VERSION
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	var p := PlanetData.new(planet_seed, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	globe.planet = p
	p.generate()
	home = p.hubs[0]
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, globe.shore_v)
	var n := int(GlobeSpec.of("verdance").get("hub_count", 10))
	globe._prepare_wend(sea, n, globe._shore_site(n), {})
	globe.terrain = SphereTerrain.new(globe.grid, planet_seed)
	globe.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	globe.surface = SphereSurface.new(globe.grid.radius_m)
	globe.surface.height_fn = globe.terrain.height
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.cells.state = p.state.duplicate()
	pad_cell = globe._shore_cell
	if pad_cell >= 0:
		pad = globe.terrain.ground(globe.grid.centers[pad_cell])
		# OrbitPlanet._place_hubs lays the lane only along a dry line, with these numbers.
		if JourneyGround.dry_line(p, home, pad_cell):
			var road: Dictionary = JourneyGround.cfg()["second"]
			globe.terrain.service_road(globe.grid.centers[home], globe.grid.centers[pad_cell], float(road["road_clear_m"]), float(road["road_inset_m"]))
			has_lane = globe.terrain.service_clear_m > 0.0
	town = Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = globe
	town.geo = globe.bellford
	town._split_banks()
	town.bridge = BellfordBridge.new()
	parent.add_child(town.bridge)
	town.bridge.setup(globe, town.geo, true)
	_previous = Bellford.inst
	_flags = GameState.flags.duplicate()
	Bellford.inst = town


func open_bridge(open: bool, banks_clean: bool = true) -> void:
	GameState.flags[Bellford.FLAG_FIXED] = open
	GameState.flags[Bellford.FLAG_BANKS] = open and banks_clean


func restore() -> void:
	Bellford.inst = _previous
	GameState.flags = _flags
	town.bridge.free()
	town.so.free()
	town.free()
	globe.free()


func dry(c: int) -> bool:
	return globe.cells.state[c] != 5


func ground(c: int) -> Vector3:
	return globe.terrain.ground(globe.grid.centers[c])


## Dry bank cells that touch water or the outer limit of their bank's list: where a player who
## has just cleaned a bank can be standing when the Garden Row walk begins.
func bank_edges() -> Dictionary:
	var out: Dictionary = {}
	for key: String in ["west", "east"]:
		var list: PackedInt32Array = town.west_cells if key == "west" else town.east_cells
		var inside: Dictionary = {}
		for c: int in list:
			inside[c] = true
		var edge := PackedInt32Array()
		for c: int in list:
			if not dry(c):
				continue
			for nb: int in globe.grid.neighbors(c):
				if not dry(nb) or not inside.has(nb):
					edge.append(c)
					break
		out[key] = edge
	return out


func bank_cells() -> Dictionary:
	var out: Dictionary = {}
	for key: String in ["west", "east"]:
		var all := PackedInt32Array()
		for c: int in (town.west_cells if key == "west" else town.east_cells):
			if dry(c):
				all.append(c)
		out[key] = all
	return out


## Site metres (east, north of the home pad), as the art guard and --orbit-spawn print them.
func site_m(pos: Vector3) -> Vector2:
	return BellfordRiver.to_site(town.geo, pos)
