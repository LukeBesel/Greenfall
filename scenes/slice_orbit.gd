class_name SliceOrbit
extends Node
## [orbB] The slice on the walkable globe (--orbit). scenes/slice.gd hands its build to this node
## and routes a few calls here (tagged `# [orbB]` hooks); the slice keeps being `world` for
## Patch, the HUD, the Depot and every system, so systems port one at a time by moving out of
## the "not ported yet" list below.
##
## Built here: the globe (OrbitPlanet: survey, terrain, cells, streamer, SphereField as the
## slice's `field`, SphereJunkView as its `view`, sites, gravity), sky and day/night (OrbitDay),
## stand-in crews (OrbitCrews), the real Patch on a SphereMotor with SphereCam, the HUD, the
## Depot on the start pad, Lumi Level, the pause menu, hex levels (sparse), the Hub (logic; the
## site prefab shows its stage), the workbench + Upgrades, Research/Achievements/Codex, music,
## WREN + subtitles, Goals, Tutorial, Requests, Interactables, WorldEvents, the Signal Tower,
## Extras (CD player, nursery, album), the Telescope, Camp (broken
## bench, trash bin, yard builds), Glim, the crashed pod, CoreCharge, Objectives (+ the cell
## outline), the garden (sparse, per cell). Yard systems stand on orbD's hub-0 anchors (yard_slot).
## GameState.world is the start site's own dict (GameState.use_orbit_world).
## Not here: CityLayout/CityView/StreetDressing/litter/far junk/water (orbD sites), Fleet/robot
## builder/Command view (orbC), SkyDirector/GlobeView/FutureLayer, the intro cinematic and photo
## mode (orbE); frontier districts (retired on the globe). Fauna, eggs, outposts
## and Garden Mode's decor run per hub (HubFrame).
##
## Dev flags (phase A's, now on the slice): --orbit-walk[=boost] --orbit-lap-quit,
## --orbit-scoop, --orbit-cash --orbit-cash-quit, --orbit-view=follow|ground|command,
## --orbit-day=MIN, --orbit-time=0..1, --orbit-presim=MIN, --orbit-hubs=N, --orbit-cam=D,P,
## --orbit-bots=N (stand-in SphereBots, default 4). [v6flat] The phase A prototype scenes
## (--orbit=globe, --orbit=v1) are gone.

const SCHEMA: int = OrbitSave.SCHEMA  # GameState.orbit layout: core/save_orbit.gd
const GlimHatFinds := preload("res://systems/glim/glim_hat_finds.gd")
const HEX_MILESTONES: Array[int] = [1, 5, 10, 25, 50, 100, 150, 200, 264]  # slice.gd's, by cell id here

var w: Node3D  # the slice (scenes/slice.gd)
var globe: OrbitPlanet
var day: OrbitDay
var crews: OrbitCrews
var cam: SphereCam
var dev: OrbitDev
var layers: OrbitLayers  # [orbE]
var view_mode: String = "follow"
var sites: OrbitSites  # [orbD]
var mouse_bar: MouseBar
var hub_states: Dictionary = {}  # site index (str) -> {level} (core/save_orbit.gd); the Hub port fills it


## Builds the whole orbit slice into `p_world`. [orbE] Behind the loading screen (a BuildBudget is
## open, scenes/slice.gd `building`) it yields between steps and runs the survey on a thread, so
## the first frame no longer freezes for the whole build; synchronous otherwise (tests, tools).
func build(p_world: Node3D) -> void:
	w = p_world
	var t0: int = Time.get_ticks_msec()
	get_tree().paused = false
	var loaded: bool = false
	if GameState.reload_in_memory:
		GameState.reload_in_memory = false
		loaded = true
	elif not DevHooks.has("fresh"):
		loaded = SaveManager.load_game()
	SaveManager.build_begins(loaded)  # [ss-damage]
	var fresh_landing := not loaded
	var od: Dictionary = OrbitSave.migrate(GameState.orbit) if loaded else {}
	AssetLib.tracing = DevHooks.has("load-report") or DevHooks.has("record-preload")  # [v5load] blocking model loads, to the end of the build
	AssetLib.traced.clear()
	var ck_task: int = BuildBudget.add_task(FaunaSounds.crickets_loop, "crickets") if BuildBudget.active() else -1  # [v5load] the cricket bed's synthesis (pure maths)
	# The native calls used to hold the first yard frame for most of a
	# second. Generate the waveforms alongside the survey, away from Audio.
	var calls := {}
	var calls_task := -1
	if BuildBudget.active() and not Audio.has_sound("glasswing_call"):
		calls = MadeSounds.group("native")
		if calls.is_empty():
			calls_task = BuildBudget.add_task(FaunaNativeSounds.synth_all.bind(calls), "native calls")
	# The planet: --orbit-planet=<id>, else the saved one, else Verdance. Its size is data (GlobeSpec).
	var home_pid: String = str(Homeward.planet_def(maxi(Homeward.current_planet(), 0)).get("id", "verdance"))  # [orbD] a new world after an interplanet flight
	var pid: String = GlobeSpec.current_id() if DevHooks.has("orbit-planet") else str(od.get("planet_id", home_pid))
	OrbitPreload.planet = pid
	if BuildBudget.active():
		BuildBudget.step("scene file")
		await ShaderPreheat.run(pid)
		BuildBudget.step("graphics preparation")
	if not OrbitPreload.one_at_a_time():
		BuildBudget.ahead(OrbitPreload.build_files())
	var preload_n: int = OrbitPreload.start()  # [orbE] junk models load on threads while the planet builds
	OrbitPreload.snapshot_ahead()  # beside the planet's survey, which this thread only waits for
	var spec: Dictionary = GlobeSpec.of(pid)
	PlanetCfg.use_planet(pid)  # [v7planet] life, hub plan, sky and sound follow the globe's planet (core/planet_cfg.gd)
	var snd_out: Dictionary = {}
	var snd_task: int = BuildBudget.add_task(Audio.planet_sound_work(pid, snd_out), "planet sound") if BuildBudget.active() else -1  # [O051] the planet's instruments and ambience bed (pure maths)
	if pid != home_pid:  # [v7planet] a planet outside the campaign's current one (--orbit-planet): its own name on the HUD
		Economy.planet["name"] = PlanetCfg.name_of(pid)
	if int(od.get("freq", spec["frequency"])) != int(spec["frequency"]) or str(od.get("planet_id", pid)) != pid:
		push_warning("[orbit] saved globe is %s f=%d, building %s f=%d fresh" % [od.get("planet_id", "?"), int(od.get("freq", 0)), pid, int(spec["frequency"])])
		od = {}
		loaded = false
		GameState.orbit = {}
	var seed_v: int = int(DevHooks.get_f("seed", float(od.get("seed", spec.get("seed", 4471)))))
	globe = OrbitPlanet.new()
	globe.name = "Globe"
	w.add_child(globe)
	# An old flat save without a globe yet: its survey and bases move onto this globe (OrbitMigrate).
	var migrate: bool = loaded and od.is_empty() and OrbitMigrate.can_migrate(int(spec["frequency"]))
	# Older globes may have only wake totals and no individual workshop receipts.
	if pid == "verdance" and od.is_empty() and not migrate:
		GameState.flags["verdance_repair_route"] = true
		if fresh_landing:
			GameState.flags["wend_local_route"] = true
	var report: Dictionary = {}
	var hook := Callable()
	if migrate:
		hook = func(g: OrbitPlanet) -> void: report.merge(OrbitMigrate.apply(g))
	if DevHooks.has("load-report"):  # [orbE] the stretch before the first yield
		print("[orbit-load] before globe: %d ms" % (Time.get_ticks_msec() - t0))
	BuildBudget.span(0.0, 0.13)
	globe.shore_v = JourneyGround.VERSION if od.is_empty() else int(od.get("shore", 0))  # [journey] a save keeps the ground it was made on
	if DevHooks.has("shore-old"):  # dev: the survey's ground as before (before/after frames)
		globe.shore_v = 0
	globe.bellford_v = BellfordRiver.VERSION if od.is_empty() else int(od.get("bellford", 0))  # [bellford] a save keeps its river (or none)
	if DevHooks.has("no-river"):  # dev: the start city without the Wend (before/after frames)
		globe.bellford_v = 0
	globe.mix = PlanetCfg.block(pid, "mix") if od.is_empty() else (od.get("mix", {}) as Dictionary)  # [planet-world] a save keeps its seas
	globe.refill_old_pads = not od.is_empty() and int(od.get("pads", 1)) < OrbitPlanet.PADS_V  # [v10base] an older save: junk back round the far pads
	await globe.build(seed_v, spec, int(DevHooks.get_f("orbit-hubs", -1.0)), od.get("planet", {}), od.get("cells", {}), OrbitSave.site_cells(od), hook)
	BuildBudget.span(0.13, 0.15)
	hub_states = (od.get("hubs", {}) as Dictionary).duplicate(true)
	# GameState.world is the start site's own dict on the globe (the flat one is kept for saves).
	GameState.use_orbit_world(OrbitMigrate.hub_world() if migrate else ((od.get("hub_worlds", {}) as Dictionary).get("0", {}) as Dictionary).duplicate(true))
	if migrate:
		hub_states = report.get("hubs", {})
		GameState.orbit = {"migrated": "flat_v%d" % GameState.SAVE_VERSION, "hubs": hub_states}
		var crew_n: int = ((report.get("crew", {}) as Dictionary).get("robots", []) as Array).size()
		print("[orbit] migrated a flat save: %s, %d robots" % [JSON.stringify({"ok": report.get("ok"), "changed6": report.get("changed6"), "cells": report.get("cells"), "cleaned": report.get("cleaned"), "hubs": hub_states}), crew_n])
	if od.has("field"):
		globe.field.apply_dict(od["field"])
	w.set("planet", globe.planet)
	w.set("field", globe.field)
	w.set("view", globe.junk_view)
	w.set("anchor_cell", globe.start_cell())
	w.set("hub_index", 0)
	w.set("district_name", pid.capitalize())
	day = OrbitDay.new()
	day.name = "Day"
	w.add_child(day)
	day.build(w, globe.grid.centers[globe.start_cell()])
	crews = OrbitCrews.new()
	crews.name = "Crews"
	w.add_child(crews)
	crews.setup(globe)
	BuildBudget.lap("orbit crews setup")
	for i: int in range(1, globe.sites.size() if DevHooks.has("orbit-bots") else 0):  # [orbC] stand-ins only on request: far work is the crew's
		crews.add_far_crew(int(globe.sites[i]["cell"]), 0.25 + 0.05 * (i % 4))
	if DevHooks.has("orbit-presim"):
		var all_crews: Array[Dictionary] = []
		for i: int in globe.sites.size():
			all_crews.append({"hub": int(globe.sites[i]["cell"]), "rate": 0.5 + 0.1 * (i % 4), "acc": 0.0})
		crews.tick(all_crews, DevHooks.get_f("orbit-presim", 120.0) * 60.0)
	var cubes_root := Node3D.new()
	cubes_root.name = "Cubes"
	w.add_child(cubes_root)
	w.set("_cubes_root", cubes_root)
	await BuildBudget.check("orbit crews")  # [orbE]
	var tq: int = Time.get_ticks_msec()  # [orbE] load breakdown
	BuildBudget.span(0.15, 0.40)
	await OrbitPreload.warm()  # [v5load] the build's own models: files from the loader threads, meshes within budget
	BuildBudget.span(0.40, 0.60)
	var site: Node3D = await globe.build_start_site()
	BuildBudget.sub(0.85)
	BuildBudget.lap("orbit start site")
	BuildBudget.step("start town")
	if DevHooks.has("load-report"):  # [orbE] what the start site loads on the main thread
		print("[orbit-load] start site %d ms" % (Time.get_ticks_msec() - tq))
	await BuildBudget.check("orbit start site")  # [orbE]
	# The site's deferred footprint probe and anchor fix (physics queries and flood fills, yielding
	# themselves): wait for it here, so it never stacks with a build slice or outlives the loader.
	await BuildBudget.pause("site probe")
	var wait_t: int = Time.get_ticks_msec()
	while BuildBudget.active() and globe.site_manager and not globe.site_manager.probed.has(0) and Time.get_ticks_msec() - wait_t < 30000:
		await BuildBudget.pause("site probe")
	BuildBudget.span(0.60, 0.65)
	_build_patch(not loaded)
	BuildBudget.lap("orbit patch")
	BuildBudget.step("reach check, Lumi")
	await BuildBudget.check("orbit patch")  # [v5load]
	_build_depot(site)
	BuildBudget.lap("orbit depot")
	await BuildBudget.check("orbit lumi")  # [orbE]
	await PlanetHooks.make_ready(PlanetCfg.current)
	BuildBudget.step("planet's own scripts")
	sites = OrbitSites.attach(self)  # [orbD] sled, rocket hops, planet %, site state
	CleanMarks.attach(w)  # what each "Clean N%" step puts in the world; here, before any trash is laid on their ground
	PlanetHooks.forget()
	BuildBudget.sub(0.5)
	BuildBudget.lap("orbit sites attach")
	await BuildBudget.check("orbit sites")  # [v5load]
	_build_hub()
	BuildBudget.lap("orbit hub")
	await BuildBudget.check("orbit hub")  # [v5load]
	_build_bench()
	BuildBudget.lap("orbit bench")
	await BuildBudget.check("orbit bench")  # [v5load]
	crews.build_crew(self)  # [orbC] the robot crew (planet/orbit/orbit_crews.gd)
	BuildBudget.lap("orbit build_crew")
	BuildBudget.step("depot, sites, hub, bench, crew")
	if DevHooks.has("orbit-bots"):  # [orbC] stand-in bots only on request (the crew replaces them)
		crews.spawn_demo_bots(globe.start_cell(), int(DevHooks.get_f("orbit-bots", 4.0)), w)
	await BuildBudget.check("orbit crew")  # [orbE]
	BuildBudget.span(0.65, 0.7)
	var garden := Garden.new()  # sparse: a cell's slots come when Lumi plants or waters near it
	garden.name = "Garden"
	garden.world = w
	garden.sparse = true
	w.add_child(garden)
	w.set("garden", garden)
	await garden.setup(BuildBudget.active())
	BuildBudget.lap("orbit garden")
	BuildBudget.span(0.7, 0.8)
	if not AutoGrow.on():  # [v13goals] nothing to plant or water: no soil mounds, drops or rings
		GardenMarks.attach(w)  # [v4grow] #51: soil mounds, sprouts, thirsty drops, cell rings, the can's ring
	var hl := HexLevels.new()  # sparse: only cleaned cells are tracked; levels also go to SphereCells
	hl.name = "HexLevels"
	hl.world = w
	hl.sparse = true
	w.set("hex_levels", hl)  # before add_child: its tree-entered hooks may read world.hex_levels
	w.add_child(hl)
	hl.setup()
	BuildBudget.lap("orbit hexlevels")
	EventBus.hex_level_changed.connect(_on_hex_level)
	LifeCfg.use_planet(str(globe.spec.get("id", "verdance")))  # [v6life] data/life.json, per planet
	if not DevHooks.has("life-off"):  # [v6life] clean ground greens over (plants/cell_verdure.gd)
		var cv := CellVerdure.new()
		w.add_child(cv)
		cv.setup(w, globe)
		var fl := Flutter.new()  # butterflies and fireflies over planted cells (plants/flutter.gd)
		w.add_child(fl)
		fl.setup(w, globe)
		var la := LifeAmbience.new()  # wind over junk, leaves over green (audio/life_ambience.gd)
		w.add_child(la)
		la.setup(w, globe, LifeCfg.planet_id)  # its bed: data/sound.json planets.<id>.ambience.life
		BuildBudget.lap("orbit verdure")
		await BuildBudget.check("orbit verdure")
	var lumi_level := LumiLevel.new()
	lumi_level.name = "LumiLevel"
	lumi_level.world = w
	w.add_child(lumi_level)
	w.set("lumi_level", lumi_level)
	BuildBudget.lap("orbit lumilevel")
	var rain_bed := RainBed.new()  # the sound of a shower; silent without a Rainfall node (audio/rain_bed.gd)
	w.add_child(rain_bed)
	rain_bed.setup(w)
	var weather_sounds := WeatherSounds.new()  # quiet beds of the planet's weather (audio/weather_sounds.gd)
	w.add_child(weather_sounds)
	weather_sounds.setup(w)
	if BuildBudget.active():
		await BuildBudget.pause("orbit before hud")
	if not (DevHooks.has("orbit-nohud") or DevHooks.has("no-hud")):
		var hud := HUD.new()
		hud.patch = w.get("patch")
		hud.world = w
		w.add_child(hud)
		w.set("hud", hud)
	var pm := PauseMenu.new()
	w.add_child(pm)
	pm.closed.connect(on_modal_closed)
	w.set("pause_menu", pm)
	Settings.pad_lost.connect(_on_pad_lost)
	BuildBudget.lap("orbit hud+pause")
	BuildBudget.step("garden, green, HUD")
	await BuildBudget.check("orbit hud")  # [orbE]
	_build_upgrades()
	BuildBudget.lap("orbit upgrades")
	await BuildBudget.check("orbit upgrades")
	w.call("_setup_research_codex")  # slice.gd's own: Research, Achievements, the Codex (UI + data)
	BuildBudget.lap("orbit codex")
	BuildBudget.step("upgrades, codex")
	await BuildBudget.check("orbit codex")  # [orbE]
	await BuildBudget.join(ck_task)  # [v5load]
	if calls_task >= 0:
		await BuildBudget.join(calls_task)
	if not calls.is_empty():
		FaunaNativeSounds.ensure(calls)
	if snd_task >= 0:
		await BuildBudget.join(snd_task)
		Audio.adopt_planet_sound(snd_out)
	BuildBudget.sub(0.2)
	if BuildBudget.active():
		await RobotVisual.fetch_parts()
		await FaunaModels.prewarm()  # [v5load] the animals' procedural meshes, before the hub frame makes the wildlife
		StorySfx.ensure()  # [v6qa] the eggs' synthesised sounds (40 ms): behind the loader, not at the first hub switch (a save loaded between hubs)
		await BuildBudget.check("story sfx")
	_build_story()
	BuildBudget.lap("orbit story")
	BuildBudget.step("sounds, robots, animals")
	await _build_yard_systems()
	BuildBudget.sub(0.75)
	BuildBudget.lap("orbit yard systems")
	BuildBudget.step("yard systems")
	await BuildBudget.check("orbit story")  # [orbE]
	if loaded and not migrate:
		restore_world()
		await _build_far_hub()
	elif migrate:
		(w.get("patch") as Patch).restore_cargo(OrbitMigrate.lumi_cargo())
		crews.restore_crew(self, {"robots": report.get("crew", {})})  # [oldsaves]
	globe.stats["site_patch_hud_ms"] = Time.get_ticks_msec() - tq
	tq = Time.get_ticks_msec()
	if BuildBudget.active():
		await BuildBudget.pause("orbit before layers")
	var juno := JunoHub.new()  # the one button for the map, the robots, the goals, the music and the rest
	juno.world = w
	w.add_child(juno)
	mouse_bar = MouseBar.new()  # the mouse on its own (Settings.mouse_only)
	mouse_bar.world = w
	w.add_child(mouse_bar)
	layers = await OrbitLayers.attach(self)  # [orbE] sky + day/night, Glim, future layer, survey, system map, photo mode
	globe.stats["layers_ms"] = Time.get_ticks_msec() - tq
	BuildBudget.lap("orbit layers")
	BuildBudget.step("layers")
	await BuildBudget.check("orbit layers")  # [orbE]
	await LowDetail.join_shadows(w)
	BuildBudget.span(0.8, 1.0)
	var tw: int = Time.get_ticks_msec()
	await OrbitPreload.finish()  # [orbE] models were loading on threads all along; the settle seats them
	BuildBudget.sub(0.05)
	globe.stats["preload_wait_ms"] = Time.get_ticks_msec() - tw
	globe.stats["preload_models"] = preload_n
	BuildBudget.lap("orbit preload finish")
	BuildBudget.step("shadows, files")
	globe.update_centres()
	var t2: int = Time.get_ticks_msec()
	globe.defer_fill = BuildBudget.active()  # [v5load] the first ring's junk fills in slices (refresh_junk_async)
	if BuildBudget.active():
		globe.junk_view.prepare_async()  # beside the chunks: refresh_junk_async() waits for it
	await globe.streamer.settle_async(20000, not DevHooks.has("orbit-settle-all"))  # [orbE] near chunks only; the rest streams in
	BuildBudget.sub(0.4)
	BuildBudget.step("near ground")
	globe.stats["settle_ms"] = Time.get_ticks_msec() - t2
	var t3: int = Time.get_ticks_msec()
	await globe.refresh_junk_async()
	BuildBudget.sub(0.95)
	OrbitPreload.done()  # [v5load] the surface copies the worker mesh tasks read
	FirstPicture.let_go()
	globe.stats["junk_fill_ms"] = Time.get_ticks_msec() - t3
	if loaded and not migrate:
		_step_out_of_machines()
	BuildBudget.lap("orbit junk fill")
	BuildBudget.step("junk")
	await BuildBudget.check("orbit junk")  # [orbE]
	await ShaderPreheat.finish()
	Settings.apply_quality_to_tree(w)
	QualityUpscale.follow()  # after the preset: that switches TAA on, and MetalFX does not go with it
	day.after_quality(view_mode == "command")
	BuildBudget.lap("orbit quality")
	BuildBudget.step("graphics preparation, the rest")
	if DevHooks.has("give"):
		GameState.add_currency("cubes", BigNum.from_float(DevHooks.get_f("give", 100.0)))
	Pace.sync_flags()
	dev = OrbitDev.new()
	dev.name = "OrbitDev"
	dev.so = self
	w.add_child(dev)
	if DevHooks.has("perf-split"):
		w.add_child(PerfSplit.new())
	if DevHooks.has("tri-split"):  # dev: triangles a group, picture and shadows apart (tools/tri_split.gd)
		var ts: Node = DevHooks.tool("tri_split").new()
		ts.so = self
		w.add_child(ts)
	if DevHooks.has("pix-split"):  # dev: what a frame costs, pixels or triangles or draws (tools/pix_split.gd)
		var ps: Node = DevHooks.tool("pix_split").new()
		ps.so = self
		w.add_child(ps)
	if DevHooks.has("motion-shots"):
		w.add_child(load("res://tools/motion_shots.gd").new())
	if not w.get("bot") and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	w.add_to_group("persist")
	var g: OrbitPlanet = globe
	print("[orbit] %s f=%d near ring: pieces=%d landmarks=%d mounds=%d" % [pid, g.grid.freq, g.field.piece_pos.size(), g.field.landmarks.size(), g.junk_view.mound_count()])
	print("[orbit] slice on the globe: R=%.0fm hexes=%d around=%.1fkm hubs=%d (nearest hub mean %.0fm, min %.0fm) loaded=%s built=%dms planet=%dms grid=%dms settle=%dms junk_fill=%dms" % [
		g.grid.radius_m, g.grid.cell_count(), TAU * g.grid.radius_m / 1000.0, g.sites.size(), g.hub_spacing(false), g.hub_spacing(true),
		str(loaded), Time.get_ticks_msec() - t0, g.stats["planet_ms"], g.stats["grid_ms"], g.stats["settle_ms"], g.stats["junk_fill_ms"]])
	if AssetLib.tracing:  # [v5load]
		print("[orbit-load] %d models loaded on the main thread: %s" % [AssetLib.traced.size(), ",".join(AssetLib.traced)])
		if DevHooks.has("record-preload"):
			OrbitPreload.record(AssetLib.traced)
		AssetLib.tracing = false
	if DevHooks.has("load-report"):  # [orbE] where the build time goes
		print("[orbit-load] %s streamer=%s chunks=%d cells/chunk=%d" % [JSON.stringify(g.stats), JSON.stringify(g.streamer.stats), g.grid.chunk_count(), g.grid.cell_count() / maxi(g.grid.chunk_count(), 1)])
	SaveManager.build_done()  # [ss-damage]
	if w.get("building") != true:  # [orbE] behind the loader, slice.gd emits once it has re-enabled the world
		w.emit_signal("built")
	if DevHooks.has("ui-audit"):  # [v6screens] layout audit of the 2D screens (tools/ui_audit_run.gd)
		DevHooks.tool("ui_audit_run").attach(self)
	if DevHooks.has("yard-probe"):  # [v1yard] junk distance from the pad and pod, what stands at the start
		YardProbe.attach(self)
	if DevHooks.has("ground-probe"):  # [v3qa] floating / sunken props and junk around Lumi
		GroundProbe.attach(self)
	if DevHooks.has("hex-audit"):  # [v8hex] start-area hexes that can't be cleared with the starter tools
		HexAudit.attach(self)
	LifeDev.attach(self)  # [v6life] --life-clean / --life-report
	if DevHooks.has("light-tour"):  # [light] (tools/light_tour.gd)
		DevHooks.tool("light_tour").attach(self)
	if DevHooks.has("feel"):  # [v6feel] scripted feel checks (tools/feel_probe.gd)
		DevHooks.tool("feel_probe").attach(self)
	if DevHooks.has("walk-homecoming"):
		(load("res://tools/walk_homecoming.gd") as GDScript).call("run_dev", self)


func _build_patch(fresh: bool) -> void:
	var g: OrbitPlanet = globe
	var hub_cell: int = g.start_cell()
	# Start near the centre, clear of the crashed pod.
	var spawn_dir: Vector3 = g.terrain.local_to_dir(hub_cell, 0.0, 0.5)
	if DevHooks.has("orbit-spawn"):  # [v1world] dev: --orbit-spawn=x,z[,yaw_deg] metres from the start cell (renders of the junk field)
		var sp: PackedStringArray = DevHooks.get_s("orbit-spawn", "0,0").split(",")
		spawn_dir = g.terrain.local_to_dir(hub_cell, float(sp[0]), float(sp[1]) if sp.size() > 1 else 0.0)
	var north: Vector3 = -SphereGrid.frame(spawn_dir).z
	# Face the first repair, keeping the bin in the same shot. Saved headings and
	# explicit test routes retain their own reference frames.
	if fresh and not DevHooks.has("orbit-spawn") and not DevHooks.has("orbit-walk"):
		var yaw: float = float(PlanetCfg.value(PlanetCfg.current, "arrival_yaw_deg", 0.0))
		north = north.rotated(spawn_dir.normalized(), deg_to_rad(yaw))
	if DevHooks.has("orbit-spawn") and DevHooks.get_s("orbit-spawn", "").split(",").size() > 2:  # [v1world]
		var up_s: Vector3 = spawn_dir.normalized()
		north = north.rotated(up_s, deg_to_rad(float(DevHooks.get_s("orbit-spawn", "").split(",")[2])))
	if DevHooks.has("orbit-walk-in") and g.sites.size() > 1:  # [v6qa] dev: --orbit-walk-in=HUB[,m]: start m (default 470) short of hub HUB on the way from the start, facing it (with --orbit-walk=boost: a walk into a town as it builds)
		var wa: PackedStringArray = DevHooks.get_s("orbit-walk-in", "1").split(",")
		var hd: Vector3 = (g.sites[clampi(int(wa[0]), 1, g.sites.size() - 1)]["transform"] as Transform3D).origin.normalized()
		var sd: Vector3 = g.grid.centers[hub_cell]
		var back_a: float = (float(wa[1]) if wa.size() > 1 else 470.0) / g.terrain.R
		var ax: Vector3 = hd.cross(sd).normalized()
		spawn_dir = hd.rotated(ax, back_a)
		north = (hd - spawn_dir * hd.dot(spawn_dir)).normalized()
	cam = SphereCam.new()
	cam.name = "SphereCam"
	cam.surface = g.surface
	var patch := Patch.new()
	patch.name = "Patch"
	patch.world = w
	match DevHooks.get_s("orbit-walk", "") if DevHooks.has("orbit-walk") else "-":
		"-":
			patch.input = SphereInput.new()
			if DevHooks.has("autoplay"):  # the pacing bot (tools/autoplay.gd), moving along the ground
				var ab: InputSource = DevHooks.tool("autoplay").new(w)
				ab.world_space = true
				patch.input = ab
				w.set("bot", ab)
		"boost":
			patch.input = SphereAutoInput.new(Vector3(0, 0, -1), true)
		_:
			patch.input = SphereAutoInput.new(Vector3(0, 0, -1), false)
	if patch.input is SphereAutoInput:  # [orbD] lap tests detour round mounds and props
		(patch.input as SphereAutoInput).body = patch
	if DevHooks.has("orbit-scoop") and patch.input is SphereAutoInput:
		(patch.input as SphereAutoInput).scoop = true
	patch.enable_sphere(g.surface, cam)
	w.add_child(patch)
	patch.place_on_sphere(g.terrain.ground(spawn_dir), north)
	w.set("patch", patch)
	var friend := preload("res://fauna/trail_cat.gd").new()
	friend.player = patch
	w.add_child(friend)
	cam.target = patch
	w.add_child(cam)
	cam.reset_frame(north)
	# Frame the landing from the playable camera. User zoom and explicit
	# shot overrides still take precedence.
	var framing := PlanetCfg.block(PlanetCfg.current, "play_camera")
	cam.distance = float(framing.get("distance", cam.distance))
	cam.pitch = float(framing.get("pitch", cam.pitch))
	view_mode = DevHooks.get_s("orbit-view", "follow")
	match view_mode:
		"ground":
			cam.distance = 7.5
			cam.pitch = -0.1
		"command":
			cam.view = "command"
			cam.command_height = DevHooks.get_f("orbit-height", 400.0)
	if DevHooks.has("orbit-cam"):
		var a: PackedStringArray = DevHooks.get_s("orbit-cam", "6,-0.3").split(",")
		cam.distance = float(a[0])
		if a.size() > 1:
			cam.pitch = float(a[1])
	cam.snap()
	g.track("lumi", patch)
	g.view_camera = func() -> Vector3: return cam.camera.global_position
	day.body = patch
	day.camera_pos = g.view_camera
	day.add_lamp(patch)


## The cash-in depot on the start site's pad (site-local metres, like any site prefab).
func _build_depot(site: Node3D) -> void:
	var depot := Depot.new()
	depot.name = "Depot"
	depot.world = w
	depot.patch = w.get("patch")
	site.add_child(depot)
	depot.position = Vector3(5.5, 0.0, 3.5)
	depot.rotation.y = -PI * 0.5
	var sp: SitePrefab = globe.site_manager.prefab(0) if globe.site_manager else null  # [orbD] on the site's depot anchor
	if sp:
		depot.transform = sp.anchor_local("depot")
		depot.seat_bin(sp)  # [v3clear] the bin body on the "bin" anchor, inside its bay
	w.set("depot", depot)


# --- The slice API on the globe (slice.gd hooks call these) ------------------------------

func collect_piece(pid: int, by_lumi: bool = false) -> void:
	var field: SphereField = globe.field
	var hid: int = field.piece_hex[pid]
	var became_clean: bool = field.remove_piece(pid)
	globe.write_cell(hid)
	globe.junk_view.hide_piece(pid)
	globe.junk_view.refresh_hex(hid, became_clean)
	if became_clean:
		on_hex_clean(hid, false, {}, by_lumi)


## A bite off a heavy piece (Patch._take_piece): the cell's numbers and its heap follow.
func piece_bitten(pid: int) -> void:
	var hid: int = globe.field.piece_hex[pid]
	var became_clean: bool = globe.field.check_clean(hid)  # [v8hex] a bite can carry a hex over 95%
	globe.write_cell(hid)
	globe.junk_view.piece_bitten(pid)  # [junk2] the piece on the ground gets smaller
	globe.junk_view.refresh_hex(hid, became_clean)
	if became_clean:
		on_hex_clean(hid, false, {}, true)


## slice.gd's _on_hex_clean by cell id: first-clean bonus (a re-dirtied cell pays only the flat
## part again and doesn't count twice), milestones, the first hex's fanfare, the event.
## quiet: [orbC] a robot cleaned it out of Lumi's sight: same bonus, stats and milestones, no
## chime or sparkles.
## Research.unpaid_hex: no bonus (the mail boat clearing its way in a race).
## Visibility is independent of ownership. Nearby robots also play the clear effect.
func on_hex_clean(hid: int, quiet: bool = false, report: Dictionary = {}, by_lumi: bool = false) -> void:
	var field: SphereField = globe.field
	if field.hex_water[hid] == 0:
		globe.cells.set_state(hid, 1)
	var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
	var first: bool = not paid.has(str(hid))
	paid[str(hid)] = true
	GameState.orbit["hexes_paid"] = paid
	var bonus: BigNum = Economy.hex_bonus(field.hex_total[hid] if first else 0.0) if not Research.unpaid_hex else BigNum.zero()
	GameState.add_currency("cubes", bonus)
	if first:
		GameState.inc_stat("hexes_cleaned")
	# The step "Clean 5 hexes" (hex10) counts the crew too. Match its live counter even
	# on an older save whose paid-cell history differs from that counter.
	var ob := w.get("objectives") as Objectives
	var task: Dictionary = ob.current() if ob and first else {}
	var goal_met: bool = task.get("id") == "hex10" and int(GameState.stats.hexes_cleaned) == int(ob.target_of(task))
	# Freeze the displayed change before other rewards can alter the balance.
	# Reports and listeners still receive the full fractional payment.
	var gain := BigNum.from_float(Currencies.local_gain(bonus.to_float())) if not quiet or goal_met else null
	if goal_met:
		ob.clear_receipt = gain
	var parts := 0
	if first and by_lumi:
		parts = HexSalvage.pay(hid)  # [x018] keyed: a rolled-back world does not pay this hex's Parts twice
		if not quiet:
			var spot := field.hex_center(hid)
			CoinFlight.fly_parts(spot + spot.normalized() * 1.2, parts)
	if not report.is_empty():
		# Record the actual payment separately from sales. Never pay on return.
		report["bonus"] = float(report.get("bonus", 0.0)) + bonus.to_float()
		report["parts"] = int(report.get("parts", 0)) + parts
	var center: Vector3 = field.hex_center(hid)
	var u: Vector3 = center.normalized()
	var patch: Patch = w.get("patch")
	if not quiet:  # [orbC]
		FeelFx.hex_done(center, field.hex_size * 1.1, gain)
	if cam and cam.view == "follow" and patch and not Races.running(w):  # its mint outlines would lie over the race's green arrows
		preload("res://art/hex_finish.gd").play(w, globe.grid, globe.surface, hid, center)
	EventBus.hex_cleaned.emit(hid, center, bonus)
	if first:
		if not report.is_empty():
			var levels := w.get("hex_levels") as HexLevels
			if levels and int(levels.levels.get(hid, -1)) == 0:
				var pending: Dictionary = report.get("pending_clean", {})
				pending[str(hid)] = true
				report["pending_clean"] = pending
		var hat := GlimHatFinds.on_clean(hid, center, quiet)
		if by_lumi and hat.is_empty() and not quiet:
			var paint := LumiStyle.find_paint()
			if paint != "":
				var tint := LumiStyle.swatch(paint)
				EventBus.toast.emit(tr("Found %s paint! Try it at the Locker by the workbench.") % tr(str(tint.name)), "story")  # as for a hat: "reward" is never shown
				Audio.play("find", 1.15, -8.0)
				if not Settings.reduced_motion:
					Vfx.burst("sparkle", center, LumiStyle.swatch_color(tint), 1.0)
	EventBus.field_progress_changed.emit(field.cleaned_count, field.junk_hex_count)
	if patch and not quiet:  # [orbC]
		patch.model.set_happy(1.0)
	var n: int = cleaned_by_lumi()
	if n == 1 and first and not quiet:  # [orbC]
		# The camera can already be following the next pile when the pay
		# rises over this cell. Mirror the actual deposit on its green tick.
		if ob and ob.current().get("id") == "hex":
			ob.clear_receipt = gain
		EventBus.hitstop_requested.emit(0.45, 0.25)
		Audio.play_turn("fanfare", 1.0, -4.0)  # [sound] takes its turn with the stingers
	if n in HEX_MILESTONES and not GameState.flags.get("hexm_%d" % n, false):
		GameState.flags["hexm_%d" % n] = true
		EventBus.milestone_reached.emit("hexes_%d" % n)
		if n > 1:
			Audio.play_turn("fanfare", 1.0, -5.0)  # [sound] takes its turn with the stingers
			if patch:
				Vfx.burst("confetti", patch.global_position + patch.up() * 1.5, Color.WHITE)
			EventBus.toast.emit(tr("Milestone: %d hexes clean!") % n, "reward")  # [v4calm] cut (the fanfare says it)


## [v10ui] Critic 7: the name of the base Lumi stands at (HUD "GARDEN ROW  BASE", the map's row
## name), "" off any base or on a planet without a base plan.
func base_name_here() -> String:
	var sm: SiteManager = globe.site_manager if globe else null
	if sm == null or sm.nearest < 0 or not HubPlan.has_plan(sm.planet_id):
		return ""
	return HubPlan.hub_name(sm.planet_id, sm.nearest)


## Hexes counted for milestones: the cells this save paid a first-clean bonus for (far crews'
## numbers flip cells clean too, but they are not Lumi's milestones).
func cleaned_by_lumi() -> int:
	return (GameState.orbit.get("hexes_paid", {}) as Dictionary).size()


func _on_hex_level(hid: int, lvl: int) -> void:
	if globe and hid >= 0 and hid < globe.cells.n:
		if lvl > 0 and globe.cells.level[hid] == 0 and crews and w:
			crews.record_clean_level(hid, w.get("hex_levels") as HexLevels)
		globe.cells.set_level(hid, lvl)


func cell_at(pos: Vector3) -> int:
	return globe.cell_at(pos)


## A line that only tells something ("~ ", as a sleeping landmark's from 11 m off) comes last, here and
## in interact_prompt: the workbench or a shard standing in its reach keeps E.
func try_interact(p: Patch) -> void:
	var ia: Interactables = w.get("interactables")
	var told: bool = ia != null and ia.prompt(p.global_position).begins_with("~ ")
	if ia and not told and ia.try_use(p.global_position):
		return
	var fs: FirstSeed = w.get("first_seed")
	if fs and fs.near_tin(p.global_position):  # the Settler seed tin in the greenhouse
		fs.take_tin()
		return
	var cmp: Composter = w.get("composter")
	if cmp and cmp.near(p.global_position):
		cmp.interact()
		return
	var sh: ShardSystem = w.get("shards")
	if sh and sh.nearby(p.global_position) >= 0:  # a memory shard: read it
		var doc: Dictionary = sh.take(p.global_position)
		var dv: DocumentView = w.get("doc_view")
		if not doc.is_empty() and dv:
			set_input(false)
			dv.show_doc(doc)
		return
	if near_bench():
		var camp: Camp = w.get("camp")
		if not _bench_works():
			if camp:
				camp.repair_bench()
			else:
				repair_bench()
		else:
			open_upgrades()
	elif told:
		ia.try_use(p.global_position)


func interact_prompt(p: Patch) -> String:
	var ride: String = sites.interact_prompt() if sites else ""  # [orbD] the hover-sled reads E first, so it shows first
	if ride != "":
		return ride
	var ia: Interactables = w.get("interactables")
	var ip: String = ia.prompt(p.global_position, p.prompt_bill) if ia else ""
	if ip != "" and not ip.begins_with("~ "):
		return ip
	p.prompt_bill.clear()  # the price of what is not offered
	var fs: FirstSeed = w.get("first_seed")
	if fs and fs.near_tin(p.global_position):
		return "seed"
	var cmp: Composter = w.get("composter")
	if cmp and cmp.near(p.global_position):
		return cmp.prompt()
	var sh: ShardSystem = w.get("shards")
	if sh and sh.nearby(p.global_position) >= 0:
		return "shard"
	if near_bench():
		if _at_field_bench():
			return tr("E   Open the workbench")
		var camp: Camp = w.get("camp")
		if camp:
			return camp.bench_prompt()
		if _repairing:
			return ""
		return tr("E   Fix the workbench") if not Camp.bench_ok() else tr("E   Open the workbench")  # [v3clear]
	if crews:
		crews.speak(p)  # [v6crew] standing by a robot: it says what it is doing, or why it can't work
	return ip


func any_modal_open() -> bool:
	if not w.is_inside_tree():  # on the way out to the title, the input guard still asks for a frame
		return false
	var radio := w.get_node_or_null("TunesPicker") as TunesPicker
	if radio and radio.is_open:
		return true
	for k: String in ["pause_menu", "upgrades", "codex", "doc_view"]:
		var m: Node = w.get(k)
		if m != null and bool(m.get("is_open")):
			return true
	for b: Node in w.get_tree().get_nodes_in_group("bot_bay"):  # [v10pace] a Bot Bay's own screen
		if b is BotBay and (b as BotBay).is_open():
			return true
	# Garden Mode has Lumi's keys and the camera without pausing: the map opened over it, and a
	# story film's end gave the keys and the HUD back under it.
	var late := LateDirector.of(w)
	return late != null and late.placer != null and late.placer.is_open


## A screen is up, counting the ones any_modal_open() leaves out for the story's sake (the map,
## the system map, the rocket's list) and any screen that pauses the game (photo mode):
## no key opens a second screen over it. Also while the opening film plays.
func any_screen_open() -> bool:
	if w == null or not w.is_inside_tree():
		return false
	if any_modal_open() or w.get_tree().paused:
		return true
	var juno := JunoHub.of(w)
	if juno and juno.holds_play():
		return true
	if mouse_bar and mouse_bar.is_open:
		return true
	var film: Variant = w.get("intro")
	if film is Intro and (film as Intro).busy():  # the opening film: Esc skips it, nothing opens over it
		return true
	if layers and ((layers.survey and layers.survey.is_open) or (layers.system_map and layers.system_map.is_open)):
		return true
	return sites != null and sites.picker != null and sites.picker.is_open


# --- Story, music, goals (no flat geometry) ---------------------------------------------

## The systems the flat slice builds after the board that only read world state: music, WREN and
## the subtitles, goals, the restart checklist (tutorial), the Requests board.
func _build_story() -> void:
	var music := MusicHooks.new()
	music.world = w
	w.add_child(music)
	w.set("music", music)
	var wren := Wren.new()
	wren.world = w
	w.add_child(wren)
	w.set("wren", wren)
	var subs := Subtitles.new()
	w.add_child(subs)
	wren.line_out.connect(subs.show_line)
	var goals := Goals.new()
	goals.name = "Goals"
	goals.world = w
	w.add_child(goals)
	w.set("goals", goals)
	w.add_child(LateRadio.new())
	var tut := Tutorial.new()
	tut.world = w
	w.add_child(tut)
	w.set("tutorial", tut)
	if DevHooks.has("clarity-log"):  # [v3clear] what the player is told, over time (tools/clarity_log.gd)
		w.add_child(DevHooks.tool("clarity_log").new(w))
	if DevHooks.has("read-log"):  # every text on screen, in the order it comes up (tools/read_log.gd)
		DevHooks.tool("read_log").attach(w.get_tree() if w.is_inside_tree() else Engine.get_main_loop() as SceneTree)
	var ct := Contracts.new()
	ct.name = "Contracts"
	ct.world = w
	w.add_child(ct)
	w.set("contracts", ct)


# --- Yard systems on the start site's anchors ---------------------------------------------

## Where a yard system stands: the hub-0 prefab's named anchor (orbD), else its flat yard spot
## on the pad. Returns [parent, local transform].
func yard_slot(anchor: String, flat_pos: Vector3) -> Array:
	var sm: SiteManager = globe.site_manager
	var sp: SitePrefab = sm.prefab(0) if sm else null
	if sp and sp.anchor_names().has(anchor):
		return [sp, sp.anchor_local(anchor)]
	return [sp if sp else globe.start_site, Transform3D(Basis(), flat_pos)]


func _build_yard_systems() -> void:
	var ia := Interactables.new()  # generic E-interactables (eggs, relay, bin, tower, ...)
	ia.name = "Interactables"
	w.add_child(ia)
	BuildBudget.lap("yard:ia")
	await BuildBudget.check("yard:ia")  # [v5load]
	w.set("interactables", ia)
	if sites and sites.sm and sites.sm.planet_id == "verdance":
		preload("res://planet/sites/scrap_beetles.gd").attach(sites, w.get("patch"))
		preload("res://systems/usb_clues.gd").attach(self)
		preload("res://systems/field_relics.gd").attach(self)
		preload("res://fauna/pet_friends.gd").attach(self)
		preload("res://planet/sites/road_folk.gd").attach(self)
		DuckConvoy.attach(self)  # the lost rubber ducks (data/ducks.json)
	else:
		preload("res://planet/sites/road_folk_lifts.gd").join(self)  # what wants a lift on the later planets
	var ev := WorldEvents.new()  # world events + the cleaning streak (systems/events.gd)
	ev.name = "WorldEvents"
	ev.world = w
	w.add_child(ev)
	BuildBudget.lap("yard:ev")
	await BuildBudget.check("yard:ev")  # [v5load]
	w.set("events", ev)
	SignalTower.migrate(w)  # WREN only talks through the Signal Tower (story/signal_tower.gd)
	if GameState.current_hub == 0:
		var tower := SignalTower.new()
		tower.name = "SignalTower"
		tower.world = w
		var slot: Array = yard_slot("signal_tower", SignalTower.pos())
		w.add_child(tower)  # a child of the slice, as on the flat game (HubBuilds and the bot look it up)
		tower.global_transform = (slot[0] as Node3D).global_transform * (slot[1] as Transform3D)  # after its _ready
	await _attach_extras()
	BuildBudget.lap("yard:_attach_extras")
	await BuildBudget.check("yard:_attach_extras")  # [v5load]
	var scope := Telescope.new()  # the Telescope + remote progress (automation/telescope.gd)
	scope.name = "Telescope"
	scope.world = w
	w.add_child(scope)
	BuildBudget.lap("yard:scope")
	await BuildBudget.check("yard:scope")  # [v5load]
	# Its model sits at _pos() in its own frame: put that point on the "telescope" anchor.
	var tslot: Array = yard_slot("telescope", scope.call("_pos"))
	scope.global_transform = (tslot[0] as Node3D).global_transform * (tslot[1] as Transform3D) * Transform3D(Basis(), -(scope.call("_pos") as Vector3))
	await _attach_camp()
	BuildBudget.sub(0.4)
	BuildBudget.lap("yard:_attach_camp")
	await BuildBudget.check("yard:_attach_camp")  # [v5load]
	Banter.attach(w)  # Lumi and Juno's rare small talk (story/banter.gd)
	MachineMoods.attach(w)  # the bin burps, the scale bows (story/machine_moods.gd)
	await OddFinds.attach(self)  # the odd things in the trash and their crate (story/odd_finds.gd)
	GlimDirector.attach(w)  # Glim the lantern bot: light, hex scanner, upgrades, looks (systems/glim/)
	BuildBudget.lap("yard:GlimDirector")
	await BuildBudget.check("yard:GlimDirector")  # [v5load]
	await _start_intro_or_place_pod()  # [orbE] the intro cinematic on the globe (new games); else the pod as before
	BuildBudget.lap("yard:_start_intro_or_place_pod")
	await BuildBudget.check("yard:_start_intro_or_place_pod")  # [v5load]
	var cc := CoreCharge.new()  # Lumi's Bloom Core charge and its story beats (story/core_charge.gd)
	cc.name = "CoreCharge"
	cc.world = w
	w.add_child(cc)
	VerdanceEnding.on_world_ready(w)  # [g8film] the ark over the town in a save that has seen the ending; dev --verdance-ending
	BuildBudget.lap("yard:cc")
	await BuildBudget.check("yard:cc")  # [v5load]
	w.set("core_charge", cc)
	var obj := Objectives.new()  # WREN's last message after the intro + the objective card and outline
	obj.world = w
	w.add_child(obj)
	BuildBudget.lap("yard:obj")
	await BuildBudget.check("yard:obj")  # [v5load]
	w.set("objectives", obj)
	await _build_hub_frame()
	BuildBudget.sub(0.65)
	BuildBudget.lap("yard:_build_hub_frame")
	await BuildBudget.check("yard:_build_hub_frame")  # [v5load]
	_attach_seed_economy()
	BuildBudget.lap("yard:_attach_seed_economy")
	await BuildBudget.check("yard:seed economy")  # [v5load]
	_attach_shards()
	BuildBudget.lap("yard:_attach_shards")
	await BuildBudget.check("yard:shards")  # [v5load]
	var bloom := Bloom.new()  # post-game milestones + Seed Ark (systems/bloom.gd)
	bloom.name = "Bloom"
	bloom.world = w
	w.add_child(bloom)
	BuildBudget.lap("yard:bloom")
	LateDirector.attach(w)  # Homeward, the Ark Bridge, world look/story, Garden Mode (its decor per hub in the frame)
	BuildBudget.lap("yard:LateDirector")
	# [v5load] The greenhouse builds deferred (after everything above, as before): behind the loader
	# it gets a frame of its own instead of landing on top of the next build slice (a 190 ms frame).
	if BuildBudget.active():
		await BuildBudget.pause("yard:late")
	_attach_first_seed.call_deferred()
	if BuildBudget.active():
		await BuildBudget.pause("yard:first seed")


## A yard spot in world space (the anchor's origin, or the flat yard spot on the pad).
func yard_point(anchor: String) -> Vector3:
	var flat: Vector3 = YardBuilds.pos(anchor, Vector3.ZERO) if YardBuilds.def(anchor).size() > 0 else Vector3.ZERO
	var slot: Array = yard_slot(anchor, flat)
	return (slot[0] as Node3D).global_transform * (slot[1] as Transform3D).origin


## The radio and nursery stand on the start site's anchors. The caretakers
## wander in the nursery's frame so they move with it.
func _attach_extras() -> void:
	var ex: ExtrasDirector = ExtrasDirector.attach(w)
	await BuildBudget.idle()  # [v5load] its setup hands frames back behind the loader
	if ex == null:
		return
	if ex.radio:
		_seat_radio(ex.radio)
	if ex.nursery:
		var slot2: Array = yard_slot("nursery", ex.nursery.position)
		ex.nursery.global_transform = (slot2[0] as Node3D).global_transform * (slot2[1] as Transform3D)
		ex.nursery.set("center", ex.nursery.global_position)


## The radio lies on the deck until the first base upgrade, then stands on its yard anchor.
func _seat_radio(r: Radio) -> void:
	var slot: Array = yard_slot("radio", Radio.POS)
	var low := r.on_floor()
	if low:
		slot[1] = Transform3D(Basis(Vector3.UP, deg_to_rad(Radio.FLOOR_YAW)), Radio.FLOOR)
	r.global_transform = (slot[0] as Node3D).global_transform * (slot[1] as Transform3D)
	var reach: Node3D = r.get("_anchor") as Node3D
	if reach:
		reach.global_position = r.global_position + r.global_basis.x * (0.5 if low else 1.0)


## The Act 3 opener (story/first_seed.gd): the ruined greenhouse with the Settler seed tin, on a free
## spot east of the start yard (FirstSeed.find_spot; the site's colliders must be in the physics
## space first, so it waits two physics frames).
func _attach_first_seed() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(w) or not w.is_inside_tree():
		return
	if AutoGrow.on():  # [v13goals] no seed tin, no greenhouse: clean ground greens by itself
		StartJunkTidy.attach(self).start(null)
		return
	var fs := FirstSeed.new()
	fs.name = "FirstSeed"
	fs.world = w
	w.add_child(fs)
	fs.place_on_globe(self)
	fs.setup()
	w.set("first_seed", fs)
	await get_tree().physics_frame  # [v8hex] the greenhouse's colliders in the space
	if is_instance_valid(w):
		StartJunkTidy.attach(self).start(fs)  # [v8hex] no hidden junk in the start area, the leftover rule


## The seed economy at the base: the compost press on the start yard's "composter" anchor (its own
## model and label; YardSite's stand-in steps aside), and the early seed finds in scooped junk.
## Memory shards in the start hub's region (they surface as their cells are cleaned) and the
## paper view that reads them (also the eggs' notes).
func _attach_shards() -> void:
	var dv := DocumentView.new()
	dv.name = "DocumentView"
	w.add_child(dv)
	dv.closed.connect(on_modal_closed)
	w.set("doc_view", dv)
	var sh := ShardSystem.new()
	sh.name = "Shards"
	sh.world = w
	w.add_child(sh)
	sh.setup()
	w.set("shards", sh)


func _attach_seed_economy() -> void:
	if AutoGrow.on():  # [v13goals] no seeds: no finds in the junk, no compost press
		return
	var finds := SeedFinds.new()
	finds.name = "SeedFinds"
	finds.world = w
	w.add_child(finds)
	var cmp := Composter.new()
	cmp.name = "Composter"
	cmp.world = w
	w.add_child(cmp)
	var slot: Array = yard_slot("composter", Composter.POS)
	cmp.global_transform = (slot[0] as Node3D).global_transform * (slot[1] as Transform3D)
	cmp.visible = YardBuilds.built("composter")
	w.set("composter", cmp)


## Flat-yard systems that live at whichever hub Lumi is near (planet/orbit/hub_frame.gd): they keep
## their flat-game coordinates in that hub's frame and sleep between hubs.
var hub_frame: HubFrame


func _build_hub_frame() -> void:
	hub_frame = HubFrame.new()
	w.add_child(hub_frame)
	hub_frame.setup(self)
	hub_frame.hub_changed.connect(func(_h: int) -> void:
		var fa: Node = hub_frame.node("Fauna")
		w.set("fauna", fa as Fauna if fa else null)
		var eg: Node = hub_frame.node("EasterEggs")
		w.set("eggs", eg as EasterEggs if eg else null)
		var op: Node = hub_frame.node("Outposts")
		w.set("outposts", op as Outposts if op else null))
	hub_frame.host("Fauna", func(f: HubFrame, hub: int) -> Node:  # ambient animals return as hexes are restored
		var fa := Fauna.new()
		f.add_child(fa)
		fa.frame_cells = f.region()
		fa.base_index = hub
		fa.setup(w)
		return fa)
	await BuildBudget.check("hub frame:fauna")  # [v5load]
	hub_frame.host("Outposts", func(f: HubFrame, hub: int) -> Node:  # each hub's ruined frontier outposts
		var op := Outposts.new()
		op.name = "Outposts"
		op.world = w
		op.hub_index = hub
		op.frame_cells = f.region()
		f.add_child(op)
		op.setup()
		return op)
	# The egg planner uses the same outpost survey. Starting it while
	# the async survey is yielding runs a second, synchronous scan.
	var op0: Node = hub_frame.node("Outposts")
	while BuildBudget.active() and is_instance_valid(op0) and op0.get("building") == true:
		await BuildBudget.pause("hub frame:outposts")
	if BuildBudget.active():
		await BuildBudget.pause("hub frame:outposts ready")
	hub_frame.host("EasterEggs", func(f: HubFrame, hub: int) -> Node:  # each hub's easter eggs and collectibles
		var eg := EasterEggs.new()
		eg.name = "EasterEggs"
		eg.world = w
		eg.hub_index = hub
		f.add_child(eg)
		eg.frame_cells = f.region()
		eg.setup()
		return eg)
	# Keep the last egg placements, treasure scan and yard UI off one frame.
	await BuildBudget.idle()
	if BuildBudget.active():
		await BuildBudget.pause("hub frame:eggs ready")
	hub_frame.host("Treasures", func(f: HubFrame, hub: int) -> Node:  # [treasures] this base's hidden keepsake
		var tr_ := Treasures.new()
		tr_.name = "Treasures"
		tr_.world = w
		tr_.hub_index = hub
		f.add_child(tr_)
		tr_.frame_cells = f.region()
		tr_.setup()
		return tr_)
	await BuildBudget.idle()
	hub_frame.host("CrewFinds", func(f: HubFrame, hub: int) -> Node:  # what the robots turn up, to 100%
		var finds := CrewFinds.new()
		finds.name = "CrewFinds"
		finds.world = w
		finds.hub_index = hub
		f.add_child(finds)
		finds.frame_cells = f.region()
		finds.setup()
		return finds)
	await BuildBudget.check("hub frame:treasures")
	w.set("fauna", hub_frame.node("Fauna") as Fauna)
	if globe.site_manager and TownEvenings.has(globe.site_manager.planet_id):
		hub_frame.host("TownEvenings", func(f: HubFrame, hub: int) -> Node:  # a finished town's party (story/town_evenings.gd)
			var te := TownEvenings.new()
			te.world = w
			te.planet = globe.site_manager.planet_id
			te.hub_index = hub
			f.add_child(te)
			te.setup()
			return te)
	hub_frame.host("Decor", func(f: HubFrame, hub: int) -> Node:  # Garden Mode's decorations at this hub
		var dc := Decor.new()
		dc.hub_index = hub
		f.add_child(dc)
		dc.setup(w)
		return dc)
	var pid: String = globe.site_manager.planet_id if globe.site_manager else ""
	if PlanetHooks.has(pid, "hub"):
		hub_frame.host("PlanetHub", func(f: HubFrame, hub: int) -> Node:  # what the planet puts at its own bases
			return PlanetHooks.run(pid, "hub", f, {"planet": pid, "hub": hub, "world": w}))
	w.set("eggs", hub_frame.node("EasterEggs") as EasterEggs)
	w.set("outposts", hub_frame.node("Outposts") as Outposts)


## [orbE] A new game plays the intro cinematic (story/intro.gd) in the pod anchor's frame; its
## end places the pod the globe's way (_place_pod). Saves, tools and headless runs: the pod at once.
func _start_intro_or_place_pod() -> void:
	var intro := Intro.new()
	intro.name = "Intro"
	intro.world = w
	w.add_child(intro)
	w.set("intro", intro)
	await BuildBudget.check("yard:intro")
	intro.site_fn = func() -> Transform3D:
		var at: Vector3 = yard_point("pod")
		return Intro.site_for_anchor(Transform3D(SphereGrid.frame(at.normalized()), at))
	intro.place_pod_fn = _place_pod
	intro.yard_fn = func(anchor: String) -> Variant:  # [v9intro] the film frames the old station by name
		var sp: SitePrefab = globe.site_manager.prefab(0) if globe.site_manager else null
		return yard_point(anchor) if sp and sp.anchor_names().has(anchor) else null
	if DevHooks.has("intro"):
		var sp0: SitePrefab = globe.site_manager.prefab(0) if globe.site_manager else null
		print("[intro] yard anchors: %s" % (str(sp0.anchor_names()) if sp0 else "-"))
	intro.cam_reset_fn = func() -> void:
		var patch: Patch = w.get("patch")
		cam.reset_frame(patch.forward())
		cam.snap()
		if DevHooks.has("intro"):
			var pod_site: Node3D = w.get_meta("orbit_pod", null)
			print("[intro] globe: Lumi %.2f m above the ground, %.1f m from the pod, pod placed=%s" % [
				globe.surface.altitude(patch.global_position), patch.global_position.distance_to(pod_site.global_position) if pod_site else -1.0, str(pod_site != null)])
	# [v11film] The film's frame, pod and yard hooks are set on every load, not only for a new
	# game: watching it again from the pause menu or the Codex needs them too.
	if not intro.should_play():
		await _place_pod()
		return
	var hud: Node = w.get("hud")
	if hud:
		hud.visible = false  # no one-frame HUD flash before the deferred intro starts (as the flat slice)
	intro.cover_now()
	FilmRehearsal.begin(w)
	intro.play.call_deferred()


## The landing pod in its crash site on the start site's "pod" anchor. The intro cinematic itself
## is camera work for orbE; on the globe it doesn't play yet, so the landing counts as done.
func _place_pod() -> void:
	GameState.flags["intro_done"] = true
	var pod: Node3D = Intro.build_pod()
	var fire: Node = pod.get_node_or_null("ReentryFire")
	if fire:
		fire.queue_free()
	await BuildBudget.check("yard:pod")
	var at: Vector3 = yard_point("pod")
	var site: CrashSite = CrashSite.place(w, pod, at)
	await BuildBudget.check("yard:pod placed")
	await site.setup(0.5, true)
	site.global_basis = SphereGrid.frame(at.normalized()) * Basis(Vector3.UP, 0.5)
	EscapePod.set_open(pod, true, CrashSite.LEAN.x)
	pod_body(pod)  # [v1yard] colliders that fit the model (it was one box round the fins and the open ramp)
	w.set_meta("orbit_pod", site)
	_queue_home_obstacles()


## [v1yard] The crashed pod's colliders, fitted to EscapePod's model in its own (leaning) frame: the
## shell as a cylinder (r 0.9 m, the heat shield), one box per landing leg, and nothing for
## the open ramp on the ground or the tapering top above Lumi's head. A child of the pod, so it
## follows the pod when reseat_yard moves it. Lumi can walk right round it and up to the door.
static func pod_body(pod: Node3D) -> StaticBody3D:
	var old: Node = pod.get_node_or_null("PodBody")
	if old:
		old.free()
	var b := StaticBody3D.new()
	b.name = "PodBody"
	b.collision_layer = PhysLayers.PROP
	b.collision_mask = 0
	b.add_to_group("prop_body")
	pod.add_child(b)
	var shell := CollisionShape3D.new()
	shell.name = "Shell"
	shell.shape = PropColliders.cyl_shape(0.9, 2.0)  # [v11film] the capsule's heat shield is wider than the old shell
	shell.position = Vector3(0, 1.0, 0)
	b.add_child(shell)
	for k: int in 3:
		var fin: Node3D = pod.get_node_or_null("Fin%d" % k)
		if fin == null:
			continue
		var cs := CollisionShape3D.new()
		cs.name = "Fin%d" % k
		cs.shape = PropColliders.box_shape(Vector3(0.3, 0.8, 0.5))  # [v11film] a landing leg (was a fin slab)
		cs.transform = fin.transform * Transform3D(Basis(), Vector3(0, 0.4, 1.15))
		b.add_child(cs)
	if not pod.has_node("ViewWall"):
		YardArt.view_wall(pod, Vector3(1.8, 2.1, 1.8), Vector3(0, 1.05, 0))
	return b


## Camp (systems/camp/camp.gd) as on the flat game: the broken bench is its "bench" bit, the
## yard builds (lean-to, generator, lamps, press, radio, locker, nursery, Blink) keep their
## built state in the hub's dict, and the bin's reach is the start site's "bin" anchor. The
## yard models on the anchors are orbD's / yard's; Camp shows and hides what exists.
func _attach_camp() -> void:
	var sp0: SitePrefab = globe.site_manager.prefab(0) if globe.site_manager else null  # [orbD] the yard's models on the anchors
	if sp0:
		var ys: YardSite = YardSite.build(w, sp0, bench)
		w.set("_ruin_bits", ys.bits)
	else:
		w.set("_ruin_bits", {"bench": bench})
	await BuildBudget.idle()  # [v5load] the yard models build across frames
	await BuildBudget.check("camp:yard site")  # [v5load]
	var camp: Camp = Camp.attach(w)
	await BuildBudget.idle()  # [v5load] its setup hands frames back behind the loader
	w.set("camp", camp)
	if cam and bench and bench.get_child_count() > 0:
		cam.bench_board = bench.get_child(0).get_node_or_null("Upper") as Node3D
	if camp == null:
		_apply_bench(Camp.bench_ok(), false)
	var locker: Node3D = w.get_node_or_null("LockerCabinet") as Node3D
	if locker:
		var slot: Array = yard_slot("locker", LockerCabinet.POS)
		locker.global_transform = (slot[0] as Node3D).global_transform * (slot[1] as Transform3D)
		var reach: Node3D = locker.get("_anchor") as Node3D
		if reach:
			reach.global_position = locker.global_position + locker.global_basis.z * 0.9
	if camp.camera_bot:
		var home: Vector3 = yard_point("camera_bot")
		camp.camera_bot.set("_home", home)
		camp.camera_bot.global_position = home + home.normalized() * 1.5
	_seat_builds()  # [v10pace] the Bot Bay and the marked build spots
	_queue_home_obstacles()
	if sp0:  # [orbD] anchors that settle later (moved out of another planet's geometry) carry their interactables
		sp0.anchors_moved.connect(func(_names: PackedStringArray) -> void: reseat_yard())


## [v10pace] The Bot Bay (systems/camp/bot_bay.gd) and the marked spots of things not built yet
## (systems/camp/build_spot.gd: the Bot Bay's, the shuttle's on the launch pad) on their anchors.
func _seat_builds() -> void:
	var bay: BotBay = BotBay.of(w)
	var bs: Array = yard_slot("bot_bay", BotBay.POS)
	var bxf: Transform3D = (bs[0] as Node3D).global_transform * (bs[1] as Transform3D)
	if bay:
		bay.place(bxf)
	var spot: Node3D = w.get_node_or_null("BuildSpot_bot_bay") as Node3D
	if spot:
		spot.global_transform = bxf
	var pad: Node3D = w.get_node_or_null("BuildSpot_shuttle") as Node3D
	if pad and globe.site_manager:
		pad.global_transform = globe.site_manager.pad_xf(0)


## The home machines and crash site live on the slice, outside OrbitCrews' site prefabs.
## Collect once next frame so the Locker's deferred collision change has taken effect.
func _queue_home_obstacles() -> void:
	if not is_inside_tree() or not is_instance_valid(crews) or not is_instance_valid(crews.crew) or not crews.crew.smart():
		return
	if not get_tree().process_frame.is_connected(_refresh_home_obstacles):
		get_tree().process_frame.connect(_refresh_home_obstacles, CONNECT_ONE_SHOT)


func _refresh_home_obstacles() -> void:
	if not is_inside_tree() or not is_instance_valid(w) or not is_instance_valid(crews) or not is_instance_valid(crews.crew):
		return
	var crew := crews.crew
	var circles: Array = []
	# The built telescope replaces YardSite's stand-in outside the prefab.
	# Its parent stays visible, so also observe the actual model arriving.
	for id: String in ["SignalTower", "LockerCabinet", "BotBay", "Telescope", OddFinds.CRATE]:
		var machine := w.get_node_or_null(id) as Node3D
		if not machine:
			continue
		if machine is Telescope and not machine.child_order_changed.is_connected(_queue_home_obstacles):
			machine.child_order_changed.connect(_queue_home_obstacles)
		if not machine.visibility_changed.is_connected(_queue_home_obstacles):
			machine.visibility_changed.connect(_queue_home_obstacles)
		# One circle round the Bay's entire back wall would cover the rollout pad.
		var spacing := 0.55 if machine is BotBay else SphereObstacles.STEP_M
		circles.append_array(SphereObstacles.circles(machine, crew.surface, spacing))
	if w.has_meta("orbit_pod") and is_instance_valid(w.get_meta("orbit_pod")):
		circles.append_array(SphereObstacles.circles(w.get_meta("orbit_pod"), crew.surface))
	crew.set_obstacles("home", circles)


## [orbD] Re-reads the start site's anchors for everything attached to them at setup: the signal
## tower, the locker and its reach point, Blink's home and the trash bin's reach point. (The
## depot, bench and the yard models follow the anchors on their own: OrbitSites / YardSite.)
func reseat_yard() -> void:
	var tower: Node3D = w.get_node_or_null("SignalTower") as Node3D
	if tower:
		var ts: Array = yard_slot("signal_tower", SignalTower.pos())
		tower.global_transform = (ts[0] as Node3D).global_transform * (ts[1] as Transform3D)
	var locker: Node3D = w.get_node_or_null("LockerCabinet") as Node3D
	if locker:
		var ls: Array = yard_slot("locker", LockerCabinet.POS)
		locker.global_transform = (ls[0] as Node3D).global_transform * (ls[1] as Transform3D)
		var reach: Node3D = locker.get("_anchor") as Node3D
		if reach:
			reach.global_position = locker.global_position + locker.global_basis.z * 0.9
	_seat_builds()  # [v10pace]
	var camp: Camp = w.get("camp")
	if camp and camp.camera_bot:
		var home: Vector3 = yard_point("camera_bot")
		camp.camera_bot.set("_home", home)
		camp.camera_bot.global_position = home + home.normalized() * 1.5
	var bin_reach: Variant = camp.get("_bin_anchor") if camp else null
	if bin_reach is Node3D:
		(bin_reach as Node3D).global_position = yard_point("bin")
	var dep: Variant = w.get("depot")  # [v3clear] the bin body follows its anchor too
	if dep is Depot and globe.site_manager and globe.site_manager.prefab(0):
		(dep as Depot).seat_bin(globe.site_manager.prefab(0))
	var cmp: Node3D = w.get("composter") as Node3D  # the compost press
	if cmp:
		var cs: Array = yard_slot("composter", Composter.POS)
		cmp.global_transform = (cs[0] as Node3D).global_transform * (cs[1] as Transform3D)
	# [orbB] the CD player, the nursery, the Telescope and the crashed pod follow their anchors too
	var ex: ExtrasDirector = ExtrasDirector.of(w)
	if ex and ex.radio:
		_seat_radio(ex.radio)
	if ex and ex.nursery:
		var ns: Array = yard_slot("nursery", ex.nursery.position)
		ex.nursery.global_transform = (ns[0] as Node3D).global_transform * (ns[1] as Transform3D)
		ex.nursery.set("center", ex.nursery.global_position)
	var scope: Telescope = Telescope.of(w)
	if scope:
		var tp: Vector3 = scope.call("_pos")
		var tsl: Array = yard_slot("telescope", tp)
		scope.global_transform = (tsl[0] as Node3D).global_transform * (tsl[1] as Transform3D) * Transform3D(Basis(), -tp)
	var pod_site: Node3D = w.get_meta("orbit_pod", null) as Node3D
	if pod_site:
		var at: Vector3 = yard_point("pod")
		pod_site.global_transform = Transform3D(SphereGrid.frame(at.normalized()) * Basis(Vector3.UP, 0.5), at)
	_queue_home_obstacles()
	if DevHooks.has("yard-report"):
		var dd := func(n: Variant, anchor: String) -> String:
			return "%.2f" % (n as Node3D).global_position.distance_to(yard_point(anchor)) if n is Node3D else "-"
		print("[yard] reseated: tower %s, locker %s, bin reach %s (m from their anchors)" % [dd.call(tower, "signal_tower"), dd.call(locker, "locker"), dd.call(bin_reach, "bin")])


# --- Hub and workbench (the start site) ---------------------------------------------------

const BENCH_RANGE: float = 3.2


## The base: hub.json levels, costs and scrubbers, logic only (the site prefab shows each level).
## Its level lives in GameState.world (the start site's dict) and drives the site's stage.
func _build_hub() -> void:
	var hub := Hub.new()
	hub.name = "Hub"
	hub.visuals = false
	w.add_child(hub)
	w.set("hub", hub)
	_sync_hub_level(hub.level)
	hub.level_changed.connect(_sync_hub_level)


func _sync_hub_level(l: int) -> void:
	hub_states["0"] = {"level": l}
	var sm: SiteManager = globe.site_manager
	if sm:
		sm.set_level(0, l)
	var ex: ExtrasDirector = ExtrasDirector.of(w)
	if ex and ex.radio and ex.radio.starter and l >= 2 and not ex.radio.is_tidy():
		_seat_radio(ex.radio)
		ex.radio.set_built(true, true)
		EventBus.toast.emit(tr("The radio is by the workbench now, out of the way."), "low")


## At a later planet's landing yard, by the marked spot where E builds its first workbench (free).
func at_bench_spot() -> bool:
	return Camp.bench_missing() and near_bench() and not (sites and sites.purpose and sites.purpose.bench_point() is Vector3)


## The workbench: the start site's "bench" anchor (falls back to the pad centre).
func bench_position() -> Vector3:
	var sm: SiteManager = globe.site_manager
	if sites and sites.purpose:  # [v6hubs] at a woken far hub: the field bench by its rocket pad
		var fb: Variant = sites.purpose.bench_point()
		if fb is Vector3:
			return fb
	var sp: SitePrefab = sm.prefab(0) if sm else null
	if sp:
		return sp.global_transform * sp.anchor_local("bench").origin
	return globe.site_point(0, Vector3(-3.6, 0, 2.2))


func near_bench() -> bool:
	var patch: Patch = w.get("patch")
	return patch != null and patch.global_position.distance_to(bench_position()) < BENCH_RANGE


## Whether bench_position() is a far base's own bench: it works from the day it is built.
func _at_field_bench() -> bool:
	return sites != null and sites.purpose != null and sites.purpose.bench_point() is Vector3


## The bench Lumi is at: the landing yard's may still be broken, or not built (a later planet).
func _bench_works() -> bool:
	return _at_field_bench() or Camp.bench_ok()


func _build_upgrades() -> void:
	var up := UpgradesScreen.new()
	up.fleet = w.get("fleet")
	up.hub = w.get("hub")
	up.build_at = func() -> Vector3: return bench_position() + bench_position().normalized() * 0.2
	w.add_child(up)
	up.closed.connect(on_modal_closed)
	w.set("upgrades", up)


## slice.gd's open_upgrades: only at the bench (E; Tab is the map).
func open_upgrades() -> void:
	var pm: PauseMenu = w.get("pause_menu")
	if pm.is_open or not (near_bench() or DevHooks.has("open")):
		return
	if not _bench_works() and not DevHooks.has("open"):  # the first E repairs the broken bench
		var camp: Camp = w.get("camp")
		if camp:
			camp.repair_bench()
		else:
			repair_bench()
		return
	(w.get("upgrades") as UpgradesScreen).open_screen()
	set_input(false)


# --- The broken workbench (Camp's rules on the start site's bench anchor) -----------------------

var bench: Node3D
var _bench_parts: Array = []  # [node, repaired transform, broken transform]
var _repairing: bool = false


func _build_bench() -> void:
	var sm: SiteManager = globe.site_manager
	var sp: SitePrefab = sm.prefab(0) if sm else null
	bench = Node3D.new()
	bench.name = "Workbench"
	if sp:
		sp.add_child(bench)
		bench.transform = sp.anchor_local("bench")
	else:
		globe.start_site.add_child(bench)
		bench.position = Vector3(-3.6, 0, 2.2)
	var top := MeshInstance3D.new()
	var bparts: Array = [ProcMesh.part(ProcMesh.box(Vector3(2.2, 0.06, 0.8)), ProcMesh.xf(Vector3(0, 0.92, 0)))]
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.33, 0.33]:
			bparts.append(ProcMesh.part(ProcMesh.box(Vector3(0.06, 0.9, 0.06)), ProcMesh.xf(Vector3(x, 0.45, z))))
	bparts.append(ProcMesh.part(ProcMesh.box(Vector3(2.0, 0.03, 0.7)), ProcMesh.xf(Vector3(0, 0.25, 0))))
	top.mesh = ProcMesh.merge(bparts)
	top.material_override = Mats.worn_paint(Color(0.32, 0.38, 0.45), 0.5, 0.6, 12.0, 0.7)
	bench.add_child(top)
	_bench_parts.append([top, Transform3D(), Transform3D(Basis(Vector3.BACK, 0.32) * Basis(Vector3.UP, 0.25), Vector3(0.1, -0.12, 0.05))])
	var i: int = 0
	for spec: Array in [["metal_toolbox", Vector3(-0.6, 0.95, 0.0), 0.2], ["clipboard", Vector3(0.35, 0.955, 0.1), 0.0], ["oil_tin", Vector3(0.8, 0.95, -0.2), 0.0]]:
		var mi := MeshInstance3D.new()
		mi.mesh = AssetLib.model_mesh_lite(spec[0], 3000) if AssetLib.has_model(spec[0]) else ProcMesh.box(Vector3(0.3, 0.2, 0.2))
		var fixed := Transform3D(Basis(Vector3.UP, spec[2]), spec[1])
		var broken := Transform3D(Basis.from_euler(Vector3(1.1 - i * 0.6, i * 1.7, 1.3 - i * 0.9)), Vector3(-0.9 + i * 0.7, 0.08, 0.6 + (i % 2) * 0.2))
		mi.transform = fixed
		bench.add_child(mi)
		_bench_parts.append([mi, fixed, broken])
		i += 1
	var pb: StaticBody3D = PropColliders.body(bench, "BenchBody")  # top level, world space
	PropColliders.add_box(pb, bench.global_transform * Transform3D(Basis(), Vector3(0, 0.47, 0)), Vector3(2.2, 0.95, 0.8))
	# Its broken look is Camp's (it records this repaired pose first); see _attach_camp.


func _apply_bench(ok: bool, animate: bool) -> void:
	for e: Array in _bench_parts:
		var n: Node3D = e[0]
		var to: Transform3D = e[1] if ok else e[2]
		if animate:
			create_tween().tween_property(n, "transform", to, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			n.transform = to


## Camp.repair_bench on the globe: the beam welds along the bench, it rights itself, then works.
func repair_bench() -> void:
	if _repairing or Camp.bench_ok():
		return
	_repairing = true
	var patch: Patch = w.get("patch")
	set_input(false)
	var up: Vector3 = bench.global_position.normalized()
	var target: Vector3 = bench.global_position + up * 0.9
	var dur: float = float(Camp.cfg().get("bench_repair_s", 2.6))
	var tw := create_tween()
	tw.tween_callback(func() -> void:
		patch.model.call("beam_at", target)
		patch.model.call("shudder", 0.25)
		Audio.play("servo", 1.1, -6.0))
	for k: int in 6:
		tw.tween_callback(func() -> void:
			var at: Vector3 = target + bench.global_basis.x * lerpf(-0.9, 0.9, k / 5.0)
			patch.model.call("beam_at", at)
			Vfx.burst("sparkle", at, Color(1.0, 0.75, 0.35), 0.35)
			Audio.play("tick" if k % 2 == 0 else "clink", randf_range(0.9, 1.3), -8.0))
		tw.tween_interval(dur * 0.5 / 6.0)
	tw.tween_callback(func() -> void:
		Audio.play("hydraulic", 1.0, -6.0)
		_apply_bench(true, true))
	tw.tween_interval(dur * 0.5)
	tw.tween_callback(func() -> void:
		patch.model.call("beam_at", null)
		patch.model.call("set_happy", 1.0)
		Camp.set_bench_ok(true)
		_repairing = false
		set_input(true)
		GameState.inc_stat("bench_repaired")
		Audio.play("chime", 1.0, -4.0)
		EventBus.toast.emit(tr("Workbench fixed! Earn cubes at the bin, then press %s here to upgrade.") % Settings.glyph("interact"), "info"))  # [v9a] the key glyph, not a fixed E


func open_codex(tab: String = "") -> void:
	var cx: CodexScreen = w.get("codex")
	if cx == null or cx.is_open:
		return
	var pm: PauseMenu = w.get("pause_menu")
	if pm and pm.is_open:  # [ui7] never stack the Codex on the pause menu
		pm.close_menu()
	cx.open_screen(tab)
	set_input(false)


func set_input(on: bool) -> void:
	var patch: Patch = w.get("patch")
	if patch and patch.input is PlayerInput:
		(patch.input as PlayerInput).enabled = on and cam.view != "command"  # Command view: the move keys pan the view (SphereCommand)
	cam.input_enabled = on
	if not on and cam.view == "command":
		var cmd := w.get_node_or_null("SphereCommand") as SphereCommand
		if cmd:
			cmd.cancel_stroke()


## The robots' map: the camera high over the yard, or back behind Lumi.
func set_command_view(on: bool) -> void:
	cam.view = "command" if on else "follow"
	crews.on_view(self)  # [orbC]


func on_modal_closed() -> void:
	set_input(true)
	crews.on_view(self)  # Return to the free pointer when the map was opened over Command.


## A screen that leaves the game running is up: the map, the system map, the rocket's list.
## They are not in any_modal_open() (story beats and the card keep going behind them), but the
## world's hotkeys must not act underneath: the Codex or the workbench opened on top of the map,
## the Command view switched behind it, and closing one screen gave the controls back while the
## other was still open (tests/test_overlay_keys.gd).
func overlay_open() -> bool:
	if layers and ((layers.survey and layers.survey.is_open) or (layers.system_map and layers.system_map.is_open)):
		return true
	return sites != null and sites.picker != null and sites.picker.is_open


func _pause() -> void:
	var juno: JunoHub = JunoHub.of(w)
	if juno != null:
		juno.close()  # the Robots page stops nothing, so Start gets here: her tabs lay over the menu and still took the triggers
	(w.get("pause_menu") as PauseMenu).open_menu()
	set_input(false)


## The controller in use was unplugged or its battery died: the game stops, as Start would stop it.
## Lumi walked on by himself with the stick's last push.
func _on_pad_lost() -> void:
	if w.is_inside_tree() and not any_screen_open() and not overlay_open():
		_pause()


func unhandled_input(event: InputEvent) -> void:
	if any_screen_open() or overlay_open():
		return
	if Settings.just_pressed(event, "ui_cancel") and cam.view == "command":
		# [g4pad] B / Esc leaves the Command view, not only the button that opened it.
		set_command_view(false)
		w.get_viewport().set_input_as_handled()
	elif Settings.just_pressed(event, "ui_cancel") and cam.lens_view:
		cam.lens_view = false
		w.get_viewport().set_input_as_handled()
	elif Settings.just_pressed(event, "pause"):
		_pause()
		w.get_viewport().set_input_as_handled()
	elif cam.view != "command" and event is InputEventMouseButton and (event as InputEventMouseButton).pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not w.get("bot"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var lumi := w.get("patch") as Patch
		var keys: SphereInput = lumi.input as SphereInput if lumi else null
		if keys:
			keys.skip_click()


# --- Persistence: GameState.orbit -------------------------------------------------------
## Separate from the flat district state (world / districts / planet_state), which an orbit run
## never rewrites, so the flat game keeps its save until phase F. Positions are direction +
## height above the ground (OrbitPlanet.to_dirh), never x/z.

func persist_save() -> void:
	var g: OrbitPlanet = globe
	var patch: Patch = w.get("patch")
	var cubes: Array = []
	var root: Node = w.get("_cubes_root")
	for n: Node in root.get_children():
		var c: JunkCube = n as JunkCube
		if c == null or c.claimed:
			continue
		# A hand placement has already left the stack. Other carried bales
		# still belong to their machine, belt, robot or player.
		if c.carried and not c.has_meta(Patch.DROP_POSE):
			continue
		var xf: Transform3D = c.get_meta(Patch.DROP_POSE) if c.carried else c.global_transform
		var cd: Dictionary = c.to_dict()
		cd.erase("pos")
		cd["at"] = g.to_dirh(xf.origin)
		cd["basis"] = _basis_arr(xf.basis)
		cubes.append(cd)
	var gdn: Garden = w.get("garden")
	if gdn:
		if SaveManager.gathering_for_worker and gdn.sparse:
			# [x004] The autosave: copies of the slot arrays now (this frame, with the stats and
			# the wallet), the garden dict built on the save thread.
			var job := GardenSaveJob.take(gdn, GameState.world)
			SaveManager.defer_to_worker(job)
			GameState.world["garden"] = job.shell
		else:
			GameState.world["garden"] = gdn.persist()  # the hub's dict (GameState.world on the globe)
	var pd: Dictionary = patch.to_dict()
	pd.erase("pos")
	pd.erase("yaw")
	var levels_job: HexSaveJob = null
	var levels: Dictionary = {}
	if SaveManager.gathering_for_worker:  # built on the save thread, like the garden above
		levels_job = HexSaveJob.take_levels(w.get("hex_levels") as HexLevels)
		SaveManager.defer_to_worker(levels_job)
	else:
		levels = (w.get("hex_levels") as HexLevels).persist()
		levels.make_read_only()
	var robots: Dictionary = crews.save_crew()  # [orbC]
	robots.make_read_only()  # made for this save and never changed: GameState.to_dict shares it
	var keep: Dictionary = kept_keys(GameState.orbit)  # [v5play] the rocket's keys live in the old dict (OrbitSites sets them on a hop)
	var was: Dictionary = GameState.orbit
	GameState.orbit = {
		"schema": SCHEMA,
		"planet_id": str(g.spec.get("id", "verdance")),
		"freq": g.grid.freq,
		"seed": g.seed_value,
		"cells_n": g.grid.cell_count(),
		"planet": g.planet.to_dict(),
		"cells": g.cells.to_dict(),
		"pads": OrbitPlanet.PADS_V,  # [v10base]
		"shore": g.shore_v,
		"mix": g.mix,
		"bellford": g.bellford_v,  # [bellford] the Wend and the bridge (BellfordRiver)  # [journey] JourneyGround: the start town's dry ground, the second base on the shore
		"field": g.field.to_dict(),  # found parts, unlocked cells
		"sites": OrbitSave.sites_to_array(g.sites),
		"hubs": hub_states,
		"hub_worlds": {"0": GameState.world},
		"migrated": str(GameState.orbit.get("migrated", "")),
		"hexes_paid": GameState.orbit.get("hexes_paid", {}),
		"hex_levels": levels,
		"day_t": day.elapsed(),
		"lumi": {"at": g.to_dirh(_lumi_save_pos(patch)), "fwd": _v_arr(patch.forward()), "cargo": pd},
		"cubes": cubes,
		"robots": robots,
		"crew_regions": crews.region_summary(globe.site_manager),  # [away] read from another planet (RemoteProgress.snapshot_from_save)
		"site_state": sites.save_state() if sites else {},  # [orbD] built hubs, levels, growth (main: renamed from "sites", which orbB uses for site geometry)
	}
	GameState.orbit.merge(keep)
	GameState.orbit.merge(was)  # [oldsaves] and what only a later build knows: it stays in the save
	if levels_job != null:
		levels_job.stand_in(GameState.orbit)


## [v14travel] Where a save puts Lumi. In a rocket flight he rides the ship (hidden, 45 m up, and
## behind the veil already over the far town) while the rocket's pad is still the one he left, so a
## quit in flight loaded him in the air between two bases, a long walk from any pad. A save in flight
## puts him back by the rocket on the pad he flew from, where it waits after the load.
func _lumi_save_pos(patch: Patch) -> Vector3:
	if sites and sites.sm and sites.hop and (sites.hop.flying or w.get("launching") == true):
		var at: Vector3 = sites.sm.pad_xf(sites.rocket_site()) * Vector3(4.5, 0, 3.0)
		return globe.terrain.ground(at.normalized())
	return patch.global_position


## [v5play] Kept across saves: where the rocket stands, that Lumi owns it, the hubs he has flown to.
## (save_world rebuilt GameState.orbit without them: after a hop, a save and a reload, Lumi stood
## at the far hub and the rocket was back on the start pad, or gone below base level 5.)
## [playtest] + "bot_bays" (BotBay.mark_built for a far base): dropped by every autosave, a far
## base's Bot Bay was unbuilt again a minute after it was paid for, the card asked for it again
## and each new payment went the same way.
const ROCKET_KEYS: Array[String] = ["rocket_site", "rocket_owned", "hubs_flown", "hub_plan", "bot_bays", FarYard.BINS_KEPT, "salvage_acc", "keep_acc", "keep_t"]  # [v6hubs] + each hub's purpose state (planet/sites/hub_plan.gd)


## What save_world carries over from the old GameState.orbit (the keys it does not rebuild).
static func kept_keys(od: Dictionary) -> Dictionary:
	var keep: Dictionary = {}
	for k: String in ROCKET_KEYS:
		if od.has(k):
			keep[k] = od[k]
	return keep


func restore_world() -> void:
	var g: OrbitPlanet = globe
	var od: Dictionary = GameState.orbit
	if int(od.get("schema", 0)) < 1:
		return
	day.set_elapsed(float(od.get("day_t", 0.0)))
	var root: Node = w.get("_cubes_root")
	for cd: Dictionary in od.get("cubes", []):
		var c: JunkCube = JunkCube.from_dict(cd)
		root.add_child(c)
		c.global_position = g.from_dirh(cd.get("at", [0.0, 1.0, 0.0, 0.5])) + g.from_dirh(cd.get("at", [0.0, 1.0, 0.0, 0.5])).normalized() * 0.02
		if cd.has("basis"):
			c.global_basis = _arr_basis(cd["basis"])
	var patch: Patch = w.get("patch")
	var ld: Dictionary = od.get("lumi", {})
	if ld.has("at"):
		var p: Vector3 = g.from_dirh(ld["at"])
		var f: Array = ld.get("fwd", [0.0, 0.0, -1.0])
		patch.place_on_sphere(p, Vector3(float(f[0]), float(f[1]), float(f[2])), true)  # [O230] on a raised deck, stay on it
		cam.turn_to_room = true
		cam.reset_frame(patch.forward())
		cam.snap()
		if DevHooks.has("intro"):
			var pod_site: Node3D = w.get_meta("orbit_pod", null)
			print("[intro] globe: Lumi %.2f m above the ground, %.1f m from the pod, pod placed=%s" % [
				globe.surface.altitude(patch.global_position), patch.global_position.distance_to(pod_site.global_position) if pod_site else -1.0, str(pod_site != null)])
	patch.restore_cargo(ld.get("cargo", {}))
	if sites:  # [orbD]
		sites.load_state(od.get("site_state", {}))
	if DevHooks.has("clock-check") or DevHooks.has("work-watch"):  # dev: --clock-check / --work-watch (tools/clock_check.gd)
		DevHooks.tool("clock_check").before_restore(self)
	crews.restore_crew(self, od)  # [orbC] the crew as saved: no time is made up for a closed game (item 110)
	# Landing from another planet: this planet's crews are paid for the play time spent elsewhere.
	var remote: Dictionary = RemoteProgress.arrive(crews)
	var objectives := w.get("objectives") as Objectives
	if objectives:
		objectives.restore_away_hexes(g.site_manager)
	if float(remote.get("cubes", 0.0)) + float(remote.get("waiting_value", 0.0)) >= 1.0:
		# [O233] Word the line now, for the planet that was paid: during a world switch this scene is
		# only disabled under the loader and a later wording would name the next planet and money.
		var arrival_line := RemoteProgress.arrival_text(remote)
		SceneCue.after(self, 2.5, func() -> void: EventBus.toast.emit(arrival_line, "story"), w)
	WrenNews.offer(w, remote, g.site_manager)
	if not remote.is_empty() and HomewardDirector.of(w) != null:  # [away] the cleaned cells go into the stored planet % now
		HomewardDirector.of(w).check_soon()
	if DevHooks.has("clock-check") or DevHooks.has("work-watch"):
		DevHooks.tool("clock_check").after_restore(self)


## A save from before the start yard was laid out again can have Lumi standing where a machine is now:
## he steps to the nearest open ground instead of waking up inside it.
func _step_out_of_machines() -> void:
	var patch: Patch = w.get("patch")
	var yard: SitePrefab = globe.site_manager.prefab(0) if globe.site_manager else null
	if patch == null or yard == null or patch.global_position.distance_to(yard.global_position) > YARD_R:
		return
	# Behind the loader the machines' colliders are not in the space yet.
	while is_instance_valid(patch) and not patch.can_process():
		await get_tree().process_frame
	for k: int in 2:
		await get_tree().physics_frame
	if not is_instance_valid(patch) or not in_machine(patch, patch.global_transform):
		return
	var home: Vector3 = yard.to_local(patch.global_position)
	for ring: int in range(1, 13):
		for k: int in 8 + ring * 4:
			var at: Vector3 = home + Vector3(ring * 0.5, 0, 0).rotated(Vector3.UP, TAU * k / (8 + ring * 4))
			var ground: Vector3 = yard.to_global(at)
			if SiteReach.free_at(yard, globe.terrain, at) and not in_machine(patch, Transform3D(patch.global_basis, ground), 1.1):
				patch.place_on_sphere(ground, patch.forward(), true)
				cam.turn_to_room = true
				cam.reset_frame(patch.forward())
				cam.snap()
				return


const YARD_R: float = 28.0  # as far as the haul truck beside Old Haul Depot


## True when a solid thing fills the middle of Lumi's box with him standing at `xf`.
func in_machine(patch: Patch, xf: Transform3D, grow: float = 0.7) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(SiteReach.BOX.x * grow, SiteReach.BOX.y * 0.8, SiteReach.BOX.z * grow)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = PhysLayers.SOLID  # the box starts above the ground
	q.exclude = [patch.get_rid()]
	q.transform = xf.translated_local(Vector3(0, SiteReach.BOX_Y, 0))
	for hit: Dictionary in patch.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if hit["collider"] is StaticBody3D:
			return true
	# A big solid is a hollow shell to this question: in the middle of it nothing touches the box.
	var mid: Vector3 = xf * Vector3(0, SiteReach.BOX_Y, 0)
	for n: Node in patch.get_tree().get_nodes_in_group(&"fills_space"):
		if n is Node3D and (n.get_meta("fills") as AABB).grow(0.3).has_point((n as Node3D).global_transform.affine_inverse() * mid):
			return true
	return false


## A save made at a far base: its town (pad, rocket, bin, bench) is built behind the loading screen.
## Only the start yard was; the far town streamed in after it (SiteManager._stream, a few ms a
## frame), so Continue there showed bare ground and no rocket for 7 s or more.
func _build_far_hub() -> void:
	var sm: SiteManager = sites.sm if sites else null
	var patch: Node3D = w.get("patch") as Node3D
	if sm == null or patch == null:
		return
	var best: int = -1
	var best_d: float = SiteManager.BUILD_R
	for i: int in sm.sites.size():
		var d: float = (sm.sites[i]["transform"] as Transform3D).origin.distance_to(patch.global_position)
		if d < best_d:
			best_d = d
			best = i
	if best <= 0:
		return
	var p: SitePrefab = sm.build_hub(best)
	if not p.is_built:
		await p.rebuilt
	# A Tallstack checkpoint can put Lumi inside the solid tower base.
	# Preserve real walking positions outside it, even on an old save.
	if p.planet_id == "anvil" and p.site_id == "foundry_tower" and patch is Patch \
			and AnvilSites.inside_tower_base(p.to_local(patch.global_position)):
		var step: Vector3 = sm.pad_xf(best) * Vector3(4.5, 0, 3.0)
		var pilot := patch as Patch
		pilot.place_on_sphere(globe.terrain.ground(step.normalized()), pilot.forward())
		cam.reset_frame(pilot.forward())
		cam.snap()
	await BuildBudget.check("orbit far hub")
	# The survey's first parking pass preceded this town. Fit the saved
	# hull and its collision under cover, before the first pad poll in play.
	if sites.rocket_site() == best:
		sites._sync_rocket()
		await BuildBudget.check("orbit far rocket")


static func _v_arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)]


static func _basis_arr(b: Basis) -> Array:
	var o: Basis = b.orthonormalized()
	return _v_arr(o.x) + _v_arr(o.y) + _v_arr(o.z)


static func _arr_basis(a: Array) -> Basis:
	if a.size() < 9:
		return Basis()
	return Basis(Vector3(float(a[0]), float(a[1]), float(a[2])), Vector3(float(a[3]), float(a[4]), float(a[5])), Vector3(float(a[6]), float(a[7]), float(a[8]))).orthonormalized()
