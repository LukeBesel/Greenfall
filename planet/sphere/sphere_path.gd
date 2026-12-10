class_name SpherePath
extends RefCounted
## [smove] A* over a GeoSphere cell graph (neighbours in CSR form), heuristic = great-circle
## angle. `passable.call(cell) -> bool` (optional) blocks cells (water, buildings).
## A path across a level-7 globe (~1.7 km between hubs, ~170 hops) expands a few thousand cells.


static func astar(grid: GeoSphere, from: int, to: int, passable: Callable = Callable(), max_expand: int = 60000) -> PackedInt32Array:
	if from == to:
		return PackedInt32Array([to])
	var goal: Vector3 = grid.centers[to]
	var g := {from: 0.0}
	var came := {}
	var closed := {}
	var heap_f := PackedFloat32Array([grid.centers[from].angle_to(goal)])
	var heap_c := PackedInt32Array([from])
	var expanded: int = 0
	while not heap_c.is_empty():
		var cur: int = _pop(heap_f, heap_c)
		if cur == to:
			return _rebuild(came, to)
		if closed.has(cur):
			continue
		closed[cur] = true
		expanded += 1
		if expanded > max_expand:
			break
		var gc: float = g[cur]
		var cdir: Vector3 = grid.centers[cur]
		for k: int in range(grid.neighbor_start[cur], grid.neighbor_start[cur + 1]):
			var nb: int = grid.neighbor_list[k]
			if closed.has(nb):
				continue
			if passable.is_valid() and nb != to and not passable.call(nb):
				continue
			var ng: float = gc + cdir.angle_to(grid.centers[nb])
			if g.has(nb) and ng >= g[nb]:
				continue
			g[nb] = ng
			came[nb] = cur
			_push(heap_f, heap_c, ng + grid.centers[nb].angle_to(goal), nb)
	return PackedInt32Array()


## [orbC] The same A* on a SphereGrid (the walkable globe's grid: neighbours in fixed strides of
## SphereGrid.MAX_N). `max_expand` caps the cells expanded (a goal far round a lake fails there).
## [perf] Book-keeping in packed arrays kept between calls and stamped per search (it used three
## Dictionaries: a capped 6000-cell search took 30-50 ms headless, and late game Haul Bugs ran two
## back to back for bales across a lake). Same expansions in the same order, same paths. Main
## thread only (the scratch arrays are shared).
static var _gen: int = 0
static var _seen := PackedInt32Array()    # == _gen: _g and _came hold this search's values
static var _closed := PackedInt32Array()  # == _gen: expanded in this search
static var _g := PackedFloat64Array()
static var _came := PackedInt32Array()


static func astar_grid(grid: SphereGrid, from: int, to: int, passable: Callable = Callable(), max_expand: int = 20000) -> PackedInt32Array:
	if from == to:
		return PackedInt32Array([to])
	var n: int = grid.cell_count()
	if _seen.size() < n or _gen >= 0x7ffffff0:
		_seen = PackedInt32Array()
		_seen.resize(n)
		_closed = PackedInt32Array()
		_closed.resize(n)
		_g = PackedFloat64Array()
		_g.resize(n)
		_came = PackedInt32Array()
		_came.resize(n)
		_gen = 0
	_gen += 1
	var gen: int = _gen
	var check: bool = passable.is_valid()
	var goal: Vector3 = grid.centers[to]
	_seen[from] = gen
	_g[from] = 0.0
	_came[from] = -1
	var heap_f := PackedFloat32Array([grid.centers[from].angle_to(goal)])
	var heap_c := PackedInt32Array([from])
	var expanded: int = 0
	while not heap_c.is_empty():
		var cur: int = _pop(heap_f, heap_c)
		if cur == to:
			var out := PackedInt32Array([to])
			var c: int = to
			while c != from:
				c = _came[c]
				out.append(c)
			out.reverse()
			return out
		if _closed[cur] == gen:
			continue
		_closed[cur] = gen
		expanded += 1
		if expanded > max_expand:
			break
		var gc: float = _g[cur]
		var cdir: Vector3 = grid.centers[cur]
		var base: int = cur * SphereGrid.MAX_N
		for k: int in grid.nbr_count[cur]:
			var nb: int = grid.nbr[base + k]
			if _closed[nb] == gen:
				continue
			if check and nb != to and not passable.call(nb):
				continue
			var ng: float = gc + cdir.angle_to(grid.centers[nb])
			if _seen[nb] == gen and ng >= _g[nb]:
				continue
			_seen[nb] = gen
			_g[nb] = ng
			_came[nb] = cur
			_push(heap_f, heap_c, ng + grid.centers[nb].angle_to(goal), nb)
	return PackedInt32Array()


## Cell path -> unit directions, dropping the start cell.
static func to_dirs(grid: GeoSphere, cells: PackedInt32Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in range(1, cells.size()):
		out.append(grid.centers[cells[i]])
	return out


static func _rebuild(came: Dictionary, to: int) -> PackedInt32Array:
	var out := PackedInt32Array([to])
	var c: int = to
	while came.has(c):
		c = came[c]
		out.append(c)
	out.reverse()
	return out


static func _push(hf: PackedFloat32Array, hc: PackedInt32Array, f: float, c: int) -> void:
	hf.append(f)
	hc.append(c)
	var i: int = hf.size() - 1
	while i > 0:
		var p: int = (i - 1) >> 1
		if hf[p] <= hf[i]:
			break
		var tf: float = hf[p]
		hf[p] = hf[i]
		hf[i] = tf
		var tc: int = hc[p]
		hc[p] = hc[i]
		hc[i] = tc
		i = p


static func _pop(hf: PackedFloat32Array, hc: PackedInt32Array) -> int:
	var top: int = hc[0]
	var last: int = hf.size() - 1
	hf[0] = hf[last]
	hc[0] = hc[last]
	hf.resize(last)
	hc.resize(last)
	var i: int = 0
	var n: int = last
	while true:
		var l: int = i * 2 + 1
		var r: int = l + 1
		var m: int = i
		if l < n and hf[l] < hf[m]:
			m = l
		if r < n and hf[r] < hf[m]:
			m = r
		if m == i:
			break
		var tf: float = hf[m]
		hf[m] = hf[i]
		hf[i] = tf
		var tc: int = hc[m]
		hc[m] = hc[i]
		hc[i] = tc
		i = m
	return top
