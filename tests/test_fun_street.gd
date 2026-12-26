extends GutTest
## "The street wakes up" (planet/bellford/street_wakes.gd, street_scene.gd, data/street_wakes.json):
## the moments while the west bank is cleaned: well formed, one at a time, once only, kept by a save.

const IDS: Array[String] = ["pigeons", "hydrant", "light", "tune", "shutter", "cat", "washing"]

var _saved: Dictionary


func before_each() -> void:
	_saved = GameState.to_dict()
	GameState.new_game()


func after_each() -> void:
	GameState.from_dict(_saved)


func _at(p: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.7), p)


## A plain pane stands in for the kit's window.
func _spot(id: String, p := Vector3(20, 0, 5)) -> Dictionary:
	var glass := StandardMaterial3D.new()
	glass.resource_name = "glass"
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.8)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.get_mesh_arrays())
	m.surface_set_material(0, glass)
	var s: Dictionary = {"xf": _at(p)}
	match id:
		"pigeons", "light": s["heads"] = [_at(p + Vector3(0, 3.4, 0)), _at(p + Vector3(0, 2.4, 0))]
		"tune", "cat", "shutter": s.merge({"mesh": m, "x": 0.0, "box": Rect2(-0.8, -0.9, 1.6, 1.8)})
	return s


func _wakes() -> StreetWakes:
	var w := StreetWakes.new()
	add_child_autofree(w)
	w.set_process(false)
	for id: String in IDS:
		w._spots[id] = [_spot(id, Vector3(200, 0, 5)), _spot(id)]
	return w


func test_the_moments_are_well_formed() -> void:
	var c: Dictionary = StreetWakes.cfg()
	var list: Array = c["moments"]
	assert_eq(list.map(func(m: Dictionary) -> String: return m["id"]), IDS)
	var last: int = 0
	for m: Dictionary in list:
		assert_gt(int(m["at"]), last, "in order: %s" % m["id"])
		last = int(m["at"])
		assert_ne(last, 25, "the half has its own find")
		assert_true(m.has("lumi") or m.has("juno"), "%s has a line" % m["id"])
		for who: String in ["lumi", "juno"]:
			assert_lt(str(m.get(who, "")).length(), 60, "short: %s" % m["id"])
	assert_lt(last, 50)
	assert_lt(float(c["reach_m"][0]), float(c["reach_m"][1]))


func test_every_line_is_translated() -> void:
	var lines: Array = (StreetWakes.cfg()["sign"] as Dictionary).values()
	for m: Dictionary in StreetWakes.cfg()["moments"]:
		for d: Dictionary in [m, m.get("alone", {})]:
			for who: String in ["lumi", "juno"]:
				if d.has(who):
					lines.append(d[who])
	for loc: String in ["de", "fr", "es", "pt_BR", "zh_CN", "ja"]:
		var po: Translation = load("res://locale/%s.po" % loc)
		for l: String in lines:
			assert_ne(str(po.get_message(l)), "", "%s: %s" % [loc, l])


func test_a_moment_is_due_from_its_count_on_and_once() -> void:
	var ids := func(n: int, done: Dictionary) -> Array: return StreetWakes.due(n, done).map(func(m: Dictionary) -> String: return m["id"])
	assert_eq(ids.call(5, {}), [])
	assert_eq(ids.call(6, {}), ["pigeons"])
	assert_eq(ids.call(18, {"pigeons": [0, 0, 0]}), ["hydrant", "light"])
	var all: Dictionary = {}
	for id: String in IDS:
		all[id] = [0, 0, 0]
	assert_eq(ids.call(50, all), [])


func test_a_save_past_the_bank_gets_none_but_a_missed_one_may_still_come() -> void:
	assert_false(StreetWakes.over(), "a new game")
	GameState.flags[Bellford.FLAG_BANKS] = true
	assert_true(StreetWakes.over(), "an older save past the bank")
	GameState.flags[StreetWakes.FLAG] = {"cat": [20.0, 0.0, 5.0]}
	assert_false(StreetWakes.over())


func test_every_scene_builds_plays_and_ends_as_it_was_built() -> void:
	var motion: bool = Settings.reduced_motion
	Settings.reduced_motion = false
	for id: String in IDS:
		var s := StreetScene.make(id, _spot(id))
		add_child_autofree(s)
		assert_false(s.is_processing(), "%s rests while nobody is near" % id)
		assert_lt(s.find_children("*", "GeometryInstance3D", true, false).size(), 22, "%s is light" % id)
		s.play()
		assert_true(s.playing)
		s.set_near(false)
		assert_true(s.is_processing(), "%s plays to its end" % id)
	Settings.reduced_motion = motion


func test_a_start_is_remembered_and_a_load_only_puts_the_trace_back() -> void:
	var a := _wakes()
	GameState.flags[StreetWakes.FLAG] = {"cat": [20.0, 0.0, 5.0], "tune": [20.1, 0.0, 5.0]}
	var file: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.new_game()
	assert_eq(StreetWakes.played(), {})
	a._restore()
	assert_eq(a.scenes.size(), 0, "nothing without the flag (a new game, an old save)")
	GameState.from_dict(file)
	a._restore()
	assert_eq(a.scenes.keys(), ["cat", "tune"])
	for id: String in a.scenes:
		assert_false(a.scenes[id].playing, "%s does not play again" % id)
		assert_almost_eq(a.scenes[id].position.x, 20.0, 0.2, "at the same spot")
	assert_false(StreetWakes.due(50, StreetWakes.played()).any(func(m: Dictionary) -> bool: return m["id"] in ["cat", "tune"]))


func test_a_broken_flag_does_no_harm() -> void:
	var a := _wakes()
	for bad: Variant in [true, 3, {"cat": true, "nope": [1, 2, 3], "tune": [1]}]:
		GameState.flags[StreetWakes.FLAG] = bad
		a._restore()
	assert_eq(a.scenes.size(), 0)


func test_two_things_do_not_share_a_house_front() -> void:
	var a := _wakes()
	a._place("tune", _spot("tune"))
	assert_true(a._taken("washing", Vector3(22, 0, 5)))
	assert_false(a._taken("washing", Vector3(40, 0, 5)))


func test_the_light_is_picked_from_the_side_it_shines_to() -> void:
	var s: Dictionary = {"heads": [Transform3D(Basis.IDENTITY, Vector3(0, 3.4, 0))]}
	assert_true(StreetWakes._shines_at(s, Vector3(2, 4, -12)))
	assert_false(StreetWakes._shines_at(s, Vector3(2, 4, 12)), "its back")
	assert_false(StreetWakes._shines_at(s, Vector3(12, 4, -1)), "edge on")
	assert_lt(StreetWakes.reach_of("cat").y, StreetWakes.reach_of("tune").y)


func test_a_tree_hides_only_what_is_behind_its_crown() -> void:
	var from := Vector3(0, 4, 0)
	var to := Vector3(20, 4.4, 0)
	assert_true(StreetWakes._crown_between(from, to, Vector2(10, 1), 1.7, 1.6, 6.5))
	assert_false(StreetWakes._crown_between(from, to, Vector2(10, 3), 1.7, 1.6, 6.5), "beside the view")
	assert_false(StreetWakes._crown_between(from, to, Vector2(26, 0), 1.7, 1.6, 6.5), "behind the spot")
	assert_false(StreetWakes._crown_between(from, Vector3(20, 0.5, 0), Vector2(18, 0), 1.7, 1.6, 6.5), "under the crown")


func test_the_waiting_robot_is_let_go() -> void:
	var s := StreetScene.make("light", _spot("light"))
	add_child(s)
	var r := Robot.new()
	r.set_physics_process(false)
	s.waiting = r
	s.queue_free()
	await wait_process_frames(2)
	assert_true(r.is_physics_processing(), "also when the world goes away in the middle")
	r.free()
