extends RefCounted
## O027 diagnostic: for every hub, how far its Haul Bugs drive between the yard and the scale point
## (depot_points), on the production route() over the real grid. A Haul Bug's empty leg starts at
## the scale and its loaded leg ends there, so the yard-to-scale road is paid on every trip.

static func report(crew: Object, planet: String) -> void:
	var grid: SphereGrid = crew.get("grid")
	var hubs: PackedInt32Array = crew.get("hubs")
	var dps: Dictionary = crew.get("depot_points")
	for i: int in hubs.size():
		var h: int = hubs[i]
		var dp: Vector3 = crew.call("drop_dir", h)
		var dc: int = grid.cell_at(dp)
		var straight: float = grid.centers[h].angle_to(dp) * grid.radius_m
		var path: PackedInt32Array = crew.call("route", h, dc, "haul")
		var road := 0.0
		for k: int in range(1, path.size()):
			road += grid.distance_m(path[k - 1], path[k])
		var land: int = crew.call("land_cell", dc)
		var cells: SphereCells = crew.get("cells")
		var bands := [0, 0, 0, 0, 0, 0]
		var lim: float = float(crew.call("region_m"))
		for c: int in grid.cells_around(h, int(crew.get("rings")) + 6):
			var dm: float = grid.distance_m(c, h)
			if dm < lim and cells.is_dirty(c):
				bands[mini(5, int(dm / 50.0))] += 1
		print("[o027] GEOM %s hub %d dirty cells by 50 m band from the yard: %s" % [planet, i, str(bands)])
		print("[o027] GEOM %s hub %d cell %d scale %s: %.0f m straight, route %d cells %.0f m, scale cell %d state %d land_cell %d" % [planet, i, h,
			"set" if dps.has(h) else "hub centre", straight, path.size(), road, dc, int((crew.get("cells") as SphereCells).state[dc]), land])


## What a fresh cleaner of hub index `i` claims first, and why the near ground is passed over.
static func claims(crew: Object, i: int, n: int) -> void:
	var grid: SphereGrid = crew.get("grid")
	var cells: SphereCells = crew.get("cells")
	var h: int = (crew.get("hubs") as PackedInt32Array)[i]
	var start: int = grid.cells_around(h, 1)[1]
	var picks: Array = []
	for k: int in n:
		var c: int = crew.call("claim_dirty", start, h, -1, "clean", "probe%d" % k)
		picks.append([c, roundi(grid.distance_m(c, h)) if c >= 0 else -1])
	print("[o027] CLAIMS hub %d from cell %d: %s" % [i, start, str(picks)])
	var near := 0
	var reach := 0
	var lakeside := 0
	var flagged := 0
	var roads: Dictionary = crew.call("haul_land", h, -1)
	for c: int in grid.cells_around(h, 8):
		if grid.distance_m(c, h) < 100.0 and cells.is_dirty(c):
			near += 1
			reach += 1 if roads.has(c) else 0
			flagged += 1 if cells.has_flag(c, SphereCells.F_HUB) or cells.has_flag(c, SphereCells.F_SITE) else 0
			for nb: int in grid.neighbors(c):
				if cells.state[nb] == 5:
					lakeside += 1
					break
	var water := 0
	for c: int in grid.cells_around(h, 6):
		water += 1 if cells.state[c] == 5 else 0
	print("[o027] CLAIMS hub %d: %d dirty cells within 100 m, %d on its haul roads, %d beside a lake, %d hub/site flagged; %d lake cells within 6 rings; haul roads know %d cells" % [
		i, near, reach, lakeside, flagged, water, roads.size()])

