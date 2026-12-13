extends RefCounted
## CHECK-verdance-<site>-<state> (issue #98): one Verdance base traced headless in one state.
## States (--chk-state):
##   sleeping  Lumi lands (rocket hop, --hop-skip); nothing built, the base asleep.
##   live      the chain's steps done: yard machines built with real E at their spots (paid), the
##             rest SIMULATED (one robot spawned, the outpost and cleaned counts written), then E is pressed for real at the landmark
##             console (InputEventKey E), the wake price paid by the game; traced during the wake.
##   restored  woken free (HubPurpose.wake(i, true)), its yard machines built free, level 5,
##             prefab state 5 / 1.0 (SIMULATED, as Q03's restore). Home (site 0): every YardBuilds
##             machine marked built, level 5.
##   reloaded  run 1 (--chk-save): restored as above, a Scoopie + Haul Bug lane, a fingerprint
##             written to user://chk_<site>.json, SaveManager.save_game(); run 2 (no --fresh, the
##             --orbit Continue path) compares the fingerprint on the first frame with a crew and
##             after the world is built, then traces.
## Trace (every state):
##   stations  every Interactables entry within 45 m of the pad (enabled, shown) + the workbench +
##             the bin + the landmark foot: TargetReach.reach at the anchor; Lumi placed at 8 points
##             round it at 0.55 x its E radius (free ground only), facing it: is a prompt offered
##             and is it this station's (Interactables.nearest / near_bench)?
##   walk map  a 0.5 m grid (TargetReach.is_free with colliders, Lumi ignored) 48 m round the pad,
##             flooded from the free cell nearest the rocket's E point: is each station's E disc
##             joined to it? Free cells inside each E disc.
##   lane      a Scoopie and a Haul Bug of this hub (SphereCrew.spawn at the Bot Bay's build point
##             or the bin), --chk-lane=S game seconds at --time-scale: hexes worked in the region,
##             bales cashed, robots inside a building, robots parked on an E point (< 0.9 m, two
##             samples running), each robot's path length.
## Lines: [chk] ...; FAULT lines at the end.

const TAG: String = "[chk]"
const PAD_R: float = 45.0
const GRID_R: float = 48.0
const STEP: float = 0.5

var tree: SceneTree
var so: SliceOrbit
var w: Node
var args: Dictionary = {}
var faults: Array[String] = []
var site: int = 0
var state: String = "restored"
var made: Array = []  # lane robots (dicts of SphereCrew.units)


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	site = int(args.get("chk-site", "0"))
	state = str(args.get("chk-state", "restored"))
	var t0: int = Time.get_ticks_msec()
	var first_snap: Dictionary = {}
	for k: int in 1200:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			if state == "reloaded" and not args.has("chk-save") and first_snap.is_empty() and so.crews and so.crews.crew:
				first_snap = _snap()
				print("%s first frame with a crew, %.1f s after boot (world building %s)" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0, str(so.w.get("building"))])
			break
		await tree.process_frame
	if so == null:
		print("%s FAIL no SliceOrbit" % TAG)
		tree.quit(2)
		return
	w = so.w
	var lv_seen: Array = []
	var play_snap: Dictionary = {}
	for k: int in 2400:
		if state == "reloaded" and not args.has("chk-save") and first_snap.is_empty() and so.crews and so.crews.crew:
			first_snap = _snap()
			print("%s first frame with a crew, %.1f s after boot (world building %s)" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0, str(w.get("building"))])
		if so.sites and so.sites.sm and site < so.sites.sm.levels.size():
			var lv: int = so.sites.sm.levels[site]
			if lv_seen.is_empty() or int(lv_seen[-1]) != lv:
				lv_seen.append(lv)
				print("%s site %d level %d at %.2f s after boot (world building %s)" % [TAG, site, lv, (Time.get_ticks_msec() - t0) / 1000.0, str(w.get("building"))])
		if state == "reloaded" and not args.has("chk-save") and play_snap.is_empty() and not bool(w.get("building")) and w.get("patch") != null:
			play_snap = _snap()
			print("%s first playable frame (building false), %.1f s after boot" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0])
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.process_frame
	if not play_snap.is_empty():
		first_snap["_play"] = play_snap
	await _wait(4.0)
	var sm: SiteManager = so.sites.sm
	print("%s planet %s site %d '%s' state %s, world up %.1f s after boot" % [TAG, sm.planet_id, site, HubPlan.hub_name(sm.planet_id, site), state, (Time.get_ticks_msec() - t0) / 1000.0])
	if state == "reloaded" and not args.has("chk-save"):
		await _reloaded(first_snap)
	else:
		if not args.has("chk-keep-tutorial"):  # SIMULATED: the opening's brief and tutorial marked done
			GameState.flags["onboard_brief"] = true
			GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
		if not await _go_to(site):
			_fault("could not get to site %d" % site)
			_end()
			return
		match state:
			"restored", "reloaded":
				await _restore(site)
			"live":
				if site == 0:
					await _home_live()
				else:
					await _live(site)
		if not args.has("chk-keep-money"):
			_money()
		print("%s wallet at the trace: %.0f cubes, %.0f parts" % [TAG, GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()])
		await _trace("after " + state)
		if state == "sleeping" and site != 0:
			await _poke_asleep(site)
		if args.has("chk-cross"):
			await _cross_tests()
		if args.has("chk-lane") or state == "reloaded":
			var st0: String = JSON.stringify(so.sites.purpose.steps(site)) if site != 0 else "-"
			await _lane(float(args.get("chk-lane", "120")))
			if site != 0:
				print("%s steps before the lane %s" % [TAG, st0])
				print("%s steps after the lane  %s; landmark prompt '%s'" % [TAG, JSON.stringify(so.sites.purpose.steps(site)), so.sites.purpose.landmark_prompt()])
		if args.has("chk-save"):
			var fp: Dictionary = _snap()
			var f := FileAccess.open("user://chk_%d.json" % site, FileAccess.WRITE)
			f.store_string(JSON.stringify(fp, "  "))
			f.close()
			var ok: bool = SaveManager.save_game()
			print("%s saved: %s; fingerprint %s" % [TAG, str(ok), JSON.stringify(fp)])
	_end()


func _end() -> void:
	print("%s ---- %d faults" % [TAG, faults.size()])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	print("%s %s" % [TAG, "PASS" if faults.is_empty() else "FAIL"])
	tree.quit(0)


func _fault(s: String) -> void:
	faults.append(s)
	print("%s fault: %s" % [TAG, s])


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


## Real seconds.
func _wait(s: float) -> void:
	await tree.create_timer(s, true, false, true).timeout


## Game seconds.
func _game_wait(s: float) -> void:
	await tree.create_timer(s, true, false, false).timeout


func _money() -> void:
	for cur: String in ["cubes", "parts"]:
		GameState.currencies[cur] = BigNum.from_float(1.0e7)
		EventBus.currency_changed.emit(cur, GameState.currencies[cur])


# --- Getting there and the states ------------------------------------------------------------------

func _go_to(i: int) -> bool:
	var sm: SiteManager = so.sites.sm
	if i == 0:
		return true
	var ok: bool = await so.sites.hop_to(i)
	for k: int in 120:
		if not so.sites.hop.flying and sm.prefab(i) != null and sm.prefab(i).is_built:
			break
		await _wait(0.5)
	var fy: FarYard = FarYard.of(w)
	for k: int in 60:
		if fy == null or fy.site() == i:
			break
		await _wait(0.5)
	await _wait(3.0)
	print("%s hop to %d: %s, yard site %d" % [TAG, i, str(ok), fy.site() if fy else -1])
	return ok and sm.prefab(i) != null


func _restore(i: int) -> void:
	var sm: SiteManager = so.sites.sm
	var fy: FarYard = FarYard.of(w)
	if i == 0:
		for id: String in YardBuilds.IDS:
			if not YardBuilds.built(id):
				YardBuilds.mark_built(id)
				YardBuilds.events.built.emit(id)
		var hub: Hub = w.get("hub") as Hub
		_money()
		while hub and hub.level < 5:
			if not hub.upgrade():  # the game's own level-up, paid
				print("%s home: Hub.upgrade() refused at level %d" % [TAG, hub.level])
				break
		print("%s home: hub level %d" % [TAG, hub.level if hub else -1])
	else:
		# The yard first, 0.8 s apart (a player's order: the chain wants the bench and the Bot Bay
		# before the wake), then the wake. Waking first made FarYard.is_built(i, "bench") true by
		# the old-save rule (a woken base with no yard record had its bench), so build() skipped
		# the bench and its model stayed hidden and not solid: a probe artifact in the earlier
		# restored / reloaded checks' pre-save traces.
		for id: String in FarYard.ORDER:
			var okb: bool = fy.build(i, id, true)
			print("%s restore: FarYard.build(%d, %s, free) -> %s" % [TAG, i, id, str(okb)])
			await _wait(0.8)
		so.sites.purpose.wake(i, true)
	sm.set_level(i, 5)
	var pf: SitePrefab = sm.prefab(i)
	if pf:
		pf.set_state(5, 1.0)
	print("%s SIMULATED restore of site %d (home: every YardBuilds machine marked built, the hub levelled by Hub.upgrade): woken %s, level %d, yard %s" % [TAG, i, str(HubPlan.woken(i)), sm.levels[i], _yard_txt(i)])
	await _settle()


func _settle() -> void:
	var pf: SitePrefab = so.sites.sm.prefab(site)
	for k: int in 60:
		await _wait(0.5)
		if (pf == null or pf.is_built) and not BuildBudget.active() and k >= 16:
			break
	for k: int in 8:
		await tree.physics_frame


## Live: the chain's steps SIMULATED done, then real E at the landmark console.
func _live(i: int) -> void:
	var hp: HubPurpose = so.sites.purpose
	var fy: FarYard = FarYard.of(w)
	print("%s live: steps before %s" % [TAG, JSON.stringify(hp.steps(i))])
	for d: Dictionary in hp.steps(i):
		match str(d["do"]):
			"build":
				await _build_real(i, str(d["id"]))
			"robot":
				_spawn_lane(i)
			"clean":
				HubPlan.state(i)["clean_best"] = int(d["need"])
			"outposts":
				HubPlan.state(i)["outposts"] = int(d["need"])
	await _settle()
	print("%s live: SIMULATED steps; now %s; can_wake %s; prompt '%s'" % [TAG, JSON.stringify(hp.steps(i)), str(hp.can_wake(i)), hp.landmark_prompt()])
	_money()
	var lm: Dictionary = hp.landmark(i)
	var p: Patch = w.get("patch") as Patch
	if lm.is_empty():
		_fault("live: no landmark at site %d" % i)
		return
	# Stand at the first free point round the landmark's foot within its E reach, facing it.
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var a: Vector3 = lm["pos"]
	var stood: bool = false
	var stand_at: Vector3 = Vector3.ZERO
	for r: float in [3.0, 5.0, 7.0, 9.0]:
		for k: int in 12:
			var up: Vector3 = a.normalized()
			var north: Vector3 = -SphereGrid.frame(up).z
			var gp: Vector3 = so.globe.terrain.ground((a + north.rotated(up, TAU * k / 12.0) * r).normalized())
			if tr_.why(gp.normalized()) != "" or not tr_.escapes(gp.normalized()):
				continue
			p.place_on_sphere(gp, (a - gp).normalized())
			for f: int in 6:
				await tree.physics_frame
			await _wait(0.6)
			var nr: Dictionary = (w.get("interactables") as Interactables).nearest(p.global_position)
			if nr.get("node") == hp.get("_spot"):
				stood = true
				stand_at = gp
				print("%s live: Lumi at %.1f m from the landmark foot (ring %d), prompt '%s'" % [TAG, gp.distance_to(a), k, p.prompt])
				break
		if stood:
			break
	if not stood:
		_fault("live: no free spot within %.0f m of the landmark foot where its E is the nearest" % HubPurpose.LANDMARK_REACH_M)
		return
	var c0: float = GameState.get_currency("cubes").to_float()
	var p0: float = GameState.get_currency("parts").to_float()
	var price: String = JSON.stringify(HubPlan.wake_cost(so.sites.sm.planet_id))
	var woke: Array = [0]
	hp.woke.connect(func(s: int) -> void: woke[0] += 1)
	_watch_input(15.0)  # runs beside the steps below
	await _press_e()
	await _wait(0.5)
	print("%s live: after real E: woken %s (woke signals %d), cubes %+.0f, parts %+.0f (wake price before E %s; the wake's gift is added)" % [TAG, str(HubPlan.woken(i)), woke[0],
		GameState.get_currency("cubes").to_float() - c0, GameState.get_currency("parts").to_float() - p0, price])
	if not HubPlan.woken(i):
		_fault("live: real E at the console did not wake the base (prompt '%s')" % p.prompt)
	# During the wake: trace now (the wake's animation / rebuild runs under it), then again settled.
	await _wait(1.0)
	await _trace("during the wake (1.5 s after E)")
	# A second E where the first was pressed (the trace left Lumi by the rocket: put him back).
	p.place_on_sphere(stand_at, (a - stand_at).normalized())
	for f: int in 6:
		await tree.physics_frame
	await _wait(0.4)
	var prm2: String = str(p.prompt)
	var lm_has: bool = (w.get("interactables") as Interactables).nearest(p.global_position).get("node") == hp.get("_spot")
	await _press_e()
	await _wait(0.5)
	print("%s live: second E at the landmark (prompt '%s', its E nearest %s): woke signals %d, overlay open %s" % [TAG, prm2, str(lm_has), woke[0], str(so.overlay_open())])
	if args.has("chk-locker") and not FarYard.is_built(i, "locker"):
		await _build_real(i, "locker")
		await _wait(2.0)
	for id: String in FarYard.ORDER:
		var m: Node3D = fy._models.get("%d:%s" % [i, id]) as Node3D
		if m and FarYard.is_built(i, id):
			var crew: SphereCrew = so.crews.crew
			var d0: Vector3 = crew.surface.up_at(m.global_position)
			print("%s live: %s built, model scale %s; robots' obstacle map at its centre: inside %s (faryard%d has %d circles)" % [TAG, id, str(m.scale), str(crew._inside_building(d0, 0.0)), i, (crew._site_obs.get("faryard%d" % i, []) as Array).size()])
	if woke[0] != 1:
		_fault("live: woke %d times after two E presses" % woke[0])
	await _settle()


## Real E at base i's marked spot `id` (paid by the game); a free build only if that fails (a fault).
func _build_real(i: int, id: String) -> void:
	var fy: FarYard = FarYard.of(w)
	var pl: Patch = w.get("patch") as Patch
	_money()
	var sp: Variant = fy.spot_point(i, id)
	if sp is Vector3:
		var g: Vector3 = so.globe.terrain.ground((sp as Vector3).normalized())
		var hold: Node3D = fy.spot_node(i, id)
		var look: Vector3 = hold.global_position if hold else g
		var fw: Vector3 = look - g
		fw = fw - g.normalized() * fw.dot(g.normalized())
		pl.place_on_sphere(g, fw.normalized() if fw.length() > 0.05 else -SphereGrid.frame(g.normalized()).z)
		for f: int in 6:
			await tree.physics_frame
		await _wait(0.4)
		for attempt: int in 4:
			var c0: float = GameState.get_currency("cubes").to_float()
			var prm: String = str(pl.prompt)
			var inp: Variant = pl.get("input")
			var why: String = "input enabled %s, carried %d, cubing %.2f, loose bale in reach %s, can dig %s, near bench %s, nearest E '%s', screens %s" % [
				str(inp.get("enabled")) if inp else "?", (pl.get("carried") as Array).size(), float(pl.get("_cubing")),
				str(pl.call("nearest_loose_cube") != null), str(pl.detector.can_dig()) if pl.get("detector") else "?", str(so.near_bench()),
				str((w.get("interactables") as Interactables).nearest(pl.global_position).get("node", null)), str(_open_screens())]
			await _press_e()
			await _wait(0.3)
			print("%s real E at the %s spot, try %d at %.1f s after the move (prompt '%s'; %s): built %s, cubes %+.0f" % [TAG, id, attempt + 1, 0.4 + attempt * 2.6, prm, why, str(FarYard.is_built(i, id)), GameState.get_currency("cubes").to_float() - c0])
			if FarYard.is_built(i, id):
				break
			await _wait(2.0)
	if not FarYard.is_built(i, id):
		_fault("real E at the %s spot did not build it" % id)
		fy.build(i, id, true)


func _press_e() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	Input.parse_input_event(ev)
	await tree.physics_frame
	await tree.process_frame
	await tree.physics_frame
	var up := InputEventKey.new()
	up.keycode = KEY_E
	up.physical_keycode = KEY_E
	up.pressed = false
	Input.parse_input_event(up)
	await tree.process_frame


func _yard_txt(i: int) -> String:
	if i == 0:
		var b: Array = []
		for id: String in YardBuilds.IDS:
			if YardBuilds.built(id):
				b.append(id)
		return ",".join(b)
	var o: Array = []
	for id: String in FarYard.ORDER:
		if FarYard.is_built(i, id):
			o.append(id)
	return ",".join(o)


# --- Stations ---------------------------------------------------------------------------------------

func _stations() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sm: SiteManager = so.sites.sm
	var pad: Vector3 = sm.pad_xf(site).origin
	var ia: Interactables = w.get("interactables") as Interactables
	for e: Dictionary in ia._items:
		var nv: Variant = e["node"]
		if not is_instance_valid(nv):
			continue
		var n: Node3D = nv
		if not n.is_inside_tree() or bool(e.get("low", false)):
			continue
		if n.global_position.distance_to(pad) > PAD_R or str(n.get_parent().name) in ["EasterEggs", "Treasures"]:
			continue
		if str(n.get_parent().name) == "Fauna":  # a bird's or animal's anchor: it moves with the animal Lumi is near, not a station
			print("%s note: skipped the moving fauna anchor %s ('%s')" % [TAG, n.name, str((e["prompt"] as Callable).call()) if e["prompt"] is Callable else str(e["prompt"])])
			continue
		var en: Callable = e["enabled"]
		if en.is_valid() and not bool(en.call()):
			continue
		var pr: Variant = e["prompt"]
		var what: String = (str((pr as Callable).call()) if pr is Callable else str(pr)).strip_edges()
		var nm: String = (str(n.get_parent().name) + "/" + str(n.name)) if n.get_parent() else str(n.name)
		out.append({"pos": n.global_position, "r": float(e["r"]), "node": n, "name": nm, "what": what})
	var bp: Vector3 = so.bench_position()
	if bp.distance_to(pad) < PAD_R:
		out.append({"pos": bp, "r": SliceOrbit.BENCH_RANGE, "node": null, "name": "Workbench", "what": "workbench", "bench": true})
	var fy: FarYard = FarYard.of(w)
	var bin: Variant = null
	if site != 0 and fy and fy.site() == site and fy.depot(site):
		bin = fy.depot(site).bin_world()
	elif site == 0 and w.get("depot") is Depot:
		bin = (w.get("depot") as Depot).bin_world()
	if bin is Vector3:
		out.append({"pos": bin, "r": 2.6, "node": null, "name": "Bin", "what": "(bin: drop / sell by walking in)", "bin": true})
	var lm: Dictionary = so.sites.purpose.landmark(site)
	if not lm.is_empty():
		out.append({"pos": lm["pos"], "r": HubPurpose.LANDMARK_REACH_M, "node": so.sites.purpose.get("_spot"), "name": "Landmark foot", "what": so.sites.purpose.landmark_prompt(), "landmark": true})
	return out


func _local(p: Vector3) -> Vector3:
	return so.sites.sm.pad_xf(site).affine_inverse() * p


func _trace(when: String) -> void:
	var p: Patch = w.get("patch") as Patch
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var ia: Interactables = w.get("interactables") as Interactables
	var sts: Array[Dictionary] = _stations()
	print("%s ==== trace %s: %d stations; yard %s; woken %s; level %d; rocket built %s at site %d; robots here %d" % [TAG, when, sts.size(), _yard_txt(site),
		str(HubPlan.woken(site)) if site != 0 else "home", so.sites.sm.levels[site], str(Hub.rocket_built()), so.sites.rocket_site(),
		int(so.sites.purpose.crew_summary(site).get("robots", 0))])
	var flood: Dictionary = _flood(tr_)
	for st: Dictionary in sts:
		var a: Vector3 = st["pos"]
		var lp: Vector3 = _local(a)
		var why: String = tr_.reach(a)
		var up: Vector3 = a.normalized()
		var north: Vector3 = -SphereGrid.frame(up).z
		var r: float = float(st["r"])
		var tried: int = 0
		var mine: int = 0
		var other: Array = []
		var none: int = 0
		if not st.has("bin"):
			var frac: float = 0.55 if r < 6.0 else 0.4
			for k: int in 8:
				var gp: Vector3 = so.globe.terrain.ground((a + north.rotated(up, TAU * k / 8.0) * r * frac).normalized())
				if not tr_.is_free(gp.normalized()):  # inside the station's own solid: try nearer its edge of reach
					gp = so.globe.terrain.ground((a + north.rotated(up, TAU * k / 8.0) * r * 0.85).normalized())
					if not tr_.is_free(gp.normalized()):
						continue
				var to_st: Vector3 = (a - gp)
				to_st = (to_st - gp.normalized() * to_st.dot(gp.normalized())).normalized()
				p.place_on_sphere(gp, to_st)
				for f: int in 4:
					await tree.physics_frame
				await tree.process_frame
				if p.global_position.distance_to(gp) > 0.7:
					continue
				tried += 1
				var is_mine: bool = so.near_bench() if st.has("bench") else (ia.nearest(p.global_position).get("node") == st["node"])
				var prm: String = str(p.prompt).strip_edges()
				if is_mine:
					mine += 1
				elif prm != "":
					other.append(prm.left(28))
				else:
					none += 1
		var obs_txt: String = "-"
		if so.crews and so.crews.crew:
			var crew: SphereCrew = so.crews.crew
			var d0: Vector3 = a.normalized()
			var near: Array = crew.swarm.obstacles_near(d0, 1.5)
			var bd: float = INF
			for ob: Array in near:
				bd = minf(bd, d0.angle_to(ob[0]) * crew.surface.radius - float(ob[1]))
			obs_txt = "robots' obstacle map: anchor inside %s, %d circles within 1.5 m, nearest edge %.2f m" % [str(crew._inside_building(d0, 0.0)), near.size(), bd]
		print("%s   %s %s" % [TAG, str(st["name"]), obs_txt])
		var fl: Vector2i = _flood_at(flood, a, minf(r, 3.0))
		var joined: bool = fl.y > 0
		var line: String = "%s %s at pad-local (%.1f, %.1f) r %.1f: reach '%s'; E taken by it %d/%d (other %s, none %d); walk-grid cells in E disc %d, joined to the rocket %d -> %s; own prompt '%s'" % [TAG,
			str(st["name"]), lp.x, lp.z, r, why, mine, tried, str(other), none, fl.x, fl.y, "joined" if joined else "CUT OFF", str(st["what"]).left(60)]
		print(line)
		if why != "" and not st.has("landmark") and not str(st["name"]).contains("RocketSpot"):  # the rocket's E anchor is the parked ship itself: solid by design
			_fault("%s: %s at (%.1f, %.1f) not reachable ('%s')" % [when, st["name"], lp.x, lp.z, why])
		if not joined:
			_fault("%s: %s at (%.1f, %.1f): no free walk-grid cell in its E disc joined to the rocket's E point (%d free there)" % [when, st["name"], lp.x, lp.z, fl.x])
		var off: bool = st.has("landmark") and st["node"] is Node3D and not (st["node"] as Node3D).visible
		if off:
			print("%s note %s: its E spot is off here (HubPurpose shows it only at an unwoken far base)" % [TAG, st["name"]])
		if tried > 0 and mine == 0 and not st.has("bin") and str(st["what"]) != "" and not off:
			_fault("%s: %s at (%.1f, %.1f): from %d spots round it its E is never the one offered (other %s)" % [when, st["name"], lp.x, lp.z, tried, str(other)])
		elif tried > 0 and mine * 2 < tried and not st.has("bin") and not off:
			print("%s note %s: its E is offered from only %d of %d spots round it" % [TAG, st["name"], mine, tried])
	_machine_map()
	_solids_report(when)
	var rs: Node3D = so.sites.rocket_spot
	print("%s rocket: spot %s visible %s at pad-local %s; parked ship %s; flood start %s, %d cells joined of %d free" % [TAG, str(rs != null), str(rs.visible if rs else false),
		str(_local(rs.global_position)) if rs else "-", str(w.get_node_or_null("HubHop/ParkedShip") != null), str(flood.get("start_local", "-")), int(flood.get("joined_n", 0)), int(flood.get("free_n", 0))])
	# Put Lumi back by the rocket (when it stands here: at home before the shuttle the spot is
	# hidden and parked far off the yard, so he goes to the pad's middle instead; robots only have
	# bodies, and so steering, near Lumi).
	var back: Vector3 = rs.global_position if rs and rs.visible else so.sites.sm.pad_xf(site) * Vector3(0, 0, 6.5)
	if true:
		var g: Vector3 = so.globe.terrain.ground(back.normalized())
		p.place_on_sphere(g, -SphereGrid.frame(g.normalized()).z)
		for f: int in 4:
			await tree.physics_frame


## The walk grid round the pad, flooded from the free cell nearest the rocket's E point.
func _flood(tr_: TargetReach) -> Dictionary:
	var sm: SiteManager = so.sites.sm
	var xf: Transform3D = sm.pad_xf(site)
	var n: int = int(GRID_R / STEP)
	var free: Dictionary = {}
	for ix: int in range(-n, n + 1):
		for iz: int in range(-n, n + 1):
			if ix * ix + iz * iz > n * n:
				continue
			var wp: Vector3 = xf * Vector3(ix * STEP, 0, iz * STEP)
			if tr_.is_free(wp.normalized()):
				free[Vector2i(ix, iz)] = true
	var rs: Node3D = so.sites.rocket_spot
	var start_w: Vector3 = rs.global_position if rs else xf.origin
	var sl: Vector3 = xf.affine_inverse() * start_w
	var best: Vector2i = Vector2i(9999, 9999)
	var bd: float = INF
	for c: Vector2i in free:
		var dd: float = Vector2(c.x * STEP - sl.x, c.y * STEP - sl.z).length()
		if dd < bd:
			bd = dd
			best = c
	var joined: Dictionary = {}
	if bd < INF:
		var stack: Array[Vector2i] = [best]
		joined[best] = true
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = c + o
				if free.has(q) and not joined.has(q):
					joined[q] = true
					stack.append(q)
	return {"free": free, "joined": joined, "xf": xf, "start_local": Vector2(best.x * STEP, best.y * STEP), "joined_n": joined.size(), "free_n": free.size()}


## (free cells within r of a, of those joined to the start).
func _flood_at(fl: Dictionary, a: Vector3, r: float) -> Vector2i:
	var l: Vector3 = (fl["xf"] as Transform3D).affine_inverse() * a
	var nf: int = 0
	var nj: int = 0
	var k: int = int(ceil(r / STEP))
	var cx: int = roundi(l.x / STEP)
	var cz: int = roundi(l.z / STEP)
	for ix: int in range(cx - k, cx + k + 1):
		for iz: int in range(cz - k, cz + k + 1):
			if Vector2(ix * STEP - l.x, iz * STEP - l.z).length() > r:
				continue
			var c := Vector2i(ix, iz)
			if (fl["free"] as Dictionary).has(c):
				nf += 1
				if (fl["joined"] as Dictionary).has(c):
					nj += 1
	return Vector2i(nf, nj)


# --- The robots' lane -------------------------------------------------------------------------------

func _spawn_lane(i: int) -> void:
	var crew: SphereCrew = so.crews.crew
	var hub: int = int(so.sites.sm.sites[i]["cell"]) if i != 0 else crew.hub_cell
	var at: Vector3 = so.sites.sm.pad_xf(i).origin
	var bay: BotBay = BotBay.of(w, str(i)) if i != 0 else BotBay.of(w)
	if bay:
		at = bay.build_point()
	for t: String in ["scoopie", "haulbug"]:
		var u: Dictionary = crew.spawn(t, 0, crew.grid.cell_at(crew.surface.up_at(at)), hub)
		made.append(u)
	print("%s lane: spawned %s for hub cell %d at pad-local %s (SIMULATED: SphereCrew.spawn, no bay order)" % [TAG, ", ".join(made.map(func(u: Dictionary) -> String: return "%s %s" % [u["type"], u["name"]])), hub, str(_local(at))])


func _lane(secs: float) -> void:
	var crew: SphereCrew = so.crews.crew
	var hub: int = int(so.sites.sm.sites[site]["cell"]) if site != 0 else crew.hub_cell
	if made.is_empty():
		for u: Dictionary in crew.units:
			if int(u["hub"]) == hub and str(u["type"]) in ["scoopie", "haulbug"]:
				made.append(u)
		var has_s: bool = made.any(func(u: Dictionary) -> bool: return str(u["type"]) == "scoopie")
		var has_h: bool = made.any(func(u: Dictionary) -> bool: return str(u["type"]) == "haulbug")
		if not (has_s and has_h):
			made.clear()
			_spawn_lane(site)
	var e_pts: Array = []
	for st: Dictionary in _stations():
		if not st.has("landmark"):
			e_pts.append([str(st["name"]), st["pos"]])
	var dep_d: float = -1.0
	var fy: FarYard = FarYard.of(w)
	var dep: Node3D = fy.depot(site) if site != 0 and fy else (w.get("depot") as Node3D)
	if dep:
		dep_d = crew.surface.ground(crew.drop_dir(hub)).distance_to(dep.global_position)
	# The yard machines' solids (boxes), for a check by geometry that does not trust the robots' map.
	var boxes: Array = []
	var mroot: Array = []
	if site != 0 and fy:
		for id: String in FarYard.ORDER:
			var m: Node3D = fy._models.get("%d:%s" % [site, id]) as Node3D
			if m and FarYard.is_built(site, id):
				mroot.append([id, m])
	for sb: Array in _yard_solids():
		var dup: bool = false
		for e0: Array in mroot:
			if (e0[1] as Node).is_ancestor_of(sb[1]):
				dup = true
		if not dup:
			mroot.append([sb[0], sb[1]])
	var hulls: Array = []
	for e2: Array in mroot:
		for cs: Node in (e2[1] as Node3D).find_children("*", "CollisionShape3D", true, false):
			var c3: CollisionShape3D = cs
			if c3.shape is BoxShape3D and not c3.disabled:
				boxes.append([e2[0], c3])
			elif c3.shape is ConcavePolygonShape3D and not c3.disabled:
				hulls.append([e2[0], c3])
	var in_machine: Dictionary = {}
	var worked: Dictionary = {}
	var cashed: Array = [0.0, 0]
	var on_cell: Callable = func(c: int) -> void:
		if crew.nearest_hub(crew.grid.centers[c]) == hub:
			worked[c] = true
	var on_cash: Callable = func(v: float) -> void:
		cashed[0] += v
		cashed[1] += 1
	crew.cell_worked.connect(on_cell)
	crew.bale_cashed.connect(on_cash)
	var ts: float = float(args.get("time-scale", "1"))
	var last: Dictionary = {}
	var dist: Dictionary = {}
	var parked: Dictionary = {}
	var parked_faults: Dictionary = {}
	var inside: int = 0
	var looks: int = 0
	var t: float = 0.0
	var modes: Dictionary = {}
	while t < secs:
		await _game_wait(2.0)
		t += 2.0
		looks += 1
		for u: Dictionary in made:
			var nm: String = str(u["name"])
			var g: Vector3 = crew.surface.ground(crew.unit_dir(u))
			if last.has(nm):
				dist[nm] = float(dist.get(nm, 0.0)) + g.distance_to(last[nm])
			last[nm] = g
			modes["%s:%s" % [nm, str(u["mode"])]] = int(modes.get("%s:%s" % [nm, str(u["mode"])], 0)) + 1
			var lp: Vector3 = _local(g)
			if absf(lp.x) < 14.0 and absf(lp.z) < 14.0 and crew._inside_building(crew.unit_dir(u), 0.0):
				inside += 1
				print("%s lane: %s %s inside something at pad-local (%.1f, %.1f) mode %s" % [TAG, u["type"], nm, lp.x, lp.z, u["mode"]])
			for bx: Array in boxes:
				var c3: CollisionShape3D = bx[1]
				var lb: Vector3 = c3.global_transform.affine_inverse() * (g + g.normalized() * 0.3)
				var hs: Vector3 = (c3.shape as BoxShape3D).size * 0.5
				if absf(lb.x) < hs.x and absf(lb.z) < hs.z:
					var kk: String = "%s in %s" % [nm, bx[0]]
					in_machine[kk] = int(in_machine.get(kk, 0)) + 1
					if int(in_machine[kk]) <= 3:
						print("%s lane t %.0f: %s %s inside the %s's solid (box-local %.2f, %.2f of half %.2f, %.2f), mode %s, robots' map says inside %s" % [TAG, t, u["type"], nm, bx[0], lb.x, lb.z, hs.x, hs.z, u["mode"], str(crew._inside_building(crew.unit_dir(u), 0.0))])
			for hl: Array in hulls:
				var hh: float = _hull_over(hl[1], g)
				if hh >= 0.0 and hh < 1.2:
					var kh: String = "%s in %s" % [nm, hl[0]]
					in_machine[kh] = int(in_machine.get(kh, 0)) + 1
					if int(in_machine[kh]) <= 3:
						print("%s lane t %.0f: %s %s under/inside the %s hull (its lowest surface %.2f m over the robot's spot) at pad-local (%.1f, %.1f), mode %s" % [TAG, t, u["type"], nm, hl[0], hh, lp.x, lp.z, u["mode"]])
			for e: Array in e_pts:
				var key: String = nm + "@" + str(e[0])
				if g.distance_to(e[1]) < 1.5 and int(parked.get(key + "#n", 0)) < 12:
					parked[key + "#n"] = int(parked.get(key + "#n", 0)) + 1
					print("%s lane t %.0f: %s %s %.2f m from %s's E point, pad-local (%.2f, %.2f), mode %s, inside-building %s, bale %s" % [TAG, t, u["type"], nm, g.distance_to(e[1]), e[0], lp.x, lp.z, u["mode"], str(crew._inside_building(crew.unit_dir(u), 0.0)), str(u["bale"])])
				if g.distance_to(e[1]) < 0.9:
					parked[key] = int(parked.get(key, 0)) + 1
					if int(parked[key]) == 2 and not parked_faults.has(key):
						parked_faults[key] = true
						print("%s lane: %s %s stands on %s's E point (pad-local %.1f, %.1f), mode %s" % [TAG, u["type"], nm, e[0], lp.x, lp.z, u["mode"]])
				else:
					parked[key] = 0
	crew.cell_worked.disconnect(on_cell)
	crew.bale_cashed.disconnect(on_cash)
	print("%s lane %.0f game s (time scale %s): hexes worked %d, bales cashed %d (%.1f cubes), robots inside a building %d of %d looks, haul drop %.1f m from the bin's depot; %s; modes %s" % [TAG, secs, str(ts),
		worked.size(), int(cashed[1]), float(cashed[0]), inside, looks * made.size(), dep_d,
		", ".join(made.map(func(u: Dictionary) -> String: return "%s %s %.0f m now %s at %s" % [u["type"], u["name"], float(dist.get(str(u["name"]), 0.0)), u["mode"], str(_local(crew.surface.ground(crew.unit_dir(u))))])), JSON.stringify(modes)])
	print("%s lane: inside a yard machine's solid by geometry: %s (machines %s)" % [TAG, JSON.stringify(in_machine), str(mroot.map(func(e3: Array) -> String: return str(e3[0])))])
	for kk: String in in_machine:
		if kk.contains("BinBody") or kk.contains("/Depot/"):  # the drop itself: haulers unload into the bin
			print("%s note: lane: %s's solid in %d looks (the bin / depot is where haulers unload; not counted)" % [TAG, kk, int(in_machine[kk])])
			continue
		_fault("lane: %s's solid in %d looks" % [kk, int(in_machine[kk])])
	if worked.is_empty():
		_fault("lane: no hex worked in %.0f game s" % secs)
	if int(cashed[1]) == 0:
		_fault("lane: no bale cashed in %.0f game s" % secs)
	if inside > 0:
		_fault("lane: a robot inside a building in %d looks" % inside)
	for k: String in parked_faults:
		_fault("lane: %s parked on an E point (two looks running)" % k)
	if dep_d > 6.0:
		_fault("lane: haulers unload %.1f m from this base's depot" % dep_d)


# --- Fingerprint (reloaded) -------------------------------------------------------------------------

func _snap() -> Dictionary:
	var sm: SiteManager = so.sites.sm
	var crew: SphereCrew = so.crews.crew if so.crews else null
	var robots: Array = []
	if crew:
		var hub: int = int(sm.sites[site]["cell"]) if site != 0 else crew.hub_cell
		for u: Dictionary in crew.units:
			if int(u["hub"]) == hub:
				robots.append("%s:%s:t%d" % [u["type"], u["name"], int(u["tier"])])
	robots.sort()
	var p: Patch = w.get("patch") as Patch if w else null
	return {"woken": HubPlan.woken(site) if site != 0 else true, "level": sm.levels[site], "yard": _yard_txt(site), "robots": robots,
		"rocket_built": Hub.rocket_built(), "rocket_site": so.sites.rocket_site(),
		"cubes": snappedf(GameState.get_currency("cubes").to_float(), 0.01), "parts": snappedf(GameState.get_currency("parts").to_float(), 0.01),
		"lumi_local": str(_local(p.global_position).snappedf(0.5)) if p else "-", "bases": HubPlan.restored_main(sm.planet_id)}


func _reloaded(first: Dictionary) -> void:
	var f := FileAccess.open("user://chk_%d.json" % site, FileAccess.READ)
	if f == null:
		_fault("reloaded: no user://chk_%d.json (run --chk-save first)" % site)
		return
	var saved: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var now: Dictionary = _snap()
	var play: Dictionary = first.get("_play", {})
	first.erase("_play")
	print("%s saved          %s" % [TAG, JSON.stringify(saved)])
	print("%s loader (crew)  %s" % [TAG, JSON.stringify(first)])
	print("%s first playable %s" % [TAG, JSON.stringify(play)])
	print("%s built-up       %s" % [TAG, JSON.stringify(now)])
	for k: String in ["woken", "level", "yard", "robots", "rocket_built", "rocket_site", "bases"]:
		if first.has(k) and _n(first[k]) != _n(saved.get(k)):
			print("%s note: under the loader %s = %s, saved %s" % [TAG, k, str(first[k]), str(saved.get(k))])
		if play.has(k) and _n(play[k]) != _n(saved.get(k)):
			_fault("reloaded: first playable frame %s = %s, saved %s" % [k, str(play[k]), str(saved.get(k))])
		if _n(now[k]) != _n(saved.get(k)):
			_fault("reloaded: after the build %s = %s, saved %s" % [k, str(now[k]), str(saved.get(k))])
	for k: String in ["cubes", "parts"]:
		for pair: Array in [["under the loader", first], ["first playable frame", play]]:
			var d: Dictionary = pair[1]
			if d.has(k):
				print("%s %s %s %.2f (saved %.2f, %+.2f)" % [TAG, pair[0], k, float(d[k]), float(saved[k]), float(d[k]) - float(saved[k])])
				if absf(float(d[k]) - float(saved[k])) > 0.5:
					_fault("reloaded: %s %s %.2f, saved %.2f (%+.2f)" % [pair[0], k, float(d[k]), float(saved[k]), float(d[k]) - float(saved[k])])
	if str(now["lumi_local"]) != str(saved["lumi_local"]):
		print("%s note: Lumi at %s after the load, %s at the save" % [TAG, now["lumi_local"], saved["lumi_local"]])
	print("%s woken hub prompt now '%s' (a woken base offers none by design)" % [TAG, so.sites.purpose.landmark_prompt()])
	_money()
	await _trace("after Continue")
	if args.has("chk-cross"):
		await _cross_tests()
	await _lane(float(args.get("chk-lane", "120")))
	var again: Dictionary = _snap()
	if _n(again["robots"]) != _n(saved["robots"]):
		_fault("reloaded: robots after the lane %s, saved %s" % [str(again["robots"]), str(saved["robots"])])


## Saved JSON turns ints into floats: compare numbers as numbers.
func _n(v: Variant) -> String:
	if v is float or v is int:
		return str(snappedf(float(v), 0.01))
	return str(v)


## Visible full-screen UI that would eat E (names of visible CanvasLayer children that are Controls covering most of the view).
func _open_screens() -> Array:
	var out: Array = []
	var stack: Array[Node] = [tree.root]
	var view: Rect2 = tree.root.get_visible_rect()
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasLayer and not (n as CanvasLayer).visible:
			continue
		if n is Node3D:
			continue
		if n is Control:
			var c: Control = n
			if not c.is_visible_in_tree():
				continue
			if c.mouse_filter == Control.MOUSE_FILTER_STOP and c.get_global_rect().size.x > view.size.x * 0.6 and c.get_global_rect().size.y > view.size.y * 0.6:
				out.append(str(c.get_path()).right(60))
				continue
		for ch: Node in n.get_children():
			stack.append(ch)
	return out


## Lumi's input after the wake's E: every change of PlayerInput.enabled for `secs` real s, with
## what was up when it went off (not awaited by the caller: it runs beside the live steps).
func _watch_input(secs: float) -> void:
	var pl: Patch = w.get("patch") as Patch
	var t0: int = Time.get_ticks_msec()
	var last: Variant = null
	while (Time.get_ticks_msec() - t0) / 1000.0 < secs:
		var inp: Variant = pl.get("input")
		var en: bool = bool(inp.get("enabled")) if inp else true
		if last == null or bool(last) != en:
			var tbc: Node = tree.root.find_child("ToBeContinued", true, false)
			print("%s input watch %.2f s after the wake's E: enabled %s; modal %s, screen %s, overlay %s, paused %s, flying %s, tbc %s, cam input %s" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0, str(en),
				str(so.any_modal_open()), str(so.any_screen_open()) if so.has_method("any_screen_open") else "?", str(so.overlay_open()), str(tree.paused), str(so.sites.hop.flying),
				str(tbc.get("visible")) if tbc else "-", str(so.cam.input_enabled)])
			last = en
		await tree.process_frame


## Far base: is each built yard machine's centre inside this base's robot obstacle map?
func _machine_map() -> void:
	var fy: FarYard = FarYard.of(w)
	if site == 0 or fy == null or not (so.crews and so.crews.crew):
		return
	var crew: SphereCrew = so.crews.crew
	var out: Array = []
	for id: String in FarYard.ORDER:
		var m: Node3D = fy._models.get("%d:%s" % [site, id]) as Node3D
		if m and FarYard.is_built(site, id):
			var inside: bool = crew._inside_building(crew.surface.up_at(m.global_position), 0.0)
			var tr0: TargetReach = TargetReach.for_world(w, true, w.get("patch") as Patch)
			print("%s machine-map:   %s model %s visible %s (in tree %s), parent %s; Lumi's TargetReach at its centre: free %s ('%s')" % [TAG, id, m.name, str(m.visible), str(m.is_visible_in_tree()), m.get_parent().name, str(tr0.is_free(m.global_position.normalized())), tr0.why(m.global_position.normalized())])
			for cs0: Node in m.find_children("*", "CollisionShape3D", true, false):
				var c0: CollisionShape3D = cs0
				var ab0: AABB = SphereObstacles._shape_aabb(c0.shape) if c0.shape else AABB()
				var lc0: Vector3 = _local(c0.global_transform * ab0.get_center())
				print("%s machine-map:   %s shape %s under %s (%s) size %s at pad-local (%.2f, %.2f) disabled %s, visible %s, circles %d, in the map %s" % [TAG, id, c0.shape.get_class() if c0.shape else "-", c0.get_parent().name, c0.get_parent().get_class(), str(ab0.size), lc0.x, lc0.z, str(c0.disabled), str(c0.is_visible_in_tree()),
					SphereObstacles._circles_of(c0.global_transform, ab0, crew.surface).size(), str(_in_map(c0.global_transform * ab0.get_center()))])
			out.append("%s %s" % [id, "in the map" if inside else "NOT in the map"])
			if not inside and id != "bot_bay":
				print("%s machine-map: %s built but not in the robots' obstacle map (scale %s)" % [TAG, id, str(m.scale)])
	print("%s machine-map (faryard%d: %d circles): %s" % [TAG, site, (crew._site_obs.get("faryard%d" % site, []) as Array).size(), ", ".join(out)])


## Sleeping far base: a real E at the landmark before its steps are done must not wake it or charge
## anything; the game answers with the current step as a toast (HubPurpose.use_landmark).
func _poke_asleep(i: int) -> void:
	var hp: HubPurpose = so.sites.purpose
	var lm: Dictionary = hp.landmark(i)
	var p: Patch = w.get("patch") as Patch
	if lm.is_empty():
		_fault("asleep: no landmark at site %d" % i)
		return
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var a: Vector3 = lm["pos"]
	var stood: bool = false
	for r: float in [3.0, 5.0, 7.0, 9.0]:
		for k: int in 12:
			var up: Vector3 = a.normalized()
			var north: Vector3 = -SphereGrid.frame(up).z
			var gp: Vector3 = so.globe.terrain.ground((a + north.rotated(up, TAU * k / 12.0) * r).normalized())
			if tr_.why(gp.normalized()) != "" or not tr_.escapes(gp.normalized()):
				continue
			p.place_on_sphere(gp, (a - gp).normalized())
			for f: int in 6:
				await tree.physics_frame
			await _wait(0.6)
			if (w.get("interactables") as Interactables).nearest(p.global_position).get("node") == hp.get("_spot"):
				stood = true
				print("%s asleep: Lumi at %.1f m from the landmark foot, prompt '%s'" % [TAG, gp.distance_to(a), str(p.prompt).strip_edges()])
				break
		if stood:
			break
	if not stood:
		_fault("asleep: no free spot within reach of the landmark where its E is the nearest")
		return
	var toasts: Array = []
	var on_toast: Callable = func(t: String, k: String) -> void: toasts.append("%s: %s" % [k, t.replace("\n", " / ")])
	EventBus.toast.connect(on_toast)
	var c0: float = GameState.get_currency("cubes").to_float()
	var p0: float = GameState.get_currency("parts").to_float()
	var s0: String = JSON.stringify(hp.steps(i))
	await _press_e()
	await _wait(0.6)
	EventBus.toast.disconnect(on_toast)
	var dc: float = GameState.get_currency("cubes").to_float() - c0
	var dp: float = GameState.get_currency("parts").to_float() - p0
	print("%s asleep: real E at the landmark: woken %s, cubes %+.2f, parts %+.2f, toasts %s, overlay %s, steps changed %s" % [TAG, str(HubPlan.woken(i)), dc, dp, str(toasts), str(so.overlay_open()), str(JSON.stringify(hp.steps(i)) != s0)])
	if HubPlan.woken(i):
		_fault("asleep: E at the landmark woke the base before its steps were done")
	if absf(dc) > 0.01 or absf(dp) > 0.01:
		_fault("asleep: E at the landmark changed the wallet (cubes %+.2f, parts %+.2f)" % [dc, dp])
	if toasts.is_empty():
		_fault("asleep: E at the landmark said nothing (no toast)")


# --- Home, live: the yard built up in play ----------------------------------------------------------

## Home yard solids: [label, StaticBody3D] for every static body within 30 m of the pad that is not
## under the site prefab (its town) and stands tall enough to be a robot obstacle (SphereObstacles'
## own MIN_H rule via _circles_of).
func _yard_solids() -> Array:
	var out: Array = []
	var sm: SiteManager = so.sites.sm
	var pad: Vector3 = sm.pad_xf(site).origin
	var pf: Node = sm.prefab(site)
	var crew: SphereCrew = so.crews.crew if so.crews else null
	if crew == null:
		return out
	for b: Node in w.find_children("*", "StaticBody3D", true, false):
		var sb: StaticBody3D = b
		if not sb.is_inside_tree() or not sb.is_visible_in_tree():
			continue
		if pf and pf.is_ancestor_of(sb):
			continue
		if sb.global_position.distance_to(pad) > 30.0:
			continue
		var tall: bool = false
		for c: Node in sb.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs == null or cs.shape == null or cs.disabled:
				continue
			var ab: AABB = SphereObstacles._shape_aabb(cs.shape)
			if ab.size == Vector3.ZERO or ab.size.length() > 40.0:
				continue
			if not SphereObstacles._circles_of(cs.global_transform, ab, crew.surface).is_empty():
				tall = true
		if tall:
			out.append([_label(sb), sb])
	return out


func _label(n: Node) -> String:
	var a: Node = n
	while a.get_parent() and a.get_parent() != w:
		a = a.get_parent()
	var pn: String = str(n.get_parent().name) if n.get_parent() and n.get_parent() != a else ""
	return "/".join([str(a.name), pn, str(n.name)].filter(func(x: String) -> bool: return x != "")) if a != n else str(n.name)


## Is world point p inside any circle of the robots' obstacle map (every site key, not only the near swarm)?
func _in_map(p: Vector3) -> bool:
	var crew: SphereCrew = so.crews.crew
	var d: Vector3 = crew.surface.up_at(p)
	for k: Variant in crew._site_obs:
		for ob: Array in crew._site_obs[k]:
			if d.angle_to(ob[0]) * crew.surface.radius < float(ob[1]):
				return true
	return false


## Per home yard solid: how many of its own circles (as SphereObstacles would make them) have their
## centre inside the robots' map. Tall solids with none covered are faults.
func _solids_report(when: String) -> Dictionary:
	var crew: SphereCrew = so.crews.crew
	var res: Dictionary = {}
	var lines: Array = []
	for e: Array in _yard_solids():
		var sb: StaticBody3D = e[1]
		var n: int = 0
		var cov: int = 0
		for c: Node in sb.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs == null or cs.shape == null or cs.disabled:
				continue
			var ab: AABB = SphereObstacles._shape_aabb(cs.shape)
			if ab.size == Vector3.ZERO or ab.size.length() > 40.0:
				continue
			for ob: Array in SphereObstacles._circles_of(cs.global_transform, ab, crew.surface):
				n += 1
				if _in_map(crew.surface.ground(ob[0])):
					cov += 1
		var lp: Vector3 = _local(sb.global_position)
		var cell: int = crew.grid.cell_at(crew.surface.up_at(sb.global_position))
		res[str(e[0])] = [cov, n]
		lines.append("%s (%.1f, %.1f) %d/%d, route cell blocked %s" % [e[0], lp.x, lp.z, cov, n, str(crew.blocked.has(cell))])
	print("%s yard solids %s, circle centres in the robots' map: %s; map keys %s" % [TAG, when, "; ".join(lines), str(crew._site_obs.keys())])
	return res


## Home live: the opening's builds, one at a time, with the game's own calls, while a Scoopie and a
## Haul Bug work the yard. After each build: is a robot inside the new solid, and is the new solid in
## the robots' map 2 s (real) after it went up?
func _home_live() -> void:
	var hub: Hub = w.get("hub") as Hub
	_money()
	_spawn_lane(0)
	var camp: Node = null
	for n: Node in w.find_children("*", "", true, false):
		if n is Camp:
			camp = n
			break
	print("%s home live: bench ok %s, hub level %d, camp %s" % [TAG, str(Camp.bench_ok()), hub.level if hub else -1, str(camp != null)])
	if not Camp.bench_ok() and camp:
		camp.call("repair_bench")  # the game's own repair (the opening's bench moment)
		for k: int in 40:
			await _wait(0.25)
			if Camp.bench_ok() and not bool(camp.get("repairing")):
				break
		print("%s home live: bench repaired %s" % [TAG, str(Camp.bench_ok())])
	# SIMULATED: the two story flags that gate builds (the first seed's sprout, the shuttle's plans)
	GameState.flags["first_sprout"] = true
	GameState.flags["shuttle_plans"] = true
	# Not tried: composter (not listed while AutoGrow is on, by design) and shuttle (on Verdance the
	# first rocket is built on Garden Row's pad: HubBuilds.listed hides it here, by design).
	var order: Array = ["signal_tower", "shack", "generator", "lamps", "LEVEL2", "radio", "locker", "camera_bot", "nursery", "bot_bay"]
	var crew: SphereCrew = so.crews.crew
	for id: String in order:
		_money()
		if id == "LEVEL2":
			while hub and hub.level < 2:
				if not hub.upgrade():
					_fault("home live: Hub.upgrade() refused at level %d" % hub.level)
					break
			print("%s home live: hub level %d" % [TAG, hub.level])
			await _wait(1.0)
			continue
		var before: Dictionary = {}
		for e: Array in _yard_solids():
			before[(e[1] as Node).get_instance_id()] = true
		var why: String = str(HubBuilds.entry(w, id).get("reason", "?")) if HubBuilds.listed(w, id) else "not listed"
		if id == "bot_bay":  # gated on one clean hex at home: let the lane's Scoopie clean it
			var t0: int = Time.get_ticks_msec()
			while why != "" and Time.get_ticks_msec() - t0 < 240000:
				await _wait(2.0)
				why = str(HubBuilds.entry(w, id).get("reason", "?")) if HubBuilds.listed(w, id) else "not listed"
			print("%s home live: bot_bay ready after %.0f real s ('%s')" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0, why])
		var ok: bool = HubBuilds.build(w, id)  # the workbench Hub tab button's own call
		print("%s home live: build %s -> %s (reason before '%s')" % [TAG, id, str(ok), why])
		if not ok:
			_fault("home live: HubBuilds.build(%s) refused ('%s')" % [id, why])
			continue
		await _wait(2.0)
		for f: int in 4:
			await tree.physics_frame
		var news: Array = []
		for e: Array in _yard_solids():
			if not before.has((e[1] as Node).get_instance_id()):
				news.append(e)
		for e: Array in news:
			var sb: StaticBody3D = e[1]
			var n: int = 0
			var cov: int = 0
			var robots_in: Array = []
			for c: Node in sb.get_children():
				var cs: CollisionShape3D = c as CollisionShape3D
				if cs == null or cs.shape == null or cs.disabled:
					continue
				var ab: AABB = SphereObstacles._shape_aabb(cs.shape)
				if ab.size == Vector3.ZERO or ab.size.length() > 40.0:
					continue
				for ob: Array in SphereObstacles._circles_of(cs.global_transform, ab, crew.surface):
					n += 1
					if _in_map(crew.surface.ground(ob[0])):
						cov += 1
				for u: Dictionary in made:
					var g: Vector3 = crew.surface.ground(crew.unit_dir(u))
					var lb: Vector3 = cs.global_transform.affine_inverse() * (g + g.normalized() * 0.3)
					var hs: Vector3 = ab.size * 0.5
					var cc: Vector3 = ab.get_center()
					if absf(lb.x - cc.x) < hs.x and absf(lb.z - cc.z) < hs.z:
						robots_in.append(str(u["name"]))
			var lp: Vector3 = _local(sb.global_position)
			print("%s home live:   new solid %s at pad-local (%.1f, %.1f): %d/%d circle centres in the robots' map; robots inside it now %s" % [TAG, e[0], lp.x, lp.z, cov, n, str(robots_in)])
			if n > 0 and cov == 0:
				_fault("home live: %s (built %s) is not in the robots' obstacle map (0/%d circles)" % [e[0], id, n])
			if not robots_in.is_empty():
				_fault("home live: robot %s inside %s right after it was built" % [str(robots_in), e[0]])
		if news.is_empty():
			print("%s home live:   no new tall solid near the yard after %s" % [TAG, id])
	print("%s home live: yard now %s; hub level %d" % [TAG, _yard_txt(0), hub.level if hub else -1])
	await _settle()


## Forced crossings (home): a loaded Haul Bug is put 5 m beyond a yard solid on the line from the
## depot drop point through the solid's centre (SIMULATED teleport, mode to_depot kept), so its way
## home runs straight through the solid. Every physics frame for 10 game s: is its centre inside the
## solid's box (geometry), how deep (0 = edge, 1 = centre), and did it reach the drop? The bench (in
## the robots' map, site0) is the control.
func _cross_tests() -> void:
	var crew: SphereCrew = so.crews.crew
	var hub: int = int(so.sites.sm.sites[site]["cell"]) if site != 0 else crew.hub_cell
	var drop: Vector3 = crew.surface.ground(crew.drop_dir(hub))
	if made.is_empty():  # this hub's own robots first (a reload brings them back), else SIMULATED new ones
		for u: Dictionary in crew.units:
			if int(u["hub"]) == hub and str(u["type"]) in ["scoopie", "haulbug"]:
				made.append(u)
		if not made.any(func(u: Dictionary) -> bool: return str(u["type"]) == "haulbug"):
			made.clear()
			_spawn_lane(site)
	var hb: Dictionary = {}
	for u: Dictionary in made:
		if str(u["type"]) == "haulbug":
			hb = u
	if hb.is_empty():
		_fault("cross: no Haul Bug")
		return
	var targets: Array = []  # [label, [CollisionShape3D...], centre]
	for e: Array in _yard_solids():
		var sb: StaticBody3D = e[1]
		if str(e[0]).contains("BinBody") or str(e[0]).contains("Depot"):
			continue  # the drop itself
		var shapes: Array = []
		var ctr := Vector3.ZERO
		for c: Node in sb.get_children():
			if c is CollisionShape3D and not (c as CollisionShape3D).disabled and (c as CollisionShape3D).shape:
				shapes.append(c)
				ctr += (c as CollisionShape3D).global_transform * SphereObstacles._shape_aabb((c as CollisionShape3D).shape).get_center()
		if not shapes.is_empty():
			targets.append([str(e[0]), shapes, ctr / shapes.size()])
	# control: the Workbench's own solids (in site0's prefab, so in the map)
	var bp: Vector3 = so.bench_position()
	var bshapes: Array = []
	for b: Node in w.find_children("*", "StaticBody3D", true, false):
		for c: Node in b.get_children():
			if c is CollisionShape3D and not (c as CollisionShape3D).disabled and (c as CollisionShape3D).shape:
				var gc: Vector3 = (c as CollisionShape3D).global_transform * SphereObstacles._shape_aabb((c as CollisionShape3D).shape).get_center()
				var ab: AABB = SphereObstacles._shape_aabb((c as CollisionShape3D).shape)
				if gc.distance_to(bp) < 1.5 and ab.size.length() < 6.0:
					bshapes.append(c)
	if not bshapes.is_empty() and site == 0:
		targets.append(["CONTROL Workbench (site0 map)", bshapes, bp])
	for tg: Array in targets:
		var ctr: Vector3 = tg[2]
		var up: Vector3 = ctr.normalized()
		var away: Vector3 = ctr - drop
		away = (away - up * away.dot(up)).normalized()
		var start: Vector3 = so.globe.terrain.ground((ctr + away * 5.0).normalized())
		# wait for the Haul Bug to carry a bale home
		var waited: float = 0.0
		while str(hb["mode"]) != "to_depot" and waited < 120.0:
			await _game_wait(0.5)
			waited += 0.5
		if str(hb["mode"]) != "to_depot":
			print("%s cross %s: the Haul Bug never went to_depot (mode %s)" % [TAG, tg[0], hb["mode"]])
			continue
		var bot: SphereBot = hb["bot"] as SphereBot
		var d0: Vector3 = crew.surface.up_at(start)
		if bot:
			bot.dir = d0
		else:
			print("%s cross %s: the Haul Bug has no body (Lumi %.0f m off): steering is off for it" % [TAG, tg[0], (w.get("patch") as Node3D).global_position.distance_to(start)])
		(hb["rec"] as Dictionary)["dir"] = d0
		var deep: float = 0.0
		var frames_in: int = 0
		var t: float = 0.0
		var reached: bool = false
		var t_end: float = 10.0
		var tt0: int = Time.get_ticks_msec()
		var gt: float = 0.0
		var ts: float = Engine.time_scale
		var track: Array = []
		var low_hit: float = INF
		var next_s: float = 0.0
		while gt < t_end:
			await tree.physics_frame
			gt += 1.0 / Engine.physics_ticks_per_second * ts
			var g: Vector3 = crew.surface.ground(crew.unit_dir(hb))
			if gt >= next_s:
				next_s += 0.5
				var lg: Vector3 = _local(g)
				var gl: String = "-"
				if bot and bot.has_goal():
					var lgo: Vector3 = _local(crew.surface.ground(bot.goal))
					gl = "%.1f,%.1f" % [lgo.x, lgo.z]
				track.append("(%.1f,%.1f g%s %s)" % [lg.x, lg.z, gl, "s" if bot and bot.avoid_static else "-"])
			for c3: CollisionShape3D in tg[1]:
				if c3.shape is ConcavePolygonShape3D:  # a mesh hull (the parked ship): its AABB is no test; a ray down onto the robot's spot
					var hh: float = _hull_over(c3, g)
					if hh >= 0.0 and hh < 1.2:
						frames_in += 1
						low_hit = minf(low_hit, hh)
					continue
				var ab: AABB = SphereObstacles._shape_aabb(c3.shape)
				var lb: Vector3 = c3.global_transform.affine_inverse() * (g + g.normalized() * 0.3)
				var cc: Vector3 = ab.get_center()
				var hs: Vector3 = ab.size * 0.5
				var fx: float = 1.0 - absf(lb.x - cc.x) / hs.x
				var fz: float = 1.0 - absf(lb.z - cc.z) / hs.z
				if fx > 0.0 and fz > 0.0:
					frames_in += 1
					deep = maxf(deep, minf(fx, fz))
			if g.distance_to(drop) < 2.0 or str(hb["mode"]) != "to_depot":
				reached = true
				break
		var lc: Vector3 = _local(ctr)
		var ls: Vector3 = _local(start)
		print("%s cross %s: centre pad-local (%.1f, %.1f), Haul Bug put at (%.1f, %.1f) heading home: %d physics frames inside its solid, deepest %.2f (0 edge .. 1 centre), home/handed in %s after %.1f game s; robots' map covers its centre %s" % [TAG, tg[0], lc.x, lc.z, ls.x, ls.z, frames_in, deep, str(reached), gt, str(_in_map(ctr))])
		if low_hit < INF:
			print("%s cross %s: mesh hull: lowest hull surface over the robot's spot %.2f m above the ground (frames counted when under 1.2 m: the robot's own height)" % [TAG, tg[0], low_hit])
		print("%s cross %s track: %s" % [TAG, tg[0], " ".join(track)])
		if frames_in > 0 and not str(tg[0]).begins_with("CONTROL"):
			_fault("cross: a Haul Bug drove through %s (%d frames inside, deepest %.2f)" % [tg[0], frames_in, deep])
		await _game_wait(1.0)


## Height (m above the ground at g) of the lowest surface of `cs`'s body hit by a ray from 12 m
## above g down to 2 cm above it, or -1 when the ray meets nothing of that body.
func _hull_over(cs: CollisionShape3D, g: Vector3) -> float:
	var body: CollisionObject3D = cs.get_parent() as CollisionObject3D
	if body == null:
		return -1.0
	var up: Vector3 = g.normalized()
	var space: PhysicsDirectSpaceState3D = (w as Node3D).get_world_3d().direct_space_state
	var from: Vector3 = g + up * 0.02
	var to: Vector3 = g + up * 12.0
	# upward from the ground: the first face met is the hull's lowest surface over this spot
	var q := PhysicsRayQueryParameters3D.create(from, to, body.collision_layer)
	q.hit_back_faces = true
	q.hit_from_inside = true
	var ex: Array[RID] = []
	for k: int in 6:
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return -1.0
		if hit["collider"] == body:
			return (hit["position"] as Vector3).distance_to(g)
		ex.append((hit["collider"] as CollisionObject3D).get_rid())
		q.exclude = ex
	return -1.0
