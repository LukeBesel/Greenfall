extends GutTest
## Anvil's own "Clean N%" marks, the gate of Cinder Gate (data/planets/anvil/marks.json, planet/planets/anvil/marks/), in
## the real game on the real Anvil: every one is planned while the planet is built, comes up at its share, plays, answers
## E, and stands again after a save, a quit and a Continue. The scratch saves are this test's own.

const MARKS: String = "res://planet/planets/anvil/marks/"
const WORDS: String = "res://tools/words/new/playtest-marks-anvil.json"
const LANGUAGES: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const MOST_TRIS: int = 7000      # of one mark, with everything in it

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
	SaveManager.dev_dir = "anvil_marks_test"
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

func _land_on_anvil() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Homeward.make_planet_world(Homeward.planet_index("anvil"))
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
	assert_eq(m.planet, "anvil")
	m.set_process(false)
	return m


static func _list() -> Array:
	return PlanetFiles.read("anvil", "marks.json")["marks"]


## The bases the marks stand at are there, near or far.
func _build_bases(m: CleanMarks) -> void:
	var sm: SiteManager = OrbitSites.of(_world).sm
	await _until(func() -> bool: return sm.prefab(0) != null and sm.prefab(0).is_built, 120.0)
	for mark: CleanMark in m.marks.values():
		if not m.can_stand(mark):
			sm.build_hub(mark.site(), true)
			await _until(func() -> bool: return m.can_stand(mark), 60.0)
		assert_true(m.can_stand(mark), "%s: its base is built" % mark.id)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _uses(mark: CleanMark) -> Array:
	return ((_world.get("interactables") as Interactables)._items as Array).filter(func(e: Dictionary) -> bool:
		return is_instance_valid(e["node"]) and (e["node"] as Node).get_parent() == mark)


static func _says(e: Dictionary) -> String:
	return str((e["prompt"] as Callable).call()) if e["prompt"] is Callable else str(e["prompt"])


## Walls of the base or its surroundings in the middle of a mark's place. The marks' own do not count.
func _in_the_way(m: CleanMarks, mark: CleanMark) -> Array:
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 2.0, 1.2)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = (mark.get("at") as Transform3D).translated_local(Vector3(0.0, 1.6, 0.0))
	q.collision_mask = PhysLayers.SOLID
	return _world.get_world_3d().direct_space_state.intersect_shape(q).map(func(hit: Dictionary) -> Node: return hit["collider"]).filter(
		func(n: Node) -> bool: return not m.is_ancestor_of(n))


## Its moment, in real time but quicker.
func _play(m: CleanMarks, id: String) -> void:
	var s: Dictionary = CleanMarks.st()
	s["planet"] = "anvil"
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


## What it is made of: how many meshes, triangles and lamps, and the room it takes in its own frame.
static func _shape(mark: CleanMark) -> Dictionary:
	var out: Dictionary = {"nodes": 0, "tris": 0, "lamps": 0, "box": AABB()}
	var inv: Transform3D = (mark.get("at") as Transform3D).affine_inverse()
	var first: bool = true
	for v: Node in mark.find_children("*", "VisualInstance3D", true, false):
		if v.is_queued_for_deletion() or not (v as Node3D).is_visible_in_tree():
			continue
		if v is OmniLight3D:
			out["lamps"] = int(out["lamps"]) + 1
		if v is MeshInstance3D:
			var mi := v as MeshInstance3D
			out["nodes"] = int(out["nodes"]) + 1
			for i: int in mi.mesh.get_surface_count():
				var a: Array = mi.mesh.surface_get_arrays(i)
				var idx: Variant = a[Mesh.ARRAY_INDEX]
				out["tris"] = int(out["tris"]) + ((idx as PackedInt32Array).size() if idx is PackedInt32Array else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			var box: AABB = inv * mi.global_transform * mi.get_aabb()
			out["box"] = box if first else (out["box"] as AABB).merge(box)
			first = false
	return out


# --- The list ------------------------------------------------------------------------------------------

func test_every_mark_has_its_script_and_its_line() -> void:
	var last: float = 0.0
	var ahead: Array = PlanetFiles.read("anvil", "preload.json")["scripts"]
	for row: Dictionary in _list():
		var id: String = row["id"]
		assert_true(ResourceLoader.exists(MARKS + id + ".gd"), "%s has a script" % id)
		assert_true("marks/%s.gd" % id in ahead, "%s is loaded while the picture moves (preload.json)" % id)
		assert_gt(float(row["pct"]), last, "%s: in the order of the shares" % id)
		last = float(row["pct"])
		for who: String in ["juno", "wren", "lumi", "call"]:
			assert_lt(str(row.get(who, "")).length(), 125, "%s: a line that fits" % id)


## Every line, call and text of the scripts is there in all six languages, with its %s.
func test_every_text_is_translated() -> void:
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WORDS))
	var texts: Array[String] = []
	for row: Dictionary in _list():
		for who: String in ["juno", "wren", "lumi", "call"]:
			if row.has(who):
				texts.append(row[who])
	var tr_text := RegEx.create_from_string("tr\\(\"((?:[^\"\\\\]|\\\\.)*)\"\\)")
	for file: String in DirAccess.get_files_at(MARKS):
		if file.ends_with(".gd"):
			for hit: RegExMatch in tr_text.search_all(FileAccess.get_file_as_string(MARKS + file)):
				texts.append(hit.get_string(1).c_unescape())
	for text: String in texts:
		if text == "Cinder Gate":  # the base's own name, translated long ago
			continue
		assert_true(words.has(text), "in the words file: %s" % text)
		for lang: String in LANGUAGES:
			var there: String = str((words.get(text, {}) as Dictionary).get(lang, ""))
			assert_ne(there, "", "%s: %s" % [lang, text])
			assert_eq(there.count("%s"), text.count("%s"), "%s keeps its %%s: %s" % [lang, text])
			if text.begins_with("%s"):
				assert_true(there.begins_with("%s   "), "%s: the key first, three spaces: %s" % [lang, text])


# --- On Anvil ------------------------------------------------------------------------------------------

func test_the_gate_on_the_real_anvil() -> void:
	_land_on_anvil()
	await _open()
	assert_eq(PlanetCfg.current, "anvil")
	var m: CleanMarks = _marks()
	assert_eq(m.marks.size(), _list().size(), "all of them were planned while the planet was built")
	await _build_bases(m)
	var field := _world.get("field") as SphereField
	var use := _world.get("interactables") as Interactables
	var shapes: Dictionary = {}
	var places: Dictionary = {}
	for id: String in m.marks:
		var mark: CleanMark = m.marks[id]
		CleanMarks.st()["planet"] = "anvil"
		CleanMarks.st()["top"] = mark.pct
		mark.plan()  # as before it stands: a far base's free place is looked for now
		assert_eq(_in_the_way(m, mark), [], "%s: nothing of the base is in its way" % id)
		await _play(m, id)
		mark = m.marks[id]
		var at: Vector3 = mark.stand_point()
		places[id] = at
		assert_true(mark.standing, "%s: it stands" % id)
		assert_lt(at.distance_to(mark.site_xf().origin), 75.0, "%s: at its base" % id)
		assert_false(field.is_water(field.hex_at(at)), "%s: on dry land" % id)
		if mark.site() > 0:
			assert_true((CleanMarks.state_of(id)).has("deg"), "%s: there was a free place at its base" % id)
		shapes[id] = _shape(mark)
		var box: AABB = shapes[id]["box"]
		assert_gt(int(shapes[id]["nodes"]), 0, "%s: there is something to see" % id)
		assert_lt(int(shapes[id]["tris"]), MOST_TRIS, "%s: not too much for a weak laptop" % id)
		assert_lt(int(shapes[id]["lamps"]), 2, "%s: one lamp at most" % id)
		assert_between(box.end.y, 0.05, 9.0, "%s: it stands on the ground: %s" % [id, box])
		assert_lt(box.position.y, 0.4, "%s: it does not float: %s" % [id, box])
		var mine: Array = _uses(mark)
		for e: Dictionary in mine:
			if _says(e) == "":
				continue
			assert_true(_says(e).begins_with("E   "), "%s: %s" % [id, _says(e)])
			assert_eq(use.nearest((e["node"] as Node3D).global_position).get("node"), e["node"], "%s: E there is its own" % id)
			(e["use"] as Callable).call()
			(e["use"] as Callable).call()  # twice at once must not break it
		gut.p("%s: %d meshes, %d triangles, %d lamps, %s, E: %s" % [id, shapes[id]["nodes"], shapes[id]["tris"], shapes[id]["lamps"], box, mine.map(_says)])
	Engine.time_scale = 3.0
	await get_tree().create_timer(12.0).timeout  # what E has set going runs out
	Engine.time_scale = 1.0
	var own: Dictionary = (CleanMarks.st()["own"] as Dictionary).duplicate(true)

	assert_true(SaveManager.save_game(), "saved")
	await _close()
	SaveManager.enabled = false
	GameState.new_game()
	SaveManager.enabled = true
	assert_false(GameState.flags.has(CleanMarks.STATE), "nothing is left in memory")
	await _open()

	assert_eq(PlanetCfg.current, "anvil", "Continue opens the same planet")
	m = _marks()
	await _build_bases(m)
	for id: String in m.marks:
		assert_true(m.reached(id), "%s: its share is kept" % id)
		if not (m.marks[id] as CleanMark).standing:
			m._stand(m.marks[id])
	for k: int in 3:
		for mark: CleanMark in m.marks.values():
			mark.tend(m.lumi_at())
		await get_tree().process_frame
	for id: String in m.marks:
		var mark: CleanMark = m.marks[id]
		assert_true(id in (CleanMarks.st()["seen"] as Array), "%s: it does not play twice" % id)
		assert_eq(m.playing_id, "")
		assert_lt((mark.stand_point() as Vector3).distance_to(places[id]), 0.5, "%s: in the same place" % id)
		assert_gt(int(_shape(mark)["nodes"]), 0, "%s: it stands again" % id)
		for key: String in own.get(id, {}):
			assert_almost_eq(float(CleanMarks.state_of(id)[key]), float(own[id][key]), 0.001, "%s: %s is kept" % [id, key])
