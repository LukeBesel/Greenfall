extends GutTest
## Tidewell's own marks (data/planets/tidewell/marks.json) on the real planet (scenes/slice.tscn): the director
## plans them while the planet is built, each stands on something solid at its base, plays once, answers the interact binding, and
## after a save, a quit and Continue it stands again with what was done to it. Everything is in a scratch save
## folder, never the player's.

const Boots := preload("res://planet/planets/tidewell/marks/boot_props.gd")
const PLANET: String = "tidewell"
const DIR: String = "res://planet/planets/tidewell/marks/"

var _clock := preload("res://tests/support/physics_clock.gd").new()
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
	_clock.restore()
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
	var played := 0.0
	# Retain the wall timeout and give a faster mark no extra game seconds.
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < most_s * 1000.0 and played < most_s:
		await get_tree().process_frame
		if _clock.running:
			played += get_process_delta_time()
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


func test_each_cleanup_target_has_a_preloaded_mark() -> void:
	var list := _rows()
	var scripts: Array = PlanetFiles.read(PLANET, "preload.json")["scripts"]
	var route := PlanetFiles.read(PLANET, "route.json")
	var thresholds: Array[float] = []
	var ids: Array[String] = []
	assert_eq(list.size(), 15)
	for row: Dictionary in list:
		var id: String = row["id"]
		var pct := float(row["pct"])
		assert_false(id in ids, id)
		if not thresholds.is_empty():
			assert_gt(pct, float(thresholds.back()), id)
		assert_has(scripts, "marks/" + id + ".gd", id)
		assert_true(ResourceLoader.exists(DIR + id + ".gd"), id)
		thresholds.append(pct)
		ids.append(id)
	var targets := 0
	for group: String in ["objectives", "goals"]:
		for step: Dictionary in route[group]:
			if step.get("type") == "planet_pct":
				assert_has(thresholds, float(step["target"]), str(step.get("id")))
				targets += 1
	assert_gt(targets, 0)
	assert_eq(ids.front(), "tw_boot_post")
	assert_eq(ids.back(), "tw_boot_home")
	assert_eq(thresholds.back(), 1.0)


func test_boot_profiles_keep_the_toe_and_sole_at_low_detail() -> void:
	for left: bool in [true, false]:
		var full := Boots._shape(left)
		var light := Boots._low_shape(left)
		var high_indices := 0
		var low_indices := 0
		for i: int in 5:
			var a := full[i] as ArrayMesh
			var b := light[i] as ArrayMesh
			high_indices += a.surface_get_array_index_len(0)
			low_indices += b.surface_get_array_index_len(0)
			var box := a.get_aabb()
			var simple := b.get_aabb()
			assert_lt(box.position.distance_to(simple.position), 0.02)
			assert_lt(box.end.distance_to(simple.end), 0.02)
		assert_gt(low_indices, 0)
		assert_lt(low_indices * 3, high_indices)
		assert_almost_eq((light[4] as ArrayMesh).get_aabb().position.y, 0.0, 0.001)
		var boot := Boots.node(left, Boots.YELLOW)
		var far := boot.get_child(0) as MeshInstance3D
		assert_eq(boot.visibility_range_end, far.visibility_range_begin)
		assert_lt(far.mesh.get_faces().size(), low_indices)
		assert_eq(far.custom_aabb, boot.mesh.get_aabb())
		boot.free()


## During the last arrival Lumi can be turning the first boot. It must leave once and
## stay on the bench after Continue. The deck still has a solid, visible wooden post.
func _check_post(m: CleanMarks) -> void:
	var post: CleanMark = m.marks["tw_boot_post"]
	assert_true(post.standing)
	assert_null(post.get("_top"))
	assert_null(post.get("_use"))
	assert_false(bool(post.get("busy")))
	assert_gt(post.find_children("*", "MeshInstance3D", true, false).size(), 0)
	assert_gt(post.find_children("*", "StaticBody3D", true, false).size(), 0)


func _check_return(mark: CleanMark) -> void:
	match mark.id:
		"tw_left_pegs":
			assert_eq((mark.get("_boots") as Array).size(), 10)
		"tw_boot_mat":
			assert_not_null(mark.get("_right"))
		"tw_boot_tree":
			assert_eq((mark.get("_boots") as Array).size(), 4)
		"tw_boot_crate":
			assert_eq((mark.get("_boots") as Array).size(), 3)
		"tw_boot_home":
			assert_not_null(mark.get("_left"))
			assert_not_null(mark.get("_right"))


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
		if id == "tw_boot_slide":
			# A base can be visible well before the director has room to play the moment.
			# No extra boot may be counted and then lost when the first three launch.
			CleanMarks.st()["top"] = mark.pct
			CleanMarks.st()["wait"] = [id]
			m._stand(mark)
			assert_true(mark.standing)
			var anchor := mark.get("_anchor") as Node3D
			assert_not_null(anchor)
			assert_true(use.nearest(at.origin).get("node") != anchor, "a waiting mark cannot take a nearby action")
			assert_false(CleanMarks.state_of(id).has("sent"))
			assert_eq(int(CleanMarks.state_of(id).get("used", 0)), 0)
		if id == "tw_boot_home":
			var post: CleanMark = m.marks["tw_boot_post"]
			if not post.standing:
				m._stand(post)
			var pos: Vector3 = post.stand_point()
			assert_true(use.try_use(pos))
			assert_true(bool(post.get("busy")))
			assert_eq(use.prompt(pos), "", "no second prompt while the boot turns")
		# Run the actual timers and tweens through both play and use. Travel,
		# base streaming, the save and Continue keep their usual clock.
		_clock.start(2)
		await _play(m, mark)
		if id == "tw_boot_home":
			_check_post(m)
			_check_return(mark)
		assert_true(mark.standing, id)
		assert_eq(use.nearest(at.origin).get("node"), mark.get("_anchor"), "%s: its own prompt is active" % id)
		assert_gt(mark.find_children("*", "MeshInstance3D", true, false).size(), 0, "%s: something to see" % id)
		assert_true(use.prompt(at.origin).begins_with(Settings.glyph("interact") + "   "), "%s: something to do" % id)
		assert_true(use.try_use(at.origin), id)
		assert_true(await _until(func() -> bool: return not bool(mark.get("busy")), 20.0), "%s: it can be done again" % id)
		_clock.restore()
		assert_eq(int(CleanMarks.state_of(id).get("used", 0)), 1, "%s: one use" % id)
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
		_check_return(mark)
		if id == "tw_boot_post":
			_check_post(m)
