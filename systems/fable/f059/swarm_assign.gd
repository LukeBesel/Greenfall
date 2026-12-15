extends RefCounted
## [F059] Sends a requested number of workers into a painted footprint so that no two get the
## same hex and nobody drives past work a nearer worker could take. Domain code only: no drawing,
## no input, nothing written to the crew. Not wired into the game yet (docs/fable/F059.md).
##
## Input:
## - footprint: the hexes of the order (one connected patch from the selection, any order);
## - workers: Dictionaries with "id" (stable), "dir" (where it is), "role" (what it can do:
##   "clean", "skim", ...) and "speed" (m/s);
## - count: how many workers the player asked for;
## - wants.call(role, cell) -> bool: whether that role has work on that hex (SphereCrew.wants);
## - dist.call(worker, cell) -> metres by the way the worker would really drive, INF when it
##   cannot get there. Default: straight over the ground.
##
## What it does, per role:
## 1. Splits the request between roles by how many hexes each role has in the footprint.
## 2. Picks which workers go and a different first hex for each, so that the summed travel time
##    is the lowest possible (an exact assignment over every worker and every hex of the role,
##    not a nearest-first pass in roster order).
## 3. Cuts the role's hexes into one share per worker, grown outward from each worker's first hex
##    through neighbouring hexes, the smallest share growing first: connected pieces of
##    near-equal size, so the crew fans out instead of following each other.
##
## The answer depends only on the set of hexes and the set of workers, never on the order they
## were listed in: lists are sorted first and every tie goes to the smaller id or hex.
## When some of a role's workers cannot reach the footprint, the ones that can share all of it.

const BIG: float = 1.0e12  # stands for "cannot reach" inside the assignment

var grid: SphereGrid


func _init(p_grid: SphereGrid) -> void:
	grid = p_grid


func _meters(w: Dictionary, cell: int, dist: Callable) -> float:
	if dist.is_valid():
		return float(dist.call(w, cell))
	return grid.great_circle_m((w["dir"] as Vector3).normalized(), grid.centers[cell])


## How many workers of each role go: by each role's share of the workable hexes (largest
## remainder), never more than the role has workers or hexes, and at least one where both exist
## and the request allows.
static func split(count: int, hexes: Dictionary, available: Dictionary) -> Dictionary:
	var roles: Array = hexes.keys()
	roles.sort()
	var out: Dictionary = {}
	var cap: Dictionary = {}
	var total: int = 0
	for r: Variant in roles:
		cap[r] = mini(int(hexes[r]), int(available.get(r, 0)))
		out[r] = 0
		if int(cap[r]) > 0:
			total += int(hexes[r])
	var left: int = count
	var by_work: Array = roles.duplicate()
	by_work.sort_custom(func(a: Variant, b: Variant) -> bool:
		return int(hexes[a]) > int(hexes[b]) or (int(hexes[a]) == int(hexes[b]) and str(a) < str(b)))
	for r: Variant in by_work:  # one each first, the role with the most work first
		if left > 0 and int(cap[r]) > 0:
			out[r] = 1
			left -= 1
	while left > 0:
		# The role furthest below its fair share that can still take a worker.
		var pick: Variant = null
		var worst: float = -INF
		for r: Variant in by_work:
			if int(out[r]) >= int(cap[r]):
				continue
			var fair: float = float(count) * float(hexes[r]) / maxf(1.0, float(total))
			var gap: float = fair - float(out[r])
			if gap > worst + 1e-9:
				worst = gap
				pick = r
		if pick == null:
			break
		out[pick] = int(out[pick]) + 1
		left -= 1
	return out


## Cuts `cells` (ascending) into one share per seed, each grown hex by hex from its seed through
## neighbouring hexes of the list, the smallest share growing first. Hexes no share can reach
## through neighbours (another island of the same role's work) join the share with the nearest seed.
func shares(cells: PackedInt32Array, seeds: PackedInt32Array) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var k: int = seeds.size()
	if k <= 0:
		return out
	var inside: Dictionary = {}
	for c: int in cells:
		inside[c] = -1
	var queues: Array = []
	for s: int in k:
		out.append(PackedInt32Array([seeds[s]]))
		inside[seeds[s]] = s
		queues.append([seeds[s]])
	var open: int = k
	while open > 0:
		# The smallest share that can still grow takes one hex.
		var s: int = -1
		for i: int in k:
			if not (queues[i] as Array).is_empty() and (s < 0 or out[i].size() < out[s].size()):
				s = i
		if s < 0:
			break
		var q: Array = queues[s]
		var took: bool = false
		while not q.is_empty() and not took:
			var from: int = q[0]
			var nbs: Array = Array(grid.neighbors(from))
			nbs.sort()
			for n: int in nbs:
				if inside.get(n, 0) == -1:
					inside[n] = s
					out[s].append(n)
					q.append(n)
					took = true
					break
			if not took:
				q.pop_front()
		open = 0
		for i: int in k:
			if not (queues[i] as Array).is_empty():
				open += 1
	for c: int in cells:
		if inside[c] == -1:
			var near: int = 0
			for s: int in range(1, k):
				if grid.centers[c].angle_to(grid.centers[seeds[s]]) < grid.centers[c].angle_to(grid.centers[seeds[near]]) - 1e-12:
					near = s
			inside[c] = near
			out[near].append(c)
	for s: int in k:
		out[s].sort()
	return out


## Lowest-total assignment of rows to columns (rows <= columns). Returns the column of each row.
## The classic potentials method; exact.
static func lowest_total(cost: Array) -> PackedInt32Array:
	var n: int = cost.size()
	var m: int = (cost[0] as Array).size() if n > 0 else 0
	var u := PackedFloat64Array()
	u.resize(n + 1)
	var v := PackedFloat64Array()
	v.resize(m + 1)
	var p := PackedInt32Array()
	p.resize(m + 1)
	var way := PackedInt32Array()
	way.resize(m + 1)
	for i: int in range(1, n + 1):
		p[0] = i
		var j0: int = 0
		var minv := PackedFloat64Array()
		minv.resize(m + 1)
		minv.fill(INF)
		var used := PackedByteArray()
		used.resize(m + 1)
		while true:
			used[j0] = 1
			var i0: int = p[j0]
			var delta: float = INF
			var j1: int = 0
			for j: int in range(1, m + 1):
				if used[j] == 1:
					continue
				var cur: float = float(cost[i0 - 1][j - 1]) - u[i0] - v[j]
				if cur < minv[j]:
					minv[j] = cur
					way[j] = j0
				if minv[j] < delta:
					delta = minv[j]
					j1 = j
			for j: int in m + 1:
				if used[j] == 1:
					u[p[j]] += delta
					v[j] -= delta
				else:
					minv[j] -= delta
			j0 = j1
			if p[j0] == 0:
				break
		while true:
			var j1: int = way[j0]
			p[j0] = p[j1]
			j0 = j1
			if j0 == 0:
				break
	var out := PackedInt32Array()
	out.resize(n)
	for j: int in range(1, m + 1):
		if p[j] > 0:
			out[p[j] - 1] = j - 1
	return out


## The assignment. Returns {"orders": [{id, role, target, share, travel_m, travel_s}...] sorted by
## id, "idle": ids of workers not sent, "split": {role: workers sent}, "unserved": {role: hexes
## with work and nobody to do it}}.
func assign(footprint: PackedInt32Array, workers: Array, count: int, wants: Callable, dist: Callable = Callable()) -> Dictionary:
	var cells: Array = []
	var seen: Dictionary = {}
	for c: int in footprint:
		if c >= 0 and c < grid.cell_count() and not seen.has(c):
			seen[c] = true
			cells.append(c)
	cells.sort()
	var crew: Array = []
	var ids: Dictionary = {}
	for w: Variant in workers:
		if w is Dictionary and (w as Dictionary).has("id") and (w as Dictionary).get("dir") is Vector3 \
				and ((w as Dictionary)["dir"] as Vector3).length_squared() > 1e-12 and float((w as Dictionary).get("speed", 0.0)) > 0.0 \
				and not ids.has(str((w as Dictionary)["id"])):
			ids[str((w as Dictionary)["id"])] = true
			crew.append(w)
	crew.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	var by_role: Dictionary = {}
	for w: Dictionary in crew:
		var r: String = str(w.get("role", ""))
		if not by_role.has(r):
			by_role[r] = []
		(by_role[r] as Array).append(w)
	var work: Dictionary = {}  # role -> PackedInt32Array of its hexes in the footprint
	var hexes: Dictionary = {}
	var available: Dictionary = {}
	var unserved: Dictionary = {}
	for r: Variant in by_role:
		var list := PackedInt32Array()
		for c: int in cells:
			if wants.call(r, c):
				list.append(c)
		if not list.is_empty():
			work[r] = list
			hexes[r] = list.size()
			available[r] = (by_role[r] as Array).size()
	var sent: Dictionary = split(maxi(count, 0), hexes, available)
	var orders: Array[Dictionary] = []
	var busy: Dictionary = {}
	var roles: Array = work.keys()
	roles.sort()
	for r: Variant in roles:
		var k: int = int(sent.get(r, 0))
		if k <= 0:
			unserved[r] = int(hexes[r])
			continue
		var team: Array = by_role[r]
		var list: PackedInt32Array = work[r]
		# Rows are this role's workers, columns its hexes, then one free "stay" column for each
		# worker more than asked for: exactly k workers get a hex, the cheapest k overall.
		var cost: Array = []
		var metres: Array = []
		for w: Dictionary in team:
			var row: Array = []
			var mrow := PackedFloat64Array()
			for c: int in list:
				var d: float = _meters(w, c, dist)
				mrow.append(d)
				row.append(d / float(w["speed"]) if is_finite(d) else BIG)
			for _stay: int in team.size() - k:
				row.append(0.0)
			cost.append(row)
			metres.append(mrow)
		var cols: PackedInt32Array = lowest_total(cost)
		var seeds := PackedInt32Array()
		var going: Array = []
		for wi: int in team.size():
			if cols[wi] < list.size() and float(cost[wi][cols[wi]]) < BIG:
				seeds.append(list[cols[wi]])
				going.append(wi)
		if seeds.is_empty():
			unserved[r] = int(hexes[r])  # nobody of this role can get there
			continue
		var parts: Array[PackedInt32Array] = shares(list, seeds)
		for s: int in going.size():
			var w: Dictionary = team[going[s]]
			busy[str(w["id"])] = true
			orders.append({"id": w["id"], "role": r, "target": seeds[s], "share": parts[s],
				"travel_m": float(metres[going[s]][cols[going[s]]]), "travel_s": float(cost[going[s]][cols[going[s]]])})
	orders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	var idle: Array = []
	for w: Dictionary in crew:
		if not busy.has(str(w["id"])):
			idle.append(w["id"])
	var went: Dictionary = {}
	for o: Dictionary in orders:
		went[o["role"]] = int(went.get(o["role"], 0)) + 1
	return {"orders": orders, "idle": idle, "split": went, "unserved": unserved}
