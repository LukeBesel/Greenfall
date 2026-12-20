extends RefCounted
## O048 probe. A real SphereCrew (far records, production code unchanged) on a seeded all-dirty
## grid with two hubs. A seeded timeline waits for a robot to be in a chosen in-flight state
## (mid-haul, carrying a partial hopper, mid-search, mid-work, hello) and changes its goal at that
## exact tick: paint, erase, clear, crew count, a Robot Command order, Lumi taking its bale or job
## hex, a save round trip, or a transfer to the other yard.
##
## Independent ledgers, checked after every tick (they never read the crew's own counters):
##   V  bale value: every bale that appears is counted once (new ids). Value on the ground + on
##      forks + paid at the scale (bale_cashed / trade_mult) + taken by "Lumi" == value created.
##   U  junk units: junk the crew removed from the ground (measured on the cells, less what "Lumi"
##      removed) == hoppers + units pressed into bales, within one clean-crumb per finished hex.
##   R  reservations: every claimed hex belongs to a robot whose job it is; every job is claimed
##      by that robot; every claimed bale is the target of a robot driving to it; no fork over its
##      limit.
##   S  starvation: a bale left unclaimed while a hauler of its yard is idle; a loaded fork idle;
##      a goal (painted or ordered hex) left unattended while a cleaner of its yard is free.

const GRID_LEVEL := 5
const HUB := 100
const STEP_S := 0.25
const RINGS := 8
const WAIT_STATE_S := 90.0

const STATES: Array[String] = ["to_bale", "to_depot", "hopper", "work", "find", "hello", "multi_haul"]
const GOALS: Array[String] = ["paint_here", "paint_far", "erase_job", "clear", "count", "order", "lumi_job", "lumi_bale", "reload", "transfer"]

var grid: SphereGrid
var crew: SphereCrew
var hub2 := -1
var t := 0.0
var rng := RandomNumberGenerator.new()
var plan_ops: Array = []
var _op_i := 0
var _waiting: Dictionary = {}

# V ledger
var seen_ids: Dictionary = {}
var created_v := 0.0
var created_u := 0.0
var paid_raw := 0.0
var lumi_v := 0.0
# U ledger
var start_left: PackedFloat32Array
var _prev_removed := 0.0
var _prev_held := 0.0
var crumbs := 0.0
var lumi_units := 0.0
var crew_finished := 0
var _lumi_cells: Dictionary = {}
# results
var faults: Array[String] = []
var fault_kinds: Dictionary = {}
var applied: Array = []  # {t, state, goal, unit, note}
var skipped := 0
var max_bale_starve := 0.0
var max_fork_idle := 0.0
var goal_waits: Array[float] = []
var open_goals: Dictionary = {}  # cell -> {t, kind, starve}
var max_goal_starve := 0.0
var superseded: Array[String] = []
var interrupted: Dictionary = {}  # half-done hex left by a goal change -> t
var interrupted_waits: Array[float] = []
var interrupted_by: Dictionary = {}  # hex -> goal change that left it
var interrupted_done_by: Dictionary = {}  # goal -> [finished, waits]
var max_goal_starve_called := 0.0
var half_open: Dictionary = {}  # half-done hex nobody holds -> {t, by}
var half_waits: Array[float] = []
var last_goal := ""
var _bale_starve: Dictionary = {}  # bale id -> s unclaimed while a hauler of the yard idled
var _fork_idle: Dictionary = {}  # name -> s idle with cargo aboard
var _orphan_since: Dictionary = {}  # "c|name" -> t
var _stale_since: Dictionary = {}  # bale id -> t
var reloads := 0
var parts_paid := 0.0
var searched_before := 0
var trace: Array[String] = []
var verbose := false


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


## team: [[type, tier, role], ...]. The caller adds the crew to the tree and frees it.
func build(p_grid: SphereGrid, run_seed: int, team: Array) -> SphereCrew:
	seed(run_seed)
	rng.seed = run_seed
	grid = p_grid
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	for c: int in grid.cell_count():
		cells.junk[c] = rng.randf_range(0.3, 1.0)
	cells.refresh_all()
	crew = SphereCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	hub2 = grid.cells_around(HUB, 2 * RINGS + 4)[-1]
	crew.hubs = PackedInt32Array([HUB, hub2])
	crew.bale_cashed.connect(func(v: float) -> void: paid_raw += v / Hub.trade_mult())
	for i: int in team.size():
		var at: int = grid.cells_around(HUB, 1)[i % 7]
		crew.spawn(str(team[i][0]), int(team[i][1]), at, HUB, "", str(team[i][2]))
	start_left = crew.cells.junk.duplicate()
	return crew


static func random_team(r: RandomNumberGenerator) -> Array:
	var team: Array = []
	for i: int in r.randi_range(1, 4):
		var k: int = r.randi_range(0, 2)
		team.append([["scoopie", "scoopie", "multibot"][k], r.randi_range(0, 3), "clean"])
	for i: int in r.randi_range(1, 2):
		team.append(["haulbug", r.randi_range(0, 3), "haul"])
	if r.randf() < 0.5:
		team.append(["multibot", r.randi_range(0, 3), "haul"])
	if r.randf() < 0.6:
		team.append(["finder", r.randi_range(0, 2), ""])
	return team


func plan(n: int, span_s: float, states: Array = STATES, goals: Array = GOALS) -> void:
	var times: Array[float] = []
	for i: int in n:
		times.append(rng.randf_range(20.0, span_s))
	times.sort()
	for i: int in n:
		plan_ops.append({"t": times[i], "state": states[rng.randi_range(0, states.size() - 1)],
			"goal": goals[rng.randi_range(0, goals.size() - 1)], "r": rng.randi()})


## Junk removed from the ground so far, measured on the cells (start minus now). Only cells that
## changed are read: the crew's dev list of written cells tells which to look at, the amounts come
## from the cells themselves.
func _removed_units() -> float:
	var s := 0.0
	for c: int in crew._touched:
		s += (start_left[c] - crew.junk_left(c)) * crew.units_per(c)
	for c: int in _lumi_cells:
		if not crew._touched.has(c):
			s += (start_left[c] - crew.junk_left(c)) * crew.units_per(c)
	return s


# --- State matching ---------------------------------------------------------------------------

func _matches(u: Dictionary, state: String) -> bool:
	var mode := str(u.mode)
	match state:
		"to_bale":
			return mode == "to_bale" and int(u.bale) >= 0
		"to_depot":
			return mode == "to_depot" and not (u.carry as Array).is_empty()
		"multi_haul":
			return str(u.type) == "multibot" and (mode == "to_bale" or not (u.carry as Array).is_empty())
		"hopper":
			return u.role == "clean" and float(u.hopper) > 0.0 and mode in ["go", "work"]
		"work":
			return u.role == "clean" and mode == "work" and int(u.job) >= 0 and crew._left.has(int(u.job))
		"find":
			return u.role == "find" and mode == "work" and float(u.work_t) > 1.0
		"hello":
			return mode == "hello"
	return false


func _pick(state: String, r: RandomNumberGenerator) -> Dictionary:
	var cands: Array = []
	for u: Dictionary in crew.units:
		if _matches(u, state):
			cands.append(u)
	if cands.is_empty():
		return {}
	return cands[r.randi_range(0, cands.size() - 1)]


func _stroke(from: int, size: int, r: RandomNumberGenerator) -> Array[int]:
	var out: Array[int] = [from]
	var tries := 0
	while out.size() < size and tries < 40:
		tries += 1
		var nbs := grid.neighbors(out[r.randi_range(0, out.size() - 1)])
		var nb: int = nbs[r.randi_range(0, nbs.size() - 1)]
		if not out.has(nb):
			out.append(nb)
	return out


func _goal_cell(c: int, kind: String, who: String = "") -> void:
	if c >= 0 and crew.cells.is_dirty(c) and (not open_goals.has(c) or kind == "order"):
		open_goals[c] = {"t": t, "kind": kind, "starve": 0.0, "who": who}


# --- Goal changes -----------------------------------------------------------------------------

func _apply(u: Dictionary, op: Dictionary) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = int(op.r)
	var goal: String = op.goal
	var hub := int(u.hub)
	var job := int(u.job)
	match goal:
		"paint_here":
			var at := job if job >= 0 else crew.unit_cell(u)
			for c: int in _stroke(at, r.randi_range(1, 5), r):
				crew.set_zone_cell("clean", c, true)
				_goal_cell(c, "paint")
			return "paint %d" % at
		"paint_far":
			var ring: Array = grid.cells_around(hub, RINGS - 1)
			var c0: int = ring[r.randi_range(ring.size() / 2, ring.size() - 1)]
			for c: int in _stroke(c0, r.randi_range(1, 5), r):
				crew.set_zone_cell("clean", c, true)
				_goal_cell(c, "paint")
			return "paint far %d" % c0
		"erase_job":
			if job < 0 or not (crew.zones.get("clean", {}) as Dictionary).has(job):
				var z: Dictionary = crew.zones.get("clean", {})
				if z.is_empty():
					return ""
				job = int(z.keys()[r.randi_range(0, z.size() - 1)])
			crew.set_zone_cell("clean", job, false)
			open_goals.erase(job)
			return "erase %d" % job
		"clear":
			if not crew.zones.has("clean"):
				return ""
			for c: int in crew.zones["clean"]:
				open_goals.erase(c)
			crew.clear_zone("clean")
			return "clear"
		"count":
			var n := r.randi_range(0, 3)
			crew.set_zone_count("clean", n, hub)
			return "count %d" % n
		"order":
			# Robot Command's own filter (SphereCommand._dispatch/_send_closest): a cleaner in go/work/idle.
			if u.role != "clean" or not str(u.mode) in ["go", "work", "idle"]:
				return ""
			var ring2: Array = grid.cells_around(hub, RINGS - 1)
			for k in 8:
				var c2: int = ring2[r.randi_range(0, ring2.size() - 1)]
				if crew.cells.is_dirty(c2) and not crew.is_claimed(c2):
					crew.order(u, c2)
					if int(u.job) == c2:
						_goal_cell(c2, "order", str(u.name))
						return "order %d" % c2
			return ""
		"lumi_job":
			var c3 := job if job >= 0 else crew.unit_cell(u)
			if not crew.cells.is_dirty(c3):
				return ""
			lumi_units += crew.junk_left(c3) * crew.units_per(c3)
			_lumi_cells[c3] = true
			crew.cells.set_junk(c3, 0.0)
			crew._left.erase(c3)  # Lumi's pickup goes through the field in the game; the work target follows
			open_goals.erase(c3)
			return "lumi cleans %d" % c3
		"lumi_bale":
			var bi := -1
			if int(u.bale) >= 0:
				bi = crew._bale_index(int(u.bale))
			if bi < 0:
				if crew.bales.is_empty():
					return ""
				bi = r.randi_range(0, crew.bales.size() - 1)
			var b: Dictionary = crew.bales[bi]
			lumi_v += float(b.value)
			crew.bale_taken(b)  # SphereBales: Lumi picked the cube up
			return "lumi takes bale %d" % int(b.id)
		"reload":
			_reload()
			return "reload"
		"transfer":
			var to := hub2 if hub == HUB else HUB
			crew.transfer(u, to)
			return "transfer to %d" % to
	return ""


func _sum_held() -> Vector2:
	var v := 0.0
	var units := 0.0
	for b: Dictionary in crew.bales:
		v += float(b.value)
		units += float(b.get("units", 0.0))
	for u: Dictionary in crew.units:
		for x: float in u.carry:
			v += x
	return Vector2(v, units)


func _reload() -> void:
	var before := _sum_held()
	var hop := 0.0
	for u: Dictionary in crew.units:
		hop += float(u.hopper)
	var d: Variant = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(d)
	reloads += 1
	var after := _sum_held()
	var hop2 := 0.0
	for u: Dictionary in crew.units:
		hop2 += float(u.hopper)
	if absf(after.x - before.x) > 1e-4 or absf(hop2 - hop) > 1e-4:
		_fault("reload_value", "reload changed held value %.4f -> %.4f, hoppers %.4f -> %.4f" % [before.x, after.x, hop, hop2])
	# from_dict renumbers bales: rebase the id ledger on the restored set.
	for b: Dictionary in crew.bales:
		seen_ids[int(b.id)] = true


# --- Ledgers ----------------------------------------------------------------------------------

func _fault(kind: String, msg: String) -> void:
	fault_kinds[kind] = int(fault_kinds.get(kind, 0)) + 1
	if fault_kinds[kind] <= 3:
		faults.append("t=%.2f %s: %s" % [t, kind, msg])


func _check(dt: float) -> void:
	# new bales
	for b: Dictionary in crew.bales:
		var id := int(b.id)
		if not seen_ids.has(id):
			seen_ids[id] = true
			created_v += float(b.value)
			created_u += float(b.get("units", 0.0))
	var held := _sum_held()
	var ledger := held.x + paid_raw + lumi_v
	if absf(ledger - created_v) > 1e-3 + 1e-6 * created_v:
		_fault("V", "created %.4f, ground+forks %.4f + paid %.4f + lumi %.4f = %.4f" % [created_v, held.x, paid_raw, lumi_v, ledger])
		created_v = ledger  # report each divergence once
	# units
	var hop := 0.0
	for u: Dictionary in crew.units:
		hop += float(u.hopper)
	# Per tick: junk that left the ground (less Lumi's) == junk that entered hoppers or bales, minus
	# at most one clean crumb (95% cleared sweeps the rest) per hex the crew finished this tick.
	var finished := 0
	for c: int in crew._touched:
		if not crew.cells.is_dirty(c) and not _lumi_cells.has(c):
			finished += 1
	var removed := _removed_units() - lumi_units
	var held_u := hop + created_u
	var gap := (removed - _prev_removed) - (held_u - _prev_held)
	var slack := (finished - crew_finished) * SphereCells.CLEAN_LEFT * SphereWork.UNITS_PER_CELL + 1e-3
	if gap < -1e-3 or gap > slack:
		_fault("U", "this tick: ground -%.4f, hoppers+bales +%.4f, gap %.4f (crumb slack %.4f)" % [removed - _prev_removed, held_u - _prev_held, gap, slack])
	crumbs += maxf(gap, 0.0)
	crew_finished = finished
	_prev_removed = removed
	_prev_held = held_u
	# reservations
	var by_name: Dictionary = {}
	for u: Dictionary in crew.units:
		by_name[str(u.name)] = u
	for c: int in crew._claimed:
		var who := str(crew._claimed[c])
		var owner: Dictionary = by_name.get(who, {})
		var key := "%d|%s" % [c, who]
		if owner.is_empty() or int(owner.job) != c:
			if not _orphan_since.has(key):
				_orphan_since[key] = t
			elif t - float(_orphan_since[key]) > 2.0:
				_fault("orphan_claim", "hex %d held by %s whose job is %s (%s)" % [c, who, str(owner.get("job", "gone")), str(owner.get("mode", ""))])
				_orphan_since[key] = INF
		else:
			_orphan_since.erase(key)
	for u: Dictionary in crew.units:
		if int(u.job) >= 0 and u.role != "find" and str(crew._claimed.get(int(u.job), "")) != str(u.name):
			_fault("unclaimed_job", "%s %s works hex %d claimed by '%s'" % [u.name, u.mode, int(u.job), str(crew._claimed.get(int(u.job), ""))])
		var cap := SphereRobotKinds.bale_limit(str(u.type), int(u.tier))
		if (u.carry as Array).size() > cap:
			_fault("over_fork", "%s carries %d of %d" % [u.name, (u.carry as Array).size(), cap])
		if not (u.carry as Array).is_empty() and str(u.mode) == "idle":
			_fork_idle[u.name] = float(_fork_idle.get(u.name, 0.0)) + dt
			max_fork_idle = maxf(max_fork_idle, _fork_idle[u.name])
		else:
			_fork_idle.erase(u.name)
	var idle_haul: Dictionary = {}
	for u: Dictionary in crew.units:
		if u.role == "haul" and str(u.mode) == "idle" and (u.carry as Array).is_empty():
			idle_haul[int(u.hub)] = true
	for b: Dictionary in crew.bales:
		var id := int(b.id)
		var who := str(b.claimed)
		if who != "":
			var owner: Dictionary = by_name.get(who, {})
			var ok: bool = not owner.is_empty() and int(owner.bale) == id and str(owner.mode) == "to_bale"
			if not ok:
				if not _stale_since.has(id):
					_stale_since[id] = t
				elif t - float(_stale_since[id]) > 2.0:
					_fault("stale_bale_claim", "bale %d claimed by %s (bale %s, %s)" % [id, who, str(owner.get("bale", "gone")), str(owner.get("mode", ""))])
					_stale_since[id] = INF
			else:
				_stale_since.erase(id)
			_bale_starve.erase(id)
		else:
			_stale_since.erase(id)
			var yard := crew.nearest_hub(b.get("dir", grid.centers[int(b.cell)]))
			if idle_haul.has(yard):
				_bale_starve[id] = float(_bale_starve.get(id, 0.0)) + dt
				max_bale_starve = maxf(max_bale_starve, _bale_starve[id])
	# Any half-done hex (the crew's own work target) that nobody holds: left by a goal change.
	for c: int in crew._left:
		if not crew.is_claimed(c) and crew.cells.is_dirty(c):
			if not half_open.has(c):
				half_open[c] = {"t": t, "by": last_goal}
	for c: int in half_open.keys():
		if crew.is_claimed(c) or not crew.cells.is_dirty(c):
			var age := t - float(half_open[c].t)
			if age > STEP_S:
				half_waits.append(age)
			half_open.erase(c)
	for c: int in interrupted.keys():
		if not crew.cells.is_dirty(c):
			interrupted_waits.append(t - float(interrupted[c]))
			var k := str(interrupted_by.get(c, "?"))
			interrupted_done_by[k] = int(interrupted_done_by.get(k, 0)) + 1
			interrupted.erase(c)
	# goals
	var free_clean: Dictionary = {}
	var free_called: Dictionary = {}
	for u: Dictionary in crew.units:
		if u.role == "clean" and (int(u.job) < 0 or not open_goals.has(int(u.job))) and not u.has("sweep_near"):
			free_clean[int(u.hub)] = true
			if crew.is_called(u):
				free_called[int(u.hub)] = true
	for c: int in open_goals.keys():
		var g: Dictionary = open_goals[c]
		if not crew.cells.is_dirty(c):
			goal_waits.append(t - float(g.t))
			open_goals.erase(c)
			continue
		if crew.is_claimed(c):
			continue
		if g.kind == "paint" and not (crew.zones.get("clean", {}) as Dictionary).has(c):
			open_goals.erase(c)  # erased meanwhile: no longer a goal
			continue
		if g.kind == "order":
			# A one-shot Robot Command order on unpainted ground. A later call (paint, count) that
			# moves the robot replaces it: counted, not starvation.
			superseded.append("%s@%d" % [g.who, c])
			open_goals.erase(c)
			continue
		if free_clean.has(crew.nearest_hub(grid.centers[c])):
			g.starve = float(g.starve) + dt
			max_goal_starve = maxf(max_goal_starve, g.starve)
		if free_called.has(crew.nearest_hub(grid.centers[c])):
			g["starve_called"] = float(g.get("starve_called", 0.0)) + dt
			max_goal_starve_called = maxf(max_goal_starve_called, g.starve_called)


# --- Run --------------------------------------------------------------------------------------

func step_once() -> void:
	t += STEP_S
	crew.tick(STEP_S)
	_check(STEP_S)


func run(limit_s: float) -> void:
	while t < limit_s:
		while _op_i < plan_ops.size() and float(plan_ops[_op_i].t) <= t:
			var op: Dictionary = plan_ops[_op_i]
			var r := RandomNumberGenerator.new()
			r.seed = int(op.r) ^ 0x5bd1
			var u := _pick(op.state, r)
			if u.is_empty():
				if not op.has("deadline"):
					op["deadline"] = t + WAIT_STATE_S
				if t >= float(op.deadline):
					skipped += 1
					_op_i += 1
					continue
				break
			var before := "%s %s %s job %d bale %d carry %d hopper %.2f" % [u.name, u.role, u.mode, int(u.job), int(u.bale), (u.carry as Array).size(), float(u.hopper)]
			var was_job := int(u.job) if op.state == "work" else -1
			var note := _apply(u, op)
			if was_job >= 0 and int(u.job) != was_job and crew.cells.is_dirty(was_job) and not crew.is_claimed(was_job):
				interrupted[was_job] = t
				interrupted_by[was_job] = str(op.goal)
			if note == "":
				skipped += 1
			else:
				last_goal = "%s/%s" % [op.state, op.goal]
				applied.append({"t": t, "state": op.state, "goal": op.goal, "unit": before, "note": note})
				if verbose:
					print("[o048] t=%.2f %s/%s: %s -> %s" % [t, op.state, op.goal, before, note])
			_op_i += 1
		step_once()


func summary() -> Dictionary:
	var unattended := 0
	for c: int in open_goals:
		if float(open_goals[c].starve) > 0.0:
			unattended += 1
	return {"applied": applied.size(), "skipped": skipped, "reloads": reloads, "faults": fault_kinds.duplicate(),
		"created_v": created_v, "paid": paid_raw, "lumi_v": lumi_v, "max_bale_starve": max_bale_starve,
		"max_fork_idle": max_fork_idle, "max_goal_starve": max_goal_starve, "max_goal_starve_called": max_goal_starve_called, "goals_done": goal_waits.size(),
		"goals_open": open_goals.size(), "orders_superseded": superseded.size(), "interrupted_open": interrupted.size(), "interrupted_done": interrupted_waits.size(), "goals_open_unattended": unattended}
