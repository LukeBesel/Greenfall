extends SphereCrew
## [F039] PENDING INTEGRATION, not live. The proposed change to SphereCrew._pocket_of
## (docs/fable/F039.md) as an override, so the real crew can be run with it.
##
## A pocket flood stops 1200 m from the base nearest its first hex. Open land goes on past that
## line, so the next flood, started beyond it, runs into hexes that already carry a number, stops
## there and takes a new number for itself: one piece of land, two pocket numbers, and
## _strict_way says "no strict route" for any trip across the line. Here a flood that meets
## another pocket's hexes joins the two numbers instead.

var _pocket_join: Dictionary = {}  # pocket number -> the number it was joined to


func _pocket_root(id: int) -> int:
	while _pocket_join.has(id):
		id = int(_pocket_join[id])
	return id


func _pocket_of(c: int) -> int:
	if _pocket_blocked != blocked.size() or _pocket.is_empty():
		_pocket.clear()
		_pocket_join.clear()
		_pocket_blocked = blocked.size()
	if cells.state[c] == 5 or blocked.has(c):
		return -1
	if _pocket.has(c):
		return _pocket_root(int(_pocket[c]))
	_pocket_n += 1
	_pocket[c] = _pocket_n
	var o: Vector3 = grid.centers[nearest_hub(grid.centers[c])]
	var lim: float = (maxf(region_m(), 600.0) + 600.0) / surface.radius
	var q: PackedInt32Array = PackedInt32Array([c])
	var i: int = 0
	while i < q.size():
		var cur: int = q[i]
		i += 1
		for k: int in grid.nbr_count[cur]:
			var nb: int = grid.nbr[cur * SphereGrid.MAX_N + k]
			if _pocket.has(nb):
				var other := _pocket_root(int(_pocket[nb]))
				var mine := _pocket_root(_pocket_n)
				if other != mine:
					_pocket_join[mine] = other
				continue
			if cells.state[nb] == 5 or blocked.has(nb) or o.angle_to(grid.centers[nb]) > lim:
				continue
			_pocket[nb] = _pocket_n
			q.append(nb)
	return _pocket_root(_pocket_n)
