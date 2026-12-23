extends SceneTree
## Dev, headless: does every robot get along? At each base of the planet a small crew starts in the
## yard, and for ten seconds at a time a robot that has somewhere to go is watched. One that gains less
## than a metre in ten seconds is counted and named, with what stands round it. The crew gives a job up
## after eight seconds without getting nearer and takes another, so the seconds a robot stood with a
## target (less than 0.3 m in 3 s) and the jobs given up are counted too.
##   godot --headless --path . --fixed-fps 30 -s tools/crew_gain.gd -- --fresh --quality=0 --orbit --no-intro \
##     --hop-skip --open-planets --planet-start=rime --orbit-planet=rime [--gain-hubs=0,3] [--gain-seconds=80]
## Prints one [gain] line a base and a sum. No game class names here: a -s script compiles first.

const MODES := ["go", "to_bale", "to_depot", "to_baler", "to_refill"]
const WINDOW_S := 10.0
const LEAST_M := 1.0
var _hooks: Node
var _so: Node
var _crew: Node
var _all := [0, 0, 0, 0.0, 0.0, 0]
var mixed_s := 0.0  # seconds two robots near Lumi stood in one another


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_run()


func _arg(k: String, d: String) -> String:
	return str(_hooks.call("get_s", k, d)) if _hooks.call("has", k) else d


func _find(n: Node, file: String) -> Node:
	if n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with(file):
		return n
	for c: Node in n.get_children():
		var r: Node = _find(c, file)
		if r:
			return r
	return null


func _game(s: float) -> void:
	await create_timer(s, false).timeout


func _run() -> void:
	for k: int in 3:
		await process_frame
	_hooks = root.get_node("DevHooks")
	while _so == null or _so.get("sites") == null or _so.sites.sm == null or _so.w.get("patch") == null or _so.get("crews") == null or _so.crews.get("crew") == null or _so.sites.sm.prefab(0) == null or not _so.sites.sm.prefab(0).is_built:
		await process_frame
		if _so == null:
			_so = _find(root, "/slice_orbit.gd")
	var loader: Object = root.get_node_or_null("Loader")
	while loader and loader.get("active"):
		await process_frame
	_crew = _so.crews.crew
	paused = false
	await _game(3.0)
	var sm: Object = _so.sites.sm
	var hubs: Array = range((sm.sites as Array).size())
	if _hooks.call("has", "gain-hubs"):
		hubs = Array(_arg("gain-hubs", "0").split(",", false)).map(func(s: String) -> int: return int(s))
	for i: int in hubs:
		await _base(sm, i)
	print("[gain] SUM %s: %d of %d ten-second stretches with a target gained under %.0f m; %d robots; stood %.0f of %.0f s under way (%.1f%%), gave up %d, in one another %.1f s" % [sm.planet_id, _all[0], _all[1], LEAST_M, _all[2], _all[4], _all[3], 100.0 * _all[4] / maxf(_all[3], 1.0), _all[5], mixed_s])
	quit(0)
	await create_timer(2.0).timeout
	OS.kill(OS.get_process_id())


## Half the drawn width of a robot, across.
func _half(bot: Object) -> float:
	var v: Node3D = bot.get("visual")
	if v == null:
		return 0.0
	if not v.has_meta("gain_half"):
		var wide := 0.0
		for m: Node in v.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh != null and (m as MeshInstance3D).visible:
				var box: AABB = v.global_transform.affine_inverse() * (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
				if box.size.y < 0.15:
					continue  # a pool of light, a shadow
				wide = maxf(wide, minf(absf(box.position.x), absf(box.end.x)))
		v.set_meta("gain_half", minf(wide, 2.0))
		print("[gain]    drawn half width %.2f m, body %.2f m" % [wide, float(bot.get("body_radius"))])
	return v.get_meta("gain_half")


func _own_kind(planet: String) -> String:
	for t: Dictionary in root.get_node("Economy").robot_cfg["types"]:
		if t.get("planet", "") == planet and t["role"] == "clean":
			return str(t["id"])
	return ""


func _base(sm: Object, i: int) -> void:
	var lumi: Node3D = _so.w.get("patch")
	var pad: Transform3D = sm.pad_xf(i)
	if i != 0:
		lumi.call("place_on_sphere", _so.globe.terrain.ground(pad.origin.normalized()), -pad.basis.z)
	var waited := 0.0
	while sm.prefab(i) == null or not sm.prefab(i).is_built:
		await _game(0.5)
		waited += 0.5
		if waited > 120.0:
			print("[gain] %s %d: the base was never built" % [sm.planet_id, i])
			return
	await _game(3.0)
	for old: Dictionary in (_crew.units as Array).duplicate():
		if old["bot"] != null:
			_crew.call("_drop_job", old)
			(old["bot"] as Node).queue_free()
			_crew.call("_demote", old)
		(_crew.units as Array).erase(old)
	var hub := int(sm.sites[i].cell)
	# A base nobody has opened has no Depot yet: the one its yard will have, not the middle of a cell.
	var bin: Node3D = sm.prefab(i).call("anchor", "depot")
	if i != 0 and bin != null:
		_crew.depot_points[hub] = bin.global_position.normalized()
	var depot: Vector3 = _crew.call("drop_dir", hub)
	var mine: Array = []
	var types: Array = ["scoopie", "haulbug", "scoopie", "haulbug", "multibot", "scoopie"]
	for k: int in int(_arg("gain-extra", "0")):
		types.append(["haulbug", "scoopie", "multibot"][k % 3])
	var own := _own_kind(sm.planet_id)
	if own != "" and own != "dredger":
		types.append_array([own, own])
	for k: int in types.size():
		var side: Vector3 = depot.cross(Vector3.UP if absf(depot.y) < 0.9 else Vector3.RIGHT).normalized().rotated(depot, TAU * k / types.size())
		var at: Vector3 = _crew.call("_free_spot", depot.rotated(side, (38.0 if k % 2 == 1 else 4.0 + 1.5 * (k % 3)) / float(_crew.surface.radius)))
		mine.append(_crew.call("spawn", types[k], 0, _crew.grid.cell_at(at), hub, "Gain-%s-%d" % [types[k], k], "", at))
	var cells: PackedInt32Array = _crew.grid.cells_around(hub, 4)
	for k: int in 10:  # bales out on the land for the haulers
		var c: int = cells[(13 + k * 7) % cells.size()]
		if _crew.cells.state[c] != 5:
			_bale(mine[0], c)
	var bad := 0
	var n := 0
	var who: Dictionary = {}
	var notes: PackedStringArray = []
	var rounds := int(float(_arg("gain-seconds", "80")) / WINDOW_S)
	var r: float = _crew.surface.radius
	var going_s := 0.0
	var stood_s := 0.0
	var trail: Dictionary = {}
	for w: int in rounds:
		var from: Dictionary = {}
		var far: Dictionary = {}
		var going: Dictionary = {}
		for u: Dictionary in mine:
			from[u["name"]] = _crew.call("unit_dir", u)
			far[u["name"]] = 0.0
			going[u["name"]] = true
		var t := 0.0
		while t < WINDOW_S:
			await process_frame
			t += 1.0 / 30.0
			for a: int in mine.size():
				for c: int in range(a + 1, mine.size()):
					var one: Object = mine[a]["bot"]
					var two: Object = mine[c]["bot"]
					if one != null and two != null and (one.dir as Vector3).angle_to(two.dir) * r < (_half(one) + _half(two)) * 0.8 and (one as Node3D).global_position.distance_to((_so.w.get("patch") as Node3D).global_position) < 30.0:
						mixed_s += 1.0 / 30.0
			for u: Dictionary in mine:
				var b: Object = u["bot"]
				if not str(u["mode"]) in MODES or b == null or not b.call("has_goal"):
					going[u["name"]] = false
					trail.erase(u["name"])
				else:
					going_s += 1.0 / 30.0
					var was: Array = trail.get(u["name"], [])
					was.append(b.dir)
					trail[u["name"]] = was
					if was.size() > 90 and (was.pop_front() as Vector3).angle_to(b.dir) * r < 0.3:
						if stood_s == 0.0 or fmod(stood_s, 6.0) < 1.0 / 30.0:
							notes.append(_why(u, sm, i))
						stood_s += 1.0 / 30.0
				far[u["name"]] = maxf(far[u["name"]], (from[u["name"]] as Vector3).angle_to(_crew.call("unit_dir", u)) * r)
		for u: Dictionary in mine:
			if not going[u["name"]]:
				if far[u["name"]] >= LEAST_M:
					n += 1
				continue
			n += 1
			if far[u["name"]] >= LEAST_M:
				continue
			bad += 1
			who[u["name"]] = true
			notes.append(_why(u, sm, i))
	_all[0] += bad
	_all[1] += n
	_all[2] += who.size()
	var gave := 0
	for u: Dictionary in mine:
		gave += int((u["log"] as Dictionary).get("unstuck", 0))
	_all[3] += going_s
	_all[4] += stood_s
	_all[5] += gave
	print("[gain] %s %d %s: %d of %d stretches stuck, %d of %d robots; stood %.0f of %.0f s under way, gave up %d" % [sm.planet_id, i, str(_so.sites.call("site_name", i)), bad, n, who.size(), mine.size(), stood_s, going_s, gave])
	for s: String in notes.slice(0, 6):
		print("[gain]    " + s)


func _bale(u: Dictionary, c: int) -> void:
	var fake: Dictionary = u.duplicate()
	fake["bot"] = null
	fake["rec"] = {"dir": _crew.grid.centers[c], "heading": Vector3.FORWARD, "cell": c}
	fake["log"] = (u["log"] as Dictionary).duplicate()
	fake["hopper"] = 100.0
	fake["carry"] = []
	_crew.call("_drop_bale", fake)


func _why(u: Dictionary, sm: Object, i: int) -> String:
	var b: Object = u["bot"]
	var r: float = _crew.surface.radius
	var wall := INF
	var thick := 0
	for o: Array in _crew.swarm.call("obstacles_near", b.dir, 6.0):
		var d: float = (b.dir as Vector3).angle_to(o[0]) * r - float(o[1])
		wall = minf(wall, d)
		thick += 1 if d < 3.0 else 0
	var bot := INF
	for o: Dictionary in _crew.units:
		if o["bot"] != null and o["bot"] != b:
			bot = minf(bot, (o["bot"].dir as Vector3).angle_to(b.dir) * r)
	var local: Vector3 = (sm.pad_xf(i) as Transform3D).affine_inverse() * (b as Node3D).global_position
	return "%s %s at (%.0f, %.0f), goal %.0f m, %d points, speed %.1f, wall %.1f m (%d near), robot %.1f m" % [u["name"], u["mode"], local.x, local.z,
		b.call("distance_to_goal"), (b.path as Array).size(), b.moving_speed, wall, thick, bot]
