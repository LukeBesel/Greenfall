class_name OrbitLayers
extends Node
## [orbE] Phase E on the real slice (--orbit, scenes/slice_orbit.gd): the sky and day/night
## (SkyDirector's sphere mode takes over OrbitDay's environment, suns and sky shader), Glim's
## lantern in place of the stand-in Lumi lamp, the Future Layer on chunks, the survey hologram
## (Tab), the system map (from the hologram) and photo mode. Everything sits on the slice's
## usual names (sky_director, globe, photo) so the game's systems find it. One call from
## SliceOrbit.build: OrbitLayers.attach(self).

var so: SliceOrbit
var sky: SkyDirector
var glim: GlimBot
var future: FutureLayerSphere
var survey: GlobeView
var system_map: SystemMap
var lumi_lod: LumiLod


## Gives frames back between its parts: in one piece it held the loading screen for a quarter second.
static func attach(p_so: SliceOrbit) -> OrbitLayers:
	var l := OrbitLayers.new()
	l.name = "OrbitLayers"
	l.so = p_so
	p_so.w.add_child(l)
	l.set_process(false)  # until all of it stands
	l.set_process_unhandled_input(false)
	await l._build()
	l.set_process(true)
	l.set_process_unhandled_input(true)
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
	if Glim.is_found():
		day.release_lamp()
	sky = SkyDirector.new()
	sky.name = "SkyDirector"
	sky.world = w
	sky.day_period_s = day.day_min * 60.0
	sky.player_fn = func() -> Vector3: return patch.global_position
	sky.eye_fn = func() -> Vector3: return so.cam.camera.global_position if so.cam and so.cam.camera else patch.global_position
	sky.space_fn = func() -> bool: return day.space_view
	# O057: SphereCells keeps world_counts as cells change; clean_fraction() walked every cell
	# (655k on Anvil: ~20 ms every 4 s).
	sky.clean_fn = func() -> float:
		var wc: Vector2i = g.cells.world_counts
		return float(wc.x) / maxf(1.0, float(wc.y))
	sky.fog_scale = 0.27 if so.view_mode == "command" else 1.0
	w.add_child(sky)
	var forced: bool = DevHooks.has("orbit-time") or not GameState.flags.has("orbit_spin")
	var sky_pid: String = SkyDirector.current_planet_id()
	var initial: float = float(SolarSystem.globe_day(sky_pid)["start_time"])
	if g.shore_v >= 4:
		var axis: Dictionary = PlanetCfg.value(sky_pid, "sky_axis", {})
		sky.align_sky(g.grid.centers[g.start_cell()], axis)
		initial = float(axis.get("dawn", initial))
	sky.setup_sphere(day.env, day.sun, day.sky_mat, g.grid.radius_m, DevHooks.get_f("orbit-time", initial) if forced else -1.0)
	if DevHooks.has("orbit-clouds"):
		sky.clouds = DevHooks.get_f("orbit-clouds", 0.4)
		sky.weather_frozen = true
	if DevHooks.has("orbit-freeze-time") or DevHooks.has("time"):
		if DevHooks.has("time"):
			sky.time_of_day = DevHooks.get_f("time", 0.5)
			sky.spin = sky.phase_for(sky.time_of_day, patch.global_position)
		sky.frozen = true
	w.set("sky_director", sky)
	LocalAir.attach(w, g.grid, g.cells, sky)  # the haze follows the land round Lumi
	Rainfall.attach(w, sky, g.streamer.material if g.streamer else null)  # showers under a thick deck where the air is clear
	PlanetWeather.attach(w, sky)  # this planet's own spells: sand, sea fog, diamond dust, ash
	# [v1yard] Glim, the light buddy, comes as on the flat game: GlimDirector finds him in the junk
	# (5 min and 25 pieces in, or the first dusk) and keeps his body. Not at the start.
	_sync_glim()
	day.update_lamp(sky.daylight)
	BuildBudget.lap("layers sky")
	await BuildBudget.check("layers sky")
	# The Future Layer per cell on the near chunks.
	future = FutureLayerSphere.new()
	future.name = "FutureLayer"
	w.add_child(future)
	future.setup(g.grid, g.terrain, g.cells, g.streamer)
	future.watch_sites(g.site_manager)  # its pots and lamps keep off the towns' roads
	future.eye_fn = sky.eye_fn
	future.sky = sky
	if DevHooks.has("orbit-future"):
		print("[future] dev levels on %d cells" % FutureLayerSphere.dev_seed(g.cells, g.grid, g.grid.cell_at(patch.global_position), int(DevHooks.get_f("orbit-future", 10.0))))
	BuildBudget.lap("layers future")
	await BuildBudget.check("layers future")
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
	survey.hub_names = map_names
	survey.pod_dir = func() -> Vector3:  # [v2map] the crashed pod's smoke plume
		var site: Node3D = g.start_site
		var pod: Node3D = site.find_child("pod", true, false) as Node3D if site else null
		return (pod.global_position - g.global_position).normalized() if pod else Vector3.ZERO
	survey.travel_in_map = false  # [v2map] travel is at the rocket (planet/sites/orbit_sites.gd)
	survey.planet_fraction_fn = func() -> float: return so.sites.planet_fraction() if so.sites else 0.0  # [v5text] the HUD's planet %
	survey.hub_count = func() -> int: return g.site_manager.sites.size() if g.site_manager else g.planet.hubs.size()  # [v2map] the legend counted the flat hubs
	survey.areas_fn = map_areas
	survey.survey_fn = map_survey
	survey.spots_fn = func() -> Array: return FreePlay.last_spots(g.site_manager)  # [last-tenth]
	survey.left_fn = func() -> Array: return FreePlay.left_by_base(g.site_manager)
	w.add_child(survey)
	EventBus.hex_cleaned.connect(_map_hint)
	survey.closed.connect(so.on_modal_closed)
	survey.dived.connect(func() -> void:
		var hub: JunoHub = JunoHub.of(w)
		if hub:
			hub.dive())
	w.set("globe", survey)
	BuildBudget.lap("layers survey")
	await BuildBudget.check("layers survey")
	system_map = SystemMap.shared(w)  # [v5text] one map: the Homeward campaign uses this same node
	survey.open_system = func() -> void: system_map.open_map(true)
	BuildBudget.lap("layers system map")
	await BuildBudget.check("layers system map")
	var lens := LensOverlay.new()  # [orbE] the lens view's dressing (SphereCam.lens_view)
	lens.name = "LensOverlay"
	lens.cam = so.cam
	lens.patch = patch
	lens.hud = w.get("hud") as HUD
	lens.block_reading_fn = _lens_block_reading
	w.add_child(lens)
	if DevHooks.has("lens"):  # as on the flat slice: start in the lens view
		so.cam.lens_view = true
	BuildBudget.lap("layers lens")
	await BuildBudget.check("layers lens")
	var photo := PhotoMode.new()
	photo.world = w
	w.add_child(photo)
	w.set("photo", photo)
	BuildBudget.lap("layers photo")
	await BuildBudget.check("layers photo")
	OrbitQuality.apply_world(sky, future, Settings.quality)
	if DevHooks.has("orbit-survey"):
		get_tree().create_timer(DevHooks.get_f("orbit-survey", 3.0)).timeout.connect(open_survey)
	if DevHooks.has("orbit-sysmap"):
		get_tree().create_timer(DevHooks.get_f("orbit-sysmap", 3.0)).timeout.connect(func() -> void: system_map.open_map(true))
	BuildBudget.lap("layers quality")
	await BuildBudget.check("layers quality")
	# Lumi far away (Command view): one merged proxy without shadows instead of the 27-mesh rig.
	var model: Node3D = patch.get("model") as Node3D
	if model:
		await LumiLod.prepare(model)
		lumi_lod = LumiLod.new()
		lumi_lod.name = "LumiLod"
		add_child(lumi_lod)
		lumi_lod.setup(model, sky.eye_fn)
		if DevHooks.has("load-report"):
			print("[orbit-load] lumi lod: %d rig surfaces -> %d far, no shadow, %d triangles, built in %.1f ms" % [lumi_lod.stats["surfaces_in"], lumi_lod.stats["surfaces_out"], int(lumi_lod.stats.get("tris", 0)), float(lumi_lod.stats.get("build_ms", 0.0))])
	BuildBudget.lap("layers lumi lod")
	await BuildBudget.check("layers lumi lod")
	if TickRate.wanted():
		add_child(TickRate.new())
	if DevHooks.has("script-cost"):
		add_child((load("res://tools/script_cost.gd") as GDScript).new())
	if DisplayServer.get_name() != "headless":
		var low := LowDetail.new()
		low.sites = g.site_manager
		low.world = w
		add_child(low)
	place_intro.call_deferred()  # [orbE] if the slice made an Intro (orbB ports the pod onto the "pod" anchor)
	if DevHooks.has("orbit-tour"):
		var tour: Node = DevHooks.tool("orbit_sky_tour").new()
		tour.sky = sky
		add_child(tour)


## The block under Lumi, independent of the detector's target. Read TownLife's
## existing counts only in Lens view. A hub rebuild can replace the entire site.
func _lens_block_reading(at: Vector3) -> Dictionary:
	if so.cam.view != "follow" or (so.sites and so.sites.hop and so.sites.hop.flying):
		return {}
	var sm := so.globe.site_manager
	if not sm or sm.planet_id != "verdance":
		return {}
	var prefab := sm.prefab(sm.nearest)
	if not prefab or not prefab.is_built or prefab.is_queued_for_deletion() or not prefab.content:
		return {}
	for i in prefab.content.get_child_count():
		var site := prefab.content.get_child(i) as VerdanceSite
		if not site or not site.is_visible_in_tree() or site.is_queued_for_deletion():
			continue
		var life := site.get_node_or_null("TownLife") as TownLife
		if life and not life.is_queued_for_deletion():
			var local := site.to_local(at)
			var key := site.layout.block_key_at(local.x, local.z)
			var reading := {"counts": life.block_counts(key)}
			var cell := life.last_repair_cell(key)
			if cell >= 0 and is_instance_valid(so.cam.camera) and so.cam.camera.is_inside_tree():
				# Use the camera's horizontal axes on this part of the globe.
				# A steep pitch must not swap left and right or shorten the range.
				var offset := Vector2.ZERO
				if life.grid.cell_at_exact(at) != cell:
					var up := at.normalized()
					var right := so.cam.camera.global_basis.x.slide(up).normalized()
					var delta := life.grid.centers[cell] * at.length() - at
					offset = Vector2(delta.dot(right), delta.dot(up.cross(right)))
				reading.offset = offset
			return reading
	return {}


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


## WREN gives Lumi the location before the first long walk. Only reveal
## a town when the live step asks for that trip, including a legacy flight.
func _journey(sm: SiteManager) -> Dictionary:
	var ob := so.w.get("objectives") as Objectives if so.w else null
	if not ob:
		return {}
	var card := ob.current()
	if card.has("_survey_stop"):
		return {"destination": card["_survey_stop"]}
	if not PlanetSteps.guided(sm.planet_id) or card.get("_supply_upgrade", false):
		return {}
	var id := str(card.get("id", ""))
	var trip := id.begins_with("hub_fly_")
	var pad := id == "shuttle" and card.has("far_pad")
	if not (trip or pad or id.begins_with("hub_wake_")):
		return {}
	if ob.value_of(card) >= ob.target_of(card):
		return {}
	var i := ob.plan_site(int(card.far_pad) if pad else int(id.get_slice("_", 2)))
	if i <= 0 or i >= sm.sites.size() or not HubPlan.listed(sm.planet_id, i):
		return {}
	if trip:
		if not ob.walking(card) and (not so.sites or not so.sites.rocket_unlocked() or HubPlan.at_limit(sm.planet_id)):
			return {}
	else:
		# Walking home for upgrades leaves the job at its original base.
		# A short rocket bill keeps Juno on local salvage until it's paid.
		if not so.sites or not so.sites.purpose or so.sites.purpose.site == i or not HubPlan.seen(i):
			return {}
		if pad and not GameState.can_afford_all(YardBuilds.def("shuttle").get("cost", {})):
			return {}
	return {"destination": HubPlan.hub_name(sm.planet_id, i), "site": i}


func map_names() -> Array:
	var sm: SiteManager = so.globe.site_manager if so and so.globe else null
	if not sm:
		return []
	var pid := sm.planet_id
	var rocket := so.sites != null and so.sites.rocket_unlocked()
	var trip := -1 if rocket or not PlanetSteps.guided(pid) else int(_journey(sm).get("site", -1))
	var names := []
	for i: int in sm.sites.size():
		var known := i == trip or hub_named(pid, i, rocket)
		names.append(HubPlan.hub_name(pid, i) if known and HubPlan.has_plan(pid) and HubPlan.listed(pid, i) else "")
	return names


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
	var here := _map_site(sm)
	var trip := int(_journey(sm).get("site", -1)) if PlanetSteps.guided(pid) else -1
	for i: int in idx:
		out.append(_map_area(sm, i, plan, i == here and i != trip, i == trip))
	return out


func _map_site(sm: SiteManager) -> int:
	var hp := so.sites.purpose if so.sites else null
	return hp.hud_site() if hp and hp.sm == sm else sm.nearest


func _map_area(sm: SiteManager, i: int, plan: bool, here: bool, announced := false) -> Dictionary:
	var rc := sm.region_counts(i)
	var kind := "locked"
	if (plan and HubPlan.is_home(sm.planet_id, i)) or (not plan and i == 0):
		kind = "home"
	elif HubPlan.woken(i):
		kind = "awake"
	elif announced or HubPlan.seen(i) or not plan:
		kind = "asleep"
	var nm := HubPlan.hub_name(sm.planet_id, i) if plan else tr("Base %d") % (i + 1)
	var counted := sm.all_regions_count() or (i < sm.built.size() and sm.built[i] != 0)
	return {"name": "?" if kind == "locked" else nm, "ok": rc.x, "n": rc.y, "kind": kind, "here": here, "counted": counted}


## The map has room for the main route. Extra bases still contribute to
## the planet, and a visited side stop gets its own local headline.
func map_survey() -> Dictionary:
	var sm: SiteManager = so.globe.site_manager if so and so.globe else null
	if not sm:
		return {}
	var out := {"counts": sm.live_counts(), "destination": _journey(sm).get("destination", "")}
	var i := _map_site(sm)
	if i >= 0 and i < sm.sites.size() and HubPlan.has_plan(sm.planet_id) and not HubPlan.is_main(sm.planet_id, i):
		var area := _map_area(sm, i, true, true)
		out["local"] = area if area.kind != "locked" and area.n > 0 else {}
	# Count the same network as the rocket, keeping the six route rows.
	# A sleeping town still needs a complete survey to earn its tick.
	var pid := sm.planet_id
	if PlanetSteps.guided(pid) and HubPlan.awake_progress(pid).y > HubPlan.main_total(pid):
		var sides := []
		for entry: Dictionary in HubPlan.entries(pid):
			var site := int(entry.site)
			if site < sm.sites.size() and not HubPlan.is_main(pid, site):
				sides.append(out.local if site == i else _map_area(sm, site, true, false))
		out["side_areas"] = sides
	return out


## A flight list, a visit or the current journey can supply a name.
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
	var late := LateDirector.of(so.w)
	if late and late.placer and late.placer.is_open:
		return  # Garden Mode has the screen: Tab opened the map over it, and closing the map gave Lumi his legs back under the placer
	if so.sites and so.sites.picker and so.sites.picker.is_open:  # [v2map] the rocket's list is up
		return
	if so.w.get("launching") == true or (so.sites and so.sites.hop and so.sites.hop.flying):
		return  # the globe hangs at Lumi, who flies with the ship: a dot, or nothing
	so.set_input(false)
	GameState.flags["map_seen"] = true  # [v10pace] the card's "Look at the map" step (item 109; v10ui's map sets it too)
	survey.open_view()


func _unhandled_input(event: InputEvent) -> void:
	if Settings.just_pressed(event, "open_globe") and not survey.is_open:
		# In the Command view Tab and Y are the next job (robots/sphere/sphere_command.gd).
		if so.cam.view == "command" and Settings.is_order(event):
			return
		open_survey()
		get_viewport().set_input_as_handled()


## [v1yard] GlimDirector's Glim (once found) lights by this sky; Lumi's own lamp goes then.
func _sync_glim() -> void:
	var gd: GlimDirector = GlimDirector.of(so.w)
	glim = gd.bot if gd else null
	if not is_instance_valid(glim):
		return
	if not is_instance_valid(glim.sky):
		glim.sky = sky
	so.day.release_lamp()


func _process(_delta: float) -> void:
	if not is_instance_valid(glim) and Glim.is_found():
		_sync_glim()
	so.day.update_lamp(sky.daylight)
	sky.fog_scale = 0.27 if so.cam and so.cam.view == "command" else 1.0
	# [first-hour] The dust is a low layer: from the air (the rocket, a high camera) the eye looks
	# down through little of it. It was one flat veil that hid the town from the pod and the rocket.
	var vc: Camera3D = get_viewport().get_camera_3d()
	if vc and so.globe and so.globe.terrain:
		var alt: float = vc.global_position.length() - so.globe.terrain.R
		sky.fog_scale = minf(sky.fog_scale, lerpf(1.0, 0.2, smoothstep(25.0, 220.0, alt)))
	so.day.stats["local_time"] = sky.time_of_day
	so.day.stats["daylight"] = sky.daylight
