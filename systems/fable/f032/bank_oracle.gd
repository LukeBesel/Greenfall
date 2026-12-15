extends RefCounted
## [f032] A shortest-reachable reference for routes between Bellford's two banks.
##
## Dijkstra over dry hexes (centre to centre), with the bridge as one edge between the two ramp
## cells when it is open. No bank lists, no straight lines: only what ground and deck allow. Used
## to judge BellfordRoute's and SphereCrew.route's choices; not used in play.

var grid: SphereGrid
var state: PackedByteArray
var west_end: int
var east_end: int
var deck_m: float
## Cells further than this from `centre` are outside the reference (m).
var reach_m: float
var centre: Vector3


func _init(p_grid: SphereGrid, p_state: PackedByteArray, p_west_end: int, p_east_end: int, lanes: Dictionary, p_centre: Vector3, p_reach_m: float = 1500.0) -> void:
	grid = p_grid
	state = p_state
	west_end = p_west_end
	east_end = p_east_end
	centre = p_centre
	reach_m = p_reach_m
	# Centre of the west ramp cell, onto the lane, along the deck, to the centre of the east one.
	var lane: Array = lanes[east_end]
	deck_m = (grid.centers[west_end].angle_to(lane[0]) + (lane[0] as Vector3).angle_to(lane[1]) + (lane[1] as Vector3).angle_to(grid.centers[east_end])) * grid.radius_m


func dry(c: int) -> bool:
	return state[c] != 5


## Metres from `src` to every dry cell it can reach inside the reference: {cell: metres}.
## `bridge_open`: the deck is an edge. `prev` (optional) receives {cell: the cell before it}.
func distances(src: int, bridge_open: bool, prev: Dictionary = {}) -> Dictionary:
	var dist: Dictionary = {src: 0.0}
	var heap_d := PackedFloat64Array([0.0])
	var heap_c := PackedInt32Array([src])
	var done: Dictionary = {}
	var lim: float = reach_m / grid.radius_m
	while not heap_c.is_empty():
		var d: float = heap_d[0]
		var c: int = heap_c[0]
		_pop(heap_d, heap_c)
		if done.has(c):
			continue
		done[c] = true
		var next: Array = Array(grid.neighbors(c))
		var other: int = -1
		if bridge_open and (c == west_end or c == east_end):
			other = east_end if c == west_end else west_end
			next.append(other)
		for nb: int in next:
			if done.has(nb) or not dry(nb) or centre.angle_to(grid.centers[nb]) > lim:
				continue
			var nd: float = d + (deck_m if nb == other else grid.distance_m(c, nb))
			if nd < float(dist.get(nb, INF)):
				dist[nb] = nd
				prev[nb] = c
				_push(heap_d, heap_c, nd, nb)
	return dist


## The cells of the shortest way src -> dst (both ends included), or empty.
func path(src: int, dst: int, bridge_open: bool) -> PackedInt32Array:
	var prev: Dictionary = {}
	var dist: Dictionary = distances(src, bridge_open, prev)
	if not dist.has(dst):
		return PackedInt32Array()
	var out := PackedInt32Array([dst])
	var at: int = dst
	while at != src:
		at = prev[at]
		out.append(at)
	out.reverse()
	return out


## Metres along a cell path, the deck counted at its real length.
func length_m(cells: PackedInt32Array) -> float:
	var m: float = 0.0
	for i: int in range(1, cells.size()):
		var a: int = cells[i - 1]
		var b: int = cells[i]
		m += deck_m if (a == west_end and b == east_end) or (a == east_end and b == west_end) else grid.distance_m(a, b)
	return m


## Does the straight line between two cells pass over water? Sampled every `step_m`.
func line_over_water(a: int, b: int, step_m: float = 6.0) -> bool:
	var da: Vector3 = grid.centers[a]
	var db: Vector3 = grid.centers[b]
	var n: int = maxi(2, ceili(da.angle_to(db) * grid.radius_m / step_m))
	var hint: int = a
	for i: int in range(1, n):
		hint = grid.cell_at_from(da.slerp(db, float(i) / float(n)).normalized(), hint)
		if not dry(hint):
			return true
	return false


static func _push(hd: PackedFloat64Array, hc: PackedInt32Array, d: float, c: int) -> void:
	hd.append(d)
	hc.append(c)
	var i: int = hd.size() - 1
	while i > 0:
		var p: int = (i - 1) >> 1
		if hd[p] <= d:
			break
		hd[i] = hd[p]
		hc[i] = hc[p]
		i = p
	hd[i] = d
	hc[i] = c


static func _pop(hd: PackedFloat64Array, hc: PackedInt32Array) -> void:
	var n: int = hd.size() - 1
	var d: float = hd[n]
	var c: int = hc[n]
	hd.resize(n)
	hc.resize(n)
	if n == 0:
		return
	var i: int = 0
	while true:
		var l: int = i * 2 + 1
		if l >= n:
			break
		var r: int = l + 1
		var m: int = r if r < n and hd[r] < hd[l] else l
		if hd[m] >= d:
			break
		hd[i] = hd[m]
		hc[i] = hc[m]
		i = m
	hd[i] = d
	hc[i] = c
