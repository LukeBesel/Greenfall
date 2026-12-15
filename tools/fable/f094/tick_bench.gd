extends Node
## [F094] The crew's tick, run from here with a clock round each part (see tick_probe.gd).
##
## SphereCrew's own _process is switched off and _tick() below does what SphereCrew.tick() does,
## line for line, with three clocks: the near robots (each one's _think and _update_centre), the
## far robots (SphereCrewSim.advance and _think on the far step), and the rest (the once-a-second
## hauler talk and zone pruning, zone assignment, swarm obstacles, the near budget). If
## SphereCrew.tick changes, this copy has to follow it (robots/sphere/sphere_crew.gd, "Loop").
##
## The crew's focus is a point that walks a closed loop through the home yard at 4 m/s (a figure
## of eight, 14 to 46 m from the pod), so robots are passed close by and from every side. Lumi
## itself stays where the game put it, which keeps the yard's junk laid out.

var far_n: int = 24
var count: int = 3000
var stagger: int = 0
var json_path: String = ""
var _turns: RefCounted     # systems/fable/f094/far_turns.gd when --tick-stagger is over 1

var _crew: SphereCrew
var _walker: Node3D
var _centre: Vector3
var _frame: Basis
var _tick_i: int = 0
var _near: Array[int] = []
var _far: Array[int] = []
var _rest: Array[int] = []
var _all: Array[int] = []
var _near_units: Array[int] = []
var _far_stepped: Array[int] = []
var _path_m: float = 0.0
var _done: bool = false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a.begins_with("--tick-far="):
			far_n = int(v)
		elif a.begins_with("--tick-count="):
			count = int(v)
		elif a.begins_with("--tick-stagger="):
			stagger = int(v)
		elif a.begins_with("--tick-json="):
			json_path = v
	_crew = SphereCrew.active
	if _crew == null:
		push_error("[f094] no crew on the loaded game")
		get_tree().quit(1)
		return
	# Far robots at the nearest other base, as --orbit-far-crew places them.
	var best: float = INF
	var far_hub: int = -1
	for h: int in _crew.hubs:
		if h == _crew.hub_cell:
			continue
		var dm: float = _crew.grid.distance_m(_crew.hub_cell, h)
		if dm < best:
			best = dm
			far_hub = h
	if far_hub >= 0:
		var around: PackedInt32Array = _crew.grid.cells_around(far_hub, 2)
		for k: int in far_n:
			_crew.spawn("haulbug" if k % 6 == 5 else "scoopie", 0, around[1 + k % (around.size() - 1)], far_hub, "Far-%d" % k)
	var lumi: Node3D = _crew.focus
	_centre = lumi.global_position
	_frame = SphereGrid.frame(_centre.normalized())
	_walker = Node3D.new()
	_walker.name = "F094Walker"
	add_child(_walker)
	_walker.global_position = _centre
	_crew.focus = _walker
	_crew.set_process(false)
	if stagger > 1:
		_turns = (load("res://systems/fable/f094/far_turns.gd") as GDScript).new(stagger, _crew.far_every)
	print("[f094] %d robots (%d near), far base %.0f m away, stagger %d" % [_crew.units.size(), _crew.near_count(), best, stagger])


func _process(delta: float) -> void:
	if _done or _crew == null:
		return
	# The walk: a figure of eight through the yard, 4 m/s.
	_path_m += 4.0 * delta
	var a: float = _path_m / 30.0
	var r: float = 30.0 + 16.0 * sin(a * 0.37)
	var local := Vector3(cos(a) * r, 0.0, sin(a * 2.0) * r * 0.5)
	var p: Vector3 = _centre + _frame * local
	_walker.global_position = _crew.surface.up_at(p) * _centre.length()
	_tick(delta)
	_crew._maybe_report()
	_tick_i += 1
	if _tick_i == 300:  # warm-up over
		_near.clear()
		_far.clear()
		_rest.clear()
		_all.clear()
		_near_units.clear()
		_far_stepped.clear()
	if _tick_i >= 300 + count:
		_done = true
		_finish()


## SphereCrew.tick(delta) with clocks. `stagger` > 1 is the candidate schedule (see _far_due).
func _tick(delta: float) -> void:
	var c: SphereCrew = _crew
	var t0: int = Time.get_ticks_usec()
	if Loader.active or (c.world and c.world.get("launching") == true):
		return
	c._t += delta
	c._talk_t -= delta
	if c._talk_t <= 0.0:
		c._talk_t = 1.0
		c.short_haul.clear()
		for u: Dictionary in c.units:
			if not c.short_haul.has(int(u["hub"])):
				c.short_haul[int(u["hub"])] = CrewTalk.needs_hauler(c, int(u["hub"]))
		c.prune_zones()
	if c._assign_dirty and c._t >= c._assign_t:
		c._assign_t = c._t + SphereCrew.ASSIGN_EVERY_S
		c._assign_zones()
	c._refresh_swarm_obstacles(delta)
	var groups: int = maxi(stagger, 1)
	var due: int = -1          # the group stepped this frame (stagger), or all (-2), or none (-1)
	var far_dt: float = 0.0
	if groups == 1:
		c._far_acc += delta
		if c._far_acc >= c.far_every:
			due = -2
			far_dt = c._far_acc
			c._far_acc = 0.0
	else:
		# Candidate: the groups take turns (systems/fable/f094/far_turns.gd).
		due = int(_turns.call("advance", delta))
		far_dt = float(_turns.get("dt")) if due >= 0 else 0.0
	var t1: int = Time.get_ticks_usec()
	var near_us: int = 0
	var far_us: int = 0
	var near_n: int = 0
	var far_n_stepped: int = 0
	var idx: int = -1
	for u: Dictionary in c.units:
		idx += 1
		var near: bool = u["bot"] != null
		if near:
			var a: int = Time.get_ticks_usec()
			var d: float = c._focus_dist(c.unit_dir(u))
			if d > SphereCrew.DEMOTE_M:
				c._demote(u)
				near = false
				near_us += Time.get_ticks_usec() - a
			else:
				var mode0: String = str(u["mode"])
				c._think(u, delta)
				c._update_centre(u)
				var one: int = Time.get_ticks_usec() - a
				near_us += one
				if _tick_i >= 300:
					_think_us.append(one)
					if one >= 400:
						_slow.append([one, mode0, str(u["mode"]), str(u["type"]), str(u["role"])])
				near_n += 1
				continue
		if due == -1 or (due >= 0 and idx % groups != due):
			continue
		var b: int = Time.get_ticks_usec()
		SphereCrewSim.advance(u["rec"], far_dt, c.surface.radius)
		c._think(u, far_dt)
		if c._focus_dist(c.unit_dir(u)) < SphereCrew.PROMOTE_M and c.near_count() < c.max_near:
			c._promote(u)
		far_us += Time.get_ticks_usec() - b
		far_n_stepped += 1
	var t2: int = Time.get_ticks_usec()
	c._enforce_budget()
	var t3: int = Time.get_ticks_usec()
	_near.append(near_us)
	_far.append(far_us)
	_rest.append((t1 - t0) + (t3 - t2) + (t2 - t1 - near_us - far_us))
	_all.append(t3 - t0)
	_near_units.append(near_n)
	_far_stepped.append(far_n_stepped)


var _think_us: Array[int] = []          # every near robot's own think, one entry a robot a tick
var _slow: Array = []                   # the slowest: [us, mode before, mode after, type, role]


static func _stats(a: Array[int], only_nonzero: bool = false) -> Dictionary:
	var s: Array[int] = []
	for v: int in a:
		if not only_nonzero or v > 0:
			s.append(v)
	if s.is_empty():
		return {"n": 0, "median_us": 0, "p95_us": 0, "p99_us": 0, "max_us": 0, "sum_us": 0}
	s.sort()
	var sum: int = 0
	for v: int in s:
		sum += v
	return {"n": s.size(), "median_us": s[s.size() / 2], "p95_us": s[mini(s.size() - 1, int(s.size() * 0.95))],
		"p99_us": s[mini(s.size() - 1, int(s.size() * 0.99))], "max_us": s[-1], "sum_us": sum}


func _line(name: String, st: Dictionary) -> String:
	return "[f094] %-34s n %5d  median %7.3f  p95 %7.3f  p99 %7.3f  worst %7.3f ms  (sum %.0f ms)" % [
		name, st["n"], st["median_us"] / 1000.0, st["p95_us"] / 1000.0, st["p99_us"] / 1000.0, st["max_us"] / 1000.0, st["sum_us"] / 1000.0]


func _finish() -> void:
	var c: SphereCrew = _crew
	var res: Dictionary = {
		"robots": c.units.size(), "stagger": stagger, "ticks": _all.size(),
		"whole": _stats(_all), "near": _stats(_near), "far_all_ticks": _stats(_far),
		"far_step_ticks": _stats(_far, true), "rest": _stats(_rest),
	}
	var nn: Array[int] = _near_units.duplicate()
	nn.sort()
	print("[f094] %d ticks, %d robots; near robots per tick: %d to %d (median %d); far robots stepped on %d ticks" % [
		_all.size(), c.units.size(), nn[0], nn[-1], nn[nn.size() / 2], res["far_step_ticks"]["n"]])
	print(_line("whole tick", res["whole"]))
	print(_line("near robots", res["near"]))
	print(_line("far robots, every tick", res["far_all_ticks"]))
	print(_line("far robots, ticks with a far step", res["far_step_ticks"]))
	print(_line("the rest (talk, zones, obstacles)", res["rest"]))
	var per: Dictionary = _stats(_think_us)
	res["near_one_robot"] = per
	print(_line("one near robot, one tick", per))
	var by: Dictionary = {}
	for row: Array in _slow:
		var k: String = "%s %s: %s -> %s" % [row[3], row[4], row[1], row[2]]
		var e: Array = by.get(k, [0, 0, 0])
		e[0] += 1
		e[1] += int(row[0])
		e[2] = maxi(int(e[2]), int(row[0]))
		by[k] = e
	var rows: Array = []
	for k: String in by:
		rows.append([by[k][1], by[k][0], by[k][2], k])
	rows.sort()
	rows.reverse()
	print("[f094] near thinks of 0.4 ms or more: %d of %d, by what the robot was doing (before -> after):" % [_slow.size(), _think_us.size()])
	for r: Array in rows.slice(0, 10):
		print("[f094]   %7.1f ms in %4d thinks, worst %.2f ms  %s" % [r[0] / 1000.0, r[1], r[2] / 1000.0, r[3]])
	res["slow_thinks"] = rows
	# What the crew did: the outcome a schedule change must keep.
	var junk: float = 0.0
	var trips: float = 0.0
	for u: Dictionary in c.units:
		var lg: Dictionary = u.get("log", {})
		junk += float(lg.get("junk", 0.0))
		trips += float(lg.get("trips", 0.0))
	res["outcome"] = {"junk": junk, "trips": trips, "cashed": c.cashed, "crew_seconds": c._t}
	print("[f094] outcome over %.1f crew seconds: junk picked %.1f, trips %.0f, cashed %.1f" % [c._t, junk, trips, c.cashed])
	if json_path != "":
		var fa := FileAccess.open(json_path, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(res, "\t"))
	get_tree().quit()
