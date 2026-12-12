extends RefCounted
## [water] Dev only: --sea-view[=back_m] puts Lumi on the shore of the sea (the biggest water body)
## nearest Garden Row (the plan's order-2 base, site 9 on Verdance), back_m (default 4) from the
## water's edge, facing out to sea, so the ocean can be judged from the play camera.
##   --sea-view-high[=H]   a free camera out over the sea, H m (default 70) up and 2.2 H out, looking back
##                         at the coast and the base (the town on its shore)
##   --sea-view-out[=H]    a free camera H m (default 35) up over the beach behind Lumi, looking out to sea
##   --sea-view-site=N     another site's shore (default: the order-2 base)
##   --sea-clean           every water cell within 600 m of that shore cleaned (junk 0, floating junk
##                         swept): the clean look
##   --sea-view-time=T     local time at the shore (0.5 noon, ~0.74 dusk), clock frozen
##   --sea-view-tour=PREFIX  (rendered) from wall second --sea-view-tour-at (150) saves PREFIX<view>.png for
##                         shore/coast/out x murky/clean x day/dusk in one load, then quits (before/after sets)
## With --no-hud the HUD's canvas layers are hidden too (the site card stays up otherwise).
## Dispatched from planet/sites/orbit_sites.gd next to --lake-view (SphereWater.dev_view). Not a
## class_name on purpose: loaded by path, so a run needs no re-import.

const BIG_CELLS: int = 6000  # a flood fill that reaches this many cells is the sea, not a lake
const SEARCH_M: float = 900.0  # how far from the base to look for the shore
const CLEAN_M: float = 600.0


static func run(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var patch: Patch = null
	for k: int in 600:  # until Lumi is placed (the scene builds over many frames)
		await tree.process_frame
		patch = so.w.get("patch") as Patch
		if patch and patch.is_inside_tree() and patch.global_position.length() > 1.0:
			break
	await tree.create_timer(2.0).timeout
	var g: OrbitPlanet = so.globe
	if patch == null:
		print("[sea-view] no Lumi")
		return
	var site: Dictionary = _site(g, int(DevHooks.get_f("sea-view-site", float(_order2_site()))))
	if site.is_empty():
		print("[sea-view] no such site")
		return
	var base_pos: Vector3 = (site["transform"] as Transform3D).origin
	var sd: Vector3 = base_pos.normalized()
	var R: float = g.terrain.R
	# The sea: water cells near the base whose body is big (a bounded flood fill per body).
	var near: PackedInt32Array = g.grid.cells_within(sd, SEARCH_M)
	var big: Dictionary = {}  # cell -> true, water cells of a big body
	var seen: Dictionary = {}
	for c: int in near:
		if g.cells.state[c] != 5 or seen.has(c):
			continue
		var body: Array[int] = [c]
		seen[c] = true
		var head: int = 0
		while head < body.size() and body.size() < BIG_CELLS:
			for j: int in g.grid.neighbors(body[head]):
				if not seen.has(j) and g.cells.state[j] == 5:
					seen[j] = true
					body.append(j)
			head += 1
		if body.size() >= BIG_CELLS:
			for b: int in body:
				big[b] = true
	# The sea's edge nearest the base: an open-water cell (4+ wet neighbours) next to plain land.
	var best: int = -1
	var best_land: int = -1
	var bd: float = INF
	for c: int in near:
		if not big.has(c):
			continue
		var wet_n: int = 0
		for o: int in g.grid.neighbors(c):
			wet_n += 1 if g.cells.state[o] == 5 else 0
		if wet_n < 4:
			continue
		for o2: int in g.grid.neighbors(c):
			if g.cells.state[o2] == 5 or g.cells.has_flag(o2, SphereCells.F_SITE):
				continue
			var d: float = g.grid.centers[o2].angle_to(sd)
			if d < bd:
				bd = d
				best = c
				best_land = o2
	if best < 0:
		print("[sea-view] no sea within %.0f m of the base (%d big-body cells)" % [SEARCH_M, big.size()])
		return
	var lc: Vector3 = g.grid.centers[best_land].normalized()
	var up: Vector3 = lc
	# Out to sea: toward the middle of the sea cells within 150 m (one cell pair can point along a
	# ragged coast).
	var acc := Vector3.ZERO
	for c2: int in g.grid.cells_within(lc, 150.0):
		if big.has(c2):
			acc += g.grid.centers[c2].normalized() - lc
	if acc.length() < 1e-6:
		acc = g.grid.centers[best].normalized() - lc
	var to_w: Vector3 = (acc - up * acc.dot(up)).normalized()
	if DevHooks.has("sea-clean"):  # the clean look: the sea round this shore without junk
		_clean(g, lc)
	var at: Vector3 = g.terrain.ground((lc * R - to_w * DevHooks.get_f("sea-view", 4.0)).normalized())
	patch.place_on_sphere(at, to_w)
	so.cam.reset_frame(to_w)
	so.cam.snap()
	var home: Vector3 = g.grid.centers[g.start_cell()].normalized()
	# --orbit-time sets the start's local time; here it is later by this much (the planet turns).
	var dt: float = wrapf((atan2(home.x, home.z) - atan2(lc.x, lc.z)) / TAU, -0.5, 0.5)
	print("[sea-view] Lumi on the sea shore (cell %d), %.0f m from site %d's middle, %.0f m from the start; the clock here runs %+.3f day from the start's" % [best, bd * R, int(site["index"]), lc.angle_to(home) * R, dt])
	var sky: SkyDirector = so.w.get("sky_director") as SkyDirector
	if sky and (DevHooks.has("sea-view-time") or DevHooks.has("sea-view-tour")):
		_set_time(sky, DevHooks.get_f("sea-view-time", 0.42))
	var tour: bool = DevHooks.has("sea-view-tour")
	# Free cameras (the streamer's near ring stays round Lumi, as in play).
	var coast: Camera3D = null
	if DevHooks.has("sea-view-high") or tour:  # out over the sea, the coast and the town behind it
		var hh: float = DevHooks.get_f("sea-view-high", 70.0)
		var eye: Vector3 = g.terrain.ground(lc) + lc * hh + to_w * hh * 2.2
		coast = _cam(so, eye, g.terrain.ground(sd) + sd * 8.0, lc)
		coast.current = DevHooks.has("sea-view-high")
	var out_c: Camera3D = null
	if DevHooks.has("sea-view-out") or tour:  # up over the beach: the waterline, the shallows and the open sea
		var ho: float = DevHooks.get_f("sea-view-out", 35.0)
		out_c = _cam(so, at + up * ho - to_w * ho * 0.6, at + to_w * ho * 2.2, up)
		out_c.current = DevHooks.has("sea-view-out")
	if tour:
		await _tour(so, g, lc, sky, coast, out_c)
		return
	for k2: int in 60:  # until a single shot is taken: the HUD stays hidden, the local time is logged
		await DevHooks.wait_wall_for(5.0)
		if DevHooks.has("no-hud") and (Time.get_ticks_msec() / 1000.0) > 120.0:  # after the loader
			_hide_hud(tree)
		if k2 % 4 == 3:
			print("[sea-view] local time %.3f" % (sky.time_of_day if sky else so.day.local_time(patch.global_position)))


## Eight frames from one load: shore, coast and out views, murky by day and dusk, then cleaned.
static func _tour(so: SliceOrbit, g: OrbitPlanet, lc: Vector3, sky: SkyDirector, coast: Camera3D, out_c: Camera3D) -> void:
	var prefix: String = DevHooks.get_s("sea-view-tour", "screenshots/sea_")
	var day_t: float = DevHooks.get_f("sea-view-time", 0.42)
	var dusk_t: float = DevHooks.get_f("sea-view-dusk", 0.74)
	await DevHooks.wait_wall(DevHooks.get_f("sea-view-tour-at", 150.0))
	var cams: Dictionary = {"shore": so.cam.camera, "coast": coast, "out": out_c}
	var plan: Array = [  # [view, clean, local time]
		["shore", false, day_t], ["coast", false, day_t], ["out", false, day_t], ["shore", false, dusk_t],
		["shore", true, day_t], ["coast", true, day_t], ["out", true, day_t], ["shore", true, dusk_t]]
	var cleaned: bool = false
	for v: Array in plan:
		if bool(v[1]) and not cleaned:
			_clean(g, lc)
			cleaned = true
		if sky:
			_set_time(sky, float(v[2]))
		(cams[v[0]] as Camera3D).current = true
		if DevHooks.has("no-hud"):
			_hide_hud(so.w.get_tree())
		await DevHooks.wait_wall_for(8.0)  # lights, sky uniforms (0.2 s ticks) and tints settle
		var nm: String = "%s_%s_%s" % [v[0], "clean" if bool(v[1]) else "murky", "dusk" if float(v[2]) == dusk_t else "day"]
		DevHooks.save_viewport(prefix + nm + ".png")
		print("[sea-view] %s: local time %.3f" % [nm, sky.time_of_day if sky else -1.0])
	so.w.get_tree().quit()


static func _cam(so: SliceOrbit, eye: Vector3, target: Vector3, up: Vector3) -> Camera3D:
	var c := Camera3D.new()
	c.name = "SeaViewCam"
	c.far = 6000.0
	so.w.add_child(c)
	c.look_at_from_position(eye, target, up)
	return c


## --no-hud leaves the site card up: hide every canvas layer (dev renders only).
static func _hide_hud(tree: SceneTree) -> void:
	for n: Node in tree.root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false


## Local time t at Lumi's spot, clock held (renders compare like with like).
static func _set_time(sky: SkyDirector, t: float) -> void:
	sky.time_of_day = t
	sky.frozen = true


## Every water cell within CLEAN_M of the shore without junk (dev: the clean look).
static func _clean(g: OrbitPlanet, lc: Vector3) -> void:
	var n_clean: int = 0
	for c0: int in g.grid.cells_within(lc, CLEAN_M):
		if g.cells.state[c0] == 5:
			g.cells.set_junk(c0, 0.0)
			if g.field:
				g.field.sweep_cell(c0)  # the floating pieces too
			n_clean += 1
	g.cells.flush()
	print("[sea-view] cleaned %d water cells" % n_clean)


## The site whose plan entry has order 2 (Garden Row on Verdance); 9 if there is no plan.
static func _order2_site() -> int:
	for e: Dictionary in HubPlan.entries("verdance"):
		if int(e.get("order", 0)) == 2:
			return int(e.get("site", 9))
	return 9


static func _site(g: OrbitPlanet, i: int) -> Dictionary:
	for s: Dictionary in g.sites:
		if int(s.get("index", -1)) == i:
			return s
	return {}
