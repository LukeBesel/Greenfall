extends RefCounted
## F116 prototype: the detector's reading measured along ground Lumi can walk, not through water.
##
## The game (player/detector.gd) picks the nearest unfound part by straight ground distance and
## reads strength = 1 - d / (range x rarity signal). A part 12 m away over the river reads 70%
## and the lamp says "close", though the walk there is hundreds of metres.
## Here the same formula takes the walking distance: a search over land blocks (water is state 5)
## from Lumi's block, bounded by the detector's own range, with straight legs at both ends.
## Where the straight line is dry the two readings are the same number.
##
## Nothing here is called by the game. docs/fable/F116.md lists the three lines of wiring.

const WATER := 5

var grid: SphereGrid
var cells: SphereCells
var field: SphereField
## Extra land (a repaired bridge deck): cell -> true.
var bridge: Dictionary = {}
var last_expanded: int = 0


func _init(p_grid: SphereGrid, p_cells: SphereCells, p_field: SphereField) -> void:
	grid = p_grid
	cells = p_cells
	field = p_field


func walkable(c: int) -> bool:
	return cells.state[c] != WATER or bridge.has(c)


## The game's own choice and reading at `pos`: {part, d, strength} (part -1: silence).
func direct(pos: Vector3, range_m: float) -> Dictionary:
	var i := field.nearest_part(pos, range_m)
	if i < 0:
		return {"part": -1, "d": INF, "strength": 0.0}
	var d := field.part_distance(i, pos)
	return {"part": i, "d": d, "strength": _strength(i, d, range_m)}


func _strength(part: int, d: float, range_m: float) -> float:
	var sig := float(Economy.rarity(field.part_rarity[part]).get("signal", 1.0))
	return clampf(1.0 - d / (range_m * sig), 0.0, 1.0)


## Walking distances from `pos` to every land block within `limit_m`: cell -> metres to its centre.
func walk_field(pos: Vector3, limit_m: float) -> Dictionary:
	var start := grid.cell_at_exact(pos)
	var dist: Dictionary = {}
	last_expanded = 0
	if not walkable(start):
		return dist
	var r := grid.radius_m
	# Lumi's own block and its land neighbours are open ground: straight lines.
	dist[start] = _m(pos, grid.centers[start] * r)
	var open: Array = [[dist[start], start]]
	for n: int in grid.neighbors(start):
		if walkable(n):
			dist[n] = _m(pos, grid.centers[n] * r)
			open.append([dist[n], n])
	while not open.is_empty():
		var best := 0
		for i: int in range(1, open.size()):
			if open[i][0] < open[best][0]:
				best = i
		var cur: Array = open[best]
		open.remove_at(best)
		var c: int = cur[1]
		if float(cur[0]) > float(dist[c]) + 0.001:
			continue
		last_expanded += 1
		for n: int in grid.neighbors(c):
			if not walkable(n):
				continue
			var nd: float = float(dist[c]) + grid.distance_m(c, n)
			if nd <= limit_m and nd < float(dist.get(n, INF)):
				dist[n] = nd
				open.append([nd, n])
	return dist


func _m(a: Vector3, b: Vector3) -> float:
	return grid.great_circle_m(a.normalized(), b.normalized())


## Metres on foot from `pos` to part i given a walk_field (INF when out of its bound). Never less
## than the straight distance.
func walk_to_part(part: int, pos: Vector3, dist: Dictionary) -> float:
	var straight := field.part_distance(part, pos)
	var pc := grid.cell_at_exact(field.part_pos[part])
	var here := grid.cell_at_exact(pos)
	if pc == here or (pc in grid.neighbors(here) and walkable(pc)):
		return straight
	# A dry straight line is the walk: block-to-block steps would only overstate it.
	if dry_line(pos, field.part_pos[part], here):
		return straight
	var best := INF
	var r := grid.radius_m
	# Reach the part's block, or a land neighbour of it, then a straight last leg.
	var ends: Array[int] = [pc]
	for n: int in grid.neighbors(pc):
		ends.append(n)
	for e: int in ends:
		if dist.has(e) and walkable(e):
			best = minf(best, float(dist[e]) + _m(grid.centers[e] * r, field.part_pos[part]))
	return maxf(best, straight)


## Whether the straight line from a to b stays on land (sampled every 2 m).
func dry_line(a: Vector3, b: Vector3, hint: int) -> bool:
	var steps := clampi(ceili(a.distance_to(b) * 0.5), 1, 64)
	var cell := hint
	for i: int in range(1, steps + 1):
		cell = grid.walk(a.lerp(b, float(i) / steps).normalized(), cell)
		if not walkable(cell):
			return false
	return true


## The proposed choice and reading: the unfound part with the shortest walk, strength from the walk.
func reachable(pos: Vector3, range_m: float) -> Dictionary:
	var top := range_m * 1.6  # the strongest rarity's reach bounds the search
	var dist := walk_field(pos, top + 2.0 * GlobeSpec.HEX_M)
	var best := {"part": -1, "d": INF, "strength": 0.0}
	for c: int in grid.cells_around(grid.cell_at(pos), int(ceil(range_m / 17.3)) + 1):
		for i: int in field.parts_in(c):
			if field.part_found[i] == 1 or field.part_distance(i, pos) >= range_m:
				continue
			var d := walk_to_part(i, pos, dist)
			if d < float(best.d):
				best = {"part": i, "d": d, "strength": _strength(i, d, range_m)}
	if float(best.strength) <= 0.0:
		return {"part": -1, "d": INF, "strength": 0.0}
	return best
