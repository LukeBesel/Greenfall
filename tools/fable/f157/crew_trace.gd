extends RefCounted
## [F157] Runs a trace of crew events through the real SphereCrew far simulation twice and
## reports the first event on which the two runs disagree.
##
## Events (Dictionaries): {"op": "spawn", "kind": "scoopie"|"haulbug"|...}, {"op": "run", "s":
## seconds}, {"op": "save"} (to_dict then from_dict: what Continue does to a crew).
## A variant says how the second run differs from the first:
##   "continue"  the second run performs the save events, the first skips them
##   "step"      the second run advances in 4 s steps, the first in 0.5 s steps (catch-up)
## What a run "does" is the ordered list of the crew's own signals: cell_cleaned and
## hub_bale_cashed. Times are left out, so two runs agree when the same things happen in the
## same order.

const KINDS: Array[String] = ["scoopie", "haulbug", "multibot"]

var grid: SphereGrid
var terrain: SphereTerrain
var host: Node
var hub: int = 100
var runs: int = 0
## True: both runs restart the global random stream at every save event, so a difference that
## remains is in the saved state itself, not in how many random numbers a reload used up.
var reseed: bool = false


func _init(p_host: Node, p_grid: SphereGrid, p_terrain: SphereTerrain) -> void:
	host = p_host
	grid = p_grid
	terrain = p_terrain


func play(trace: Array, saves: bool, step_s: float, fault: Callable = Callable()) -> Array[String]:
	runs += 1
	seed(157)
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = hub
	crew.depot_cell = hub
	crew.set_process(false)
	var did: Array[String] = []
	crew.cell_cleaned.connect(func(c: int) -> void: did.append("clean %d" % c))
	crew.hub_bale_cashed.connect(func(h: int, v: float) -> void: did.append("cash %d %d" % [h, roundi(v)]))
	for ev: Dictionary in trace:
		match str(ev.op):
			"spawn":
				crew.spawn(str(ev.kind), 0, hub)
			"run":
				crew.run_far(float(ev.s), step_s)
			"save":
				if reseed:
					seed(157157)  # both runs: takes the global random stream out of the comparison
				if saves:
					crew.from_dict(crew.to_dict())
					if fault.is_valid():
						fault.call(crew)
	crew.close() if crew.has_method("close") else null
	host.remove_child(crew)
	crew.free()
	return did


## "" when both runs did the same things in the same order, else "A's event | B's event" at the
## first place they differ ("-" for a run that had ended).
func first_difference(trace: Array, variant: String, fault: Callable = Callable()) -> String:
	var a: Array[String] = play(trace, false, 0.5)
	var b: Array[String] = play(trace, variant == "continue", 4.0 if variant == "step" else 0.5, fault)
	for i: int in maxi(a.size(), b.size()):
		var x: String = a[i] if i < a.size() else "-"
		var y: String = b[i] if i < b.size() else "-"
		if x != y:
			return "%s | %s" % [x, y]
	return ""


static func seeded(seed_n: int, length: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 157000 + seed_n
	var out: Array = [{"op": "spawn", "kind": "scoopie"}]
	for i: int in length:
		var roll: int = rng.randi() % 10
		if roll < 2:
			out.append({"op": "spawn", "kind": KINDS[rng.randi() % KINDS.size()]})
		elif roll < 4:
			out.append({"op": "save"})
		else:
			out.append({"op": "run", "s": float(10 + rng.randi() % 12 * 10)})
	return out


static func merge_events(a: Variant, b: Variant) -> Variant:
	if a.op == "run" and b.op == "run":
		return {"op": "run", "s": float(a.s) + float(b.s)}
	if a.op == "save" and b.op == "save":
		return {"op": "save"}
	return null


static func smaller_events(ev: Variant) -> Array:
	var out: Array = []
	if ev.op == "run":
		var s: float = float(ev.s)
		for cut: float in [s * 0.5, s - 10.0, s - 1.0]:
			var v: float = snappedf(cut, 0.5)
			if v >= 0.5 and v < s:
				out.append({"op": "run", "s": v})
	elif ev.op == "spawn" and ev.kind != "scoopie":
		out.append({"op": "spawn", "kind": "scoopie"})
	return out
