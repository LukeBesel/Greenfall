extends Node
## F149 probe: the walk home after leaving the service road, in the real game on a fresh
## scratch profile. It moves Lumi about; never run it on a player's save.
##   godot --headless --path . res://tools/fable/f149/home.tscn -- --fresh --orbit \
##       --no-intro --no-steam --save-dir=f149 [--f149-out=FILE]
## For points along the road and up to 150 m off it on both sides, toward either end:
##   - what the live WalkRoute.road_turn aims at (or nothing: a straight bearing),
##   - what systems/fable/f149/homeward.gd aims at,
##   - against a dry-route oracle (SpherePath.astar_grid over land),
##   - and which base is nearest on foot against the first yard and the last station.

const WalkRoute := preload("res://systems/glim/glim_route.gd")
const Homeward := preload("res://systems/fable/f149/homeward.gd")
const ALONG := [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9]
const SIDE := [0.0, 20.0, -20.0, 60.0, -60.0, 150.0, -150.0]

var lines: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(text: String) -> void:
	print("[f149] " + text)
	lines.append(text)


func _orbit() -> Node:
	for n: Node in get_tree().root.find_children("*", "SliceOrbit", true, false):
		return n
	return null


func _run() -> void:
	var so: Node = null
	var waited := 0.0
	while true:
		so = _orbit()
		if so != null and so.get("globe") != null and so.get("hub_frame") != null and so.w != null and not bool(so.w.get("building")):
			break
		await get_tree().create_timer(1.0).timeout
		waited += 1.0
		if waited > 600.0:
			_say("no game after 600 s")
			get_tree().quit(1)
			return
	for i: int in 120:
		await get_tree().process_frame
	var globe: OrbitPlanet = so.globe
	var t: SphereTerrain = globe.terrain
	var sm: SiteManager = globe.site_manager
	var grid: SphereGrid = globe.grid
	_say("ready after %.0f s; current_hub %d, nearest site %d, %d sites, Bellford active %s, bridge fixed %s" % [
		waited, GameState.current_hub, sm.nearest, sm.sites.size(), str(Bellford.active()), str(Bellford.bridge_fixed())])
	_say("service road: clear %.1f m, R %.1f, half arc %.1f m" % [t.service_clear_m, t.R, acos(t.service_limit) * t.R])
	var home: Vector3 = (sm.sites[0]["transform"] as Transform3D).origin
	for i: int in sm.sites.size():
		var o: Vector3 = (sm.sites[i]["transform"] as Transform3D).origin
		var c := grid.cell_at(o)
		_say("site %d %s: %.0f m from home in a straight line, cell %d, keys %s" % [i, HubPlan.hub_name(sm.planet_id, i), OrbitUp.ground_dist(home, o), c, str(sm.sites[i].keys()) if i < 2 else ""])
	var normal := t.service_normal
	var entry := t.service_mid.rotated(normal, -acos(t.service_limit))
	var exit := t.service_mid.rotated(normal, acos(t.service_limit))
	_say("road entry is %.0f m from home, road exit is %.0f m from home" % [OrbitUp.ground_dist(home, t.ground(entry)), OrbitUp.ground_dist(home, t.ground(exit))])
	var field: SphereField = globe.field
	var far_pad: Vector3 = (sm.sites[9]["transform"] as Transform3D).origin
	var far_site := 9
	for i: int in sm.sites.size():
		if OrbitUp.ground_dist((sm.sites[i]["transform"] as Transform3D).origin, t.ground(exit)) < OrbitUp.ground_dist(far_pad, t.ground(exit)):
			far_pad = (sm.sites[i]["transform"] as Transform3D).origin
			far_site = i
	_say("the road's far end serves site %d %s" % [far_site, HubPlan.hub_name(sm.planet_id, far_site)])
	var dry := func(c: int) -> bool: return not field.is_water(c)
	var route := WalkRoute.new()
	route.setup(so.w)
	var patch: Node3D = so.w.get("patch")
	var start_pos: Vector3 = patch.global_position
	var half := acos(t.service_limit)
	var bases := {grid.cell_at(home): 0, grid.cell_at(far_pad): far_site}
	var stats := {}
	var rows: Array = []
	var flips: Array = []
	for f: float in ALONG:
		for side: float in SIDE:
			var on := entry.rotated(normal, f * 2.0 * half)
			var dir := (on + normal * (side / t.R)).normalized()
			var at: Vector3 = t.ground(dir)
			if field.is_water(grid.cell_at(at)):
				continue
			patch.global_position = at + dir * 0.3
			var t0 := Time.get_ticks_msec()
			while not globe.streamer.is_near(grid.cell_at(at)) and Time.get_ticks_msec() - t0 < 20000:
				await get_tree().process_frame
			for k: int in 6:
				await get_tree().process_frame
			await get_tree().physics_frame
			route.space = patch.get_world_3d().direct_space_state
			var steps_to := {}
			for way: String in ["out", "home"]:
				var dest: Vector3 = far_pad if way == "out" else home
				var path := SpherePath.astar_grid(grid, grid.cell_at(at), grid.cell_at(dest), dry, 400000)
				if path.size() < 3:
					continue
				steps_to[way] = path.size()
				var oracle_m := 0.0
				for i: int in range(1, path.size()):
					oracle_m += grid.centers[path[i - 1]].angle_to(grid.centers[path[i]]) * t.R
				var where := "on road" if t.on_service_road(at) else "off road"
				for who: String in ["live", "f149", "f149 + live bank step"]:
					var key := "%s, %s, %s" % [way, where, who]
					if not stats.has(key):
						stats[key] = {"n": 0, "guided": 0, "arrived": 0, "wet": 0, "stuck": 0, "ratio": [], "line_wet": 0, "wet_at": []}
					var st: Dictionary = stats[key]
					var first: Vector3 = _aim(route, t, who, at, dest)
					st["n"] += 1
					st["guided"] += int(first != Vector3.ZERO)
					st["line_wet"] += int(_wet(field, grid, t, at, first if first != Vector3.ZERO else dest, 200.0))
					# Follow the guide 10 m at a time, as a player walking where it points.
					var pos := at
					var walked := 0.0
					var result := "stuck"
					for step: int in 600:
						if OrbitUp.ground_dist(pos, dest) < 150.0:
							result = "arrived"
							break
						var aim: Vector3 = _aim(route, t, who, pos, dest)
						if aim == Vector3.ZERO:
							aim = dest
						var up := pos.normalized()
						var go := (aim - pos).slide(up)
						if go.length() < 0.5:
							break
						pos = t.ground((pos + go.normalized() * 10.0).normalized())
						walked += 10.0
						if field.is_water(grid.cell_at(pos)):
							result = "wet"
							(st["wet_at"] as Array).append("%.0f%% %+.0f m" % [f * 100.0, side])
							break
					st[result] += 1
					if result == "arrived":
						(st["ratio"] as Array).append((walked + 150.0) / maxf(oracle_m, 1.0))
			# Which base is home from here?
			var near: Dictionary = Homeward.nearest_base(grid, dry, grid.cell_at(at), bases)
			flips.append([f, side, int(near["base"]), int(near["steps"]), int(steps_to.get("home", -1)), int(steps_to.get("out", -1)), int(near["seen"])])
	patch.global_position = start_pos
	var keys: Array = stats.keys()
	keys.sort()
	_say("direction, start, guide | starts | first aim uses the road | walk arrives | walks into water | gives up | walked / dry-route length: median, worst | first aim's straight line meets water within 200 m | where it got wet")
	for key: String in keys:
		var st: Dictionary = stats[key]
		var e: Array = st["ratio"]
		e.sort()
		_say("%s | %d | %d | %d | %d | %d | %.2f, %.2f | %d | %s" % [key, st["n"], st["guided"], st["arrived"], st["wet"], st["stuck"],
			e[e.size() / 2] if not e.is_empty() else 0.0, e[-1] if not e.is_empty() else 0.0, st["line_wet"], st["wet_at"]])
	# The live home badge's choice of base, asked of the game itself.
	var keep_hub := GameState.current_hub
	var answers: Array = []
	for hub: int in [0, far_site]:
		GameState.current_hub = hub
		var hs: Vector3 = Waypoint.home_site(so)
		answers.append("%.0f m from the first yard" % OrbitUp.ground_dist(hs, home))
	GameState.current_hub = keep_hub
	_say("Waypoint.home_site with the active station set to the first yard, then to site %d: %s" % [far_site, answers])
	# Base choice along the road (on-road samples).
	for row: Array in flips:
		if float(row[1]) == 0.0:
			_say("at %.0f%% of the road: nearest base on foot is site %d (%d tiles); first yard is %d tiles away, the far base %d; search looked at %d tiles" % [
				float(row[0]) * 100.0, row[2], row[3], row[4], row[5], row[6]])
	var worse := 0
	var kept := 0
	for row: Array in flips:
		if int(row[2]) != 0 and int(row[4]) > 0:
			worse += 1
			# After reaching the far base once, with the first yard as last station:
			if Homeward.home_for(int(row[2]), int(row[3]), 0, int(row[4])) == 0:
				kept += 1
	_say("%d of %d samples: the first yard (where the live home badge always points) is not the nearest base on foot; in %d of those the 25%% rule would still keep the first yard as home" % [worse, flips.size(), kept])
	var out := DevHooks.get_s("f149-out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0)


## Angle in degrees, seen from `at`, between the way to `a` and the way to `b`.
func _angle(at: Vector3, a: Vector3, b: Vector3) -> float:
	var up := at.normalized()
	var da := (a - at).slide(up)
	var db := (b - at).slide(up)
	if da.length() < 0.01 or db.length() < 0.01:
		return 0.0
	return rad_to_deg(da.angle_to(db))


## Whether the straight line from `at` toward `to` meets a water tile within `reach` m.
func _wet(field: SphereField, grid: SphereGrid, t: SphereTerrain, at: Vector3, to: Vector3, reach: float) -> bool:
	var a := at.normalized()
	var b := to.normalized()
	var total := a.angle_to(b) * t.R
	var d := 5.0
	while d < minf(reach, total):
		var p := a.slerp(b, d / total)
		if field.is_water(grid.cell_at(p)):
			return true
		d += 5.0
	return false


## The aim each guide gives. The third is how road_aim would sit in WalkRoute.road_turn:
## off the road, the live code passes its aim through Bellford's bank step (pavement, wet
## bends) or the local land search, and so does this.
func _aim(route: WalkRoute, t: SphereTerrain, who: String, at: Vector3, dest: Vector3) -> Vector3:
	if who == "live":
		return route.road_turn(at, dest)
	var aim: Vector3 = Homeward.road_aim(t, at, dest)
	if who == "f149" or aim == Vector3.ZERO or t.on_service_road(at):
		return aim
	return Bellford.inst._bank_target(at, aim) if Bellford.active() else route._turn(at, aim)
