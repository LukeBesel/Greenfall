extends RefCounted
## Finds the mail boat's lane over the sea (mail_run.gd): hexes of open water from one mooring to
## the next, off the shore where there is room, and round whatever stands in the sea.

const WATER: int = 5
const SHORE_COST: int = 26
const CLEAR_M: float = 8.0     # between the lane's middle and anything solid
const TRIES: int = 6
const LOOK_USEC: int = 4000    # a frame's share of looking for solid things
const SEA_CELLS: int = 2500    # water smaller than this is a lagoon

var grid: SphereGrid
var cells: SphereCells
var radius: float
## Unit direction, metres -> [[unit dir, radius m]]: the solid pieces near a place (outskirts_field.gd).
var solids: Callable
var _shut: Dictionary = {}     # cells with something solid in the way
var _state: PackedByteArray    # copies: the search runs beside the game
var _flags: PackedByteArray
var _found := PackedInt32Array()
var _planet: String
var _save_flags: Dictionary


func setup(p_grid: SphereGrid, p_cells: SphereCells, p_radius: float) -> void:
	grid = p_grid
	cells = p_cells
	radius = p_radius
	_planet = PlanetCfg.current
	_save_flags = GameState.flags
	_state = cells.state.duplicate()
	_flags = cells.flags.duplicate()


# A search can outlive the sea it started on. Only the main thread asks about nodes.
func _same_sea() -> bool:
	if _planet != PlanetCfg.current or not is_same(_save_flags, GameState.flags):
		return false
	if solids.is_null():
		return true
	if not solids.is_valid():
		return false
	var field: Object = solids.get_object()
	return not field is Node or SiteReach._alive(field)


func here(run: Variant) -> bool:
	if not SiteReach._alive(run) or not _same_sea():
		return false
	var world: Node = run.get_parent()
	return SiteReach._alive(world) and world.get("launching") != true


func open(c: int) -> bool:
	return c >= 0 and _state[c] == WATER and _flags[c] & (SphereCells.F_SITE | SphereCells.F_HUB) == 0


## Whether the cell and all round it is open water.
func roomy(c: int) -> bool:
	if not open(c) or _shut.has(c):
		return false
	for n: int in grid.neighbors(c):
		if not open(n):
			return false
	return true


## Moorings for a base, the nearest first and each a little further on.
func moorings(hub: Vector3, within_m: float, count: int) -> PackedInt32Array:
	var found: Array = []
	for c: int in grid.cells_within(hub, within_m):
		if roomy(c):
			found.append([hub.angle_to(grid.centers[c]) * radius, c])
	found.sort()
	var out := PackedInt32Array()
	for e: Array in found:
		var apart: bool = true
		for o: int in out:
			apart = apart and grid.distance_m(o, int(e[1])) > 60.0
		if apart and _is_sea(int(e[1])):
			out.append(int(e[1]))
			if out.size() == count:
				break
	return out


func _is_sea(c: int) -> bool:
	var seen: Dictionary = {c: true}
	var front: Array[int] = [c]
	while not front.is_empty() and seen.size() < SEA_CELLS:
		for n: int in grid.neighbors(front.pop_front()):
			if not seen.has(n) and open(n):
				seen[n] = true
				front.append(n)
	return seen.size() >= SEA_CELLS


## The lane's cells from `a` to `b`, empty when the sea does not join them. The search runs on
## a worker, a slow computer would otherwise wait for it for a minute.
func find(a: int, b: int, tree: SceneTree) -> PackedInt32Array:
	var lane := PackedInt32Array()
	for turn: int in TRIES:
		var task: int = WorkerThreadPool.add_task(_search.bind(a, b), false, "mail boat lane")
		while not WorkerThreadPool.is_task_completed(task):
			await tree.process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		if not _same_sea():
			return PackedInt32Array()
		lane = _found
		if lane.is_empty() or not await _shut_solids(lane, a, b, tree):
			break
	return lane if _same_sea() else PackedInt32Array()


func _shut_solids(lane: PackedInt32Array, a: int, b: int, tree: SceneTree) -> bool:
	if solids.is_null() or not _same_sea():
		return false
	var more: bool = false
	var t0: int = Time.get_ticks_usec()
	for i: int in range(0, lane.size(), 2):
		if Time.get_ticks_usec() - t0 > LOOK_USEC:
			await tree.process_frame
			if solids.is_null() or not _same_sea():
				return false
			t0 = Time.get_ticks_usec()
		for s: Array in solids.call(grid.centers[lane[i]], 45.0):
			for c: int in lane.slice(maxi(i - 2, 0), i + 3):
				if c != a and c != b and not _shut.has(c) and grid.centers[c].angle_to(s[0]) * radius < float(s[1]) + CLEAR_M:
					_shut[c] = true
					more = true
	return more


## A* with whole metres as costs: the open cells lie in one list per cost.
func _search(a: int, b: int) -> void:
	var cost: Dictionary = {a: 0}
	var from: Dictionary = {a: -1}
	var shut: Dictionary = {}
	var at: int = int(grid.distance_m(a, b))
	var last: int = at
	var lists: Dictionary = {at: [a]}
	while at <= last:
		if not lists.has(at) or (lists[at] as Array).is_empty():
			lists.erase(at)
			at += 1
			continue
		var c: int = (lists[at] as Array).pop_back()
		if shut.has(c):
			continue
		shut[c] = true
		if c == b:
			break
		for n: int in grid.neighbors(c):
			if shut.has(n) or not open(n) or _shut.has(n):
				continue
			var g: int = int(cost[c]) + ceili(grid.distance_m(c, n)) + (0 if roomy(n) else SHORE_COST)
			if g < int(cost.get(n, 1 << 30)):
				cost[n] = g
				from[n] = c
				var f: int = maxi(g + int(grid.distance_m(n, b)), at)
				if not lists.has(f):
					lists[f] = []
				(lists[f] as Array).append(n)
				last = maxi(last, f)
	var out := PackedInt32Array()
	var c: int = b if shut.has(b) else -1
	while c >= 0:
		out.append(c)
		c = from[c]
	out.reverse()
	_found = out


## The lane as a line of unit directions, its corners taken off.
static func line(p_grid: SphereGrid, lane: Array) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for c: Variant in lane:
		pts.append(p_grid.centers[int(c)])
	for turn: int in 4:
		var next: PackedVector3Array = pts.duplicate()
		for i: int in range(1, pts.size() - 1):
			next[i] = (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]).normalized()
		pts = next
	return pts
