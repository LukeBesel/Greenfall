extends RefCounted
## [F089] Where collectible paint finds lie on a planet, and which paint each one gives.
## A domain model only: it returns cells and paint ids. What a find looks like, how it is
## picked up, the Locker and the paints themselves are Codex's. Not wired.
##
## plan() is a pure function of the map (grid, cell states), the story's stops in order
## (the yard, then each base the player walks or flies to), a seed, and the cells to keep
## clear of (CDs). Same inputs, same plan; nothing random is kept between calls.
##
## Rules it guarantees (tests/test_fable_089.gd checks each on the real Verdance map):
##   R1  every find is on land the player can walk to from the stop he arrives at
##       (no islands, no water, no base yard);
##   R2  no compulsory detour: every find lies within DETOUR_RINGS hexes of the shortest
##       walk between two consecutive stops, or of a stop itself when the leg is flown;
##   R3  finds are spread along the whole journey in story order, at least MIN_GAP_M apart;
##   R4  no find shares a hex with a CD spot or lies within CD_CLEAR_RINGS of one;
##   R5  no duplicate-only streaks: paint_for() never gives a paint the player owns
##       while any paint of the palette is still missing.

const WATER: int = 5
const DETOUR_RINGS: int = 2
const MIN_GAP_M: float = 60.0
const CD_CLEAR_RINGS: int = 1
## Finds keep this many hexes away from a stop's own cell (its yard and machines).
const YARD_RINGS: int = 3
## A flown leg's finds lie within this many hexes of the base the player lands at.
const LANDING_RINGS: int = 8


static func _walkable(cells: SphereCells, c: int) -> bool:
	return cells.state[c] != WATER


## Shortest land walk from `from` to `to` as a cell list ([] when there is none).
## `links`: extra joins between two cells (a bridge), as [[a, b], ...].
static func walk(grid: SphereGrid, cells: SphereCells, from: int, to: int, links: Array = [], limit: int = 400000) -> PackedInt32Array:
	var prev := {from: -1}
	var queue := PackedInt32Array([from])
	var head := 0
	var extra := {}
	for l: Array in links:
		extra[int(l[0])] = int(l[1])
		extra[int(l[1])] = int(l[0])
	while head < queue.size() and prev.size() < limit:
		var c := queue[head]
		head += 1
		if c == to:
			break
		var next: Array = Array(grid.neighbors(c))
		if extra.has(c):
			next.append(extra[c])
		for nb: int in next:
			if not prev.has(nb) and (_walkable(cells, nb) or nb == to):
				prev[nb] = c
				queue.append(nb)
	if not prev.has(to):
		return PackedInt32Array()
	var out := PackedInt32Array()
	var at := to
	while at != -1:
		out.append(at)
		at = prev[at]
	out.reverse()
	return out


## Land cells within `rings` steps of `from` without crossing water (the walkable neighbourhood).
static func reach(grid: SphereGrid, cells: SphereCells, from: int, rings: int) -> Dictionary:
	var seen := {from: 0}
	var queue := PackedInt32Array([from])
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if int(seen[c]) >= rings:
			continue
		for nb: int in grid.neighbors(c):
			if not seen.has(nb) and _walkable(cells, nb):
				seen[nb] = int(seen[c]) + 1
				queue.append(nb)
	return seen


## The plan. Returns finds in story order:
##   {index, cell, leg, flown, off_route (hexes from the walk), along_m (metres into the journey)}
static func plan(grid: SphereGrid, cells: SphereCells, stops: PackedInt32Array, count: int, seed_value: int,
		keep_clear: PackedInt32Array = PackedInt32Array(), links: Array = []) -> Array[Dictionary]:
	var blocked := {}
	for c: int in keep_clear:
		for near: int in grid.cells_around(c, CD_CLEAR_RINGS):
			blocked[near] = true
	for s: int in stops:
		for near: int in grid.cells_around(s, YARD_RINGS):
			blocked[near] = true
	# The journey as a list of candidate slots in order: [cell, leg, flown, off_route, along_m].
	var slots: Array = []
	var along := 0.0
	var step := GlobeSpec.HEX_M * sqrt(3.0)
	for leg: int in range(1, stops.size()):
		var route := walk(grid, cells, stops[leg - 1], stops[leg], links)
		var flown := route.is_empty()
		var spine: PackedInt32Array = route
		if flown:
			# Nothing to walk: the finds of this leg lie round the landing, nearest first.
			var around := reach(grid, cells, stops[leg], LANDING_RINGS)
			var keyed: Array = []
			for c: int in around:
				keyed.append([int(around[c]), hash([seed_value, c, 89]), c])
			keyed.sort()
			for k: Array in keyed:
				along += step * 0.25
				if not blocked.has(int(k[2])):
					slots.append([int(k[2]), leg, true, int(k[0]), along])
			continue
		for i: int in spine.size():
			along += step
			var around := reach(grid, cells, spine[i], DETOUR_RINGS)
			var keyed: Array = []
			for c: int in around:
				keyed.append([hash([seed_value, c, 89]), c])
			keyed.sort()
			for k: Array in keyed.slice(0, 2):
				var c := int(k[1])
				if not blocked.has(c) and _walkable(cells, c):
					slots.append([c, leg, false, int(around[c]), along])
	var out: Array[Dictionary] = []
	if slots.is_empty() or count <= 0:
		return out
	var total: float = float(slots[slots.size() - 1][4])
	var used := {}
	var last_along := -INF
	var at := 0
	for n: int in count:
		# Even shares of the journey, with a seeded offset inside each share.
		var share := total / count
		var want := share * (n + 0.25 + 0.5 * float(hash([seed_value, n, 890]) % 1000) / 1000.0)
		while at < slots.size() - 1 and (float(slots[at][4]) < want or used.has(int(slots[at][0])) or float(slots[at][4]) - last_along < MIN_GAP_M):
			at += 1
		var s: Array = slots[at]
		if used.has(int(s[0])) or float(s[4]) - last_along < MIN_GAP_M:
			break  # the journey is too short for more finds: fewer, never crowded
		used[int(s[0])] = true
		for near: int in grid.cells_around(int(s[0]), 1):
			used[near] = true
		last_along = float(s[4])
		out.append({"index": out.size(), "cell": int(s[0]), "leg": int(s[1]), "flown": bool(s[2]), "off_route": int(s[3]), "along_m": float(s[4])})
	return out


## The palette in the order finds hand it out: one seeded shuffle, so two worlds differ.
static func bag(palette: Array, seed_value: int) -> Array:
	var keyed: Array = []
	for id: Variant in palette:
		keyed.append([hash([seed_value, str(id), 891]), str(id)])
	keyed.sort()
	var out: Array = []
	for k: Array in keyed:
		out.append(k[1])
	return out


## The paint find number `index` gives a player who owns `owned` (id -> true): its own
## place in the bag if that paint is still missing, else the next missing one after it.
## "" only when the whole palette is owned (the caller then pays its fallback).
static func paint_for(index: int, palette: Array, seed_value: int, owned: Dictionary) -> String:
	var order := bag(palette, seed_value)
	if order.is_empty():
		return ""
	for k: int in order.size():
		var id: String = order[(index + k) % order.size()]
		if not owned.has(id):
			return id
	return ""
