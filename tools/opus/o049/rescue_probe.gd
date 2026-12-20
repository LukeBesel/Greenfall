extends RefCounted
## [O049] Stuck-in-sand/mud rescue as a bounded simulation on the real Bellford ground.
##
## The live rule (robots/sphere/sphere_crew.gd _check_rescue, every crew second once Juno is
## repaired): from crew minute 10, every 30 s, the first cleaner in roster order that is working its
## own job on a shore cell (sand: next to water; mud: two steps from it) 25-55 m from Lumi, with
## another cleaner at its base, stops and calls for help. It is freed when Lumi comes within 4 m.
## The call ends without credit after 240 s, when Lumi is over 180 m away, or when its base has
## fewer than two cleaners. The next call waits 1,200 s after any ending.
##
## The crew runs as far records (max_near 0, so no bodies) on Bellford with Lift I's 80 m clean and
## everything else dirty. Lumi is a walker on the hex land graph: water stops her, the bridge is an
## edge only once repaired, and the Wend can be walked round. She cleans the dirty tile nearest to
## her, staying `dwell` seconds on each. When a call comes she follows `policy`:
##   off     the rescue is switched off (rescue_due = INF), the control;
##   help    after a seeded 3-30 s she walks the shortest land way to the robot;
##   ignore  she keeps cleaning;
##   leave   she flies off (over 180 m away) for 5 minutes, as when she takes the ship.
##
## Each call is logged with an independent ledger: the robot, its roster place, the ground, the
## straight and walking distance from Lumi, whether a land way exists, the farthest point of that
## way from the robot (over 180 m ends the call), how it ended and how soon the robot is working
## again. Run totals: calls, robot-seconds stopped, tiles cleaned by the crew, claims left
## without an owner.

const Fixture := preload("res://tools/opus/o049/bank_fixture.gd")
const STEP := 0.5
const WALK := 4.6  # Patch's walking speed (planet/sphere/sphere_motor.gd)


class LogCrew extends SphereCrew:
	pass


var fx: Fixture
var crew: SphereCrew
var rng := RandomNumberGenerator.new()
var t := 0.0
var policy := "help"
var speed := WALK
var lumi: Node3D
var lumi_cell := -1
var lumi_pos := Vector3.ZERO  # unit direction
var _route: Array = []  # unit directions still to walk
var _dwell_until := 0.0
var dwell := 30.0
var _away_until := -1.0
var _help_at := -1.0
var hires: Array = []
var _hi := 0
var _talk := 1.0
var _flags_before: Dictionary
var _stats_before: Dictionary
var _shares_before: Dictionary
var allowed: Dictionary = {}
var _toast_cb: Callable

# ledger
var calls: Array = []  # one Dictionary per call
var _open: Dictionary = {}
var toasts: Array[String] = []
var stopped_s := 0.0
var cleaned_by_crew := 0
var cleaned_by_lumi := 0
var cleaned_60 := -1
var orphan_claims := 0
var resume_wait: Array = []
var _resume_watch: Array = []  # [unit, since]
var shore_cells := 0


func build(parent: Node, run_seed: int, p_policy: String) -> void:
	rng.seed = run_seed
	seed(run_seed)
	policy = p_policy
	_flags_before = GameState.flags
	_stats_before = GameState.stats.duplicate(true)
	GameState.flags = {"glim_repaired": true}
	fx = Fixture.new()
	fx.build(parent)
	if OS.get_environment("O049_REPAIRED") == "1":
		GameState.flags[Bellford.FLAG_FIXED] = true
		fx.town.bridge.set_fixed(true, false)
	_shares_before = fx.town.shares.duplicate()
	crew = fx.crew(parent, LogCrew)
	crew.max_near = 0
	lumi = Node3D.new()
	parent.add_child(lumi)
	crew.focus = lumi
	if policy == "off":
		crew.rescue_due = INF
	crew.cell_cleaned.connect(func(_c: int) -> void: cleaned_by_crew += 1)
	_toast_cb = func(text: String, _kind: String = "") -> void: toasts.append(text)
	EventBus.toast.connect(_toast_cb)
	var home := fx.home
	for c: int in crew.grid.cells_around(home, 6):
		if crew.grid.distance_m(c, home) <= 80.0:
			crew.cells.set_junk(c, 0.0)  # Lift I
	var lim := crew.region_m()
	for c: int in crew.grid.cells_around(home, int(lim / 16.0) + 2):
		if crew.cells.state[c] != 5 and crew.grid.distance_m(c, home) < lim:
			allowed[c] = true
			if not crew._shore_ground(c).is_empty() and crew.cells.is_dirty(c):
				shore_cells += 1
	if OS.has_environment("O049_SPEED"):
		speed = float(OS.get_environment("O049_SPEED"))
	dwell = rng.randf_range(20.0, 60.0)
	hires = [[0.0, "scoopie", 0], [rng.randf_range(60.0, 400.0), "scoopie", 0], [rng.randf_range(200.0, 500.0), "haulbug", 0],
		[rng.randf_range(900.0, 1800.0), "scoopie", rng.randi_range(0, 1)], [rng.randf_range(2400.0, 3600.0), "scoopie", 1]]
	lumi_cell = home
	if OS.get_environment("O049_LUMI_EAST") == "1":
		lumi_cell = crew.crossing.east_end  # she has crossed with the crew (the repaired bridge sends it east)
	lumi_pos = crew.grid.centers[lumi_cell]
	_place_lumi()


func finish() -> void:
	EventBus.toast.disconnect(_toast_cb)
	crew.free()
	lumi.free()
	fx.town.shares = _shares_before
	fx.free_all()
	GameState.flags = _flags_before
	GameState.stats = _stats_before


func _place_lumi() -> void:
	lumi.global_position = crew.surface.ground(lumi_pos)


func run(limit_s: float) -> void:
	while t < limit_s:
		while _hi < hires.size() and float(hires[_hi][0]) <= t:
			var h: Array = hires[_hi]
			if str(h[1]) == "scoopie":
				crew.spawn("scoopie", int(h[2]), fx.home, fx.home, "", "clean")
			else:
				crew.spawn("haulbug", int(h[2]), fx.home, fx.home)
			_hi += 1
		_lumi_step(STEP)
		crew.tick(STEP)
		t += STEP
		_talk -= STEP
		if _talk <= 0.0:
			_talk = 1.0
			var before: Dictionary = crew.rescue
			crew._check_rescue()  # what tick() runs each second when the world is shown
			_watch_calls(before)
		if not crew.rescue.is_empty():
			stopped_s += STEP
		_watch_resume()
		if cleaned_60 < 0 and t >= 3600.0:
			cleaned_60 = cleaned_by_crew


# --- Lumi -------------------------------------------------------------------------------------

func _lumi_step(dt: float) -> void:
	if _away_until >= 0.0:
		if t < _away_until:
			return
		_away_until = -1.0
		lumi_pos = crew.grid.centers[lumi_cell]
		_place_lumi()
	if _help_at >= 0.0 and t >= _help_at:
		_help_at = -1.0
		if not crew.rescue.is_empty():
			var way := _walk_way(lumi_cell, crew.unit_cell(crew.rescue))
			_route = way.slice(1) if not way.is_empty() else []
			_route.append(crew.unit_dir(crew.rescue))
			_dwell_until = INF
	var left := speed * dt
	while left > 0.0 and not _route.is_empty():
		var to: Vector3 = _route[0]
		var d := lumi_pos.angle_to(to) * crew.grid.radius_m
		if d <= left:
			lumi_pos = to
			left -= d
			_route.pop_front()
		else:
			lumi_pos = lumi_pos.slerp(to, left / d)
			left = 0.0
	lumi_cell = crew.grid.cell_at(lumi_pos)
	_place_lumi()
	if not _route.is_empty():
		return
	if _dwell_until == INF:
		if crew.rescue.is_empty():
			_dwell_until = t  # the call is over: back to cleaning
		return
	if t < _dwell_until:
		return
	# Clean where she stands, then head for the next dirty tile near her.
	if crew.cells.is_dirty(lumi_cell) and allowed.has(lumi_cell):
		crew.cells.set_junk(lumi_cell, 0.0)
		cleaned_by_lumi += 1
	var best := -1
	var bd := INF
	for c: int in crew.grid.cells_around(lumi_cell, 4):
		if allowed.has(c) and crew.cells.is_dirty(c) and not crew.cells.has_flag(c, SphereCells.F_HUB) and (not crew.crossing.cut_off(c)):
			var dd := crew.grid.distance_m(c, lumi_cell) + 0.3 * crew.grid.distance_m(c, fx.home)
			if dd < bd:
				bd = dd
				best = c
	if best < 0:
		for c: int in allowed:
			if crew.cells.is_dirty(c) and not crew.cells.has_flag(c, SphereCells.F_HUB) and not crew.crossing.cut_off(c):
				var d2 := crew.grid.distance_m(c, lumi_cell)
				if d2 < bd:
					bd = d2
					best = c
	if best < 0:
		_dwell_until = t + dwell
		return
	var way := _walk_way(lumi_cell, best)
	if way.is_empty():
		_dwell_until = t + dwell
		return
	_route = way.slice(1)
	_dwell_until = t + dwell


## Lumi's shortest way over land (water stops her; the repaired deck is one edge).
func _walk_way(from: int, to: int) -> Array:
	if from == to:
		return [crew.grid.centers[from]]
	var g := crew.grid
	var dist := {from: 0.0}
	var prev := {}
	var open: Array = [[0.0, from]]
	var deck: bool = Bellford.bridge_fixed()
	var we: int = crew.crossing.west_end
	var ee: int = crew.crossing.east_end
	var cap := g.distance_m(from, to) * 8.0 + 400.0
	while not open.is_empty():
		var bi := 0
		for i: int in open.size():
			if float(open[i][0]) < float(open[bi][0]):
				bi = i
		var cur: Array = open[bi]
		open.remove_at(bi)
		var c: int = cur[1]
		if c == to:
			break
		if float(cur[0]) > float(dist.get(c, INF)) or float(cur[0]) > cap:
			continue
		var nbs: Array = Array(g.neighbors(c))
		if deck and c == we:
			nbs.append(ee)
		elif deck and c == ee:
			nbs.append(we)
		for n: int in nbs:
			if crew.cells.state[n] == 5 and n != to:
				continue
			var nd := float(dist[c]) + g.distance_m(c, n)
			if nd < float(dist.get(n, INF)):
				dist[n] = nd
				prev[n] = c
				open.append([nd, n])
	if not dist.has(to):
		return []
	var out: Array = []
	var c2 := to
	while c2 != from:
		out.push_front(g.centers[c2])
		c2 = prev[c2]
	out.push_front(g.centers[from])
	return out


# --- ledger -----------------------------------------------------------------------------------

func _watch_calls(before: Dictionary) -> void:
	var now: Dictionary = crew.rescue
	if before.is_empty() and not now.is_empty():
		var c := crew.unit_cell(now)
		var at := crew.unit_dir(now)
		var way := _walk_way(lumi_cell, c)
		var walk_m := -1.0
		var far_m := 0.0
		if not way.is_empty():
			walk_m = 0.0
			for i: int in range(1, way.size()):
				walk_m += (way[i - 1] as Vector3).angle_to(way[i]) * crew.grid.radius_m
				far_m = maxf(far_m, (way[i] as Vector3).angle_to(at) * crew.grid.radius_m)
			walk_m += (way[way.size() - 1] as Vector3).angle_to(at) * crew.grid.radius_m
		var idx := crew.units.find(now)
		var cleaners := 0
		for u: Dictionary in crew.units:
			if u.role == "clean":
				cleaners += 1
		_open = {"t": t, "name": str(now.name), "roster": idx, "cleaners": cleaners, "cell": c,
			"ground": crew._shore_ground(c), "straight": crew._focus_dist(at), "walk": walk_m, "far": far_m,
			"east": crew.crossing.east.has(c), "lumi_east": crew.crossing.east.has(lumi_cell), "unit": now}
		if policy == "help":
			_help_at = t + rng.randf_range(3.0, 30.0)
		elif policy == "leave":
			_away_until = t + 300.0
			_route = []
			lumi_pos = crew.grid.centers[crew.hubs[1]]  # off to the next town
			_place_lumi()
	elif not before.is_empty() and now.is_empty():
		var why := "expired"
		var freed := toasts.size() > 0 and toasts[toasts.size() - 1].contains("is free")
		if freed:
			why = "freed"
		elif crew._focus_dist(crew.unit_dir(before)) > 180.0:
			why = "lumi_far"
		elif crew._cleaners_at(int(before.hub)) < 2:
			why = "crew_short"
		elif t < float(_open.get("t", 0.0)) + 239.0:
			why = "other"
		_close(why)
		_resume_watch.append([before, t])


func _close(why: String) -> void:
	_open["end"] = why
	_open["dur"] = t - float(_open["t"])
	_open.erase("unit")
	calls.append(_open)
	_open = {}


func _watch_resume() -> void:
	for i: int in range(_resume_watch.size() - 1, -1, -1):
		var u: Dictionary = _resume_watch[i][0]
		if int(u.job) >= 0 or str(u.mode) == "go":
			resume_wait.append(t - float(_resume_watch[i][1]))
			_resume_watch.remove_at(i)
		elif t - float(_resume_watch[i][1]) > 120.0:
			resume_wait.append(INF)
			_resume_watch.remove_at(i)


func _orphans() -> int:
	var owners := {}
	for u: Dictionary in crew.units:
		owners[str(u.name)] = u
	var n := 0
	for c: int in crew._claimed:
		var who := str(crew._claimed[c])
		if not owners.has(who):
			n += 1
			continue
		var u2: Dictionary = owners[who]
		if int(u2.job) != c and int(u2.get("bale", -1)) < 0 and str(u2.role) != "find":
			n += 1
	return n


func row() -> Dictionary:
	if not _open.is_empty():
		_close("running")
	orphan_claims = _orphans()
	var ends := {}
	var repeats := {}
	var unreachable := 0
	var too_far_way := 0
	var too_slow := 0
	for k: Dictionary in calls:
		ends[k.end] = int(ends.get(k.end, 0)) + 1
		repeats[k.name] = int(repeats.get(k.name, 0)) + 1
		if float(k.walk) < 0.0:
			unreachable += 1
		elif float(k.far) > 180.0:
			too_far_way += 1
		elif float(k.walk) / speed + 30.0 > 240.0:
			too_slow += 1
	var top := 0
	for k2: String in repeats:
		top = maxi(top, int(repeats[k2]))
	var worst_resume := 0.0
	for w: float in resume_wait:
		worst_resume = maxf(worst_resume, w)
	return {"policy": policy, "calls": calls.size(), "ends": ends, "robots_called": repeats.size(), "top_repeat": top,
		"unreachable": unreachable, "way_over_180": too_far_way, "too_slow": too_slow, "stopped_s": stopped_s,
		"cleaned_60": cleaned_60, "cleaned": cleaned_by_crew, "lumi": cleaned_by_lumi, "orphans": orphan_claims,
		"worst_resume": worst_resume, "toasts": toasts.size(), "shore_cells": shore_cells, "dwell": dwell}
