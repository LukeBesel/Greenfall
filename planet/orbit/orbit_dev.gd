class_name OrbitDev
extends Node
## [orbB] Phase A's dev checks on the orbit slice (scenes/slice_orbit.gd):
## --orbit-walk[=boost] --orbit-lap-quit  walk a full lap, print "LAP ... PASS"
## --orbit-scoop                         autowalk with the scoop held, log every 10 s
## --orbit-cash [--orbit-cash-quit]      scripted dump + bale-to-depot test, print PASS/FAIL
## Every 5 s (not while lapping) an [orbit-perf] line: frame times, junk, draw calls, streamer.

const LAP_PATH := "res://screenshots/orbit/lap_trail_v2.json"

var so: SliceOrbit
var _lap_on: bool = false
var _lap_start := Vector3.ZERO
var _lap_min: float = INF
var _lap_done: bool = false
var _lap_t: float = 0.0
var _trail: Array = []
var _trail_d: float = 0.0
var _perf: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _perf_n: int = 0
var _scoop_t: float = 0.0


func _ready() -> void:
	if DevHooks.has("hitch"):  # [v5load] long frames in play, with what ran in them (systems/hitch.gd)
		Hitch.start(DevHooks.get_f("hitch", 30.0) if DevHooks.get_f("hitch", 30.0) > 1.0 else 30.0)
		_hitch_from = _lumi().global_position
		# [perf] The watch ticks while the game is paused too (pause menu, photo mode): ticking only
		# in this node's _process counted a whole pause as one frame (2 s "hitches" under a menu).
		var tick := _HitchTick.new()
		tick.process_mode = Node.PROCESS_MODE_ALWAYS
		tick.where = func() -> String: return "at %.0f m from start" % so.globe.grid.great_circle_m(_lumi().global_position, _hitch_from)
		add_child(tick)
	if DevHooks.has("wind-walk"):
		so.w.add_child.call_deferred((load("res://tools/wind_walk.gd") as GDScript).new())
	if DevHooks.has("base-return"):  # how long the game stands still while a base goes up (tools/base_return.gd)
		so.w.add_child.call_deferred((load("res://tools/base_return.gd") as GDScript).new())
	if DevHooks.has("orbit-walk") and not DevHooks.has("orbit-scoop"):
		_lap_on = true
		_lap_start = _lumi().global_position
	if DevHooks.has("orbit-cash"):
		_cash_test.call_deferred()
	if DevHooks.has("bld-watch"):  # [v8bld] building swaps / rebuilds while Lumi walks to the lake (planet/sites/bld_watch.gd)
		var bw := BldWatch.new()
		bw.setup(so)
		add_child(bw)
	if DevHooks.has("orbit-reload"):
		_reload_check.call_deferred()
	if DevHooks.has("orbit-fauna-perf"):
		_fauna_perf.call_deferred()
	if DevHooks.has("orbit-carry"):  # [v1guide] --orbit-carry=N: Lumi holds N fresh bales (carry pose shots)
		_carry.call_deferred()


## [v1guide] Hands Lumi N bales of different fills, as if he pressed and picked them up.
func _carry() -> void:
	await get_tree().create_timer(2.0).timeout
	var lumi: Patch = _lumi()
	var n: int = clampi(int(DevHooks.get_f("orbit-carry", 1.0)), 1, 6)
	for k: int in n:
		var info: Dictionary = Economy.evaluate_cube({"plastic": 6.0 + k, "metal": 2.0, "paper": 1.5}, 10.0)
		var c: JunkCube = JunkCube.create(info["value"], info)
		so.w.call("add_cube", c)
		c.global_position = lumi.global_position + lumi.up() * 3.0
		lumi.pick_up(c)
	print("[orbit] carry: %d bales, top %.2f m over Lumi" % [n, lumi.up().dot(lumi.carried.back().global_position - lumi.global_position) if not lumi.carried.is_empty() else -1.0])


func _lumi() -> Patch:
	return so.w.get("patch")


func _physics_process(delta: float) -> void:
	_lap_tick(delta)
	_scoop_log(delta)


var _hitch_from := Vector3.ZERO
var _ring_t: float = 5.0


func _exit_tree() -> void:
	if Hitch.on:
		print("[hitch] run: " + Hitch.summary())
		print("[hitch] marks, " + Hitch.totals_line())
		Hitch.stop()


func _process(delta: float) -> void:
	if Hitch.on:
		_ring_t -= delta
		if _ring_t <= 0.0:  # the near ring's junk: every live piece of a near cell should be in a buffer
			_ring_t = 10.0
			var g: OrbitPlanet = so.globe
			var alive: int = 0
			var unmade: int = 0
			var near: PackedInt32Array = g.streamer.near_cells()
			for c: int in near:
				if g.field.materialized[c] == 0:
					unmade += 1
				for pid: int in g.field.pieces_in(c):
					alive += 1 if g.field.piece_alive[pid] == 1 else 0
			var shown: Vector2i = g.junk_view.counts()
			print("[hitch] ring: %d near cells (%d not made yet), %d live pieces, %d drawn (near %d far %d)" % [near.size(), unmade, alive, shown.x + shown.y, shown.x, shown.y])
	_fauna_perf_tick(delta)
	_perf[0] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_perf[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_perf[2] = maxf(_perf[2], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_perf[3] += delta
	_perf_n += 1
	if _perf[3] >= 5.0 * Engine.time_scale and (not DevHooks.has("orbit-walk") or DevHooks.has("orbit-scoop")):
		print("[orbit-perf] " + perf_line())


func perf_line() -> String:
	var g: OrbitPlanet = so.globe
	var s: String = "process_ms avg=%.2f max=%.2f physics_ms avg=%.2f junk=%d (near %d far %d) junk_ms=%d mounds=%d landmarks=%d draw_calls=%d prims=%d streamer=%s" % [
		_perf[0] / maxi(_perf_n, 1), _perf[2], _perf[1] / maxi(_perf_n, 1), int(g.stats.get("junk", 0)), g.junk_view.counts().x, g.junk_view.counts().y, int(g.stats.get("junk_ms", 0)),
		g.junk_view.mound_count(), g.junk_view.landmark_count(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), JSON.stringify(g.streamer.stats)]
	_perf = [0.0, 0.0, 0.0, 0.0]
	_perf_n = 0
	return s


func _lap_tick(delta: float) -> void:
	if not _lap_on or _lap_done:
		return
	var lumi: Patch = _lumi()
	var g: OrbitPlanet = so.globe
	_lap_t += delta
	_trail_d += lumi.velocity.length() * delta
	if _trail_d > 20.0:
		_trail_d = 0.0
		var p: Vector3 = lumi.global_position
		_trail.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)])
	if int(_lap_t / 60.0) != int((_lap_t - delta) / 60.0):
		print("[orbit] t=%.0fs walked=%.0fm cell=%d %s" % [_lap_t, lumi.sphere_motor.distance, g.grid.cell_at(lumi.global_position), perf_line()])
	var circ: float = TAU * g.grid.radius_m
	if lumi.sphere_motor.distance > circ * 0.8:
		var dd: float = lumi.global_position.distance_to(_lap_start)
		if dd < _lap_min:
			_lap_min = dd
		elif dd > _lap_min + 15.0:
			_lap_done = true
			_trail.append([_lap_start.x, _lap_start.y, _lap_start.z])
			var ok: bool = _lap_min < 12.0
			print("[orbit] LAP walked=%.0fm around=%.0fm game_time=%.0fs (%.1f min) closest_to_start=%.2fm %s" % [
				lumi.sphere_motor.distance, circ, _lap_t, _lap_t / 60.0, _lap_min, "PASS" if ok else "FAIL"])
			var abs_path: String = ProjectSettings.globalize_path(LAP_PATH)
			DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
			var fa := FileAccess.open(abs_path, FileAccess.WRITE)
			if fa:
				fa.store_string(JSON.stringify({"trail": _trail, "R": g.grid.radius_m, "time_s": _lap_t, "closest": _lap_min}))
			if DevHooks.has("orbit-lap-quit"):
				get_tree().quit(0 if ok else 1)


func _scoop_log(delta: float) -> void:
	if not DevHooks.has("orbit-scoop"):
		return
	var lumi: Patch = _lumi()
	_scoop_t += delta
	if int(_scoop_t / 10.0) != int((_scoop_t - delta) / 10.0):
		print("[orbit] scoop t=%.0fs walked=%.0fm fill=%.2f/%.2f hexes_cleaned=%d cubes=%s junk_drawn=%d time=%.2f day=%.2f" % [
			_scoop_t, lumi.sphere_motor.distance, lumi.compartment.fill, lumi.capacity(),
			int(GameState.stats.get("hexes_cleaned", 0)), Settings.fmt(GameState.get_currency("cubes")), int(so.globe.stats.get("junk", 0)),
			float(so.day.stats.get("local_time", 0.0)), float(so.day.stats.get("daylight", 0.0))])


## The start loop on the planet, headless. Before the Baler: scoop, roll to the bin (the Depot)
## and empty the chest for cubes. With the Baler: press a bale, carry it, cash it.
func _cash_test() -> void:
	var lumi: Patch = _lumi()
	var g: OrbitPlanet = so.globe
	var depot: Depot = so.w.get("depot")
	var c0: float = GameState.get_currency("cubes").to_float()
	for k: int in 12:
		var pid: int = g.field.nearest_alive(lumi.global_position)
		if pid >= 0:
			lumi._take_piece(pid)
	await get_tree().create_timer(1.0).timeout
	var fill: float = lumi.compartment.fill
	lumi.place_on_sphere(depot.global_position + depot.global_basis.y * 0.5, lumi.forward())
	await get_tree().create_timer(1.5).timeout
	var c1: float = GameState.get_currency("cubes").to_float()
	var dumped: bool = c1 > c0 and lumi.compartment.is_empty()
	print("[orbit] cash: dump (no Baler) fill=%.1f cubes %.0f -> %.0f %s" % [fill, c0, c1, "ok" if dumped else "FAIL"])
	GameState.upgrades["baler"] = 1
	var spot: Vector3 = g.terrain.local_to_dir(g.start_cell(), 0.0, 9.0)
	lumi.place_on_sphere(g.terrain.ground(spot), -SphereGrid.frame(spot).z)
	await get_tree().create_timer(0.5).timeout
	for k: int in 12:
		var pid: int = g.field.nearest_alive(lumi.global_position)
		if pid >= 0:
			lumi._take_piece(pid)
	await get_tree().create_timer(1.0).timeout
	lumi.start_cube()
	await get_tree().create_timer(2.4).timeout
	var c: JunkCube = lumi.nearest_loose_cube()
	var alt: float = g.surface.altitude(c.global_position) if c else -99.0
	print("[orbit] cash: bale made=%s alt_above_ground=%.2f" % [str(c != null), alt])
	if c:
		lumi.pick_up(c)
	await get_tree().create_timer(0.6).timeout
	lumi.place_on_sphere(depot.global_position + depot.global_basis.y * 0.5, lumi.forward())
	await get_tree().create_timer(3.0).timeout
	var c2: float = GameState.get_currency("cubes").to_float()
	var ok: bool = dumped and depot.cashed >= 1 and c2 > c1
	print("[orbit] cash: bale cashed=%d cubes %.0f -> %.0f %s" % [depot.cashed, c1, c2, "PASS" if ok else "FAIL"])
	if DevHooks.has("orbit-lap-quit") or DevHooks.has("orbit-cash-quit"):
		get_tree().quit(0 if ok else 1)


## [orbB] Save/load across processes (tools/orbit_reload_check.sh):
## --orbit-reload=write  walks Lumi 35 m off the pad, saves, prints "[reload] wrote ..." and quits;
## --orbit-reload=read   (a new process, no --fresh) prints where the save put Lumi, PASS/FAIL.
func _reload_check() -> void:
	var lumi: Patch = _lumi()
	var g: OrbitPlanet = so.globe
	if DevHooks.get_s("orbit-reload", "read") == "write":
		await get_tree().create_timer(1.0).timeout
		var d: Vector3 = g.terrain.local_to_dir(g.start_cell(), 28.0, -21.0)
		lumi.place_on_sphere(g.terrain.ground(d), -SphereGrid.frame(d).z)
		GameState.add_currency("cubes", BigNum.from_float(321))
		GameState.orbit["rocket_site"] = 3  # [v5play] the rocket's keys ride through a save too
		GameState.orbit["rocket_owned"] = true
		GameState.orbit["hubs_flown"] = [3]
		if so.sites and so.sites.purpose:  # [v6hubs] a woken hub rides through a save: its state, level 2, built
			so.sites.purpose.wake(3, true)
		await get_tree().create_timer(0.5).timeout
		var ok: bool = SaveManager.save_game()
		print("[reload] wrote lumi=%s cubes=%.0f saved=%s" % [str(g.to_dirh(lumi.global_position)), GameState.get_currency("cubes").to_float(), str(ok)])
		get_tree().quit(0 if ok else 1)
		return
	await get_tree().create_timer(1.0).timeout
	var want: Array = (GameState.orbit.get("lumi", {}) as Dictionary).get("at", [])
	var got: Array = g.to_dirh(lumi.global_position)
	var ok2: bool = want.size() == 4 and Vector3(float(want[0]), float(want[1]), float(want[2])).distance_to(Vector3(float(got[0]), float(got[1]), float(got[2]))) * g.grid.radius_m < 0.5
	var flown: Array = GameState.orbit.get("hubs_flown", [])
	var rocket_ok: bool = int(GameState.orbit.get("rocket_site", -1)) == 3 and bool(GameState.orbit.get("rocket_owned", false)) and flown.size() == 1 and int(flown[0]) == 3  # [v5play]
	ok2 = ok2 and rocket_ok
	var sm: SiteManager = g.site_manager  # [v6hubs]
	var hub_ok: bool = HubPlan.entry(sm.planet_id, 3).is_empty() or (HubPlan.woken(3) and sm.built[3] == 1 and sm.levels[3] >= 2)
	if not hub_ok:
		print("[reload] woken hub 3 LOST: woken %s built %d level %d" % [HubPlan.woken(3), sm.built[3], sm.levels[3]])
	ok2 = ok2 and hub_ok
	print("[reload] read lumi=%s saved=%s cubes=%.0f rocket=%s %s" % [str(got), str(want), GameState.get_currency("cubes").to_float(), "kept" if rocket_ok else "LOST", "PASS" if ok2 else "FAIL"])
	get_tree().quit(0 if ok2 else 1)


## [orbB] Dev: Fauna's frame cost on the globe (orbE's perf pass flagged ~3.5 ms). Greens 120 cells
## of the start hub (hex level 4), lets the animals come, then times Fauna's _process for 600
## frames (it is driven from here, process off) and prints avg / max ms and the animal count.
var _fp_n: int = -1
var _fp_sum: float = 0.0
var _fp_max: float = 0.0
var _fp_animals: int = 0


func _fauna_perf() -> void:
	var hf: HubFrame = so.hub_frame
	var g: OrbitPlanet = so.globe
	var hl: HexLevels = so.w.get("hex_levels")
	var n: int = 0
	for c: int in hf.region():
		if g.field.hex_hub[c] == 0 and g.field.hex_water[c] == 0 and n < 120:
			so.crews.work_cell(c, 0.0)
			hl.track(c)
			hl.levels[c] = 4
			n += 1
	var fa: Fauna = hf.node("Fauna") as Fauna
	fa.replan()
	await get_tree().create_timer(3.0).timeout
	fa.set_process(false)
	_fp_n = 0


func _fauna_perf_tick(delta: float) -> void:
	if _fp_n < 0:
		return
	var fa: Fauna = so.hub_frame.node("Fauna") as Fauna
	if fa == null:
		return
	var t0: int = Time.get_ticks_usec()
	fa._process(delta)
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	_fp_sum += ms
	_fp_max = maxf(_fp_max, ms)
	_fp_animals = fa.animals.size()
	_fp_n += 1
	if _fp_n == 600:
		print("[fauna-perf] frames=600 avg=%.3f ms max=%.2f ms animals=%d" % [_fp_sum / 600.0, _fp_max, _fp_animals])
		get_tree().quit()


class _HitchTick:
	extends Node
	var where: Callable

	func _process(_delta: float) -> void:
		Hitch.frame(str(where.call()))
