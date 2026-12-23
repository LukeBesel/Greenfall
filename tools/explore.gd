extends RefCounted
## Dev: a player who leaves the path. Real keys, no plan: at each base Lumi is walked into every tight
## corner, under every roof, onto every pile and top a hop reaches, along the water and out between the
## bases, on foot and with the hover-sled, and the tool notices by itself when something is wrong.
##   godot --headless --fixed-fps 60 --path . -- --no-intro --orbit --hop-skip --explore=0,7 --time-scale=4 --save-dir=NAME
## --explore=0,9,7|all       the bases (site numbers of data/planets.json), home first; add --fresh for the dirty world
## --explore-do=a,b,...      tight,tops,inside,shore,roam,sled,far,solid (default: all but pockets and solid)
##   tight   every spot where he fits with little room round him, that a walk or a hop gets to: put there, then
##           the eight key directions, walking and hopping; where none leads off, 25 s more of trying, which the
##           rescue lift has to end
##   pockets every closed patch of ground in the town, whether a hop gets there or not (a sled, a fall or a load might):
##           the lift has to bring him out
##   tops    the same on everything a hop gets onto, and in each spot the reach map calls a one-way trap
##   inside  walks by key from the pad to every patch of ground under a roof, and back
##   shore   every stretch of water within the town and its edge: 2 s of keys into it, then away again
##   roam    --explore-secs=S (default 240) of wandering to places he has not been
##   sled    the same on the sled, getting off and on again every 15 s
##   far     from base to base on the sled, off it every 200 m to look round on foot; counts what turns up
##   solid   tools/art_guard.gd's walk-through and invisible-wall check, at this base
## --explore-r=M             how far from the pad (default 70; the town ends at 116 to 136)
## --explore-at=7:x,z;x,z    only these places (a base and its yard metres; without 7: at each base), like tight;
##           --explore-out=M     how far he has to get from there (default 2)
## Watched all the time: under the ground, inside something solid, in water on foot, thrown, hanging in the
## air, the lift (Patch.rescues), no controls. Prints [explore] lines, BAD for each fault with the base and
## its yard coordinates, exit 1 if there is any.

const TAG := "[explore]"
const COMBOS: Array = [["move_forward"], ["move_right"], ["move_back"], ["move_left"], ["move_forward", "move_right"],
	["move_back", "move_left"], ["move_back", "move_right"], ["move_forward", "move_left"]]
const LEFT_M := 2.0      # this far from where he was: he got away
const TRY_S := 25.0      # and this long of trying before a place counts as a trap
const TIGHT_R := 0.85    # what stands this near his middle counts as round him (he is 0.5 wide each way)

static var _so: SliceOrbit
static var _p: Patch
static var _tree: SceneTree
static var _site: int = 0
static var _name: String = ""
static var _doing: String = ""
static var _rng := RandomNumberGenerator.new()
static var _bad: Array[String] = []
static var _lifts: Array[String] = []
static var _seen_bad: Dictionary = {}
static var _finds: Dictionary = {}   # what a prompt or a toast said here -> metres walked when it came
static var _walked: float = 0.0
static var _find_at: float = 0.0
static var _empty: Array = []        # [metres without anything new, where it ended]
static var _watching: bool = false
static var _last := Vector3.INF
static var _t: Dictionary = {}       # fault -> seconds it has lasted
static var _rescued: int = 0
static var _fell: float = 0.0
static var _held: String = ""        # what he touched last
static var _q: PhysicsShapeQueryParameters3D


static func run_dev(so: SliceOrbit) -> void:
	_so = so
	_tree = so.w.get_tree()
	WalkOpening._full = true
	WalkOpening._tree = _tree
	WalkOpening._ts = maxf(Engine.time_scale, 1.0)
	EventBus.toast.connect(_found)
	await Loader.wait_done()
	if not await WalkOpening._bind(so):
		print("%s FAIL: no Lumi" % TAG)
		_tree.quit(1)
		return
	_p = WalkOpening._p
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and so.hub_frame != null, 90.0)
	_rng.seed = int(DevHooks.get_f("explore-seed", 1.0))
	_rescued = _p.rescues
	_fell = float(GameState.stats.get("fell_through", 0))
	_tree.physics_frame.connect(_watch)
	var what: PackedStringArray = DevHooks.get_s("explore-do", "tight,tops,inside,shore,roam,sled,far").split(",", false)
	var list: Array[int] = []
	var want: String = DevHooks.get_s("explore", "0")
	if want == "all" or want == "1" and not DevHooks.has("explore-one"):
		for e: Dictionary in HubPlan.entries(so.sites.sm.planet_id):
			list.append(int(e["site"]))
	else:
		for s: String in want.split(",", false):
			list.append(int(s))
	for k: int in list.size():
		await _base(list[k], what, list[(k + 1) % list.size()])
	_watching = false
	WalkOpening._release_all()
	for l: String in _lifts:
		print("%s lift: %s" % [TAG, l])
	print("%s %d faults, %d lifts" % [TAG, _bad.size(), _lifts.size()])
	print("%s %s" % [TAG, "PASS" if _bad.is_empty() else "FAIL"])
	SaveManager.finish_write()
	_tree.quit(0 if _bad.is_empty() else 1)


static func _base(site: int, what: PackedStringArray, next: int) -> void:
	_site = site
	_name = HubPlan.hub_name(_so.sites.sm.planet_id, site)
	_watching = false
	var sm: SiteManager = _so.sites.sm
	_stand(sm.pad_xf(site) * Vector3(4.5, 0, 3.0))
	var p: SitePrefab = sm.prefab(site)
	if p == null:
		p = sm.build_hub(site, true)
	if not p.is_built:
		await p.rebuilt
	await TargetAudit.site_settled(sm, site, _tree)
	_stand(sm.pad_xf(site) * Vector3(4.5, 0, 3.0))
	await WalkOpening._secs(6.0)
	_so.globe.refresh_junk_now()
	await WalkOpening._secs(2.0)
	_finds.clear()
	_empty.clear()
	_walked = 0.0
	_find_at = 0.0
	_last = _p.global_position
	_watching = true
	print("%s === %s (base %d) ===" % [TAG, _name, site])
	if DevHooks.has("explore-at"):
		_doing = "at"
		for s: String in DevHooks.get_s("explore-at", "").split(";", false):
			if s.contains(":"):
				if int(s.get_slice(":", 0)) != site:
					continue
				s = s.get_slice(":", 1)
			var pos: Vector3 = _world(Vector2(float(s.get_slice(",", 0)), float(s.get_slice(",", 1))))
			var why: TargetReach = TargetReach.for_world(_so.w, true, _p)
			_stand(pos)
			await WalkOpening._secs(1.0)
			print("%s at (%s): shut in %s, free %s, open all round %.0f deg" % [TAG, s, str(why.shut_in(pos, _p._junk_node(), false)) + ("" if why.shut_in_close(pos, _p._junk_node(), false) else " (but his body fits out)"), why.why(pos), _open_deg(pos, pos.normalized(), TIGHT_R)])
			await _try_spot(pos, "at", true, 0.0, DevHooks.get_f("explore-out", LEFT_M))
		return
	var map: Dictionary = {}
	for w: String in what:
		_doing = w
		var t0: int = Time.get_ticks_msec()
		if w in ["tight", "pockets", "tops", "inside"] and map.is_empty():
			map = _reach_map()
			await WalkOpening._frames(2)
		match w:
			"tight": await _tight(map)
			"pockets": await _pockets(map)
			"tops": await _tops(map)
			"inside": await _inside(map)
			"shore": await _shore()
			"roam": await _roam(DevHooks.get_f("explore-secs", 240.0))
			"sled": await _sled(DevHooks.get_f("explore-secs", 240.0))
			"far": await _far(next)
			"solid":
				var pp: SitePrefab = sm.prefab(site)
				_solid(pp)
		WalkOpening._release_all()
		print("%s %s: %s done in %.0f real s" % [TAG, _name, w, (Time.get_ticks_msec() - t0) / 1000.0])


# --- Places --------------------------------------------------------------------------------------

static func _world(at: Vector2) -> Vector3:
	return _so.globe.terrain.ground((_so.sites.sm.prefab(_site).global_transform * Vector3(at.x, 0, at.y)).normalized())


static func _yard(at: Vector3) -> Vector2:
	var l: Vector3 = (_so.globe.sites[_site]["transform"] as Transform3D).affine_inverse() * at
	return Vector2(snappedf(l.x, 0.1), snappedf(l.z, 0.1))


## Base and yard metres: the base this is about, or the nearest one when he is far from it.
static func _where(at: Vector3) -> String:
	var site: int = _site
	var sites: Array = _so.globe.sites
	for k: int in sites.size():
		var d: float = (sites[k]["transform"] as Transform3D).origin.distance_to(at)
		if d + 200.0 < (sites[site]["transform"] as Transform3D).origin.distance_to(at):
			site = k
	var l: Vector3 = (sites[site]["transform"] as Transform3D).affine_inverse() * at
	return "%s (%.1f, %.1f) %.1f m up" % [HubPlan.hub_name(_so.sites.sm.planet_id, site), l.x, l.z, _p.sphere.altitude(at)]


static func _flat(v: Vector3) -> Vector3:
	return WalkOpening._flat(v)


static func _stand(pos: Vector3, up_m: float = 0.0) -> void:
	WalkOpening._release_all()
	_p.place_on_sphere(_so.globe.terrain.ground(pos.normalized()), _p.forward())
	if up_m > 0.05:
		_p.global_position += _p.up() * up_m
	_last = _p.global_position
	_t.clear()


# --- What must never happen ----------------------------------------------------------------------

static func _fault(kind: String, more: String = "") -> void:
	var at: Vector3 = _p.global_position
	var key: String = "%s %d %s" % [kind, _site, str((_yard(at) / 2.0).round())]
	if _seen_bad.has(key):
		return
	_seen_bad[key] = true
	var line: String = "%s: %s, while %s%s" % [kind, _where(at), _doing, "" if more == "" else ", " + more]
	_bad.append(line)
	print("%s BAD %s" % [TAG, line])


static func _lasts(kind: String, on: bool, dt: float, limit: float) -> bool:
	_t[kind] = float(_t.get(kind, 0.0)) + dt if on else 0.0
	if float(_t[kind]) < limit:
		return false
	_t[kind] = -20.0
	return true


static func _watch() -> void:
	if not _watching or not is_instance_valid(_p) or not _p.is_inside_tree():
		return
	var dt: float = WalkOpening._tick_s()
	var at: Vector3 = _p.global_position
	if not at.is_finite():
		_fault("position is not a number")
		return
	var m: SphereMotor = _p.sphere_motor
	var moved: float = at.distance_to(_last)
	if _p.rescues != _rescued:
		_rescued = _p.rescues
		_lifts.append("%s -> %s, while %s, held by %s" % [_where(_last), _where(at), _doing, _held])
		print("%s lift %s" % [TAG, _lifts[-1]])
	elif moved > 2.5 + m.hv.length() * dt * 2.0:
		_fault("thrown", "%.1f m in one tick, from %s" % [moved, _where(_last)])
	else:
		_walked += moved
	_last = at
	if Engine.get_physics_frames() % 6 == 0 and not m.hits.is_empty():
		_held = _touching()
	var alt: float = _p.sphere.altitude(at)
	if _lasts("under the ground", alt < m.ride_height - 0.3, dt, 0.3):
		_fault("under the ground", "%.2f m" % alt)
	if float(GameState.stats.get("fell_through", 0)) != _fell:
		_fell = float(GameState.stats.get("fell_through", 0))
		_fault("fell through the ground")
	if _lasts("in water", _p._water_at(at) and not _p.can_hover_water() and m.grounded and not _doing in ["sled", "far"], dt, 0.5):
		_fault("in water on foot")
	if _lasts("in the air", not m.grounded, dt, 5.0):
		_fault("hanging in the air", "held by " + _touching())
	if _lasts("no controls", not WalkOpening._input_on() or _tree.paused, dt, 60.0):
		_fault("no controls for a minute")
	if Engine.get_physics_frames() % 5 == 0 and _lasts("inside", _inside_of() != "", dt * 5.0, 0.6):
		_fault("inside something solid", _inside_of())
	if Engine.get_physics_frames() % 10 == 0 and _p.prompt != "":
		_found(_p.prompt, "")


## A slimmer Lumi (0.35 m each way) that still meets something is one who stands in it.
static func _inside_of() -> String:
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new()
		var c := CylinderShape3D.new()
		c.radius = 0.35
		c.height = 0.6
		_q.shape = c
		_q.collision_mask = PhysLayers.SOLID
	_q.exclude = [_p.get_rid()]
	_q.transform = _p.global_transform.translated_local(Vector3(0, 0.8, 0))
	for h: Dictionary in _p.get_world_3d().direct_space_state.intersect_shape(_q, 4):
		var co := h["collider"] as Node
		if co != null and not co.is_in_group("ground"):
			return _path(co)
	return ""


static func _path(n: Node) -> String:
	var e: PackedStringArray = str(n.get_path()).split("/")
	return "/".join(e.slice(maxi(3, e.size() - 4)))


static func _touching() -> String:
	var out: Dictionary = {}
	for h: KinematicCollision3D in _p.sphere_motor.hits:
		if h.get_collider() is Node:
			var cs := h.get_collider_shape() as Node3D
			var y: Vector2 = _yard(cs.global_position if cs else (h.get_collider() as Node3D).global_position)
			out["%s at (%.1f, %.1f)" % [_path(h.get_collider() as Node), y.x, y.y]] = true
	return "nothing" if out.is_empty() else ", ".join(PackedStringArray(out.keys()))


static func _found(t: String, _kind: String = "") -> void:
	var k: String = t.replace("\n", " ").left(60)
	if not _watching or _finds.has(k):
		return
	_finds[k] = _walked
	_empty.append([_walked - _find_at, _where(_p.global_position), k])
	_find_at = _walked


# --- Can he get away from here? --------------------------------------------------------------------

## The eight directions, each `secs` long, hopping or not. How far he got at the most.
static func _leave(from: Vector3, hop: bool, secs: float, far: float = LEFT_M) -> float:
	var best: float = 0.0
	for c: Array in COMBOS:
		for a: String in c:
			WalkOpening._hold_action(a, true)
		var n: int = maxi(2, int(secs / WalkOpening._tick_s()))
		for k: int in n:
			if hop:
				WalkOpening._hold_action("jump", int(k * WalkOpening._tick_s() / 0.35) % 2 == 0)
			await WalkOpening._frames(1)
			best = maxf(best, _flat(_p.global_position - from).length())
			if best >= far:
				break
		WalkOpening._release_all()
		if best >= far:
			return best
	return best


## True when he gets away by himself. `report`: say how it went even then.
static func _try_spot(pos: Vector3, what: String, report: bool = false, up_m: float = 0.0, far: float = LEFT_M) -> bool:
	_stand(pos, up_m)
	await WalkOpening._close_cd_prompt()
	await WalkOpening._secs(0.3)
	var at: Vector3 = _p.global_position
	var lifts: int = _p.rescues
	var longer: float = far / LEFT_M
	var foot: float = await _leave(at, false, 0.7 * longer, far)
	if foot >= far:
		if report:
			print("%s %s %s: walks away" % [TAG, what, _where(at)])
		return true
	var hopped: float = await _leave(at, true, 1.2 * longer, far)
	if hopped >= far:
		if report:
			print("%s %s %s: hops away (%.1f m on foot)" % [TAG, what, _where(at), foot])
		return true
	var held: String = _touching()
	var t0: float = WalkOpening._gt()
	var got: float = 0.0
	while WalkOpening._gt() - t0 < TRY_S * longer and got < far:
		var cam: Node = _p.sphere_cam
		if cam != null and cam.has_method("add_yaw"):
			cam.call("add_yaw", PI / 8.0)  # a player looks round
		got = await _leave(at, false, 0.5 * longer, far)
		if got < far:
			got = await _leave(at, true, 0.8 * longer, far)
	var s: float = WalkOpening._gt() - t0
	if _p.rescues > lifts:
		print("%s %s %s: shut in, lifted out after %.0f s more; held by %s" % [TAG, what, _where(at), s, held])
	elif got >= far:
		print("%s %s %s: only out after %.0f s of trying; held by %s" % [TAG, what, _where(at), s, held])
	else:
		_stand(at, up_m)
		_fault("NO WAY OUT and no lift", "%.1f m in %.0f s, %s; held by %s" % [got, s, what, held])
	return false


# --- The map of a base -----------------------------------------------------------------------------

## What a walk and a hop get to (JumpReach, half-metre steps), from the pad.
static func _reach_map() -> Dictionary:
	var p: SitePrefab = _so.sites.sm.prefab(_site)
	var r: float = DevHooks.get_f("explore-r", 70.0)
	var jr := JumpReach.new(_p.get_world_3d().direct_space_state, _so.globe.terrain, _so.globe.field, p.global_transform, r)
	var l: Vector3 = p.anchor_local("rocket_pad").origin
	var start: Vector2 = TargetAudit._free_start(jr, Vector2(l.x, l.z))
	var res: Dictionary = jr.run(start)
	for line: String in JumpReach.report("%s %s" % [TAG, _name], res):
		print(line)
	var c: int = jr.cell_of(start.x, start.y)
	if res.has("error"):
		return {"jr": jr, "hop": {}, "walk": {}, "res": res}
	var node: int = c * JumpReach.MAX_LV + jr.levels(c).size() - 1
	return {"jr": jr, "hop": jr._flood(node, JumpReach.GENEROUS), "walk": jr._flood(node, JumpReach.WALK), "res": res}


## How much of the way round his middle is shut by what stands within TIGHT_R: the widest open angle, in degrees.
static func _open_deg(pos: Vector3, up: Vector3, r: float) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = 0.85
	q.shape = c
	q.exclude = [_p.get_rid()]
	q.collision_mask = _p.collision_mask & ~PhysLayers.CUBE
	var f: Basis = SphereGrid.frame(up)
	q.transform = Transform3D(f, pos + up * (0.3 + 0.425))
	var ways: Array[float] = []
	var pts: Array[Vector3] = _p.get_world_3d().direct_space_state.collide_shape(q, 24)
	for k: int in range(1, pts.size(), 2):
		var d: Vector3 = pts[k] - pos
		if absf(d.dot(f.x)) + absf(d.dot(f.z)) > 0.05:
			ways.append(atan2(d.dot(f.z), d.dot(f.x)))
	if ways.size() < 2:
		return 360.0
	ways.sort()
	var gap: float = ways[0] + TAU - ways[-1]
	for k: int in range(1, ways.size()):
		gap = maxf(gap, ways[k] - ways[k - 1])
	return rad_to_deg(gap)


## In the middle of a gap just his own width: which way and how far that is from pos, and the gap.
## [] when nothing within TIGHT_R faces something else across him, or there is more room than that.
static func _gap(pos: Vector3, up: Vector3) -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CylinderShape3D.new()
	c.radius = TIGHT_R
	c.height = 0.85
	q.shape = c
	q.exclude = [_p.get_rid()]
	q.collision_mask = PhysLayers.SOLID
	q.transform = Transform3D(SphereGrid.frame(up), pos + up * 0.725)
	var ways: Array[Vector3] = []
	var pts: Array[Vector3] = _p.get_world_3d().direct_space_state.collide_shape(q, 24)
	for k: int in range(1, pts.size(), 2):
		var d: Vector3 = (pts[k] - pos).slide(up)
		if d.length() > 0.05:
			ways.append(d)
	var best: Array = []
	for a: Vector3 in ways:
		for b: Vector3 in ways:
			if a.normalized().dot(b.normalized()) < -0.9:
				var w: float = a.length() + b.length()
				if w > 0.98 and w < 1.12 and (best.is_empty() or w < float(best[1])):
					best = [(a + b) * 0.5, w]
	return best


static func _tight(map: Dictionary) -> void:
	var jr: JumpReach = map["jr"]
	var spots: Array = []  # [open degrees, place, height]
	var inv: Transform3D = _so.sites.sm.prefab(_site).global_transform.affine_inverse()
	var gaps: int = 0
	for node: int in map["hop"]:
		@warning_ignore("integer_division")
		var l: Vector2 = jr.local_of(node / JumpReach.MAX_LV)
		var h: float = jr.height_of(node)
		for o: Vector2 in [Vector2.ZERO, Vector2(0.25, 0), Vector2(0, 0.25), Vector2(0.25, 0.25)]:
			var g: Vector3 = _world(l + o)
			var up: Vector3 = g.normalized()
			var gap: Array = _gap(g + up * h, up)
			if not gap.is_empty():
				var mid: Vector3 = inv * (g + (gap[0] as Vector3))
				spots.append([-float(1.2 - gap[1]), Vector2(mid.x, mid.z), h])
				gaps += 1
			var deg: float = _open_deg(g + up * h, up, TIGHT_R)
			if deg < 200.0 and _open_deg(g + up * h, up, 0.45) > 359.0:
				spots.append([deg, l + o, h])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var done: Array[Vector3] = []
	var shut: int = 0
	var reach: TargetReach = TargetReach.for_world(_so.w, true, _p)
	for s: Array in spots:
		var key := Vector3((s[1] as Vector2).x, s[2], (s[1] as Vector2).y)
		if done.any(func(d: Vector3) -> bool: return d.distance_squared_to(key) < (0.36 if float(s[0]) > 0.0 else 0.04)):
			continue
		done.append(key)
		# A closed yard bigger than two metres: out means out of it.
		var closed: bool = float(s[2]) < 0.45 and reach.shut_in_close(_world(s[1]), _p._junk_node(), false)
		if closed:
			print("%s %s: (%.1f, %.1f) is shut in" % [TAG, _name, (s[1] as Vector2).x, (s[1] as Vector2).y])
		if not await _try_spot(_world(s[1]), "tight", closed, s[2], 7.0 if closed else LEFT_M):
			shut += 1
	print("%s %s: %d tight spots tried of %d found (%d in gaps his own width), %d hold him" % [TAG, _name, done.size(), spots.size(), gaps, shut])


static func _pockets(map: Dictionary) -> void:
	var jr: JumpReach = map["jr"]
	var reach: TargetReach = TargetReach.for_world(_so.w, true, _p)
	var shut: Array[int] = []
	for c: int in jr.n * jr.n:
		var l: Vector2 = jr.local_of(c)
		if not jr._in_disc(c) or jr.levels(c).is_empty() or jr.height_of(c * JumpReach.MAX_LV + jr.levels(c).size() - 1) > 0.1:
			continue
		if reach.shut_in_close(_world(l), _p._junk_node(), false):
			shut.append(c * JumpReach.MAX_LV + jr.levels(c).size() - 1)
	var held: int = 0
	var rooms: Array = jr._clusters(shut)
	for e: Array in rooms:
		var at: int = -1
		var hop: bool = false
		for node: int in shut:
			@warning_ignore("integer_division")
			var d: float = jr.local_of(node / JumpReach.MAX_LV).distance_to(e[1])
			if d < 0.36 + sqrt(float(e[0])) * 0.5:
				hop = hop or (map["hop"] as Dictionary).has(node)
				@warning_ignore("integer_division")
				if at < 0 or d < jr.local_of(at / JumpReach.MAX_LV).distance_to(e[1]):
					at = node
		if at < 0:
			continue
		@warning_ignore("integer_division")
		var l: Vector2 = jr.local_of(at / JumpReach.MAX_LV)
		print("%s %s: closed ground at (%.1f, %.1f), %.1f m2, %s" % [TAG, _name, l.x, l.y, int(e[0]) * 0.25, "a hop gets in" if hop else "no walk or hop gets in"])
		if not await _try_spot(_world(l), "closed", true, 0.0, maxf(3.0, 1.5 + sqrt(float(e[0]) * 0.5))):
			held += 1
	print("%s %s: %d closed patches, %d hold him" % [TAG, _name, rooms.size(), held])


static func _tops(map: Dictionary) -> void:
	var jr: JumpReach = map["jr"]
	var done: Array[Vector3] = []
	var shut: int = 0
	for node: int in map["hop"]:
		var h: float = jr.height_of(node)
		if h < 0.3 or (map["walk"] as Dictionary).has(node):
			continue
		@warning_ignore("integer_division")
		var l: Vector2 = jr.local_of(node / JumpReach.MAX_LV)
		var key := Vector3(l.x, h, l.y)
		if done.any(func(d: Vector3) -> bool: return d.distance_squared_to(key) < 2.25):
			continue
		done.append(key)
		if not await _try_spot(_world(l), "on top", false, h):
			shut += 1
	for e: Array in (map["res"] as Dictionary).get("traps", []):
		if not await _try_spot(_world(e[1]), "one-way (%d cells)" % int(e[0]), true, float(e[2]), maxf(LEFT_M, 1.5 + sqrt(float(e[0])))):
			shut += 1
	print("%s %s: %d tops and one-way spots tried, %d hold him" % [TAG, _name, done.size(), shut])


## Along the nodes from the pad (or back to it) with the keys. Metres short at the end, 0 when he got there.
static func _follow(path: Array[Vector2]) -> float:
	var i: int = 0
	var still: float = 0.0
	var best: float = INF
	while i < path.size():
		var to: Vector3 = _flat(_world(path[i]) - _p.global_position)
		if to.length() < 0.6 or (i + 1 < path.size() and _flat(_world(path[i + 1]) - _p.global_position).length() < to.length()):
			i += 1
			best = INF
			still = 0.0
			continue
		if to.length() < best - 0.05:
			best = to.length()
			still = 0.0
		_steer(to)
		WalkOpening._hold_action("jump", still > 0.5 and int(still / 0.3) % 2 == 0)
		await WalkOpening._frames(1)
		still += WalkOpening._tick_s()
		if still > 4.0:
			WalkOpening._release_all()
			return _flat(_world(path[-1]) - _p.global_position).length()
	WalkOpening._release_all()
	return 0.0


static func _steer(to: Vector3) -> void:
	var cam: Node = _p.sphere_cam
	var fr: Basis = cam.get("frame") if cam and "frame" in cam else _p.global_basis
	var x: float = to.dot(fr.x)
	var z: float = to.dot(fr.z)
	var n: float = maxf(absf(x), absf(z))
	WalkOpening._hold_action("move_right", x > n * 0.4)
	WalkOpening._hold_action("move_left", x < -n * 0.4)
	WalkOpening._hold_action("move_back", z > n * 0.4)
	WalkOpening._hold_action("move_forward", z < -n * 0.4)


static func _inside(map: Dictionary) -> void:
	var jr: JumpReach = map["jr"]
	var walk: Dictionary = map["walk"]
	var space: PhysicsDirectSpaceState3D = _p.get_world_3d().direct_space_state
	var roofed: Array[int] = []
	for node: int in walk:
		if jr.height_of(node) > 0.6:
			continue
		@warning_ignore("integer_division")
		var g: Vector3 = _world(jr.local_of(node / JumpReach.MAX_LV))
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(g + g.normalized() * 1.6, g + g.normalized() * 14.0, PhysLayers.SOLID, [_p.get_rid()])).is_empty():
			roofed.append(node)
	var rooms: Array = jr._clusters(roofed)
	var ok: int = 0
	var tried: int = 0
	for e: Array in rooms:
		if int(e[0]) * JumpReach.STEP * JumpReach.STEP < 3.0:
			continue
		var goal: int = -1
		var near: float = INF
		for node: int in roofed:
			@warning_ignore("integer_division")
			var d: float = jr.local_of(node / JumpReach.MAX_LV).distance_to(e[1])
			if d < near:
				near = d
				goal = node
		var path: Array[Vector2] = []
		while goal >= 0:
			@warning_ignore("integer_division")
			path.push_front(jr.local_of(goal / JumpReach.MAX_LV))
			goal = int(walk[goal])
		tried += 1
		_stand(_world(path[0]))
		await WalkOpening._secs(0.4)
		var short: float = await _follow(path)
		if short > 1.5:
			print("%s %s: under the roof at (%.1f, %.1f), %d m2: %.1f m short on the way in, at %s, held by %s" % [TAG, _name, (e[1] as Vector2).x, (e[1] as Vector2).y, int(int(e[0]) * 0.25), short, _where(_p.global_position), _touching()])
			await _wedged("on the way in")
			continue
		path.reverse()
		short = await _follow(path)
		if short > 1.5:
			print("%s %s: under the roof at (%.1f, %.1f): %.1f m short on the way back, at %s, held by %s" % [TAG, _name, (e[1] as Vector2).x, (e[1] as Vector2).y, short, _where(_p.global_position), _touching()])
			await _wedged("on the way back")
			continue
		ok += 1
	print("%s %s: %d places under a roof, %d walked in and back" % [TAG, _name, tried, ok])


## He stopped here with the keys down: only a corner, or is he stuck?
static func _wedged(what: String) -> bool:
	var at: Vector3 = _p.global_position
	var up_m: float = maxf(_p.sphere.altitude(at) - _p.sphere_motor.ride_height, 0.0)
	var lifts: int = _p.rescues
	if await _leave(at, false, 0.7) >= LEFT_M or await _leave(at, true, 1.2) >= LEFT_M or _p.rescues > lifts:
		return false
	return not await _try_spot(at, "stopped " + what, true, up_m)


## What stands there without being drawn. Cars, tipped bins and sign posts are drawn in batches whose
## places a run without a screen can't read back: those are taken from the town's own lists.
static func _solid(p: SitePrefab) -> void:
	var frame := Transform3D(p.global_basis.orthonormalized(), p.global_position)
	var r: Dictionary = (load("res://tools/art_guard.gd") as GDScript).call("_mesh_collider_audit", _so, frame)
	var drawn: Array[Vector2] = []
	for f: Node in p.find_children("*", "", true, false):
		if not f is StreetFurniture:
			continue
		var to: Transform3D = frame.affine_inverse() * (f as Node3D).global_transform
		for car: Dictionary in f.get("_parking").cars:
			var o: Vector3 = to * (car["upright"] as Transform3D).origin
			drawn.append(Vector2(o.x, o.z))
		for b: Dictionary in f.get("_litter"):
			var o2: Vector3 = to * ((b.get("bin", b["bag"]) as Transform3D).origin)
			drawn.append(Vector2(o2.x, o2.z))
	for w: Dictionary in r["walls"]:
		var at := Vector2(w["at"][0], w["at"][1])
		var size: Array = w["size"]
		if drawn.any(func(d: Vector2) -> bool: return d.distance_to(at) < 0.7) or (float(size[0]) <= 0.2 and float(size[2]) <= 0.2):
			continue
		print("%s %s: solid and not drawn: %s at (%.1f, %.1f), %s" % [TAG, _name, w["key"], at.x, at.y, str(size)])


# --- Water ----------------------------------------------------------------------------------------

static func _shore() -> void:
	var f: SphereField = _so.globe.field
	var c0: Vector3 = _so.sites.sm.pad_xf(_site).origin
	var r: float = DevHooks.get_f("explore-shore-r", 420.0 if _site == 0 else 150.0)  # the Wend runs 350 m from the first yard
	var edges: Array[Vector3] = []
	for c: int in f.grid.cells_within(c0.normalized(), r):
		if f.is_water(c):
			continue
		for nb: int in f.grid.neighbors(c):
			if f.is_water(nb):
				edges.append(_so.globe.terrain.ground((f.grid.center(c) + f.grid.center(nb)).normalized() * 1.0))
	var tried: int = 0
	@warning_ignore("integer_division")
	var skip: int = maxi(1, edges.size() / 150)
	for ei: int in range(0, edges.size(), skip):
		var e: Vector3 = edges[ei]
		var out: Vector3 = Vector3.ZERO
		var dry := Vector3.INF
		for k: int in 16:  # a dry place beside this edge, and which way the water lies
			var d: Vector3 = SphereGrid.frame(e.normalized()).x.rotated(e.normalized(), TAU * k / 16.0)
			if _p._water_at(e + d * 2.0):
				out += d
			elif dry == Vector3.INF and TargetReach.for_world(_so.w, true, _p).is_free((e + d * 2.0).normalized()):
				dry = e + d * 2.0
		if dry == Vector3.INF or out.length() < 0.1:
			continue
		tried += 1
		_stand(dry)
		await WalkOpening._secs(0.3)
		var at: Vector3 = _p.global_position
		for k: int in 20:
			_steer(out)
			WalkOpening._hold_action("jump", k % 6 == 3)
			WalkOpening._hold_action("boost", k > 10)
			await WalkOpening._secs(0.1)
		WalkOpening._release_all()
		await WalkOpening._secs(0.4)
		if _p._water_at(_p.global_position) and not _p.can_hover_water():
			_fault("keys took him into the water", "from %s" % _where(at))
		at = _p.global_position
		if await _leave(at, false, 1.0, 3.0) < 3.0 and await _leave(at, true, 1.2, 3.0) < 3.0:
			await _wedged("at the water")
	print("%s %s: %d of %d shore edges within %.0f m pushed at" % [TAG, _name, tried, edges.size(), r])


# --- Wandering ------------------------------------------------------------------------------------

static func _roam(secs: float, sled: HoverSled = null) -> void:
	var been: Dictionary = {}
	var r: float = DevHooks.get_f("explore-r", 70.0)
	var t0: float = WalkOpening._gt()
	var off_at: float = t0 + 15.0
	var stops: int = 0
	var gave_up: int = 0
	var goals: int = 0
	var cell: float = 5.0
	while WalkOpening._gt() - t0 < secs:
		await WalkOpening._close_cd_prompt()
		if not WalkOpening._input_on():
			await WalkOpening._wait(WalkOpening._input_on, 60.0)
		var here: Vector2 = _yard(_p.global_position)
		if here.length() > r + 60.0:
			_stand(_world(Vector2.ZERO) + Vector3.ONE)
			here = _yard(_p.global_position)
		var to := Vector2.INF
		for k: int in 40:
			var q: Vector2 = here + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(6.0, 30.0)
			if q.length() < r and not been.has(Vector2i((q / cell).floor())):
				to = q
				break
		if to == Vector2.INF:
			to = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * r
		been[Vector2i((to / cell).floor())] = true
		goals += 1
		var best: float = INF
		var still: float = 0.0
		var tries: int = 0
		while tries < 5:
			var d: Vector3 = _flat(_world(to) - _p.global_position)
			if d.length() < 1.2:
				break
			been[Vector2i((_yard(_p.global_position) / cell).floor())] = true
			if d.length() < best - 0.3:
				best = d.length()
				still = 0.0
			else:
				still += WalkOpening._tick_s()
			_steer(d)
			WalkOpening._hold_action("boost", d.length() > 12.0 and tries == 0)
			WalkOpening._hold_action("jump", sled == null and still > 0.4 and int(still / 0.3) % 2 == 1)
			await WalkOpening._frames(1)
			if still < 1.6:
				continue
			# As a player: on, over, then round it one way or the other.
			tries += 1
			stops += 1
			var from: Vector3 = _p.global_position
			_steer(d.rotated(from.normalized(), (1.0 if _rng.randf() < 0.5 else -1.0) * PI * _rng.randf_range(0.4, 0.8)))
			await WalkOpening._secs(_rng.randf_range(0.5, 1.6))
			WalkOpening._release_all()
			still = 0.0
			best = INF
			if _flat(_p.global_position - from).length() < 0.4:
				if sled != null and sled.mounted:
					if await _leave(from, false, 0.7) < LEFT_M and await _leave(from, false, 1.5) < LEFT_M:
						await _sled_wedged(sled)
						_stand(_world(Vector2(0, 8)))
				else:
					await _wedged("on a walk")
		if tries >= 5:
			gave_up += 1
		if sled != null and WalkOpening._gt() > off_at:
			off_at = WalkOpening._gt() + 15.0
			await _off_and_on(sled)
	WalkOpening._release_all()
	print("%s %s: %s %.0f s, %.0f m walked so far, %d goals, %d given up, stopped %d times, %d of %d patches of 5 m seen" % [
		TAG, _name, "on the sled" if sled else "on foot", secs, _walked, goals, gave_up, stops, been.size(), int(PI * r * r / cell / cell)])
	_tell_finds()


static func _tell_finds() -> void:
	_empty.append([_walked - _find_at, _where(_p.global_position), "(end)"])
	_empty.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e: Array in _empty.slice(0, 4):
		print("%s %s: %.0f m with nothing new, until %s: %s" % [TAG, _name, e[0], e[1], e[2]])
	print("%s %s: %d different finds: %s" % [TAG, _name, _finds.size(), " | ".join(PackedStringArray(_finds.keys()))])
	_empty.clear()
	_find_at = _walked


# --- The sled -------------------------------------------------------------------------------------

static func _get_sled() -> HoverSled:
	var sled: HoverSled = _so.sites.sled
	if sled == null:
		print("%s no sled in this world" % TAG)
		return null
	if HoverSled.owned_tier() <= 0:
		GameState.upgrades[HoverSled.UPGRADE_ID] = 1
	if not sled.mounted:
		sled.global_transform = Transform3D(_p.global_basis, _p.global_position + _p.global_basis.x * 1.4)
		await WalkOpening._secs(0.3)
		await WalkOpening._tap("interact")
		await WalkOpening._secs(0.3)
	if not sled.mounted:
		print("%s E did not take the sled at %s (prompt: %s)" % [TAG, _where(_p.global_position), _p.prompt])
		sled.mount()
	return sled


## No way on: E, and is he out then?
static func _sled_wedged(sled: HoverSled) -> void:
	var at: Vector3 = _p.global_position
	print("%s the sled finds no way on at %s, held by %s" % [TAG, _where(at), _touching()])
	await WalkOpening._tap("interact")
	await WalkOpening._secs(0.4)
	if sled.mounted:
		_fault("the sled is wedged and E does not get him off", "prompt '%s', held by %s" % [_p.prompt, _touching()])
		return
	if await _try_spot(_p.global_position, "off the wedged sled", true, maxf(_p.sphere.altitude(_p.global_position), 0.0)):
		sled.mount()


static func _off_and_on(sled: HoverSled) -> void:
	WalkOpening._release_all()
	await WalkOpening._secs(1.0)
	if not sled.mounted:
		return
	await WalkOpening._tap("interact")
	await WalkOpening._secs(0.5)
	if sled.mounted:  # E had something else to do here
		return
	var at: Vector3 = _p.global_position
	var wet: bool = _p._water_at(at)
	if not wet and await _leave(at, false, 0.7) < LEFT_M and await _leave(at, true, 1.2) < LEFT_M:
		await _wedged("off the sled")
	var back: Vector3 = sled.global_position
	for k: int in 80:
		if _flat(back - _p.global_position).length() < 1.2:
			break
		_steer(_flat(back - _p.global_position))
		WalkOpening._hold_action("jump", k % 8 == 5)
		await WalkOpening._secs(0.1)
	WalkOpening._release_all()
	await WalkOpening._secs(0.3)
	await WalkOpening._tap("interact")
	await WalkOpening._secs(0.4)
	if not sled.mounted:
		print("%s %s: could not get back on the sled, %.1f m off, at %s, prompt '%s'" % [TAG, _name, _p.global_position.distance_to(sled.global_position), _where(_p.global_position), _p.prompt])
		await _get_sled()


static func _sled(secs: float) -> void:
	_stand(_world(Vector2(0, 8)))
	await WalkOpening._secs(0.5)
	var sled: HoverSled = await _get_sled()
	if sled == null:
		return
	await _roam(secs, sled)
	if sled.mounted:
		await _off_and_on(sled)
	if sled.mounted:
		sled.dismount()


# --- Out between the bases ------------------------------------------------------------------------

static func _far(next: int) -> void:
	var goal: Vector3 = _so.sites.sm.pad_xf(next).origin
	_stand(_world(Vector2(0, 8)))
	await WalkOpening._secs(0.5)
	var sled: HoverSled = await _get_sled()
	if sled == null:
		return
	_finds.clear()
	_empty.clear()
	_find_at = _walked
	var total: float = _p.global_position.normalized().angle_to(goal.normalized()) * _so.globe.terrain.R
	var stop_at: float = _walked + 200.0
	var from_m: float = _walked
	var t0: float = WalkOpening._gt()
	var still: float = 0.0
	var best: float = INF
	while WalkOpening._gt() - t0 < 400.0:
		var left: float = _p.global_position.normalized().angle_to(goal.normalized()) * _so.globe.terrain.R
		if left < 60.0:
			break
		if left < best - 1.0:
			best = left
			still = 0.0
		else:
			still += WalkOpening._tick_s()
		_steer(_flat(goal - _p.global_position))
		WalkOpening._hold_action("boost", true)
		await WalkOpening._frames(1)
		if still > 2.0:
			still = 0.0
			best = INF
			var at: Vector3 = _p.global_position
			_steer(_flat(goal - at).rotated(at.normalized(), (1.0 if _rng.randf() < 0.5 else -1.0) * PI * 0.55))
			await WalkOpening._secs(1.5)
			if _flat(_p.global_position - at).length() < 0.4 and await _leave(at, false, 0.7) < LEFT_M:
				await _sled_wedged(sled)
				_stand(at + _p.global_basis.z * 8.0)
		if _walked > stop_at:
			stop_at = _walked + 200.0
			if not _p._water_at(_p.global_position):
				await _off_and_on(sled)
	WalkOpening._release_all()
	print("%s %s to %s: %.0f m apart, %.0f m ridden and walked in %.0f s, %.0f m left" % [TAG, _name, HubPlan.hub_name(_so.sites.sm.planet_id, next), total,
		_walked - from_m, WalkOpening._gt() - t0, _p.global_position.normalized().angle_to(goal.normalized()) * _so.globe.terrain.R])
	_tell_finds()
	if sled.mounted:
		sled.dismount()
