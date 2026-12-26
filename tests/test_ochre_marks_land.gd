extends GutTest
## Ochre's clean marks (data/planets/ochre/marks.json) in the real game on the real Ochre: every one is planned while
## the planet is built, stands on ground that nothing else has, has its moment at its share, and a save in the middle
## keeps them. One game for all of it, in order. Everything is in a scratch save folder, never the player's.

const PLANET: String = "ochre"
const FAST: float = 6.0       # the moments play this much faster
const OVER_M: float = 0.7     # what rises higher than this over a mark's ground stands in its way
const LEVELS: Array = [[2, 0.2], [4, 0.8]]  # a base as Lumi wakes it, and later: [level, restored]

## Stands in for the director while a mark plans, and writes down the ground it asks for.
class Spy extends CleanMarks:
	var got: Array = []
	func keep_free(key: String, xf: Transform3D, half: Vector2) -> void:
		got.append([key, xf, half])

var _keep: Array
var _args: Dictionary
var _state: Dictionary
var _world: Node3D
var _marks: CleanMarks
var _sites: OrbitSites
var _lumi: Patch


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, PlanetCfg.current, Economy.planet["name"]]
	_state = GameState.to_dict()
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args.erase("fresh")
	SaveManager.dev_dir = "ochre_marks_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.enabled = true
	SaveManager.damage_notice = ""


func after_each() -> void:
	Engine.time_scale = 1.0


func after_all() -> void:
	await _close()
	SaveManager.enabled = false
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.damage_notice = ""
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	PlanetCfg.use_planet(_keep[7])
	Economy.planet["name"] = _keep[8]
	GameState.from_dict(_state)
	SteamService.detach()


## A new world on Ochre, as after the first flight there (CradleMode, --planet-start).
func _land_on_ochre() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Homeward.make_planet_world(Homeward.planet_index(PLANET))
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	CradleMode.profile["unlocked"] = true
	CradleMode.apply_current()
	CradleMode.prepare_new_world_state({"rocket_tier": 1})
	GameState.orbit["rocket_owned"] = true
	GameState.orbit["rocket_site"] = 0


func _open() -> void:
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	await _until(func() -> bool: return _world.get("orbit") != null and _world.get("planet") != null, 240.0)
	for i: int in 10:
		await get_tree().physics_frame
	_marks = CleanMarks.of(_world)
	_marks.set_process(false)  # the test makes its looks round
	_sites = OrbitSites.of(_world)
	_lumi = _world.get("patch") as Patch


func _close() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false


func _until(ok: Callable, most_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(ok.call()):
		if Time.get_ticks_msec() - t0 > most_s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _rows() -> Array:
	return PlanetFiles.read(PLANET, "marks.json")["marks"]


func _at(site: int) -> Array:
	return _marks.marks.values().filter(func(m: CleanMark) -> bool: return m.site() == site)


## Lumi beside the middle of a base, and the base stands.
func _go(site: int) -> bool:
	var xf: Transform3D = _sites.sm.sites[site]["transform"]
	_lumi.place_on_sphere(xf * Vector3(0.0, 1.0, 9.0), -xf.basis.z)
	return await _until(_stands.bind(site), 90.0)


func _stands(site: int) -> bool:
	var p: SitePrefab = _sites.sm.prefab(site)
	return p != null and p.is_built and p.is_inside_tree()


## The ground a mark asks for: [key, its frame, half its size], as it plans it now.
func _ground(m: CleanMark) -> Array:
	var spy := Spy.new()
	m.marks = spy
	m.plan()
	m.marks = _marks
	var got: Array = spy.got
	spy.free()
	return got


# --- In order ----------------------------------------------------------------------------------------

func test_1_every_mark_is_planned_while_the_planet_is_built() -> void:
	_land_on_ochre()
	await _open()
	assert_eq(PlanetCfg.current, PLANET)
	assert_eq(_marks.planet, PLANET)
	assert_eq(_marks.marks.size(), _rows().size(), "none was left out")
	var keys: Array = _sites.so.globe.outskirts_keep_out()._world_keys.keys().map(func(k: Variant) -> String: return str(k))
	for m: CleanMark in _marks.marks.values():
		assert_true(m.get_script().resource_path.ends_with("/marks/%s.gd" % m.id), "%s has its script" % m.id)
		assert_false(m.standing, "%s is still to come" % m.id)
		if m.site() < 0:
			continue
		assert_true(keys.any(func(k: String) -> bool: return k.begins_with("mark_%s_" % m.id)), "%s keeps its ground free of trash" % m.id)
		var at: Variant = m.stand_point()
		assert_true(at is Vector3, "%s says where it stands" % m.id)
		if at is Vector3:
			assert_lt((at as Vector3).distance_to(m.site_xf().origin), CleanMarks.BASE_M, "%s is at its base" % m.id)


func test_2_nothing_else_stands_on_their_ground() -> void:
	for site: int in _sites.sm.sites.size():
		var here: Array = _at(site)
		if here.is_empty():
			continue
		assert_true(await _go(site), "base %d is built" % site)
		var all_levels: Array = _kept_for_others(site)
		for lv: Array in LEVELS:
			_sites.sm.prefab(site).set_state(lv[0], lv[1])
			await _until(_stands.bind(site), 60.0)
			for k: int in 3:
				await get_tree().physics_frame
			var kept: Array = all_levels + await _yard_ground(site)
			for m: CleanMark in here:
				if m.id == "wheel_seats":
					_check_boarding_place(m)
				for g: Array in _ground(m):
					_check_ground("%s (%s) at level %d" % [m.id, g[0], lv[0]], g[1], g[2], kept)
		assert_true(await _until(func() -> bool: return _sites._late_q.is_empty(), 30.0), "what lay there moves off, a few hexes a frame")
		assert_eq(_sites.keep_out_junk(120.0), 0, "base %d: no trash on ground that is kept free" % site)
	_marks_apart()


## No wall, no machine, no road, no race and nothing of another's on this ground, and it is dry.
func _check_boarding_place(mark: CleanMark) -> void:
	var pre: SitePrefab = _sites.sm.prefab(mark.site())
	var found: bool = false
	for n: Node in pre.find_children("Wheel", "Node3D", true, false):
		if not n is OchreMotion or n.is_queued_for_deletion():
			continue
		var axle := n as Node3D
		var board: Vector3 = axle.global_position + axle.global_basis.z.normalized() * 8.2
		var offset: Vector3 = board - (mark.stand_point() as Vector3)
		assert_lt(offset.slide(mark.site_xf().basis.y.normalized()).length(), 0.35, "boarding spot at the woken wheel")
		found = true
	assert_true(found, "a working wheel on this level")


func _check_ground(what: String, xf: Transform3D, half: Vector2, kept: Array) -> void:
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var worst: float = 0.0
	var at := Vector2.ZERO
	var nx: int = maxi(ceili(half.x * 2.0), 1)
	var nz: int = maxi(ceili(half.y * 2.0), 1)
	for ix: int in nx + 1:
		for iz: int in nz + 1:
			var q := Vector2(lerpf(-half.x, half.x, float(ix) / nx), lerpf(-half.y, half.y, float(iz) / nz))
			var p: Vector3 = xf * Vector3(q.x, 0.0, q.y)
			var up: Vector3 = p.normalized()
			assert_ne(int(_sites.sm.cells.state[_sites.sm.grid.cell_at(up)]), 5, "%s is dry" % what)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + up * 30.0, p - up * 2.0, PhysLayers.SOLID))
			var h: float = ((hit["position"] as Vector3) - p).dot(up) if not hit.is_empty() else 0.0
			if h > worst:
				worst = h
				at = q
	var local: Vector3 = _local(xf.origin)
	assert_lt(worst, OVER_M, "%s, %.1f %.1f in the base: something %.1f m high stands %.1f %.1f from its middle" % [what, local.x, local.z, worst, at.x, at.y])
	for k: Array in kept:
		assert_gt(Hinterland.rect_gap(xf, half * 2.0, k[1], k[2]), 0.0, "%s, %.1f %.1f in the base: on the ground of %s" % [what, local.x, local.z, k[0]])


func _local(p: Vector3) -> Vector3:
	var best := Vector3.INF
	for s: Dictionary in _sites.sm.sites:
		var q: Vector3 = (s["transform"] as Transform3D).affine_inverse() * p
		if q.length() < best.length():
			best = q
	return best


## Everything flat that others have at a base: [what, frame, size].
func _kept_for_others(site: int) -> Array:
	var out: Array = []
	var home: Transform3D = _sites.sm.sites[site]["transform"]
	var level: float = home.origin.length()
	var land: OchreHinter = _world.find_children("*", "OchreHinter", true, false)[0]
	land._finish_plan()
	for road: PackedVector3Array in land.roads:
		for i: int in road.size() - 1:
			var first: Vector3 = road[i] * level
			var last: Vector3 = road[i + 1] * level
			var mid: Vector3 = (first + last) * 0.5
			if mid.distance_to(home.origin) >= 150.0 or first.is_equal_approx(last):
				continue
			var up: Vector3 = mid.normalized()
			var along: Vector3 = (last - first).slide(up).normalized()
			var strip := Transform3D(Basis(up.cross(along), up, along), mid)
			out.append(["a road", strip, Vector2(OchreHinter.ROAD_W, first.distance_to(last))])
	var hub: Dictionary = HubPlan.entry(PLANET, site)
	var towns: Dictionary = TownEvenings.cfg(PLANET).get("towns", {})
	var places: Array = (towns.get(str(hub.get("id", "")), {}) as Dictionary).get("at", [])
	for pos: Array in places:
		var party: Transform3D = home.translated_local(Vector3(float(pos[0]), 0, float(pos[1])))
		out.append(["an evening", party, OchreSites.evening_ground(hub).size])
	var races := _world.get_node_or_null("Races") as Races
	assert_not_null(races)
	for def: Dictionary in races.defs:
		var way: Races.Way = races.way_of(def["id"])
		for n: int in range(0, int(way.length_m()), 3):
			if (way.at(n) * level).distance_to(home.origin) < 150.0:
				out.append(["the race %s" % def["id"], Transform3D(home.basis, way.at(n) * level), Vector2.ONE * Races.CLEAR_M * 2.0])
		if races.board_xf(def).origin.distance_to(home.origin) < 150.0:
			out.append(["the board of %s" % def["id"], races.board_xf(def), Vector2.ONE * 3.0])
	for m: OchreMoment in (_world.find_children("*", "OchreMoments", true, false)[0] as OchreMoments).moments.values():
		if m.id == "camps":
			continue  # out along the roads; it picks its places by what is free, the marks' ground is not
		for g: Array in _moment_ground(m):  # the photo spots are at six bases
			if (g[0] as Transform3D).origin.distance_to(home.origin) < 150.0:
				out.append(["the side moment %s" % m.id, g[0], g[1]])
	if site == 0:
		var hall: Rect2 = Museum.ground(PLANET)
		out.append(["the Museum", home * Transform3D(Basis(), Vector3(hall.get_center().x, 0.0, hall.get_center().y)), hall.size])
		out.append(["the start yard", home, Vector2.ONE * YardKeepOut.PAD_HALF_M * 2.0])
		var late: LateWorks = LateWorks.of(_world)
		assert_not_null(late)
		if late != null:
			for d: Dictionary in LateWorks.defs():
				var fr: Transform3D = late.frame_at(d["pos"])
				for plot: Array in LateWorks.plots(d):
					out.append(["the late work %s" % d["id"], Transform3D(fr.basis, fr * (plot[0] as Vector3)), (plot[1] as Vector2) * 2.0])
				out.append(["the board of %s" % d["id"], late.frame_at(d["board"]), Vector2.ONE * 2.0])
	for t: OchreSigns in _world.find_children("*", "OchreSigns", true, false):
		for i: int in t.places.size():
			var half: Vector2 = OchreSigns.TAP_HALF if i == OchreSigns.TAP else OchreSigns.SIGN_HALF
			out.append(["the tap" if i == OchreSigns.TAP else "the painted signs", t.places[i], half * 2.0])
	return out


## The machines of a far base's yard, where they go at the level it has now.
func _yard_ground(site: int) -> Array:
	var out: Array = []
	if site == 0:
		return out
	var home: Transform3D = _sites.sm.sites[site]["transform"]
	var lay: Dictionary = await FarYard.prefab_layout(_sites.sm.prefab(site), _sites.sm.terrain)
	assert_false(lay.is_empty(), "base %d has its yard" % site)
	for k: String in lay:
		if lay[k] is Transform3D:
			out.append(["the yard's %s" % k, home * (lay[k] as Transform3D), Vector2.ONE * FarYard.spot_r(k) * 2.0])
	out.append(["the rocket", _sites.sm.pad_xf(site), Vector2.ONE * FarYard.ROCKET_R * 2.0])
	return out


## What a side moment keeps free, asked again through a land that only writes it down.
func _moment_ground(m: OchreMoment) -> Array:
	var ko: YardKeepOut = m.all.land.keep_out
	var note := YardKeepOut.new()
	note.radius = ko.radius
	m.all.land.keep_out = note
	m.plan()
	m.all.land.keep_out = ko
	var out: Array = []
	var seen: Dictionary = {}
	for list: Array in note._world.values():
		for e: Array in list:
			var key: String = "%s %s" % [e[0], e[1]]
			if seen.has(key):
				continue
			seen[key] = true
			var r: Rect2 = (e[1] as Rect2).grow(-YardKeepOut.FOOT_GROW_M)
			var fr: Transform3D = (e[0] as Transform3D).affine_inverse()
			out.append([Transform3D(fr.basis, fr * Vector3(r.get_center().x, 0.0, r.get_center().y)), r.size])
	return out


func _marks_apart() -> void:
	var all: Array = []
	for m: CleanMark in _marks.marks.values():
		if m.site() >= 0:
			for g: Array in _ground(m):
				all.append([m.id, g[1], (g[2] as Vector2) * 2.0])
	for i: int in all.size():
		for j: int in i:
			if all[i][0] != all[j][0] and (all[i][1] as Transform3D).origin.distance_to((all[j][1] as Transform3D).origin) < 60.0:
				assert_gt(Hinterland.rect_gap(all[i][1], all[i][2], all[j][1], all[j][2]), 0.0, "%s and %s have ground of their own" % [all[i][0], all[j][0]])


# --- Their moments, and a save in the middle ------------------------------------------------------------

## The share reaches a mark: it waits for Lumi, and with him there it stands, plays once and is over.
func _reach(m: CleanMark) -> void:
	var id: String = m.id
	_marks.clock = CleanMarks.SETTLE_S + 1.0
	_marks.note_share(m.pct - 0.002)
	assert_false(_marks.reached(id), "%s: not before its share" % id)
	_marks.note_share(m.pct)
	assert_true(_marks.reached(id), "%s: at its share" % id)
	assert_true(id in (CleanMarks.st()["wait"] as Array), "%s: its moment is to come" % id)
	assert_true(await _go(maxi(m.site(), 0)), "%s: its base is built" % id)
	if id == "wheel_seats":
		var pre: SitePrefab = _sites.sm.prefab(m.site())
		if pre.stage < 2:
			assert_false(_marks._sees(m, _lumi.global_position), "do not spend the reveal on a broken wheel")
			pre.set_state(2, 0.2)
			assert_true(await _until(_stands.bind(m.site()), 60.0))
	assert_true(_marks.can_stand(m), "%s can stand" % id)
	Engine.time_scale = FAST
	_marks._start(m)
	assert_true(m.standing, "%s stands" % id)
	var t: Array = [0.0]
	await _until(func() -> bool:
		var dt: float = get_process_delta_time()
		t[0] += dt
		_marks._play_on(dt)
		m.tend(_lumi.global_position)
		return _marks.playing_id == "", 60.0)
	Engine.time_scale = 1.0
	assert_eq(_marks.playing_id, "", "%s: its moment ends" % id)
	assert_lt(float(t[0]), CleanMarks.MAX_PLAY_S, "%s: by itself" % id)
	assert_true(m.find_children("*", "VisualInstance3D", true, false).size() > 0 or m.site() < 0, "%s: there is something to see" % id)


func test_3_the_first_half_comes_up_step_by_step() -> void:
	assert_eq(CleanMarks.st().get("top", 0.0), 0.0, "nothing was taken as reached")
	_marks.note_share(0.0)
	var all: Array = _marks.marks.values()
	for m: CleanMark in all.slice(0, _half()):
		await _reach(m)


func _half() -> int:
	return ceili(_marks.marks.size() * 0.5)


func test_4_a_save_in_the_middle_keeps_them() -> void:
	var first: Array = _marks.marks.keys().slice(0, _half())
	assert_true(SaveManager.save_game(), "saved")
	await _close()
	SaveManager.enabled = false
	GameState.new_game()
	SaveManager.enabled = true
	assert_false(GameState.flags.has(CleanMarks.STATE), "nothing is left in memory")
	await _open()
	assert_eq(PlanetCfg.current, PLANET, "Continue opens the same planet")
	await _all_stand(first)


## Lumi goes round the bases: these marks stand there, the others do not, and nothing plays.
func _all_stand(ids: Array) -> void:
	for site: int in _sites.sm.sites.size():
		if _at(site).is_empty():
			continue
		assert_true(await _go(site), "base %d is built" % site)
		for k: int in 40:
			_marks._stand_near(_lumi.global_position)
		for m: CleanMark in _at(site):
			assert_eq(m.standing, m.id in ids, "%s %s" % [m.id, "stands" if m.id in ids else "is still to come"])
	assert_eq(_marks.playing_id, "", "without a moment")
	for id: String in ids:
		assert_true(id in (CleanMarks.st()["seen"] as Array), "%s was seen" % id)
		assert_false(id in (CleanMarks.st().get("wait", []) as Array), "%s does not play again" % id)


func test_5_the_second_half_goes_on_from_there() -> void:
	var all: Array = _marks.marks.values()
	for m: CleanMark in all.slice(_half()):
		await _reach(m)
		if m.id == "wheel_seats":
			m.tend(_lumi.global_position)
			assert_true(bool(m.call("_attached")), "working wheel found")
			var anchor := m.get("_use") as Node3D
			assert_true(is_instance_valid(anchor), "can board after the reveal")
			m.set("_wheel", null)
			m.call("_process", 0.01)
			assert_null(m.get("_use"))
			var uses := _world.get("interactables") as Interactables
			assert_false(uses._items.any(func(e: Dictionary) -> bool: return e["node"] == anchor))
			for chair: Node3D in m.get("_seats"):
				assert_false(chair.visible, "seats leave with the old wheel")
			m.tend(_lumi.global_position)
			assert_true(is_instance_valid(m.get("_use")), "replacement wheel can be used")
			assert_ne(m.get("_use"), anchor)
	assert_eq((CleanMarks.st()["seen"] as Array).size(), _rows().size())


func test_6_an_old_save_finds_them_all_standing() -> void:
	GameState.flags.erase(CleanMarks.STATE)
	for id: String in _marks.marks.keys():
		_marks._take_down(id)
	await get_tree().process_frame
	_marks.clock = 0.0
	_marks.note_share(1.0)  # its first look at a finished planet
	assert_eq((CleanMarks.st().get("wait", []) as Array).size(), 0)
	await _all_stand(_marks.marks.keys())
