extends RefCounted
## VD38 (issue #98): the feeder's route counter (Stations.route_n / route_count: which bale goes to
## the scale and which to the Recycler) and the sale / recycle counts, through a full belt, the
## feeder refusing bales, and a route change just before Continue.
## Modes (--vd38-mode=):
##   save   FORCED set-up, a steady feed of bales onto the hopper pad: phase 1 every 4th bale to the
##          Recycler (8 admissions; the scale's belt refuses right after each scale bale), phase 2
##          the route button twice (Stations.cycle_route, what the Stations panel calls: 4 -> 2 ->
##          1, all to the Recycler) until the Recycler side is full and the feeder refuses; then the
##          route button once more (1 -> 0, Off) and the game saved at once
##          (SaveManager.save_game). The same process carries on untouched: the UNINTERRUPTED run.
##   load   a new process loads that save (the --orbit Continue path, no --fresh) and carries on
##          with the same feed.
## FORCED (labelled): conveyor + Recycler built free (--stations=all), route "every 4th bale"
## (route_n 4, count 0) at the start, bales made by the probe (values 201..220, metal, fill 0.9,
## volume 12) put on the hopper pad one at a time whenever the pad is empty (as a Haul Bug's drop),
## Lumi kept off the pad. Times are game seconds counted from physics ticks.
## Checks (both runs): every admission follows the route pattern (with route_n N the k-th counted
## bale goes to the Recycler when k % N == 0), a refusal leaves route_count where it was, and
## every bale ends sold or recycled exactly once.
## Lines: [vd38] ...

const TAG: String = "[vd38]"
const N_BALES: int = 20
var SIDE: String = "user://vd38_side.json"  # per --save-dir (set in run)

var tree: SceneTree
var args: Dictionary = {}
var so: SliceOrbit
var w: Node
var st: Stations
var t: float = 0.0
var placed: Array = []  # values put on the pad so far
var seen_line: Dictionary = {}  # value -> dest line it was first seen on
var adm: Array = []  # [t, value, dest, route_n, route_count after]
var refusals: Array = []  # [t, route_count before, after, why]
var sold: Dictionary = {}
var recycled: Dictionary = {}
var faults: Array[String] = []
var done_before: Dictionary = {}  # load: bales sold / recycled before the save
var _last_feed_t: float = 0.0
var _last_pending: int = -1
var _last_count: int = 0
var _last_n: int = 0
var _expect_count: int = 0  # admissions counted since the last route change
var _cashed0: int = 0
var _recyc0: int = 0


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var mode: String = str(args.get("vd38-mode", "save"))
	SIDE = "user://vd38_side_%s.json" % str(args.get("save-dir", "none"))
	print("%s revision %s, mode %s" % [TAG, _rev(), mode])
	for k: int in 600:
		so = _find_so(tree.root)
		if so != null and so.w != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and Stations.of(w) != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	st = Stations.of(w)
	if st == null or st.recycler == null or st.conveyor == null:
		print("%s FAIL no Stations / Recycler / conveyor" % TAG)
		tree.quit(1)
		return
	_hook_sales()
	if mode == "load":
		var side: Variant = JSON.parse_string(FileAccess.get_file_as_string(SIDE))
		placed = ((side as Dictionary).get("placed", []) as Array).map(func(x: Variant) -> int: return int(x)) if side is Dictionary else []
		var here: Dictionary = _places()
		for v: int in placed:
			if not here.has(v):
				done_before[v] = true
		_last_count = st.route_count
		_last_n = st.route_n
		_expect_count = st.route_count
		_snap("FIRST CHECK AFTER LOAD (%d bales placed before the save, %d of them gone before the first check)" % [placed.size(), done_before.size()])
		await _run_for(60.0)
		_snap("END (60 s after the load)")
	else:
		await tree.create_timer(3.0).timeout
		GameState.flags["onboard_brief"] = true
		GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
		var p: Node3D = w.get("patch") as Node3D
		st.route_n = 4
		st.route_count = 0
		st.state()["route_n"] = 4
		_last_n = 4
		print("%s FORCED: stations built free, route '%s'; Lumi at %.1f m from the pad" % [TAG, Stations.route_text(4), p.global_position.distance_to(st.conveyor._g(st.conveyor.hopper_pos()))])
		# Phase 1, every 4th bale: the scale's belt refuses the bale after each scale bale.
		while adm.size() < 8 and t < 60.0:
			await _step()
		_snap("PHASE 1 done (every 4th)")
		# Phase 2: the route button twice (4 -> 2 -> 1, all to the Recycler) until the Recycler side is full.
		st.cycle_route()
		st.cycle_route()
		_expect_count = st.route_count
		print("%s route button pressed twice (cycle_route): now '%s', route_n %d route_count %d" % [TAG, Stations.route_text(st.route_n), st.route_n, st.route_count])
		var t2: float = t
		while t - t2 < 90.0:
			await _step()
			var rl: Variant = st.conveyor.lines.get("recycler")
			if refusals.size() >= 3 and not st.recycler.can_feed() and rl != null and (rl.get("items") as Array).size() >= 1 and _pad_bale() != null and st.conveyor.get("_pending") == null:
				break
		_snap("FULL: before the route change")
		st.cycle_route()
		print("%s route changed (cycle_route): now '%s', route_n %d route_count %d" % [TAG, Stations.route_text(st.route_n), st.route_n, st.route_count])
		_expect_count = st.route_count
		_last_count = st.route_count
		_last_n = st.route_n
		if mode == "save":
			var ok: bool = SaveManager.save_game()
			var path: String = SaveManager.slot_path()
			DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path) + ".vd38")
			var f := FileAccess.open(SIDE, FileAccess.WRITE)
			f.store_string(JSON.stringify({"placed": placed}))
			f.close()
			print("%s saved %s (%s); live stations state: route_n %s route_count %s held %d" % [TAG, str(ok), path, str(st.state().get("route_n")), str(st.state().get("route_count")), (st.state().get("held", []) as Array).size()])
		t = 0.0
		_snap("AT THE SAVE POINT (uninterrupted from here)")
		await _run_for(60.0)
		_snap("END (60 s after the save point)")
		if mode == "save":
			var path2: String = SaveManager.slot_path()
			DirAccess.copy_absolute(ProjectSettings.globalize_path(path2) + ".vd38", ProjectSettings.globalize_path(path2))
	_report()
	tree.quit(0)


func _rev() -> String:
	var out: Array = []
	OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "--short=8", "HEAD"], out)
	return str(out[0]).strip_edges() if not out.is_empty() else "?"


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _dt() -> float:
	return 1.0 / float(Engine.physics_ticks_per_second)


func _hook_sales() -> void:
	_cashed0 = int(GameState.stats.get("cubes_cashed", 0))
	_recyc0 = int(GameState.stats.get("bales_recycled", 0))


func _val(c: JunkCube) -> int:
	return int(round(c.value.to_float()))


func _ours(c: Variant) -> bool:
	return c is JunkCube and is_instance_valid(c) and _val(c) >= 201 and _val(c) <= 200 + N_BALES


func _pad_bale() -> JunkCube:
	for n: Node in tree.get_nodes_in_group("junk_cube"):
		var c: JunkCube = n as JunkCube
		if _ours(c) and not c.carried and not c.claimed and st.conveyor.pad_contains(c.global_position):
			return c
	return null


func _feed() -> void:
	if placed.size() >= N_BALES or _pad_bale() != null or st.conveyor.get("_pending") != null:
		return
	var v: int = 201
	while v in placed:
		v += 1
	var c := JunkCube.create(BigNum.from_float(float(v)), {"fill": 0.9, "volume": 12.0, "dominant": "metal", "colors": [Color(0.55, 0.55, 0.6)]})
	st.add_loose(c, st.conveyor.hopper_pos() + Vector3(0.0, 0.6, 0.0))
	placed.append(v)


## Where every bale of ours is (value -> place), and counts.
func _places() -> Dictionary:
	var out: Dictionary = {}
	for dest: String in st.conveyor.lines:
		for it: Dictionary in st.conveyor.lines[dest].items:
			if _ours(it["cube"]):
				out[_val(it["cube"])] = "belt->" + dest
	var pend: Variant = st.conveyor.get("_pending")
	if _ours(pend):
		out[_val(pend)] = "turntable"
	for c: JunkCube in st.recycler.queue:
		if _ours(c):
			out[_val(c)] = "recycler" + (" working" if c == st.recycler._cur else "")
	for n: Node in tree.get_nodes_in_group("junk_cube"):
		var c2: JunkCube = n as JunkCube
		if _ours(c2) and not out.has(_val(c2)) and not c2.is_queued_for_deletion():
			out[_val(c2)] = "on pad" if st.conveyor.pad_contains(c2.global_position) else ("loose %.1f m from pad" % c2.global_position.distance_to(st.conveyor._g(st.conveyor.hopper_pos())))
	return out


func _step() -> void:
	_feed()
	await tree.physics_frame
	t += _dt()
	# Admissions: a new bale on the turntable (route_count already moved for it).
	var pend: Variant = st.conveyor.get("_pending")
	var pv: int = _val(pend) if _ours(pend) else -1
	if pv > 0 and pv != _last_pending:
		adm.append([t, pv, "?", st.route_n, st.route_count])
	_last_pending = pv
	# Which line each admitted bale went on.
	for dest: String in st.conveyor.lines:
		for it: Dictionary in st.conveyor.lines[dest].items:
			if _ours(it["cube"]) and not seen_line.has(_val(it["cube"])):
				seen_line[_val(it["cube"])] = dest
				for a: Array in adm:
					if int(a[1]) == _val(it["cube"]) and str(a[2]) == "?":
						a[2] = dest
						_check_pattern(a)
	# Refusals: the feeder set its 0.3 s retry with nothing on the turntable.
	var ft: float = float(st.conveyor.get("_feed_t"))
	if ft > _last_feed_t + 0.1 and absf(ft - 0.3) < 0.02 and pend == null:
		refusals.append([t, _last_count, st.route_count])
		if st.route_count != _last_count:
			faults.append("t %.2f: a refusal moved route_count %d -> %d (route_n %d)" % [t, _last_count, st.route_count, st.route_n])
	_last_feed_t = ft
	if st.route_n != _last_n:
		_last_n = st.route_n
	_last_count = st.route_count
	# Sales and recycling of our bales.
	var pl: Dictionary = _places()
	for v: int in placed:
		if not pl.has(v) and not sold.has(v) and not recycled.has(v) and not done_before.has(v):
			var rc: int = int(GameState.stats.get("bales_recycled", 0))
			if rc > _recyc0:
				recycled[v] = t
				_recyc0 = rc
			else:
				sold[v] = t
			print("%s   t %.2f bale %d %s (route_n %d count %d, parts %.1f cubes %.1f)" % [TAG, t, v, "RECYCLED" if recycled.has(v) else "gone (sold at the scale)", st.route_n, st.route_count, _parts(), _cubes()])


func _check_pattern(a: Array) -> void:
	var n: int = int(a[3])
	var k: int = int(a[4])
	var want: String = "depot"
	if n > 0 and k % n == 0:
		want = "recycler"
	print("%s   t %.2f admitted bale %d -> %s (route_n %d, count now %d, pattern says %s)%s" % [TAG, float(a[0]), int(a[1]), str(a[2]), n, k, want, "" if want == str(a[2]) else "  MISMATCH"])
	if want != str(a[2]):
		faults.append("bale %d went to %s, the route pattern (n %d, count %d) says %s" % [int(a[1]), str(a[2]), n, k, want])


func _run_for(secs: float) -> void:
	var end: float = t + secs
	while t < end:
		await _step()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _snap(label: String) -> void:
	var pl: Dictionary = _places()
	var keys: Array = pl.keys()
	keys.sort()
	var where: Array[String] = []
	for v: Variant in keys:
		where.append("%d %s" % [int(v), str(pl[v])])
	print("%s [t %.2f] %s | route '%s' n %d count %d | recycler queue %d/%d | placed %d, admitted %d (recycler %d, depot %d), refusals %d, sold %d, recycled %d | parts %.1f cubes %.1f | %s" % [TAG, t, label,
		Stations.route_text(st.route_n), st.route_n, st.route_count, st.recycler.queue.size(), Recycler.MAX_QUEUE, placed.size(), adm.size(),
		adm.filter(func(a: Array) -> bool: return str(a[2]) == "recycler").size(), adm.filter(func(a: Array) -> bool: return str(a[2]) == "depot").size(),
		refusals.size(), sold.size(), recycled.size(), _parts(), _cubes(), ", ".join(where)])


func _report() -> void:
	var pl: Dictionary = _places()
	var lost: Array = []
	for v: int in placed:
		if pl.has(v) and str(pl[v]).begins_with("loose"):
			lost.append("%d %s" % [v, str(pl[v])])
	print("%s ---- admitted %d, refusals %d (route_count before/after: %s), sold %d %s, recycled %d %s" % [TAG, adm.size(), refusals.size(),
		str(refusals.map(func(r: Array) -> String: return "%d/%d" % [int(r[1]), int(r[2])])), sold.size(), str(sold.keys()), recycled.size(), str(recycled.keys())])
	if not lost.is_empty():
		print("%s off the feeder, lying loose: %s" % [TAG, ", ".join(lost)])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	print("%s %s" % [TAG, "PASS" if faults.is_empty() else "FAIL"])
