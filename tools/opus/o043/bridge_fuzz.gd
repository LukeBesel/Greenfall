extends RefCounted
## [O043] Broken bridge, goal changes on both banks, then the repair.
##
## The real SphereCrew on the real Bellford ground (planet seed 4471, the carved Wend, both banks,
## the bridge; tools/opus/o043/bank_fixture.gd). The bridge starts broken. A seeded script changes
## the player's goals on both banks while it is down and for a while after the repair: painted
## strokes and single tiles on the west and east banks, erasing, a new Command count, the bank
## shares that choose Bellford's preferred bank, hiring, Lumi cleaning a tile, and a save round
## trip. The bridge is repaired through the game's own flag at a seeded time.
##
## Watched every step, independent of the crew's own bookkeeping:
##   crossings     every change of river side by every robot (records and bodies), from the
##                 river's own geometry (BellfordRiver.side_of). While the bridge is down any
##                 change is illegal. After the repair a change is legal only if the robot was on
##                 the deck within the last few seconds.
##   wet_s         seconds a land robot stood on a water hex and not on the deck.
##   east_jobs     samples of a home robot holding an east-bank job while the bridge is down
##                 (a robot standing cut off on the east bank excluded).
##   after repair: seconds until open east paint is claimed; the longest "no path" streak; idle
##                 cleaner-seconds while reachable unclaimed work exists; searches per idle second;
##                 time until every dirty tile on both banks is clean and every bale is sold.
##   stall         the run ends at the limit with work left: the leftover tiles, who holds them,
##                 and what the cleaners say.

const Fixture := preload("res://tools/opus/o043/bank_fixture.gd")
const STEP_FAR := 0.5
const STEP_NEAR := 1.0 / 20.0
const DECK_GRACE_S := 6.0


class CountingCrew extends SphereCrew:
	var searches: int = 0
	var find_jobs: int = 0

	func _free_target(from: int, hub: int, lim: float, role: String, zone: Dictionary = {}, avoid: Dictionary = {}, bank_goal: bool = false, assigning: bool = false) -> int:
		searches += 1
		return super(from, hub, lim, role, zone, avoid, bank_goal, assigning)

	func _find_job(u: Dictionary) -> bool:
		find_jobs += 1
		return super(u)


class Yard extends Node3D:
	var _cubes_root := Node3D.new()
	var depot: Node3D = null

	func add_cube(c: JunkCube) -> void:
		_cubes_root.add_child(c)


var fx: Fixture
var crew: SphereCrew
var geo: Dictionary
var rng := RandomNumberGenerator.new()
var near := false
var t := 0.0
var repair_at := 300.0
var repaired := false
var ops: Array = []  # [t, op]
var op_log: Array[String] = []
var west_work: Array[int] = []
var east_work: Array[int] = []
var west_pool: Array[int] = []
var east_pool: Array[int] = []
var lumi: Node3D
var yard: Yard
var _flags_before: Dictionary
var _shares_before: Dictionary

# Watchers
var _side: Dictionary = {}  # unit name -> bool east
var _deck_t: Dictionary = {}  # unit name -> last time on the deck
var _wet_run: Dictionary = {}
var _nopath_run: Dictionary = {}
var crossings_broken: Array[String] = []
var crossings_wet: Array[String] = []
var crossings_deck := 0
var wet_s := 0.0
var wet_max_s := 0.0
var wet_events: Array[String] = []
var _wet_at: Dictionary = {}
var trace_name := ""
var trace_from := 0.0
var trace_to := 0.0
var trace: Array[String] = []
var _trace_next := 0.0
var east_jobs := 0
var east_claim_wait := -1.0  # repair -> first claim of open east paint (-1: none open or never)
var _east_paint_open_at_repair := false
var nopath_max_after := 0.0
var nopath_max_broken := 0.0
var idle_with_work_s := 0.0
var idle_s_after := 0.0
var finds_after := 0
var searches_after := 0
var _finds_at_repair := 0
var _searches_at_repair := 0
var done_t := -1.0  # seconds after the repair when both banks and the bales are done
var west_done_broken := -1.0  # seconds from start until the west work was done while broken
var cleaned := 0
var reloads := 0
var notes: Array[String] = []
var value_in := 0.0
var _cut_off_s := 0.0
var last_progress_t := 0.0
var stalled := false
const STALL_S := 600.0


class FixedCountingCrew extends O043Crew:
	var searches: int = 0
	var find_jobs: int = 0

	func _free_target(from: int, hub: int, lim: float, role: String, zone: Dictionary = {}, avoid: Dictionary = {}, bank_goal: bool = false, assigning: bool = false) -> int:
		searches += 1
		return super(from, hub, lim, role, zone, avoid, bank_goal, assigning)

	func _find_job(u: Dictionary) -> bool:
		find_jobs += 1
		return super(u)


func build(parent: Node, run_seed: int, cleaners: int, haulers: int, tier: int, p_near: bool, n_west: int = 18, n_east: int = 18, fixed: bool = false) -> void:
	rng.seed = run_seed
	seed(run_seed)
	near = p_near
	_flags_before = GameState.flags
	GameState.flags = {}
	fx = Fixture.new()
	fx.build(parent)
	geo = fx.town.geo
	_shares_before = fx.town.shares.duplicate()
	fx.town.shares = {"west": 0.25, "east": 0.0}
	crew = fx.crew(parent, FixedCountingCrew if fixed else CountingCrew)
	crew.cell_cleaned.connect(func(_c: int) -> void:
		cleaned += 1
		last_progress_t = t)
	if near:
		yard = Yard.new()
		parent.add_child(yard)
		yard.add_child(yard._cubes_root)
		crew.visuals = true
		crew.world = yard
		crew.add_cube_fn = Callable(yard, "add_cube")
		crew.set_process(false)
		lumi = Node3D.new()
		yard.add_child(lumi)
		# Lumi waits at the west ramp: every robot that comes for the bridge is a body.
		lumi.global_position = crew.surface.ground(crew.grid.centers[crew.crossing.west_end])
		crew.focus = lumi
	# Work on both banks, nearest the pad first, within the bank lists the crew searches.
	var west: Array[int] = fx.bank_cells(false)
	var east: Array[int] = fx.bank_cells(true)
	for c: int in west.slice(0, 160):
		if crew.grid.distance_m(c, fx.home) >= 40.0 and not crew.cells.has_flag(c, SphereCells.F_HUB):
			west_pool.append(c)
	for c: int in east.slice(0, 160):
		east_pool.append(c)
	west_work = _pick(west_pool, n_west)
	east_work = _pick(east_pool, n_east)
	var keep := {}
	for c: int in west_work + east_work:
		keep[c] = true
	for c: int in crew.grid.cells_around(fx.home, 40):
		if not keep.has(c):
			crew.cells.set_junk(c, 0.0)
	for c: int in keep:
		crew.cells.set_junk(c, rng.randf_range(0.35, 0.9))
	for i: int in cleaners:
		crew.spawn("scoopie", tier, fx.home, fx.home, "", "clean")
	for i: int in haulers:
		crew.spawn("haulbug", tier, fx.home, fx.home)


func _pick(pool: Array[int], n: int) -> Array[int]:
	# Clusters of 1 to 5 touching tiles, so strokes and blocks look like play.
	var out: Array[int] = []
	var inside := {}
	for c: int in pool:
		inside[c] = true
	var guard := 0
	while out.size() < n and guard < 200:
		guard += 1
		var c: int = pool[rng.randi_range(0, pool.size() - 1)]
		var k := rng.randi_range(1, 5)
		var front: Array[int] = [c]
		while not front.is_empty() and k > 0 and out.size() < n:
			var x: int = front.pop_front()
			if out.has(x):
				continue
			out.append(x)
			k -= 1
			for nb: int in crew.grid.neighbors(x):
				if inside.has(nb) and not out.has(nb):
					front.append(nb)
	return out


func finish(parent: Node) -> void:
	crew.free()
	if yard:
		yard.free()
	fx.town.shares = _shares_before
	fx.free_all()
	GameState.flags = _flags_before


## n goal changes spread over [0, repair + after_s], the repair at `at`.
func plan(n: int, at: float, after_s: float, weights: Dictionary) -> void:
	repair_at = at
	var total := 0.0
	for k: String in weights:
		total += float(weights[k])
	for i: int in n:
		var when := rng.randf_range(2.0, at + after_s)
		var x := rng.randf() * total
		var name := ""
		for k: String in weights:
			x -= float(weights[k])
			if x <= 0.0:
				name = k
				break
		ops.append([when, name])
	ops.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))


func _do(op: String) -> void:
	var line := "%.1f %s" % [t, op]
	match op:
		"paint_w", "paint_e", "one_w", "one_e":
			var pool: Array[int] = west_work if op.ends_with("w") else east_work
			var dirty: Array[int] = pool.filter(func(c: int) -> bool: return crew.cells.is_dirty(c))
			if dirty.is_empty():
				return
			var c: int = dirty[rng.randi_range(0, dirty.size() - 1)]
			var stroke: Array[int] = [c]
			if op.begins_with("paint"):
				for nb: int in crew.grid.neighbors(c):
					if pool.has(nb) and rng.randf() < 0.8:
						stroke.append(nb)
			for s: int in stroke:
				crew.set_zone_cell("clean", s, true)
			line += " %s" % str(stroke)
		"erase":
			var z: Dictionary = crew.zones.get("clean", {})
			if z.is_empty():
				return
			var keys: Array = z.keys()
			keys.sort()
			var n := rng.randi_range(1, maxi(1, keys.size() / 2))
			for i: int in n:
				crew.set_zone_cell("clean", int(keys[rng.randi_range(0, keys.size() - 1)]), false)
			line += " %d" % n
		"erase_all":
			var z2: Dictionary = crew.zones.get("clean", {})
			for c2: int in z2.keys():
				crew.set_zone_cell("clean", c2, false)
		"count":
			var n2 := rng.randi_range(0, _cleaners().size())
			crew.set_zone_count("clean", n2, fx.home)
			line += " %d" % n2
		"shares":
			# What Bellford's preferred bank reads: below or above each bank's goal.
			var w := fx.town.west_needed() + (0.05 if rng.randf() < 0.5 else -0.1)
			var e := fx.town.bank_goal() + (0.05 if rng.randf() < 0.5 else -0.2)
			fx.town.shares = {"west": clampf(w, 0.0, 1.0), "east": clampf(e, 0.0, 1.0)}
			line += " w%.2f e%.2f" % [fx.town.shares["west"], fx.town.shares["east"]]
		"hire":
			if rng.randf() < 0.7:
				crew.spawn("scoopie", rng.randi_range(0, 2), fx.home, fx.home, "", "clean")
			else:
				crew.spawn("haulbug", rng.randi_range(0, 2), fx.home, fx.home)
		"lumi":
			# Lumi cleans a tile on whichever bank she can reach.
			var reach: Array[int] = west_work.duplicate()
			if repaired:
				reach.append_array(east_work)
			var d2: Array[int] = reach.filter(func(c: int) -> bool: return crew.cells.is_dirty(c))
			if d2.is_empty():
				return
			var c3: int = d2[rng.randi_range(0, d2.size() - 1)]
			crew.cells.set_junk(c3, 0.0)
			line += " %d" % c3
		"reload":
			var d := crew.to_dict()
			d = JSON.parse_string(JSON.stringify(d))
			crew.from_dict(d)
			reloads += 1
	op_log.append(line)


func _cleaners() -> Array:
	return crew.units.filter(func(u: Dictionary) -> bool: return str(u["role"]) == "clean")


func repair() -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	fx.town.bridge.set_fixed(true, false)
	repaired = true
	_finds_at_repair = int(crew.get("find_jobs"))
	_searches_at_repair = int(crew.get("searches"))
	_east_paint_open_at_repair = _open_east_paint()
	op_log.append("%.1f REPAIR" % t)


func _open_east_paint() -> bool:
	var z: Dictionary = crew.zones.get("clean", {})
	for c: int in z:
		if crew.crossing.east.has(c) and crew.cells.is_dirty(c):
			return true
	return false


func _work_left() -> int:
	var n := 0
	for c: int in west_work + east_work:
		if crew.cells.is_dirty(c):
			n += 1
	return n


func _bales_left() -> int:
	var n := crew.bales.size()
	for u: Dictionary in crew.units:
		n += (u["carry"] as Array).size()
		if float(u.get("hopper", 0.0)) > 0.01:
			n += 1
	return n


func run(after_s: float) -> void:
	var limit := repair_at + after_s
	var i := 0
	while t < limit:
		while i < ops.size() and float(ops[i][0]) <= t:
			_do(str(ops[i][1]))
			i += 1
		if not repaired and t >= repair_at:
			repair()
		var dt := STEP_NEAR if near else STEP_FAR
		if near:
			for x: Dictionary in crew.units:
				if x["bot"] != null:
					(x["bot"] as SphereBot).set_process(false)
					(x["bot"] as SphereBot).step(dt)
		crew.tick(dt)
		t += dt
		_watch(dt)
		if repaired and i >= ops.size() and done_t < 0.0 and _work_left() == 0:
			done_t = t - repair_at
			break
		# No tile finished for STALL_S while work is left (the run ends there: a permanent idle).
		if repaired and i >= ops.size() and t - maxf(last_progress_t, float(ops[-1][0]) if not ops.is_empty() else 0.0) > STALL_S and _work_left() > 0:
			stalled = true
			break
	if done_t < 0.0:
		_stall_note()


func _watch(dt: float) -> void:
	var fixed := Bellford.bridge_fixed()
	var free_work := false
	if repaired:
		for c: int in west_work + east_work:
			if crew.cells.is_dirty(c) and not crew.is_claimed(c):
				free_work = true
				break
	if west_done_broken < 0.0 and not repaired and west_work.all(func(c: int) -> bool: return not crew.cells.is_dirty(c)):
		west_done_broken = t
	for u: Dictionary in crew.units:
		var name := str(u["name"])
		var d: Vector3 = crew.unit_dir(u)
		var east := BellfordRiver.side_of(geo, BellfordRiver.to_site(geo, d)) >= 0.0
		var on_deck: bool = crew.crossing.on_deck(d)
		if on_deck:
			_deck_t[name] = t
		var role := str(u["role"])
		if role != "skim":
			var c: int = crew.grid.cell_at(d)
			if crew.cells.state[c] == 5 and not on_deck:
				if float(_wet_run.get(name, 0.0)) == 0.0:
					var ra: float = INF
					for pt: Vector3 in crew.crossing.ramps:
						ra = minf(ra, d.angle_to(pt) * crew.surface.radius)
					var shore := INF
					for nb: int in crew.grid.neighbors(c):
						if crew.cells.state[nb] != 5:
							shore = minf(shore, d.angle_to(crew.grid.centers[nb]) * crew.surface.radius)
					_wet_at[name] = "%.1f %s %s %s cell %d mode %s job %d goal_set %s ramp %.1f m land_centre %.1f m fixed %s" % [t, name, role,
						"body" if u["bot"] != null else "record", c, str(u["mode"]), int(u["job"]), str(crew._has_goal(u)), ra, shore, str(fixed)]
				wet_s += dt
				_wet_run[name] = float(_wet_run.get(name, 0.0)) + dt
				wet_max_s = maxf(wet_max_s, float(_wet_run[name]))
			else:
				if float(_wet_run.get(name, 0.0)) > 0.0:
					wet_events.append("%s for %.2f s" % [_wet_at.get(name, "?"), float(_wet_run[name])])
				_wet_run[name] = 0.0
		if _side.has(name) and bool(_side[name]) != east:
			var what := "%.1f %s %s %s %s cell %d state %d job %d mode %s" % [t, name, role, "body" if u["bot"] != null else "record",
				"->east" if east else "->west", crew.grid.cell_at(d), crew.cells.state[crew.grid.cell_at(d)], int(u["job"]), str(u["mode"])]
			if not fixed:
				crossings_broken.append(what)
			elif t - float(_deck_t.get(name, -INF)) > DECK_GRACE_S:
				crossings_wet.append(what)
			else:
				crossings_deck += 1
		_side[name] = east
		if name == trace_name and t >= trace_from and t <= trace_to and t >= _trace_next:
			_trace_next = t + 0.25
			_trace(u, d)
		var job := int(u["job"])
		var cut := crew.crossing.cut_off(crew.land_cell(crew.unit_cell(u)))
		if cut:
			_cut_off_s += dt
		if not fixed and job >= 0 and crew.crossing.east.has(job) and not cut:
			east_jobs += 1
		if str(u["idle"]) == "no path" and job < 0:
			_nopath_run[name] = float(_nopath_run.get(name, 0.0)) + dt
			if repaired:
				nopath_max_after = maxf(nopath_max_after, float(_nopath_run[name]))
			else:
				nopath_max_broken = maxf(nopath_max_broken, float(_nopath_run[name]))
		else:
			_nopath_run[name] = 0.0
		if repaired and role == "clean":
			if job < 0:
				idle_s_after += dt
				if free_work:
					idle_with_work_s += dt
			if east_claim_wait < 0.0 and _east_paint_open_at_repair and job >= 0 and crew.crossing.east.has(job) and crew.zones.get("clean", {}).has(job):
				east_claim_wait = t - repair_at
	if repaired:
		finds_after = int(crew.get("find_jobs")) - _finds_at_repair
		searches_after = int(crew.get("searches")) - _searches_at_repair


func _cs(p: Vector3) -> String:
	var c: int = crew.grid.cell_at(p.normalized())
	return "%d/%d" % [c, crew.cells.state[c]]


func _trace(u: Dictionary, d: Vector3) -> void:
	var line := "%.2f at %s" % [t, _cs(d)]
	if u["bot"] != null:
		var b: SphereBot = u["bot"]
		line += " goal %s %.1f m path" % [_cs(b.goal), d.angle_to(b.goal.normalized()) * crew.surface.radius if b.goal != Vector3.ZERO else -1.0]
		for p: Vector3 in b.path.slice(0, 4):
			line += " " + _cs(p)
		line += " ramp %s deck %s pass %.1f fine %s" % [str(crew.crossing.ramps.has(b.goal)), str(crew.crossing.on_deck(b.goal)), crew._pass_m(b.goal), str(b.path.size() > 0 and b.goal.angle_to(b.path[0]) * crew.surface.radius < 0.8)]
		line += " n%d wp_t %.1f wp_best %.1f mode %s job %d" % [b.path.size(), float(u.get("wp_t", 0.0)), float(u.get("wp_best", INF)), str(u["mode"]), int(u["job"])]
		var pc: Dictionary = u.get("path_cells", {})
		var wet_in := 0
		for pcc: int in pc:
			if crew.cells.state[pcc] == 5:
				wet_in += 1
		line += " path_cells %d wet_in_path %d here_on_path %s" % [pc.size(), wet_in, str(pc.has(crew.grid.cell_at(d)))]
	trace.append(line)


func _stall_note() -> void:
	for c: int in west_work + east_work:
		if crew.cells.is_dirty(c):
			notes.append("left %d %s junk %.2f claimed %s skip %.1f painted %s" % [c, "east" if crew.crossing.east.has(c) else "west",
				crew.cells.junk[c], str(crew._claimed.get(c, "-")), float(crew._skip.get(c, -1.0)) - crew._t, str(crew.zones.get("clean", {}).has(c))])
	for u: Dictionary in crew.units:
		notes.append("unit %s %s mode %s job %d idle '%s' carry %d hopper %.1f cell %d" % [u["name"], u["role"], u["mode"], int(u["job"]), u["idle"],
			(u["carry"] as Array).size(), float(u.get("hopper", 0.0)), crew.unit_cell(u)])
	notes.append("bales %d" % crew.bales.size())


func row() -> Dictionary:
	return {"near": near, "repair_at": repair_at, "units": crew.units.size(), "ops": ops.size(), "reloads": reloads,
		"cross_broken": crossings_broken.size(), "cross_wet": crossings_wet.size(), "cross_deck": crossings_deck,
		"wet_s": wet_s, "wet_max_s": wet_max_s, "east_jobs": east_jobs, "cut_off_s": _cut_off_s,
		"nopath_broken": nopath_max_broken, "nopath_after": nopath_max_after,
		"east_claim_wait": east_claim_wait, "idle_after": idle_s_after, "idle_with_work": idle_with_work_s,
		"finds_after": finds_after, "searches_after": searches_after, "done_t": done_t, "west_done_broken": west_done_broken,
		"left": _work_left(), "bales_left": _bales_left(), "stalled": stalled}
