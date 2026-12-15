extends RefCounted
## [F046] Pickup order by the road a Haul Bug really drives, not the straight line.
##
## SphereCrew._haul_score() measures a bale by the great-circle distance. On a concave bank
## (an inlet, a horseshoe lake) the "nearest" bale is then the one across the water, and a
## loaded driver sees a far-bank bale as a small detour. This module measures the same score
## over land: the straight line where no lake hex lies between the two points, else the
## shortest way over the land hexes (the graph of SphereCrew.haul_land: every hex that is not
## lake). A bale no land way leads to scores INF and is never picked.
##
## Callable against a live SphereCrew. Not wired into the game: the integration point is the
## non-road branch of SphereCrew._haul_score (docs/fable/F046.md has the diff).

const SphereCrewScript := preload("res://robots/sphere/sphere_crew.gd")

## Fields kept (one per source hex: the scale, and the hexes drivers start their searches from).
const FIELDS_KEPT: int = 8
## A field stops this far past the farthest point asked for (a detour round a lake end).
const FIELD_MARGIN_M: float = 450.0
const SAMPLE_M: float = 6.0

var crew: SphereCrewScript
## Counters for the harness: fields built, hexes flooded, straight lines kept.
var built: int = 0
var flooded: int = 0
var straight_kept: int = 0
var flood_usec: int = 0
var worst_usec: int = 0
var _fields: Dictionary = {}  # source hex -> {"m": {hex: metres}, "used": int}
var _use: int = 0


func _init(p_crew: SphereCrewScript) -> void:
	crew = p_crew


## True when a lake hex lies on the straight line between two points.
func water_between(a: Vector3, b: Vector3, hint: int = -1) -> bool:
	var grid := crew.grid
	var span: float = a.angle_to(b) * crew.surface.radius
	var steps: int = maxi(1, int(ceil(span / SAMPLE_M)))
	var c: int = hint if hint >= 0 else grid.cell_at(a)
	for i: int in steps + 1:
		c = grid.cell_at_from(a.slerp(b, float(i) / steps).normalized(), c)
		if crew.cells.state[c] == 5:
			return true
	return false


## Metres over land from every hex to `source`, out to `reach_m` from it (flooded once, kept).
func field(source: int, reach_m: float) -> Dictionary:
	var entry: Dictionary = _fields.get(source, {})
	_use += 1
	if not entry.is_empty() and float(entry["reach"]) >= reach_m:
		entry["used"] = _use
		return entry["m"]
	if _fields.size() >= FIELDS_KEPT and not _fields.has(source):
		var oldest: int = -1
		for k: int in _fields:
			if oldest < 0 or int(_fields[k]["used"]) < int(_fields[oldest]["used"]):
				oldest = k
		_fields.erase(oldest)
	var t0: int = Time.get_ticks_usec()
	var grid := crew.grid
	var state := crew.cells.state
	var lim: float = reach_m / crew.surface.radius
	var o: Vector3 = grid.centers[source]
	# Hex steps differ by a few percent on the globe: a frontier ordered by metres (a small
	# binary heap), not by hops, so the figure is the real shortest way over hex centres.
	var m: Dictionary = {source: 0.0}
	var heap: Array[Vector2] = [Vector2(0.0, source)]
	while not heap.is_empty():
		var top: Vector2 = _pop(heap)
		var c: int = int(top.y)
		if top.x > float(m[c]) + 0.001:
			continue
		flooded += 1
		for k: int in grid.nbr_count[c]:
			var nb: int = grid.nbr[c * SphereGrid.MAX_N + k]
			if state[nb] == 5 or o.angle_to(grid.centers[nb]) > lim:
				continue
			if crew.crossing != null and not _bank_open(c, nb):
				continue
			var d: float = top.x + grid.centers[c].angle_to(grid.centers[nb]) * crew.surface.radius
			if d < float(m.get(nb, INF)) - 0.001:
				m[nb] = d
				_push(heap, Vector2(d, nb))
	built += 1
	var spent: int = Time.get_ticks_usec() - t0
	flood_usec += spent
	worst_usec = maxi(worst_usec, spent)
	_fields[source] = {"m": m, "reach": reach_m, "used": _use}
	return m


## The Wend is crossed on the bridge only (SphereCrew.haul_land's rule); Bellford's own road
## distances stay with BellfordRoute, this only keeps a flood from wading across.
func _bank_open(a: int, b: int) -> bool:
	return crew.crossing.east.has(a) == crew.crossing.east.has(b)


## Metres a hauler drives between two points: straight where the line is dry, else over land.
## INF when no land way joins them.
func land_m(from_cell: int, from: Vector3, to_cell: int, to: Vector3) -> float:
	var straight: float = from.angle_to(to) * crew.surface.radius
	if from_cell == to_cell or not water_between(from, to, from_cell):
		straight_kept += 1
		return straight
	var a: int = crew.land_cell(from_cell)
	var b: int = crew.land_cell(to_cell)
	# Flood from the end more searches share: the bale end changes per bale, the driver's
	# hex and the scale's hex are asked about again for every bale on the list. Callers put
	# that end first; a field already kept for the other end is used as it is.
	var reach: float = straight + FIELD_MARGIN_M
	if not _fields.has(a) and _fields.has(b) and float(_fields[b]["reach"]) >= reach:
		var back: Dictionary = field(b, reach)
		return maxf(straight, float(back[a])) if back.has(a) else INF
	var m: Dictionary = field(a, reach)
	if not m.has(b):
		return INF
	return maxf(straight, float(m[b]))


## SphereCrew._haul_score() with land metres (same terms, same constants, lower is better).
func score(u: Dictionary, here: int, bale: Dictionary, aboard: int, taken: Array[Vector3]) -> float:
	var grid := crew.grid
	var bc: int = int(bale["cell"])
	var bot: SphereBot = u.get("bot")
	var me: Vector3 = bot.dir if bot else grid.centers[here]
	var bd: Vector3 = bale.get("dir", grid.centers[bc])
	var hub := int(u["hub"])
	var s: float = land_m(here, me, bc, bd)
	if s == INF:
		return INF
	if aboard > 0:
		var home: Vector3 = crew.drop_dir(hub)
		var hc: int = grid.cell_at(home)
		if bot != null and s < SphereCrewScript.ARRIVE_M:
			s -= SphereCrewScript.ARRIVE_M
		else:
			s += land_m(hc, home, bc, bd) - land_m(hc, home, here, me)
	for t: Vector3 in taken:
		if t.angle_to(bd) * crew.surface.radius < SphereCrewScript.SPREAD_M:
			s += SphereCrewScript.SPREAD_COST_M
			break
	return s


## The reachable pickup queue for one driver, best first: every free bale its base may haul,
## with the straight and the land distance (what the Command view or a probe can show).
func queue(u: Dictionary) -> Array[Dictionary]:
	var here: int = crew.unit_cell(u)
	var me: Vector3 = crew.unit_dir(u)
	var carry: Array = u["carry"]
	var taken: Array[Vector3] = []
	for o: Dictionary in crew.bales:
		if str(o["claimed"]) != "" and str(o["claimed"]) != str(u["name"]):
			taken.append(o.get("dir", crew.grid.centers[int(o["cell"])]))
	var out: Array[Dictionary] = []
	for b: Dictionary in crew.bales:
		if str(b["claimed"]) != "" or not crew.can_pick_up_bale(int(u["hub"]), int(b["cell"])):
			continue
		var bd: Vector3 = b.get("dir", crew.grid.centers[int(b["cell"])])
		var s: float = score(u, here, b, carry.size(), taken)
		if s == INF:
			continue
		out.append({"id": int(b["id"]), "score": s, "straight_m": me.angle_to(bd) * crew.surface.radius,
			"land_m": land_m(here, me, int(b["cell"]), bd)})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return float(x["score"]) < float(y["score"]) or (float(x["score"]) == float(y["score"]) and int(x["id"]) < int(y["id"])))
	return out


## Lakes do not move, buildings do not matter to this graph: only a bridge opening does.
func forget() -> void:
	_fields.clear()


static func _push(heap: Array[Vector2], v: Vector2) -> void:
	heap.append(v)
	var i: int = heap.size() - 1
	while i > 0:
		var p: int = (i - 1) >> 1
		if heap[p].x <= heap[i].x:
			break
		var t: Vector2 = heap[p]
		heap[p] = heap[i]
		heap[i] = t
		i = p


static func _pop(heap: Array[Vector2]) -> Vector2:
	var top: Vector2 = heap[0]
	var last: Vector2 = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var i: int = 0
		while true:
			var l: int = 2 * i + 1
			var r: int = l + 1
			var s: int = i
			if l < heap.size() and heap[l].x < heap[s].x:
				s = l
			if r < heap.size() and heap[r].x < heap[s].x:
				s = r
			if s == i:
				break
			var t: Vector2 = heap[s]
			heap[s] = heap[i]
			heap[i] = t
			i = s
	return top
