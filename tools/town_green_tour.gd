class_name TownGreenTour
extends RefCounted
## [greening] Dev: --town-green-tour=PREFIX (a rendered orbit run, with --life-clean / --life-grown):
## play-camera stills of a town's streets, Lumi put at each stop in the town's own metres (x east,
## z south from the yard's centre; yaw in degrees, 0 faces north), the local time set, films
## skipped and the HUD hidden. PREFIX_<k>.png per stop; quits after the last one.
##   --town-green-stops="x,z,yaw,time,wait_s[,cam_dist[,cam_pitch]];..."   (default: four streets)
##   --town-green-hub=N      the town (default 0, the start town)
##   --town-green-start=S    wall seconds before the first stop (default 100: the globe has to build)
##   --town-green-clean=RINGS,LEVEL   cleans RINGS cells round that town to hex level LEVEL once Lumi is
##       there (a far town: add --orbit-hop=N --hop-skip --town-green-hub=N; --life-clean only reaches
##       round the start)
## Started by the town's TownGreen (plants/town_green.gd) when its hub is the one asked for.

const STOPS: String = "54,4,0,0.5,25,6.2,-0.2;48.2,-30,0,0.5,10,6.2,-0.2;54,-18,45,0.5,10,13,-0.5;80,23.8,270,0.5,10,6.2,-0.2;0,-6,0,0.5,10,9,-0.25;8,-40,0,0.5,10,6.2,-0.2"

static var _running: bool = false


static func run(w: Node, globe: OrbitPlanet, hub: int) -> void:
	if _running or hub != int(DevHooks.get_f("town-green-hub", 0.0)):
		return
	_running = true
	var tree: SceneTree = w.get_tree()
	var prefix: String = DevHooks.get_s("town-green-tour", "screenshots/town_green")
	var pf1: SitePrefab = globe.site_manager.prefab(hub)
	var vs1: Node = pf1.content.find_child("VerdanceSite*", false, false) if pf1 and pf1.content else null
	var tg1: Node = vs1.get_node_or_null("TownGreen") if vs1 else null
	if tg1:
		tg1.set("rush_us", 40000)  # a frame a second here: plan the whole town before the stills
	if DevHooks.has("town-green-clean"):
		var so: SliceOrbit = w.get("orbit") as SliceOrbit  # the slice's (scenes/slice.gd)
		var sites: OrbitSites = so.sites if so else null
		while sites and sites.hop and sites.hop.flying:
			await tree.process_frame
		await DevHooks.wait_wall(10.0)
		var spec: PackedStringArray = DevHooks.get_s("town-green-clean", "16,5").split(",")
		var pf0: SitePrefab = globe.site_manager.prefab(hub)
		if so and pf0:
			var n: int = LifeDev.clean_cells(so, globe.grid.cells_around(globe.cell_at(pf0.global_position), int(spec[0])), int(spec[1]) if spec.size() > 1 else 5)
			print("[town-green-tour] cleaned %d cells round town %d" % [n, hub])
		else:
			print("[town-green-tour] can't clean round town %d" % hub)
	await DevHooks.wait_wall(DevHooks.get_f("town-green-start", 100.0))
	var k: int = 0
	for stop: String in DevHooks.get_s("town-green-stops", STOPS).split(";", false):
		var a: PackedStringArray = stop.split(",")
		var pf: SitePrefab = globe.site_manager.prefab(hub)
		var patch: Variant = w.get("patch")
		var cam: SphereCam = w.get_node_or_null("SphereCam") as SphereCam
		if pf == null or not (patch is Patch) or cam == null:
			print("[town-green-tour] no town %d or no Lumi" % hub)
			break
		var fr := Transform3D(pf.global_basis.orthonormalized(), pf.global_position)
		var vs: Node = pf.content.find_child("VerdanceSite*", false, false) if pf.content else null
		if vs is Node3D:
			fr = (vs as Node3D).global_transform
		var d: Vector3 = (fr * Vector3(float(a[0]), 0.0, float(a[1]))).normalized()
		var north: Vector3 = (fr.basis * Vector3(0, 0, -1)).normalized()
		north = (north - d * north.dot(d)).normalized().rotated(d, deg_to_rad(-float(a[2])))
		var place := func() -> void:
			(patch as Patch).place_on_sphere(globe.terrain.ground(d), north)
			if a.size() > 5:
				cam.distance = float(a[5])
			if a.size() > 6:
				cam.pitch = float(a[6])
			cam.reset_frame(north)
			cam.snap()
		place.call()
		var sky: Variant = w.get("sky_director")
		if sky is SkyDirector:
			(sky as SkyDirector).weather_frozen = true
			(sky as SkyDirector).time_of_day = float(a[3])
			(sky as SkyDirector).spin = SkyDirector.spin_for_local_time(float(a[3]), (patch as Node3D).global_position)
			(sky as SkyDirector).frozen = true
		var until: int = Time.get_ticks_msec() + int(float(a[4]) * 1000.0)
		while Time.get_ticks_msec() < until:
			LightTour._skip_films(tree.root)
			LightTour._hud(w, false)
			await tree.process_frame
		# The first stop can land while the arrival still moves Lumi or holds the camera: put him back.
		var here: Vector3 = globe.terrain.ground(d)
		var vc: Camera3D = w.get_viewport().get_camera_3d()
		if (patch as Node3D).global_position.distance_to(here) > 1.5 or vc != cam.camera:
			print("[town-green-tour] stop %d: Lumi %.1f m off, camera %s: placed again" % [k, (patch as Node3D).global_position.distance_to(here), vc.get_path() if vc else "none"])
			place.call()
			var again: int = Time.get_ticks_msec() + 4000
			while Time.get_ticks_msec() < again:
				LightTour._skip_films(tree.root)
				LightTour._hud(w, false)
				await tree.process_frame
		for f: int in 3:
			await tree.process_frame
		DevHooks.save_viewport("%s_%d.png" % [prefix, k])
		var tg: Node = vs.get_node_or_null("TownGreen") if vs else null
		print("[town-green-tour] stop %d: %s  %s" % [k, stop, str(tg.call("report")) if tg and tg.has_method("report") else "no TownGreen"])
		k += 1
	tree.quit()
