extends RefCounted
## F216 prototype, not wired into the game. Where a Skimmer's load should
## come ashore.
##
## The crew code lands a load on the bank nearest the boat that a driver can
## reach (`SphereCrew._shore_of`: the first such cell by rings). That ignores
## how far the driver then has to bring it: across the repaired bridge the
## near bank can be several hundred metres of road from the scale while the
## other bank is one hex further over water.
##
## This builds, once per hub and per bridge state, one field over the
## hub's water: for every water cell the bank cell that minimizes
##   water_weight x metres over water + land_weight x metres of road to the scale
## with the road measured on the hub's own haul network (`haul_land`, the
## bridge link included when it is open) and the water leg measured through
## water cells only, so the point is on the shore of the water the boat is
## in. Every answer is a land cell a driver can reach by construction.

const Self := preload("res://systems/fable/f216/handoff.gd")

var crew: SphereCrew
var hub: int
var water_weight := 1.0
var land_weight := 1.0
## water cell -> {to: bank cell, water_m, land_m}
var field := {}
## bank cell -> metres of road to the scale
var road := {}
var bridge_open := false
var built := false


func attach(p_crew: SphereCrew, p_hub: int) -> Self:
	crew = p_crew
	hub = p_hub
	return self


## A bank cell a load may be put on (the rules of `_shore_slot`).
func usable(c: int) -> bool:
	if crew.blocked.has(c) or crew._no_land_way(c):
		return false
	if crew.crossing and (c == crew.crossing.west_end or c == crew.crossing.east_end):
		return false
	return crew.can_haul(hub, c)


func build() -> Self:
	var g := crew.grid
	bridge_open = Bellford.bridge_fixed()
	var land: Dictionary = crew.haul_land(hub, -1)  # the whole network
	var start := crew.land_cell(crew.depot_of(hub))
	road = {start: 0.0}
	var home: bool = crew.crossing != null and hub == crew.hub_cell
	# Road metres from the scale: Dijkstra over the haul network.
	var heap: Array = [[0.0, start]]
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var d: float = top[0]
		var c: int = top[1]
		if d > float(road.get(c, INF)) + 0.001:
			continue
		var nbs: Array = Array(g.neighbors(c))
		if home and bridge_open and c == crew.crossing.west_end:
			nbs.append(crew.crossing.east_end)
		if home and bridge_open and c == crew.crossing.east_end:
			nbs.append(crew.crossing.west_end)
		for nb: int in nbs:
			if not land.has(nb):
				continue
			var nd := d + g.distance_m(c, nb)
			if nd < float(road.get(nb, INF)) - 0.001:
				road[nb] = nd
				_push(heap, [nd, nb])
	# Out over the water from every usable bank cell.
	field = {}
	var best := {}
	heap = []
	for k: int in road:
		if not usable(k):
			continue
		for nb: int in g.neighbors(k):
			if crew.cells.state[nb] != 5:
				continue
			var cost := land_weight * float(road[k]) + water_weight * g.distance_m(k, nb)
			if cost < float(best.get(nb, INF)) - 0.001:
				best[nb] = cost
				field[nb] = {"to": k, "water_m": g.distance_m(k, nb), "land_m": float(road[k])}
				_push(heap, [cost, nb])
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var c: int = top[1]
		if float(top[0]) > float(best.get(c, INF)) + 0.001:
			continue
		for nb: int in g.neighbors(c):
			if crew.cells.state[nb] != 5:
				continue
			var step := g.distance_m(c, nb)
			var cost := float(top[0]) + water_weight * step
			if cost < float(best.get(nb, INF)) - 0.001:
				best[nb] = cost
				field[nb] = {"to": int(field[c]["to"]), "water_m": float(field[c]["water_m"]) + step, "land_m": float(field[c]["land_m"])}
				_push(heap, [cost, nb])
	built = true
	return self


## The bank cell for a load pressed on water cell `source`. -1: no bank of
## that water is on the hub's roads (the crew's own rule then applies).
func point(source: int) -> int:
	if not built or bridge_open != Bellford.bridge_fixed():
		build()
	return int(field[source]["to"]) if field.has(source) else -1


## The exact spot: the crew's own slot rows on that bank.
func slot(source: int) -> Vector3:
	var k := point(source)
	return crew._shore_slot(k if k >= 0 else source, hub)


static func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if float(heap[p][0]) <= float(heap[i][0]):
			break
		var t: Array = heap[p]
		heap[p] = heap[i]
		heap[i] = t
		i = p


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var i := 0
		while true:
			var l := i * 2 + 1
			var r := l + 1
			var m := i
			if l < heap.size() and float(heap[l][0]) < float(heap[m][0]):
				m = l
			if r < heap.size() and float(heap[r][0]) < float(heap[m][0]):
				m = r
			if m == i:
				break
			var t: Array = heap[m]
			heap[m] = heap[i]
			heap[i] = t
			i = m
	return top
