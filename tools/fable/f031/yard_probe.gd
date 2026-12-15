extends Node
## [f031] In the real start yard: builds the machines one stage at a time with the game's own
## build calls, and at each stage (1) checks every standing machine is in the crew's obstacle
## lists and nothing gone still is, (2) drives real SphereBots of three sizes between the same
## yard spots along the crew's own route (hex A*, pull_path) and along FootprintRoute's, and
## measures the swept clearance of the plan and of the drive itself, tick by tick.
## Prints [f031] lines; --f031-out=FILE writes the numbers as JSON. Exit 1 on a FootprintRoute clip.

const FootprintRoute := preload("res://systems/fable/f031/footprint_route.gd")
const KINDS: Array[String] = ["scoopie", "haulbug", "scrap_cutter"]
const DT: float = 1.0 / 60.0

var world: Node
var crews: Node
var crew: SphereCrew
var _stage: int = -1
var _wait: float = 0.0
var _report: Dictionary = {"stages": []}
var _fail: bool = false
var _pairs: int = 40
var _out: String = ""
var _tight: int = 0
var _trace: bool = false
var _only: int = 99


func _ready() -> void:
	crew = crews.get("crew")
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f031-out="):
			_out = a.trim_prefix("--f031-out=")
		if a == "--f031-trace":
			_trace = true
		if a.begins_with("--f031-stages="):
			_only = int(a.trim_prefix("--f031-stages="))
		if a.begins_with("--f031-pairs="):
			_pairs = int(a.trim_prefix("--f031-pairs="))
	_report["base"] = "codex/planet-one"
	_report["radius_m"] = crew.surface.radius


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_stage += 1
	if _stage >= _only:
		_finish()
		return
	match _stage:
		0:
			_measure("fresh")
		1:
			BotBay.mark_built(BotBay.HOME)
			for id: String in (YardBuilds.cfg().get("builds", {}) as Dictionary):
				YardBuilds.mark_built(id)
				YardBuilds.events.built.emit(id)
			_wait = 4.0
		2:
			_measure("bay_and_yard_builds")
		3:
			GameState.add_currency("cubes", BigNum.from_float(1e9))
			GameState.add_currency("parts", BigNum.from_float(1e6))
			var how: String = "BotFabricator.build"
			if not BotFabricator.build(world):
				how = "state built (build() blocked: %s)" % BotFabricator.block_reason(world)
				BotFabricator.state(BotFabricator.planet_of(world))["built"] = true
			BotFabricator.attach(world)
			print("[f031] fabricator: ", how)
			_wait = 4.0
		4:
			_measure("fabricator")
		5:
			var tel: Telescope = Telescope.of(world)
			var how2: String = "no Telescope node"
			if tel != null:
				how2 = "Telescope.build"
				if not tel.build():
					how2 = "state built + _spawn (build() blocked: %s)" % tel.block_reason()
					tel.state()["built"] = true
					tel.call("_spawn", true)
			print("[f031] telescope: ", how2)
			_wait = 6.0
		6:
			_measure("telescope_real_model")
		_:
			_finish()


func _finish() -> void:
	if _out != "":
		var f := FileAccess.open(_out, FileAccess.WRITE)
		f.store_string(JSON.stringify(_report, "\t"))
		f.close()
	print("[f031] %s" % ("FAIL" if _fail else "PASS"))
	get_tree().quit(1 if _fail else 0)
	set_process(false)


func _all_circles(near: Vector3, range_m: float) -> Array:
	var out: Array = []
	var so: Dictionary = crew.get("_site_obs")
	for k: Variant in so:
		for ob: Array in so[k]:
			if near.angle_to(ob[0]) * crew.surface.radius <= range_m + float(ob[1]):
				out.append(ob)
	return out


func _machines() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for id: String in ["SignalTower", "LockerCabinet", "BotBay", "Telescope", "BotFabricator", "Stations", "Composter"]:
		var n := world.get_node_or_null(id) as Node3D
		if n != null:
			out.append(n)
	return out


func _measure(stage: String) -> void:
	var surface: SphereSurface = crew.surface
	var radius: float = surface.radius
	var hub: Vector3 = crew.grid.centers[crew.hub_cell]
	var circles: Array = _all_circles(hub, 90.0)
	var row: Dictionary = {"stage": stage, "circles_near_yard": circles.size(), "groups": {}}
	var so: Dictionary = crew.get("_site_obs")
	for k: Variant in so:
		row["groups"][str(k)] = (so[k] as Array).size()
	# (1) Standing solids against the crew's lists.
	var sm: SiteManager = crews.get("_sm")
	var prefab: SitePrefab = sm.prefabs[0] as SitePrefab if sm != null and not sm.prefabs.is_empty() else null
	var solids: Array = SphereObstacles.footprints(prefab, surface) if prefab != null else []
	var missing: Array = []
	for m: Node3D in _machines():
		if not m.is_visible_in_tree():
			continue
		var fps: Array = SphereObstacles.footprints(m, surface)
		var lost: int = 0
		for fp: Array in fps:
			if hub.angle_to(fp[0]) * radius > 80.0:
				continue
			solids.append(fp)
			var inside: bool = false
			for ob: Array in circles:
				if (fp[0] as Vector3).angle_to(ob[0]) * radius <= float(ob[1]):
					inside = true
					break
			lost += 0 if inside else 1
		if lost > 0:
			missing.append("%s: %d of %d footprints not in the crew's lists" % [m.name, lost, fps.size()])
	var phantom: int = 0
	for ob: Array in circles:
		if hub.angle_to(ob[0]) * radius <= 45.0 and SphereObstacles.footprint_clearance(ob[0], solids, radius) > float(ob[1]):
			phantom += 1
	var sig: int = 0
	for ob: Array in (so.get("site0", []) as Array):
		sig = hash([sig, (ob[0] as Vector3).snappedf(1e-7), snappedf(float(ob[1]), 1e-4)])
	row["site0_hash"] = sig
	print("[f031] %s: site0 list hash %d" % [stage, sig])
	row["machines_not_obstacles"] = missing
	row["phantom_circles"] = phantom
	print("[f031] %s: %d circles near the yard, groups %s; machines missing from obstacles: %s; circles with no solid under them: %d" % [
		stage, circles.size(), row["groups"], missing if not missing.is_empty() else "none", phantom])
	# (2) Routes and drives.
	var planner := FootprintRoute.new(hub, radius)
	for k: Variant in so:
		planner.set_circles(k, so[k])
	var spots: Array[Vector3] = []
	for ring_m: float in [9.0, 15.0, 22.0, 30.0]:
		for i: int in 10:
			var p: Vector2 = Vector2.from_angle(TAU * (float(i) + ring_m * 0.13) / 10.0) * ring_m
			var d: Vector3 = planner.to_dir(p)
			if planner.clearance(p, 3.0) >= 1.2 and crew.cells.state[crew.grid.cell_at(d)] != 5:
				spots.append(d)
	var pairs: Array = []
	var stride: int = maxi(1, spots.size() * (spots.size() - 1) / 2 / _pairs)
	var n: int = 0
	for i: int in spots.size():
		for j: int in range(i + 1, spots.size()):
			if spots[i].angle_to(spots[j]) * radius >= 12.0:
				if n % stride == 0 and pairs.size() < _pairs:
					pairs.append([spots[i], spots[j]])
				n += 1
	row["pairs"] = pairs.size()
	row["kinds"] = {}
	for kind: String in KINDS:
		var body: float = float(SphereRobotKinds.profile(kind)["body"])
		var stats: Dictionary = {}
		for who: String in ["crew", "footprint"]:
			stats[who] = {"routed": 0, "plan_clip": 0, "plan_through": 0, "drive_clip": 0, "drive_through": 0, "arrived": 0,
				"min_plan_clear_m": 99.0, "min_drive_clear_m": 99.0, "length_m": 0.0, "plan_ms": 0.0, "plan_ms_max": 0.0}
		var line_m: float = 0.0
		_tight = 0
		for pr: Array in pairs:
			var a: Vector3 = pr[0]
			var b: Vector3 = pr[1]
			line_m += a.angle_to(b) * radius
			for who: String in ["crew", "footprint"]:
				var st: Dictionary = stats[who]
				var t0: int = Time.get_ticks_usec()
				var path: Array[Vector3] = _crew_path(a, b) if who == "crew" else _foot_path(planner, a, b, kind)
				var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
				st["plan_ms"] = float(st["plan_ms"]) + ms
				st["plan_ms_max"] = maxf(float(st["plan_ms_max"]), ms)
				if path.is_empty():
					continue
				st["routed"] = int(st["routed"]) + 1
				var pc: float = SphereObstacles.path_clearance(a, path, circles, radius)
				st["min_plan_clear_m"] = minf(float(st["min_plan_clear_m"]), pc)
				st["plan_clip"] = int(st["plan_clip"]) + (1 if pc < body else 0)
				st["plan_through"] = int(st["plan_through"]) + (1 if pc < 0.0 else 0)
				var at: Vector3 = a
				for wp: Vector3 in path:
					st["length_m"] = float(st["length_m"]) + at.angle_to(wp) * radius
					at = wp
				var dr: Dictionary = _drive(kind, a, path, circles)
				st["min_drive_clear_m"] = minf(float(st["min_drive_clear_m"]), float(dr["clear"]))
				st["drive_clip"] = int(st["drive_clip"]) + (1 if float(dr["clear"]) < body else 0)
				st["drive_through"] = int(st["drive_through"]) + (1 if float(dr["clear"]) < 0.0 else 0)
				st["arrived"] = int(st["arrived"]) + (1 if bool(dr["arrived"]) else 0)
		for who: String in ["crew", "footprint"]:
			var st: Dictionary = stats[who]
			print("[f031] %s %s (body %.2f m) %s route: %d/%d routed, plan clips %d (through a footprint %d, least %.2f m), drive clips %d (through %d, least %.2f m), arrived %d, length %.0f m (line %.0f m), plan %.1f ms mean %.1f ms worst" % [
				stage, kind, body, who, st["routed"], pairs.size(), st["plan_clip"], st["plan_through"], st["min_plan_clear_m"],
				st["drive_clip"], st["drive_through"], st["min_drive_clear_m"], st["arrived"], st["length_m"], line_m,
				float(st["plan_ms"]) / maxf(1.0, float(pairs.size())), st["plan_ms_max"]])
		stats["footprint"]["tight"] = _tight
		print("[f031] %s %s footprint routes where only the bare body fits: %d" % [stage, kind, _tight])
		if int(stats["footprint"]["plan_clip"]) > 0 or int(stats["footprint"]["drive_through"]) > 0:
			_fail = true
		row["kinds"][kind] = stats
	(_report["stages"] as Array).append(row)


## The crew's own route as a near robot gets it (SphereCrew._go): hex A*, centres, pull_path.
func _crew_path(a: Vector3, b: Vector3) -> Array[Vector3]:
	var cells: PackedInt32Array = crew.route(crew.grid.cell_at(a), crew.grid.cell_at(b), "haul")
	if cells.is_empty():
		return []
	var dirs: Array[Vector3] = []
	var on: Dictionary = {}
	for i: int in cells.size():
		on[cells[i]] = true
		if i > 0 and i < cells.size() - 1:
			dirs.append(crew.grid.centers[cells[i]])
	dirs.append(b)
	return crew.pull_path(a, dirs, on, "haul")


func _foot_path(planner: FootprintRoute, a: Vector3, b: Vector3, kind: String) -> Array[Vector3]:
	var body: float = float(SphereRobotKinds.profile(kind)["body"])
	var r: Dictionary = planner.drive(a, b, body, maxf(1.5, SphereRobotKinds.speed(kind, 0) * 0.5))
	_tight += 1 if bool(r["ok"]) and bool(r["tight"]) else 0
	return r["path"] if bool(r["ok"]) else ([] as Array[Vector3])


## A real SphereBot of `kind` driven along `path` with the game's steering, 60 steps a second.
## {clear: least swept clearance of its centre to any circle (m), arrived}.
func _drive(kind: String, from: Vector3, path: Array[Vector3], circles: Array) -> Dictionary:
	var surface: SphereSurface = crew.surface
	var sw := SphereSwarm.new(surface)
	sw.obstacles = circles
	var bot := SphereBot.new()
	bot.setup(surface, from, SphereMath.heading_to(from, path[0], Vector3.ZERO))
	SphereRobotKinds.apply(bot, kind, 0)
	sw.add(bot)
	bot.go_via(path)
	var length: float = bot.distance_to_goal()
	var limit: int = int((length / maxf(bot.speed, 0.5) * 3.0 + 12.0) / DT)
	var clear: float = INF
	var prev: Vector3 = bot.dir
	var ticks: int = 0
	while bot.has_goal() and ticks < limit:
		bot.step(DT)
		ticks += 1
		var c1: float = SphereObstacles.swept_clearance(prev, bot.dir, sw.obstacles_near(bot.dir, 4.0), surface.radius)
		if _trace and c1 < bot.body_radius and clear >= bot.body_radius:
			var dev: float = INF
			var at: Vector3 = from
			for wp: Vector3 in path:
				dev = minf(dev, crew.arc_dist_m(at, wp, bot.dir))
				at = wp
			print("[f031-trace] %s first clip at tick %d of ~%d: clear %.2f, %.2f m off the planned line, %.1f m from start, %.1f m to go, speed %.2f, waypoints left %d of %d" % [
				kind, ticks, limit / 3, c1, dev, from.angle_to(bot.dir) * surface.radius, bot.distance_to_goal(), bot.moving_speed, bot.path.size(), path.size()])
		clear = minf(clear, c1)
		prev = bot.dir
	var arrived: bool = not bot.has_goal()
	sw.remove(bot)
	bot.free()
	return {"clear": clear, "arrived": arrived}
