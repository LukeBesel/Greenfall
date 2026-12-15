extends RefCounted
## F028. Edge-connected patches of a painted order, kept up to date while
## cells are painted, erased and finished, so "is this patch complete?" costs
## no flood fill.
##
## SphereCrew._completed_patch floods a whole patch for every finished hex
## (and prune_zones once more each second). On a patch of N cells cleaned one
## by one that is N floods of N cells. Here a patch is a union-find set with
## its member list and a count of unfinished cells:
## - paint: one new set, joined to each painted neighbour (smaller list into
##   the larger);
## - finish / reopen a cell: one counter;
## - erase: joins cannot be undone, so the set is marked stale and rebuilt by
##   one flood of that set alone at the next question about it. Erasing a
##   whole stroke floods once, not once per cell.
##
## The grid is only read (`nbr`, `nbr_count`). Nothing here is live in the
## game: tests/test_fable_028.gd proves it equal to the crew's own flood, and
## docs/fable/F028.md holds the proposed wiring.

const MAX_N := 6

var _nbr: PackedInt32Array
var _nbr_count: PackedByteArray
var _parent := {}  # cell -> cell
var _members := {}  # root -> PackedInt32Array
var _open := {}  # root -> unfinished cells in the set
var _done := {}  # cell -> true while finished
var _stale := {}  # root -> true: an erase may have split it
var _gone := {}  # erased cells still named in a stale member list
## Cells visited by rebuilds since the last reset (the work a flood fill costs).
var flooded := 0


func _init(nbr: PackedInt32Array, nbr_count: PackedByteArray) -> void:
	_nbr = nbr
	_nbr_count = nbr_count


func size() -> int:
	return _parent.size() - _gone.size()


func has(cell: int) -> bool:
	return _parent.has(cell) and not _gone.has(cell)


func _find(cell: int) -> int:
	var root := cell
	while int(_parent[root]) != root:
		root = int(_parent[root])
	while int(_parent[cell]) != root:
		var up := int(_parent[cell])
		_parent[cell] = root
		cell = up
	return root


func _join(a: int, b: int) -> int:
	if a == b:
		return a
	var ma: PackedInt32Array = _members[a]
	var mb: PackedInt32Array = _members[b]
	if ma.size() < mb.size():
		var swap := a
		a = b
		b = swap
		var held := ma
		ma = mb
		mb = held
	ma.append_array(mb)
	_members[a] = ma
	_members.erase(b)
	_parent[b] = a
	_open[a] = int(_open[a]) + int(_open[b])
	_open.erase(b)
	if _stale.erase(b):
		_stale[a] = true
	return a


## Paint `cell`. `done`: it needs no work already.
func add(cell: int, done: bool = false) -> void:
	var root := cell
	if _gone.erase(cell):
		# Painted again before its stale patch was settled: still listed there.
		root = _find(cell)
		if done:
			_done[cell] = true
		else:
			_open[root] = int(_open[root]) + 1
	elif _parent.has(cell):
		set_done(cell, done)
		return
	else:
		_parent[cell] = cell
		_members[cell] = PackedInt32Array([cell])
		_open[cell] = 0 if done else 1
		if done:
			_done[cell] = true
	for k: int in _nbr_count[cell]:
		var nb := _nbr[cell * MAX_N + k]
		if _parent.has(nb) and not _gone.has(nb):
			root = _join(root, _find(nb))


## Erase the paint on `cell`. Its patch may fall apart: settled lazily.
func erase(cell: int) -> void:
	if not _parent.has(cell):
		return
	var root := _find(cell)
	if not _done.erase(cell):
		_open[root] = int(_open[root]) - 1
	var list: PackedInt32Array = _members[root]
	if list.size() == 1:
		_parent.erase(cell)
		_members.erase(root)
		_open.erase(root)
		_stale.erase(root)
		return
	# The member list keeps the erased cell until the rebuild drops it.
	_parent[cell] = root
	_gone[cell] = true
	_stale[root] = true


## A painted cell's work was finished (or came back).
func set_done(cell: int, done: bool) -> void:
	if not _parent.has(cell) or _gone.has(cell) or _done.has(cell) == done:
		return
	var root := _find(cell)
	if done:
		_done[cell] = true
		_open[root] = int(_open[root]) - 1
	else:
		_done.erase(cell)
		_open[root] = int(_open[root]) + 1


## One flood of a stale set: its erased cells go, the rest is split into the
## patches that are still edge-connected.
func _settle(root: int) -> void:
	if not _stale.erase(root):
		return
	var list: PackedInt32Array = _members[root]
	_members.erase(root)
	_open.erase(root)
	var live := {}
	for c: int in list:
		if _gone.erase(c):
			_parent.erase(c)
		else:
			live[c] = true
	for seed: int in list:
		if not live.has(seed):
			continue
		live.erase(seed)
		var patch := PackedInt32Array([seed])
		var open := 0
		var i := 0
		while i < patch.size():
			var c := patch[i]
			i += 1
			flooded += 1
			_parent[c] = seed
			if not _done.has(c):
				open += 1
			for k: int in _nbr_count[c]:
				var nb := _nbr[c * MAX_N + k]
				if live.erase(nb):
					patch.append(nb)
		_members[seed] = patch
		_open[seed] = open


func _root(cell: int) -> int:
	if not _parent.has(cell) or _gone.has(cell):
		return -1
	var root := _find(cell)
	if _stale.has(root):
		_settle(root)
		root = _find(cell)
	return root


## A stable name for the patch `cell` lies in until the next paint or erase
## that touches it (-1: not painted).
func patch_id(cell: int) -> int:
	return _root(cell)


## Every cell of the patch of `cell` (empty: not painted).
func patch_of(cell: int) -> PackedInt32Array:
	var root := _root(cell)
	return _members[root] if root >= 0 else PackedInt32Array()


## Unfinished cells left in the patch of `cell` (-1: not painted).
func open_in(cell: int) -> int:
	var root := _root(cell)
	return int(_open[root]) if root >= 0 else -1


## The whole edge-connected patch of `cell` is finished.
func complete(cell: int) -> bool:
	return open_in(cell) == 0


## Erase a whole patch at once (the order is done) and return its cells.
func take(cell: int) -> PackedInt32Array:
	var root := _root(cell)
	if root < 0:
		return PackedInt32Array()
	var list: PackedInt32Array = _members[root]
	for c: int in list:
		_parent.erase(c)
		_done.erase(c)
	_members.erase(root)
	_open.erase(root)
	return list


## How many patches there are now (settles every stale set).
func patch_count() -> int:
	for root: int in _stale.keys():
		_settle(root)
	return _members.size()


## Any painted cell still unfinished? No flood: erased cells already left the
## counts.
func any_open() -> bool:
	for root: int in _open:
		if int(_open[root]) > 0:
			return true
	return false
