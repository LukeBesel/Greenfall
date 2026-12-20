extends RefCounted
## [O111] In-process deterministic action replay on the real SphereCrew far simulation.
##
## An action script (Array of Dictionaries) is played twice, each time in a fresh world (new
## SphereCells, SphereSurface, SphereSwarm, SphereCrew; GameState currencies/stats/flags emptied),
## with the global random stream seeded identically. After every action a semantic snapshot is
## taken: crew.to_dict() flattened to path -> value text, the cells' junk/state arrays per cell,
## and GameState currencies and stats. The two snapshot lists are compared to find the first action
## and the first object.field (sorted path order) on which the runs disagree.
##
## Actions:
##   {"op": "spawn", "kind": "scoopie"|"haulbug"|"multibot"}   SphereCrew.spawn at the hub
##   {"op": "run", "s": seconds}                                SphereCrew.run_far(s, step_s)
##   {"op": "save"}                                             crew.from_dict(crew.to_dict()) (Continue)
##   {"op": "cash", "n": cubes}                                 GameState.add_currency("cubes", n)
##   {"op": "noise"}  run B only: one extra global randf(). Models what the real game does when a
##                    wall-clock-sliced loop or a loading screen of a different length draws from
##                    the global stream on a different frame (see docs/opus/O111.md, sources S1-S4).

const KINDS: Array[String] = ["scoopie", "haulbug", "multibot"]

var grid: SphereGrid
var host: Node
var hub: int = 100
var step_s: float = 0.5
var seed_n: int = 111
var runs: int = 0


func _init(p_host: Node, p_grid: SphereGrid) -> void:
	host = p_host
	grid = p_grid


## Plays the script once and returns one flattened snapshot per action. `noisy`: honour "noise".
func play(script: Array, noisy: bool) -> Array[Dictionary]:
	runs += 1
	seed(seed_n)
	GameState.currencies = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = hub
	crew.depot_cell = hub
	crew.set_process(false)
	var snaps: Array[Dictionary] = []
	for ev: Dictionary in script:
		match str(ev.op):
			"spawn":
				crew.spawn(str(ev.kind), 0, hub)
			"run":
				crew.run_far(float(ev.s), step_s)
			"save":
				crew.from_dict(crew.to_dict())
			"cash":
				GameState.add_currency("cubes", BigNum.from_float(float(ev.n)))
			"noise":
				if noisy:
					randf()
		snaps.append(snapshot(crew, cells))
	host.remove_child(crew)
	crew.free()
	return snaps


static func snapshot(crew: SphereCrew, cells: SphereCells) -> Dictionary:
	var kv: Dictionary = {}
	flatten(crew.to_dict(), "crew", kv)
	var cur: Dictionary = {}
	for k: String in GameState.currencies:
		cur[k] = (GameState.currencies[k] as BigNum).serialize()
	flatten(cur, "currencies", kv)
	flatten(GameState.stats, "stats", kv)
	for c: int in cells.n:
		if cells.junk[c] != 1.0:
			kv["cells/junk[%d]" % c] = var_to_str(cells.junk[c])
		if cells.state[c] != 0:
			kv["cells/state[%d]" % c] = str(cells.state[c])
	return kv


static func flatten(v: Variant, at: String, kv: Dictionary) -> void:
	if v is Dictionary:
		kv[at + "#"] = str((v as Dictionary).size())
		for k: Variant in v:
			flatten(v[k], "%s/%s" % [at, str(k)], kv)
	elif v is Array:
		kv[at + "#"] = str((v as Array).size())
		for i: int in (v as Array).size():
			flatten(v[i], "%s[%d]" % [at, i], kv)
	else:
		kv[at] = var_to_str(v)


## First divergence of two snapshot lists: {} when equal, else {"action": i, "path": p, "a": .., "b": .., "n": paths}.
static func first_divergence(a: Array[Dictionary], b: Array[Dictionary]) -> Dictionary:
	for i: int in mini(a.size(), b.size()):
		var keys: Array = (a[i].keys() + b[i].keys())
		keys.sort()
		var diffs: Array = []
		var prev: String = ""
		for k: String in keys:
			if k == prev:
				continue
			prev = k
			if a[i].get(k, "<absent>") != b[i].get(k, "<absent>"):
				diffs.append(k)
		if not diffs.is_empty():
			return {"action": i, "path": diffs[0], "a": a[i].get(diffs[0], "<absent>"), "b": b[i].get(diffs[0], "<absent>"), "n": diffs.size()}
	return {}


## Two fresh-world runs of the same script. `noisy_b`: run B honours "noise" actions.
func compare(script: Array, noisy_b: bool = true) -> Dictionary:
	return first_divergence(play(script, false), play(script, noisy_b))


## Reducer oracle signature: the first differing field with array indices of robots kept (which
## robot) but values left out, so a smaller script must break the same field first.
func signature(script: Array) -> String:
	var d: Dictionary = compare(script)
	return "" if d.is_empty() else str(d.path)


static func seeded(n: int, length: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 111000 + n
	var out: Array = [{"op": "spawn", "kind": "scoopie"}]
	for i: int in length:
		var roll: int = rng.randi() % 12
		if roll < 2:
			out.append({"op": "spawn", "kind": KINDS[rng.randi() % KINDS.size()]})
		elif roll < 3:
			out.append({"op": "save"})
		elif roll < 4:
			out.append({"op": "cash", "n": float(1 + rng.randi() % 50)})
		else:
			out.append({"op": "run", "s": float(5 + rng.randi() % 8 * 5)})
	return out


static func merge_events(a: Variant, b: Variant) -> Variant:
	if a.op == "run" and b.op == "run":
		return {"op": "run", "s": float(a.s) + float(b.s)}
	if a.op == b.op and a.op in ["save", "noise"]:
		return {"op": a.op}
	return null


static func smaller_events(ev: Variant) -> Array:
	var out: Array = []
	if ev.op == "run":
		var s: float = float(ev.s)
		for cut: float in [s * 0.5, s - 5.0, s - 1.0]:
			var v: float = snappedf(cut, 0.5)
			if v >= 0.5 and v < s:
				out.append({"op": "run", "s": v})
	elif ev.op == "spawn" and ev.kind != "scoopie":
		out.append({"op": "spawn", "kind": "scoopie"})
	return out
