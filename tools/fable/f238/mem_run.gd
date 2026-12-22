extends Node
## [F238] Memory across repeated entries into Verdance.
## An entry is either Continue (the Verdance scene is loaded again from its save) or a round trip
## to the next planet and back (Homeward.travel_to_planet, CradleMode.switch_world). Before each
## exit a world event is started when the game allows one, so events are active in a mix of the
## saves. After each entry, once the world has run for 4 s: resident memory and its high-water
## mark (/proc/self/status), engine static memory, and the engine's object, node, orphan node and
## resource counts, plus the nodes in the tree counted by script for attribution.
##
## Fixture, declared: 6,000 cubes, 300 Parts, Scoopie research, home Bot Bay built, home base at
## level 3, six robots, seven painted cells. docs/fable/F238.md.

var done: bool = false
var out: Dictionary = {}
var w: Node
var sites: OrbitSites
var crew: SphereCrew
var _args: Dictionary = {}
var _budget: Script = load("res://systems/build_budget.gd")


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f238-"):
			_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()


func _handles() -> bool:
	w = get_tree().current_scene
	sites = OrbitSites.of(w)
	var so := w.get("orbit") as SliceOrbit
	if sites == null or sites.sm == null or so == null or so.crews == null or so.crews.crew == null:
		return false
	crew = so.crews.crew
	return true


func _world_up(old_id: int, settle: int = 90) -> void:
	var quiet := 0
	var guard := 0
	while quiet < settle and guard < 200000:
		await get_tree().process_frame
		guard += 1
		var sc: Node = get_tree().current_scene
		if sc == null or sc.get_instance_id() == old_id or _budget.get("current") != null or Loader.active:
			quiet = 0
		else:
			quiet += 1


func _proc(key: String) -> float:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1.0
	for line: String in f.get_as_text().split("\n"):
		if line.begins_with(key + ":"):
			return float(line.get_slice(":", 1).strip_edges().get_slice(" ", 0)) / 1024.0  # MB
	return -1.0


func _count(n: Node, into: Dictionary) -> void:
	var s: Script = n.get_script()
	var key: String = s.resource_path.get_file() if s != null and s.resource_path != "" else n.get_class()
	into[key] = int(into.get(key, 0)) + 1
	for c: Node in n.get_children():
		_count(c, into)


func _orphans() -> Dictionary:
	var by: Dictionary = {}
	if not ClassDB.class_has_method("Node", "get_orphan_node_ids"):
		return by
	for id: int in Node.call("get_orphan_node_ids"):
		var o: Object = instance_from_id(id)
		if o == null:
			continue
		var s: Script = o.get_script()
		var key: String = s.resource_path.get_file() if s != null and s.resource_path != "" else o.get_class()
		by[key] = int(by.get(key, 0)) + 1
	return by


func _measure(label: String) -> Dictionary:
	var tree: Dictionary = {}
	_count(get_tree().root, tree)
	return {"label": label, "rss_mb": _proc("VmRSS"), "peak_mb": _proc("VmHWM"), "static_mb": float(OS.get_static_memory_usage()) / 1048576.0,
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT), "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), "resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"tree_nodes": tree, "orphan_kinds": _orphans(), "event": _event_id(), "robots": crew.robots().size(), "planet": Homeward.current_planet()}


func _events() -> WorldEvents:
	return w.get("events") as WorldEvents


func _event_id() -> String:
	var ev: WorldEvents = _events()
	if ev == null:
		return ""
	var a: Variant = ev.get("active")
	return str((a as Dictionary).get("id", "")) if a is Dictionary else ""


func _continue() -> void:
	SaveManager.save_game()
	SaveManager.finish_write()
	var old_id: int = get_tree().current_scene.get_instance_id()
	SaveManager.load_game()
	GameState.reload_in_memory = true
	CradleMode._change_scene(get_tree())
	await _world_up(old_id)
	_handles()


func _run() -> void:
	if not _handles():
		_end()
		return
	GameState.add_currency("cubes", BigNum.from_float(6000.0))
	GameState.add_currency("parts", BigNum.from_float(300.0))
	Research.grant(str(Research.robot_requirement("scoopie")))
	BotBay.mark_built(BotBay.HOME)
	var home := 0
	for e: Dictionary in HubPlan.entries(sites.sm.planet_id):
		if HubPlan.is_home(sites.sm.planet_id, int(e["site"])):
			home = int(e["site"])
	sites.sm.set_level(home, 3)
	var ring: PackedInt32Array = crew.grid.cells_around(crew.hub_cell, 2)
	for i: int in 6:
		crew.spawn(["scoopie", "haulbug"][i % 2], 0, ring[1 + i])
	var n := 0
	for c: int in crew.grid.cells_around(crew.hub_cell, 3):
		if n < 7 and crew.cells.is_dirty(c):
			crew.set_zone_cell("clean", c, true)
			n += 1
	GameState.stats["hexes_cleaned"] = maxf(float(GameState.stats.get("hexes_cleaned", 0)), 5.0)  # events need a little play behind them
	if Homeward.world_of(1) < 0:
		Homeward.make_planet_world(1)
		CradleMode.save_profile()
	await get_tree().create_timer(4.0).timeout
	var rows: Array = [_measure("first load")]
	var continues: int = int(_args.get("--f238-continues", "10"))
	var trips: int = int(_args.get("--f238-trips", "2"))
	for k: int in continues:
		var ev: WorldEvents = _events()
		var started: bool = ev.start_random() if ev != null and k % 2 == 0 else false
		await get_tree().create_timer(1.0).timeout
		var left_with: String = _event_id()
		await _continue()
		await get_tree().create_timer(4.0).timeout
		var row: Dictionary = _measure("continue %d" % (k + 1))
		row["event_started"] = started
		row["left_with_event"] = left_with
		rows.append(row)
		print("[f238] continue %d: rss %.0f MB, static %.0f MB, objects %d, nodes %d, orphans %d, resources %d, event %s" % [k + 1, row["rss_mb"], row["static_mb"], row["objects"], row["nodes"], row["orphans"], row["resources"], left_with])
	var home_world: int = CradleMode.current_index()
	for k: int in trips:
		var old_id: int = get_tree().current_scene.get_instance_id()
		if not Homeward.travel_to_planet(1, get_tree()):
			break
		await _world_up(old_id)
		await get_tree().create_timer(4.0).timeout
		old_id = get_tree().current_scene.get_instance_id()
		var away_rss: float = _proc("VmRSS")
		if not CradleMode.switch_world(home_world, get_tree()):
			break
		await _world_up(old_id)
		_handles()
		await get_tree().create_timer(4.0).timeout
		var row: Dictionary = _measure("round trip %d" % (k + 1))
		row["away_rss_mb"] = away_rss
		rows.append(row)
		print("[f238] round trip %d: rss %.0f MB (away %.0f), static %.0f MB, objects %d, nodes %d, orphans %d, resources %d" % [k + 1, row["rss_mb"], away_rss, row["static_mb"], row["objects"], row["nodes"], row["orphans"], row["resources"]])
	out["rows"] = rows
	_end()


func _end() -> void:
	print("[f238] done")
	if _args.has("--f238-out"):
		var fa := FileAccess.open(str(_args["--f238-out"]), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(out, "\t"))
	SaveManager.finish_write()
	done = true
