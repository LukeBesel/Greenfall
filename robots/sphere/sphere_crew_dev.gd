class_name SphereCrewDev
extends RefCounted
## [orbC] Puts the phase C crew into a globe scene (the --orbit slice, scenes/slice_orbit.gd, and the
## phase A prototype --orbit=globe): a SphereCrew on the start hub plus the Command-view picker, and the dev checks.
## Dev flags (with --orbit):
##   --robots=scoopie:3,haulbug:2@1   robots at the start hub (count, optional tier after @);
##                                    prints the [bots] table before --quit-after
##   --orbit-far-crew[=N]             3 Scoopies + 1 Haul Bug at hub site N (default 1, ~1.7 km
##                                    away); prints the far shell's colour there before --quit-after
##   --bot-motion                     with --quit-after: [motion] jitter / building-overlap report,
##                                    [v6crew] plus metres, deg/100m, trip detour and hauler bunching;
##                                    --motion-debug adds a [flip] line per hauler reversal (what was near)
##   --crew-zone-n=K / --crew-zone-log  [v8bot] with --crew-zone: K robots called (0 all); [zone] lines
##   --crew-build=type[,seconds]     [v6crew] builds a robot at the bench after a while and logs its hello
##   --crew-bench=type,type[@S]      [rime-robots] after S s (default 6) lists the workbench's Build rows
##                                    here and builds each type through the fleet (as the Build button),
##                                    printing [bench] lines (offered, built, where, first job)
##   --crew-cam=i[,dist,height[,hold]] [v6crew] a dev camera on robot i (rendered audits of the crew);
##                                    hold: it stays at the first hex the robot plants or waters
##   --crew-tour=PREFIX --crew-tour-start=S --crew-tour-stops="i,time,wait_s[,cam_dist,cam_pitch[,ahead_m,side_m]];..."
##                                    [art6] play-camera frames: Lumi is put ahead_m in front of robot i and
##                                    side_m to its right, looking back at it; the local time is set, PREFIX_<k>.png saved
##   --robot-character=MODEL[:ACT+ACT] robots showing their characters (tools/robot_character_live.gd)
##   --crew-command=S                 [v6crew] opens the Command view after S seconds (as pressing B)
##                                    and prints its card's lines as [cmd] (renders, headless checks)
##   --crew-tend=S[,PREFIX]           every S seconds a [tend] line: hexes planted and watered, their
##                                    levels, what each robot does; with PREFIX also PREFIX_<n>.png.
##                                    Use with --robots=seedling:1,drip:1. --crew-tend-clean=N first
##                                    cleans the N land hexes nearest the start, as a crew would


## The globe's planet id (OrbitPlanet.spec, GlobeSpec.of), Verdance for the phase A scene.
static func planet_of(src: Object) -> String:
	var sp: Variant = src.get("spec")
	return str((sp as Dictionary).get("id", "verdance")) if sp is Dictionary else "verdance"


static func wanted() -> bool:
	return DevHooks.has("robots") or DevHooks.has("orbit-far-crew")


## `src` = the globe (OrbitPlanet in the slice, VerdanceGlobe in the phase A scene): grid, cells,
## field, surface, swarm, streamer, junk_view, sites. `write_cell` (optional) is called for each
## cell the crew works (the survey / planet % bookkeeping). The crew's dev robots come from flags.
static func install(src: Object, parent: Node, lumi: Node3D, cam: SphereCam, write_cell: Callable = Callable()) -> SphereCrew:
	var crew := SphereCrew.new()
	crew.name = "SphereCrew"
	crew.setup(src.grid, src.cells, src.field, src.surface, src.swarm, src.streamer, planet_of(src))
	var start: int = int((src.sites[0] as Dictionary)["cell"])
	crew.hub_cell = start
	crew.depot_cell = start
	if src is OrbitPlanet and Bellford.active() and Bellford.inst.so.globe == src:
		crew.set_banks(src.shore_v, Bellford.inst)
	var dp: Node3D = parent.get("depot") as Node3D if "depot" in parent else null
	if dp != null:  # haulers drive up to the Depot itself, not the hub's centre (the pod stands there)
		var dd: Vector3 = crew.surface.up_at(dp.global_position)
		crew.depot_cell = crew.grid.cell_at(dd)
		crew.depot_points[start] = dd
	for st: Dictionary in src.sites:  # [v6crew] every hub: robots belong to one, haulers unload at its pad
		var hc: int = int(st["cell"])
		crew.hubs.append(hc)
		if hc != start and st.get("transform") is Transform3D:
			var o: Transform3D = st["transform"]
			# A far base's haulers unload at its own scale and bin (FarYard), not on open pad.
			var at: Vector3 = FarYard.DEPOT_AT if PlanetCfg.uses_towns(crew.planet_id) else Vector3(5.0, 0.0, 3.0)
			crew.depot_points[hc] = crew.surface.up_at(o * at)
	crew.junk_view = src.junk_view
	crew.world = parent
	if parent.has_method("add_cube"):
		crew.add_cube_fn = Callable(parent, "add_cube")
	crew.terrain_for_recount = src.get("terrain") as SphereTerrain
	crew.focus = lumi
	parent.add_child(crew)
	if write_cell.is_valid():
		crew.cell_worked.connect(func(c: int) -> void: write_cell.call(c))
	var cmd := SphereCommand.new()
	cmd.name = "SphereCommand"
	cmd.cam = cam
	cmd.surface = src.surface
	cmd.grid = src.grid
	cmd.crew = crew
	cmd.streamer = src.streamer
	if lumi != null and lumi.get("input") is PlayerInput and parent.get("orbit") != null:  # the slice (the phase A toggle needs Lumi's input on)
		cmd.lumi_input = lumi.get("input")
	parent.add_child(cmd)
	var around: PackedInt32Array = (src.grid as SphereGrid).cells_around(start, 2)
	var n: int = 0
	var fleet: Array = []
	for spec: String in DevHooks.get_s("robots", "").split(",", false):
		var tier: int = int(spec.get_slice("@", 1)) if "@" in spec else 0
		var kv: String = spec.get_slice("@", 0)
		for k: int in int(kv.get_slice(":", 1)):
			crew.spawn(kv.get_slice(":", 0), tier, around[(n + 1) % around.size()], start, "Test-%d" % n)
			fleet.append({"type": kv.get_slice(":", 0), "tier": tier})
			n += 1
	if DevHooks.has("bot-motion"):
		var pr := CrewProbe.new()
		pr.name = "CrewProbe"
		pr.crew = crew
		parent.add_child(pr)
	if DevHooks.has("crew-zone"):  # [v6crew] --crew-zone=N: N hexes painted for cleaning by the start hub (renders)
		var zr: PackedInt32Array = (src.grid as SphereGrid).cells_around(start, 4)
		for k: int in mini(int(DevHooks.get_f("crew-zone", 8.0)), zr.size() - 20):
			crew.set_zone_cell("clean", zr[20 + k], true)
		if DevHooks.has("crew-zone-n"):  # [v8bot] --crew-zone-n=K: K robots called to it (0 = all)
			crew.set_zone_count("clean", int(DevHooks.get_f("crew-zone-n", 0.0)))
		if DevHooks.has("crew-zone-log"):  # [v8bot] who the zone called, and where they are, every 2 s
			var zlog: Callable = func() -> void:
				for k2: int in 30:
					await parent.get_tree().create_timer(2.0, false).timeout
					var z: Dictionary = crew.zone_for("clean", start)
					var parts: PackedStringArray = []
					for u: Dictionary in crew.units:
						parts.append("%s %s %s job=%d%s %.0fm" % [u["name"], "CALLED" if crew.is_called(u) else "free", u["mode"], int(u["job"]),
							"(zone)" if z.has(int(u["job"])) else "", crew.zone_dist_m(u, z, false)])
					print("[zone] t=%d %s | %s" % [(k2 + 1) * 2, str(crew.zone_crew("clean", start)), "; ".join(parts)])
			zlog.call_deferred()
	if DevHooks.has("crew-build"):  # [v6crew] --crew-build=type[,seconds]: a robot built at the bench after a while
		var cb: PackedStringArray = DevHooks.get_s("crew-build", "scoopie").split(",")
		var wait: Callable = func() -> void:
			while DevHooks._elapsed < (float(cb[1]) if cb.size() > 1 else 4.0):  # the --shot-delay clock
				await parent.get_tree().process_frame
			var at: Vector3 = parent.get("orbit").call("bench_position") if parent.get("orbit") != null else lumi.global_position
			var bc: int = crew.grid.cell_at(at)
			var nu: Dictionary = crew.spawn(cb[0] if cb[0] != "1" else "scoopie", 0, bc, crew.nearest_hub(crew.grid.centers[bc]), "Newbie")
			crew.greet(nu)
			var from: Vector3 = crew.unit_dir(nu)
			for k: int in 14:
				await parent.get_tree().create_timer(0.5, false).timeout
				print("[crew] built %s t=%.1f mode=%s moved=%.1f m job=%d (%.0f m from the bench) | %s" % [nu["name"], (k + 1) * 0.5, nu["mode"],
					from.angle_to(crew.unit_dir(nu)) * crew.surface.radius, int(nu["job"]),
					crew.grid.distance_m(int(nu["job"]), bc) if int(nu["job"]) >= 0 else -1.0, CrewTalk.look_text(crew, nu)])
		wait.call_deferred()
	if DevHooks.has("robot-character"):
		var live: Node = (load("res://tools/robot_character_live.gd") as GDScript).new()
		live.set("crew", crew)
		parent.add_child(live)
	if DevHooks.has("crew-bench"):  # [rime-robots] --crew-bench=type,type[@seconds]: the workbench's real build
		bench_check(parent, crew, DevHooks.get_s("crew-bench", "scoopie"))
	if DevHooks.has("crew-cam"):  # [v6crew] --crew-cam=i[,dist,height]: a dev camera watching robot i (renders)
		var cc := CrewCam.new()
		cc.crew = crew
		parent.add_child(cc)
	if DevHooks.has("crew-tour"):  # [art6] play-camera frames of Lumi standing by robot i
		crew_tour(parent, lumi, cam, crew)
	if DevHooks.has("crew-command"):  # [v6crew]
		var open_cmd: Callable = func() -> void:
			await DevHooks.wait_wall(DevHooks.get_f("crew-command", 20.0))  # [v7look] wall clock, as --shot-delay
			var ev := InputEventAction.new()
			ev.action = JunoHub.ask("robots")
			ev.pressed = true
			Input.parse_input_event(ev)
			await parent.get_tree().create_timer(1.0, false).timeout
			for l: Dictionary in CommandOverlay.card_lines(cmd):
				print("[cmd] %s" % str(l["text"]))
			print("[cmd] view %s, hints: %s" % [cmd.cam.view if cmd.cam != null else "?", " | ".join(CommandOverlay.hint_lines(cmd))])
		open_cmd.call_deferred()
	if DevHooks.has("crew-tend"):
		_tend_log.call_deferred(parent, crew)
	if DevHooks.has("orbit-far-crew"):
		var si: int = clampi(int(DevHooks.get_f("orbit-far-crew", 0.0)), 0, src.sites.size() - 1)
		if si <= 1:  # a bare flag reads as "1"  # default: the hub nearest the start (~1.6-1.7 km on Verdance)
			var best: float = INF
			for i: int in range(1, src.sites.size()):
				var dm: float = (src.grid as SphereGrid).distance_m(start, int((src.sites[i] as Dictionary)["cell"]))
				if dm < best:
					best = dm
					si = i
		var far: int = int((src.sites[si] as Dictionary)["cell"])
		var far_around: PackedInt32Array = (src.grid as SphereGrid).cells_around(far, 1)
		for k: int in 4:
			crew.spawn("haulbug" if k == 3 else "scoopie", 0, far_around[k + 1], far, "Far-%d" % k)
		_far_check(src, lumi, crew, far)
	return crew


## [rime-robots] --crew-bench: the workbench's Build rows on this planet and a real build of each type.
static func bench_check(parent: Node, crew: SphereCrew, spec: String) -> void:
	var wait_s: float = float(spec.get_slice("@", 1)) if "@" in spec else 6.0
	var types: PackedStringArray = spec.get_slice("@", 0).split(",", false)
	var run: Callable = func() -> void:
		await parent.get_tree().create_timer(wait_s, true, false, true).timeout  # wall clock, runs paused (a CD card)
		var fleet: Fleet = parent.get("fleet") as Fleet
		if fleet == null:
			print("[bench] FAIL no fleet")
			return
		GameState.add_currency("cubes", BigNum.from_float(1e6))
		GameState.add_currency("parts", BigNum.from_float(1e5))
		var offered: PackedStringArray = []
		for r: Dictionary in BenchBots.rows(fleet, Callable()):
			if str(r.get("cat", "")) == "build":
				offered.append("%s(%s)" % [str(r["id"]).trim_prefix("build_"), str(r.get("state", "ok"))])
		print("[bench] planet %s offers: %s" % [PlanetRobots.here(), ", ".join(offered)])
		var at: Vector3 = parent.get("orbit").call("bench_position") if parent.get("orbit") != null else Vector3.ZERO
		for t: String in types:
			var why: String = fleet.build_block_reason(t)
			var r2: Robot = fleet.build(t, at)
			print("[bench] build %s: %s%s" % [t, "built " + r2.robot_name if r2 != null else "REFUSED", "" if why == "" else " (" + why + ")"])
		for k: int in 4:
			await parent.get_tree().create_timer(15.0, true, false, true).timeout
			for u: Dictionary in crew.units:
				if not str(u["name"]).begins_with("Test-") and not str(u["name"]).begins_with("Far-"):
					print("[bench] t+%ds %s %s mode=%s job=%d idle='%s' cells=%d bales=%d hauled=%d body=%s" % [(k + 1) * 15, u["name"], u["type"], u["mode"],
						int(u["job"]), str(u.get("idle", "")), int(u["log"].get("cells", 0)), int(u["log"].get("bales", 0)), int(u["log"].get("hauled", 0)),
						"yes" if u.get("bot") != null else "far"])
	run.call_deferred()


static func _tend_log(parent: Node, crew: SphereCrew) -> void:
	var a := DevHooks.get_s("crew-tend", "10").split(",")
	var n := 0
	if DevHooks.has("crew-tend-clean"):
		await parent.get_tree().create_timer(3.0, false).timeout
		var left := int(DevHooks.get_f("crew-tend-clean", 7.0))
		for c: int in crew.grid.cells_around(crew.hub_cell, 9):
			if left > 0 and crew.cells.is_dirty(c) and crew.cells.state[c] != 5:
				crew.work_cell(c, 0.0)
				left -= 1
	while is_instance_valid(crew) and crew.is_inside_tree():
		await parent.get_tree().create_timer(maxf(float(a[0]), 1.0), false).timeout
		if not is_instance_valid(crew):
			return
		n += 1
		var planted := 0
		var watered := 0
		var by_level := [0, 0, 0, 0, 0, 0]
		for c: int in crew.tending.tended:
			planted += int(crew.tending.steps(c) >= CrewTending.PLANT_STEPS)
			watered += int(crew.tending.steps(c) >= CrewTending.DONE)
			by_level[crew.cells.level[c]] += 1
		var who: PackedStringArray = []
		for u: Dictionary in crew.units:
			who.append("%s %s as %s %s job=%d%s idle='%s'" % [u["name"], u["type"], SphereCrew.task(u), u["mode"], int(u["job"]),
				" near" if u["bot"] != null else " far", u.get("idle", "")])
		print("[tend] t=%.0f live=%s hexes started %d planted %d watered %d levels %s | %s" % [n * float(a[0]), crew.tending.live(),
			crew.tending.tended.size(), planted, watered, by_level, "; ".join(who)])
		var tint := {}  # the ground's own green and level: hexes the robots finished, and the rest
		for c: int in crew.grid.cells_around(crew.hub_cell, 8):
			if CellVerdure.is_land_clean(crew.cells.state[c]) and crew.cells.level[c] > 0 and (crew.tending.garden().soil_count(c) >= 6):
				var kind := "done" if crew.tending.steps(c) >= CrewTending.DONE else ("started" if crew.tending.steps(c) > 0 else "alone")
				var row: Array = tint.get_or_add(kind, [0, 0.0, 0.0])
				tint[kind] = [row[0] + 1, row[1] + crew.cells.green[c] / 255.0, row[2] + crew.cells.level[c]]
		for kind: String in tint:
			print("[tend] %s: %d hexes, green %.2f, level %.2f" % [kind, tint[kind][0], tint[kind][1] / tint[kind][0], tint[kind][2] / tint[kind][0]])
		var near := {"clean": 0, "levels": {}, "soil": 0, "wanted": 0}
		for c: int in crew.grid.cells_around(crew.hub_cell, 8):
			if CellVerdure.is_land_clean(crew.cells.state[c]):
				near["clean"] += 1
				near["levels"][crew.cells.level[c]] = int(near["levels"].get(crew.cells.level[c], 0)) + 1
				near["soil"] += int(bool(crew.tending._soil.get(c, false)))
				near["wanted"] += int(crew.wants("plant", c))
		print("[tend] round the hub: %s; soil of the started hexes %s" % [str(near),
			crew.tending.tended.keys().map(func(c: int) -> String: return "%d:%d" % [c, crew.tending.garden().soil_count(c)])])
		if a.size() > 1:
			DevHooks.save_viewport("%s_%d.png" % [a[1], n])


## Watches the far shell's big hex over a far hub and prints how its colour moved.
static func _far_check(src: Object, lumi: Node3D, crew: SphereCrew, far: int) -> void:
	var st: SphereStreamer = src.streamer
	var g: SphereGrid = src.grid
	var dist: float = (src.surface as SphereSurface).arc_dist(lumi.global_position, g.centers[far] * g.radius_m)
	var hubs_m: PackedStringArray = []
	for s: Dictionary in src.sites:
		hubs_m.append("%.0f" % g.distance_m(int((src.sites[0] as Dictionary)["cell"]), int(s["cell"])))
	print("[bots] hub distances from the start (m): %s; far crew at hub %d" % [", ".join(hubs_m), far])
	# Big hexes of the far shell the far crew works in, with their colour before the work.
	var before: Dictionary = {}
	var px: Callable = func(big: int) -> Color:
		@warning_ignore("integer_division")
		return st.shell._img_a.get_pixel(big % SphereShell.TEX_W, big / SphereShell.TEX_W)
	crew.cell_worked.connect(func(c: int) -> void:
		if st.shell == null or g.distance_m(c, far) > 600.0:
			return
		var big: int = st.shell.owner_of(c)
		if not before.has(big):
			before[big] = px.call(big))
	crew.reporting.connect(func() -> void:
		st.shell.update(1.0, 0.0)
		var drop: float = 0.0
		var greener: float = 0.0
		for big: int in before:
			var c1: Color = px.call(big)
			drop = maxf(drop, (before[big] as Color).r - c1.r)
			greener = maxf(greener, c1.g - (before[big] as Color).g)
		var far_n: int = crew.units.size() - crew.near_count()
		var ok: bool = drop > 0.001 and far_n >= 4
		print("[bots] far crew: hub %d at %.0f m from Lumi, %d far robots, %d far-shell big hexes worked, junk down by up to %.3f, clean up by up to %.3f %s" % [
			far, dist, far_n, before.size(), drop, greener, "PASS" if ok else "FAIL"]))


## [art6] --crew-tour: the play camera behind Lumi, who stands by robot i, at a set hour.
static func crew_tour(w: Node, lumi: Node3D, cam: SphereCam, crew: SphereCrew) -> void:
	var prefix: String = DevHooks.get_s("crew-tour", "screenshots/crew")
	await DevHooks.wait_wall(DevHooks.get_f("crew-tour-start", 105.0))
	var k: int = 0
	for stop: String in DevHooks.get_s("crew-tour-stops", "0,0.5,4").split(";", false):
		var a: PackedStringArray = stop.split(",")
		if crew.units.is_empty() or lumi == null:
			break
		var u: Dictionary = crew.units[clampi(int(a[0]), 0, crew.units.size() - 1)]
		var d: Vector3 = crew.unit_dir(u)
		var b: SphereBot = u.get("bot") as SphereBot
		var fwd: Vector3 = b.heading if b != null else SphereMath.any_perpendicular(d)
		var right: Vector3 = fwd.cross(d).normalized()
		# Lumi stands ahead of the robot and to its right and looks back along its way: the robot is
		# in front of her, to the right of the frame, facing the camera.
		var ahead_m: float = float(a[5]) if a.size() > 5 else 2.2
		var side_m: float = float(a[6]) if a.size() > 6 else 1.6
		var at: Vector3 = crew.surface.ground(d) + fwd * ahead_m + right * side_m
		var ld: Vector3 = crew.surface.up_at(at)
		var north: Vector3 = SphereMath.tangent_dir(-fwd, ld, fwd)
		if lumi.has_method("place_on_sphere"):
			lumi.call("place_on_sphere", crew.surface.ground(ld), north)
		if cam != null:
			if a.size() > 3:
				cam.distance = float(a[3])
			if a.size() > 4:
				cam.pitch = float(a[4])
			cam.reset_frame(north)
			cam.snap()
		var sky: Variant = w.get("sky_director")
		if sky is SkyDirector:
			(sky as SkyDirector).time_of_day = float(a[1])
			(sky as SkyDirector).spin = (sky as SkyDirector).phase_for(float(a[1]), lumi.global_position)
			(sky as SkyDirector).frozen = true
		await DevHooks.wait_wall_for(float(a[2]) if a.size() > 2 else 4.0)
		DevHooks.save_viewport("%s_%d.png" % [prefix, k])
		var b2: SphereBot = u.get("bot") as SphereBot
		print("[crew-tour] stop %d: %s  %s %s, %.1f m from Lumi, bot %s" % [k, stop, u["name"], u["mode"],
			lumi.global_position.distance_to(crew.surface.ground(crew.unit_dir(u))), "near" if b2 != null and b2.visible else "far or hidden"])
		k += 1
	w.get_tree().quit()


## [v6crew] Dev camera for rendered audits: looks at robot `i` from `dist` m away and `height` m up.
class CrewCam extends Camera3D:
	var crew: SphereCrew
	var _i: int = 0
	var _dist: float = 5.0
	var _h: float = 2.2
	var _hold: bool = false
	var _held: Vector3 = Vector3.ZERO

	func _ready() -> void:
		var a: PackedStringArray = DevHooks.get_s("crew-cam", "0").split(",")
		_i = int(a[0])
		_dist = float(a[1]) if a.size() > 1 else 5.0
		_h = float(a[2]) if a.size() > 2 else 2.2
		_hold = a.size() > 3 and a[3] == "hold"
		fov = 60.0
		process_priority = 100

	func _process(_d: float) -> void:
		if crew == null or crew.units.is_empty():
			return
		var u: Dictionary = crew.units[clampi(_i, 0, crew.units.size() - 1)]
		var d: Vector3 = crew.unit_dir(u)
		if _hold and _held == Vector3.ZERO and int(u["job"]) >= 0 and SphereCrew.task(u) in CrewTending.ROLES:
			_held = crew.grid.centers[int(u["job"])]
		if _held != Vector3.ZERO:
			d = _held
		var p: Vector3 = crew.surface.ground(d)
		var side: Vector3 = SphereMath.any_perpendicular(d)
		global_position = p + side * _dist + d * _h
		look_at(p + d * 0.5, d)
		if not current:
			make_current()
