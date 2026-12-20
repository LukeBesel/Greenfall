extends Node
const X021Census = preload("res://tools/opus/x021/census.gd")
## [X021] Robots stranded in saves: census + rescue proof on the real game (boot.tscn, production crew).
## --x021-phase=census   Continue a save: census every robot of the loaded planet, dump the other worlds'
##                       saved crews to --x021-out=/abs/file.json
## --x021-phase=saved    fresh boot of --orbit-planet=X: census the saved records in --x021-in=/abs/file.json
##                       for planet X on that planet's real grid and lakes
## --x021-phase=make     fresh Verdance: hire a real crew (spawn + greet), then put some of it where an
##                       older layout leaves it (islet, east bank with the bridge down, inside a building,
##                       open lake) and save with the production SaveManager
## --x021-phase=read     Continue that save, census, play --x021-play seconds, census again and report work

var so: Node
var w: Node
var crew: SphereCrew
var phase: String = "census"
var out_path: String = ""
var in_path: String = ""
var play_s: float = 120.0
var in_slot: int = -1


func start() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		match kv[0]:
			"--x021-phase": phase = kv[1]
			"--x021-out": out_path = kv[1]
			"--x021-in": in_path = kv[1]
			"--x021-play": play_s = float(kv[1])
			"--x021-slot": in_slot = int(kv[1])
	_run.call_deferred()


func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls) or (n.get_script() != null and (n.get_script() as Script).get_global_name() == cls):
		return n
	for c: Node in n.get_children():
		var r: Node = _find(c, cls)
		if r:
			return r
	return null


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _run() -> void:
	for k: int in 400000:
		await get_tree().process_frame
		if so == null or not is_instance_valid(so):
			so = _find(get_tree().root, "SliceOrbit")
		if so != null and so.get("w") != null:
			w = so.get("w")
			if not bool(w.get("building")) and w.get("patch") != null and so.get("sites") != null and w.get("hud") != null:
				break
	if so == null or w == null:
		print("[x021] FAIL world did not come up")
		get_tree().quit(1)
		return
	await _ticks(60)
	crew = _find(get_tree().root, "SphereCrew") as SphereCrew
	if crew == null:
		print("[x021] FAIL no crew")
		get_tree().quit(1)
		return
	print("[x021] planet=%s robots=%d bridge_fixed=%s crossing=%s" % [crew.planet_id, crew.units.size(), Bellford.bridge_fixed(), crew.crossing != null])
	match phase:
		"census": _census_all()
		"saved": _census_saved()
		"make": await _make()
		"read": await _read()
	get_tree().quit(0)


func _print_census(tag: String, rows: Array) -> void:
	var n_str: int = 0
	for r: Dictionary in rows:
		print("[x021] %s %s" % [tag, JSON.stringify(r)])
		if r["stranded"] or r["inside"]:
			n_str += 1
	print("[x021] %s SUMMARY planet=%s robots=%d stranded_or_inside=%d" % [tag, crew.planet_id, rows.size(), n_str])


func _census_all() -> void:
	_print_census("live", X021Census.live(crew))
	var dump: Dictionary = {"live": crew.planet_id, "worlds": []}
	var ws: Array = CradleMode.worlds()
	for i: int in ws.size():
		var found: Array = []
		_robot_lists(ws[i], "", found)
		(dump["worlds"] as Array).append({"i": i, "planet": str((ws[i] as Dictionary).get("planet", (ws[i] as Dictionary).get("index", ""))), "lists": found})
	found_orbit(dump)
	dump["slots"] = []
	for s: int in 6:
		var path: String = SaveManager.slot_path(s)
		var sd: Dictionary = SaveManager.read_world(path)
		if sd.is_empty():
			continue
		var fs: Array = []
		_robot_lists(sd, "slot%d" % s, fs)
		var pl: String = str(CradleMode.worlds()[s].get("planet", "verdance")) if s < CradleMode.worlds().size() and s > 0 else "verdance"
		var n: int = 0
		for l: Dictionary in fs:
			n += (l["robots"] as Array).size()
		print("[x021] slot %d (%s) planet=%s: %d robot records in %d lists %s" % [s, path.get_file(), pl, n, fs.size(), str(fs.map(func(l: Dictionary) -> String: return l["path"]))])
		(dump["slots"] as Array).append({"slot": s, "planet": pl, "lists": fs, "keys": sd.keys()})
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(dump))
		f.close()
	for wd: Dictionary in dump["worlds"]:
		var n: int = 0
		for l: Dictionary in wd["lists"]:
			n += (l["robots"] as Array).size()
		print("[x021] world %d %s: %d saved robot records in %d lists" % [wd["i"], wd["planet"], n, (wd["lists"] as Array).size()])


func found_orbit(dump: Dictionary) -> void:
	var found: Array = []
	_robot_lists(GameState.orbit, "orbit", found)
	dump["orbit"] = found


## Every Array under a "robots" key whose entries look like crew records (have "dir").
func _robot_lists(v: Variant, path: String, out: Array) -> void:
	if v is Dictionary:
		for k: Variant in v:
			var sub: Variant = v[k]
			if str(k) == "robots" and sub is Dictionary and (sub as Dictionary).get("robots") is Array:
				out.append({"path": path + "/robots", "robots": sub["robots"]})
			elif str(k) == "robots" and sub is Array and not (sub as Array).is_empty() and sub[0] is Dictionary and (sub[0] as Dictionary).has("dir"):
				out.append({"path": path + "/robots", "robots": sub})
			else:
				_robot_lists(sub, path + "/" + str(k), out)
	elif v is Array:
		for i: int in (v as Array).size():
			if v[i] is Dictionary or v[i] is Array:
				_robot_lists(v[i], path + "[%d]" % i, out)


func _census_saved() -> void:
	var dump: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(in_path))
	var rows: Array = []
	for wd: Dictionary in dump["slots"]:
		for l: Dictionary in wd["lists"]:
			if str(wd["planet"]) == crew.planet_id or (in_slot >= 0 and int(wd["slot"]) == in_slot):
				print("[x021] list %s (%d)" % [l["path"], (l["robots"] as Array).size()])
				rows.append_array(X021Census.saved(crew, l["robots"]))
	_print_census("saved", rows)


## --- make / read ---------------------------------------------------------------------------------

func _islet_cell(max_cells: int) -> int:
	var o: Vector3 = crew.grid.centers[crew.hub_cell]
	var seen: Dictionary = {}
	var best: int = -1
	var best_m: float = INF
	for c: int in crew.grid.cells_around(crew.hub_cell, 90):
		if seen.has(c) or crew.cells.state[c] == 5:
			continue
		var comp: Array = [c]
		seen[c] = true
		var i: int = 0
		while i < comp.size() and comp.size() < 20000:
			var cur: int = comp[i]
			i += 1
			for nb: int in crew.grid.neighbors(cur):
				if not seen.has(nb) and crew.cells.state[nb] != 5:
					seen[nb] = true
					comp.append(nb)
		if comp.size() <= max_cells and not (crew.crossing != null and crew.crossing.east.has(c)):
			var m: float = o.angle_to(crew.grid.centers[c]) * crew.surface.radius
			if m < best_m:
				best_m = m
				best = comp[comp.size() / 2]
	print("[x021] islet at %.0f m" % best_m)
	return best


func _lake_cell() -> int:
	var best: int = -1
	var best_ring: int = -1
	for c: int in crew.grid.cells_around(crew.hub_cell, 30):
		if crew.cells.state[c] != 5:
			continue
		var ring: int = 0
		for r: int in range(1, 6):
			var dry := false
			for k: int in crew.grid.cells_around(c, r):
				if crew.cells.state[k] != 5:
					dry = true
					break
			if dry:
				break
			ring = r
		if ring > best_ring:
			best_ring = ring
			best = c
	print("[x021] lake cell %d, %d dry-free rings" % [best, best_ring])
	return best


func _inside_dir() -> Vector3:
	var o: Vector3 = crew.grid.centers[crew.hub_cell]
	var best: Vector3 = Vector3.ZERO
	var bm: float = INF
	for grp: Variant in crew._site_obs.values():
		for ob: Array in grp:
			var m: float = o.angle_to(ob[0]) * crew.surface.radius
			if float(ob[1]) >= 1.5 and m < bm and m > 15.0:
				bm = m
				best = ob[0]
	print("[x021] obstacle groups=%d, inside spot %.0f m from the hub" % [crew._site_obs.size(), bm])
	return best


func _east_cell() -> int:
	if crew.crossing == null:
		return -1
	var best: int = -1
	var bm: float = INF
	for c: Variant in crew.crossing.east:
		if crew.cells.state[int(c)] == 5 or crew.blocked.has(int(c)) or int(c) == crew.crossing.east_end:
			continue
		var m: float = crew.grid.distance_m(int(c), crew.hub_cell)
		if m < bm and m > 60.0:
			bm = m
			best = int(c)
	return best


func _hire(type: String, n: String) -> Dictionary:
	var u: Dictionary = crew.spawn(type, 0, crew.depot_of(crew.hub_cell), crew.hub_cell, n, "")
	crew.greet(u)
	return u


func _put(u: Dictionary, d: Vector3) -> void:
	if u["bot"] != null:
		crew._demote(u)
	var rec: Dictionary = u["rec"]
	rec["dir"] = d
	rec["cell"] = crew.grid.cell_at(d)
	rec["goal"] = Vector3.ZERO
	rec["path"] = []
	u["mode"] = "idle"
	u["job"] = -1


func _make() -> void:
	var kase: String = "stranded"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--x021-case="):
			kase = a.split("=")[1]
	var names: Array = []
	# A normal crew at home.
	_hire("scoopie", "Home-S")
	_hire("haulbug", "Home-H")
	_hire("skimmer", "Home-K")
	if kase == "stranded":
		var isl: int = _islet_cell(60)
		var lake: int = _lake_cell()
		var east: int = _east_cell()
		var inside: Vector3 = _inside_dir()
		print("[x021] fixture islet=%d lake=%d east=%d inside=%s" % [isl, lake, east, str(inside != Vector3.ZERO)])
		if isl >= 0:
			_put(_hire("scoopie", "Islet-S"), crew.grid.centers[isl])
			var h: Dictionary = _hire("haulbug", "Islet-H")
			_put(h, crew.grid.centers[isl])
		if east >= 0:
			_put(_hire("haulbug", "East-H"), crew.grid.centers[east])
			_put(_hire("scoopie", "East-S"), crew.grid.centers[east])
		if inside != Vector3.ZERO:
			_put(_hire("scoopie", "Inside-S"), inside)
		if lake >= 0:
			_put(_hire("scoopie", "Lake-S"), crew.grid.centers[lake])
			_put(_hire("skimmer", "Lake-K"), crew.grid.centers[lake])
	await _ticks(30)
	_print_census("made", X021Census.live(crew))
	SaveManager.save_game(true, false)
	SaveManager.finish_write()
	print("[x021] saved")


func _work(u: Dictionary) -> float:
	var lg: Dictionary = u["log"]
	return float(lg.get("junk", 0.0)) + float(lg.get("hauled", 0.0)) + float(lg.get("bales", 0.0)) + float(lg.get("cells", 0.0))


func _read() -> void:
	var t0: Dictionary = {}
	var d0: Dictionary = {}
	for u: Dictionary in crew.units:
		t0[u["name"]] = _work(u)
		d0[u["name"]] = crew.unit_dir(u)
	var snap: Dictionary = crew.to_dict()
	var lines: PackedStringArray = []
	for r: Dictionary in snap["robots"]:
		lines.append("%s %s hub=%d dir=%.6f,%.6f,%.6f hopper=%.3f carry=%d" % [r["name"], r["type"], int(r["hub"]), r["dir"][0], r["dir"][1], r["dir"][2], float(r["hopper"]), (r["carry"] as Array).size()])
	print("[x021] loaded-state %s" % " | ".join(lines))
	_print_census("loaded", X021Census.live(crew))
	var t_end: float = Time.get_ticks_msec() + 600000
	var played: float = 0.0
	while played < play_s and Time.get_ticks_msec() < t_end:
		await get_tree().physics_frame
		played += get_physics_process_delta_time()
	_print_census("after", X021Census.live(crew))
	for u: Dictionary in crew.units:
		var moved: float = (d0[u["name"]] as Vector3).angle_to(crew.unit_dir(u)) * crew.surface.radius
		print("[x021] work %s %s mode=%s idle=%s moved=%.0fm work+=%.2f log=%s" % [u["name"], u["role"], u["mode"], str(u.get("idle", "")), moved,
			_work(u) - float(t0[u["name"]]), JSON.stringify(u["log"])])
