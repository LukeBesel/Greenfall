extends RefCounted
## F111 · A Skimmer route that stays on the water where water leads there.
##
## SphereCrew._land_route gives a Skimmer the shortest path over lakes and dry land alike, so a
## boat going round a bend takes the straight line over the bank. This module prices each step
## instead: a step onto dry land costs LAND_COST times a step on water. A boat still leaves its
## yard over land (the nearest water wins) and still reaches a pond with no water link, but it
## never cuts a corner over a bank that the water goes round.
##
## Isolated: nothing in the game calls this. docs/fable/F111.md has the proposed diff.

const LAND_COST: float = 12.0
const MAX_EXPAND: int = 6000

## Dry cells on a path, not counting its two ends (a boat may start in its yard and end on a shore).
static func dry_cells(cells: SphereCells, path: PackedInt32Array) -> int:
	var n := 0
	for i: int in range(1, path.size() - 1):
		if cells.state[path[i]] != 5:
			n += 1
	return n


## Dry cells entered after the path has already been on water: the "left the water" count.
static func dry_after_wet(cells: SphereCells, path: PackedInt32Array) -> int:
	var wet := false
	var n := 0
	for i: int in range(0, path.size() - 1):
		if cells.state[path[i]] == 5:
			wet = true
		elif wet:
			n += 1
	return n


static func length_m(grid: SphereGrid, path: PackedInt32Array) -> float:
	var m := 0.0
	for i: int in range(1, path.size()):
		m += grid.distance_m(path[i - 1], path[i])
	return m


## Cheapest path from `from` to `to` where dry steps cost LAND_COST. `blocked` cells (buildings)
## are never entered, the same rule as the game's strict Skimmer route. Empty when the budget
## runs out or no path exists; the caller then keeps the game's own route.
static func wet_path(grid: SphereGrid, cells: SphereCells, blocked: Dictionary, from: int, to: int, land_cost: float = LAND_COST, max_expand: int = MAX_EXPAND) -> PackedInt32Array:
	if from == to:
		return PackedInt32Array([to])
	var goal: Vector3 = grid.centers[to]
	var g: Dictionary = {from: 0.0}
	var came: Dictionary = {from: -1}
	var closed: Dictionary = {}
	var heap_f := PackedFloat64Array([grid.centers[from].angle_to(goal)])
	var heap_c := PackedInt32Array([from])
	var expanded := 0
	while not heap_c.is_empty():
		var cur := _pop(heap_f, heap_c)
		if cur == to:
			var out := PackedInt32Array([to])
			var c := to
			while c != from:
				c = int(came[c])
				out.append(c)
			out.reverse()
			return out
		if closed.has(cur):
			continue
		closed[cur] = true
		expanded += 1
		if expanded > max_expand:
			break
		var gc: float = g[cur]
		var cdir: Vector3 = grid.centers[cur]
		var base: int = cur * SphereGrid.MAX_N
		for k: int in grid.nbr_count[cur]:
			var nb: int = grid.nbr[base + k]
			if closed.has(nb) or (blocked.has(nb) and nb != to):
				continue
			var step: float = cdir.angle_to(grid.centers[nb])
			if cells.state[nb] != 5:
				step *= land_cost
			var ng: float = gc + step
			if not g.has(nb) or ng < float(g[nb]):
				g[nb] = ng
				came[nb] = cur
				_push(heap_f, heap_c, ng + grid.centers[nb].angle_to(goal), nb)
	return PackedInt32Array()


static func _push(hf: PackedFloat64Array, hc: PackedInt32Array, f: float, c: int) -> void:
	hf.append(f)
	hc.append(c)
	var i := hf.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if hf[p] <= hf[i]:
			break
		var tf := hf[p]; hf[p] = hf[i]; hf[i] = tf
		var tc := hc[p]; hc[p] = hc[i]; hc[i] = tc
		i = p


static func _pop(hf: PackedFloat64Array, hc: PackedInt32Array) -> int:
	var top := hc[0]
	var last := hf.size() - 1
	hf[0] = hf[last]
	hc[0] = hc[last]
	hf.resize(last)
	hc.resize(last)
	var i := 0
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < last and hf[l] < hf[m]:
			m = l
		if r < last and hf[r] < hf[m]:
			m = r
		if m == i:
			break
		var tf := hf[m]; hf[m] = hf[i]; hf[i] = tf
		var tc := hc[m]; hc[m] = hc[i]; hc[i] = tc
		i = m
	return top
