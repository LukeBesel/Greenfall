class_name LightTour
extends RefCounted
## [light] Dev: --light-tour=DIR (a rendered orbit run). The light track's fixed play-camera views,
## each at dawn, noon, dusk and night, from one load: DIR/<view>_<time>.png.
##   --light-tour-views=yard,street,lake,land,lumi,map,bench   (default: all of these)
##       "here" keeps Lumi where he is (a far base: add --orbit-hop=N --hop-skip and a later start).
##   --light-tour-times=dawn,noon,dusk,night   (or name:local_time, e.g. late:0.8). The four names are
##       found from the sun at that place (a far base at another latitude has its dusk at another
##       local time): dawn and dusk = the primary 6 degrees up, noon = highest, night = lowest.
##   --light-tour-clean-sky   the sky of a fully cleaned planet (haze gone, full clarity)
##   --light-tour-start=S   wall seconds before the first view (default 105: the globe has to build)
##   --light-tour-wait=S    wall seconds at each new time (default 5; a new place waits three times that)
##   "stages": the open land at hex level 1, 2, 3, 4, 5 in turn (stage<L>_<time>.png;
##       "land_low" is the same spot from Lumi's height): start it with LIFE=6,1,162,-162 (tools/light_tour.sh), levels only rise.
##   "base<N>" (e.g. base9): [regions] the land outside base N's town (site index, data/planets.json
##       verdance.hubs "site"), --light-tour-base-off=M metres from its middle (default 170) on the side
##       with the most open land, looking back at the town; the ground round Lumi is cleaned and shot
##       at each --light-tour-base-levels (default 3,5): base<N>_lv<L>_<time>.png. Nothing is flown.
##   "grow<name>" (e.g. growdry): [regions] the same, at the open land outside any base where that
##       community of data/life.json flora grows most purely: grow<name>_lv<L>_<time>.png.
## The open land view wants cleaned ground: add --life-clean=6,ramp,162,-162 --life-grown.
## Numbers: python3 tools/frame_stats.py DIR/*.png

const VIEWS: Dictionary = {
	# name: [x, z (metres from the start cell), yaw_deg, cam distance, cam pitch, action]
	"yard": [0.0, 0.0, 0.0, 9.0, -0.25, ""],
	"street": [-36.0, 44.0, 240.0, 6.2, -0.2, ""],
	"lake": [0.0, 0.0, 0.0, 6.2, -0.26, "lake"],
	"land": [162.0, -162.0, 30.0, 7.5, -0.3, ""],
	"lumi": [3.0, 5.0, 150.0, 3.6, -0.12, ""],
	"map": [0.0, 0.0, 0.0, 6.2, -0.32, "map"],
	"bench": [0.0, 0.0, 0.0, 6.2, -0.32, "bench"],
	"stages": [162.0, -162.0, 30.0, 7.5, -0.3, "stages"],
	"land_low": [162.0, -162.0, 30.0, 4.2, -0.1, ""],
	"here": [0.0, 0.0, 0.0, 9.0, -0.25, "here"],
}
## --light-tour-at=x,z,yaw[,dist,pitch] moves the "street" view (to find a spot).


static func attach(so: SliceOrbit) -> void:
	if DevHooks.has("light-tour"):
		run(so)


static func run(so: SliceOrbit) -> void:
	var tree: SceneTree = so.get_tree()
	var dir: String = DevHooks.get_s("light-tour", "screenshots/light")
	var wait: float = DevHooks.get_f("light-tour-wait", 5.0)
	var times: Array = []
	for t: String in DevHooks.get_s("light-tour-times", "dawn,noon,dusk,night").split(",", false):
		times.append([t.get_slice(":", 0), float(t.get_slice(":", 1)) if ":" in t else -1.0])
	await DevHooks.wait_wall(DevHooks.get_f("light-tour-start", 105.0))
	var w: Node = so.w
	var globe: OrbitPlanet = so.globe
	var patch: Patch = w.get("patch")
	var cam: SphereCam = so.cam
	var sky: SkyDirector = w.get("sky_director") as SkyDirector
	if sky:
		sky.weather_frozen = true
		if DevHooks.has("light-tour-clean-sky"):  # the sky of a cleaned planet (no haze, full clarity)
			sky.clean_fn = func() -> float: return 1.0
			sky.local_clean_fn = func() -> float: return 1.0
			sky._clean = 1.0
			sky._clarity_seen = true
			sky.clarity = SkyDirector.clarity_of(1.0)
			sky.haze = 0.0
	for name: String in DevHooks.get_s("light-tour-views", "yard,street,lake,land,lumi,map,bench").split(",", false):
		if not VIEWS.has(name) and not (name.begins_with("base") and name.substr(4).is_valid_int()) and not name.begins_with("grow"):
			print("[light-tour] unknown view %s" % name)
			continue
		if name.begins_with("grow"):
			await _base_view(so, -1, dir, times, wait, name.substr(4))
			continue
		if not VIEWS.has(name):
			await _base_view(so, int(name.substr(4)), dir, times, wait)
			continue
		var v: Array = (VIEWS[name] as Array).duplicate() if VIEWS.has(name) else []
		if name == "street" and DevHooks.has("light-tour-at"):
			var at: PackedStringArray = DevHooks.get_s("light-tour-at", "").split(",")
			for k: int in mini(at.size(), 5):
				v[k] = float(at[k])
		var act: String = v[5]
		var north := Vector3.ZERO
		var free_cam: Camera3D = null
		if act == "lake":
			var spot: Array = SphereWater.shore_spot(globe, DevHooks.get_f("light-tour-lake-back", 1.5))
			if spot.is_empty():
				print("[light-tour] no lake near the start")
				continue
			north = spot[1]
			patch.place_on_sphere(spot[0], north)
			# The shore is heaped with scrap that fills the play camera's frame: the same view from a
			# little higher and further back, over Lumi's head, out across the water.
			var up: Vector3 = (spot[0] as Vector3).normalized()
			free_cam = Camera3D.new()
			free_cam.name = "LightTourCam"
			free_cam.fov = cam.fov
			free_cam.far = 4000.0
			w.add_child(free_cam)
			free_cam.look_at_from_position((spot[0] as Vector3) + up * 4.5 - north * 9.0, (spot[0] as Vector3) + north * 30.0, up)
		elif act == "here":
			var hop: HubHop = so.sites.hop if so.sites else null
			while hop and hop.flying:  # --orbit-hop: the flight takes minutes on a software render
				await tree.process_frame
			await DevHooks.wait_wall_for(wait * 3.0)
			north = -patch.global_basis.z
		elif act == "town":  # metres in the start town's own frame (the art guard's street: tools/art_guard.gd)
			var pf: SitePrefab = globe.site_manager.prefab(0)
			var fr := Transform3D(pf.global_basis.orthonormalized(), pf.global_position)
			var d2: Vector3 = (fr * Vector3(float(v[0]), 0.0, float(v[1]))).normalized()
			north = (fr.basis * Vector3(0, 0, -1)).rotated(d2, deg_to_rad(float(v[2])))
			patch.place_on_sphere(globe.terrain.ground(d2), north)
		else:
			var d: Vector3 = globe.terrain.local_to_dir(globe.start_cell(), float(v[0]), float(v[1]))
			north = (-SphereGrid.frame(d).z).rotated(d.normalized(), deg_to_rad(float(v[2])))
			patch.place_on_sphere(globe.terrain.ground(d), north)
		cam.distance = float(v[3])
		cam.pitch = float(v[4])
		cam.reset_frame(north)
		cam.snap()
		if free_cam:
			free_cam.make_current()
		_hud(w, act == "map" or act == "bench")
		var levels: Array = [1, 2, 3, 4, 5] if act == "stages" else [0]
		for lv: int in levels:
			var shot: String = name
			if lv > 0:
				_set_level(so, globe.grid.cells_around(globe.cell_at(patch.global_position), 7), lv)
				shot = "stage%d" % lv
				var cv: CellVerdure = w.get_node_or_null("CellVerdure") as CellVerdure
				var until: int = Time.get_ticks_msec() + 180000
				await DevHooks.wait_wall_for(2.0)
				while cv and not cv._todo.is_empty() and Time.get_ticks_msec() < until:  # the plants are written a few cells a frame
					await tree.process_frame
				await DevHooks.wait_wall_for(wait * 2.0)  # a Bloom Core memory may start now: it is skipped below
			var first: bool = true
			for t: Array in times:
				var lt: float = float(t[1]) if float(t[1]) >= 0.0 else local_time_for(str(t[0]), sky.sky_frame.transposed() * patch.global_position if sky else patch.global_position)
				if sky:
					sky.time_of_day = lt
					sky.spin = sky.phase_for(lt, patch.global_position)
					sky.frozen = true
				await DevHooks.wait_wall_for(wait * (3.0 if first else 1.0))
				if first and act == "map":
					so.layers.open_survey()
					await DevHooks.wait_wall_for(wait * 2.0)
				elif first and act == "bench":
					(w.get("upgrades") as UpgradesScreen).open_screen()
					await DevHooks.wait_wall_for(wait)
				first = false
				while _skip_films(tree.root):  # a Bloom Core memory starts when enough land thrives
					await DevHooks.wait_wall_for(wait)
					_hud(w, act == "map" or act == "bench")
				_hud(w, act == "map" or act == "bench")  # a film's end shows the HUD again
				for k: int in 3:
					await tree.process_frame
				DevHooks.save_viewport("%s/%s_%s.png" % [dir, shot, t[0]])
				if lv > 0:  # the plants' cost at this level (the perf budget: 12 surfaces, 250k triangles)
					var cv2: CellVerdure = w.get_node_or_null("CellVerdure") as CellVerdure
					print("[light-tour] %s plants: %s, frame draw calls %d, primitives %d" % [shot, str(cv2.stats) if cv2 else "-",
						RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
						RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
				print("[light-tour] %s %s: day %.2f exposure %.2f ambient %.2f sun %.2f moon %.2f" % [shot, t[0],
					sky.daylight if sky else -1.0, sky.env.tonemap_exposure if sky else -1.0, sky.env.ambient_light_energy if sky else -1.0,
					sky.sun.light_energy if sky else -1.0, sky.moon.light_energy if sky else -1.0])
		if free_cam:
			free_cam.queue_free()
			cam.camera.make_current()
		if act == "map" and so.layers.survey.is_open:
			so.layers.survey.close_view()
		elif act == "bench" and (w.get("upgrades") as UpgradesScreen).is_open:
			(w.get("upgrades") as UpgradesScreen).close_screen()
	tree.quit()


## [regions] The land outside base `site`'s town at each level in --light-tour-base-levels.
static func _base_view(so: SliceOrbit, site: int, dir: String, times: Array, wait: float, want: String = "") -> void:
	var globe: OrbitPlanet = so.globe
	var w: Node = so.w
	var patch: Patch = w.get("patch")
	var cam: SphereCam = so.cam
	var sky: SkyDirector = w.get("sky_director") as SkyDirector
	var cv: CellVerdure = w.get_node_or_null("CellVerdure") as CellVerdure
	var want_i: int = cv.regions.community(want) if cv and cv.regions and want != "" else -1
	if want != "" and want_i < 0:
		print("[light-tour] no community %s" % want)
		return
	var off: float = DevHooks.get_f("light-tour-base-off", 230.0)
	var offs: Array = [off] if want == "" else [360.0, 480.0, 620.0]  # out of the towns (their colliders come late in a render)
	var cands: Array = []  # [score, direction, hub cell, site]: bearings with the most open land first
	for s: Dictionary in globe.sites:
		if want == "" and int(s["index"]) != site:
			continue
		var hub: int = int(s["cell"])
		for o: float in offs:
			for k: int in 12:
				var a: float = k * TAU / 12.0
				var d: Vector3 = globe.terrain.local_to_dir(hub, sin(a) * o, -cos(a) * o)
				var share: float = 1.0
				if want_i >= 0:  # how purely that community grows here
					var reg: Dictionary = cv.region_of(globe.grid.cell_at(d))
					share = 0.0
					var prev: float = 0.0
					for j: int in (reg["ids"] as PackedInt32Array).size():
						if reg["ids"][j] == want_i:
							share = reg["cum"][j] - prev
						prev = reg["cum"][j]
					if share < 0.6:
						continue
				var n: int = 0
				for c: int in globe.grid.cells_around(globe.grid.cell_at(d), 4):
					n += 1 if globe.cells.state[c] != 5 and not globe.cells.has_flag(c, SphereCells.F_SITE) else 0
				cands.append([n * share, d, hub, int(s["index"])])
	if cands.is_empty():
		print("[light-tour] no base %d" % site if want == "" else "[light-tour] %s grows nowhere near a base" % want)
		return
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var hub_p := Vector3.ZERO
	var at := Vector3.ZERO
	var north := Vector3.ZERO
	var around := PackedInt32Array()
	var n_try: int = mini(int(DevHooks.get_f("light-tour-base-tries", 6.0)), cands.size())
	var best: int = 0
	var best_hits: int = 1 << 30
	for tries: int in n_try + 1:
		var ci: int = tries
		if tries == n_try:  # none was clear: back to the clearest
			if best == n_try - 1:
				break
			ci = best
		at = globe.terrain.ground(cands[ci][1])
		hub_p = globe.terrain.ground(globe.grid.centers[int(cands[ci][2])])
		site = int(cands[ci][3])
		var up: Vector3 = at.normalized()
		var out: Vector3 = ((at - hub_p) - up * up.dot(at - hub_p)).normalized()
		north = out.rotated(up, deg_to_rad(40.0))  # out over the land, the town off to one side
		patch.place_on_sphere(at, north)
		cam.distance = DevHooks.get_f("light-tour-base-cam", 8.5)
		cam.pitch = -0.36
		cam.reset_frame(north)
		cam.snap()
		_hud(w, false)
		await DevHooks.wait_wall_for(wait * 5.0)  # the ring round Lumi (and any ruin out here) builds
		around = globe.grid.cells_around(globe.cell_at(patch.global_position), int(DevHooks.get_f("light-tour-base-rings", 7.0)))
		LifeDev.clean_cells(so, around, 1)
		# the hinterland decides its houses and makes their colliders a little per frame: at a
		# rendered run's few frames a second they were not there yet and the check saw no house
		var os: OrbitSites = so.get("sites") as OrbitSites
		if os and os.hinterland:
			for c: int in globe.grid.cells_around(globe.grid.cell_at(at.normalized()), 3):
				os.hinterland.ensure_decided(c)
			os.hinterland.refresh_colliders(at)
		await so.get_tree().physics_frame
		await so.get_tree().physics_frame
		if tries == n_try:
			break
		var h: int = _hits(so, at, north)
		if h < best_hits:
			best_hits = h
			best = tries
		if h == 0:
			break
		print("[light-tour] base %d: something stands round the spot %d (%d), trying another" % [site, tries, h])
	var e: Dictionary = HubPlan.entry(LifeCfg.planet_id, site)
	var tag: String = "base%d" % site if want == "" else "grow" + want
	for lv_s: String in DevHooks.get_s("light-tour-base-levels", "3,5").split(",", false):
		_set_level(so, around, int(lv_s))
		# every cell round Lumi written at this level: at a rendered run's few frames a second the
		# writes (1.2 ms a frame) take minutes, and a frame shot early showed grass without its flowers
		var until: int = Time.get_ticks_msec() + int(DevHooks.get_f("light-tour-write-s", 600.0) * 1000.0)
		await DevHooks.wait_wall_for(2.0)
		while cv and not cv._todo.is_empty() and Time.get_ticks_msec() < until:
			await so.get_tree().process_frame
		if cv and not cv._todo.is_empty():
			print("[light-tour] %s: %d cells still unwritten at the shot" % [tag, cv._todo.size()])
		for t: Array in times:
			var lt: float = float(t[1]) if float(t[1]) >= 0.0 else local_time_for(str(t[0]), sky.sky_frame.transposed() * patch.global_position if sky else patch.global_position)
			if sky:
				sky.time_of_day = lt
				sky.spin = sky.phase_for(lt, patch.global_position)
				sky.frozen = true
			await DevHooks.wait_wall_for(wait * 2.0)
			while _skip_films(so.get_tree().root):
				await DevHooks.wait_wall_for(wait)
				_hud(w, false)
			for k: int in 3:
				await so.get_tree().process_frame
			DevHooks.save_viewport("%s/%s_lv%s_%s.png" % [dir, tag, lv_s, t[0]])
			var reg: Dictionary = cv.region_of(globe.cell_at(patch.global_position)) if cv else {}
			print("[light-tour] %s base %d %s level %s %s: %d m from its middle, grows %s (%s)" % [tag, site, e.get("id", "?"), lv_s, t[0],
				int(globe.grid.great_circle_m(at, hub_p)), cv.regions.comms[FloraRegions.main_of(reg)]["name"] if cv else "?", _plants_round(cv, around)])


## What stands on the cells round Lumi: flowers, bushes, trees (a frame with none of a kind says why).
static func _plants_round(cv: CellVerdure, list: PackedInt32Array) -> String:
	if cv == null:
		return "-"
	var n: Dictionary = {"flowers": 0, "bushes": 0, "trees": 0}
	for c: int in list:
		var per: Dictionary = cv._inst.get(c, {})
		for ki: Variant in per:
			var nm: String = str(cv._kinds[int(ki)]["name"])
			var key: String = "flowers" if nm.begins_with("flower_") else "bushes" if nm.begins_with("bush_") else "trees" if nm.begins_with("tree_") else ""
			if key != "":
				n[key] = int(n[key]) + (per[ki] as PackedInt32Array).size()
	return "%d cells: %d flowers, %d bushes, %d trees" % [list.size(), n["flowers"], n["bushes"], n["trees"]]


## True when a wall or roof stands over Lumi's spot, the camera's or the ground just round them.
static func _hits(so: SliceOrbit, at: Vector3, north: Vector3) -> int:
	var patch: Patch = so.w.get("patch")
	var space: PhysicsDirectSpaceState3D = patch.get_world_3d().direct_space_state
	var up: Vector3 = at.normalized()
	var side: Vector3 = up.cross(north).normalized()
	var pts: Array[Vector3] = [at, at - north * 8.0]
	for k: int in 6:
		var a: float = k * TAU / 6.0
		pts.append(at + (north * cos(a) + side * sin(a)) * 9.0)
	for k: int in 8:  # and no house beside it (two village houses framed the meadow at fairground)
		var a: float = (k + 0.5) * TAU / 8.0
		pts.append(at + (north * cos(a) + side * sin(a)) * 16.0)
	var n: int = 0
	for i: int in pts.size():
		var g: Vector3 = so.globe.terrain.ground(pts[i].normalized())
		var q := PhysicsRayQueryParameters3D.create(g + up * 40.0, g + up * 0.8)
		q.exclude = [patch.get_rid()]
		if not space.intersect_ray(q).is_empty():
			n += 10 if i < 8 else 1  # over Lumi, the camera or close round them: a lost frame
	# and the view: a wall 25 m ahead filled half the frame (signal_heights)
	for k: int in 5:
		var dv: Vector3 = north.rotated(up, deg_to_rad(-40.0 + 20.0 * k))
		var q := PhysicsRayQueryParameters3D.create(at + up * 2.5, at + up * 3.5 + dv * 28.0)
		q.exclude = [patch.get_rid()]
		if not space.intersect_ray(q).is_empty():
			n += 2
	return n


## The cells' hex level without the level-up events (a first Thriving hex starts a story moment).
static func _set_level(so: SliceOrbit, list: PackedInt32Array, lv: int) -> void:
	var hl: HexLevels = so.w.get("hex_levels") as HexLevels
	for c: int in list:
		if not CellVerdure.is_land_clean(so.globe.cells.state[c]):  # a self-sown plant makes it 2-4
			continue
		if hl and hl.levels.has(c):
			hl.levels[c] = lv
		so.globe.cells.set_level(c, lv)


## Skips any story beat that is playing. True if one was.
static func _skip_films(n: Node) -> bool:
	var any: bool = false
	if n is Cine and (n as Cine).running:
		(n as Cine).skipped = true
		any = true
	for c: Node in n.get_children():
		any = _skip_films(c) or any
	return any


## The local time at p when the primary stands as the name says (see the header).
static func local_time_for(name: String, p: Vector3) -> float:
	var u: Vector3 = p.normalized()
	var best: float = 0.5
	var best_e: float = -2.0
	var low: float = 0.0
	var low_e: float = 2.0
	var el: Array[float] = []
	for k: int in 1000:
		var e: float = SkyDirector.sphere_sun_dir(SkyDirector.spin_for_local_time(k / 1000.0, p)).dot(u)
		el.append(e)
		if e > best_e:
			best_e = e
			best = k / 1000.0
		if e < low_e:
			low_e = e
			low = k / 1000.0
	if name == "noon":
		return best
	if name == "night":
		return low
	var step: int = -1 if name == "dawn" else 1
	var k0: int = int(best * 1000.0)
	for j: int in 500:
		var k: int = posmod(k0 + step * j, 1000)
		if el[k] <= 0.105:
			return k / 1000.0
	return 0.26 if name == "dawn" else 0.74


## The HUD, toasts and subtitles show only in the two screen views (the light is judged without them).
static func _hud(w: Node, on: bool) -> void:
	for cl: Node in w.get_tree().root.find_children("*", "CanvasLayer", true, false):
		if on and cl.has_meta("light_tour_hid"):
			(cl as CanvasLayer).visible = true
			cl.remove_meta("light_tour_hid")
		elif not on and (cl as CanvasLayer).visible:
			(cl as CanvasLayer).visible = false
			cl.set_meta("light_tour_hid", true)
