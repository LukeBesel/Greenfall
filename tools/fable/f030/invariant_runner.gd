extends RefCounted
## F030. A randomized invariant runner for crew dispatch.
##
## A trace is a list of small operations (ops) on a real SphereCrew: time
## passing, hiring, paint, erase, direct orders, transfers between bases, tier
## upgrades, save and load, Lumi taking a bale or cleaning a hex, junk coming
## back, the bridge being repaired. `generate` rolls one from a seed, `run`
## replays it from a fresh world and checks the invariants after every op, and
## `minimize` shrinks a failing trace to a short one that still breaks the
## same invariant. A trace is plain data: paste what `format` prints into
## `run` to reproduce it.
##
## Every op resolves its targets against what exists when it runs (unit 7 of
## 3 units is unit 1), so a trace stays valid when ops are removed.
##
## Worlds (see the two classes at the end):
## - Nine: nine bases spread over a small planet, three robots a base at most.
## - Town: Bellford's real river, banks and bridge (built by the caller as
##   tests/test_bellford_crew.gd does), bridge closed until a "repair" op.
##
## Robots run as far records (no bodies): this is dispatch, claims, books and
## saves, not steering.

const Reference := preload("res://tools/fable/f028/zone_reference.gd")
const STEP_S := 0.25
const CHECK_EVERY_S := 5.0
const TYPES := ["scoopie", "scoopie", "haulbug", "multibot"]
const MAX_PER_BASE := 3
const IDLE_LIMIT_S := 90.0

## Optional deliberate fault, to prove the runner and the minimizer: an op
## ["fault", kind] is ignored unless its kind is listed here.
var allow_faults: Array[String] = []

var world: RefCounted
var crew: SphereCrew
var hubs: PackedInt32Array
var t := 0.0
var _initial := {}  # tracked cell -> junk units it started with
var _added := 0.0
var _lumi_took := 0.0  # junk units Lumi cleaned
var _cells_done := 0
var _known_bales := {}  # id -> value
var _pressed := 0.0
var _lumi_bales := 0.0
var _ordered := {}  # cells given by a direct order
var _idle_since := {}
var _trade := 1.0
var _cashed0 := 0.0
var _signalled := 0.0
var _saved := {}
## What a run really exercised: op name or event -> times it took effect.
var coverage := {}


func _did(what: String) -> void:
	coverage[what] = int(coverage.get(what, 0)) + 1


# --- Traces ------------------------------------------------------------------------------------

static func generate(rng_seed: int, length: int, town: bool = false) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var ops: Array = []
	# A trace starts with a crew, or most of it would be spent hiring.
	for i: int in rng.randi_range(4, 12):
		ops.append(["spawn", rng.randi_range(0, 99), rng.randi_range(0, 99), rng.randi_range(0, 2)])
	while ops.size() < length:
		var roll := rng.randf()
		if roll < 0.42:
			ops.append(["tick", snappedf(rng.randf_range(3.0, 70.0), 0.25)])
		elif roll < 0.52:
			ops.append(["spawn", rng.randi_range(0, 99), rng.randi_range(0, 99), rng.randi_range(0, 2)])
		elif roll < 0.60:
			ops.append(["paint", rng.randi_range(0, 99), rng.randi_range(0, 999), rng.randi_range(1, 14)])
		elif roll < 0.63:
			ops.append(["erase", rng.randi_range(0, 999), rng.randi_range(1, 8)])
		elif roll < 0.66:
			ops.append(["count", rng.randi_range(0, 99), rng.randi_range(0, 3)])
		elif roll < 0.71:
			ops.append(["order", rng.randi_range(0, 99), rng.randi_range(0, 999)])
		elif roll < 0.76:
			ops.append(["transfer", rng.randi_range(0, 99), rng.randi_range(0, 99)])
		elif roll < 0.80:
			ops.append(["upgrade", rng.randi_range(0, 99)])
		elif roll < 0.86:
			ops.append(["save"])
		elif roll < 0.90:
			ops.append(["take_bale", rng.randi_range(0, 999)])
		elif roll < 0.94:
			ops.append(["lumi_clean", rng.randi_range(0, 99), rng.randi_range(0, 999)])
		elif roll < 0.98 or not town:
			ops.append(["redirty", rng.randi_range(0, 99), rng.randi_range(0, 999)])
		else:
			ops.append(["repair"])
	if town and rng.randf() < 0.7:
		ops.insert(rng.randi_range(ops.size() / 4, ops.size() - 1), ["repair"])
	return ops


## A trace as text that `run` takes back (str_to_var).
static func format(ops: Array) -> String:
	var lines := PackedStringArray()
	for op: Array in ops:
		lines.append("\t" + var_to_str(op).replace("\n", ""))
	return "[\n" + ",\n".join(lines) + "\n]"


# --- Running -----------------------------------------------------------------------------------

## Replays `ops` in a fresh world under `parent`. Returns {ok, op (index),
## invariant, detail, t, digest}.
func run(p_world: RefCounted, parent: Node, ops: Array, rng_seed: int = 30) -> Dictionary:
	world = p_world
	var keep := [GameState.flags, GameState.stats, GameState.currencies, GameState._income_log, SphereCrew.active]
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	seed(rng_seed)
	crew = world.call("make_crew", parent)
	hubs = crew.hubs
	t = 0.0
	_initial.clear()
	for c: int in world.call("tracked"):
		_initial[c] = _junk_units(c)
	_added = 0.0
	_lumi_took = 0.0
	_cells_done = 0
	_known_bales.clear()
	_pressed = 0.0
	_lumi_bales = 0.0
	_ordered.clear()
	_idle_since.clear()
	_stale_patch.clear()
	_trade = Hub.trade_mult()
	_cashed0 = crew.cashed
	_signalled = 0.0
	coverage.clear()
	crew.bale_cashed.connect(func(v: float) -> void:
		_signalled += v
		_did("sale"))
	crew.cell_cleaned.connect(func(_c: int) -> void:
		_cells_done += 1
		_did("hex cleaned"))
	crew.area_finished.connect(func(_n: int) -> void: _did("order finished"))
	var out := {"ok": true, "op": -1, "invariant": "", "detail": "", "t": 0.0}
	for i: int in ops.size():
		var broke := _apply(ops[i])
		if broke.is_empty():
			broke = _check()
		if not broke.is_empty():
			out = {"ok": false, "op": i, "invariant": broke[0], "detail": broke[1], "t": t}
			break
	out["t"] = t
	out["digest"] = _digest()
	out["coverage"] = coverage.duplicate()
	parent.remove_child(crew)
	crew.free()
	crew = null
	GameState.flags = keep[0]
	GameState.stats = keep[1]
	GameState.currencies = keep[2]
	GameState._income_log = keep[3]
	SphereCrew.active = keep[4]
	return out


func _junk_units(c: int) -> float:
	return crew.cells.junk[c] * crew.units_per(c) if crew.cells.is_dirty(c) else 0.0


func _unit(i: int) -> Dictionary:
	return crew.units[i % crew.units.size()] if not crew.units.is_empty() else {}


func _hub(i: int) -> int:
	return hubs[i % hubs.size()]


## A cell of a base's yard and streets, picked by `k`.
func _cell_of(hub: int, k: int) -> int:
	var area: PackedInt32Array = world.call("area", hub)
	return area[k % area.size()]


func _apply(op: Array) -> Array:
	match str(op[0]):
		"tick":
			var left := float(op[1])
			var since := 0.0
			while left > 0.0:
				crew.tick(STEP_S)
				t += STEP_S
				left -= STEP_S
				since += STEP_S
				_watch_bales()
				_watch_idle()
				if since >= CHECK_EVERY_S and left > 0.0:
					since = 0.0
					var broke := _check()
					if not broke.is_empty():
						return broke
		"spawn":
			var hub := _hub(int(op[2]))
			if crew.hub_robots(hub).size() < MAX_PER_BASE:
				var type: String = TYPES[int(op[1]) % TYPES.size()]
				crew.spawn(type, int(op[3]), crew.depot_of(hub), hub, "", "haul" if int(op[1]) % 2 == 1 else "clean")
				_did("spawn")
		"paint":
			var hub := _hub(int(op[1]))
			var c := _cell_of(hub, int(op[2]))
			for i: int in int(op[3]):
				if crew.cells.state[c] != 5:
					crew.set_zone_cell("clean", c, true)
					_did("paint")
				var nbs := crew.grid.neighbors(c)
				c = nbs[(int(op[2]) + i * 7) % nbs.size()]
		"erase":
			var z: Array = crew.zones.get("clean", {}).keys()
			for i: int in int(op[2]):
				if not z.is_empty():
					crew.set_zone_cell("clean", z[(int(op[1]) + i * 13) % z.size()], false)
					_did("erase")
		"count":
			crew.set_zone_count("clean", int(op[2]), _hub(int(op[1])))
		"order":
			var u := _unit(int(op[1]))
			if not u.is_empty() and str(u["role"]) == "clean" and str(u["mode"]) in ["idle", "go", "work"]:
				var c := _cell_of(int(u["hub"]), int(op[2]))
				if crew.cells.is_dirty(c) and not crew.is_claimed(c):
					crew.order(u, c)
					if int(u["job"]) == c:
						_ordered[c] = true
						_did("order")
		"transfer":
			var u := _unit(int(op[1]))
			var hub := _hub(int(op[2]))
			if not u.is_empty() and hub != int(u["hub"]) and crew.hub_robots(hub).size() < MAX_PER_BASE and (u["carry"] as Array).is_empty():
				crew.transfer(u, hub)
				_did("transfer")
		"upgrade":
			# What SphereFleet.upgrade_tier does to the crew's records.
			var type: String = TYPES[int(op[1]) % TYPES.size()]
			for u: Dictionary in crew.units:
				if str(u["type"]) == type and int(u["tier"]) < 3:
					u["tier"] = int(u["tier"]) + 1
					u["rec"]["speed"] = SphereRobotKinds.speed(type, int(u["tier"]))
					u.erase("spd0")
					_did("upgrade")
		"save":
			_before_save()
			crew.from_dict(str_to_var(var_to_str(crew.to_dict())))
			_did("save")
			var broke := _after_load()
			if not broke.is_empty():
				return broke
		"take_bale":
			if not crew.bales.is_empty():
				var b: Dictionary = crew.bales[int(op[1]) % crew.bales.size()]
				_lumi_bales += float(b["value"])
				_known_bales.erase(int(b["id"]))
				crew.bale_taken(b)
				_did("take_bale")
		"lumi_clean":
			var c := _cell_of(_hub(int(op[1])), int(op[2]))
			if crew.cells.is_dirty(c) and _initial.has(c):
				_lumi_took += _junk_units(c)
				crew.cells.set_junk(c, 0.0)
				crew.cells.set_state(c, 1)
				_did("lumi_clean")
		"redirty":
			var c := _cell_of(_hub(int(op[1])), int(op[2]))
			if crew.cells.state[c] == 1 and not crew.cells.has_flag(c, SphereCells.F_HUB) and _initial.has(c):
				crew.cells.set_state(c, 0)
				crew.cells.set_junk(c, 1.0)
				_added += _junk_units(c)
				_did("redirty")
		"repair":
			world.call("repair")
			_did("repair")
		"fault":
			if allow_faults.has(str(op[1])):
				match str(op[1]):
					"ghost_claim":  # a claim nobody holds
						crew._claimed[_cell_of(_hub(0), int(op[2]))] = "nobody"
					"lost_bale":  # a bale that vanishes unsold
						if not crew.bales.is_empty():
							crew.bales.remove_at(int(op[2]) % crew.bales.size())
	return []


func _watch_bales() -> void:
	for b: Dictionary in crew.bales:
		if not _known_bales.has(int(b["id"])):
			_known_bales[int(b["id"])] = float(b["value"])
			_pressed += float(b["value"])


func _watch_idle() -> void:
	for u: Dictionary in crew.units:
		var key := int(u["slot"])
		if str(u["mode"]) == "idle" and int(u["job"]) < 0 and int(u["bale"]) < 0:
			if not _idle_since.has(key):
				_idle_since[key] = t
		else:
			_idle_since.erase(key)


# --- Invariants --------------------------------------------------------------------------------

func _check() -> Array:
	_watch_bales()
	var by_name := {}
	for u: Dictionary in crew.units:
		by_name[str(u["name"])] = u
	if by_name.size() != crew.units.size():
		return ["names", "two robots share a name"]
	# Claims: every claimed hex is the job of the robot named, and the reverse.
	for c: int in crew._claimed:
		var who := str(crew._claimed[c])
		if not by_name.has(who):
			return ["claims", "hex %d is claimed by %s, who is not in the crew" % [c, who]]
		if int(by_name[who]["job"]) != c:
			return ["claims", "hex %d is claimed by %s, whose job is %d" % [c, who, int(by_name[who]["job"])]]
	var jobs := {}
	for u: Dictionary in crew.units:
		var job := int(u["job"])
		if job < 0:
			continue
		if str(crew._claimed.get(job, "")) != str(u["name"]):
			return ["claims", "%s works hex %d without holding its claim" % [u["name"], job]]
		if jobs.has(job):
			return ["claims", "%s and %s both work hex %d" % [jobs[job], u["name"], job]]
		jobs[job] = u["name"]
	# Bales: one id each, a claim names the driver heading for it.
	var ids := {}
	for b: Dictionary in crew.bales:
		if ids.has(int(b["id"])):
			return ["bales", "two bales share id %d" % int(b["id"])]
		ids[int(b["id"])] = b
		var who := str(b["claimed"])
		if who != "" and (not by_name.has(who) or int(by_name[who]["bale"]) != int(b["id"])):
			return ["bales", "bale %d is reserved by %s, who is not going for it" % [int(b["id"]), who]]
	for u: Dictionary in crew.units:
		var bale := int(u["bale"])
		if bale >= 0 and (not ids.has(bale) or str(ids[bale]["claimed"]) != str(u["name"])):
			return ["bales", "%s goes for bale %d, which is gone or not reserved for it" % [u["name"], bale]]
	# Each robot.
	for u: Dictionary in crew.units:
		var name := str(u["name"])
		if not hubs.has(int(u["hub"])):
			return ["robot", "%s belongs to hub %d, which is no base" % [name, int(u["hub"])]]
		var d := crew.unit_dir(u)
		if not d.is_finite() or absf(d.length() - 1.0) > 1e-3:
			return ["robot", "%s stands at %s" % [name, d]]
		var cap := crew._capacity(u)
		var hopper := float(u["hopper"])
		if hopper < -1e-6 or hopper > cap + CrewRate.unit_rate(str(u["type"]), int(u["tier"])) * STEP_S + 1e-3:
			return ["robot", "%s holds %.2f units in a %.0f unit hopper" % [name, hopper, cap]]
		var forks := SphereRobotKinds.bale_limit(str(u["type"]), int(u["tier"]))
		if (u["carry"] as Array).size() > forks:
			return ["robot", "%s carries %d bales on %d forks" % [name, (u["carry"] as Array).size(), forks]]
		if not str(u["mode"]) in ["idle", "go", "work", "hello", "to_bale", "to_depot", "to_baler", "to_refill", "refill", "passenger"]:
			return ["robot", "%s is in mode %s" % [name, u["mode"]]]
		var job := int(u["job"])
		if job >= 0 and not _ordered.has(job) and not bool(world.call("may_work", crew, int(u["hub"]), job)):
			return ["region", "%s of hub %d works hex %d, outside its base" % [name, int(u["hub"]), job]]
	for note: String in world.call("notes", crew):
		_did(note)
	var closed: String = world.call("closed_fault", crew)
	if closed != "":
		return ["crossing", closed]
	# Junk: what left the ground was credited to a robot or taken by Lumi,
	# less the crumbs swept free when a hex passes 95%.
	var now := 0.0
	var start := 0.0
	for c: int in _initial:
		now += _junk_units(c)
		start += float(_initial[c])
	var credited := 0.0
	for u: Dictionary in crew.units:
		credited += float(u["log"]["junk"])
	var gone := start + _added - now - _lumi_took
	var crumbs := SphereCells.CLEAN_LEFT * SphereWork.UNITS_PER_CELL * float(_cells_done) + 0.01
	if credited > gone + 0.01 or gone - credited > crumbs:
		return ["junk", "%.2f units left the ground, robots were credited %.2f (free sweep allows %.2f)" % [gone, credited, crumbs]]
	# Bale value: pressed = lying + aboard + sold + taken by Lumi.
	var lying := 0.0
	for b: Dictionary in crew.bales:
		lying += float(b["value"])
	var aboard := 0.0
	for u: Dictionary in crew.units:
		for v: Variant in u["carry"]:
			aboard += float(v)
	var sold := (crew.cashed - _cashed0) / maxf(_trade, 1e-6)
	if absf(_pressed - (lying + aboard + sold + _lumi_bales)) > 0.01 + 1e-6 * _pressed:
		return ["value", "bales worth %.2f were pressed; %.2f lie, %.2f are aboard, %.2f sold, Lumi took %.2f" % [_pressed, lying, aboard, sold, _lumi_bales]]
	if absf(_signalled - (crew.cashed - _cashed0)) > 0.01:
		return ["value", "sales signalled %.2f, the crew banked %.2f" % [_signalled, crew.cashed - _cashed0]]
	# Paint: a finished edge-connected patch does not linger (pruned each second).
	var z: Dictionary = crew.zones.get("clean", {})
	if not z.is_empty():
		var ref := Reference.new(crew.grid)
		ref.painted = z
		var parts := ref.partition()
		for first: int in parts:
			var open := false
			for c: int in parts[first]:
				if crew.cells.is_dirty(c):
					open = true
					break
			if not open:
				if _stale_patch.get(first, -1.0) >= 0.0 and t - float(_stale_patch[first]) >= 2.0:
					return ["paint", "the finished patch at %d (%d hexes) is still painted after %.1f s" % [first, (parts[first] as PackedInt32Array).size(), t - float(_stale_patch[first])]]
				if not _stale_patch.has(first):
					_stale_patch[first] = t
			else:
				_stale_patch.erase(first)
	# Nobody stands idle beside free work it may take.
	for u: Dictionary in crew.units:
		var key := int(u["slot"])
		if str(u["role"]) != "clean" or not _idle_since.has(key) or t - float(_idle_since[key]) < IDLE_LIMIT_S:
			continue
		var free: int = world.call("free_work", crew, int(u["hub"]))
		if free >= 0:
			return ["idle", "%s of hub %d has been idle %.0f s (%s) while hex %d waits unclaimed" % [u["name"], int(u["hub"]), t - float(_idle_since[key]), u["idle"], free]]
	return []


var _stale_patch := {}


func _before_save() -> void:
	_saved = {"cashed": crew.cashed, "robots": [], "bales": 0.0, "bale_n": crew.bales.size(), "zones": crew.zones.get("clean", {}).keys(), "zone_n": crew.zone_n.duplicate()}
	for u: Dictionary in crew.units:
		_saved["robots"].append([str(u["name"]), str(u["type"]), int(u["tier"]), int(u["hub"]), str(u["role"]), float(u["hopper"]), (u["carry"] as Array).duplicate(), crew.unit_dir(u), float(u["log"]["junk"])])
	for b: Dictionary in crew.bales:
		_saved["bales"] += float(b["value"])
	_saved["zones"].sort()


func _after_load() -> Array:
	if absf(crew.cashed - float(_saved["cashed"])) > 1e-6:
		return ["save", "cashed %.2f became %.2f" % [_saved["cashed"], crew.cashed]]
	if crew.units.size() != (_saved["robots"] as Array).size():
		return ["save", "%d robots became %d" % [(_saved["robots"] as Array).size(), crew.units.size()]]
	for i: int in crew.units.size():
		var u: Dictionary = crew.units[i]
		var was: Array = _saved["robots"][i]
		var got := [str(u["name"]), str(u["type"]), int(u["tier"]), int(u["hub"]), str(u["role"])]
		for k: int in got.size():
			if got[k] != was[k]:
				return ["save", "%s: %s became %s (field %d)" % [was[0], was[k], got[k], k]]
		if absf(float(u["hopper"]) - float(was[5])) > 1e-6:
			return ["save", "%s: hopper %.4f became %.4f" % [was[0], was[5], float(u["hopper"])]]
		var forks: Array = u["carry"]
		if forks.size() != (was[6] as Array).size():
			return ["save", "%s: %d bales aboard became %d" % [was[0], (was[6] as Array).size(), forks.size()]]
		for k: int in forks.size():
			if absf(float(forks[k]) - float(was[6][k])) > 1e-6:
				return ["save", "%s: a bale aboard changed value" % was[0]]
		if (was[7] as Vector3).angle_to(crew.unit_dir(u)) * crew.grid.radius_m > 0.05:
			return ["save", "%s moved %.2f m in the save" % [was[0], (was[7] as Vector3).angle_to(crew.unit_dir(u)) * crew.grid.radius_m]]
		if absf(float(u["log"]["junk"]) - float(was[8])) > 1e-6:
			return ["save", "%s lost its work log" % was[0]]
		if int(u["job"]) >= 0 or int(u["bale"]) >= 0:
			return ["save", "%s kept a job across the load" % was[0]]
	var lying := 0.0
	for b: Dictionary in crew.bales:
		lying += float(b["value"])
	if crew.bales.size() != int(_saved["bale_n"]) or absf(lying - float(_saved["bales"])) > 1e-3:
		return ["save", "%d bales worth %.2f became %d worth %.2f" % [_saved["bale_n"], _saved["bales"], crew.bales.size(), lying]]
	var zones: Array = crew.zones.get("clean", {}).keys()
	zones.sort()
	if zones != _saved["zones"]:
		return ["save", "the painted order changed (%d hexes became %d)" % [(_saved["zones"] as Array).size(), zones.size()]]
	if crew.zone_n != _saved["zone_n"]:
		return ["save", "robots called per order changed: %s became %s" % [_saved["zone_n"], crew.zone_n]]
	if not crew._claimed.is_empty():
		return ["save", "claims survived the load"]
	# Bales are renumbered by a load: the same bales, not new ones.
	_known_bales.clear()
	for b: Dictionary in crew.bales:
		_known_bales[int(b["id"])] = float(b["value"])
	_idle_since.clear()
	_ordered.clear()
	return []


## The whole crew state as one number: two runs of one trace must agree.
func _digest() -> int:
	var parts := [crew.cashed, crew.bales.size(), crew._claimed.size(), crew.zones.get("clean", {}).size(), snappedf(t, 0.01)]
	for u: Dictionary in crew.units:
		parts.append_array([u["name"], u["hub"], u["tier"], u["mode"], u["job"], u["bale"], snappedf(float(u["hopper"]), 1e-4), (u["carry"] as Array).size(), crew.unit_cell(u)])
	return hash(parts)


# --- Shrinking ---------------------------------------------------------------------------------

## Delta debugging: the shortest trace found that still breaks `invariant`.
## `fresh` returns a runner for each attempt (state is per run). Returns
## {ops, runs, result}.
static func minimize(fresh: Callable, p_world: RefCounted, parent: Node, ops: Array, invariant: String, rng_seed: int = 30, max_runs: int = 400) -> Dictionary:
	var best: Array = ops.duplicate()
	var first: Dictionary = fresh.call().run(p_world, parent, best, rng_seed)
	var runs := 1
	if bool(first["ok"]) or str(first["invariant"]) != invariant:
		return {"ops": best, "runs": runs, "result": first}
	# Nothing after the failing op matters.
	best = best.slice(0, int(first["op"]) + 1)
	var last := first
	var n := 2
	while best.size() >= 2 and runs < max_runs:
		var chunk := int(ceil(float(best.size()) / float(n)))
		var shrunk := false
		var start := 0
		while start < best.size() and runs < max_runs:
			var trial: Array = best.slice(0, start) + best.slice(start + chunk)
			if trial.is_empty():
				start += chunk
				continue
			var res: Dictionary = fresh.call().run(p_world, parent, trial, rng_seed)
			runs += 1
			if not bool(res["ok"]) and str(res["invariant"]) == invariant:
				best = trial.slice(0, int(res["op"]) + 1)
				last = res
				n = maxi(n - 1, 2)
				shrunk = true
				break
			start += chunk
		if not shrunk:
			if chunk <= 1:
				break
			n = mini(n * 2, best.size())
	return {"ops": best, "runs": runs, "result": last}


# --- Worlds ------------------------------------------------------------------------------------

class Nine extends RefCounted:
	const GRID_LEVEL := 5
	const BASE_RINGS := 6
	const DIRTY_RINGS := 7
	var grid: SphereGrid
	var hubs := PackedInt32Array()
	var _areas := {}
	var _tracked := PackedInt32Array()

	func _init() -> void:
		grid = SphereGrid.new()
		grid.generate(GRID_LEVEL)
		grid.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
		# Nine bases, each as far from the others as the planet allows.
		hubs.append(100)
		while hubs.size() < 9:
			var best := -1
			var far := -1.0
			for c: int in range(0, grid.cell_count(), 7):
				var nearest := INF
				for h: int in hubs:
					nearest = minf(nearest, grid.distance_m(c, h))
				if nearest > far:
					far = nearest
					best = c
			hubs.append(best)
		for h: int in hubs:
			_areas[h] = grid.cells_around(h, DIRTY_RINGS)
			_tracked.append_array(_areas[h])

	func make_crew(parent: Node) -> SphereCrew:
		var cells := SphereCells.new(grid.cell_count())
		cells.state.fill(1)
		cells.junk.fill(0.0)
		for c: int in _tracked:
			cells.state[c] = 0
			cells.junk[c] = 1.0
		cells.refresh_all()
		var crew := SphereCrew.new()
		crew.visuals = false
		parent.add_child(crew)
		crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
		crew.set_process(false)
		crew.rings = BASE_RINGS
		crew.hub_cell = hubs[0]
		crew.depot_cell = hubs[0]
		crew.hubs = hubs
		return crew

	func tracked() -> PackedInt32Array:
		return _tracked

	func area(hub: int) -> PackedInt32Array:
		return _areas[hub]

	func may_work(crew: SphereCrew, hub: int, cell: int) -> bool:
		# Its region, its painted orders (up to 60 m beyond: zone_for), and the
		# two rings a cleaner sweeps beside a finished patch (sweep_near).
		return grid.distance_m(cell, hub) < crew.region_m() + 60.0 + 2.0 * 17.35 + 1.0

	func free_work(crew: SphereCrew, hub: int) -> int:
		for c: int in grid.cells_around(hub, BASE_RINGS):
			if grid.distance_m(c, hub) < crew.region_m() and crew.cells.is_dirty(c) and not crew.is_claimed(c) \
					and float(crew._skip.get(c, -1.0)) < crew._t:
				return c
		return -1

	func closed_fault(_crew: SphereCrew) -> String:
		return ""

	func notes(crew: SphereCrew) -> Array:
		var bases := {}
		for u: Dictionary in crew.units:
			if int(u["job"]) >= 0 or int(u["bale"]) >= 0:
				bases[int(u["hub"])] = true
		return ["bases busy at once: %d" % bases.size()] if bases.size() >= 5 else []

	func repair() -> void:
		pass


## Bellford: `globe` and `town` are built by the caller (the fixture of
## tests/test_bellford_crew.gd) and outlive every run.
class Town extends RefCounted:
	var globe: OrbitPlanet
	var town: Bellford
	var home: int
	var second: int
	var _state: PackedByteArray
	var _area := PackedInt32Array()

	func _init(p_globe: OrbitPlanet, p_town: Bellford, p_home: int, p_second: int) -> void:
		globe = p_globe
		town = p_town
		home = p_home
		second = p_second
		_state = globe.cells.state.duplicate()

	func make_crew(parent: Node) -> SphereCrew:
		globe.cells.state = _state.duplicate()
		globe.cells.junk.fill(0.0)
		town.shares = {"west": 0.25, "east": 0.0}
		var crew := SphereCrew.new()
		crew.visuals = false
		parent.add_child(crew)
		crew.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
		crew.set_process(false)
		if crew.bale_view:
			crew.bale_view.set_process(false)
		crew.hub_cell = home
		crew.depot_cell = home
		crew.hubs = PackedInt32Array([home, second])
		crew.set_banks(5, town)
		# Both banks and the second base start dirty.
		_area.clear()
		var seen := {}
		for c: int in globe.grid.cells_around(home, 8) + globe.grid.cells_around(second, 5) + PackedInt32Array(crew.crossing.east.keys()):
			if seen.has(c) or globe.cells.state[c] == 5 or globe.cells.has_flag(c, SphereCells.F_HUB):
				continue
			seen[c] = true
			globe.cells.state[c] = 0
			globe.cells.junk[c] = 1.0
			_area.append(c)
		return crew

	func tracked() -> PackedInt32Array:
		return _area

	func area(_hub: int) -> PackedInt32Array:
		return _area

	func may_work(crew: SphereCrew, hub: int, cell: int) -> bool:
		return crew._local_cell(hub, cell, crew.region_m(), crew._survey_for(hub)) or crew.zone_for("clean", hub).has(cell)

	func free_work(_crew: SphereCrew, _hub: int) -> int:
		return -1  # water, islands and the closed bridge make "free" a routing question here

	## While the bridge is broken nobody of the home crew belongs on the east bank.
	func closed_fault(crew: SphereCrew) -> String:
		if Bellford.bridge_fixed():
			return ""
		for u: Dictionary in crew.units:
			if int(u["hub"]) != home:
				continue
			if int(u["job"]) >= 0 and crew.crossing.east.has(int(u["job"])):
				return "%s was sent to east-bank hex %d over the broken bridge" % [u["name"], int(u["job"])]
			var bi := crew._bale_index(int(u["bale"]))
			if bi >= 0 and crew.crossing.east.has(int(crew.bales[bi]["cell"])):
				return "%s goes for an east-bank bale over the broken bridge" % u["name"]
			if crew.crossing.east.has(crew.unit_cell(u)) and not crew.crossing.on_deck(crew.unit_dir(u)):
				return "%s stands on the east bank with the bridge broken" % u["name"]
		return ""

	func repair() -> void:
		GameState.flags[Bellford.FLAG_FIXED] = true

	func notes(crew: SphereCrew) -> Array:
		var out := []
		for u: Dictionary in crew.units:
			if int(u["hub"]) != home:
				continue
			if int(u["job"]) >= 0 and crew.crossing.east.has(int(u["job"])):
				out.append("east-bank job after the repair")
			if crew.crossing.on_deck(crew.unit_dir(u)):
				out.append("robot on the bridge deck")
			var bi := crew._bale_index(int(u["bale"]))
			if bi >= 0 and crew.crossing.east.has(int(crew.bales[bi]["cell"])):
				out.append("east-bank bale pickup")
		if not Bellford.bridge_fixed() and not crew.units.is_empty():
			out.append("checks with the bridge broken")
		return out
