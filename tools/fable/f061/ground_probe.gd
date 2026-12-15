extends RefCounted
## [F061] Where Garden Row really stands on a new Verdance landing: the globe's own survey steps
## (OrbitPlanet.build's first stage: dry_home, _prepare_wend with its shore choice, _hub_picks,
## _second_on_shore) without the scene, then walks measured on the land hexes. Read only.

var globe: OrbitPlanet
var home := -1
var garden := -1
var geo: Dictionary = {}


func build(planet_seed: int = 4471) -> void:
	globe = OrbitPlanet.new()
	globe.seed_value = planet_seed
	globe.spec = GlobeSpec.of("verdance")
	globe.shore_v = JourneyGround.VERSION
	globe.bellford_v = BellfordRiver.VERSION
	var f := int(globe.spec.get("frequency", GlobeSpec.VERDANCE_FREQ))
	var count := int(globe.spec.get("hub_count", 10))
	globe.grid = SphereGrid.for_freq(f, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(planet_seed, SphereGrid.level_of_freq(f), GlobeSpec.HEX_M)
	globe.terrain = SphereTerrain.new(globe.grid, planet_seed)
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
	garden = picks[second]


func free_all() -> void:
	globe.free()


func land(c: int) -> bool:
	return globe.planet.state[c] != PlanetData.State.WATER


func east(c: int) -> bool:
	return not BellfordRiver.west(geo, BellfordRiver.to_site(geo, globe.grid.centers[c]))


## Metres of the shortest walk over land hexes (the bridge deck is water here), -1 when none.
func walk_m(from: int, to: int) -> float:
	var path := SpherePath.astar_grid(globe.grid, from, to, land, 400000)
	if path.size() < 2:
		return -1.0
	var m := 0.0
	for i: int in range(1, path.size()):
		m += globe.grid.distance_m(path[i - 1], path[i])
	return m


## The land hex nearest the middle of the east bank's town.
func east_town() -> int:
	return int(globe.planet.grid.nearest_from(BellfordRiver.to_dir(geo, BellfordRiver.east_core(geo)), home))


func report() -> Dictionary:
	var town := east_town()
	return {"shore_chosen": globe._shore_cell >= 0, "river_side_flipped": bool(globe.stats.get("river_side_flipped", false)),
		"garden_east_of_river_line": east(garden), "straight_m": globe.grid.distance_m(home, garden),
		"straight_line_dry": JourneyGround.dry_line(globe.planet, home, garden),
		"home_to_garden_m": walk_m(home, garden), "east_town_to_garden_m": walk_m(town, garden),
		"home_to_east_town_no_bridge_m": walk_m(home, town), "home_to_east_town_straight_m": globe.grid.distance_m(home, town)}
