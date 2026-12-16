extends GutTest
const Ferry := preload("res://systems/field_relics.gd")

func dry(g: SphereGrid, p: PlanetData, src: int) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(g.cell_count())
	var q := PackedInt32Array([src])
	if p.state[src] == 5: return seen
	seen[src] = 1
	var i := 0
	while i < q.size():
		var a := q[i]
		i += 1
		for k in g.nbr_count[a]:
			var b := g.nbr[a*6+k]
			if not seen[b] and p.state[b] != 5:
				seen[b] = 1
				q.append(b)
	return seen

func test_two_approaches() -> void:
	for map_seed in [4471,4472,4473,4474,4475,4476,4477,4478,4479,4480]:
		check_trail(map_seed)

func check_trail(map_seed: int) -> void:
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
	if live._shore_cell < 0:
		print("F171 no shore ",map_seed)
		return
	var dest := live.grid.centers[live._shore_cell]
	live.terrain = SphereTerrain.new(live.grid, map_seed)
	live.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	live.terrain.service_road(home, dest, 6.0, 34.0)
	var outbound := dry(live.grid,p,p.hubs[0])
	var end := live._shore_cell
	var gap := dest.angle_to(live.grid.centers[end]) if outbound[end] else INF
	for k in live.grid.cell_count():
		if outbound[k] and dest.angle_to(live.grid.centers[k]) < gap:
			gap = dest.angle_to(live.grid.centers[k])
			end = k
	print("F171 endpoint ",map_seed," original=",live._shore_cell," approach=",end," gap_m=",gap*live.terrain.R)
	var inbound := dry(live.grid,p,end)
	for i in 3:
		var point := Ferry.spot(home,live.terrain.service_normal,live.terrain.R,i)
		var c := live.grid.cell_at_exact(point.normalized())
		var fix := c
		var best := INF
		for j in live.grid.cell_count():
			if not (outbound[j] and inbound[j]): continue
			var d := point.angle_to(live.grid.centers[j])*live.terrain.R
			if d < best:
				best = d
				fix = j
		print("F171 ",map_seed," ",i," cell=",c," dry=",outbound[c],inbound[c]," fallback=",fix," shift=",best)
		assert_true(outbound[fix] == 1 and inbound[fix] == 1)
		assert_ne(int(p.state[fix]),5)
