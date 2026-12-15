extends RefCounted
## [F059] Plays a footprint through to the last hex under three ways of sending workers, on the
## same hexes, workers and speeds, and counts what each wastes:
## - "nearest": every worker heads for the nearest hex with work that it knows of, on its own
##   (nearest-first with no word between workers);
## - "claim": nearest-first with claims, in roster order (a hex someone is heading for is taken);
## - "shares": SwarmAssign's shares; a worker clears its own share, then helps with claims.
## Time per hex is the same for all three, so the differences are travel and wasted trips only.

const SwarmAssign := preload("res://systems/fable/f059/swarm_assign.gd")


static func run(policy: String, grid: SphereGrid, footprint: PackedInt32Array, workers: Array, wants: Callable, work_s: float = 20.0) -> Dictionary:
	var team: Array = workers.duplicate(true)
	team.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	var todo: Dictionary = {}   # role -> {cell: true} still to do
	for w: Dictionary in team:
		var r: String = str(w["role"])
		if not todo.has(r):
			todo[r] = {}
			for c: int in footprint:
				if wants.call(r, c):
					todo[r][c] = true
	var share_of: Dictionary = {}  # worker id -> {cell: true}
	var first_travel: float = 0.0
	if policy == "shares":
		var plan: Dictionary = SwarmAssign.new(grid).assign(footprint, team, team.size(), wants)
		for o: Dictionary in plan["orders"]:
			var own: Dictionary = {}
			for c: int in o["share"]:
				own[c] = true
			share_of[str(o["id"])] = own
	var pos: Array[Vector3] = []
	var free_at := PackedFloat64Array()
	var heading := PackedInt32Array()   # the hex each worker drives to (-1: none)
	var arrive := PackedFloat64Array()
	for w: Dictionary in team:
		pos.append((w["dir"] as Vector3).normalized())
		free_at.append(0.0)
		heading.append(-1)
		arrive.append(0.0)
	var done_at: Dictionary = {}     # cell -> time its work ends (someone is on it or was)
	var claimed: Dictionary = {}
	var travel: float = 0.0
	var duplicates: int = 0  # picks of a hex another worker was already heading for
	var wasted: int = 0      # arrivals at a hex someone else got to first
	var wasted_m: float = 0.0
	var clock: float = 0.0
	var guard: int = 0
	while guard < 100000:
		guard += 1
		# Next event: the worker whose arrival or free time comes first (ties: roster order).
		var k: int = -1
		var t: float = INF
		for i: int in team.size():
			var ti: float = arrive[i] if heading[i] >= 0 else free_at[i]
			if ti < t:
				t = ti
				k = i
		if k < 0 or t == INF:
			break
		var w: Dictionary = team[k]
		var role: String = str(w["role"])
		if heading[k] >= 0:
			var c: int = heading[k]
			heading[k] = -1
			pos[k] = grid.centers[c]
			if done_at.has(c):
				wasted += 1  # someone is already on it or finished it
				free_at[k] = t
			else:
				done_at[c] = t + work_s
				(todo[role] as Dictionary).erase(c)
				free_at[k] = t + work_s
				clock = maxf(clock, free_at[k])
			claimed.erase(c)
			continue
		# Pick a target.
		var pool: Dictionary = todo[role]
		var own: Dictionary = share_of.get(str(w["id"]), {})
		var best: int = -1
		var bd: float = INF
		for pass_n: int in 2:
			for c: Variant in pool:
				if done_at.has(c):
					continue
				if policy != "nearest" and claimed.has(c):
					continue
				if policy == "shares" and pass_n == 0 and not own.has(c):
					continue
				var d: float = pos[k].angle_to(grid.centers[int(c)])
				if d < bd - 1e-12 or (absf(d - bd) <= 1e-12 and int(c) < best):
					bd = d
					best = int(c)
			if best >= 0 or policy != "shares":
				break
		if best < 0:
			free_at[k] = INF  # nothing left for this role
			continue
		if policy == "nearest":
			for i: int in team.size():
				if i != k and heading[i] == best:
					duplicates += 1
					break
		claimed[best] = true
		heading[k] = best
		var metres: float = bd * grid.radius_m
		arrive[k] = t + metres / float(w["speed"])
		travel += metres
		if t == 0.0:
			first_travel = maxf(first_travel, metres / float(w["speed"]))
	var left: int = 0
	for r: Variant in todo:
		left += (todo[r] as Dictionary).size()
	return {"policy": policy, "finish_s": clock, "travel_m": travel, "duplicates": duplicates, "wasted_trips": wasted, "first_wave_s": first_travel, "left": left}
