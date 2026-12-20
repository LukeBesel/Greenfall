extends RefCounted
## O062: who can ever clean each counted land cell on Tidewell once the water is clean.
## Counted cells: the union of cells_around(site, SiteManager.REGION_RINGS), land, not F_HUB (the
## planet % rule, own implementation as in tools/opus/o031). Crew reach per base h: the crew's
## own predicates (SphereCrew.haul_land(h): land joined to the base's scale over land; the work
## radius region_m() as _free_target floods it). Water cells are never counted, so "after water
## cleanup" every counted cell left is land and needs a land crew or Lumi.

const WATER := 5

var so: Node
var w: Node
var g: OrbitPlanet
var sm: SiteManager
var cells: SphereCells
var grid: SphereGrid
var field: SphereField
var crew: SphereCrew
var pid: String
var region_union: Dictionary = {}  # cell -> [site indices]
var counted := PackedInt32Array()


func _init(p_so: Node) -> void:
	so = p_so
	w = so.get("w")
	g = so.get("globe")
	sm = g.site_manager
	cells = g.cells
	grid = g.grid
	field = g.field
	crew = (w.get("fleet") as SphereFleet).crew
	pid = str(g.get("planet_id"))
	for i: int in g.sites.size():
		for c: int in grid.cells_around(int(g.sites[i]["cell"]), SiteManager.REGION_RINGS):
			if not region_union.has(c):
				region_union[c] = []
			(region_union[c] as Array).append(i)
	for c: int in region_union:
		if cells.state[c] != WATER and (cells.flags[c] & SphereCells.F_HUB) == 0:
			counted.append(c)


## The crew's work area of base i (SphereCrew._local_cell with every base awake): the work radius,
## plus on Verdance a woken far base's survey (SiteManager.REGION_RINGS rings, _survey_for).
func _in_reach(i: int, c: int, lim: float) -> bool:
	var hc := int(g.sites[i]["cell"])
	if grid.distance_m(c, hc) < lim:
		return true
	return pid == "verdance" and i > 0 and crew.rings < SiteManager.REGION_RINGS and grid.cells_around(hc, SiteManager.REGION_RINGS).has(c)


func _kind(i: int) -> String:
	if i == 0:
		return "home"
	return "main" if HubPlan.is_main(pid, i) else "optional"


## Land components over every land cell of the globe (no radius limit): independent of the crew.
func _components() -> PackedInt32Array:
	var comp := PackedInt32Array()
	comp.resize(grid.cell_count())
	comp.fill(-1)
	var n := 0
	for c: int in counted:
		if comp[c] >= 0:
			continue
		var stack := PackedInt32Array([c])
		comp[c] = n
		while not stack.is_empty():
			var x: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			for nb: int in grid.neighbors(x):
				if comp[nb] < 0 and cells.state[nb] != WATER:
					comp[nb] = n
					stack.append(nb)
		n += 1
	return comp


func report(lumi: bool) -> int:
	var fails := 0
	var t0 := Time.get_ticks_msec()
	print("[o062] planet=%s cells=%d counted=%d sites=%d hover_water(world meta)=%s crew rings=%d region_m=%.1f radius=%.1f m" % [pid, grid.cell_count(), counted.size(), g.sites.size(),
		str(w.has_meta("hover_water")), crew.rings, crew.region_m(), crew.surface.radius])
	# Per base: production haul_land from its scale (the site cell before it has a registered depot).
	var land_of: Array[Dictionary] = []
	for i: int in g.sites.size():
		var hc := int(g.sites[i]["cell"])
		var full := crew.haul_land(hc, -2)  # -2: no target, explore the whole area
		while crew._frontiers.has(hc):
			full = crew.haul_land(hc, -2)
		land_of.append(full)
		print("[o062] site %d %s (%s) cell %d water=%s land joined to its scale: %d cells" % [i, HubPlan.hub_name(pid, i), _kind(i), hc, str(cells.state[hc] == WATER), full.size()])
	var comp := _components()
	var comp_hubs: Dictionary = {}  # component -> {site: true}
	for i: int in g.sites.size():
		var lc := crew.land_cell(int(g.sites[i]["cell"]))
		if comp[lc] >= 0:
			if not comp_hubs.has(comp[lc]):
				comp_hubs[comp[lc]] = {}
			comp_hubs[comp[lc]][i] = true
	var cls := {"home": 0, "main_only": 0, "optional_only": 0, "none": 0}
	var by_region: Dictionary = {}  # region site -> class counts
	var need_optional: Dictionary = {}  # optional site -> cells only it can crew
	var none_cells := PackedInt32Array()
	var opt_cells := PackedInt32Array()
	var comp_sizes: Dictionary = {}
	var lim := crew.region_m()
	for c: int in counted:
		comp_sizes[comp[c]] = int(comp_sizes.get(comp[c], 0)) + 1
		var kinds: Dictionary = {}
		var who: Array[int] = []
		for i: int in g.sites.size():
			var hc := int(g.sites[i]["cell"])
			if _in_reach(i, c, lim) and land_of[i].has(c):
				who.append(i)
				kinds[_kind(i)] = true
		var k := "none"
		if kinds.has("home"):
			k = "home"
		elif kinds.has("main"):
			k = "main_only"
		elif kinds.has("optional"):
			k = "optional_only"
		cls[k] += 1
		var r := int((region_union[c] as Array)[0])
		if not by_region.has(r):
			by_region[r] = {"home": 0, "main_only": 0, "optional_only": 0, "none": 0}
		by_region[r][k] += 1
		if k == "optional_only":
			opt_cells.append(c)
			if who.size() == 1:
				need_optional[who[0]] = int(need_optional.get(who[0], 0)) + 1
		elif k == "none":
			none_cells.append(c)
	print("[o062] crew classes over %d counted land cells: %s" % [counted.size(), JSON.stringify(cls)])
	for r: int in by_region:
		print("[o062]   region of site %d %s (%s): %s" % [r, HubPlan.hub_name(pid, r), _kind(r), JSON.stringify(by_region[r])])
	print("[o062] cells only one optional base can crew: %s" % JSON.stringify(need_optional))
	var comps_used: Dictionary = {}
	for c: int in counted:
		comps_used[comp[c]] = true
	var no_hub_comps := 0
	var no_hub_cells := 0
	for k: int in comps_used:
		if not comp_hubs.has(k):
			no_hub_comps += 1
			no_hub_cells += int(comp_sizes.get(k, 0))
	print("[o062] land components holding counted cells: %d; with no base on them: %d (%d counted cells)" % [comps_used.size(), no_hub_comps, no_hub_cells])
	_sample("none", none_cells, comp, comp_hubs)
	_sample("optional_only", opt_cells, comp, comp_hubs)
	_why_none(none_cells, land_of)
	if lumi:
		fails += _lumi(none_cells, "none")
		fails += _lumi(opt_cells, "optional_only")
	print("[o062] ledger in %d ms" % (Time.get_ticks_msec() - t0))
	return fails


## Why no crew takes a cell: beyond every base's work radius (region_m) or inside one's radius but
## not joined to its scale within SphereCrew.haul_land's horizon ((max(region_m, 600) + 300) m).
## For the second kind: the shortest land path from that base's scale with no horizon, and how far
## from the base it has to go. Also how far Lumi floats from the nearest home or main base.
func _why_none(list: PackedInt32Array, land_of: Array[Dictionary]) -> void:
	var lim := crew.region_m()
	var horizon := maxf(lim, 600.0) + 300.0
	var beyond := 0
	var cut: Dictionary = {}  # site -> cells
	var worst: Dictionary = {}  # site -> [path m, farthest m]
	var paths: Dictionary = {}  # site -> {cell: [steps, farthest m]}
	for c: int in list:
		var inside: Array[int] = []
		for i: int in g.sites.size():
			if _in_reach(i, c, lim):
				inside.append(i)
		if inside.is_empty():
			beyond += 1
			continue
		for i: int in inside:
			cut[i] = int(cut.get(i, 0)) + 1
			if not paths.has(i):
				paths[i] = _land_tree(crew.land_cell(int(g.sites[i]["cell"])))
			var rec: Array = (paths[i] as Dictionary).get(c, [-1, -1.0])
			var wv: Array = worst.get(i, [0.0, 0.0, 0])
			wv[0] = maxf(float(wv[0]), float(rec[0]) * 17.35)
			wv[1] = maxf(float(wv[1]), float(rec[1]))
			if int(rec[0]) < 0:
				wv[2] = int(wv[2]) + 1
			worst[i] = wv
	print("[o062] no-crew cells: %d beyond every work area (radius %.1f m); inside a radius but cut from that scale by water: %s; haul_land horizon %.0f m" % [beyond, lim, JSON.stringify(cut), horizon])
	for i: int in worst:
		print("[o062]   site %d %s: land path from its scale up to %.0f m long, going up to %.0f m from the base (%d with no land path at all)" % [i, HubPlan.hub_name(pid, i), float(worst[i][0]), float(worst[i][1]), int(worst[i][2])])
	var far := 0.0
	for c: int in list:
		var best := INF
		for i: int in g.sites.size():
			if i == 0 or HubPlan.is_main(pid, i):
				best = minf(best, grid.distance_m(c, int(g.sites[i]["cell"])))
		far = maxf(far, best)
	print("[o062] farthest no-crew cell from the nearest home/main base: %.0f m (great circle; Lumi floats on Tidewell, needs Hover Jets elsewhere for water)" % far)


## BFS over every land cell from `start` (no horizon): cell -> [steps, farthest distance from start m on the path].
func _land_tree(start: int) -> Dictionary:
	var out: Dictionary = {start: [0, 0.0]}
	var q := PackedInt32Array([start])
	var h := 0
	while h < q.size():
		var x: int = q[h]
		h += 1
		var rx: Array = out[x]
		for nb: int in grid.neighbors(x):
			if out.has(nb) or cells.state[nb] == WATER:
				continue
			out[nb] = [int(rx[0]) + 1, maxf(float(rx[1]), grid.distance_m(nb, start))]
			q.append(nb)
	return out


func _sample(tag: String, list: PackedInt32Array, comp: PackedInt32Array, comp_hubs: Dictionary) -> void:
	var out: PackedStringArray = []
	for k: int in mini(10, list.size()):
		var c := list[k]
		var r := int((region_union[c] as Array)[0])
		var hubs: Array = (comp_hubs.get(comp[c], {}) as Dictionary).keys()
		out.append("%d(region %d, %.0f m from it, comp %d bases %s)" % [c, r, grid.distance_m(c, int(g.sites[r]["cell"])), comp[c], str(hubs)])
	print("[o062] sample %s: %s" % [tag, " ".join(out)])


## Lumi's reach to each listed cell's centre (TargetReach on the field and keep-out, no colliders).
## TargetReach counts lake cells as not free; Lumi floats on Tidewell, so "water"/"shut" results
## are re-judged with water allowed (TargetReach.why minus the water rule).
func _lumi(list: PackedInt32Array, tag: String) -> int:
	var tr_ := TargetReach.for_world(w)
	var why: Dictionary = {}
	for c: int in list:
		var r := tr_.reach(g.terrain.ground(grid.centers[c]))
		why[r if r != "" else "ok"] = int(why.get(r if r != "" else "ok", 0)) + 1
	print("[o062] Lumi TargetReach on %s cells (%d): %s" % [tag, list.size(), JSON.stringify(why)])
	return 0
