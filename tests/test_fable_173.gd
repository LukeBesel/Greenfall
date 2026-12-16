extends GutTest
const Ferry := preload("res://systems/field_relics.gd")

func test_ground_distances() -> void:
	var map_seed := 4471
	var live: OrbitPlanet = autofree(OrbitPlanet.new())
	live.shore_v = JourneyGround.VERSION
	live.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	var p := PlanetData.new(map_seed, live.grid.level, GlobeSpec.HEX_M)
	live.planet = p
	p.generate()
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, p.hubs[0], sea, live.shore_v)
	var n := int(GlobeSpec.of("verdance").get("hub_count", 10))
	live._prepare_wend(sea, n, live._shore_site(n), {})
	var home := live.grid.centers[p.hubs[0]]
	var dest := live.grid.centers[live._shore_cell]
	live.terrain = SphereTerrain.new(live.grid, map_seed)
	live.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	live.terrain.service_road(home, dest, 6.0, 34.0)
	var speed := SphereMotor.new().speed
	var direct := home.angle_to(dest)*live.terrain.R
	var prev := home
	var meters := 0.0
	var side := 0.0
	for i in 3:
		var pt := Ferry.spot(home,live.terrain.service_normal,live.terrain.R,i)
		meters += prev.angle_to(pt)*live.terrain.R
		print("F173 ",Ferry.catalog()[i].id," walking arrival s=",meters/speed)
		side += 2*absf(Ferry.OFFSETS[i])
		prev = pt
	meters += prev.angle_to(dest)*live.terrain.R
	print("F173 direct m=",direct," chain m=",meters," out/back m=",direct+side," extra s=",(meters-direct)/speed)
	assert_gt(meters,direct)
	assert_lt(meters,direct+side)
	for i in 3:
		assert_gt(absf(Ferry.OFFSETS[i]),3.0)
		assert_lt(absf(Ferry.OFFSETS[i]),52.0)
