extends Node
## Dev: prints Verdance's hub sites, how far each is from base 1, and the water round each
## (lake cells within 60/120/200/300 m, and the size of the biggest water body touching 400 m).
## godot --headless --path . res://tools/journey/site_probe.tscn

func _ready() -> void:
	var t0: int = Time.get_ticks_msec()
	var f: int = GlobeSpec.VERDANCE_FREQ
	var grid := SphereGrid.for_freq(f, GlobeSpec.HEX_M)
	var lv: int = SphereGrid.level_of_freq(f)
	var planet := PlanetData.new(4471, lv, GlobeSpec.HEX_M) if lv >= 0 else PlanetData.new(4471, 0, GlobeSpec.HEX_M, GeoSphere.from_grid(grid))
	planet.generate()
	var se: PackedFloat32Array = planet.elevation.duplicate()
	se.sort()
	if not "--old" in OS.get_cmdline_user_args():
		print("[probe] dried %d lake hexes round home" % JourneyGround.dry_home(planet, planet.hubs[0], se[int(se.size() * 0.25)]))
	print("[probe] survey %d ms" % (Time.get_ticks_msec() - t0))
	var op := OrbitPlanet.new()
	op.grid = grid
	op.planet = planet
	op.terrain = SphereTerrain.new(grid, 4471)
	op.shore_v = 0 if "--old" in OS.get_cmdline_user_args() else JourneyGround.VERSION
	if op.shore_v >= 4:
		op._prepare_wend(se[int(se.size() * 0.25)], 10, op._shore_site(10), {})
	op.cells = SphereCells.new(planet.cell_count())
	op.cells.state = planet.state.duplicate()
	op.cells.junk = planet.junk.duplicate()
	op.cells.biome = planet.biome.duplicate()
	op._place_hubs(10, false)
	print("[probe] stats %s" % op.stats)
	var R: float = grid.radius_m
	print("[probe] R %.0f m, cells %d, water %d" % [R, grid.cell_count(), _count_water(planet)])
	var body: PackedInt32Array = _bodies(grid, planet)
	var sizes: Dictionary = {}
	for c: int in grid.cell_count():
		if body[c] >= 0:
			sizes[body[c]] = int(sizes.get(body[c], 0)) + 1
	var c0: int = int(op.sites[0]["cell"])
	for s: Dictionary in op.sites:
		var c: int = int(s["cell"])
		var line: String = "[probe] site %d cell %d  %.0f m from base 1, city %d" % [int(s["index"]), c, grid.centers[c].angle_to(grid.centers[c0]) * R, planet.city[c]]
		for r: float in [60.0, 120.0, 200.0, 300.0]:
			var w: int = 0
			for k: int in grid.cells_within(grid.centers[c], r, c):
				if planet.state[k] == PlanetData.State.WATER:
					w += 1
			line += "  w<%d: %d" % [int(r), w]
		var big: int = 0
		var near_m: float = INF
		for k: int in grid.cells_within(grid.centers[c], 600.0, c):
			if body[k] >= 0:
				big = maxi(big, int(sizes[body[k]]))
				near_m = minf(near_m, grid.centers[k].angle_to(grid.centers[c]) * R)
		line += "  nearest water %.0f m, biggest body in 600 m: %d cells" % [near_m, big]
		if int(s["index"]) == op._shore_site(op.sites.size()):
			line += "  walk over land (hex steps) %.0f m" % land_path_m(grid, planet, c0, c)
			var wet: Array = []
			for k: int in 200:
				var d: Vector3 = grid.centers[c0].slerp(grid.centers[c], k / 199.0)
				if planet.state[grid.cell_at(d)] == PlanetData.State.WATER:
					wet.append(int(k / 199.0 * grid.centers[c0].angle_to(grid.centers[c]) * R))
			line += "  water on the straight line at m: %s" % str(wet)
		print(line, " dir ", grid.centers[c])
	var top: Array = sizes.keys()
	top.sort_custom(func(a: int, b: int) -> bool: return int(sizes[a]) > int(sizes[b]))
	for i: int in mini(8, top.size()):
		var b: int = int(top[i])
		var best: float = INF
		for k: int in grid.cell_count():
			if body[k] == b:
				best = minf(best, grid.centers[k].angle_to(grid.centers[c0]) * R)
		print("[probe] water body %d: %d cells (%.2f km2), nearest to base 1 %.0f m" % [b, sizes[b], sizes[b] * 259.8 / 1e6, best])
	op.free()
	get_tree().quit()


func _count_water(p: PlanetData) -> int:
	var n: int = 0
	for s: int in p.state:
		if s == PlanetData.State.WATER:
			n += 1
	return n


func _bodies(grid: SphereGrid, p: PlanetData) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(grid.cell_count())
	out.fill(-1)
	var id: int = 0
	for c: int in grid.cell_count():
		if out[c] >= 0 or p.state[c] != PlanetData.State.WATER:
			continue
		var q: Array[int] = [c]
		out[c] = id
		while not q.is_empty():
			var k: int = q.pop_back()
			for j: int in grid.neighbors(k):
				if out[j] < 0 and p.state[j] == PlanetData.State.WATER:
					out[j] = id
					q.append(j)
		id += 1
	return out


## Walk length over land (hex steps x 17.3 m) from a to b, -1 if water cuts it off.
static func land_path_m(g: SphereGrid, p: PlanetData, a: int, b: int) -> float:
	var prev: Dictionary = {a: -1}
	var q: Array[int] = [a]
	var head: int = 0
	var lim: float = g.centers[a].angle_to(g.centers[b]) * 1.6 + 0.05
	while head < q.size():
		var k: int = q[head]
		head += 1
		if k == b:
			var n: int = 0
			while prev[k] != -1:
				k = prev[k]
				n += 1
			return n * 17.3
		for j: int in g.neighbors(k):
			if prev.has(j) or p.state[j] == PlanetData.State.WATER:
				continue
			if g.centers[j].angle_to(g.centers[a]) > lim:
				continue
			prev[j] = k
			q.append(j)
	return -1.0
