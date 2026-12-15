extends RefCounted
## F148 | The real Verdance with the Wend carved through Bellford (as tests/test_bellford_crew.gd
## builds it), and a search for places where the straight distance to a goal falls while the
## walk to it does not get shorter. Land is what Juno's own route search calls passable: not water
## (systems/glim/glim_route.gd _passable; buildings the crew marks as blocked are not in this
## fixture, so real streets can only be worse).

const Field := preload("res://systems/fable/f148/walk_field.gd")

var globe: OrbitPlanet
var town: Bellford
var geo: Dictionary
var grid: SphereGrid
var home: int
var hubs: PackedInt32Array
var deck := {}  # river hexes under the bridge
var bridge_open := false


func build(planet_seed: int = 4471) -> void:
	globe = OrbitPlanet.new()
	globe.shore_v = 5
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	grid = globe.grid
	globe.planet = PlanetData.new(planet_seed, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	home = p.hubs[0]
	hubs = PackedInt32Array(p.hubs)
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, 5)
	geo = BellfordRiver.carve(p, home, sea, Array(p.hubs.slice(1)))
	globe.cells = SphereCells.new(grid.cell_count())
	globe.cells.state = p.state.duplicate()
	town = Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = globe
	town.geo = geo
	town._split_banks()
	var span: Dictionary = geo["bridge"]
	var n := float(span["water_a"]) - 20.0
	while n <= float(span["water_b"]) + 20.0:
		deck[grid.cell_at(BellfordRiver.to_dir(geo, (geo["N"] as Vector2) * n))] = true
		n += 2.0


func free_all() -> void:
	town.so.free()
	town.free()
	globe.free()


func dry(c: int) -> bool:
	return globe.cells.state[c] != 5 or (bridge_open and deck.has(c))


func straight(a: int, b: int) -> float:
	return grid.centers[a].angle_to(grid.centers[b]) * grid.radius_m


func field(goal: int, cap: int = 20000) -> Field:
	var f := Field.new(grid, dry)
	f.cap = cap
	f.aim(goal)
	return f


## Walks from `start` always to the dry neighbour that is nearest the goal in a straight line,
## for as long as that number falls: what a player following the number does.
## {end, steps, walked_m, arrived}
func follow_number(start: int, goal: int) -> Dictionary:
	var at := start
	var walked := 0.0
	var steps := 0
	while at != goal:
		var best := -1
		var best_d := straight(at, goal)
		for nb: int in grid.neighbors(at):
			if dry(nb) and straight(nb, goal) < best_d - 0.01:
				best_d = straight(nb, goal)
				best = nb
		if best < 0:
			break
		walked += straight(at, best)
		at = best
		steps += 1
	return {"end": at, "steps": steps, "walked_m": walked, "arrived": at == goal}


## Every dry hex within `rings` of the goal's straight line from `from`, for one goal:
## where following the number ends, and what the walk from there really is.
func survey(goal: int, starts: PackedInt32Array, f: Field) -> Dictionary:
	var traps := {}  # end cell -> {starts, wasted_m (most), straight_m, walk_m}
	var arrived := 0
	var misled := 0
	var worst_ratio := 1.0
	for s: int in starts:
		if not dry(s) or s == goal:
			continue
		var r := follow_number(s, goal)
		if r["arrived"]:
			arrived += 1
			continue
		misled += 1
		var e: int = r["end"]
		var walk := f.metres(e)
		var t: Dictionary = traps.get(e, {"starts": 0, "wasted_m": 0.0, "straight_m": straight(e, goal), "walk_m": walk})
		t["starts"] += 1
		# Wasted: the walk from the dead end is longer than the walk from the start was.
		var from_start := f.metres(s)
		if walk >= 0.0 and from_start >= 0.0:
			t["wasted_m"] = maxf(t["wasted_m"], walk - from_start + float(r["walked_m"]))
			worst_ratio = maxf(worst_ratio, walk / maxf(1.0, float(t["straight_m"])))
		traps[e] = t
	return {"starts": arrived + misled, "arrived": arrived, "misled": misled, "traps": traps, "worst_ratio": worst_ratio}
