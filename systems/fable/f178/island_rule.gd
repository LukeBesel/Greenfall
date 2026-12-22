extends SphereCrew
## F178: a painted order that touches dirty ground no robot can reach. A real SphereCrew
## with the completion test replaced, so today's rule and the candidate run on the same
## trace. Not wired into the game.
##
##   base   today's rule: a painted patch is finished when every tile in it is clean
##   reach  a painted patch is finished when every tile the crew can reach is clean. Tiles
##          it cannot reach keep their paint and wait quietly: they do not count as an
##          open order, and they become ordinary painted work again the moment a way opens
##          (bridge repaired, water gone, Lumi cleans them herself).
##
## "Can reach" is the dispatcher's own test (haul_land: land joined to the base's scale
## without crossing water or a closed bridge), so a tile is parked exactly when today's
## search already refuses to hand it out.

var rule := "base"
var parked_now := 0  ## tiles left painted by the last completion
var _closing := false


## Dirty land with a land way to the scale of a base whose orders cover it.
func reachable(c: int) -> bool:
	if cells.state[c] == 5:
		return true  # water is never a cleaner's tile
	var hub_list: Array = Array(hubs) if not hubs.is_empty() else [hub_cell]
	for hub: int in hub_list:
		if _zone_reaches(hub, c) and haul_land(hub, c).has(c):
			return true
	return false


func parked(c: int) -> bool:
	return cells.is_dirty(c) and not reachable(c)


func zone_cell_done(role: String, c: int) -> bool:
	if _closing and role == "clean" and parked(c):
		return true
	return super(role, c)


func _open_paint(zone: Dictionary) -> bool:
	if rule == "base":
		return super(zone)
	for c: int in zone:
		if cells.is_dirty(c) and not _claimed.has(c) and float(_skip.get(c, -1.0)) < _t and reachable(c):
			return true
	return false


## Today's search hands out a painted tile outside the region even when no road leads to
## it ("or not _local_cell"); the robot then finds no route and stops. Leave those out.
func _free_target(from: int, hub: int, lim: float, role: String, zone: Dictionary = {}, avoid: Dictionary = {}, bank_goal: bool = false, assigning: bool = false) -> int:
	if rule != "base" and role == "clean" and not zone.is_empty():
		var skip := {}
		for c: int in zone:
			if parked(c):
				skip[c] = true
		if not skip.is_empty():
			skip.merge(avoid)
			avoid = skip
	return super(from, hub, lim, role, zone, avoid, bank_goal, assigning)


func _completed_patch(seed: int, z: Dictionary, seen: Dictionary) -> int:
	if rule == "base" or seen.has(seed) or not z.has(seed):
		return super(seed, z, seen)
	# The same flood as today, only to list the tiles nobody can reach.
	var patch: Array[int] = [seed]
	var mine := {seed: true}
	var held: Array[int] = []
	var i := 0
	while i < patch.size():
		var cell := patch[i]
		i += 1
		if parked(cell):
			held.append(cell)
		for nb: int in grid.neighbors(cell):
			if z.has(nb) and not mine.has(nb):
				mine[nb] = true
				patch.append(nb)
	if held.is_empty():
		return super(seed, z, seen)
	# Only real work earns the finished cue: a parked tile never counts as done work.
	var pending: Array[int] = []
	for c: int in held:
		if _pending_area.erase(c):
			pending.append(c)
	_closing = true
	var n: int = super(seed, z, seen)
	_closing = false
	for c: int in pending:
		_pending_area[c] = true
	if n <= 0:
		return n
	for c: int in held:
		z[c] = true  # the paint stays on what is left
	parked_now = held.size()
	return n - held.size()
