class_name WalkJourney
extends RefCounted
## [journey] The walk to the second base, played with real input (owner, 8 Dec: "you should walk to
## the second base not fly. That's where you first build the rocket. Of course you can fly to base 1
## after that"). Headless: `godot --headless --path . -- --fresh --orbit --no-intro --walk-journey
## --save-dir=walk_journey` ([walk-journey] lines, exit 1 on a failure):
##  1. The ground: inland yard with the Wend beyond the first blocks;
##     Garden Row's pad on the sea shore; the straight line home -> Garden Row dry.
##  2. The card on "Walk to Garden Row": no rocket stands at home, the workbench does not list one,
##     the beam stands on Garden Row's pad, the card counts the distance down.
##  3. The walk itself with W/A/S/D toward wherever the card's beam stands (re-read every step, so it
##     is the beam that is tested), steering round what is in the way as a player does: how long,
##     how far, every snag (no progress for 3 s) with where it was. A full chest on the way keeps the
##     beam on Garden Row and says it has a bin. Fails if the beam ever points back or the walk
##     can't get there.
##  4. Arrival on foot: the title, hubs_seen 1, the card on Garden Row's wake. The station's chain
##     and its wake by E (WalkTravel._finish_station).
##  5. "Build the rocket": the marked spot on Garden Row's pad (the beam on it once it can be paid),
##     E there builds it, the rocket stands on that pad, the card moves to the next flight, and the
##     rocket's list flies home with a click.
## --walk-journey-shots=/abs/prefix (a rendered run): frames along the way and at the reveal.
## --walk-journey-only=walk: stop after the arrival. --walk-journey-scale=S: Engine.time_scale while
## walking (default 3; 1 for a rendered run). --walk-journey-direct ignores the visible
## lane and steers only at the beam (also useful for a wander off the marked road).
## --walk-journey-boost holds the mapped boost on the open service road and checks ground speed.
## --walk-travel-pad steers with the left stick instead of W/A/S/D.

const TAG: String = "[walk-journey]"

static var _fails: Array[String] = []
static var _live: bool = false


static func run_dev(so: SliceOrbit) -> void:
	if _live:  # a Continue built the world again: the walk running picks it up (WalkTravel._reload)
		WalkTravel._reborn = so
		return
	_live = true
	# Stage the tutorial before the city can queue the opening radio call.
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Camp.stage_bin(so.w)
	var tree: SceneTree = so.w.get_tree()
	await tree.create_timer(DevHooks.get_f("walk-journey", 6.0)).timeout
	var w: Node = so.w
	if bool(w.get("building")):
		await w.built
	await Loader.wait_done()
	if bool(w.get("building")) or w.get("objectives") == null or so.sites == null or so.sites.purpose == null:
		_check(false, "the start city and its objectives finished loading")
		tree.quit(1)
		return
	var tut: Tutorial = w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()
		tut.call("_announce")
	EventBus.toast.connect(func(t: String, _k: String) -> void: WalkTravel._toasts.append(t))
	if DevHooks.has("walk-journey-clip"):
		await _clip(so)
		tree.quit(0)
		return
	_ground(so)
	await _before(so)
	if DevHooks.has("walk-journey-compass"):
		await _compass(so)
		tree.quit(0 if _fails.is_empty() else 1)
		return
	var trip := await walk_there(so)
	if not trip.get("arrived", false):
		print("%s FAIL %s" % [TAG, "; ".join(_fails)])
		tree.quit(1)
		return
	await _strayed(so)
	if not DevHooks.get_s("walk-journey-only", "").contains("walk"):
		var site: int = _site(so)
		await WalkTravel._finish_station(so, site, false)
		await _rocket(so, site)
	for f: String in WalkTravel._fails:
		_fails.append(f)
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	await tree.create_timer(1.0).timeout
	tree.quit(0 if _fails.is_empty() else 1)


static func _site(so: SliceOrbit) -> int:
	var ob: Objectives = so.w.get("objectives") as Objectives
	return ob.plan_site(2)


## 1. The ground of a new game (JourneyGround).
static func _ground(so: SliceOrbit) -> void:
	var g: OrbitPlanet = so.globe
	var grid: SphereGrid = g.grid
	var home: int = int(g.sites[0]["cell"])
	var cfg: Dictionary = JourneyGround.cfg()
	var dry_m: float = float((cfg.get("home", {}) as Dictionary).get("dry_m", 235.0))
	_check(g.shore_v == JourneyGround.VERSION, "a new game has the journey ground (shore %d)" % g.shore_v)
	var near_w: float = INF
	var river: PackedInt32Array = g.bellford.get("carved", PackedInt32Array())
	for c: int in grid.cells_within(grid.centers[home], dry_m + 200.0, home):
		# The river belongs in town. Check the remaining coast separately.
		if g.cells.state[c] == OrbitPlanet.WATER and not river.has(c):
			near_w = minf(near_w, grid.distance_m(c, home))
	_check(near_w >= dry_m, "no lake or ocean at the landing, nearest coast %.0f m" % near_w)
	if g.bellford_v > 0:
		var wend_m: float = INF
		for c: int in river:
			wend_m = minf(wend_m, grid.distance_m(c, home))
		_check(wend_m >= 150.0 and wend_m < dry_m, "Wend crosses the town %.0f m from home" % wend_m)
	var site: int = _site(so)
	var sc: int = int(g.sites[site]["cell"]) if site > 0 and site < g.sites.size() else -1
	_check(sc >= 0, "Garden Row has a site (%d)" % site)
	if sc < 0:
		return
	var shore: Array = (cfg.get("second", {}) as Dictionary).get("shore_m", [175.0, 235.0])
	var sea_m: float = INF
	for c: int in grid.cells_within(grid.centers[sc], float(shore[1]) + 40.0, sc):
		if g.cells.state[c] == OrbitPlanet.WATER:
			sea_m = minf(sea_m, grid.distance_m(c, sc))
	var far: float = grid.distance_m(home, sc)
	_check(sea_m <= float(shore[1]) + 20.0, "Garden Row is on the shore: water %.0f m from its pad (%.0f m from home)" % [sea_m, far])
	_check(JourneyGround.dry_line(g.planet, home, sc), "the straight line from home to Garden Row stays on land")
	print("%s   Garden Row: site %d, %.0f m from home, sea %.0f m from its pad" % [TAG, site, far, sea_m])


## 2. The card before the walk.
static func _before(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var p: Patch = w.get("patch") as Patch
	YardBuilds.state()["bench"] = true
	GameState.flags["map_seen"] = true
	GameState.flags["signal_tower"] = maxi(SignalTower.tier(), 1)  # WREN is on the air long before this step
	WalkBellford.stage_route()  # walk-bellford covers the repair and both banks
	WalkTravel._set_story(ob, "hub_fly_2")
	await WalkTravel._wait(tree, 2.0)
	var def: Dictionary = ob.current()
	_check(str(def.get("id", "")) == "hub_fly_2" and ob.texts(def)[0] == "Walk to Garden Row", "the card says '%s'" % ob.texts(def)[0])
	_check(not os_.rocket_unlocked() and not os_.rocket_spot.visible, "no rocket stands at home before the walk")
	_check(not HubBuilds.listed(w, "shuttle"), "the home workbench does not offer a rocket")
	GameState.flags["shuttle_plans"] = true  # even once the story asks for the rocket, home does not build it
	_check(not HubBuilds.listed(w, "shuttle"), "nor once the story asks for one (it is built at Garden Row)")
	GameState.flags.erase("shuttle_plans")
	var pad: Vector3 = os_.sm.pad_xf(_site(so)).origin
	var wt: Variant = ob.waypoint_target()
	_check(wt is Vector3 and (wt as Vector3).distance_to(pad) < 1.0, "the beam stands on Garden Row's pad (%s)" % str(wt))
	var pr: Array = ob.progress()
	_check(str(pr[1]).ends_with("km") and float(pr[0]) < 0.05, "the card counts the way: '%s' (%.2f)" % [pr[1], float(pr[0])])
	print("%s   the card: '%s' / '%s' / %s" % [TAG, ob.texts(def)[0], ob.texts(def)[1] if ob.texts(def).size() > 1 else "", str(pr)])
	if not DevHooks.has("walk-journey-compass"):
		await _shot(tree, "0_card")


## 3. The walk, W/A/S/D toward the beam. Returns {secs, walked_m, snags}.
static func walk_there(so: SliceOrbit, probe_chest: bool = true) -> Dictionary:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var p: Patch = w.get("patch") as Patch
	var site: int = _site(so)
	var pad: Vector3 = os_.sm.pad_xf(site).origin
	var scale: float = DevHooks.get_f("walk-journey-scale", 1.0 if DevHooks.has("walk-journey-shots") else 3.0)
	var old_scale: float = Engine.time_scale
	Engine.time_scale = scale
	var t0: int = Time.get_ticks_msec()
	var gt: float = 0.0
	var walked: float = 0.0
	var use_boost := DevHooks.has("walk-journey-boost") or (PadOnly.on and DevHooks.has("hurry"))
	var follow_compass := DevHooks.has("walk-journey-compass")
	var compass_steps := 0
	var boosted_s := 0.0
	var boosted_m := 0.0
	var saw_home := false
	_check(not so.globe.has_node("CoastMileposts"), "no repetitive distance boards")
	var last: Vector3 = p.global_position
	var start_m: float = OrbitUp.ground_dist(p.global_position, pad)
	var best: float = start_m
	var still: float = 0.0
	var hopping: float = 0.0
	var hops: int = 0
	var snags: Array[String] = []
	var detours: int = 0
	var same: int = 0
	var last_snag: Vector3 = Vector3.INF
	var anchor: Vector3 = p.global_position
	var side: float = 0.0
	var side_dir: int = 1
	var next_log: float = start_m - 200.0
	var chest_checked: bool = false
	var back: int = 0
	var shots: Array[float] = [0.75, 0.5, 0.25]
	var path: Array[Vector3] = []
	var slow_t: float = 0.0
	var slow_why: Dictionary = {}
	print("%s   walking: %.0f m to Garden Row as the crow flies" % [TAG, start_m])
	while hp_site(os_) != site:
		await WalkOpening._close_cd_prompt()  # a scratched CD on the way asks its question and pauses the game
		if ob.waypoint and ob.waypoint.home_visible():
			saw_home = true
		var dt: float = 3.0 / float(Engine.physics_ticks_per_second) * scale
		gt += dt
		if gt > 1500.0:
			_check(false, "the walk did not get there in 1500 game s (%.0f m left)" % OrbitUp.ground_dist(p.global_position, pad))
			break
		var tgt_v: Variant = ob.waypoint_target()
		if not (tgt_v is Vector3):
			_check(false, "the beam went away on the walk (%.0f m left)" % OrbitUp.ground_dist(p.global_position, pad))
			tgt_v = pad
		var tgt: Vector3 = tgt_v
		var beam: Vector3 = tgt
		var boosting := false
		while not path.is_empty() and _flat(p, path[0] - p.global_position).length() < 0.7:
			path.pop_front()
		# From the east bank the beam stands at the bridge first.
		var bridging := beam.distance_to(pad) > 30.0 and beam.distance_to(Bellford.bank_leg(so.w, pad)) < 30.0
		if not path.is_empty():
			tgt = path[0]
		elif bridging:
			tgt = beam
		elif follow_compass and ob.waypoint:
			# Exercise the turn displayed to players, including the approach to the road.
			tgt = ob.waypoint.walk_heading(p.global_position, beam)
			if not tgt.is_equal_approx(beam):
				compass_steps += 1
			boosting = use_boost and side <= 0.0 and so.globe.terrain.on_service_road(p.global_position)
		elif so.globe.terrain.service_clear_m > 0.0 and not DevHooks.has("walk-journey-direct") and best > 24.0:
			# Aim down the centre of the visible lane, as a player can. At 1.9 km
			# keyboard quantisation alone can drift a whole block off the road.
			var lane: Vector3 = so.globe.terrain.service_normal
			var centre: Vector3 = p.global_position.slide(lane)
			var along: Vector3 = lane.cross(centre).normalized()
			if along.dot(beam - p.global_position) > 0.0:
				tgt = centre + along * 9.0
				boosting = use_boost and side <= 0.0 and so.globe.terrain.on_service_road(p.global_position)
		if beam.distance_to(pad) > 30.0 and not bridging:
			back += 1
			if back == 1:
				_check(false, "the beam left Garden Row on the walk: it stands %.0f m from its pad (situation '%s')" % [tgt.distance_to(pad), ob.situation])
		var d: Vector3 = _flat(p, tgt - p.global_position)
		# A path corner can be nearer than the normal lookahead. Don't
		# steer away from a clear turn because a wall stands beyond it.
		var dir: Vector3 = _steer(p, d.normalized(), minf(d.length(), 1.6), side_dir)
		if side > 0.0 and path.is_empty():
			side -= dt
			dir = _steer(p, dir.rotated(p.global_position.normalized(), PI * 0.5 * side_dir), 1.2, side_dir)
		if use_boost:
			boosting = boosting and dir.is_equal_approx(d.normalized())  # Slow down to steer around obstacles.
			_hold("boost", boosting)
		_keys(p, dir)
		var step_start := p.global_position
		await WalkTravel._frames(tree, 3)
		var stepm: float = _flat(p, p.global_position - last).length()
		if boosting and Input.is_action_pressed("boost") and p.sphere_motor.boost_t > 0.0:
			# Only count motion under input, excluding drift during the staged full-chest stop.
			boosted_s += dt
			boosted_m += _flat(p, p.global_position - step_start).length()
		if stepm < 0.5 * 4.6 * dt:
			slow_t += dt
			slow_why[_what_near(p)] = float(slow_why.get(_what_near(p), 0.0)) + dt
		walked += stepm
		last = p.global_position
		var left: float = OrbitUp.ground_dist(p.global_position, pad)
		if left < best - 0.3:
			best = left
			still = 0.0
			anchor = p.global_position
		else:
			still += dt
		# Trash is solid and can be climbed (PR 223): a person who is stopped by it hops onto it.
		if hopping > 0.0:
			hopping -= dt
			if hopping <= 0.0:
				WalkTravel._send("jump", false)
		elif still > 0.6 and p.can_hop() and not (PadOnly.on and p.has_use_target()) and _solid_trash_ahead(p, dir):
			hopping = 0.4
			hops += 1
			WalkTravel._send("jump", true)
		if still > 3.0:
			# A snag is Lumi held in place (under 1.5 m in those 3 s). Walking round a fence or a mound
			# without getting nearer is a detour, not a snag: the walked/crow-flies check below
			# judges those. (On a busy runner the detours alone took the count past 12.)
			if _flat(p, p.global_position - anchor).length() < 1.5:
				snags.append("%.0f m left" % left)
				# [green] Held in the same spot again: a player hops out (Space / A), as he would over a
				# kerb or out of a gap between street props (CI: 494 snags at one spot by StreetProps).
				same = same + 1 if _flat(p, p.global_position - last_snag).length() < 2.0 else 0
				last_snag = p.global_position
				if PadOnly.on and p.has_use_target():  # A would lift the bale or open the bench instead
					PadOnly.hops_refused += 1
				elif same >= 1:
					print("%s   held at %.0f m left (%d times here): hop, by %s" % [TAG, left, same + 1, _what_near(p)])
					WalkTravel._send("jump", true)
					await WalkTravel._frames(tree, 8)
					WalkTravel._send("jump", false)
			else:
				detours += 1
				same = 0
			anchor = p.global_position
			# As a player does: look at the ground round him and take the way round (a gate, the
			# end of a fence), toward the beam.
			path = _plan_path(so, p, beam)
			if path.is_empty():
				side = 1.0 + 0.4 * mini(snags.size() + detours, 4)
				side_dir = -side_dir
			still = 0.0
			if (snags.size() + detours) % 5 == 0:
				print("%s   snag/detour %d at %.0f m left, by %s" % [TAG, snags.size() + detours, left, _what_near(p)])
		if left < next_log:
			next_log -= 200.0
			var pr: Array = ob.progress()
			print("%s   %.0f m left after %.0f game s; card '%s' %.2f; situation '%s'; speed %.1f of %.1f m/s, fps %d, real %.0f s, walked %.0f m" % [TAG, left, gt, pr[1], float(pr[0]), ob.situation,
				_flat(p, p.velocity).length(), p.sphere_motor.speed if p.sphere_motor else -1.0, Engine.get_frames_per_second(), (Time.get_ticks_msec() - t0) / 1000.0, walked])
		if not shots.is_empty() and left < start_m * shots[0]:
			shots.pop_front()
			await _shot(tree, "1_walk_%d" % int(left))
		if probe_chest and not chest_checked and left < start_m * 0.6:  # the earned walk leaves inventory alone
			chest_checked = true
			await _full_chest(so, pad)
	Engine.time_scale = old_scale
	_release()
	WalkTravel._send("jump", false)
	print("%s   %d hops onto trash in the way" % [TAG, hops])
	_check(saw_home, "a bearing back to the first yard appeared during travel")
	if use_boost:
		var mean_speed := boosted_m / boosted_s if boosted_s > 0.0 else 0.0
		var walk_speed := p.stat("move_speed") * p.sphere_motor.speed_mult
		_check(mean_speed > walk_speed, "boosted %.1f of %.1f travel s, %.0f m at %.2f m/s vs %.2f m/s walking" % [boosted_s, gt, boosted_m, mean_speed, walk_speed])
		_check(not Input.is_action_pressed("boost"), "boost released at the end of the walk")
	var real_s: float = (Time.get_ticks_msec() - t0) / 1000.0
	print("%s   arrived: %.0f game s (%.1f min), walked %.0f m for %.0f m as the crow flies, %d snags %s, %d detours (real %.0f s)" % [TAG, gt, gt / 60.0, walked, start_m, snags.size(), str(snags.slice(0, 12)), detours, real_s])
	var whys: Array = slow_why.keys()
	whys.sort_custom(func(a: String, b: String) -> bool: return float(slow_why[a]) > float(slow_why[b]))
	print("%s   under half speed for %.0f s: %s" % [TAG, slow_t, ", ".join(whys.slice(0, 8).map(func(k: String) -> String: return "%s %.0fs" % [k, float(slow_why[k])]))])
	if follow_compass:
		_check(compass_steps > 0, "followed %d local compass turns instead of steering at the distant pad" % compass_steps)
	_check(snags.size() <= 12, "the walk is smooth: %d snags (no progress for 3 s)" % snags.size())
	_check(walked < start_m * 1.35, "the beam's way is a straight one: walked %.0f m for %.0f m" % [walked, start_m])
	_check(Once.done("walk_half_2") and Once.done("walk_sea_2"), "WREN spoke on the walk: halfway and the sea (once each)")
	if hp_site(os_) != site:
		_check(false, "stalled %.0f m short of Garden Row" % OrbitUp.ground_dist(p.global_position, pad))
		return {"arrived": false, "secs": gt, "walked_m": walked, "snags": snags.size()}
	# The title tween uses game time. Two wall seconds at 4× would let
	# the entire arrival play and disappear before the check.
	await tree.create_timer(2.0).timeout
	var hp: HubPurpose = os_.purpose
	_check(int(GameState.stats.get("hubs_seen", 0)) >= 1 and str(ob.current().get("id", "")) == "hub_wake_2",
		"arrived on foot: hubs_seen %d, the card says '%s'" % [int(GameState.stats.get("hubs_seen", 0)), ob.texts(ob.current())[0]])
	var title := hp.title_node()
	_check(title != null and title.is_visible_in_tree() and title.modulate.a > 0.9 and hp.title_reason != "",
		"the arrival title with why we came ('%s')" % hp.title_reason)
	await _shot(tree, "2_arrival")
	return {"arrived": true, "secs": gt, "walked_m": walked, "snags": snags.size()}


## 4b. [playtest] Out past Garden Row's edge (its systems asleep, its bin out of reach) before any rocket, on
## its wake step: the beam and the card still point at Garden Row, not home (the step fell back to the
## home bench: "Head home: follow the beam to the tall smoke", 1.6 km the wrong way). Then back.
static func _strayed(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var p: Patch = w.get("patch") as Patch
	var site: int = _site(so)
	var pad: Transform3D = so.sites.sm.pad_xf(site)
	var back: Vector3 = p.global_position
	var up: Vector3 = pad.origin.normalized()
	var side: Vector3 = up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var out: Vector3 = (pad.origin + side * (FarYard.NEAR_BIN_M + 70.0)).normalized()
	p.global_position = so.globe.terrain.ground(out) + out * 0.3
	print("%s   stray: Lumi put %.0f m from Garden Row's pad" % [TAG, OrbitUp.ground_dist(p.global_position, pad.origin)])
	for k: int in 240:  # the frame may still be building Garden Row's systems from the arrival
		if so.sites.purpose.site < 0:
			break
		await WalkTravel._wait(tree, 0.25)
	await WalkTravel._wait(tree, 1.0)
	var wt: Variant = ob.waypoint_target()
	var line: String = ob.situation_hint(0.2)
	var return_label := Objectives.dist_text(OrbitUp.ground_dist(p.global_position, pad.origin))
	_check(ob.progress()[1] == return_label, "the return card counts down to Garden Row (%s)" % return_label)
	_check(so.sites.purpose.site < 0, "out past Garden Row's edge: its systems sleep (site %d)" % so.sites.purpose.site)
	_check(wt is Vector3 and (wt as Vector3).distance_to(pad.origin) < 30.0 and not line.contains("Head home"),
		"past Garden Row's edge on '%s': the beam stays on Garden Row (%s m off), the card reads %s" % [ob.texts(ob.current())[0],
			str(int((wt as Vector3).distance_to(pad.origin))) if wt is Vector3 else "no beam", return_label])
	p.global_position = back
	for k: int in 240:
		if so.sites.purpose.site == site:
			break
		await WalkTravel._wait(tree, 0.25)


static func hp_site(os_: OrbitSites) -> int:
	return os_.purpose.site if os_.purpose else -1


static func _full_chest(so: SliceOrbit, pad: Vector3) -> void:
	var w: Node = so.w
	var ob: Objectives = w.get("objectives") as Objectives
	var p: Patch = w.get("patch") as Patch
	_release()
	var was: float = p.compartment.fill
	p.compartment.fill = p.capacity()
	for k: int in 8:
		ob.situation_hint(0.2)
		await WalkTravel._frames(w.get_tree(), 6)
	var wt: Variant = ob.waypoint_target()
	var line: String = ob.situation_hint(0.2)
	_check(wt is Vector3 and (wt as Vector3).distance_to(pad) < 30.0 and not line.contains("Head home"),
		"a full chest on the way: the beam stays on Garden Row, the card says '%s'" % line)
	p.compartment.fill = was


# --- 5. The rocket at Garden Row -------------------------------------------------------------------

static func _rocket(so: SliceOrbit, site: int) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var p: Patch = w.get("patch") as Patch
	for k: int in 20:
		if str(ob.current().get("id", "")) == "shuttle":
			break
		await WalkTravel._wait(tree, 0.5)
	_check(str(ob.current().get("id", "")) == "shuttle" and ob.texts(ob.current())[0] == "Build the rocket", "after the wake the card says '%s'" % ob.texts(ob.current())[0])
	_check(bool(GameState.flags.get("shuttle_plans", false)), "the step asks for the rocket (shuttle_plans)")
	var fy: FarYard = FarYard.of(w)
	var spot: Variant = fy.spot_point(site, FarYard.ROCKET) if fy else null
	_check(spot is Vector3, "Garden Row's pad has the rocket's marked spot")
	if not (spot is Vector3):
		return
	_check(BenchLists._rocket(w).is_empty(), "no flight or Mk II offer before the first hull")
	var cost: Dictionary = YardBuilds.def("shuttle").get("cost", {})
	WalkTravel._set_money(float(cost.get("cubes", 0)) * 0.5, 0.0)
	await WalkTravel._wait(tree, 1.6)
	_check(str(ob.step_target(ob.current()).get("to", "")) == "hex" and not ob.step_price().is_empty(), "short of its price: out to the trash, the price on the card (%s)" % str(ob.step_price()))
	WalkTravel._set_money(float(cost.get("cubes", 0)) + 10.0, float(cost.get("parts", 0)) + 1.0)
	await WalkTravel._wait(tree, 1.6)
	var wt: Variant = ob.waypoint_target()
	_check(wt is Vector3 and (wt as Vector3).distance_to(spot) < 1.0, "with the price: the beam stands on the rocket's spot")
	var pad: Transform3D = os_.sm.pad_xf(site)
	WalkTravel._stand(so, p, spot as Vector3, pad.origin)
	await WalkTravel._frames(tree, 6)
	var ia: Interactables = w.get("interactables") as Interactables
	var seen: String = ia.prompt(p.global_position) if ia else ""
	_check(seen.contains("Build the rocket"), "by the spot the prompt says '%s'" % seen)
	await _shot(tree, "3_rocket_spot")
	await WalkTravel._tap(tree, "interact")
	await WalkTravel._frames(tree, 4)
	_check(Hub.rocket_built() and int(GameState.orbit.get("rocket_site", -1)) == site, "E builds it: the rocket stands on Garden Row's pad (rocket_site %s)" % str(GameState.orbit.get("rocket_site", -1)))
	await WalkTravel._wait(tree, 1.0)
	_check(ob.current().has("_assembly") and ob.waypoint_target() == null and ob.step_price().is_empty() and BenchLists._rocket(w).is_empty(),
		"the paid assembly shows progress without another bill, waypoint or refit")
	await WalkTravel._wait(tree, ShuttleBuild.BUILD_S + 2.0)
	_check(os_.rocket_spot.visible and os_.rocket_spot.global_position.distance_to(pad.origin) < 1.0, "the rocket stands on Garden Row's pad")
	await _shot(tree, "4_rocket_built")
	for k: int in 20:
		if str(ob.current().get("id", "")) != "shuttle":
			break
		await WalkTravel._wait(tree, 0.5)
	_check(ob.current().get("id") == "hub_fly_3" and ob.waypoint_target() is Vector3 and not BenchLists._rocket(w).is_empty(),
		"the card names the first flight, with a destination and the refit now available: '%s'" % ob.texts(ob.current())[0])
	var dests: Array = os_.destinations()
	_check(not dests.is_empty() and bool((dests[0] as Dictionary).get("home", false)), "the rocket's list starts with home")
	# Quit and Continue here: the rocket, the base and the moved pad all come back.
	var pad_was: Vector3 = pad.origin
	so = await WalkTravel._reload(so, "at Garden Row with its rocket")
	if so == null:
		return
	os_ = so.sites
	await WalkTravel._wait(so.w.get_tree(), 2.0)
	pad = os_.sm.pad_xf(site)
	_check(so.globe.shore_v == JourneyGround.VERSION and pad.origin.distance_to(pad_was) < 1.0,
		"after Continue the journey ground is kept (shore %d)" % so.globe.shore_v)
	_check(os_.rocket_site() == site and os_.rocket_spot.visible and os_.rocket_spot.global_position.distance_to(pad.origin) < 1.0, "after Continue the rocket stands on Garden Row's pad")
	dests = os_.destinations()
	_check(not dests.is_empty() and bool((dests[0] as Dictionary).get("home", false)), "after Continue the rocket's list starts with home (%d rows)" % dests.size())
	await WalkTravel._fly_by_click(so, 0, false)
	_check(os_.purpose.site == 0 or os_.sm.nearest == 0, "the rocket flies home from Garden Row (at site %d)" % os_.sm.nearest)


# --- Keys and steering -------------------------------------------------------------------------------

## A piece or pile of trash he pushes against on his way.
static func _solid_trash_ahead(p: Patch, dir: Vector3) -> bool:
	var up: Vector3 = p.global_position.normalized()
	for hit: KinematicCollision3D in p.sphere_motor.hits:
		var body := hit.get_collider() as Node
		if body and str(body.get_path()).contains("/Junk/") and absf(hit.get_normal().dot(up)) < 0.8 and hit.get_normal().dot(dir) < -0.2:
			return true
	return false


static func _keys(p: Patch, dir: Vector3) -> void:
	var cam: Node = p.get("sphere_cam")
	var fr: Basis = cam.get("frame") if cam and "frame" in cam else p.global_basis
	var x: float = dir.dot(fr.x)
	var z: float = dir.dot(fr.z)
	if PadOnly.on or DevHooks.has("walk-travel-pad"):
		_stick(Vector2(x, z).normalized())
		return
	var n: float = maxf(absf(x), absf(z))
	_hold("move_right", x > n * 0.4)
	_hold("move_left", x < -n * 0.4)
	_hold("move_back", z > n * 0.4)
	_hold("move_forward", z < -n * 0.4)


static var _held: Dictionary = {}


## Opposite directions share an axis. Releasing left after pressing
## right sent the stick back to neutral and left right marked as held.
static func _stick(direction: Vector2) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var motion := InputEventJoypadMotion.new()
		motion.device = PadOnly.device
		motion.axis = axis
		motion.axis_value = direction.x if axis == JOY_AXIS_LEFT_X else direction.y
		Input.parse_input_event(motion)
	Input.flush_buffered_events()


static func _hold(action: String, on: bool) -> void:
	if bool(_held.get(action, false)) == on:
		return
	_held[action] = on
	WalkTravel._send(action, on)


static func _release() -> void:
	if PadOnly.on or DevHooks.has("walk-travel-pad"):
		_stick(Vector2.ZERO)
	for a: String in ["move_right", "move_left", "move_back", "move_forward", "boost"]:
		_hold(a, false)


## The first free heading turning out from `dir` (rays at knee and chest height, the shore a wall).
static func _steer(p: Patch, dir: Vector3, ahead: float, prefer: int) -> Vector3:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var u: Vector3 = p.global_position.normalized()
	for k: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]:
		var dd: Vector3 = dir.rotated(u, deg_to_rad(25.0) * k * prefer)
		var free: bool = not bool(p.call("_water_at", p.global_position + dd * maxf(ahead, 0.9)))
		for h: float in ([0.35, 0.9] if free else []):
			var from: Vector3 = p.global_position + u * h
			var q := PhysicsRayQueryParameters3D.create(from, from + dd * maxf(ahead, 0.6), p.collision_mask)
			q.exclude = [p.get_rid()]
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty() and not (hit["collider"] is JunkCube) and (hit["normal"] as Vector3).dot(u) < 0.7:
				free = false
				break
		if free:
			return dd
	return dir


## A way round from Lumi toward `target` over a 0.5 m map (41 m across) of what stands from knee to
## chest height, his body's width clear, on land: waypoints to the free cell nearest the target
## (WalkOpening._plan_path, wider).
static func _plan_path(so: SliceOrbit, p: Patch, target: Vector3, N: int = 41) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var u: Vector3 = p.global_position.normalized()
	var fr: Basis = SphereGrid.frame(u)
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 0.5, 0.9)
	q.shape = box
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	var w: int = 2 * N + 1
	var at: Callable = func(i: int) -> Vector3:
		return p.global_position + fr.x * ((i % w - N) * 0.5) + fr.z * ((i / w - N) * 0.5)
	var free := PackedByteArray()
	free.resize(w * w)
	for i: int in w * w:
		var c: Vector3 = at.call(i)
		var ok: bool = not bool(p.call("_water_at", c))
		if ok:
			q.transform = Transform3D(fr, so.globe.terrain.ground(c.normalized()) + u * 0.55)
			for hit: Dictionary in space.intersect_shape(q, 4):
				if not (hit.get("collider") is JunkCube):
					ok = false
					break
		free[i] = 1 if ok else 0
	var start: int = N * w + N
	free[start] = 1
	var prev := PackedInt32Array()
	prev.resize(w * w)
	prev.fill(-2)
	prev[start] = -1
	var queue: Array[int] = [start]
	var best: int = start
	var best_d: float = _flat(p, target - p.global_position).length()
	var head: int = 0
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		var dd: float = _flat(p, target - at.call(i)).length()
		if dd < best_d:
			best_d = dd
			best = i
		var x: int = i % w
		var z: int = i / w
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + o.x
			var nz: int = z + o.y
			if nx < 0 or nz < 0 or nx >= w or nz >= w:
				continue
			var j: int = nz * w + nx
			if free[j] == 1 and prev[j] == -2:
				prev[j] = i
				queue.append(j)
	if best == start:
		return out
	var cells: Array[int] = []
	var k: int = best
	while k != -1:
		cells.push_front(k)
		k = prev[k]
	for n: int in range(2, cells.size(), 2):
		out.append(at.call(cells[n]))
	return out


## The same over what he can really walk on, floor by floor: slopes, aprons and rubble that lie over the
## planet's ground, and ground under a roof. From each half metre to the next the floor may rise or drop
## by a step. `shut`: places where he was caught on foot, so something this look does not see is there.
static func _plan_over(so: SliceOrbit, p: Patch, target: Vector3, N: int, shut: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var u: Vector3 = p.global_position.normalized()
	var fr: Basis = SphereGrid.frame(u)
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 0.5, 0.9)
	q.shape = box
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	var w: int = 2 * N + 1
	var start: int = N * w + N
	var prev := PackedInt32Array()
	prev.resize(w * w)
	prev.fill(-2)
	prev[start] = -1
	var high := PackedFloat32Array()  # his floor there, over the planet's ground
	high.resize(w * w)
	high[start] = maxf(0.0, so.globe.terrain.altitude(p.global_position) - p.sphere_motor.ride_height)
	var queue: Array[int] = [start]
	var best: int = start
	var best_d: float = _flat(p, target - p.global_position).length()
	var head: int = 0
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			@warning_ignore("integer_division")
			var to := Vector2i(i % w, i / w) + o
			var j: int = to.y * w + to.x
			if to.x < 0 or to.y < 0 or to.x >= w or to.y >= w or prev[j] != -2:
				continue
			var c: Vector3 = p.global_position + (fr.x * (to.x - N) + fr.z * (to.y - N)) * 0.5
			if bool(p.call("_water_at", c)) or shut.any(func(s: Vector3) -> bool: return c.distance_to(s) < 0.8):
				continue
			var up: Vector3 = c.normalized()
			var foot: Vector3 = so.globe.terrain.ground(up)
			var ray := PhysicsRayQueryParameters3D.create(foot + up * (high[i] + 1.0), foot, p.collision_mask, q.exclude)
			var floor_: Dictionary = space.intersect_ray(ray)
			var h: float = 0.0 if floor_.is_empty() or floor_["collider"] is JunkCube else foot.distance_to(floor_["position"])
			if absf(h - high[i]) > 0.6:
				continue
			q.transform = Transform3D(fr, foot + up * (h + 0.75))
			var near: bool = maxi(absi(to.x - N), absi(to.y - N)) <= 1  # he may stand right against a wall
			if not near and space.intersect_shape(q, 4).any(func(hit: Dictionary) -> bool: return not (hit["collider"] is JunkCube)):
				continue
			prev[j] = i
			high[j] = h
			queue.append(j)
			var dd: float = _flat(p, target - c).length()
			if dd < best_d:
				best_d = dd
				best = j
	var k: int = best
	var cells: Array[int] = []
	while k != -1:
		cells.push_front(k)
		k = prev[k]
	for n: int in range(2, cells.size(), 2):
		@warning_ignore("integer_division")
		out.append(p.global_position + (fr.x * (cells[n] % w - N) + fr.z * (cells[n] / w - N)) * 0.5)
	return out


static func _what_near(p: Patch) -> String:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.6
	q.shape = sph
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	q.transform = Transform3D(Basis(), p.global_position + p.global_position.normalized() * 0.6)
	var names: Array[String] = []
	for hit: Dictionary in space.intersect_shape(q, 30):
		var c: Object = hit.get("collider")
		var desc: String = str((c as Node).get_path()) if c is Node else "?"
		if not desc.ends_with("/Collision") and not names.has(desc):
			names.append(desc)
	if bool(p.call("_water_at", p.global_position + p.global_basis.z * -1.5)):
		names.append("water")
	return ", ".join(names) if not names.is_empty() else "nothing solid"


static func _flat(p: Patch, v: Vector3) -> Vector3:
	var u: Vector3 = p.global_position.normalized()
	return v - u * v.dot(u)


static func _shot(tree: SceneTree, name: String) -> void:
	if not DevHooks.has("walk-journey-shots"):
		return
	if DevHooks.has("walk-journey-compass"):
		RenderingServer.force_draw()
	else:
		await RenderingServer.frame_post_draw
	DevHooks.save_viewport("%s_%s.png" % [DevHooks.get_s("walk-journey-shots", "screenshots/journey/j"), name])


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


# --- Clips (a rendered run with --fixed-fps 15) ------------------------------------------------------

## --walk-journey-clip=PREFIX [--walk-journey-clip-from=M] [--walk-journey-clip-s=S]: the last stretch
## into Garden Row, every frame saved (PREFIX_walk_NNNN.png): Lumi M m out on the straight way from
## home (default 240), the town built first, then S s (default 10) of W toward the beam, the arrival
## title included. Then, with --walk-journey-clip-rocket, the rocket going up on its pad
## (PREFIX_rocket_NNNN.png). Make a GIF with ffmpeg.
static func _clip(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var ob: Objectives = w.get("objectives") as Objectives
	var os_: OrbitSites = so.sites
	var p: Patch = w.get("patch") as Patch
	var pre: String = DevHooks.get_s("walk-journey-clip", "screenshots/journey/clip")
	var hud: Variant = w.get("hud")
	GameState.flags["signal_tower"] = maxi(SignalTower.tier(), 1)
	YardBuilds.state()["bench"] = true
	WalkBellford.stage_route()  # walk-bellford covers the repair and both banks
	WalkTravel._set_story(ob, "hub_fly_2")
	var site: int = _site(so)
	var pad: Vector3 = os_.sm.pad_xf(site).origin
	var home: Vector3 = os_.sm.pad_xf(0).origin
	var from_m: float = DevHooks.get_f("walk-journey-clip-from", 240.0)
	var at: Vector3 = pad.normalized().slerp(home.normalized(), from_m / (pad.normalized().angle_to(home.normalized()) * so.globe.terrain.R))
	WalkTravel._stand(so, p, at * so.globe.terrain.R, pad)
	print("%s clip: Lumi %.0f m from Garden Row's pad" % [TAG, OrbitUp.ground_dist(p.global_position, pad)])
	await tree.create_timer(DevHooks.get_f("walk-journey-clip-settle", 20.0)).timeout  # the town and the hinterland build
	var n: int = int(DevHooks.get_f("walk-journey-clip-s", 10.0) * 15.0)
	for f: int in n:
		var d: Vector3 = _flat(p, (ob.waypoint_target() if ob.waypoint_target() is Vector3 else pad) - p.global_position)
		_keys(p, _steer(p, d.normalized(), 1.6, 1))
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_walk_%04d.png" % [pre, f])
	_release()
	print("%s clip: walked to %.0f m from the pad; at site %d" % [TAG, OrbitUp.ground_dist(p.global_position, pad), os_.purpose.site])
	if not DevHooks.has("walk-journey-clip-rocket"):
		return
	HubPlan.state(site)["woken"] = true
	GameState.flags["shuttle_plans"] = true
	for k: int in 40:
		if FarYard.of(w) and FarYard.of(w).spot_point(site, FarYard.ROCKET) is Vector3:
			break
		await tree.create_timer(0.5).timeout
	var xf: Transform3D = os_.sm.pad_xf(site)
	WalkTravel._stand(so, p, xf * Vector3(7.0, 0, 9.0), xf.origin)
	await tree.create_timer(4.0).timeout
	FarYard.of(w).build_rocket(site, true)
	for f: int in int((ShuttleBuild.BUILD_S + 3.0) * 15.0):
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_rocket_%04d.png" % [pre, f])
	print("%s clip: rocket built %s, standing %s" % [TAG, Hub.rocket_built(), os_.rocket_spot.visible])


## --walk-journey-compass with --walk-journey stages a turn outside the yard.
## Add --walk-journey-shots=/absolute/prefix for HUD captures with a renderer.
static func _compass(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var ob: Objectives = so.w.get("objectives")
	var p: Patch = so.w.get("patch")
	var home := so.sites.sm.pad_xf(0).origin
	var pad := so.sites.sm.pad_xf(_site(so)).origin
	var at := home.normalized().slerp(pad.normalized(), 105.0 / OrbitUp.ground_dist(home, pad))
	WalkTravel._stand(so, p, at * so.globe.terrain.R, pad)
	so.cam.snap()
	await WalkTravel._wait(tree, 2.0)
	var bar := ob.waypoint._nav
	_check(so.has_node("NightFerry") and so.has_node("UsbClues") and so.sites.has_node("ScrapBeetles"), "Verdance exploration encounters loaded")
	var previous_pin := Waypoint.personal_point()
	Waypoint.set_personal(home + SphereGrid.frame(home).x * 125.0)
	var headings: Array[float] = []
	for i: int in 3:
		if i:
			so.cam.add_yaw(PI * 0.5)
			so.cam.snap()
		for frame: int in 6:
			await tree.process_frame
		headings.append(bar.heading)
		print(TAG, " navigator ", i, " ", bar.get_global_rect(), " ", bar.heading, " ", bar.home, " ", bar.home_angle, " ", bar.destination, " ", bar.route_angle)
		_check(not bar.personal.is_empty(), "personal flag has a distance")
		_check(bar.is_visible_in_tree(), "navigator appears during walk")
		_check(bar.home != "" and bar.destination.contains("Garden Row"), "home and destination visible")
		var hud: HUD = so.w.get("hud")
		_check(not bar.get_global_rect().intersects(hud.corner_rect()), "goal stays clear")
		await _shot(tree, "compass_%d" % i)
	Waypoint.set_personal(previous_pin)
	_check(absf(wrapf(headings[2] - headings[0], -180, 180)) > 150, "compass follows the camera through a half turn")
