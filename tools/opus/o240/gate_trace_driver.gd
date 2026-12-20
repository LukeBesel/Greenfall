extends Node
## O240 gate trace driver (see gate_trace_probe.gd). Reuses tools/walk_planets.gd's real-input
## steps (rocket list, system map clicks, landing checks); never sets Homeward.hud_override.

const TAG := "[o240]"
var _fails: Array[String] = []
var _rows: Array[String] = []
## --o240-restore: Tidewell to 25% (tide_pump), then after Anvil (heat_core) and Continue, fly back
## to Ochre and finish it with the crews' own cell write (SphereWork.write_cell) on every counted
## dirty cell: the live survey must restore it (relic, pick, meter) with no override.
var _restore := false
## --o240-full (implies --o240-restore): Rime, Tidewell, Anvil and Verdance finished the same way,
## each after a real flight, then Mk VII on the map, the last seed, the launch home and the credits.
var _full := false
var _extra_share := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_full = "--o240-full" in OS.get_cmdline_user_args()
	_restore = _full or "--o240-restore" in OS.get_cmdline_user_args()
	if _restore:
		_extra_share = {2: 0.25}
	_run.call_deferred()


func _ok(cond: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if cond else "FAIL", what])
	if not cond:
		_fails.append(what)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


## The world of planet `pid` once it is built (another planet's scene or a Continue).
func _world_of(pid: String, timeout_s: float = 600.0) -> SliceOrbit:
	var until := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < until:
		var cs := get_tree().current_scene
		var so: Variant = cs.get("orbit") if cs else null
		if so is SliceOrbit and (so as SliceOrbit).globe and (so as SliceOrbit).globe.planet_id == pid \
				and not bool(cs.get("building")) and (so as SliceOrbit).sites and (so as SliceOrbit).sites.sm:
			return so
		await _wait(0.5)
	return null


## Wait for the arrival to finish (hop down, veil gone), as the walk does.
func _settle(so: SliceOrbit) -> void:
	await WalkPlanets._ready(so)
	var until := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < until and (so.sites.hop.flying or so.sites.hop._veil != null):
		await get_tree().process_frame
	await _wait(6.0)


func _stage(so: SliceOrbit, share: float) -> void:
	WalkPlanets._stage_clean(so, share)


## The exit beat comes from HomewardDirector.record_survey (every CHECK_S) reading the live survey.
func _await_beat(k: int, s: float) -> bool:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		if Homeward.beat_done(StoryArc.exit_beat(k)):
			return true
		await _wait(0.5)
	return Homeward.beat_done(StoryArc.exit_beat(k))


func _gate(so: SliceOrbit, k: int, to: int) -> bool:
	var w: Node = so.w
	var pn := Homeward.planet_name(k)
	var tn := Homeward.planet_name(to)
	var leave := Homeward.leave_pct(k)
	_ok(Homeward.hud_override < 0.0, "%s: no HUD override in effect" % pn)
	var counts := so.sites.sm.planet_counts()
	print("%s %s survey at landing %d/%d (%.4f), stored %.4f, gate %.2f" % [TAG, pn, counts.x, counts.y, Homeward.hud_fraction(false), Homeward.stored_pct(k), leave])
	_stage(so, maxf(leave - 0.01, 0.0))
	await _wait(4.0)
	_ok(not Homeward.beat_done(StoryArc.exit_beat(k)), "%s one point below the gate: no exit beat" % pn)
	_ok(SystemMap.launch_blocker(w, to) != "", "%s below the gate: %s shut ('%s')" % [pn, tn, SystemMap.launch_blocker(w, to)])
	_ok(Homeward.stored_pct(k) < leave, "%s below the gate: stored %.4f < %.2f" % [pn, Homeward.stored_pct(k), leave])
	var t0 := Time.get_ticks_msec()
	_stage(so, maxf(leave, float(_extra_share.get(k, 0.0))))
	var beat := await _await_beat(k, 20.0)
	var lat := Time.get_ticks_msec() - t0
	counts = so.sites.sm.planet_counts()
	_ok(beat, "%s at the gate (%d/%d live cells): the exit beat plays from the live survey (%d ms)" % [pn, counts.x, counts.y, lat])
	_ok(Homeward.stored_pct(k) >= leave, "%s at the gate: stored %.4f >= %.2f" % [pn, Homeward.stored_pct(k), leave])
	_rows.append("%s gate %.2f: live %d/%d=%.4f stored %.4f beat %s in %d ms" % [pn, leave, counts.x, counts.y, Homeward.hud_fraction(false), Homeward.stored_pct(k), beat, lat])
	var need: bool = Homeward.drive() < int(Homeward.planet_def(to).get("nav", 0))
	if need:
		# Staged money (as walk_planets): the drive price is not what this trace measures.
		var dc: Dictionary = Homeward.next_drive().get("cost", {})
		WalkPlanets._set_money(float(dc.get("cubes", 0)) + 5000.0, float(dc.get("parts", 0)) + 20.0)
		await _wait(1.0)
	await WalkPlanets._open_rocket(so)
	var other: Button = WalkPlanets._find_button(so.sites.picker, WalkPlanets.tr_("Other planets"))
	_ok(other != null, "%s: the rocket list offers Other planets" % pn)
	if other == null:
		return false
	await WalkPlanets._click(get_tree(), other)
	await _wait(1.5)
	var sm_: SystemMap = WalkPlanets._map(w)
	if sm_ == null or not sm_.is_open:
		_ok(false, "%s: the system map opens" % pn)
		return false
	for i: int in 8:
		if sm_.selected == to:
			break
		await WalkPlanets._tap(get_tree(), "ui_right" if sm_.selected < to else "ui_left")
		await WalkPlanets._frames(get_tree(), 4)
	_ok(sm_.selected == to, "%s: the arrow keys pick %s" % [pn, tn])
	if need:
		var before := Homeward.drive()
		var db: Button = WalkPlanets._find_button(sm_, WalkPlanets.tr_("Build the drive"))
		_ok(db != null and not db.disabled, "%s: Build the drive is ready" % pn)
		if db:
			await WalkPlanets._click(get_tree(), db)
			await _wait(0.8)
		_ok(Homeward.drive() > before, "%s: the drive is built (Mk %d)" % [pn, Homeward.drive()])
	var go: Button = WalkPlanets._launch_button(sm_)
	_ok(go != null and not go.disabled, "%s: Launch to %s is on" % [pn, tn])
	if go == null:
		return false
	await WalkPlanets._click(get_tree(), go)
	return true


func _run() -> void:
	var so := await _world_of("verdance", 300.0)
	_ok(so != null, "Verdance is up")
	if so == null:
		_end()
		return
	await _wait(8.0)
	await WalkPlanets._ready(so)
	# Verdance: the walk's own real-survey departure (no override), then the real launch to Ochre.
	await WalkPlanets._leave_verdance(so)
	_ok(WalkPlanets._fails.is_empty(), "Verdance departure (walk_planets steps): %s" % "; ".join(WalkPlanets._fails))
	_rows.append("Verdance gate %.2f: stored %.4f beat %s" % [Homeward.leave_pct(0), Homeward.stored_pct(0), Homeward.beat_done(StoryArc.exit_beat(0))])
	var ids := ["verdance", "ochre", "tidewell", "rime", "anvil"]
	for k: int in range(1, 4):
		so = await _world_of(ids[k])
		_ok(so != null, "%s's world is built after the launch" % Homeward.planet_name(k))
		if so == null:
			_end()
			return
		await _settle(so)
		var before := WalkPlanets._fails.size()
		await WalkPlanets._land(so, k)
		_ok(WalkPlanets._fails.size() == before, "%s landing checks (walk_planets._land)" % Homeward.planet_name(k))
		if not await _gate(so, k, k + 1):
			_end()
			return
	so = await _world_of("anvil")
	_ok(so != null, "Anvil's world is built")
	if so == null:
		_end()
		return
	await _settle(so)
	await WalkPlanets._land(so, 4)
	# Anvil: no gate. The tech it grants at 25% (heat_core) must come from the live survey too.
	var tech_at := 0.25
	for t: Dictionary in Homeward.tech_defs():
		if str(t.get("planet", "")) == "anvil":
			tech_at = float(t.get("at", 0.25))
	_stage(so, tech_at)
	await _wait(5.0)
	var anvil_techs: Array = Homeward.techs().filter(func(id: String) -> bool:
		for t: Dictionary in Homeward.tech_defs():
			if str(t.get("id", "")) == id:
				return str(t.get("planet", "")) == "anvil"
		return false)
	_ok(not anvil_techs.is_empty() and Homeward.stored_pct(4) >= tech_at, "Anvil at %.2f: its tech %s is granted from the live survey (stored %.4f)" % [tech_at, str(anvil_techs), Homeward.stored_pct(4)])
	_rows.append("Anvil tech %.2f: stored %.4f techs %s" % [tech_at, Homeward.stored_pct(4), str(Homeward.techs())])
	# Quit to the title and Continue: the stored gates and the open routes survive.
	var stored := []
	for k: int in 5:
		stored.append(Homeward.stored_pct(k))
	var tree := get_tree()
	DevHooks.args.erase("fresh")
	DevHooks.args["menu"] = "1"
	await _wait(1.0)
	await WalkPlanets._tap(tree, "pause")
	await _wait(0.5)
	var pm: PauseMenu = so.w.get("pause_menu") as PauseMenu
	var quit: Button = WalkPlanets._find_button(pm, WalkPlanets.tr_("Quit"))
	_ok(quit != null, "the pause menu offers Quit")
	if quit == null:
		_end()
		return
	await WalkPlanets._click(tree, quit)
	var menu: Node = null
	for i: int in 240:
		var cs := tree.current_scene
		if cs and cs.scene_file_path == PauseMenu.TITLE_SCENE and cs.get("_continue") != null and (cs.get("_continue") as Button).is_visible_in_tree():
			menu = cs
			break
		await _wait(0.5)
	_ok(menu != null, "back at the title with Continue")
	if menu == null:
		_end()
		return
	await _wait(1.5)
	await WalkPlanets._click(tree, menu.get("_continue") as Button)
	DevHooks.args.erase("menu")
	so = await _world_of("anvil")
	_ok(so != null, "Continue rebuilds Anvil")
	if so == null:
		_end()
		return
	await _settle(so)
	for k: int in 5:
		_ok(Homeward.stored_pct(k) >= float(stored[k]) - 1e-6, "after Continue %s keeps its stored share %.4f (now %.4f)" % [Homeward.planet_name(k), float(stored[k]), Homeward.stored_pct(k)])
		if k < 4:
			_ok(SystemMap.launch_blocker(so.w, k) == "", "after Continue %s can be flown to from Anvil ('%s')" % [Homeward.planet_name(k), SystemMap.launch_blocker(so.w, k)])
	if _restore:
		await _restore_ochre(so)
	if _full and _fails.is_empty():
		await _full_campaign()
	_end()


func _restore_ochre(so: SliceOrbit) -> void:
	_ok(Homeward.has_tech("tide_pump") and Homeward.has_tech("heat_core"), "Ochre's caps are lifted: techs %s, cap_for(1) %.2f" % [str(Homeward.techs()), Homeward.cap_for(1)])
	# Anvil -> Ochre with the real system map (a return flight).
	await WalkPlanets._open_rocket(so)
	var other: Button = WalkPlanets._find_button(so.sites.picker, WalkPlanets.tr_("Other planets"))
	_ok(other != null, "Anvil: the rocket list offers Other planets")
	if other == null:
		return
	await WalkPlanets._click(get_tree(), other)
	await _wait(1.5)
	var sm_: SystemMap = WalkPlanets._map(so.w)
	for i: int in 8:
		if sm_.selected == 1:
			break
		await WalkPlanets._tap(get_tree(), "ui_left")
		await WalkPlanets._frames(get_tree(), 4)
	var go: Button = WalkPlanets._launch_button(sm_)
	_ok(sm_.selected == 1 and go != null and not go.disabled, "Anvil: Launch to Ochre is on")
	if go == null:
		return
	await WalkPlanets._click(get_tree(), go)
	so = await _world_of("ochre")
	_ok(so != null, "Ochre is rebuilt on the return")
	if so == null:
		return
	await _settle(so)
	await WalkPlanets._close_docs(so)
	var sm := so.sites.sm
	var field := so.w.get("field") as SphereField
	var before := Homeward.relics().duplicate()
	var picks := Homeward.picks()
	var meter := StoryArc.meter()
	var all := sm.all_regions_count()
	var n := 0
	for c: int in sm._region_of:
		if sm.counts_for_pct(c, all) and sm.cells.is_dirty(c):
			SphereWork.write_cell(sm.cells, field, c, 0.0)
			so.globe.write_cell(c)
			n += 1
	var counts := sm.planet_counts()
	print("%s Ochre on return: wrote %d counted cells clean, live %d/%d (%.6f), stored before %.4f" % [TAG, n, counts.x, counts.y, Homeward.hud_fraction(false), Homeward.stored_pct(1)])
	var until := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until and not Homeward.restored(1):
		await _wait(0.5)
	await _wait(4.0)
	_ok(Homeward.restored(1), "Ochre restored from the live survey (stored %.6f)" % Homeward.stored_pct(1))
	_ok("ochre_glass" in Homeward.relics() and not ("ochre_glass" in before), "Ochre's relic is granted once (%s)" % str(Homeward.relics()))
	_ok(Homeward.picks() == picks + 1, "one Heirloom pick (%d -> %d)" % [picks, Homeward.picks()])
	var m := StoryArc.meter()
	# The meters were credited at Ochre's exit beat (HomewardDirector.record_survey), not at 100%.
	_ok(StoryArc.given(1) and m == meter, "Ochre's gives %s were credited once, at its exit beat (%s -> %s)" % [str(StoryArc.gives(1)), str(meter), str(m)])
	_ok(not Homeward.all_restored() and Homeward.drive_blocker() != "", "the Homeward drive stays shut with four worlds left ('%s')" % Homeward.drive_blocker())
	_rows.append("Ochre restore: cells written %d live %d/%d stored %.6f restored %s relics %s meter %s" % [n, counts.x, counts.y, Homeward.stored_pct(1), Homeward.restored(1), str(Homeward.relics()), str(m)])


func _end() -> void:
	for r: String in _rows:
		print("%s ROW %s" % [TAG, r])
	_fails.append_array(WalkTravel._fails)
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	await _wait(1.0)
	get_tree().quit(0 if _fails.is_empty() else 1)



const IDS := ["verdance", "ochre", "tidewell", "rime", "anvil"]


## The current world -> planet `to` through the rocket list and the system map (builds a drive if needed).
func _fly(so: SliceOrbit, to: int) -> SliceOrbit:
	var pn := Homeward.planet_name(Homeward.current_planet())
	var tn := Homeward.planet_name(to)
	await WalkPlanets._close_docs(so)
	_ok(SystemMap.launch_blocker(so.w, to) == "", "%s -> %s is open ('%s')" % [pn, tn, SystemMap.launch_blocker(so.w, to)])
	await WalkPlanets._open_rocket(so)
	var other: Button = WalkPlanets._find_button(so.sites.picker, WalkPlanets.tr_("Other planets"))
	if other == null:
		_ok(false, "%s: the rocket list offers Other planets" % pn)
		return null
	await WalkPlanets._click(get_tree(), other)
	await _wait(1.5)
	var sm_: SystemMap = WalkPlanets._map(so.w)
	var path := []
	for i: int in 12:
		if sm_.selected == to:
			break
		# The map cycles planets in orbital (AU) order, not by index (SystemMap._cycle).
		await WalkPlanets._tap(get_tree(), "ui_right")
		await WalkPlanets._frames(get_tree(), 6)
		path.append(sm_.selected)
	if path.size() > 1:
		print("%s map selection path to %s: %s" % [TAG, tn, str(path)])
	var go: Button = WalkPlanets._launch_button(sm_)
	if sm_.selected != to or go == null or go.disabled:
		var names := []
		for bb: Node in sm_.find_children("*", "Button", true, false):
			if (bb as Button).is_visible_in_tree():
				names.append("%s%s" % [(bb as Button).text, "(off)" if (bb as Button).disabled else ""])
		_ok(false, "%s: Launch to %s is on (map open %s, selected %d, picker open %s, modal %s, buttons %s)" % [pn, tn, sm_.is_open, sm_.selected, so.sites.picker.is_open, so.any_modal_open(), str(names)])
		return null
	await WalkPlanets._click(get_tree(), go)
	var nso := await _world_of(IDS[to])
	_ok(nso != null, "%s is rebuilt after the flight" % tn)
	if nso:
		await _settle(nso)
		await WalkPlanets._close_docs(nso)
	return nso


## Every counted dirty cell written clean with the crews' own write; the live survey must restore k.
func _finish_world(so: SliceOrbit, k: int) -> bool:
	var pn := Homeward.planet_name(k)
	var sm := so.sites.sm
	var field := so.w.get("field") as SphereField
	var all := sm.all_regions_count()
	var relics := Homeward.relics().size()
	var n := 0
	for c: int in sm._region_of:
		if sm.counts_for_pct(c, all) and sm.cells.is_dirty(c):
			SphereWork.write_cell(sm.cells, field, c, 0.0)
			so.globe.write_cell(c)
			n += 1
	var counts := sm.planet_counts()
	var until := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until and not Homeward.restored(k):
		await _wait(0.5)
	await _wait(4.0)
	await WalkPlanets._close_docs(so)
	var relic := str(Homeward.planet_def(k).get("relic", ""))
	_ok(Homeward.restored(k), "%s restored from the live survey (%d cells written, live %d/%d, stored %.6f, cap %.2f)" % [pn, n, counts.x, counts.y, Homeward.stored_pct(k), Homeward.cap_for(k)])
	if relic != "":
		_ok(relic in Homeward.relics() and Homeward.relics().size() == relics + 1, "%s: relic %s granted once (%s)" % [pn, relic, str(Homeward.relics())])
	_rows.append("%s restore: cells written %d live %d/%d stored %.6f restored %s meter %s techs %s" % [pn, n, counts.x, counts.y, Homeward.stored_pct(k), Homeward.restored(k), str(StoryArc.meter()), str(Homeward.techs())])
	return Homeward.restored(k)


func _full_campaign() -> void:
	var so: SliceOrbit = (get_tree().current_scene.get("orbit") as SliceOrbit)
	for k: int in [3, 2, 4, 0]:
		so = await _fly(so, k)
		if so == null or not await _finish_world(so, k):
			return
	_ok(Homeward.all_restored(), "all five worlds restored (system %.4f)" % Homeward.system_pct())
	_ok(StoryArc.full(), "home meters full %s of %s" % [str(StoryArc.meter()), str(StoryArc.need())])
	var w: Node = so.w
	var hd: HomewardDirector = HomewardDirector.of(w)
	var p: Patch = w.get("patch") as Patch
	if not Homeward.at_home_site(w):
		WalkPlanets._stand(so, p, so.sites.sm.pad_xf(0) * Vector3(4.5, 0, 3.0), so.sites.sm.pad_xf(0).origin)
		await _wait(1.0)
	_ok(Homeward.at_home_site(w), "Lumi is at the Landing Yard")
	var cost: Dictionary = Homeward.drive_def(7).get("cost", {})
	print("%s Mk VII cost %s, blocker '%s', wallet %.0f cubes %.0f parts" % [TAG, str(cost), Homeward.drive_blocker(true), GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()])
	_ok(Homeward.drive_blocker(true) == "", "Mk VII is buyable from the played state ('%s')" % Homeward.drive_blocker(true))
	hd.map.open_map(false, true)
	await _wait(1.5)
	var b: Button = WalkPlanets._find_button(hd.map, WalkPlanets.tr_("Build the drive"))
	_ok(b != null and not b.disabled, "Build the drive (Mk VII) is on the map")
	if b == null:
		return
	await WalkPlanets._click(get_tree(), b)
	await _wait(0.5)
	hd.map.close_map()
	await WalkPlanets._frames(get_tree(), 5)
	_ok(Homeward.drive() == 7 and hd._bed != null and hd._bed.is_visible_in_tree(), "Mk VII bought, the last-seed bed is placed")
	if hd._bed == null:
		return
	var bed: Node3D = hd._bed
	WalkTravel._stand(so, p, bed.to_global(Vector3(0, 0, 1.7)), bed.global_position)
	await WalkTravel._wait_input(get_tree(), p)
	await WalkTravel._tap(get_tree(), "interact")
	_ok(HomewardDirector.home_ready(w), "E plants the last seed")
	await _wait(0.5)
	await WalkTravel._tap(get_tree(), "interact")
	for i: int in 180:
		if Homecoming.playing:
			break
		await _wait(0.25)
	_ok(Homecoming.playing, "E again launches home (Homecoming plays)")
	await _wait(1.0)
	await WalkTravel._tap(get_tree(), "ui_cancel")
	var roll: CreditsRoll = null
	for i: int in 600:
		for child: Node in w.get_children():
			if child is CreditsRoll:
				roll = child
		if roll != null:
			break
		await _wait(0.25)
	_ok(roll != null and Homeward.done(), "home reached, credits rolling, profile done")
	await _wait(1.0)
	await WalkTravel._tap(get_tree(), "ui_accept")
	for i: int in 80:
		if not is_instance_valid(roll):
			break
		await _wait(0.25)
	_ok(not get_tree().paused and (p.input as PlayerInput).enabled, "credits closed, free play with controls")
	_rows.append("Ending: drive %d done %s relics %s system %.4f" % [Homeward.drive(), Homeward.done(), str(Homeward.relics()), Homeward.system_pct()])
