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
		if not VIEWS.has(name):
			print("[light-tour] unknown view %s" % name)
			continue
		var v: Array = (VIEWS[name] as Array).duplicate()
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
				var lt: float = float(t[1]) if float(t[1]) >= 0.0 else local_time_for(str(t[0]), patch.global_position)
				if sky:
					sky.time_of_day = lt
					sky.spin = SkyDirector.spin_for_local_time(lt, patch.global_position)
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


## The cells' hex level without the level-up events (a first Thriving hex starts a story moment).
static func _set_level(so: SliceOrbit, list: PackedInt32Array, lv: int) -> void:
	var hl: HexLevels = so.w.get("hex_levels") as HexLevels
	for c: int in list:
		if so.globe.cells.state[c] < 1 or so.globe.cells.state[c] > 4:  # clean land in any green stage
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
