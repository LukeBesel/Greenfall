extends RefCounted
## [F146] Reference walking distance to the Garden Row service lane.
##
## One Dijkstra outward from every dry cell on the lane over dry hexes (centre to centre), with the
## bridge deck as an edge between its two end cells while it is open. Gives, for every dry cell in
## reach, the shortest dry distance to the lane and the next cell on that way. Read-only.

const INSIDE_M := 1.5

var grid: SphereGrid
var state: PackedByteArray
var terrain: SphereTerrain
var west_end: int = -1
var east_end: int = -1
var deck_m: float = 0.0
var centre: Vector3
var reach_m: float
var dist: Dictionary = {}  # cell -> metres to the lane
var next: Dictionary = {}  # cell -> the next cell toward the lane
var sources: PackedInt32Array
var expanded: int = 0


func _init(globe: OrbitPlanet, town: Bellford, home: int, p_reach_m: float = 2600.0) -> void:
	grid = globe.grid
	state = globe.cells.state
	terrain = globe.terrain
	centre = grid.centers[home]
	reach_m = p_reach_m
	if town and town.bridge:
		var span := town.bridge
		var a := span.global_position
		var b := span.to_global(Vector3(span.length, span.deck_h(span.length), 0.0))
		west_end = grid.cell_at(a.normalized())
		east_end = grid.cell_at(b.normalized())
		deck_m = (grid.centers[west_end].angle_to(a.normalized()) + a.normalized().angle_to(b.normalized()) + b.normalized().angle_to(grid.centers[east_end])) * grid.radius_m


func dry(c: int) -> bool:
	return state[c] != 5


func solve(bridge_open: bool) -> void:
	dist.clear()
	next.clear()
	expanded = 0
	sources = PackedInt32Array()
	var hd := PackedFloat64Array()
	var hc := PackedInt32Array()
	for c: int in grid.cells_within(centre, reach_m):
		# 1.5 m inside the paint: a centre on the very edge is not an arrival.
		if dry(c) and terrain.on_service_road(grid.centers[c], -INSIDE_M):
			sources.append(c)
			dist[c] = 0.0
			_push(hd, hc, 0.0, c)
	var lim := reach_m / grid.radius_m
	var done: Dictionary = {}
	while not hc.is_empty():
		var d := hd[0]
		var c := hc[0]
		_pop(hd, hc)
		if done.has(c):
			continue
		done[c] = true
		expanded += 1
		var around := Array(grid.neighbors(c))
		var other := -1
		if bridge_open and (c == west_end or c == east_end):
			other = east_end if c == west_end else west_end
			around.append(other)
		for nb: int in around:
			if done.has(nb) or not dry(nb) or centre.angle_to(grid.centers[nb]) > lim:
				continue
			var nd := d + (deck_m if nb == other else grid.distance_m(c, nb))
			if nd < float(dist.get(nb, INF)):
				dist[nb] = nd
				next[nb] = c
				_push(hd, hc, nd, nb)


func metres(cell: int) -> float:
	return float(dist.get(cell, INF))


## The cells from `cell` to the lane, both ends included. Empty when no dry way exists.
func way(cell: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not dist.has(cell):
		return out
	out.append(cell)
	while next.has(cell):
		cell = next[cell]
		out.append(cell)
	return out


func crosses_deck(a: int, b: int) -> bool:
	return (a == west_end and b == east_end) or (a == east_end and b == west_end)


static func _push(hd: PackedFloat64Array, hc: PackedInt32Array, d: float, c: int) -> void:
	hd.append(d)
	hc.append(c)
	var i := hd.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if hd[p] <= d:
			break
		hd[i] = hd[p]
		hc[i] = hc[p]
		i = p
	hd[i] = d
	hc[i] = c


static func _pop(hd: PackedFloat64Array, hc: PackedInt32Array) -> void:
	var n := hd.size() - 1
	var d := hd[n]
	var c := hc[n]
	hd.resize(n)
	hc.resize(n)
	if n == 0:
		return
	var i := 0
	while true:
		var l := i * 2 + 1
		if l >= n:
			break
		var r := l + 1
		var m := r if r < n and hd[r] < hd[l] else l
		if hd[m] >= d:
			break
		hd[i] = hd[m]
		hc[i] = hc[m]
		i = m
	hd[i] = d
	hc[i] = c
