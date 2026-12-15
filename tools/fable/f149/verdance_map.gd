extends RefCounted
## F149 fixture (same as tools/fable/f136/verdance_map.gd on the F136 branch): the real Verdance map of a new game (seed 4471), built the way
## OrbitPlanet.build does before a save is applied: terrain and lakes, the dried start
## town, the river Wend. Takes a few seconds. Call free_map() when done.

const WATER: int = 5

var live: OrbitPlanet
var planet: PlanetData
var grid: SphereGrid
var state: PackedByteArray      # new-game tile states
var start: int                  # the landing yard's tile
var keep_clear := {}            # the yard and the first CD's neighbourhood
var bridge: Array = []          # [west end tile, east end tile], empty if none
var seed_value: int = 4471


func build(p_seed: int = 4471) -> void:
	seed_value = p_seed
	live = OrbitPlanet.new()
	live.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	live.shore_v = JourneyGround.VERSION
	grid = live.grid
	planet = PlanetData.new(p_seed, grid.level, GlobeSpec.HEX_M)
	live.planet = planet
	planet.generate()
	var heights := planet.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(planet, planet.hubs[0], sea, live.shore_v)
	var n := int(GlobeSpec.of("verdance").get("hub_count", 10))
	live._prepare_wend(sea, n, live._shore_site(n), {})
	state = planet.state.duplicate()
	start = planet.hubs[0]
	for c: int in grid.cells_around(start, 1):
		keep_clear[c] = true
	var span: Dictionary = live.bellford.get("bridge", {})
	if span.has("a") and span.has("b"):
		var across: Vector2 = live.bellford["N"]
		bridge = [grid.cell_at(BellfordRiver.to_dir(live.bellford, across * float(span["a"]))),
			grid.cell_at(BellfordRiver.to_dir(live.bellford, across * float(span["b"])))]


## A fresh field over this map (no scene, no colliders).
func field() -> SphereField:
	var cells := SphereCells.from_planet(planet)
	return SphereField.new(grid, SphereTerrain.new(grid, seed_value), cells, seed_value)


func free_map() -> void:
	if live != null:
		live.free()
		live = null
