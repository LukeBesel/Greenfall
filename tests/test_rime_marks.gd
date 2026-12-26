extends GutTest
## Rime's own "Clean N%" marks, the Kettle Cup (data/planets/rime/marks.json, planet/planets/rime/marks/), in the real
## game on the real Rime: every one is planned while the planet is built, comes up at its share, plays, answers E, and
## stands again after a save, a quit and a Continue. The scratch saves are this test's own.

const MARKS: String = "res://planet/planets/rime/marks/"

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
	SaveManager.dev_dir = "rime_marks_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.enabled = true
	SaveManager.damage_notice = ""


func after_each() -> void:
	Engine.time_scale = 1.0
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


# --- The real game --------------------------------------------------------------------------------------

func _land_on_rime() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Homeward.make_planet_world(Homeward.planet_index("rime"))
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


func _close() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false


func _until(ok: Callable, most_s: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < most_s * 1000.0:
		await get_tree().process_frame


## The planet's director, its looks round made by the test.
func _marks() -> CleanMarks:
	var m: CleanMarks = CleanMarks.of(_world)
	assert_eq(m.planet, "rime")
	m.set_process(false)
	return m


static func _list() -> Array:
	return PlanetFiles.read("rime", "marks.json")["marks"]


## What can be used with E at this mark: the entries it has put into the world.
func _uses(mark: CleanMark) -> Array:
	return ((_world.get("interactables") as Interactables)._items as Array).filter(func(e: Dictionary) -> bool:
		return is_instance_valid(e["node"]) and (e["node"] as Node).get_parent() == mark)


static func _says(e: Dictionary) -> String:
	return str((e["prompt"] as Callable).call()) if e["prompt"] is Callable else str(e["prompt"])


## Its moment, in real time but quicker.
func _play(m: CleanMarks, id: String) -> void:
	var s: Dictionary = CleanMarks.st()
	s["planet"] = "rime"
	s["top"] = maxf(float(s.get("top", 0.0)), (m.marks[id] as CleanMark).pct)
	(s.get_or_add("wait", []) as Array).append(id)
	m._start(m.marks[id])
	var t: Array = [Time.get_ticks_msec()]
	Engine.time_scale = 3.0
	await _until(func() -> bool:
		var now: int = Time.get_ticks_msec()
		m._moments(m.lumi_at(), (now - int(t[0])) / 1000.0)
		t[0] = now
		return m._play_over, 60.0)
	Engine.time_scale = 1.0
	assert_true(m._play_over, "%s: its moment comes to an end" % id)
	m.playing_id = ""


## The same nodes in the same places, however it was put up.
static func _shape(n: Node3D) -> Dictionary:
	var out: Dictionary = {"nodes": 0, "box": AABB()}
	var first: bool = true
	for v: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := v as MeshInstance3D
		if mi.is_queued_for_deletion() or not mi.is_visible_in_tree():
			continue
		out["nodes"] = int(out["nodes"]) + 1
		var box: AABB = mi.global_transform * mi.get_aabb()
		out["box"] = box if first else (out["box"] as AABB).merge(box)
		first = false
	return out


# --- The list ------------------------------------------------------------------------------------------

func test_every_mark_has_its_script_and_its_line() -> void:
	var last: float = 0.0
	for row: Dictionary in _list():
		var id: String = row["id"]
		assert_true(ResourceLoader.exists(MARKS + id + ".gd"), "%s has a script" % id)
		assert_gt(float(row["pct"]), last, "%s: in the order of the shares" % id)
		last = float(row["pct"])
		assert_true(row.has("juno") != row.has("wren"), "%s: one line" % id)
		for who: String in ["juno", "wren", "call"]:
			assert_lt(str(row.get(who, "")).length(), 125, "%s: a line that fits" % id)


## The first slide of the last kettle ends as near to the middle as the Mess Hall's: eight all.
func test_the_last_kettle_is_a_draw() -> void:
	var stops: Array = (load(MARKS + "kettle_last.gd") as GDScript).get_script_constant_map()["STOPS"]
	var theirs: Vector2 = (load(MARKS + "kettle_lane.gd") as GDScript).get_script_constant_map()["THEIRS"]
	assert_almost_eq((stops[0] as Vector2).length(), theirs.length(), 0.001)
	for s: Vector2 in stops:
		assert_gt(s.distance_to(theirs), 0.6, "it never stops inside the other kettle: %s" % s)


## Every script here is loaded one by one while the planet is built, not all in one go (docs/CLEAN_MARKS.md).
func test_the_scripts_are_loaded_ahead() -> void:
	var ahead: Array = PlanetFiles.read("rime", "preload.json")["scripts"]
	for row: Dictionary in _list():
		assert_true("marks/%s.gd" % row["id"] in ahead, "%s is in preload.json" % row["id"])


# --- On Rime -------------------------------------------------------------------------------------------

func test_the_kettle_cup_on_the_real_rime() -> void:
	_land_on_rime()
	await _open()
	assert_eq(PlanetCfg.current, "rime")
	var m: CleanMarks = _marks()
	assert_eq(m.marks.size(), _list().size(), "all of them were planned while the planet was built")
	await _until(func() -> bool: return m.can_stand(m.marks["kettle_one"]), 120.0)
	assert_true(m.can_stand(m.marks["kettle_one"]), "the camp is built")
	var shapes: Dictionary = {}
	var uses: Dictionary = {}
	for id: String in m.marks:
		var mark: CleanMark = m.marks[id]
		var at: Vector3 = mark.stand_point()
		assert_lt(at.distance_to(mark.site_xf().origin), 60.0, "%s: at its base" % id)
		assert_false((_world.get("field") as SphereField).is_water((_world.get("field") as SphereField).grid.cell_at(at.normalized())), "%s: on dry land" % id)
		await _play(m, id)
		mark = m.marks[id]
		assert_true(mark.standing, "%s: it stands" % id)
		assert_lt(mark.stand_point().distance_to(at), 8.0, "%s: where its ground was kept free" % id)
		shapes[id] = _shape(mark)
		assert_gt(int(shapes[id]["nodes"]), 0, "%s: there is something to see" % id)
		var mine: Array = _uses(mark)
		for e: Dictionary in mine:
			if _says(e) == "":
				continue
			assert_true(_says(e).begins_with("E   "), "%s: %s" % [id, _says(e)])
			assert_eq((_world.get("interactables") as Interactables).nearest((e["node"] as Node3D).global_position).get("node"), e["node"], "%s: E there is its own" % id)
			(e["use"] as Callable).call()
			(e["use"] as Callable).call()  # twice at once must not break it
			uses[id] = int(uses.get(id, 0)) + 1
		var viewer := _world.get("doc_view") as DocumentView
		if viewer != null and viewer.is_open:
			viewer.close_doc()
	assert_eq(uses.size(), m.marks.size(), "each of them answers E")
	Engine.time_scale = 3.0
	await get_tree().create_timer(16.0).timeout  # what E has set going runs out
	Engine.time_scale = 1.0
	var own: Dictionary = (CleanMarks.st()["own"] as Dictionary).duplicate(true)
	assert_eq(own.size(), m.marks.size(), "each of them remembers something")

	assert_true(SaveManager.save_game(), "saved")
	await _close()
	SaveManager.enabled = false
	GameState.new_game()
	SaveManager.enabled = true
	assert_false(GameState.flags.has(CleanMarks.STATE), "nothing is left in memory")
	await _open()

	assert_eq(PlanetCfg.current, "rime", "Continue opens the same planet")
	m = _marks()
	await _until(func() -> bool: return m.can_stand(m.marks["kettle_one"]), 120.0)
	for id: String in m.marks:
		assert_true(m.reached(id), "%s: its share is kept" % id)
		var mark: CleanMark = m.marks[id]
		if not mark.standing:
			m._stand(mark)
		mark.tend(m.lumi_at())
	await get_tree().process_frame
	for id: String in m.marks:
		var mark: CleanMark = m.marks[id]
		mark.tend(m.lumi_at())
		assert_true(id in (CleanMarks.st()["seen"] as Array), "%s: it does not play twice" % id)
		assert_eq(m.playing_id, "")
		assert_gt(int(_shape(mark)["nodes"]), 0, "%s: it stands again" % id)
		assert_eq(_uses(mark).size() > 0, true, "%s: E works at it again" % id)
		for key: String in own[id]:
			assert_almost_eq(float(CleanMarks.state_of(id)[key]), float(own[id][key]), 0.001, "%s: %s is kept" % [id, key])
		if not id in ["kettle_one", "kettle_lights", "kettle_hats", "kettle_cup"]:  # these look different after E
			assert_eq(int(_shape(mark)["nodes"]), int(shapes[id]["nodes"]), "%s: with all its parts" % id)
	_the_end_of_it(m)


## The last kettle was played before the save: the board, the cup and the first kettle's place know it.
func _the_end_of_it(m: CleanMarks) -> void:
	assert_eq(((m.marks["kettle_board"].get("_points") as Array)[0] as Label3D).text, "8", "the board says eight all")
	assert_true((m.marks["kettle_cup"].get("_third") as Label3D).visible, "Lumi's name is on the cup")
	assert_false((m.marks["kettle_one"].get("_kettle") as Node3D).visible, "the first kettle has left its place")
	assert_false((_uses(m.marks["kettle_one"])[0]["node"] as Node3D).visible, "and takes no E there")
	var parts: Array[String] = []
	for mi: Node in m.marks["kettle_garden"].find_children("*", "MeshInstance3D", true, false):
		for k: int in (mi as MeshInstance3D).mesh.get_surface_count():
			parts.append(((mi as MeshInstance3D).mesh as ArrayMesh).surface_get_name(k))
	assert_true("glasshouse" in parts and not "glass" in parts, "the bell over the flowers is clear, no lit window")
	var last: Node3D = m.marks["kettle_last"].get("_kettle")
	var start: Vector3 = m.marks["kettle_last"].stand_point()
	assert_between(last.global_position.distance_to(start), 9.0, 13.0, "it lies among the rings, where it stopped")
