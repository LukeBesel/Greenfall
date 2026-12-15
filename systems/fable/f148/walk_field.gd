extends RefCounted
## F148 | Walking distance to one goal over the land hexes, grown outward from the goal and paid
## for a little at a time. Not wired into the game.
##
## The number beside the guide today is the straight ground distance (OrbitUp.ground_dist), which
## keeps falling while Lumi walks into a river bend or a pocket of shore that has no way through.
## This field answers "how far is it on foot" for any hex it has reached:
##   aim(goal)            start again from a new goal (nothing is computed yet)
##   grow(budget)         settle at most `budget` more hexes, nearest to the goal first
##   metres(cell)         the walk in metres, or -1 while the field has not reached that hex
##   closed()             the land joined to the goal is used up: hexes still unknown cannot be
##                        walked to at all
## Steps go to the six neighbours and to the six hexes one diagonal further when both hexes
## between are dry, so a walk across open ground measures within a few percent of the straight line.

var grid: SphereGrid
var passable: Callable  # func(cell: int) -> bool
var goal := -1
var cap := 20000
var settled := 0

var _dist := {}  # cell -> metres, final once in _done
var _done := {}
var _heap_d := PackedFloat32Array()
var _heap_c := PackedInt32Array()
var _exhausted := false


func _init(p_grid: SphereGrid, p_passable: Callable) -> void:
	grid = p_grid
	passable = p_passable


func aim(cell: int) -> void:
	goal = cell
	_dist = {cell: 0.0}
	_done = {}
	_heap_d = PackedFloat32Array([0.0])
	_heap_c = PackedInt32Array([cell])
	_exhausted = false
	settled = 0


func closed() -> bool:
	return _exhausted


func full() -> bool:
	return settled >= cap


func metres(cell: int) -> float:
	return float(_dist[cell]) if _done.has(cell) else -1.0


## Grows until `cell` is known, the land is used up, the cap is reached or `budget` is spent.
## Returns the hexes settled by this call.
func grow(budget: int, cell: int = -1) -> int:
	var n := 0
	while n < budget and not _heap_c.is_empty() and settled < cap and not (cell >= 0 and _done.has(cell)):
		var c := _pop()
		if _done.has(c):
			continue
		_done[c] = true
		settled += 1
		n += 1
		var here: float = _dist[c]
		var at: Vector3 = grid.centers[c]
		var ring: PackedInt32Array = grid.neighbors(c)
		var open := {}
		for nb: int in ring:
			if passable.call(nb):
				open[nb] = true
				_relax(nb, here + at.angle_to(grid.centers[nb]) * grid.radius_m)
		# One diagonal further: reached between two dry neighbours that touch each other.
		for nb: int in open:
			for far: int in grid.neighbors(nb):
				if far == c or open.has(far) or _done.has(far) or far in ring or not passable.call(far):
					continue
				var shared := 0
				for back: int in grid.neighbors(far):
					if open.has(back):
						shared += 1
				if shared >= 2:
					_relax(far, here + at.angle_to(grid.centers[far]) * grid.radius_m)
	if _heap_c.is_empty():
		_exhausted = true
	return n


func _relax(cell: int, d: float) -> void:
	if _done.has(cell) or d >= float(_dist.get(cell, INF)):
		return
	_dist[cell] = d
	_push(d, cell)


func _push(d: float, c: int) -> void:
	_heap_d.append(d)
	_heap_c.append(c)
	var i := _heap_d.size() - 1
	while i > 0:
		var up := (i - 1) >> 1
		if _heap_d[up] <= _heap_d[i]:
			break
		_swap(i, up)
		i = up


func _pop() -> int:
	var top := _heap_c[0]
	var last := _heap_d.size() - 1
	_heap_d[0] = _heap_d[last]
	_heap_c[0] = _heap_c[last]
	_heap_d.resize(last)
	_heap_c.resize(last)
	var i := 0
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var s := i
		if l < last and _heap_d[l] < _heap_d[s]:
			s = l
		if r < last and _heap_d[r] < _heap_d[s]:
			s = r
		if s == i:
			break
		_swap(i, s)
		i = s
	return top


func _swap(a: int, b: int) -> void:
	var d := _heap_d[a]
	_heap_d[a] = _heap_d[b]
	_heap_d[b] = d
	var c := _heap_c[a]
	_heap_c[a] = _heap_c[b]
	_heap_c[b] = c
