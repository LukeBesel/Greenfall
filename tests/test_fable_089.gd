extends GutTest
## [F089] Paint finds along the journey (systems/fable/f089/paint_finds.gd) on the real
## Verdance map of a new game: seed 4471's terrain, lakes, the dried start town, the
## river Wend and the ten base sites.

const Finds := preload("res://systems/fable/f089/paint_finds.gd")
const COUNT := 14

var live: OrbitPlanet
var grid: SphereGrid
var cells: SphereCells
var stops: PackedInt32Array
var links: Array = []
var palette: Array = []
var cd_cells := PackedInt32Array()
var _old: Array


func before_all() -> void:
	_old = [GameState.stats, GameState.orbit, GameState.flags.duplicate(true)]
	live = OrbitPlanet.new()
	live.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	live.shore_v = JourneyGround.VERSION
	grid = live.grid
	var p := PlanetData.new(4471, grid.level, GlobeSpec.HEX_M)
	live.planet = p
	p.generate()
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, p.hubs[0], sea, live.shore_v)
	var n := int(GlobeSpec.of("verdance").get("hub_count", 10))
	live._prepare_wend(sea, n, live._shore_site(n), {})
	cells = SphereCells.new(grid.cell_count())
	cells.state = p.state.duplicate()
	# Story order of the bases (HubPlan), the yard first.
	var order: Array = []
	for e: Dictionary in HubPlan.entries("verdance"):
		var i := int(e.get("site", -1))
		if i > 0 and i < p.hubs.size():
			order.append([int(e.get("order", 99)), i])
	order.sort()
	stops = PackedInt32Array([p.hubs[0]])
	for o: Array in order:
		stops.append(p.hubs[int(o[1])])
	# The bridge over the Wend joins its two bank ends.
	var span: Dictionary = live.bellford.get("bridge", {})
	if span.has("a") and span.has("b"):
		var across: Vector2 = live.bellford["N"]
		links.append([grid.cell_at(BellfordRiver.to_dir(live.bellford, across * float(span["a"]))), grid.cell_at(BellfordRiver.to_dir(live.bellford, across * float(span["b"])))])
	for s: Dictionary in Economy.read_json("res://data/style_parts.json").get("swatches", []):
		if not (s.get("unlock", {}) as Dictionary).is_empty():
			palette.append(str(s["id"]))
	# CD spots to keep clear of: the bases where a CD lies hidden, and the first CD's
	# neighbourhood by the start pad (CdFinds.FIRST_RINGS).
	for d: Dictionary in Treasures.cds("verdance"):
		var site := int(d.get("site", -1))
		if site >= 0 and site < p.hubs.size():
			cd_cells.append(p.hubs[site])
	for c: int in grid.cells_around(p.hubs[0], CdFinds.FIRST_RINGS):
		cd_cells.append(c)


func after_all() -> void:
	GameState.stats = _old[0]
	GameState.orbit = _old[1]
	GameState.flags = _old[2]
	live.free()


func _plan(seed_value: int = 4471, count: int = COUNT) -> Array[Dictionary]:
	return Finds.plan(grid, cells, stops, count, seed_value, cd_cells, links)


func test_the_fixture_is_the_real_map() -> void:
	gut.p("F089 map: %d cells, %d stops in story order, %d bridge links, %d collectible paints, %d cells kept clear for CDs; bellford keys %s" % [
		grid.cell_count(), stops.size(), links.size(), palette.size(), cd_cells.size(), live.bellford.keys()])
	assert_eq(grid.cell_count(), 163842)
	assert_gt(stops.size(), 5, "the yard and the story's bases")
	assert_gt(palette.size(), 10, "paints that are not free from the start")
	var water := 0
	for c: int in grid.cell_count():
		water += int(cells.state[c] == Finds.WATER)
	assert_gt(water, 1000, "the map has lakes and the river")
	var legs: Array[String] = []
	for leg: int in range(1, stops.size()):
		var route := Finds.walk(grid, cells, stops[leg - 1], stops[leg], links)
		legs.append("flown" if route.is_empty() else "%d hexes" % route.size())
		for i: int in range(1, route.size() - 1):
			assert_true(cells.state[route[i]] != Finds.WATER or links.any(func(l: Array) -> bool: return route[i] in l), "a walk never crosses water except on the bridge")
	gut.p("F089 legs between consecutive stops: %s" % ", ".join(legs))


func test_same_inputs_same_plan_and_another_seed_another_plan() -> void:
	var a := _plan()
	assert_eq(a, _plan(), "deterministic")
	assert_ne(a, _plan(4472), "another seed moves the finds")
	assert_eq(a.size(), COUNT, "all %d finds fit on the journey" % COUNT)


## R1 to R4 on the real map, for several seeds.
func test_every_find_is_walkable_on_the_way_spread_out_and_clear_of_cds() -> void:
	var blocked := {}
	for c: int in cd_cells:
		for near: int in grid.cells_around(c, Finds.CD_CLEAR_RINGS):
			blocked[near] = true
	var routes: Array = [PackedInt32Array()]
	for leg: int in range(1, stops.size()):
		routes.append(Finds.walk(grid, cells, stops[leg - 1], stops[leg], links))
	for seed_value: int in [4471, 1, 2, 3, 4, 5, 6, 7]:
		var plan := _plan(seed_value)
		assert_gt(plan.size(), COUNT - 3, "seed %d: nearly all finds placed" % seed_value)
		var seen := {}
		var last := -INF
		var worst_off := 0
		var legs := {}
		for f: Dictionary in plan:
			var c: int = f["cell"]
			assert_ne(cells.state[c], Finds.WATER, "R1 on land")
			assert_false(seen.has(c), "one find per hex")
			seen[c] = true
			assert_false(blocked.has(c), "R4 clear of CD spots")
			assert_gte(float(f["along_m"]) - last, Finds.MIN_GAP_M - 0.01, "R3 at least %.0f m apart along the way" % Finds.MIN_GAP_M)
			last = float(f["along_m"])
			legs[int(f["leg"])] = true
			var leg: int = f["leg"]
			if bool(f["flown"]):
				# R1/R2: a short land walk from the base the player landed at.
				var back := Finds.walk(grid, cells, stops[leg], c, [], 4000)
				assert_false(back.is_empty(), "R1 walkable from the landing")
				assert_lte(back.size() - 1, Finds.LANDING_RINGS, "R2 near the landing")
			else:
				var route: PackedInt32Array = routes[leg]
				var near := INF
				var near_cell := -1
				for r: int in route:
					if grid.distance_m(r, c) < near:
						near = grid.distance_m(r, c)
						near_cell = r
				assert_lte(near, (Finds.DETOUR_RINGS + 0.5) * GlobeSpec.HEX_M * sqrt(3.0), "R2 within %d hexes of the walk" % Finds.DETOUR_RINGS)
				# R1: the walk itself is land all the way, and the find is a short land walk off it.
				var side := Finds.walk(grid, cells, near_cell, c, [], 400)
				assert_false(side.is_empty(), "R1 a land walk from the route to the find")
				assert_lte(side.size() - 1, Finds.DETOUR_RINGS + 2, "R2 the side step is a few hexes")
			worst_off = maxi(worst_off, int(f["off_route"]))
			for s: int in stops:
				assert_gt(grid.distance_m(s, c), 2.0 * GlobeSpec.HEX_M, "not in a base yard")
		gut.p("F089 seed %d: %d finds over %d of %d legs, farthest %d hexes off the way, journey %.0f m" % [
			seed_value, plan.size(), legs.size(), stops.size() - 1, worst_off, last])
		assert_gt(legs.size(), (stops.size() - 1) / 2, "R3 finds on most legs of the journey")


## R5: whatever the player already owns and in whatever order he picks finds up, no find
## gives an owned paint while one is missing; with nothing owned, no paint repeats.
func test_no_duplicate_while_any_paint_is_missing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 89
	for trial: int in 300:
		var owned := {}
		for id: String in palette:
			if rng.randf() < rng.randf():  # from nothing owned to nearly all
				owned[id] = true
		var order: Array = range(COUNT)
		for i: int in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: int = order[i]
			order[i] = order[j]
			order[j] = tmp
		for index: int in order:
			var id := Finds.paint_for(index, palette, 4471 + trial, owned)
			if owned.size() < palette.size():
				assert_ne(id, "", "a paint while one is missing")
				assert_false(owned.has(id), "never an owned one")
				owned[id] = true
			else:
				assert_eq(id, "", "the whole palette owned: the caller pays its fallback")
	var first: Array = []
	for index: int in mini(COUNT, palette.size()):
		first.append(Finds.paint_for(index, palette, 4471, {}))
	var unique := {}
	for id: String in first:
		unique[id] = true
	assert_eq(unique.size(), first.size(), "from nothing owned, the first finds are all different")
	assert_ne(Finds.bag(palette, 4471), Finds.bag(palette, 4472), "another world hands them out in another order")
	assert_eq(Finds.paint_for(3, palette, 4471, {}), Finds.paint_for(3, palette, 4471, {}), "a reload gives the same paint")
	gut.p("F089 first finds on seed 4471: %s" % ", ".join(first))


## A base that can only be reached by ship (here: the third stop cut off by a moat on a
## copy of the map). Its leg has no walk, so its finds lie round the landing, and no
## find is placed on the island side for the walked legs or in the water.
func test_a_base_reached_only_by_ship_gets_its_finds_round_the_landing() -> void:
	var moated := SphereCells.new(grid.cell_count())
	moated.state = cells.state.duplicate()
	var island := stops[3]
	var inside := grid.cells_around(island, 12)
	var keep := {}
	for c: int in inside:
		keep[c] = true
	for c: int in grid.cells_around(island, 14):
		if not keep.has(c):
			moated.state[c] = Finds.WATER
	assert_true(Finds.walk(grid, moated, stops[2], island, links).is_empty(), "no land walk onto the island")
	var plan := Finds.plan(grid, moated, stops, 30, 4471, cd_cells, links)
	var on_island := 0
	for f: Dictionary in plan:
		var c: int = f["cell"]
		assert_ne(moated.state[c], Finds.WATER, "never in the moat")
		if keep.has(c):
			on_island += 1
			assert_true(bool(f["flown"]), "an island find belongs to the flown leg")
			assert_eq(int(f["leg"]), 3)
			var back := Finds.walk(grid, moated, island, c, [], 4000)
			assert_false(back.is_empty(), "walkable from the landing")
			assert_lte(back.size() - 1, Finds.LANDING_RINGS)
		else:
			assert_false(bool(f["flown"]) and int(f["leg"]) == 3, "the flown leg's finds stay on the island")
	gut.p("F089 moated base: %d of %d finds lie on the island, all within %d hexes of the landing" % [on_island, plan.size(), Finds.LANDING_RINGS])
	assert_gt(on_island, 0, "the island gets finds of its own")
