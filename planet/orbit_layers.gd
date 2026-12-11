class_name OrbitLayers
extends Node
## [orbE] Phase E on the real slice (--orbit, scenes/slice_orbit.gd): the sky and day/night
## (SkyDirector's sphere mode takes over OrbitDay's environment, suns and sky shader), Glim's
## lantern in place of the stand-in Lumi lamp, the Future Layer on chunks, the survey hologram
## (M), the system map (from the hologram) and photo mode. Everything sits on the slice's
## usual names (sky_director, globe, photo) so the game's systems find it. One call from
## SliceOrbit.build: OrbitLayers.attach(self).

var so: SliceOrbit
var sky: SkyDirector
var glim: GlimBot
var future: FutureLayerSphere
var survey: GlobeView
var system_map: SystemMap
var lumi_lod: LumiLod


static func attach(p_so: SliceOrbit) -> OrbitLayers:
	var l := OrbitLayers.new()
	l.name = "OrbitLayers"
	l.so = p_so
	p_so.w.add_child(l)
	l._build()
	return l


func _build() -> void:
	var w: Node3D = so.w
	var g: OrbitPlanet = so.globe
	var day: OrbitDay = so.day
	var patch: Patch = w.get("patch")
	# Sky: SkyDirector drives OrbitDay's environment, primary sun and sky shader from now on.
	day.set_process(false)
	if day.sun2:
		day.sun2.visible = false  # the director's companion fill replaces it
	if day.lamp and Glim.is_found():  # [v1yard] Glim carries the local light once he is found; Lumi's lamp until then
		day.lamp.queue_free()
		day.lamp = null
	sky = SkyDirector.new()
	sky.name = "SkyDirector"
	sky.world = w
	sky.day_period_s = day.day_min * 60.0
	sky.player_fn = func() -> Vector3: return patch.global_position
	sky.eye_fn = func() -> Vector3: return so.cam.camera.global_position if so.cam and so.cam.camera else patch.global_position
	sky.space_fn = func() -> bool: return day.space_view
	sky.clean_fn = func() -> float: return g.cells.clean_fraction()
	sky.fog_scale = 0.27 if so.view_mode == "command" else 1.0
	w.add_child(sky)
	var forced: bool = DevHooks.has("orbit-time") or not GameState.flags.has("orbit_spin")
	sky.setup_sphere(day.env, day.sun, day.sky_mat, g.grid.radius_m, DevHooks.get_f("orbit-time", float(SolarSystem.globe_day(SkyDirector.current_planet_id())["start_time"])) if forced else -1.0)
	if DevHooks.has("orbit-clouds"):
		sky.clouds = DevHooks.get_f("orbit-clouds", 0.4)
		sky.weather_frozen = true
	if DevHooks.has("orbit-freeze-time") or DevHooks.has("time"):
		if DevHooks.has("time"):
			sky.time_of_day = DevHooks.get_f("time", 0.5)
			sky.spin = SkyDirector.spin_for_local_time(sky.time_of_day, patch.global_position)
		sky.frozen = true
	w.set("sky_director", sky)
	LocalAir.attach(w, g.grid, g.cells, sky)  # the haze follows the land round Lumi
	Rainfall.attach(w, sky, g.streamer.material if g.streamer else null)  # showers under a thick deck where the air is clear
	# [v1yard] Glim, the light buddy, comes as on the flat game: GlimDirector finds him in the junk
	# (5 min and 25 pieces in, or the first dusk) and keeps his body. Not at the start.
	_sync_glim()
	# The Future Layer per cell on the near chunks.
	future = FutureLayerSphere.new()
	future.name = "FutureLayer"
	w.add_child(future)
	future.setup(g.grid, g.terrain, g.cells, g.streamer)
	future.eye_fn = sky.eye_fn
	future.sky = sky
	if DevHooks.has("orbit-future"):
		print("[future] dev levels on %d cells" % FutureLayerSphere.dev_seed(g.cells, g.grid, g.grid.cell_at(patch.global_position), int(DevHooks.get_f("orbit-future", 10.0))))
	# Survey hologram, system map, photo mode.
	survey = GlobeView.new()
	survey.planet = g.planet
	survey.cells = g.cells
	survey.shell = g.streamer.shell
	survey.sphere_grid = g.grid
	survey.patch_cell_provider = func() -> int: return g.grid.cell_at(patch.global_position)
	survey.holder = patch
	survey.world_root = w
	survey.hub_dirs = func() -> Array:  # [v2map] sprout glyphs on the map
		var out: Array = []
		if g.site_manager:
			for st: Dictionary in g.site_manager.sites:
				out.append((st["transform"] as Transform3D).origin.normalized())
		return out
	survey.hub_names = func() -> Array:  # [v6hubs] names of the hubs the rocket lists (data/planets.json hubs)
		var out: Array = []
		if g.site_manager:
			var pid: String = g.site_manager.planet_id
			for i: int in g.site_manager.sites.size():
				var known: bool = hub_named(pid, i, so.sites != null and so.sites.rocket_unlocked())
				out.append(HubPlan.hub_name(pid, i) if HubPlan.has_plan(pid) and HubPlan.listed(pid, i) and known else "")
		return out
	survey.pod_dir = func() -> Vector3:  # [v2map] the crashed pod's smoke plume
		var site: Node3D = g.start_site
		var pod: Node3D = site.find_child("pod", true, false) as Node3D if site else null
		return (pod.global_position - g.global_position).normalized() if pod else Vector3.ZERO
	survey.travel_in_map = false  # [v2map] travel is at the rocket (planet/sites/orbit_sites.gd)
	survey.planet_fraction_fn = func() -> float: return so.sites.planet_fraction() if so.sites else 0.0  # [v5text] the HUD's planet %
	survey.hub_count = func() -> int: return g.site_manager.sites.size() if g.site_manager else g.planet.hubs.size()  # [v2map] the legend counted the flat hubs
	survey.areas_fn = func() -> Array: return map_areas()  # [v10ui] the map is the planet's progress view
	w.add_child(survey)
	EventBus.hex_cleaned.connect(_map_hint)
	survey.closed.connect(so.on_modal_closed)
	w.set("globe", survey)
	system_map = SystemMap.shared(w)  # [v5text] one map: the Homeward campaign uses this same node
	survey.open_system = func() -> void: system_map.open_map(true)
	var lens := LensOverlay.new()  # [orbE] the lens view's dressing (SphereCam.lens_view)
	lens.name = "LensOverlay"
	lens.cam = so.cam
	lens.patch = patch
	w.add_child(lens)
	if DevHooks.has("lens"):  # as on the flat slice: start in the lens view
		so.cam.lens_view = true
	var photo := PhotoMode.new()
	photo.world = w
	w.add_child(photo)
	w.set("photo", photo)
	OrbitQuality.apply_world(sky, future, Settings.quality)
	if DevHooks.has("orbit-survey"):
		get_tree().create_timer(DevHooks.get_f("orbit-survey", 3.0)).timeout.connect(open_survey)
	if DevHooks.has("orbit-sysmap"):
		get_tree().create_timer(DevHooks.get_f("orbit-sysmap", 3.0)).timeout.connect(func() -> void: system_map.open_map(true))
	# Lumi far away (Command view): one merged proxy without shadows instead of the 27-mesh rig.
	var model: Node3D = patch.get("model") as Node3D
	if model:
		lumi_lod = LumiLod.new()
		lumi_lod.name = "LumiLod"
		add_child(lumi_lod)
		lumi_lod.setup(model, sky.eye_fn)
		if DevHooks.has("load-report"):
			print("[orbit-load] lumi lod: %d rig surfaces -> %d far, no shadow, %d triangles, built in %.1f ms" % [lumi_lod.stats["surfaces_in"], lumi_lod.stats["surfaces_out"], int(lumi_lod.stats.get("tris", 0)), float(lumi_lod.stats.get("build_ms", 0.0))])
	place_intro.call_deferred()  # [orbE] if the slice made an Intro (orbB ports the pod onto the "pod" anchor)
	if DevHooks.has("orbit-tour"):
		var tour := OrbitSkyTour.new()
		tour.sky = sky
		add_child(tour)


## The intro's in-world shots (crash, landing, pod) in the start site's "pod" anchor frame
## (story/intro.gd site_xf). Called once the slice has an Intro; safe to call again.
func place_intro() -> bool:
	var it: Variant = so.w.get("intro")
	var site: Node3D = so.globe.start_site
	if not (it is Intro) or site == null:
		return false
	var anchor: Node3D = site.find_child("pod", true, false) as Node3D
	var xf: Transform3D = anchor.global_transform if anchor else site.global_transform
	(it as Intro).site_xf = Intro.site_for_anchor(Transform3D(xf.basis.orthonormalized(), xf.origin))
	return true


## [v10ui] The base areas of this planet for the map's progress card, in the order of the base
## path: [{name, ok, n, kind: home|awake|asleep|locked, here}]. Same cells as the HUD's "N% CLEAN"
## (SiteManager.region_counts).
func map_areas() -> Array:
	var sm: SiteManager = so.globe.site_manager if so and so.globe else null
	if sm == null:
		return []
	var pid: String = sm.planet_id
	var plan: bool = HubPlan.has_plan(pid)
	var idx: Array = []
	if plan:
		for e: Dictionary in HubPlan.entries(pid):
			var s: int = int(e["site"])
			if HubPlan.is_main(pid, s) and s < sm.sites.size():
				idx.append(s)
	else:
		idx = range(sm.sites.size())
	var out: Array = []
	for i: int in idx:
		var rc: Vector2i = sm.region_counts(i)
		var kind: String = "locked"
		if (plan and HubPlan.is_home(pid, i)) or (not plan and i == 0):
			kind = "home"
		elif HubPlan.woken(i):
			kind = "awake"
		elif HubPlan.seen(i) or not plan:
			kind = "asleep"
		var nm: String = HubPlan.hub_name(pid, i) if plan else ""
		out.append({"name": nm if nm != "" else tr("Base %d") % (out.size() + 1), "ok": rc.x, "n": rc.y, "kind": kind, "here": i == sm.nearest})
	return out


## Whether the map's globe writes a base's name under its sprout. A base Lumi has not found is a
## locked "?" in the map's list, so the globe keeps its name back too, until there is a rocket to
## fly there (the rocket's list names the next base).
static func hub_named(pid: String, site: int, has_rocket: bool) -> bool:
	return HubPlan.is_home(pid, site) or HubPlan.woken(site) or HubPlan.seen(site) or has_rocket


## [v10ui] One line that points at the map (once per save). At the second clean hex, not the
## first: the first one already brings "Hex clean!" and WREN's next step in the same second.
func _map_hint(_hex: int, _pos: Vector3, _bonus: BigNum) -> void:
	if bool(GameState.flags.get("map_hint", false)) or bool(GameState.flags.get("map_seen", false)):
		return
	if int(GameState.stats.get("hexes_cleaned", 0)) < 2:
		return
	GameState.flags["map_hint"] = true
	EventBus.toast.emit(Tutorial.glyphs(tr("Press  {open_globe}  to see how much of the planet is clean")), "info")


func open_survey() -> void:
	if survey.is_open or system_map.is_open or so.any_screen_open():
		return
	if so.sites and so.sites.picker and so.sites.picker.is_open:  # [v2map] the rocket's list is up
		return
	so.set_input(false)
	GameState.flags["map_seen"] = true  # [v10pace] the card's "Look at the map" step (item 109; v10ui's map sets it too)
	survey.open_view()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_globe") and not survey.is_open:
		open_survey()
		get_viewport().set_input_as_handled()


## [v1yard] GlimDirector's Glim (once found) lights by this sky; Lumi's own lamp goes then.
func _sync_glim() -> void:
	var gd: GlimDirector = GlimDirector.of(so.w)
	glim = gd.bot if gd else null
	if glim and glim.sky == null:
		glim.sky = sky
	if glim and so.day.lamp:
		so.day.lamp.queue_free()
		so.day.lamp = null


func _process(_delta: float) -> void:
	if glim == null and Glim.is_found():
		_sync_glim()
	sky.fog_scale = 0.27 if so.cam and so.cam.view == "command" else 1.0
	# [first-hour] The dust is a low layer: from the air (the rocket, a high camera) the eye looks
	# down through little of it. It was one flat veil that hid the town from the pod and the rocket.
	var vc: Camera3D = get_viewport().get_camera_3d()
	if vc and so.globe and so.globe.terrain:
		var alt: float = vc.global_position.length() - so.globe.terrain.R
		sky.fog_scale = minf(sky.fog_scale, lerpf(1.0, 0.2, smoothstep(25.0, 220.0, alt)))
	so.day.stats["local_time"] = sky.time_of_day
	so.day.stats["daylight"] = sky.daylight
