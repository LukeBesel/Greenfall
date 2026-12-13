extends RefCounted
## VD33 (issue #98): save during a Recycler cycle with its three slots taken and a fourth bale on
## the Recycler belt; compare the time left on the working bale, where each bale goes next and the
## Parts total with the same run carried on without a reload.
## Modes (--vd33-mode=):
##   save     FORCED setup, then at half a cycle SaveManager.save_game() (the game's own save), then
##            the same process carries on untouched: the UNINTERRUPTED run (save copied aside so a
##            later autosave cannot replace it, copied back at the end).
##   control  the same as save without the save (does saving itself change the run?).
##   load     a new process loads that save (the --orbit Continue path, no --fresh) and logs the
##            same from the first frame the Stations exist.
## FORCED (labelled): conveyor + Recycler built free (--stations=all), route set to "every 2nd bale
## to the recycler" (route_n 2, route_count 0), four probe-made bales of fixed value / fill / volume
## (metal, fill 0.9, volume 12), three put straight into the Recycler with its own feed() (what the
## belt's _deliver calls), the fourth put on the Recycler belt at 90% of its length (as demo_load does).
## Bales are told apart by value (101..104). Times are game seconds counted from physics ticks.
## Lines: [vd33] ...

const TAG: String = "[vd33]"

var tree: SceneTree
var args: Dictionary = {}
var so: SliceOrbit
var w: Node
var st: Stations
var t: float = 0.0
var last: Dictionary = {}
var events: Array = []


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var mode: String = str(args.get("vd33-mode", "save"))
	print("%s revision %s, mode %s" % [TAG, _rev(), mode])
	if mode == "load":
		await _load_mode()
	else:
		await _fresh_mode(mode)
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


func _tick() -> void:
	await tree.physics_frame
	t += 1.0 / float(Engine.physics_ticks_per_second)


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _fresh_mode(mode: String) -> void:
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
	await tree.create_timer(3.0).timeout
	st = Stations.of(w)
	if st == null or st.recycler == null or st.conveyor == null:
		print("%s FAIL no Stations / Recycler / conveyor (run with --stations=all)" % TAG)
		return
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	st.route_n = 2
	st.route_count = 0
	st.state()["route_n"] = 2
	var rec: Recycler = st.recycler
	var line: Variant = st.conveyor.lines.get("recycler")
	print("%s FORCED: Stations built free, route '%s' (route_n 2, count 0); recycler process_time %.2f s, MAX_QUEUE %d, recycler belt %.2f m, belt speed %.2f m/s" % [TAG,
		Stations.route_text(2), float(st.def("recycler").get("process_time", 3.2)), Recycler.MAX_QUEUE, float(line.get("total")) if line else -1.0, st.conveyor.speed()])
	var made: Array[JunkCube] = []
	for k: int in 4:
		var c := JunkCube.create(BigNum.from_float(101.0 + k), {"fill": 0.9, "volume": 12.0, "dominant": "metal", "colors": [Color(0.55, 0.55, 0.6)]})
		st.add_loose(c, st.conveyor.hopper_pos() + Vector3(-3.0, 1.0 + k, 0.0))
		made.append(c)
	await _tick()
	for k: int in 3:
		rec.feed(made[k])
	var c4: JunkCube = made[3]
	c4.claimed = true
	c4.set_carried(true)
	c4.reparent(st.conveyor, true)
	(line.get("items") as Array).append({"cube": c4, "s": float(line.get("total")) * 0.9})
	print("%s FORCED: bales 101, 102, 103 fed into the Recycler (feed()), 104 on its belt at 90%%; parts %.1f cubes %.1f" % [TAG, _parts(), _cubes()])
	# Half a cycle into the first bale.
	var guard: int = 0
	while (rec._cur == null or rec._t < 1.6) and guard < 2000:
		await _tick()
		_watch()
		guard += 1
	t = 0.0
	_snap("AT SAVE POINT" if mode == "save" else "AT THE SAME POINT (no save)")
	if mode == "save":
		var ok: bool = SaveManager.save_game()
		var path: String = SaveManager.slot_path()
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path) + ".vd33")
		var disk: Dictionary = SaveManager.read_save(path)
		var sst: Dictionary = st.state()
		print("%s saved %s to %s; live stations state after the save gather: route_n %s route_count %s, held %s" % [TAG, str(ok), path, str(sst.get("route_n")), str(sst.get("route_count")),
			str((sst.get("held", []) as Array).map(func(d: Dictionary) -> String: return "%s%s" % [str(d.get("value", d.get("v", "?"))), (" elapsed %.2f" % float(d["recycler_elapsed_s"])) if d.has("recycler_elapsed_s") else ""]))])
	await _follow(45.0)
	_snap("END (45 s after the point)")
	if mode == "save":
		var path2: String = SaveManager.slot_path()
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path2) + ".vd33", ProjectSettings.globalize_path(path2))
		print("%s the save-point copy put back in %s (later autosaves undone)" % [TAG, path2])
	_summary()


func _load_mode() -> void:
	# From the very first frame the Stations exist: their recycler and belts run from then on.
	var guard: int = 0
	while guard < 20000:
		await tree.process_frame
		guard += 1
		var s0: Node = tree.get_first_node_in_group("stations")
		if s0 != null:
			st = s0 as Stations
			break
	if st == null:
		print("%s FAIL no Stations after load" % TAG)
		return
	t = 0.0
	_snap("FIRST FRAME WITH STATIONS AFTER LOAD")
	await _follow(45.0)
	_snap("END (45 s after the Stations came up)")
	so = _find_so(tree.root)
	print("%s world building at end: %s" % [TAG, str(so.w.get("building")) if so and so.w else "?"])
	_summary()


## Where bale V is now: recycler cur (time left) / recycler queue / belt LINE s / turntable / loose / gone.
func _where(v: float) -> String:
	var rec: Recycler = st.recycler if st else null
	if rec:
		if rec._cur != null and is_instance_valid(rec._cur) and absf(rec._cur.value.to_float() - v) < 0.01:
			return "recycler WORKING"
		for c: JunkCube in rec.queue:
			if is_instance_valid(c) and absf(c.value.to_float() - v) < 0.01:
				return "recycler QUEUE%s" % (" (arriving)" if c.has_meta("arriving") else "")
	if st and st.conveyor:
		for dest: String in st.conveyor.lines:
			for it: Dictionary in st.conveyor.lines[dest].items:
				var c2: JunkCube = it["cube"]
				if is_instance_valid(c2) and absf(c2.value.to_float() - v) < 0.01:
					return "belt->%s" % dest
		var pend: Variant = st.conveyor.get("_pending")
		if pend is JunkCube and is_instance_valid(pend) and absf((pend as JunkCube).value.to_float() - v) < 0.01:
			return "turntable"
	for n: Node in tree.get_nodes_in_group("junk_cube"):
		var c3: JunkCube = n as JunkCube
		if c3 and is_instance_valid(c3) and not c3.is_queued_for_deletion() and absf(c3.value.to_float() - v) < 0.01:
			var hp: Vector3 = st.conveyor._g(st.conveyor.hopper_pos()) if st and st.conveyor else Vector3.ZERO
			return "loose%s %.1f m from the hopper pad%s" % [" ON HOPPER PAD" if st and st.conveyor and st.conveyor.pad_contains(c3.global_position) else "", c3.global_position.distance_to(hp), " (frozen)" if c3.freeze else ""]
	return "gone"


func _snap(label: String) -> void:
	var rec: Recycler = st.recycler if st else null
	var where: Array[String] = []
	for k: int in 4:
		where.append("%d: %s" % [101 + k, _where(101.0 + k)])
	var left: String = "-"
	if rec and rec._cur != null and is_instance_valid(rec._cur):
		left = "%.2f s left on %.0f (t %.2f of %.2f)" % [rec._dur - rec._t, rec._cur.value.to_float(), rec._t, rec._dur]
	var peek: String = "-"
	if st:
		var nn: int = st.route_count + 1
		peek = "recycler" if st.recycler != null and st.route_n > 0 and nn % st.route_n == 0 else "depot"
	print("%s [t %.2f] %s | working: %s | queue %d | route_n %d route_count %d -> next feeder bale to %s | %s | parts %.1f cubes %.1f recycled %d cashed %d" % [TAG, t, label, left,
		rec.queue.size() if rec else -1, st.route_n if st else -1, st.route_count if st else -1, peek, ", ".join(where), _parts(), _cubes(),
		int(GameState.stats.get("bales_recycled", 0)), int(GameState.stats.get("cubes_cashed", 0))])


func _watch() -> void:
	for k: int in 4:
		var v: float = 101.0 + k
		var now: String = _where(v)
		var was: String = str(last.get(v, ""))
		var rx := RegEx.create_from_string("[0-9.]+ m from")
		if rx.sub(now, "", true) != rx.sub(was, "", true):
			last[v] = now
			if was != "":
				events.append([t, int(v), now, _parts(), _cubes()])
				print("%s   t %.2f  bale %d: %s -> %s  (parts %.1f, cubes %.1f, route_count %d, recycled %d, cashed %d)" % [TAG, t, int(v), was, now, _parts(), _cubes(), st.route_count, int(GameState.stats.get("bales_recycled", 0)), int(GameState.stats.get("cubes_cashed", 0))])


func _follow(secs: float) -> void:
	var p0: float = _parts()
	var c0: float = _cubes()
	var end: float = t + secs
	while t < end:
		await _tick()
		_watch()
	print("%s over %.0f s: parts %+.1f, cubes %+.1f" % [TAG, secs, _parts() - p0, _cubes() - c0])


func _summary() -> void:
	var gone: Array = events.filter(func(e: Array) -> bool: return str(e[2]) == "gone")
	print("%s bales finished [t, value]: %s" % [TAG, str(gone.map(func(e: Array) -> String: return "%.2f:%d" % [float(e[0]), int(e[1])]))])
