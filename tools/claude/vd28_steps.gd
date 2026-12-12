extends RefCounted
## VD28 (issue #98): three Haul Bugs, each loaded (FORCED: their carry set to known values) 3 rings of
## cells out from the home depot and routed to it (SphereCrew._find_haul: no bales, a load -> the
## depot). Control: Lumi stays in the yard. Trip (--vd28-trip): 4 s in, Lumi takes the rocket hop to
## hub --vd28-hub (default 1, --hop-skip), stays --vd28-away s (default 40) and hops back.
## Logged at each mark (start, leave, landed away, leaving away, back home, +5 s, end): every
## robot's name, near/far, mode, load and site-local position; every sale (crew bale_cashed and the
## Depot's EventBus.cube_cashed) with game time and where Lumi was; the wallet. The end lists each
## robot's hauled count and checks: every load sold exactly once, nothing left on a robot, no
## robot gone or added, the wallet's change = the loads' value at the home trade rate.
## Lines: [vd28] ...

const TAG: String = "[vd28]"

var tree: SceneTree
var so: SliceOrbit
var w: Node
var crew: SphereCrew
var args: Dictionary = {}
var sp: SitePrefab
var inv: Transform3D
var sales: Array = []
var t_game: float = 0.0
var lumi_at: String = "home"
var faults: Array[String] = []


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for k: int in 600:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(4.0).timeout
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Camp.set_bench_ok(true)
	crew = (so.get("crews") as Object).get("crew") as SphereCrew
	sp = so.sites.sm.prefab(0)
	inv = sp.global_transform.affine_inverse()
	var trip: bool = args.has("vd28-trip")
	var hub_to: int = int(args.get("vd28-hub", "1"))
	var away_s: float = float(args.get("vd28-away", "40"))
	crew.bale_cashed.connect(func(v: float) -> void:
		sales.append(["hauler", v, t_game, lumi_at])
		print("%s   t %6.2f sale by a Haul Bug %.2f (Lumi %s)" % [TAG, t_game, v, lumi_at]))
	EventBus.cube_cashed.connect(func(v: BigNum, _p: Vector3) -> void:
		sales.append(["depot", v.to_float(), t_game, lumi_at])
		print("%s   t %6.2f sale at the Depot %.2f (Lumi %s)" % [TAG, t_game, v.to_float(), lumi_at]))
	tree.process_frame.connect(func() -> void: t_game += tree.root.get_process_delta_time())
	# Three loaded Haul Bugs, 3 rings of cells out, the first three land cells by id.
	var dc: int = crew.depot_of(crew.hub_cell)
	var rings: int = int(args.get("vd28-rings", "3"))
	var ring: PackedInt32Array = crew.grid.cells_around(dc, rings)
	var near_ring: PackedInt32Array = crew.grid.cells_around(dc, rings - 1)
	var cand: Array[int] = []
	for c: int in ring:
		if not near_ring.has(c) and crew.cells.state[c] != 5:
			cand.append(c)
	cand.sort()
	var loads: Dictionary = {}
	var expect: float = 0.0
	var k: int = 0
	for c: int in cand:
		if k >= 3:
			break
		var u: Dictionary = crew.spawn("haulbug", 1, c, crew.hub_cell, "VD28-%d" % k)
		var vals: Array = [1000.0 + 100.0 * k, 1010.0 + 100.0 * k]
		u["carry"] = vals.duplicate()
		loads[str(u["name"])] = vals
		expect += float(vals[0]) + float(vals[1])
		var ok: bool = crew._find_haul(u, c)
		print("%s spawned %s at cell %d (%.0f m from the depot cell), load %s, routed to the depot: %s, mode %s" % [TAG, u["name"], c, crew.grid.distance_m(c, dc), str(vals), str(ok), str(u["mode"])])
		k += 1
	var tm: float = Hub.trade_mult()
	print("%s mode %s; loads worth %.2f raw, %.2f at the home trade rate %.3f; robots %d" % [TAG, "TRIP to hub %d for %.0f s" % [hub_to, away_s] if trip else "CONTROL (no trip)", expect, expect * tm, tm, crew.units.size()])
	var w0: float = _wallet()
	t_game = 0.0
	_mark("start")
	await _wait_until(4.0)
	_mark("leave")
	if trip:
		lumi_at = "flying out"
		var ok1: bool = await so.sites.hop_to(hub_to)
		for i: int in 120:
			if not so.sites.hop.flying:
				break
			await tree.create_timer(0.25).timeout
		lumi_at = "away (hub %d)" % hub_to
		_mark("landed away (hop %s)" % ("ok" if ok1 else "REFUSED"))
		await _wait_until(4.0 + away_s)
		_mark("leaving away")
		lumi_at = "flying back"
		var ok2: bool = await so.sites.hop_to(0)
		for i: int in 120:
			if not so.sites.hop.flying:
				break
			await tree.create_timer(0.25).timeout
		lumi_at = "home"
		_mark("back home (hop %s)" % ("ok" if ok2 else "REFUSED"))
		var tb: float = t_game
		await tree.process_frame
		_mark("back home, first frame")
		await _wait_until(tb + 5.0)
		_mark("back home +5 s")
	else:
		await _wait_until(4.0 + away_s)
		_mark("control at the same time as leaving away")
	# Let everything settle: all loads delivered (or 200 s).
	for i: int in 400:
		var busy: bool = false
		for u: Dictionary in crew.units:
			if not (u["carry"] as Array).is_empty():
				busy = true
		if not busy or t_game > 200.0:
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(3.0).timeout
	_mark("end")
	# Checks.
	var dw: float = _wallet() - w0
	var n_hauler: int = sales.filter(func(s: Array) -> bool: return s[0] == "hauler").size()
	var total: float = 0.0
	for s: Array in sales:
		total += float(s[1])
	var names: Array = crew.units.map(func(u: Dictionary) -> String: return str(u["name"]))
	for nm: String in loads:
		if not names.has(nm):
			faults.append("robot %s is gone" % nm)
	if crew.units.size() != loads.size():
		faults.append("robots now %d (started with %d): %s" % [crew.units.size(), loads.size(), str(names)])
	for u: Dictionary in crew.units:
		if not (u["carry"] as Array).is_empty():
			faults.append("%s still holds %s at the end" % [u["name"], str(u["carry"])])
		if loads.has(str(u["name"])) and float(u["log"]["hauled"]) != 2.0:
			faults.append("%s hauled count %.0f (2 bales loaded)" % [u["name"], float(u["log"]["hauled"])])
	if n_hauler != loads.size():
		faults.append("%d hauler sales for %d loads" % [n_hauler, loads.size()])
	if absf(total - expect * tm) > 0.05 or absf(dw - expect * tm) > 0.05:
		faults.append("paid %.2f (wallet %+.2f) for loads worth %.2f" % [total, dw, expect * tm])
	print("%s result: %d sales %s, total %.2f, wallet %+.2f, expected %.2f in %d sales; hauled %s" % [TAG, sales.size(), str(sales.map(func(s: Array) -> String: return "%s %.2f @%.1fs (%s)" % [s[0], s[1], s[2], s[3]])), total, dw, expect * tm, loads.size(),
		str(crew.units.map(func(u: Dictionary) -> String: return "%s %.0f" % [u["name"], float(u["log"]["hauled"])]))])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	print("%s %s" % [TAG, "PASS" if faults.is_empty() else "FAIL"])
	tree.quit(0)


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _wallet() -> float:
	return (GameState.currencies.get("cubes", BigNum.from_float(0.0)) as BigNum).to_float()


func _wait_until(t: float) -> void:
	while t_game < t:
		await tree.process_frame


func _mark(what: String) -> void:
	var lp: Vector3 = inv * (w.get("patch") as Node3D).global_position
	print("%s t %6.2f mark '%s': Lumi at site (%.0f, %.0f), wallet %.2f, sales so far %d" % [TAG, t_game, what, lp.x, lp.z, _wallet(), sales.size()])
	for u: Dictionary in crew.units:
		var p: Vector3 = inv * crew.surface.ground(crew.unit_dir(u))
		print("%s     %s %s %s mode %s load %s at site (%.1f, %.1f) hauled %.0f" % [TAG, u["name"], u["type"], "near" if u["bot"] != null else "far", u["mode"], str(u["carry"]), p.x, p.z, float(u["log"]["hauled"])])
