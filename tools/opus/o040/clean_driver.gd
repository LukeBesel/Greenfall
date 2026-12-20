extends RefCounted
## O040 driver (loaded at run time by clean_probe.gd, after the autoloads exist). See clean_probe.gd.

const Ledger := preload("res://tools/opus/o040/clean_ledger.gd")

var tree: SceneTree
var _t0: int = 0
var _fails: Array[String] = []
var _hex_events: int = 0
var _restored_toasts: Array[String] = []
var _lumi_set: Dictionary = {}
var _made_at_start: Dictionary = {}


func _init(p_tree: SceneTree, t0: int) -> void:
	tree = p_tree
	_t0 = t0


func _run(so: Node) -> void:
	EventBus.hex_cleaned.connect(func(_h: int, _c: Vector3, _b: Variant) -> void: _hex_events += 1)
	EventBus.toast.connect(func(t: String, _k: String) -> void:
		if "restored" in t.to_lower():
			_restored_toasts.append(t))
	await _frames(30)
	print("[o040] world up in %d ms planet=%s phase=%s" % [Time.get_ticks_msec() - _t0, so.globe.get("planet_id"), _arg_s("o040-phase", "fresh")])
	if _arg_s("o040-phase", "fresh") == "fresh":
		await _fresh(so)
	else:
		await _reload(so)
	print("[o040] RESULT phase=%s fail=%d (%d ms)" % [_arg_s("o040-phase", "fresh"), _fails.size(), Time.get_ticks_msec() - _t0])
	for s: String in _fails:
		print("[o040]   " + s)
	tree.quit(1 if not _fails.is_empty() else 0)


# --- fresh ------------------------------------------------------------------------------------

func _fresh(so: Node) -> void:
	if _has("o040-tech"):
		for pair: Variant in Homeward.planet_def(0).get("needs_tech", []):
			if not (str(pair[0]) in Homeward.techs()):
				Homeward.techs().append(str(pair[0]))
	_mismatch(so, "at load")
	print("[o040] cap_for(verdance)=%.2f ends_here=%s" % [Homeward.cap_for(0), str(Homeward.ends_here())])
	# The six launch towns awake (as WalkPlanets._prepare_launch stages them, without its
	# WalkBellford.stage_route: that clears bank cells in SphereCells only, behind the field's back,
	# which leaves live pieces on cells the survey calls clean; a test artefact, not play).
	for e: Dictionary in HubPlan.entries("verdance"):
		var i := int(e["site"])
		if i > 0 and HubPlan.is_main("verdance", i) and not HubPlan.woken(i):
			so.sites.purpose.wake(i, true)
	GameState.flags["rocket_tier"] = 3
	GameState.stats["rocket_tier"] = 3
	print("[o040] towns awake %d/%d built=%s" % [HubPlan.restored_main("verdance"), HubPlan.main_total("verdance"), str(Array(so.globe.site_manager.built))])
	await _frames(10)
	_mismatch(so, "after staging")
	var L := Ledger.new(so)
	var before := L.snapshot()
	print("[o040] before clean: pc=%s dirty=%d stored=%.4f" % [str(before["pc"]), (before["dirty"] as Array).size(), Homeward.stored_pct(0)])
	var lumi_cells := await _clean_all(so, L)
	# Let the director's periodic survey see it (CHECK_S), as play would.
	for k: int in 40:
		await _wait(0.5)
		if Homeward.stored_pct(0) >= Homeward.cap_for(0) - 1e-6 and (Homeward.cap_for(0) < 1.0 or Homeward.beat_done(Homeward.GREEN_SHOWN)):
			break
	await _wait(3.0)
	var ref := L.snapshot()
	ref["green_shown"] = Homeward.beat_done(Homeward.GREEN_SHOWN)
	ref["restored_toasts"] = _restored_toasts.size()
	print("[o040] finished: lumi-cleaned cells=%d pc=%s dirty=%d stored=%.4f restored=%s GREEN_LOG=%s GREEN_SHOWN=%s relics=%s picks=%d hex events=%d toasts=%s" % [
		lumi_cells, str(ref["pc"]), (ref["dirty"] as Array).size(), Homeward.stored_pct(0), str(Homeward.restored(0)),
		str(Homeward.beat_done(Homeward.GREEN_LOG)), str(Homeward.beat_done(Homeward.GREEN_SHOWN)), str(Homeward.relics()), Homeward.picks(), _hex_events, str(_restored_toasts)])
	if (ref["dirty"] as Array).size() > 0:
		_fails.append("fresh: %d cells still dirty after the clean (first %s)" % [(ref["dirty"] as Array).size(), str((ref["dirty"] as Array).slice(0, 8))])
	if Homeward.cap_for(0) >= 1.0 and not Homeward.restored(0):
		_fails.append("fresh: 100%% clean and cap 1.0 but Verdance not stored as restored (%.4f)" % Homeward.stored_pct(0))
	var f := FileAccess.open(_arg_s("o040-ref", "/tmp/o040/ref.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(ref))
	f.close()
	_hex_events = 0
	_fails.append_array(L.compare(ref, "fresh/finished"))
	for c: int in L.bad.slice(0, 6):
		var live := 0
		var total := 0
		for pid: int in so.globe.field.pieces_in(c):
			total += 1
			live += so.globe.field.piece_alive[pid]
		print("[o040] bad cell %d: lumi=%s made_at_start=%s junk=%.3f state=%d flags=%d hex_clean=%d hex_left=%.3f hex_total=%.3f removed=%.3f pieces %d/%d hub=%d water=%d" % [c, str(_lumi_set.has(c)), str(_made_at_start.has(c)),
			so.globe.cells.junk[c], so.globe.cells.state[c], so.globe.cells.flags[c], so.globe.field.hex_clean[c], so.globe.field.hex_left[c], so.globe.field.hex_total[c], so.globe.field.removed_fraction(c), live, total, so.globe.field.hex_hub[c], so.globe.field.hex_water[c]])
	await _tour(so, ref, "fresh/tour")
	_check(SaveManager.save_game(), "fresh: save after tour")
	await _frames(5)
	if _has("o040-no-flight"):
		return
	# What a player has at this point (staged as tools/walk_planets.gd _leave_verdance does): the
	# shuttle, the bench, the repaired bridge, the Mk V drive.
	YardBuilds.mark_built("shuttle")
	YardBuilds.state()["bench"] = true
	GameState.orbit["rocket_owned"] = true
	GameState.flags["shuttle_plans"] = true
	GameState.flags["map_seen"] = true
	GameState.flags["onboard_brief"] = true
	if Bellford.inst and not Bellford.bridge_fixed():
		Bellford.inst._fix(true)
	Homeward.state()["drive"] = maxi(Homeward.drive(), 5)
	await _frames(5)
	print("[o040] before launch: departure_blocker=%s repair_blocker=%s discovered(1)=%s blocker=%s" % [Homeward.departure_blocker(0), Homeward.repair_blocker(), str(Homeward.discovered(1)), SystemMap.launch_blocker(so.w, 1)])
	_fails.append_array(Ledger.new(so).compare(ref, "fresh/staged-launch"))
	# Away and back on the rocket's own path (OrbitSites.launch_planet -> HubHop -> Homeward.travel_to_planet).
	var och := await _fly(so, 1)
	if och == null:
		return
	await _wait(20.0)
	print("[o040] on %s: Verdance planet_clean=%.4f stored=%.4f" % [och.globe.get("planet_id"), Homeward.planet_clean(0), Homeward.stored_pct(0)])
	_check(Homeward.planet_clean(0) >= 1.0 - 1e-9, "away: the map's Verdance %% holds while on Ochre (%.6f)" % Homeward.planet_clean(0))
	var home := await _fly(och, 0)
	if home == null:
		return
	await _wait(5.0)
	var L2 := Ledger.new(home)
	_fails.append_array(L2.compare(ref, "return/landed"))
	await _tour(home, ref, "return/tour")
	_check(SaveManager.save_game(), "return: save after tour")
	await _frames(5)
	_events_check(ref, "return")


func _clean_all(so: Node, L: RefCounted) -> int:
	var g: OrbitPlanet = so.globe
	var field: SphereField = g.field
	var cells: SphereCells = g.cells
	# Lumi's own pickup on every made cell (the near ring): rewards, hexes_paid, on_hex_clean.
	var lumi := 0
	_lumi_set = {}
	_made_at_start = {}
	for c: int in cells.n:
		if field.materialized[c] == 1:
			_made_at_start[c] = true
	for c: int in cells.n:
		if field.materialized[c] == 0 or not field.cell_dirty(c):
			continue
		_lumi_set[c] = true
		var any := false
		for pid: int in field.pieces_in(c):
			if field.piece_alive[pid] == 1:
				so.collect_piece(pid, true)
				any = true
		if any:
			lumi += 1
	await _frames(2)
	_mismatch(so, "after lumi pass")
	# The crews' writer for everything else (made cells whose pieces did not reach the 95% rule too).
	var n := 0
	for c: int in cells.n:
		if field.cell_dirty(c):
			SphereWork.write_cell(cells, field, c, 0.0)
			n += 1
			if n % 4000 == 0:
				await tree.process_frame
	print("[o040] clean: lumi pickup cells=%d crew writes=%d" % [lumi, n])
	return lumi


# --- reload -----------------------------------------------------------------------------------

func _reload(so: Node) -> void:
	var f := FileAccess.open(_arg_s("o040-ref", "/tmp/o040/ref.json"), FileAccess.READ)
	if f == null:
		_fails.append("reload: no reference snapshot")
		return
	var ref: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var L := Ledger.new(so)
	_fails.append_array(L.compare(ref, "reload/load"))
	await _wait(8.0)
	_fails.append_array(L.compare(ref, "reload/settled"))
	await _tour(so, ref, "reload/tour")
	_check(SaveManager.save_game(), "reload: save after tour")
	await _frames(5)
	_events_check(ref, "reload")


func _events_check(ref: Dictionary, tag: String) -> void:
	_check(_hex_events == 0, "%s: no hex-cleaned event on a finished world (%d)" % [tag, _hex_events])
	# The finish moment plays exactly once: if it played before the snapshot, nothing again.
	if bool(ref.get("green_shown", false)):
		_check(_restored_toasts.is_empty() or tag == "fresh", "%s: the restored moment did not replay (%s)" % [tag, str(_restored_toasts)])
	else:
		print("[o040] %s: finish moment had not shown at snapshot; GREEN_SHOWN now %s" % [tag, str(Homeward.beat_done(Homeward.GREEN_SHOWN))])


# --- streaming tour ---------------------------------------------------------------------------

func _tour(so: Node, ref: Dictionary, tag: String) -> void:
	var g: OrbitPlanet = so.globe
	var sm: SiteManager = g.site_manager
	var p: Patch = so.w.get("patch")
	var stops: Array[Vector3] = []
	for i: int in g.sites.size():
		stops.append((g.sites[i]["transform"] as Transform3D).origin)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40040
	for k: int in int(_arg_f("o040-random-stops", 4.0)):
		stops.append(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * g.grid.radius_m)
	stops.append((g.sites[0]["transform"] as Transform3D).origin)
	var L := Ledger.new(so)
	var built_seen := 0
	for k: int in stops.size():
		var at: Vector3 = stops[k]
		var up := at.normalized()
		var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
		# Stand a little off the hub's middle (not inside a building), facing along the ground.
		var pos := (at + side * 30.0).normalized() * (g.grid.radius_m + g.terrain.height((at + side * 30.0).normalized()) + 0.6)
		p.place_on_sphere(pos, up.cross(side).normalized())
		await _wait(float(_arg_f("o040-stop-s", 6.0)))
		var towns := 0
		for pf: Variant in sm.prefabs:
			if pf != null:
				towns += 1
		built_seen = maxi(built_seen, towns)
		_fails.append_array(L.compare(ref, "%s/stop%d(towns=%d,nearest=%d)" % [tag, k, towns, sm.nearest]))
	print("[o040] %s: %d stops, up to %d towns loaded at once" % [tag, stops.size(), built_seen])


# --- flight -----------------------------------------------------------------------------------

func _fly(so: Node, k: int) -> Node:
	var sites: OrbitSites = so.sites
	var old_id := so.get_instance_id()
	print("[o040] launch %s -> %s" % [so.globe.get("planet_id"), Homeward.planet_name(k)])
	var ok: bool = await sites.launch_planet(Homeward.PLANET_BASE - k)
	if not ok:
		_fails.append("flight to %s refused (blocker '%s')" % [Homeward.planet_name(k), SystemMap.launch_blocker(so.w, k)])
		return null
	for t: int in 600:
		await _wait(0.5)
		var n := _find_slice(tree.root)
		if n != null and n.get_instance_id() != old_id and _ready_world(n) and Homeward.current_planet() == k:
			var hop := n.w.get_node_or_null("HubHop") as HubHop
			for u: int in 120:
				if hop == null or not hop.flying:
					break
				await _wait(0.5)
			await _frames(30)
			print("[o040] landed on %s" % n.globe.get("planet_id"))
			return n
	_fails.append("never landed on %s" % Homeward.planet_name(k))
	return null


# --- helpers ----------------------------------------------------------------------------------

func _ready_world(so: Node) -> bool:
	var g: Variant = so.get("globe")
	if g == null or not is_instance_valid(g) or g.get("site_manager") == null or g.get("field") == null:
		return false
	if so.get("sites") == null or so.w == null or bool(so.w.get("building")):
		return false
	var tidy: Node = so.get_node_or_null("StartJunkTidy")
	if tidy and tidy.has_method("done") and not bool(tidy.call("done")):
		return false
	return true


func _find_slice(n: Node) -> Node:
	var sc: Script = n.get_script()
	if sc and sc.get_global_name() == &"SliceOrbit" and is_instance_valid(n) and not n.is_queued_for_deletion():
		return n
	for c: Node in n.get_children():
		var r: Node = _find_slice(c)
		if r:
			return r
	return null


func _check(ok: bool, what: String) -> void:
	print("[o040] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


func _frames(n: int) -> void:
	for k: int in n:
		await tree.process_frame


func _wait(s: float) -> void:
	await tree.create_timer(s, true, false, true).timeout


static func _has(k: String) -> bool:
	for a: String in OS.get_cmdline_user_args():
		if a == "--" + k or a.begins_with("--" + k + "="):
			return true
	return false


static func _arg_f(k: String, d: float) -> float:
	return float(_arg_s(k, str(d)))


static func _arg_s(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return d


## Cells the survey calls clean while the field still holds live pieces there.
func _mismatch(so: Node, tag: String) -> void:
	var f: SphereField = so.globe.field
	var cl: SphereCells = so.globe.cells
	var n := 0
	var first := []
	for c: int in cl.n:
		if f.materialized[c] == 0 or cl.is_dirty(c) or (cl.state[c] == 5 and cl.junk[c] > SphereCells.CLEAN_LEFT):
			continue
		for pid: int in f.pieces_in(c):
			if f.piece_alive[pid] == 1:
				n += 1
				if first.size() < 6:
					first.append([c, cl.flags[c], snappedf(cl.junk[c], 0.001), f.hex_clean[c]])
				break
	print("[o040] mismatch %s: %d clean-by-survey cells hold live pieces %s" % [tag, n, str(first)])
