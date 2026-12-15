extends RefCounted
## [F212] Whole wildlife habitat components, read from the saved cell numbers (SphereCells), so
## ground that is not laid out counts exactly like ground that is. Domain code, not wired in.
##
## The game's rule (FaunaRules.area_share) looks 2 rings round a hex and divides the clean patch
## by the LAND in that window. Two things follow that this map can see and the window cannot:
## - by water the window holds little land, so a small islet or spit reads as "fully restored"
##   (7 clean of 7 land = 1.0) and gets the animals that need the most room (deer, foxes, bees);
## - the window reads SphereField.hex_clean, which paths that write only the cell numbers leave
##   stale for hexes that are not laid out (docs/fable/F124.md).
##
## The gate: a species that needs share `a` also needs a connected clean component of at least
## ceil(a x 19) hexes (6, 10, 14 for 0.3, 0.5, 0.7; never under the game's 7). Inland, where the
## window is 19 land hexes, the game's rule already implies that, so nothing changes there.

const WINDOW := 19

var grid: SphereGrid
var cells: SphereCells
var field: SphereField
var comp := {}   # cell -> component id (clean counted land only)
var size := {}   # component id -> hexes
var _next := 0


func _init(p_field: SphereField) -> void:
	field = p_field
	grid = p_field.grid
	cells = p_field.cells


func counted(c: int) -> bool:
	return not field.is_water(c) and field.hex_hub[c] == 0


## Clean by the saved numbers. Valid for every cell, laid out or not.
func clean(c: int) -> bool:
	return not cells.is_dirty(c)


## Components over `scope` (cell ids). Cells outside the scope are not walked.
func build(scope: PackedInt32Array) -> void:
	comp.clear()
	size.clear()
	_next = 0
	var inside := {}
	for c: int in scope:
		if counted(c) and clean(c):
			inside[c] = true
	for c: int in scope:
		if not inside.has(c) or comp.has(c):
			continue
		var id := _next
		_next += 1
		var todo: Array[int] = [c]
		comp[c] = id
		var i := 0
		while i < todo.size():
			for nb: int in grid.neighbors(todo[i]):
				if inside.has(nb) and not comp.has(nb):
					comp[nb] = id
					todo.append(nb)
			i += 1
		size[id] = todo.size()


## One more hex turned clean: join it to its neighbours' components. O(size of the smaller ones).
func add(c: int) -> void:
	if comp.has(c) or not counted(c) or not clean(c):
		return
	var ids := {}
	for nb: int in grid.neighbors(c):
		if comp.has(nb):
			ids[comp[nb]] = true
	if ids.is_empty():
		comp[c] = _next
		size[_next] = 1
		_next += 1
		return
	var keep: int = -1
	for id: int in ids:
		if keep < 0 or int(size[id]) > int(size[keep]):
			keep = id
	comp[c] = keep
	size[keep] = int(size[keep]) + 1
	for id: int in ids:
		if id == keep:
			continue
		for k: int in comp:
			if comp[k] == id:
				comp[k] = keep
		size[keep] = int(size[keep]) + int(size[id])
		size.erase(id)


func size_at(c: int) -> int:
	return int(size.get(comp.get(c, -1), 0))


static func need(min_area: float) -> int:
	return maxi(FaunaRules.MIN_PATCH, ceili(min_area * WINDOW - 0.0001))


## The game's share with clean read from the saved numbers.
func share(h: int) -> float:
	return FaunaRules.area_share(h, grid.neighbors, counted, clean)


## The share a species' min_area should be held against: the game's share, but never more than
## the hex's whole component out of a full window. Equal to the game's share wherever the
## component has 19 hexes or more, and wherever the window is all land.
func gated_share(h: int) -> float:
	var s := share(h)
	if s <= 0.0 or not counted(h):
		return s  # a yard hex keeps the game's rule (it borrows its neighbours' patch)
	return minf(s, float(size_at(h)) / float(WINDOW))


## A species needing `min_area` may live on hex h.
func admits(h: int, min_area: float) -> bool:
	return gated_share(h) >= min_area


## Land hexes in the game's window round h.
func window_land(h: int) -> int:
	var n := 0
	for c: int in grid.cells_around(h, FaunaRules.AREA_RINGS):
		if counted(c):
			n += 1
	return n
