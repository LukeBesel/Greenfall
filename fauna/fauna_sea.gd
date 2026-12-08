class_name FaunaSea
extends RefCounted
## [wildlife] The sea on the globe, for the fauna rules (FaunaRules._contexts_cells) and a hub's
## "coast" region (Fauna.setup). A connected water body of SEA_CELLS cells or more is the sea;
## anything smaller is a lake. The flood fill stops as soon as it knows (it has SEA_CELLS cells, or
## it touched a cell already known to be sea), so a hub only ever asks about the water near it and
## never walks the whole ocean; a lake is filled whole (it is small). Answers are kept per field
## (the water never moves), on the field's meta.
## Per sea cell it also keeps how many rings out the nearest land is (sea_far: FAR_RINGS or more,
## about 25 m clear of the land at 17 m a ring) and the land cells within SHORE_RINGS rings: the
## shore whose cleaning brings the sea's life back (shore_clean).
## The flood fill and ring walks take two callables (water(cell) -> bool, nbrs(cell) ->
## PackedInt32Array), so tests run them on a small fake field (tests/test_fauna_native.gd).

## Measured on Verdance (128-frequency globe, 163842 cells; --fauna-sea-report): see the report in
## the commit. Lakes stay far under this, the ocean is far over it.
const SEA_CELLS: int = 8000
const FAR_RINGS: int = 2
const SHORE_RINGS: int = 3
## Share of the land within SHORE_RINGS that must be clean for a sea cell with floating junk to
## count as clean (the sea's own junk can't be reached far out; the shore can).
const SHORE_CLEAN: float = 0.5

var limit: int = SEA_CELLS
var _label: Dictionary = {}  # water cell -> true (sea) / false (lake)
var _rings: Dictionary = {}  # sea cell -> rings to the nearest land (SHORE_RINGS + 1: none that close)
var _shore: Dictionary = {}  # sea cell -> PackedInt32Array of land cells within SHORE_RINGS
var fills: int = 0  # flood fills run (tests, reports)
var filled: int = 0  # cells they visited


## The labeller of a field (made on first use, kept on the field).
static func of(field: HexField) -> FaunaSea:
	if field.has_meta("fauna_sea"):
		return field.get_meta("fauna_sea") as FaunaSea
	var s := FaunaSea.new()
	field.set_meta("fauna_sea", s)
	return s


## Is this water cell part of the sea? (A land cell: false.)
func is_sea(cell: int, water: Callable, nbrs: Callable) -> bool:
	if _label.has(cell):
		return bool(_label[cell])
	if cell < 0 or not bool(water.call(cell)):
		return false
	fills += 1
	var seen: Dictionary = {cell: true}
	var q: Array[int] = [cell]
	var head: int = 0
	var sea: bool = false
	while head < q.size() and not sea:
		var k: int = q[head]
		head += 1
		for j: int in nbrs.call(k):
			if j < 0 or seen.has(j):
				continue
			if _label.has(j):
				if bool(_label[j]):
					sea = true  # joined to water already known to be the sea
					break
				continue
			if not bool(water.call(j)):
				continue
			seen[j] = true
			q.append(j)
		if q.size() >= limit:
			sea = true
	# A lake was filled whole; a sea stopped early, and everything it reached is sea too.
	for c: int in q:
		_label[c] = sea
	filled += q.size()
	return sea


## Rings from a sea cell out to the nearest land (1: land next to it; SHORE_RINGS + 1: none
## within SHORE_RINGS). Also keeps the land cells within SHORE_RINGS (shore()).
func land_rings(cell: int, water: Callable, nbrs: Callable) -> int:
	if _rings.has(cell):
		return int(_rings[cell])
	var near := SHORE_RINGS + 1
	var land := PackedInt32Array()
	var seen: Dictionary = {cell: true}
	var front: Array[int] = [cell]
	for r: int in range(1, SHORE_RINGS + 1):
		var nxt: Array[int] = []
		for c: int in front:
			for j: int in nbrs.call(c):
				if j < 0 or seen.has(j):
					continue
				seen[j] = true
				nxt.append(j)
				if not bool(water.call(j)):
					land.append(j)
					near = mini(near, r)
		front = nxt
	_rings[cell] = near
	_shore[cell] = land
	return near


## The land cells within SHORE_RINGS of a sea cell (after land_rings()).
func shore(cell: int, water: Callable, nbrs: Callable) -> PackedInt32Array:
	if not _shore.has(cell):
		land_rings(cell, water, nbrs)
	return _shore[cell]


## Is the shore near this sea cell mostly clean? clean: Callable(land cell) -> bool. False when no
## land is within SHORE_RINGS (that far out only the cell's own junk counts).
func shore_clean(cell: int, water: Callable, nbrs: Callable, clean: Callable) -> bool:
	var land: PackedInt32Array = shore(cell, water, nbrs)
	if land.is_empty():
		return false
	var n: int = 0
	for c: int in land:
		if bool(clean.call(c)):
			n += 1
	return float(n) >= SHORE_CLEAN * float(land.size())


## Any sea among these cells? (A hub region: Fauna adds the "coast" region then.)
func any_sea(cells: PackedInt32Array, water: Callable, nbrs: Callable) -> bool:
	for c: int in cells:
		if bool(water.call(c)) and is_sea(c, water, nbrs):
			return true
	return false


# --- The globe's field ---------------------------------------------------------------------------

static func field_has_sea(field: SphereField, cells: PackedInt32Array) -> bool:
	return of(field).any_sea(cells, field.is_water, field.grid.neighbors)


## Dev (--fauna-sea-report): every water body on the field, largest first, as [cells...], and how
## many water cells in all. One full flood fill over the grid's packed arrays (about a second).
static func measure(field: SphereField) -> Dictionary:
	var g: SphereGrid = field.grid
	var n: int = g.cell_count()
	var body := PackedInt32Array()
	body.resize(n)
	body.fill(-1)
	var sizes: Array[int] = []
	var wet: int = 0
	var hw: PackedByteArray = field.hex_water
	for c: int in n:
		if hw[c] != 1 or body[c] >= 0:
			continue
		var id: int = sizes.size()
		var q := PackedInt32Array([c])
		body[c] = id
		var head: int = 0
		while head < q.size():
			var k: int = q[head]
			head += 1
			for m: int in g.nbr_count[k]:
				var j: int = g.nbr[k * SphereGrid.MAX_N + m]
				if j >= 0 and body[j] < 0 and hw[j] == 1:
					body[j] = id
					q.append(j)
		sizes.append(q.size())
		wet += q.size()
	var by_size: Array[int] = sizes.duplicate()
	by_size.sort()
	by_size.reverse()
	return {"sizes": by_size, "water": wet, "cells": n, "body": body, "body_sizes": sizes}
