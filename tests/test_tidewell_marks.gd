extends GutTest
## Tidewell's own marks (data/planets/tidewell/marks.json) on the real planet (scenes/slice.tscn): the director
## plans them while the planet is built, each stands on something solid at its base, plays once, answers E, and
## after a save, a quit and Continue it stands again with what was done to it. Everything is in a scratch save
## folder, never the player's.

const PLANET: String = "tidewell"
const DIR: String = "res://planet/planets/tidewell/marks/"

var _keep: Array
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, PlanetCfg.current, Economy.planet["name"]]
	_state = GameState.to_dict()


func before_each() -> void:
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args.erase("fresh")
	SaveManager.dev_dir = "tidewell_marks_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.enabled = true
	SaveManager.damage_notice = ""


func after_each() -> void:
	await _close()
	SaveManager.enabled = false
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.damage_notice = ""


func after_all() -> void:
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


## A new world there, as after the first flight (CradleMode, --planet-start).
func _land() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Homeward.make_planet_world(Homeward.planet_index(PLANET))
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	CradleMode.profile["unlocked"] = true
	CradleMode.apply_current()
	CradleMode.prepare_new_world_state({"rocket_tier": 1})
	GameState.orbit["rocket_owned"] = true
	GameState.orbit["rocket_site"] = 0


func _open() -> CleanMarks:
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	await _until(func() -> bool: return _world.get("orbit") != null and _world.get("planet") != null, 240.0)
	for i: int in 10:
		await get_tree().physics_frame
	var m: CleanMarks = CleanMarks.of(_world)
	assert_not_null(m, "the director is there")
	m.set_process(false)  # the test makes its looks round
	assert_eq(m.planet, PLANET)
	return m


func _close() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false


func _until(ok: Callable, most_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < most_s * 1000.0:
		await get_tree().process_frame
	return bool(ok.call())


func _rows() -> Array:
	return PlanetFiles.read(PLANET, "marks.json")["marks"]


## Lumi beside the mark, on the side of its base; its base is built.
func _go(m: CleanMarks, mark: CleanMark) -> bool:
	var lumi := _world.get("patch") as Patch
	var at: Vector3 = mark.stand_point()
	var side: Vector3 = (mark.site_xf().origin - at).slide(at.normalized()).normalized()
	lumi.place_on_sphere(at + side * 2.0 + at.normalized() * 0.8, -side)
	var there: bool = await _until(func() -> bool: return m.can_stand(mark), 120.0)
	for i: int in 5:
		await get_tree().physics_frame
	return there


## Its moment, to the end. The line is left out: it waits for a free message bar.
func _play(m: CleanMarks, mark: CleanMark) -> void:
	var s: Dictionary = CleanMarks.st()
	s["planet"] = PLANET
	s["top"] = maxf(float(s.get("top", 0.0)), mark.pct)
	s["wait"] = [mark.id]
	m._start(mark)
	m._line_said = true
	await _until(func() -> bool: return m._play_over, 30.0)
	assert_true(m._play_over, "%s: its moment ends" % mark.id)
	m.tick(0.1)
	assert_eq(m.playing_id, "", "%s: the next may come" % mark.id)


## What solid things stand where the mark is to come up, before it does.
func _in_the_way(at: Transform3D) -> Array:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.8, 0.8, 0.8)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = at.translated_local(Vector3.UP * 0.7)
	q.collision_mask = PhysLayers.SOLID
	return _world.get_world_3d().direct_space_state.intersect_shape(q).map(func(h: Dictionary) -> String:
		return str((h["collider"] as Node).get_path()).right(80))


func test_every_mark_stands_plays_and_comes_back() -> void:
	_land()
	var m: CleanMarks = await _open()
	assert_eq(PlanetCfg.current, PLANET)
	var ids: Array = _rows().map(func(row: Dictionary) -> String: return row["id"])
	assert_eq(m.marks.keys(), ids, "the list is in the order of the shares, and none was left out")
	var globe: OrbitPlanet = OrbitSites.of(_world).so.globe
	var kept: YardKeepOut = globe.outskirts_keep_out()
	assert_not_null(kept, "there is ground to keep free")
	for id: String in ids:
		var mark: CleanMark = m.marks[id]
		assert_eq((mark.get_script() as Script).resource_path, DIR + id + ".gd", "%s: its script loads" % id)
		assert_true((mark.stand_point() as Vector3).is_finite(), "%s: planned while the planet was built" % id)
		assert_true(kept._world_keys.keys().any(func(k: Variant) -> bool: return str(k).begins_with("mark_%s_" % id)), "%s: its ground is kept free" % id)
	var use := _world.get("interactables") as Interactables
	for id: String in ids:
		var mark: CleanMark = m.marks[id]
		assert_true(await _go(m, mark), "%s: its base is built" % id)
		mark.plan()
		var at: Transform3D = mark.get("place")
		var high: float = (mark.site_xf().affine_inverse() * at.origin).y
		gut.p("%s: %.2f m above its base's zero" % [id, high])
		assert_between(high, 0.3, 14.0, "%s: on a deck or a hill, not in the sea" % id)
		assert_eq(_in_the_way(at), [], "%s: nothing stands there yet" % id)
		await _play(m, mark)
		assert_true(mark.standing, id)
		assert_gt(mark.find_children("*", "MeshInstance3D", true, false).size(), 0, "%s: something to see" % id)
		assert_string_starts_with(use.prompt(at.origin), "E   ", "%s: something to do" % id)
		assert_true(use.try_use(at.origin), id)
		assert_true(await _until(func() -> bool: return not bool(mark.get("busy")), 20.0), "%s: it can be done again" % id)
		assert_eq(int(CleanMarks.state_of(id).get("used", 0)), 1, "%s: E does it" % id)
	await _save_and_come_back(ids)


func _save_and_come_back(ids: Array) -> void:
	var own: Dictionary = (CleanMarks.st()["own"] as Dictionary).duplicate(true)
	assert_true(SaveManager.save_game(), "saved")
	await _close()
	SaveManager.enabled = false
	GameState.new_game()
	SaveManager.enabled = true
	assert_false(GameState.flags.has(CleanMarks.STATE), "nothing is left in memory")
	var m: CleanMarks = await _open()
	assert_eq(PlanetCfg.current, PLANET, "Continue opens the same planet")
	for id: String in ids:
		var mark: CleanMark = m.marks[id]
		assert_true(m.reached(id), "%s: its share is kept" % id)
		assert_true(await _go(m, mark), "%s: its base is built again" % id)
		assert_true(await _until(func() -> bool:
			m.tick(0.33)
			return mark.standing, 20.0), "%s: it stands again" % id)
		assert_eq(m.playing_id, "", "%s: without its moment" % id)
		assert_eq(int(CleanMarks.state_of(id).get("used", 0)), int((own[id] as Dictionary)["used"]), "%s: it keeps what was done" % id)
