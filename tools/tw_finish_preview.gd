extends Node
## [tw-finish] Dev: plays Tidewell's 100% film (planet/planets/tidewell/finish_film.gd) without
## the game having to reach 100%. Added to the world by the `--tw-finish[=S]` flag:
##   godot --headless --path . -- --fresh --save-dir=tw_finish --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --tw-finish --quit-after=90
## It waits for the world, dresses the base Lumi is at as it stands on a clean planet (its site
## restored, the ground round it cleaned, the haze gone: --tw-finish-raw leaves the world as it
## is), then S seconds later (default 3) calls the planet's hook (hooks.gd `finish`, when that
## file is there) or the film itself. `[tw-finish]` lines name each beat; `[tw-finish] finished`
## is the film's signal, `[tw-finish] preview: ...` lines are this tool's checks of what the film
## gave back (camera, HUD, controls). Rendered, as frames (docs/TOOLS.md "Ending film"):
##   ... --fixed-fps 10 ... -- <the flags above> --quality=1 --intro-frames=DIR --intro-every=5
## --tw-finish-skip=S presses Esc S seconds into the film; --tw-finish-quit quits when it is over.

const FILM := "res://planet/planets/tidewell/finish_film.gd"
const HOOKS := "res://planet/planets/tidewell/hooks.gd"
const CLEAN_RINGS: int = 24  # about 370 m: past the land the film's highest shot shows

var _signals: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var w: Node = get_parent()
	var tree: SceneTree = get_tree()
	while Loader.busy():
		await tree.process_frame
	await tree.create_timer(1.0).timeout
	var patch: Node3D = w.get("patch")
	if not DevHooks.has("tw-finish-raw"):
		_dress(w, patch)
	await tree.create_timer(maxf(0.5, DevHooks.get_f("tw-finish", 3.0))).timeout
	while StoryScene.busy(w):
		await tree.create_timer(0.5).timeout
	var cam_before: Camera3D = get_viewport().get_camera_3d()
	var hud: CanvasLayer = w.get("hud") as CanvasLayer
	var hud_before: bool = hud.visible if hud else true
	var site: Variant = null
	var os_: OrbitSites = OrbitSites.of(w)
	if os_ and os_.sm:
		site = os_.sm.nearest
	if DevHooks.has("tw-finish-real"):
		await _reach_100(w)
		return
	var ctx: Dictionary = {"planet": "tidewell", "index": Homeward.planet_index("tidewell"), "lumi": patch, "site": site}
	var film: Node = null
	var how: String = "the film itself"
	if ResourceLoader.exists(HOOKS) and (load(HOOKS) as Script).get_script_method_list().any(func(m: Dictionary) -> bool: return str(m["name"]) == "finish"):
		film = (load(HOOKS) as Script).call("finish", w, ctx)
		how = "hooks.gd finish"
	else:
		film = (load(FILM) as Script).call("play", w, ctx)
	print("[tw-finish] preview: started through %s" % how)
	if film == null or not film.has_signal("finished"):
		print("[tw-finish] preview: FAIL no node with `finished` came back")
		return
	film.connect("finished", func() -> void: _signals += 1)
	if DevHooks.has("tw-finish-skip"):
		while is_instance_valid(film) and str(film.get("stage")) == "prep":
			await tree.process_frame
		await tree.create_timer(maxf(1.1, DevHooks.get_f("tw-finish-skip", 5.0))).timeout
		var ev := InputEventAction.new()
		ev.action = "ui_cancel"
		ev.pressed = true
		Input.parse_input_event(ev)
		print("[tw-finish] preview: pressed skip")
	while _signals == 0 and is_instance_valid(film):
		await tree.process_frame
	await tree.process_frame
	var input: Variant = patch.get("input")
	var checks: Dictionary = {
		"finished once": _signals == 1,
		"camera back": get_viewport().get_camera_3d() == cam_before,
		"HUD back": hud == null or hud.visible == hud_before,
		"controls back": not (input is PlayerInput) or (input as PlayerInput).enabled,
		"Lumi free": patch.get("cine_hold") != true,
		"no story picture left": not StoryScene.busy(w),
	}
	for k: String in checks:
		print("[tw-finish] preview: %s %s" % ["ok  " if checks[k] else "FAIL", k])
	if DevHooks.has("tw-finish-quit"):
		await tree.create_timer(DevHooks.get_f("tw-finish-quit", 1.0)).timeout
		tree.quit(0 if checks.values().all(func(v: bool) -> bool: return v) else 1)


## --tw-finish-real: the planet's own 100% (HomewardDirector), with every letter closed as a player
## would, instead of calling the hook: the film, then the toast, relic and letter follow it.
func _reach_100(w: Node) -> void:
	var home: HomewardDirector = HomewardDirector.of(w)
	var pid: String = "tidewell"
	for t: Dictionary in Homeward.tech_defs():  # the last percent wait for tools from the later planets
		if not Homeward.has_tech(str(t["id"])):
			Homeward.techs().append(str(t["id"]))
	(Homeward.state()["pct"] as Dictionary)[pid] = 0.999
	var got: Array[int] = Homeward.store_current(1.0)
	print("[tw-finish] real 100%%: planet %d stored %s now %.4f" % [Homeward.current_planet(), got, Homeward.stored_pct(2)])
	home._on_restored(got)
	var film_seen := false
	for i: int in 240:
		var film: Node = w.find_child("TidewellFinish*", true, false)
		film_seen = film_seen or film != null or home._finishing > 0
		if film_seen and home._finishing <= 0:
			break
		if home._finishing <= 0 and w.has_method("any_modal_open") and bool(w.call("any_modal_open")):
			for down: bool in [true, false]:
				var ev := InputEventAction.new()
				ev.action = "ui_cancel"
				ev.pressed = down
				Input.parse_input_event(ev)
				await get_tree().process_frame
		await get_tree().create_timer(0.5, true, false, true).timeout
	if not film_seen:
		print("[tw-finish] real 100%%: waiting: queue %s busy %s quiet %s loader %s saving %s modal %s launching %s story %s" % [home._queue, home._busy, home._quiet(), Loader.active, SaveManager.in_flight(), w.call("any_modal_open"), w.get("launching"), StoryScene.busy(w)])
	print("[tw-finish] real 100%%: film %s, planet restored beat %s, relics %s" % ["played" if film_seen else "FAIL never started",
		"given" if Homeward.beat_done("%s_restored" % pid) else "FAIL missing", Homeward.relics()])
	get_tree().quit(0 if film_seen else 1)


## The base as it stands on a clean planet: its site restored, the cells round it clean, no haze.
func _dress(w: Node, patch: Node3D) -> void:
	var so: Node = w.get("orbit")
	var globe: OrbitPlanet = so.get("globe") if so else null
	if globe != null:
		var centre: int = globe.cell_at(patch.global_position)
		var list: PackedInt32Array = globe.grid.cells_around(centre, CLEAN_RINGS)
		var n: int = LifeDev.clean_cells(so, list, 5)
		for c: int in globe.grid.cells_within(globe.grid.centers[centre].normalized(), 900.0):  # the sea too, out to the skyline (LifeDev leaves it)
			if globe.cells.state[c] == 5:
				globe.cells.set_junk(c, 0.0)
		var life: Variant = w.get_node_or_null("CellVerdure")
		if life is CellVerdure:  # a planet at 100% has long grown green; just swept land is bare and full of puddles
			(life as CellVerdure).step(1.0e6)
		globe.cells.flush()
		print("[tw-finish] preview: cleaned %d cells round Lumi" % n)
	var sites: int = 0
	for s: Node in w.find_children("TideSite*", "Node3D", true, false):
		if s.has_method("set_state") and (s as Node3D).global_position.distance_to(patch.global_position) < 200.0:
			s.call("set_state", 1, 1.0)
			sites += 1
	var sd: Variant = w.get("sky_director")
	if sd is SkyDirector:
		(sd as SkyDirector).clean_fn = func() -> float: return 1.0
		(sd as SkyDirector).local_clean_fn = func() -> float: return 1.0
	print("[tw-finish] preview: %d site(s) restored" % sites)
	var banner: Node = w.get_node_or_null("WorldBanner")  # the arrival card of a fresh start
	if banner is CanvasLayer:
		(banner as CanvasLayer).visible = false
