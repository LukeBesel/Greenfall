extends RefCounted
## The road between Bellford's two banks. The water hexes remain water for skimmers.
## The road joins two dry cells. Both live bots and distant records follow the same ramps.

var town: Bellford
var west: Dictionary = {}
var east: Dictionary = {}
var west_end: int
var east_end: int
var lanes: Dictionary = {}  # destination bank's end cell -> [entry, exit] unit directions
var ramps: Dictionary = {}
## [f035] destination bank's end cell -> [gate, entry, exit, run-out]. The gate lines a robot up with
## its own lane before the stretch it drives without looking; the run-out carries it clear of the
## railing ends and of the other lane's gate before it turns. `lanes` keeps its two deck points.
var roads: Dictionary = {}
var _radius: float
var _deck_dir: Vector3
var _deck_range_sq: float
var _pad: PackedInt32Array
var _grid: SphereGrid
var _dry: PackedByteArray  # the survey's water, read when the far maps are first needed
var _from_west: Dictionary = {}  # [f032] cell -> metres over dry ground from the west ramp, no bridge
var _from_east: Dictionary = {}
var _deck_m: float = 0.0


func _init(grid: SphereGrid, home: int, site: Bellford) -> void:
	town = site
	_grid = grid
	_radius = grid.radius_m
	for c: int in town.west_cells:
		west[c] = true
	for c: int in town.east_cells:
		east[c] = true
	west[home] = true
	# The landing pad and its buildings are excluded from bank percentages. The depot and
	# Bot Bay can sit in one of those neighbouring cells rather than the exact home cell.
	_pad = grid.cells_around(home, 2)
	var span := town.bridge
	var a := span.global_position
	var b := span.to_global(Vector3(span.length, span.deck_h(span.length), 0.0))
	west_end = grid.cell_at(a.normalized())
	east_end = grid.cell_at(b.normalized())
	west[west_end] = true
	east[east_end] = true
	_deck_dir = a.normalized()
	_deck_range_sq = pow((span.length + span.width) / _radius, 2.0)
	# Opposing traffic keeps to separate sides even when a Haul Bug becomes a record mid-span.
	var side := span.global_basis.z * minf(1.1, span.width * 0.17)
	lanes[east_end] = [(a + side).normalized(), (b + side).normalized()]
	lanes[west_end] = [(b - side).normalized(), (a - side).normalized()]
	for lane: Array in lanes.values():
		for point: Vector3 in lane:
			ramps[point] = true
	_lay_roads(span, side.length())
	var over: Array = lanes[east_end]
	_deck_m = (grid.centers[west_end].angle_to(over[0]) + (over[0] as Vector3).angle_to(over[1]) + (over[1] as Vector3).angle_to(grid.centers[east_end])) * _radius


## [f035] Measured with opposing streams on the real bridge (docs/fable/F035.md): 10 m back, 2.2 m
## out to the robot's own side and a 6 m run-out gave no railing clips in 384 trips.
const GATE_BACK_M: float = 10.0
const GATE_SIDE_M: float = 2.2
const RUN_OUT_M: float = 6.0


func _lay_roads(span: BellfordBridge, lane_m: float) -> void:
	var gate_w := span.to_global(Vector3(-GATE_BACK_M, 0.0, GATE_SIDE_M)).normalized()
	var gate_e := span.to_global(Vector3(span.length + GATE_BACK_M, 0.0, -GATE_SIDE_M)).normalized()
	var out_e := span.to_global(Vector3(span.length + RUN_OUT_M, 0.0, lane_m)).normalized()
	var out_w := span.to_global(Vector3(-RUN_OUT_M, 0.0, -lane_m)).normalized()
	roads[east_end] = [gate_w, lanes[east_end][0], lanes[east_end][1], out_e]
	roads[west_end] = [gate_e, lanes[west_end][0], lanes[west_end][1], out_w]
	# A robot must reach these exactly, like the deck points: pull_path stops at them and the
	# crew's "close enough" rule skips them.
	for point: Vector3 in [gate_w, gate_e, out_e, out_w]:
		ramps[point] = true


## The whole crossing towards `end_cell`'s bank, in driving order. A cell that is not a bridge
## end has none.
func road(end_cell: int) -> Array:
	return roads.get(end_cell, [])


func crosses(a: int, b: int) -> bool:
	if (east.has(a) and (west.has(b) or _pad.has(b))) or (east.has(b) and (west.has(a) or _pad.has(a))):
		return true
	# [f032] The bank lists stop at the town's edge (430 m), the river does not. Past them, ask the ground.
	if _listed(a) and _listed(b):
		return false
	return _far_crosses(a, b)


func includes(c: int) -> bool:
	return west.has(c) or east.has(c)


## Every job across the river has the same approach up to the far ramp.
## A block opposite the robot can be a long drive back along the other shore.
func search_from(cell: int, bank: Dictionary, over_water: bool) -> int:
	var exit := east_end if bank.has(east_end) else west_end
	# A save midspan records the water hex below the deck.
	return exit if over_water or crosses(cell, exit) else cell


## Estimate a haul along the actual lane. Avoid running A* for every loose bale.
func distance_m(a: int, start: Vector3, b: int, finish: Vector3) -> float:
	if not crosses(a, b):
		# [f032] A straight line over the river read as little as a third of the walk round it.
		return maxf(start.angle_to(finish) * _radius, _land_floor(a, b))
	var lane: Array = lanes[east_end if east.has(b) else west_end]
	var entry: Vector3 = lane[0]
	var exit: Vector3 = lane[1]
	return (start.angle_to(entry) + entry.angle_to(exit) + exit.angle_to(finish)) * _radius


func on_deck(d: Vector3) -> bool:
	return d.distance_squared_to(_deck_dir) < _deck_range_sq and Bellford.bridge_fixed() and town.bridge.on_deck(d * _radius)


func ground(d: Vector3) -> Vector3:
	var p := town.bridge.to_local(d * _radius)
	p.y = town.bridge.deck_h(p.x)
	return town.bridge.to_global(p)


## Once the bridge opens, the crew tackles the newly accessible town before wandering
## farther out on the starting bank. An explicit Command order always takes priority.
func preferred() -> Dictionary:
	if not Bellford.bridge_fixed():
		return west if float(town.shares["west"]) < town.west_needed() else {}
	var goal := town.bank_goal()
	if float(town.shares["east"]) < goal:
		return east
	if float(town.shares["west"]) < goal:
		return west
	return {}


## The saved regional estimate and play-time catch-up use identical reachable ground.
func region(ordinary: PackedInt32Array) -> PackedInt32Array:
	var repaired := Bellford.bridge_fixed()
	var accessible := preferred().duplicate()
	for c: int in ordinary:
		if repaired or not east.has(c):
			accessible[c] = true
	accessible.merge(west)
	if repaired:
		accessible.merge(east)
	return PackedInt32Array(accessible.keys())


# --- [f032] Beyond the bank lists ---------------------------------------------------------------
# west / east hold the surveyed town (city_r_m round the yard, plus the east town). The Wend runs
# on past both, and its two banks join again round its ends: 2,364 dry cells within 900 m of the
# yard lie east of the river outside the lists, 4 to 7 times further by land than by the bridge.
# For those crosses() said "same bank": the crew searched for a walk round the river until its
# budget ran out and found no route, bridge open or not, and a haul was scored on the straight
# line over the water. Two maps settle it: the walk over dry ground from each ramp to every
# cell, the bridge shut. Built once, the first time a cell outside the lists is asked about.

## How far from the bridge the maps reach (m). Past it the lists' old answer stands.
const FAR_REACH_M: float = 1500.0


func _listed(c: int) -> bool:
	return west.has(c) or east.has(c) or _pad.has(c)


func _far_maps() -> bool:
	if not _from_west.is_empty():
		return true
	var cells: SphereCells = town.so.globe.cells if town != null and town.so != null and town.so.globe != null else null
	if cells == null:
		return false
	_dry = cells.state
	_from_west = _walk_from(west_end)
	_from_east = _walk_from(east_end)
	return true


## Metres over dry ground from `src` to each cell within FAR_REACH_M of the bridge (Dijkstra, hex centres).
func _walk_from(src: int) -> Dictionary:
	var dist: Dictionary = {src: 0.0}
	var done: Dictionary = {}
	var hd := PackedFloat64Array([0.0])
	var hc := PackedInt32Array([src])
	var lim: float = FAR_REACH_M / _radius
	while not hc.is_empty():
		var d: float = hd[0]
		var c: int = hc[0]
		var n: int = hd.size() - 1
		var ld: float = hd[n]
		var lc: int = hc[n]
		hd.resize(n)
		hc.resize(n)
		if n > 0:
			var i: int = 0
			while true:
				var l: int = i * 2 + 1
				if l >= n:
					break
				var m: int = l + 1 if l + 1 < n and hd[l + 1] < hd[l] else l
				if hd[m] >= ld:
					break
				hd[i] = hd[m]
				hc[i] = hc[m]
				i = m
			hd[i] = ld
			hc[i] = lc
		if done.has(c):
			continue
		done[c] = true
		for k: int in _grid.nbr_count[c]:
			var nb: int = _grid.nbr[c * SphereGrid.MAX_N + k]
			if done.has(nb) or _dry[nb] == 5 or _deck_dir.angle_to(_grid.centers[nb]) > lim:
				continue
			var nd: float = d + _grid.centers[c].angle_to(_grid.centers[nb]) * _radius
			if nd < float(dist.get(nb, INF)):
				dist[nb] = nd
				var j: int = hd.size()
				hd.append(nd)
				hc.append(nb)
				while j > 0:
					var p: int = (j - 1) >> 1
					if hd[p] <= nd:
						break
					hd[j] = hd[p]
					hc[j] = hc[p]
					j = p
				hd[j] = nd
				hc[j] = nb
	return dist


## The least any walk a -> b over dry ground can be, the bridge shut (0 when unknown): each ramp
## is a landmark, and a walk cannot be shorter than the difference of the two walks to it.
func _land_floor(a: int, b: int) -> float:
	if _listed(a) and _listed(b) and (west.has(a) or _pad.has(a)) == (west.has(b) or _pad.has(b)):
		return 0.0  # two cells of one surveyed bank: the straight line, as before
	if not _far_maps() or not (_from_west.has(a) and _from_west.has(b) and _from_east.has(a) and _from_east.has(b)):
		return 0.0
	return maxf(absf(float(_from_west[a]) - float(_from_west[b])), absf(float(_from_east[a]) - float(_from_east[b])))


## The bank a cell belongs to by the ground: the ramp it is nearer to on foot. +1 east, -1 west, 0 unknown.
func bank_of(c: int) -> int:
	if east.has(c):
		return 1
	if west.has(c) or _pad.has(c):
		return -1
	if not _far_maps() or not (_from_west.has(c) and _from_east.has(c)):
		return 0
	return 1 if float(_from_east[c]) < float(_from_west[c]) else -1


## Metres a -> b by the bridge: walk to the near ramp, the deck, walk on. INF when unknown.
func via_bridge_m(a: int, b: int) -> float:
	if not _far_maps() or not (_from_west.has(a) and _from_east.has(a) and _from_west.has(b) and _from_east.has(b)):
		return INF
	return minf(float(_from_west[a]) + float(_from_east[b]), float(_from_east[a]) + float(_from_west[b])) + _deck_m


## Two cells of which one at least lies outside the lists: the bridge is their road when they are
## on different banks and no walk round the river can beat it.
func _far_crosses(a: int, b: int) -> bool:
	var ba: int = bank_of(a)
	var bb: int = bank_of(b)
	if ba == 0 or bb == 0 or ba == bb:
		return false
	return via_bridge_m(a, b) < _land_floor(a, b)
