extends RefCounted
## [F109] PROTOTYPE, not wired into the game. A work-spreading policy for cleaners on one painted
## area, driven from outside the crew: call after_tick() after SphereCrew.tick().
##
## The crew's own rule sends each cleaner to the nearest free painted tile. On a winding block one
## tile wide that puts the whole group on the same few tiles of the frontier, and each cleaner then
## drives past its colleagues to the next free tile (leapfrog). This policy gives every cleaner on
## a painted group its own stretch of it:
##   1. the open tiles of the group are split into as many territories as it has cleaners, grown
##      from seeds spread as far apart as the group allows (distance counted along the group's own
##      tiles, so a winding block is cut along its length);
##   2. territories are handed out so the total drive to them is short;
##   3. a cleaner that has just claimed a tile outside its territory is turned to the nearest free
##      tile inside it; a tile it has started working is never taken away;
##   4. when a territory is finished, what is left is split again among everyone.
## It reads and sets only records the crew code already keeps (_claimed, job) through the crew's
## own _drop_job and _route_to. Nothing is saved.

var crew: SphereCrew
## Groups smaller than this per cleaner are left to the crew's own rule (nothing to spread).
var min_tiles_per_cleaner: int = 2
## Only groups at least this stretched are spread: the longest way through the group, in tiles,
## divided by its tile count. A strip one tile wide is 1.0, a round blob of 24 about 0.2. The sweep
## in docs/fable/F109.md found nothing to gain on blobs. 0.0 spreads every group.
var min_stretch: float = 0.5
var redirects: int = 0
var splits: int = 0
var _territory: Dictionary = {}  # slot -> {cell: true}
var _group_key: Dictionary = {}  # slot -> key of the split it belongs to
var _last_job: Dictionary = {}  # slot -> job seen after the previous tick
var _stretch: Dictionary = {}  # "first tile:size" -> stretch of that group


## The longest way through `group` along its own tiles, over its tile count (two sweeps).
static func stretch_of(g: SphereGrid, group: Array) -> float:
	if group.size() < 2:
		return 1.0
	var gset: Dictionary = {}
	for cell: int in group:
		gset[cell] = true
	var far: int = int(group[0])
	var longest: int = 0
	for pass_i: int in 2:
		var d: Dictionary = steps_within(g, gset, far)
		for cell: int in d:
			if int(d[cell]) > longest or (int(d[cell]) == longest and cell < far and pass_i == 0):
				longest = int(d[cell])
				far = cell
	return float(longest + 1) / group.size()


func attach(p_crew: SphereCrew) -> RefCounted:
	crew = p_crew
	return self


## Connected groups of painted tiles that still have open work: Array of Array[int].
static func open_groups(c: SphereCrew, zone: Dictionary) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for start: int in zone:
		if seen.has(start):
			continue
		var comp: Array[int] = []
		var stack: Array[int] = [start]
		seen[start] = true
		while not stack.is_empty():
			var cell: int = stack.pop_back()
			comp.append(cell)
			for n: int in c.grid.neighbors(cell):
				if zone.has(n) and not seen.has(n):
					seen[n] = true
					stack.append(n)
		comp.sort()
		out.append(comp)
	return out


## Steps from `from` to every tile of `group`, moving only on the group's tiles.
static func steps_within(g: SphereGrid, group: Dictionary, from: int) -> Dictionary:
	var dist: Dictionary = {from: 0}
	var front: Array[int] = [from]
	while not front.is_empty():
		var nxt: Array[int] = []
		for cell: int in front:
			for n: int in g.neighbors(cell):
				if group.has(n) and not dist.has(n):
					dist[n] = int(dist[cell]) + 1
					nxt.append(n)
		front = nxt
	return dist


## Split `open` (tiles of one group still to do) into `k` territories. Deterministic.
static func split(g: SphereGrid, group: Array, open: Array, k: int) -> Array:
	var gset: Dictionary = {}
	for cell: int in group:
		gset[cell] = true
	k = mini(k, open.size())
	if k <= 1:
		var all: Dictionary = {}
		for cell: int in open:
			all[cell] = true
		return [all]
	# Seeds: one end of the group first (the tile farthest from an arbitrary open tile), then each
	# time the open tile farthest from every seed so far.
	var d0: Dictionary = steps_within(g, gset, int(open[0]))
	var first: int = int(open[0])
	for cell: int in open:
		if int(d0.get(cell, 0)) > int(d0.get(first, 0)):
			first = cell
	var seeds: Array[int] = [first]
	var dists: Array = [steps_within(g, gset, first)]
	while seeds.size() < k:
		var best: int = -1
		var best_d: int = -1
		for cell: int in open:
			var m: int = 1 << 30
			for d: Dictionary in dists:
				m = mini(m, int(d.get(cell, 1 << 20)))
			if m > best_d:
				best_d = m
				best = cell
		seeds.append(best)
		dists.append(steps_within(g, gset, best))
	var parts: Array = []
	for i: int in k:
		parts.append({})
	for cell: int in open:
		var who: int = 0
		for i: int in range(1, k):
			if int((dists[i] as Dictionary).get(cell, 1 << 20)) < int((dists[who] as Dictionary).get(cell, 1 << 20)):
				who = i
		(parts[who] as Dictionary)[cell] = true
	return parts


func _cleaners_on(group: Dictionary) -> Array:
	var out: Array = []
	for u: Dictionary in crew.units:
		if str(u["role"]) != "clean" or not crew.is_called(u):
			continue
		var job: int = int(u["job"])
		if group.has(job) or (job < 0 and _territory.has(int(u["slot"])) and _group_key.get(int(u["slot"]), "") != ""):
			out.append(u)
	return out


func _nearest_free(u: Dictionary, part: Dictionary) -> int:
	var here: Vector3 = crew.unit_dir(u)
	var best: int = -1
	var best_d: float = INF
	for cell: int in part:
		if not crew.cells.is_dirty(cell) or (crew._claimed.has(cell) and cell != int(u["job"])):
			continue
		if float(crew._skip.get(cell, -1.0)) >= crew._t:
			continue
		var d: float = here.angle_to(crew.grid.centers[cell])
		if d < best_d or (d == best_d and cell < best):
			best_d = d
			best = cell
	return best


func _send(u: Dictionary, cell: int) -> void:
	if cell < 0 or cell == int(u["job"]):
		return
	crew._drop_job(u)
	crew._claimed[cell] = u["name"]
	u["job"] = cell
	u["idle"] = ""
	if not crew._route_to(u, cell, "go"):
		return
	redirects += 1


func _resplit(group: Array, team: Array) -> void:
	var open: Array = []
	for cell: int in group:
		if crew.cells.is_dirty(cell):
			open.append(cell)
	var parts: Array = split(crew.grid, group, open, team.size())
	splits += 1
	# Hand out: repeatedly the closest (cleaner, territory) pair. A tile already being worked
	# keeps its cleaner in the territory that holds it.
	var free_u: Array = team.duplicate()
	var free_p: Array = parts.duplicate()
	var key: String = "%d:%d" % [int(group[0]), splits]
	for u: Dictionary in team:
		_territory.erase(int(u["slot"]))
	for u: Dictionary in team:
		if str(u["mode"]) == "work":
			for p: Dictionary in free_p:
				if p.has(int(u["job"])):
					_territory[int(u["slot"])] = p
					_group_key[int(u["slot"])] = key
					free_p.erase(p)
					free_u.erase(u)
					break
	while not free_u.is_empty() and not free_p.is_empty():
		var bu: Dictionary = {}
		var bp: Dictionary = {}
		var bd: float = INF
		for u: Dictionary in free_u:
			var here: Vector3 = crew.unit_dir(u)
			for p: Dictionary in free_p:
				var d: float = INF
				for cell: int in p:
					d = minf(d, here.angle_to(crew.grid.centers[cell]))
				if d < bd:
					bd = d
					bu = u
					bp = p
		_territory[int(bu["slot"])] = bp
		_group_key[int(bu["slot"])] = key
		free_u.erase(bu)
		free_p.erase(bp)
	for u: Dictionary in free_u:  # more cleaners than open tiles: the crew's own rule decides
		_group_key.erase(int(u["slot"]))


func after_tick() -> void:
	var zone: Dictionary = crew.zones.get("clean", {})
	if zone.is_empty():
		_territory.clear()
		_group_key.clear()
		_last_job.clear()
		return
	for group: Array in open_groups(crew, zone):
		var gset: Dictionary = {}
		for cell: int in group:
			gset[cell] = true
		var team: Array = []
		for u: Dictionary in crew.units:
			if str(u["role"]) == "clean" and gset.has(int(u["job"])):
				team.append(u)
		if team.size() < 2:
			continue
		if min_stretch > 0.0:
			var gk: String = "%d:%d" % [int(group[0]), group.size()]
			if not _stretch.has(gk):
				_stretch[gk] = stretch_of(crew.grid, group)
			if float(_stretch[gk]) < min_stretch:
				continue
		var open_n: int = 0
		for cell: int in group:
			if crew.cells.is_dirty(cell):
				open_n += 1
		if open_n < team.size() * min_tiles_per_cleaner:
			for u: Dictionary in team:
				_territory.erase(int(u["slot"]))
			continue
		# Split again when a cleaner joined, or one's territory has no free tile left for it.
		var again: bool = false
		for u: Dictionary in team:
			var slot: int = int(u["slot"])
			if not _territory.has(slot):
				again = true
			elif _nearest_free(u, _territory[slot]) < 0:
				again = true
		if again:
			_resplit(group, team)
		for u: Dictionary in team:
			var slot: int = int(u["slot"])
			var job: int = int(u["job"])
			if not _territory.has(slot) or str(u["mode"]) != "go" or int(_last_job.get(slot, -2)) == job:
				continue
			var part: Dictionary = _territory[slot]
			if not part.has(job):
				_send(u, _nearest_free(u, part))
	for u: Dictionary in crew.units:
		_last_job[int(u["slot"])] = int(u["job"])
