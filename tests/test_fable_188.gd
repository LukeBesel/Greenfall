extends GutTest

const Bugs := preload("res://planet/sites/scrap_beetles.gd")


func test_verdance_dry_routes() -> void:
	var previous := BellfordRiver.live
	for seed_value in [4471, 4472]:
		var b := Bugs.new()
		add_child_autofree(b)
		b.set_physics_process(false)
		b.sites = autofree(OrbitSites.new())
		b.sites.sm = autofree(SiteManager.new())
		b.sites.so = autofree(SliceOrbit.new())
		var g: OrbitPlanet = autofree(OrbitPlanet.new())
		b.sites.so.globe = g
		g.spec = GlobeSpec.of("verdance")
		g.seed_value = seed_value
		g.shore_v = JourneyGround.VERSION
		g.bellford_v = BellfordRiver.VERSION
		g.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
		g.terrain = SphereTerrain.new(g.grid, seed_value)
		g.planet = PlanetData.new(seed_value, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
		g.planet.generate()
		var elevations := g.planet.elevation.duplicate()
		elevations.sort()
		var sea := elevations[elevations.size() / 4]
		BellfordRiver.live = {}
		JourneyGround.dry_home(g.planet, g.planet.hubs[0], sea, g.shore_v)
		g._prepare_wend(sea, 10, g._shore_site(10), {})
		BellfordRiver.live = g.bellford
		g.terrain.set_cell_elevation(g.planet.elevation, 14.0, sea)
		g.cells = SphereCells.new(g.grid.cell_count())
		g.cells.junk = g.planet.junk.duplicate()
		g.cells.state = g.planet.state.duplicate()
		g.cells.biome = g.planet.biome.duplicate()
		g._place_hubs(10, true)
		b.sites.sm.sites.assign(g.sites)
		var reached := {}
		var todo: Array[int] = []
		todo.assign(g.hubs)
		for c in todo:
			reached[c] = true
		while not todo.is_empty():
			var cell := int(todo.pop_back())
			for n in g.grid.neighbors(cell):
				if not reached.has(n) and g.cells.state[n] != 5:
					reached[n] = true
					todo.append(n)
		var dry := 0
		var accepted := 0
		var stranded := 0
		var landings := 0
		var first := -1
		for id in g.grid.cell_count():
			if hash(id) % 43 != 0 or not g.cells.is_dirty(id):
				continue
			dry += 1
			var up := g.grid.centers[id]
			var pt := g.terrain.ground(up)
			if g.terrain.on_service_road(pt) or not b._open_ground(pt, up):
				continue
			accepted += 1
			var can_reach := false
			for near in g.grid.cells_within(up, Bugs.RANGE_M):
				if not reached.has(near) or g.cells.state[near] == 5:
					continue
				var offset := pt + up * 0.57 - g.terrain.ground(g.grid.centers[near]) - up * 0.8
				if Bugs.in_reach(offset, offset.slide(up).normalized()):
					can_reach = true
					break
			if can_reach:
				landings += 1
			else:
				stranded += 1
				if first < 0:
					first = id
		print("F188 seed=", seed_value, " dry=", dry, " accepted=", accepted, " approach=", landings, " stranded=", stranded, " first=", first)
		assert_gt(landings, 0)
		assert_eq(accepted, landings + stranded)
		assert_gt(reached.size(), 1000)
	BellfordRiver.live = previous
