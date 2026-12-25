class_name WalkSled
extends RefCounted
## Lucas, 23 Dec: boost is limited and an upgrade makes it last longer; the sled boosts too and
## each level is faster; a sled left behind can be called (Juno, or a call spot built at the base).
## Played on the real globe with Lumi's own motor:
##   - on foot: the boost lasts stats.boost_seconds, then he walks on at walking speed (never
##     slower), the charge refills by itself and the boost comes back; the dock's bar shows only
##     while it is used or refilling; Boost Cell levels add seconds;
##   - the hover-sled: cruises faster than he walks, boosts faster than he boosts, the charge lasts
##     longer there, and each level is faster than the one before;
##   - calling: no call without a sled or with the sled beside him; called from far away it lands
##     on open ground beside him and E rides it; the Sled Post is offered once a sled is owned,
##     shows when built and E there brings the sled to its parking place;
##   - a parked sled is where it was left after a save and a load;
##   - a far base (Garden Row) has a Sled Post of its own: none stands after the landing, E at its marked spot
##     builds it, E at the post brings the sled from home, and after Quit and Continue with the sled
##     far away again it still stands and calls. No sign or machine hides Lumi at the base's E spots.
## --walk-sled[=S] (after S s, default 8): prints [walk-sled] lines, exit 1 on a failure.
## --walk-sled-far=N: only the far base's part, at base N of the planet loaded. Tidewell's raised decks:
##   `-- --fresh --orbit --no-intro --planet-start=tidewell --orbit-planet=tidewell --walk-sled --walk-sled-far=1 --save-dir=NAME`
## --walk-sled-view (rendered, with --shot): stands Lumi by the built post with the sled parked.
## Headless: `-- --fresh --orbit --no-intro --walk-sled --save-dir=NAME`. In tools/check_exit.sh.

const TAG: String = "[walk-sled]"

static var _fails: Array[String] = []
static var _tree: SceneTree
static var _so: SliceOrbit
static var _p: Patch
static var _auto: SphereAutoInput
static var _live: bool = false
static var _far: int = 9  # Garden Row


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


static func _secs(s: float) -> void:
	await _tree.create_timer(s, false, true).timeout


static func _speed() -> float:
	return _p.sphere_motor.hv.length()


## Holds the boost for `s` seconds. Returns [seconds the boost ran, top speed, last speed].
static func _hold(s: float, boost: bool = true) -> Array:
	_auto.active = true
	_auto.boost = boost
	var ran: float = 0.0
	var top: float = 0.0
	var t: float = 0.0
	while t < s:
		await _tree.physics_frame
		var dt: float = _p.get_physics_process_delta_time()
		t += dt
		if _p.sphere_motor.boost_t > 0.0 and boost and not _p.boost_charge.dry:
			ran += dt
		top = maxf(top, _speed())
	return [ran, top, _speed()]


static func _rest(s: float) -> void:
	_auto.active = false
	_auto.boost = false
	await _secs(s)


## Boosts from a full charge until it runs dry. Returns [seconds it lasted, top speed].
static func _drain(limit_s: float) -> Array:
	_p.boost_charge.refill()
	_auto.active = true
	_auto.boost = true
	var t: float = 0.0
	var top: float = 0.0
	while t < limit_s and not _p.boost_charge.dry:
		await _tree.physics_frame
		t += _p.get_physics_process_delta_time()
		top = maxf(top, _speed())
	return [t, top]


static func run_dev(so: SliceOrbit) -> void:
	if _live:  # a Continue built a new world: the walk already running picks it up (WalkTravel._reload)
		WalkTravel._reborn = so
		return
	_live = true
	_so = so
	_tree = so.w.get_tree()
	await _tree.create_timer(DevHooks.get_f("walk-sled", 8.0)).timeout
	var w: Node = so.w
	for k: int in 240:
		if not bool(w.get("building")) and w.get("patch") != null and so.hub_frame != null:
			break
		await _tree.create_timer(0.5).timeout
	_p = w.get("patch") as Patch
	if _p == null or _p.sphere_motor == null or so.sites == null or so.sites.sled == null:
		print("%s FAIL: no Lumi, sites or sled on the globe" % TAG)
		_tree.quit(1)
		return
	for k: int in 240:
		if _p.input is PlayerInput and (_p.input as PlayerInput).enabled:
			break
		await _tree.create_timer(0.5).timeout
	var sites: OrbitSites = so.sites
	var sled: HoverSled = sites.sled
	var caller: SledCall = SledCall.of(w)
	var post: SledPost = null
	for n: Node in _tree.root.find_children("SledPost", "", true, false):
		post = n as SledPost
	_check(caller != null and post != null, "the caller and the Sled Post exist")
	if caller == null or post == null:
		_tree.quit(1)
		return
	if DevHooks.has("walk-sled-far"):
		_far = int(DevHooks.get_f("walk-sled-far", 9.0))
		DevHooks.args.erase("planet-start")  # Continue must load the save, not start fresh again
		GameState.upgrades[HoverSled.UPGRADE_ID] = 1
		YardBuilds.mark_built(SledPost.ID)
		await _far_post()
		_end()
		return
	if DevHooks.has("walk-sled-view"):  # a still for a rendered run: the built post, the sled parked, the bar half used
		GameState.upgrades[HoverSled.UPGRADE_ID] = 1
		YardBuilds.mark_built(SledPost.ID)
		post._show(true)
		var park: Vector3 = post.park_point()
		sled.global_transform = Transform3D(post.global_basis, so.globe.terrain.ground(park.normalized()))
		var stand: Vector3 = so.globe.terrain.ground((post.global_transform * Vector3(-2.6, 0.0, 3.4)).normalized())
		_p.place_on_sphere(stand, post.global_position - stand)
		so.cam.reset_frame(_p.forward())
		so.cam.snap()
		_p.boost_charge.charge = 0.55
		_p.boost_charge._rest = -9999.0  # held as it is for the picture
		return
	var real_input: InputSource = _p.input
	_auto = SphereAutoInput.new(Vector3(0, 0, -1), false)
	_auto.body = _p
	_auto.active = false
	_p.input = _auto
	GameState.upgrades.erase(HoverSled.UPGRADE_ID)
	GameState.upgrades.erase("boost_cell")
	var walk: float = _p.stat("move_speed")
	var cell: float = _p.stat("boost_seconds")
	var bcfg: Dictionary = BoostCharge.cfg()

	# --- On foot ---------------------------------------------------------------------------
	_check(not _p.boost_charge.needs_gauge(), "no boost bar before the boost is used")
	var d: Array = await _drain(cell + 6.0)
	_check(absf(float(d[0]) - cell) < 0.6, "on foot the boost lasts %.1f s (data: %.1f s)" % [d[0], cell])
	_check(float(d[1]) > walk * 3.0, "boosting he reaches %.1f m/s (walking is %.1f)" % [d[1], walk])
	_check(_p.boost_charge.needs_gauge(), "the boost bar shows while the charge is down")
	var after: Array = await _hold(1.6)
	_check(float(after[0]) < 0.05 and float(after[2]) > walk * 0.85 and float(after[2]) < walk * 1.4,
		"run dry with the key held he walks on at %.1f m/s, no boost" % after[2])
	var back: Array = await _hold(float(bcfg.get("refill_s", 5.0)) + 2.0)
	_check(float(back[0]) > 0.3, "the key still held, the boost comes back once part of the charge has refilled")
	await _rest(float(bcfg.get("refill_delay_s", 0.6)) + float(bcfg.get("refill_s", 5.0)) + cell * float(bcfg.get("refill_per_second", 0.2)) + float(bcfg.get("gauge_linger_s", 1.0)) + 1.0)
	_check(is_equal_approx(_p.boost_charge.charge, 1.0) and not _p.boost_charge.needs_gauge(), "left alone it is full again and the bar is gone")
	GameState.upgrades["boost_cell"] = 2
	var cell2: float = _p.stat("boost_seconds")
	var d2: Array = await _drain(cell2 + 6.0)
	_check(cell2 > cell and absf(float(d2[0]) - cell2) < 0.8, "Boost Cell level 2: the boost lasts %.1f s (data: %.1f s)" % [d2[0], cell2])
	GameState.upgrades.erase("boost_cell")
	await _rest(1.0)
	var foot_top: float = float(d[1])

	# --- Calling ---------------------------------------------------------------------------
	for n: Node in _tree.root.find_children("*", "CanvasLayer", true, false):
		if n is JunoHub:
			_check("vehicle" not in (n as JunoHub).pages(), "no sled owned: Juno's menu has no \"Call vehicle\"")
	_check(caller.reason() != "" and not SledCall.usable(w), "no sled owned: nothing to call (\"%s\")" % caller.reason())
	_check(not post.visible and not HubBuilds.listed(w, SledPost.ID), "no sled owned: no Sled Post, and none offered")
	GameState.upgrades[HoverSled.UPGRADE_ID] = 1
	await _secs(1.6)
	var far: float = sled.global_position.distance_to(_p.global_position)
	_check(sled.visible and far > float(SledCall.cfg().get("min_m", 12.0)), "sled bought: it is parked %.0f m away" % far)
	_check(HubBuilds.listed(w, SledPost.ID), "sled owned: the Sled Post is offered at the workbench")
	_check(SledCall.usable(w), "the sled can be called from here")
	var hub: JunoHub = null
	for n: Node in _tree.root.find_children("*", "CanvasLayer", true, false):
		if n is JunoHub:
			hub = n as JunoHub
	_check(hub != null and "vehicle" in hub.pages(), "Juno's menu shows \"Call vehicle\"")
	_check(hub != null and hub.open("vehicle") and not hub.is_open, "choosing it calls the sled and closes the menu")
	_check(sled.prompt() == "" and not SledCall.usable(w), "on its way: no ride prompt and no second call")
	await _secs(float(SledCall.cfg().get("arrive_s", 2.4)) + 0.6)
	var near: float = sled.global_position.distance_to(_p.global_position)
	var alt: float = _p.sphere.altitude(sled.global_position)
	_check(not caller.flying and near < 7.0, "it landed %.1f m from Lumi" % near)
	_check(absf(alt) < 0.6, "it stands on the ground (%.2f m)" % alt)
	_check(caller.reason() != "", "beside him there is nothing to call (\"%s\")" % caller.reason())
	_p.place_on_sphere(sled.global_position + sled.global_basis.x * 1.6, _p.forward())
	await _secs(0.3)
	_check(sled.prompt() != "", "E rides it: \"%s\"" % sled.prompt())

	# --- Riding ----------------------------------------------------------------------------
	var tops: Array[float] = []
	var cruises: Array[float] = []
	var lane_at: Vector3 = _p.global_position
	var lane_fwd: Vector3 = _p.forward()
	for tier: int in [1, 2, 3]:
		GameState.upgrades[HoverSled.UPGRADE_ID] = tier
		_p.place_on_sphere(lane_at, lane_fwd)  # every level over the same ground
		await _secs(0.3)
		sled.mount()
		_p.boost_charge.refill()
		var c: Array = await _hold(5.0, false)
		for turn: int in (3 if tier == 1 else 0):  # a heap can lie across the lane: another way then
			if float(c[1]) > walk * 2.0:
				break
			lane_fwd = lane_fwd.rotated(lane_at.normalized(), PI * 0.5)
			_p.place_on_sphere(lane_at, lane_fwd)
			c = await _hold(5.0, false)
		# Its cruise is what the motor is asked for: the ground run to it is measured at level 1
		# only (junk and kerbs on the way make 5 s of the heavier levels read differently each run).
		cruises.append(_p.sphere_motor.speed * _p.sphere_motor.speed_mult)
		if tier == 1:
			_check(float(c[1]) > walk * 2.0, "sled level 1 reaches %.1f m/s without boost in 5 s (walking is %.1f)" % [c[1], walk])
		var sd: Array = await _drain(cell * float(bcfg.get("sled_mult", 2.0)) + 6.0)
		tops.append(float(sd[1]))
		if tier == 1:
			_check(absf(float(sd[0]) - cell * float(bcfg.get("sled_mult", 2.0))) < 1.0, "on the sled the same charge lasts %.1f s" % sd[0])
			var dry: Array = await _hold(1.5)
			_check(float(dry[0]) < 0.05 and _p.sphere_motor.boost_t < 0.3 and is_equal_approx(_p.sphere_motor.speed_mult, float(HoverSled.tune(1)["speed_mult"])),
				"run dry on the sled the boost is off and it keeps its cruise (%.1f m/s asked, %.1f now)" % [_p.sphere_motor.speed * _p.sphere_motor.speed_mult, dry[2]])
		await _rest(2.5)
		sled.dismount()
		await _secs(0.3)
	_check(tops[0] > foot_top * 1.2, "sled level 1 boosts to %.1f m/s (Lumi's boost: %.1f)" % [tops[0], foot_top])
	_check(cruises[1] > cruises[0] * 1.05 and cruises[2] > cruises[1] * 1.05 and tops[1] > tops[0] * 1.1 and tops[2] > tops[1] * 1.1,
		"each sled level is faster: cruise %.1f / %.1f / %.1f, boost %.1f / %.1f / %.1f m/s" % [cruises[0], cruises[1], cruises[2], tops[0], tops[1], tops[2]])

	# --- A parked sled is saved --------------------------------------------------------------
	var parked: Vector3 = sled.global_position
	var saved: Dictionary = sites.save_state().duplicate(true)
	_check(saved.has("sled_at"), "a save holds where the sled is parked")
	sled.global_position = parked + sled.global_basis.z * 40.0
	sites.load_state(saved)
	_check(sled.global_position.distance_to(parked) < 1.0, "after a load it is where it was left (%.2f m off)" % sled.global_position.distance_to(parked))

	# --- The Sled Post -----------------------------------------------------------------------
	GameState.add_currency(Currencies.CUBES, BigNum.from_float(5000.0))
	GameState.add_currency(Currencies.PARTS, BigNum.from_float(500.0))
	YardBuilds.state()["bench"] = true  # the workbench repaired (Camp.bench_ok)
	var e: Dictionary = HubBuilds.entry(w, SledPost.ID)
	var built: bool = HubBuilds.build(w, SledPost.ID)
	_check(built, "the Sled Post is built at the workbench (%s, blocked by: \"%s\")" % [str(e.get("cost", {})), str(e.get("reason", ""))])
	await _secs(0.5)
	_check(post.visible and SledPost.is_built(), "built, it stands by the rocket pad")
	var post_far: float = sled.global_position.distance_to(post.park_point())
	_p.place_on_sphere(post.global_position + post.global_basis.z * 1.3, -post.global_basis.z)
	await _secs(0.6)
	var ia: Interactables = w.get("interactables") as Interactables
	var hit: Dictionary = ia.nearest(_p.global_position) if ia else {}
	var prompt: String = ""
	if hit.get("node") == post:
		var pv: Variant = hit.get("prompt")
		prompt = str((pv as Callable).call()) if pv is Callable else str(pv)
	_check(post_far > 12.0 and prompt.begins_with("E"), "at the post, the sled %.0f m away: \"%s\"" % [post_far, prompt])
	if hit.get("node") == post:
		(hit["use"] as Callable).call()
	await _secs(float(SledCall.cfg().get("arrive_s", 2.4)) + 0.6)
	var off: float = sled.global_position.distance_to(post.park_point())
	_check(off < 6.0, "E at the post: the sled lands at its parking place (%.1f m off)" % off)
	await _secs(0.5)
	var pv2: Variant = hit.get("prompt")
	var quiet: String = str((pv2 as Callable).call()) if pv2 is Callable else ""
	_check(quiet == "", "the sled home, the post says nothing")

	_p.input = real_input
	await _far_post()
	_end()


static func _end() -> void:
	_fails.append_array(WalkTravel._fails)  # Quit and Continue are checked there
	if _fails.is_empty():
		print("%s OK: all checks passed" % TAG)
		_tree.quit(0)
	else:
		print("%s FAILED: %d check(s): %s" % [TAG, _fails.size(), " | ".join(_fails)])
		_tree.quit(1)


# --- A far base's own Sled Post ------------------------------------------------------------------------

static func _far_post() -> void:
	var w: Node = _so.w
	var planet: String = _so.sites.sm.planet_id
	var nm: String = HubPlan.hub_name(planet, _far)
	if planet == "verdance":
		WalkBellford.stage_route()
	var ok: bool = await _so.sites.hop_to(_far)
	var post: SledPost = await _far_yard()
	_check(ok and post != null, "%s: Lumi lands and its yard has a place for a Sled Post" % nm)
	if post == null:
		return
	var fy: FarYard = FarYard.of(w)
	var mark: Node3D = fy.spot_node(_far, SledPost.ID)
	_check(SledPost.is_built() and not post.visible and not FarYard.is_built(_far, SledPost.ID) and mark != null and mark.visible,
		"%s: home has its post, here only a marked spot" % nm)
	var home_built: Dictionary = YardBuilds.state()["built"]
	home_built.erase(SledPost.ID)  # as for a player who bought none at home
	_check(not HubBuilds.available(w).any(func(e: Dictionary) -> bool: return e["id"] == SledPost.ID), "%s: its workbench does not sell the start yard's Sled Post" % nm)
	home_built[SledPost.ID] = true
	var price: Dictionary = FarYard.cost(fy.planet, SledPost.ID)
	WalkStations._set_money(float(price.get("cubes", 0)), float(price.get("parts", 0)))
	var spot: Vector3 = fy.spot_point(_far, SledPost.ID)
	var hit: Dictionary = await _stand_at(spot, post.global_position)
	var says: String = _says(hit)
	if says.begins_with("E"):
		(hit["use"] as Callable).call()
	_check(FarYard.is_built(_far, SledPost.ID) and post.visible and GameState.get_currency("cubes").to_float() < 0.6 and GameState.get_currency("parts").to_float() < 0.6,
		"%s: E at the spot builds it for its price (\"%s\")" % [nm, says])
	fy.build(_far, FarYard.BIN)
	await _secs(1.0)
	var hidden: PackedStringArray = []
	if planet == "verdance":
		hidden = await WalkBases.sightlines(_so, _far)
	for id: String in FarYard.ORDER:
		fy.build(_far, id, true)
	await _secs(1.0)
	if planet == "verdance":  # the other planets' yards stand between buildings of their own
		hidden.append_array(await WalkBases.sightlines(_so, _far))
		_check(fy.depot(_far) != null and hidden.is_empty(), "%s: Lumi is in sight at every E spot, before and after the other machines stand%s" % [nm, "" if hidden.is_empty() else " (BLOCKED " + "; ".join(hidden) + ")"])
	var home: Transform3D = _so.sites.sled.global_transform
	await _call_from(post, "%s, the sled still at home" % nm)
	_so.sites.sled.global_transform = home  # left far away again
	var so2: SliceOrbit = await WalkTravel._reload(_so, "at the far Sled Post")
	if so2 == null:
		_check(false, "%s: Continue came back" % nm)
		return
	_so = so2
	_p = so2.w.get("patch") as Patch
	post = await _far_yard()
	_check(post != null and post.visible and FarYard.is_built(_far, SledPost.ID), "%s after Continue: the Sled Post still stands" % nm)
	if post == null:
		return
	var off: float = _so.sites.sled.global_position.distance_to(home.origin)
	_check(off < 1.0, "the sled is where it was left (%.2f m off)" % off)
	await _call_from(post, "%s after Continue" % nm)


## Waits for _far's yard round Lumi. Its Sled Post (standing or not), null when there is none.
static func _far_yard() -> SledPost:
	var fy: FarYard = FarYard.of(_so.w)
	for k: int in 120:
		if fy != null and fy.site() == _far and fy.spot_point(_far, "bench") != null and not _so.sites.hop.flying:  # laid out: a search on the other planets
			break
		await _tree.create_timer(0.5).timeout
	return fy._models.get("%d:%s" % [_far, SledPost.ID]) as SledPost if fy != null and fy.site() == _far else null


## Lumi stands at `at` facing `look`: what E would use there.
static func _stand_at(at: Vector3, look: Vector3) -> Dictionary:
	WalkTravel._stand(_so, _p, at, look)
	await _secs(0.6)
	var ia: Interactables = _so.w.get("interactables") as Interactables
	return ia.nearest(_p.global_position) if ia else {}


static func _says(hit: Dictionary) -> String:
	var v: Variant = hit.get("prompt", "")
	return str((v as Callable).call()) if v is Callable else str(v)


## How high over the globe's ground the floor at `at` lies (a deck Lumi walks on, 0 on open ground).
static func _floor_alt(at: Vector3) -> float:
	var up: Vector3 = at.normalized()
	var hit: Dictionary = _p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + up * 2.0, at - up * 1.0, PhysLayers.SOLID, [_p.get_rid()]))
	return _p.sphere.altitude(hit["position"]) if not hit.is_empty() else 0.0


## E at the post with the sled far away: it lands on its parking place there, on the ground or the deck.
static func _call_from(post: SledPost, tag: String) -> void:
	var sled: HoverSled = _so.sites.sled
	var caller: SledCall = SledCall.of(_so.w)
	for k: int in 40:  # a landing or a loading screen still ending
		if caller.reason(post.park_point()) == "":
			break
		await _tree.create_timer(0.5).timeout
	var far: float = sled.global_position.distance_to(post.park_point())
	var hit: Dictionary = await _stand_at(post.global_transform * Vector3(0, 0, 1.3), post.global_position)
	var says: String = _says(hit) if hit.get("node") == post else ""
	_check(far > 100.0 and says.begins_with("E"), "%s: at the post, the sled %.0f m away: \"%s\"" % [tag, far, says])
	if says.begins_with("E"):
		(hit["use"] as Callable).call()
	await _secs(float(SledCall.cfg().get("arrive_s", 2.4)) + 0.6)
	var off: float = sled.global_position.distance_to(post.park_point())
	var alt: float = _p.sphere.altitude(sled.global_position)
	var floor_alt: float = _floor_alt(sled.global_position)
	_check(not caller.flying and off < 6.0 and absf(alt - floor_alt) < 0.2, "%s: the sled lands at the post's parking place (%.1f m off, %.2f m over the ground, the floor there %.2f)" % [tag, off, alt, floor_alt])
