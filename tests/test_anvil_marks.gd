extends GutTest
## Anvil's own "Clean N%" marks, the gate of Cinder Gate (data/planets/anvil/marks.json, planet/planets/anvil/marks/), in
## the real game on the real Anvil: every one is planned while the planet is built, comes up at its share, plays, answers
## a press, and stands again after a save, a quit and a Continue. The scratch saves are this test's own.

const MARKS: String = "res://planet/planets/anvil/marks/"
const WORDS: String = "res://tools/words/new/playtest-marks-anvil.json"
const LANGUAGES: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const MOST_TRIS: int = 7000      # of one mark, with everything in it

var _keep: Array
var _args: Dictionary
var _state: Dictionary
var _world: Node3D
var _quality: int
var _reduced: bool
var _scale: float


func before_all() -> void:
	_quality = Settings.quality
	_reduced = Settings.reduced_motion
	_scale = Engine.time_scale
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
	Engine.time_scale = _scale
	Settings.quality = _quality
	Settings.reduced_motion = _reduced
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
	OrbitSites.of(_world).sm.set_process(false)  # keep the distant base while inspecting it
	return m


static func _list() -> Array:
	return PlanetFiles.read("anvil", "marks.json")["marks"]


## Build one distant base at a time, as in the site's own reachability audit.
func _build_base(mark: CleanMark) -> void:
	var sm: SiteManager = OrbitSites.of(_world).sm
	if sm.prefab(mark.site()) == null:
		sm.build_hub(mark.site(), true)
	await _until(func() -> bool: return mark.marks.can_stand(mark), 120.0)
	assert_true(mark.marks.can_stand(mark), "%s: its base is built" % mark.id)
	if mark.site() > 0:
		await TargetAudit.site_settled(sm, mark.site(), get_tree())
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


## Step over each threshold through the real director. A far mark can already
## be standing when its moment starts. Its prompt must wait for the reveal.
func _play(m: CleanMarks, mark: CleanMark) -> void:
	m.note_share(mark.pct - 0.00001)
	assert_false(m.reached(mark.id), "%s: too early" % mark.id)
	var nominal: Vector3 = mark.stand_point()
	m.note_share(mark.pct)
	assert_true(m.reached(mark.id))
	assert_eq(CleanMarks.st()["wait"], [mark.id])
	if mark.id == "wind_vane":
		# Block the whole ring, then just the near side with a real interaction.
		var use := _world.get("interactables") as Interactables
		var blocker := Node3D.new()
		_world.add_child(blocker)
		blocker.global_position = nominal
		var item := use.register(blocker, 200.0, "", func() -> void: pass)
		assert_false(m._sees(mark, nominal), "no reveal if the whole ring is occupied")
		assert_false(mark.state().has("deg"), "a rejected spot is not saved")
		item["r"] = 56.0
		m.clock += 3.1
		assert_false(m._sees(mark, nominal), "leave the moment for the actual viewing range")
		assert_true(mark.state().has("deg"), "relocate before the director takes the moment")
		use.unregister(blocker)
		blocker.queue_free()
	var chosen: Vector3 = mark.stand_point()
	assert_true(m._sees(mark, chosen), "%s: in view from its new place" % mark.id)
	m._stand(mark)
	assert_lt((mark.stand_point() as Vector3).distance_to(chosen), 0.01, "same place when built")
	var blocks: Array = mark.get("_revealed_walls")
	var expected: Dictionary = {"signpost": 1, "garden_seat": 1, "apple_pay": 2}
	assert_eq(blocks.size(), int(expected.get(mark.id, 0)), mark.id)
	for block: StaticBody3D in blocks:
		assert_eq(block.collision_layer, 0, "%s: no invisible wall" % mark.id)
	assert_eq(_uses(mark).size(), 0, "%s: no use before the reveal" % mark.id)
	m._start(mark)
	Engine.time_scale = 3.0
	var t: Array = [Time.get_ticks_msec()]
	await _until(func() -> bool:
		var now: int = Time.get_ticks_msec()
		m._moments(m.lumi_at(), (now - int(t[0])) * Engine.time_scale / 1000.0)
		t[0] = now
		return m._play_over and m.playing_id == "", 60.0)
	Engine.time_scale = _scale
	assert_true(m._play_over, "%s: its moment comes to an end" % mark.id)
	assert_eq(m.playing_id, "")
	assert_eq(CleanMarks.st()["wait"], [])
	assert_eq((CleanMarks.st()["seen"] as Array).count(mark.id), 1)
	for block: StaticBody3D in blocks:
		assert_eq(block.collision_layer, PhysLayers.PROP, "%s: now solid" % mark.id)


## Find and use the prompt just as SliceOrbit.try_interact does.
func _press(mark: CleanMark, twice: bool = true) -> void:
	var use := _world.get("interactables") as Interactables
	var mine: Array = _uses(mark)
	assert_eq(mine.size(), 1, "%s offers one action" % mark.id)
	if mine.size() != 1:
		return
	var e: Dictionary = mine[0]
	var handle := e["node"] as Node3D
	var pos: Vector3 = handle.global_position + handle.global_basis.y * 0.45
	assert_true(_says(e).begins_with("E   "), mark.id)
	assert_eq(use.nearest(pos).get("node"), handle, mark.id)
	assert_eq(use.prompt(pos), _says(e), mark.id)
	var was: int = int(mark.state().get("used", 0))
	assert_true(use.try_use(pos), "%s: the prompt works" % mark.id)
	assert_eq(int(mark.state().get("used", 0)), was + 1, mark.id)
	if twice:
		use.try_use(pos)  # a quick second press must not break the motion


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
				out["tris"] = int(out["tris"]) + AutoLod.triangles(a)
			var box: AABB = inv * mi.global_transform * mi.get_aabb()
			out["box"] = box if first else (out["box"] as AABB).merge(box)
			first = false
	return out


# --- The list ------------------------------------------------------------------------------------------

func test_every_mark_has_its_script_and_its_line() -> void:
	var last: float = 0.0
	var ahead: Array = PlanetHooks._list("anvil")
	var hubs: Array = HubPlan.entries("anvil")
	var shares: Array[int] = []
	var scripts: Array[String] = ["gate_mark", "gate_parts"]
	for row: Dictionary in _list():
		var id: String = row["id"]
		assert_false(id in scripts, id)
		scripts.append(id)
		assert_between(int(row["site"]), 0, hubs.size() - 1, id)
		# The display order differs from the site index at Kiln Street and Blackglass Cut.
		var hub: Dictionary = HubPlan.entry("anvil", int(row["site"]))
		assert_false(hub.is_empty(), id)
		if row.has("call"):
			assert_true(str(row["call"]).contains(str(hub["name"])), "%s: the call names its actual base" % id)
		assert_eq(CleanMarks.LINES.filter(func(who: String) -> bool: return row.has(who)).size(), 1, id)
		assert_gt(float(row["pct"]), last, "%s: in the order of the shares" % id)
		last = float(row["pct"])
		shares.append(roundi(last * 100.0))
		for who: String in ["juno", "wren", "lumi", "call"]:
			assert_lt(str(row.get(who, "")).length(), 125, "%s: a line that fits" % id)
	assert_eq(Array(shares), [1, 2, 3, 5, 10, 15, 20, 25, 30, 35, 40, 50, 65, 80, 90, 100])
	var cards: Array = PlanetSteps.objectives([], "anvil") + PlanetSteps.goals([], "anvil")
	var targets: Array = []
	for row: Dictionary in cards:
		if row.get("type") == "planet_pct":
			var target: float = row["target"]
			targets.append(roundi(target * 100.0))
			var hits: Array = _list().filter(func(r: Dictionary) -> bool: return absf(float(r["pct"]) - target) < Homeward.SHARE_EPS)
			assert_eq(hits.size(), 1, "one mark for %s" % row["id"])
	for pct: int in [5, 20, 25, 35, 50, 65, 80, 90, 100]:
		assert_true(pct in targets, "%d%% is on Anvil's route" % pct)
	var uids: Array[String] = []
	for id: String in scripts:
		var file: String = MARKS + id + ".gd"
		assert_eq(ahead.count("marks/%s.gd" % id), 1, "%s is loaded with the planet" % id)
		assert_true(ResourceLoader.exists(file), file)
		var script := load(file) as GDScript
		assert_true(script != null and script.can_instantiate(), file)
		var uid: String = FileAccess.get_file_as_string(file + ".uid").strip_edges()
		assert_false(uid in uids, id)
		uids.append(uid)
		assert_eq(ResourceUID.id_to_text(ResourceUID.text_to_id(uid)), uid, id)
		assert_eq(ResourceLoader.get_resource_uid(file), ResourceUID.text_to_id(uid), file)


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
	for key: String in words:
		assert_true(key in texts, "still used: %s" % key)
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

func _check_gate(m: CleanMarks) -> void:
	var posts: CleanMark = m.marks["gateposts"]
	var pillars: Array = posts.get("_posts")
	for id: String in ["first_wing", "second_wing"]:
		var panel: CleanMark = m.marks[id]
		var hinge := panel.get("_hinge") as Node3D
		var pillar := pillars[0 if id == "first_wing" else 1] as Node3D
		assert_almost_eq(hinge.global_position.distance_to(pillar.global_position), 0.48, 0.02, id)
		assert_gt(absf(hinge.rotation.y), 1.0, "%s is open" % id)
	var rack: CleanMark = m.marks["six_bars"]
	rack.tend(rack.stand_point())
	assert_true(bool(rack.get("_pipes")), "the crew hung up pipes in place of the bars")
	var tree: CleanMark = m.marks["apple_tree"]
	var pay: CleanMark = m.marks["apple_pay"]
	assert_lt((tree.stand_point() as Vector3).distance_to(pay.stand_point()), 0.02, "fruit and branches share the same frame")
	assert_eq((pay.get("_baskets") as Array).size(), 2, "paid in full")


func test_the_gate_on_the_real_anvil() -> void:
	Settings.quality = Settings.Quality.HIGH
	Settings.reduced_motion = false
	_land_on_anvil()
	await _open()
	assert_eq(PlanetCfg.current, "anvil")
	var m: CleanMarks = _marks()
	assert_eq(m.marks.size(), _list().size(), "all marks were planned with the planet")
	assert_eq(m.share(), Goals.planet_pct(_world), "the same share as the card")
	var sm: SiteManager = OrbitSites.of(_world).sm
	var field := _world.get("field") as SphereField
	var shapes: Dictionary = {}
	var places: Dictionary = {}
	GameState.flags.erase(CleanMarks.STATE)
	m.note_share(0.0)
	m.clock = CleanMarks.SETTLE_S + 1.0
	for id: String in m.marks:
		var mark: CleanMark = m.marks[id]
		await _build_base(mark)
		await _play(m, mark)
		var at: Vector3 = mark.stand_point()
		places[id] = at
		assert_true(mark.standing, "%s: it stands" % id)
		assert_eq(_in_the_way(m, mark), [], "%s: no wall of the base in its way" % id)
		assert_lt(at.distance_to(mark.site_xf().origin), 75.0, "%s: at its base" % id)
		assert_false(field.is_water(field.hex_at(at)), "%s: on dry land" % id)
		assert_true(field.keep_out.is_valid() and bool(field.keep_out.call(at.normalized())), "%s: ground kept clear" % id)
		if mark.site() > 0:
			assert_true(mark.state().has("deg"), "%s: free place found" % id)
		shapes[id] = _shape(mark)
		var box: AABB = shapes[id]["box"]
		assert_gt(int(shapes[id]["nodes"]), 0, "%s: something to see" % id)
		assert_lt(int(shapes[id]["tris"]), MOST_TRIS, id)
		assert_lt(int(shapes[id]["lamps"]), 2, "%s: one lamp at most" % id)
		assert_between(box.end.y, 0.05, 9.0, "%s: stands on the ground" % id)
		assert_lt(box.position.y, 0.4, "%s: does not float" % id)
		if id == "first_wing":
			var rack: CleanMark = m.marks["six_bars"]
			rack.tend(rack.stand_point())
			_press(rack, false)
			assert_true(rack.state().has("pipes"), "the rack works after the gate takes its bars")
		_press(mark)
		if mark.site() > 0:
			sm.free_hub(mark.site())
	await get_tree().create_timer(3.0).timeout
	_check_gate(m)

	# Save during the pass. The apple should finish in the receiving basket on reload.
	var pay: CleanMark = m.marks["apple_pay"]
	_press(pay, false)
	var to: Vector3 = pay.call("_place")
	assert_true((pay.get("_pass") as Tween).is_running())
	var own: Dictionary = (CleanMarks.st()["own"] as Dictionary).duplicate(true)
	assert_true(SaveManager.save_game(), "saved")
	await _close()
	SaveManager.enabled = false
	GameState.new_game()
	SaveManager.enabled = true
	assert_false(GameState.flags.has(CleanMarks.STATE), "nothing is left in memory")
	Settings.quality = Settings.Quality.LOW
	Settings.reduced_motion = true
	await _open()

	assert_eq(PlanetCfg.current, "anvil", "Continue opens the same planet")
	m = _marks()
	sm = OrbitSites.of(_world).sm
	assert_eq(m.playing_id, "")
	assert_eq(CleanMarks.st()["wait"], [])
	var high: int = 0
	var low: int = 0
	for id: String in m.marks:
		var mark: CleanMark = m.marks[id]
		assert_true(m.reached(id), "%s: its share is kept" % id)
		assert_eq((CleanMarks.st()["seen"] as Array).count(id), 1, "%s: just once" % id)
		await _build_base(mark)
		if not mark.standing:
			m._stand(mark)
		assert_lt((mark.stand_point() as Vector3).distance_to(places[id]), 0.5, "%s: same spot" % id)
		var shape: Dictionary = _shape(mark)
		assert_gt(int(shape["nodes"]), 0, "%s: stands again on Low" % id)
		assert_eq(int(shape["lamps"]), 0, "%s: no lights on Low" % id)
		assert_lt(int(shape["tris"]), int(shapes[id]["tris"]), "%s: simpler on Low" % id)
		high += int(shapes[id]["tris"])
		low += int(shape["tris"])
		for key: String in own.get(id, {}):
			assert_almost_eq(float(mark.state()[key]), float(own[id][key]), 0.001, "%s: %s is kept" % [id, key])
		if id == "apple_pay":
			var apple := mark.get("_apple") as Node3D
			assert_lt(apple.position.distance_to(to), 0.01, "the pass was kept")
		_press(mark, false)
		if mark.site() > 0:
			sm.free_hub(mark.site())
	_check_gate(m)
	# A player can finish the gate before visiting Coilworks for the first time.
	m._take_down("six_bars")
	await get_tree().process_frame
	var late: CleanMark = m.marks["six_bars"]
	await _build_base(late)
	(CleanMarks.st()["seen"] as Array).erase(late.id)
	(CleanMarks.st()["wait"] as Array).append(late.id)
	m._stand(late)
	assert_false(bool(late.get("_pipes")), "the first visit introduces the iron bars")
	m._start(late)
	late.tend(late.stand_point())
	assert_false(bool(late.get("_pipes")), "the moment is about iron")
	m._play_on(CleanMarks.MAX_PLAY_S + 1.0)
	assert_eq(m.playing_id, "")
	late.tend(late.stand_point())
	assert_true(bool(late.get("_pipes")), "the completed gate takes the bars after the reveal")
	assert_lt(low * 2, high, "Low draws fewer than half the triangles")
	gut.p("Anvil marks, High %d triangles, Low %d" % [high, low])
