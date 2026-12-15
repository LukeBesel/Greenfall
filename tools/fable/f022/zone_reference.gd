extends RefCounted
## F022 reference for painted Clean orders, written apart from SphereCrew.
## A patch is a maximal set of painted cells joined edge to edge. It leaves the
## order only when every cell in it is clean. It is announced when at least one
## of its cells was painted (or loaded) dirty. Connectivity comes from a
## union-find over the grid's neighbour table, not from a flood fill.

var grid: SphereGrid
var painted := {}
var pending := {}
var _parent := {}


func _init(p_grid: SphereGrid) -> void:
	grid = p_grid


func paint(cell: int, dirty: bool) -> void:
	if painted.has(cell):
		return
	painted[cell] = true
	if dirty:
		pending[cell] = true


func erase(cell: int) -> void:
	painted.erase(cell)
	pending.erase(cell)


## A load keeps the paint. Only tiles still dirty can announce later.
func reload(is_dirty: Callable) -> void:
	pending.clear()
	for c: int in painted:
		if is_dirty.call(c):
			pending[c] = true


func _find(c: int) -> int:
	while int(_parent[c]) != c:
		_parent[c] = _parent[int(_parent[c])]
		c = int(_parent[c])
	return c


func patches() -> Array:
	_parent.clear()
	for c: int in painted:
		_parent[c] = c
	for c: int in painted:
		for nb: int in grid.neighbors(c):
			if painted.has(nb):
				var a := _find(c)
				var b := _find(nb)
				if a != b:
					_parent[a] = b
	var groups := {}
	for c: int in painted:
		var root := _find(c)
		if not groups.has(root):
			groups[root] = []
		(groups[root] as Array).append(c)
	return groups.values()


## Removes every finished patch. Returns the sizes of those to announce.
func settle(is_dirty: Callable) -> Array[int]:
	var out: Array[int] = []
	for patch: Array in patches():
		var done := true
		for c: int in patch:
			if is_dirty.call(c):
				done = false
				break
		if not done:
			continue
		var worked := false
		for c: int in patch:
			if pending.erase(c):
				worked = true
			painted.erase(c)
		if worked:
			out.append(patch.size())
	return out
