extends GutTest
## Same eight evenings, spots, captions and triggers. Only the little sign
## above each gathering is new. It shares the ground and the photo's life.

const SITES := {
	"ochre": {3: "kites", 4: "mirrors", 5: "film", 6: "band"},
	"rime": {1: "ducks", 6: "sunflower", 9: "tart", 12: "sunrise"},
}
const Model := preload("res://planet/planets/verdance/evenings.gd")

var _keep: Dictionary
var _options: Array


func before_each() -> void:
	for key: String in ["flags", "stats", "currencies", "orbit"]:
		_keep[key] = GameState.get(key)
		GameState.set(key, (_keep[key] as Dictionary).duplicate(true))
	GameState.flags = {}
	_options = [Settings.quality, Settings.reduced_motion, Settings.subtitles_enabled, PlanetCfg.current, TownEvenings._cfgs]
	Settings.subtitles_enabled = false
	Settings.reduced_motion = false
	TownEvenings._cfgs = {}


func after_each() -> void:
	for key: String in _keep:
		GameState.set(key, _keep[key])
	Settings.quality = _options[0]
	Settings.reduced_motion = _options[1]
	Settings.subtitles_enabled = _options[2]
	PlanetCfg.current = _options[3]
	TownEvenings._cfgs = _options[4]


func _up(planet: String, site: int, party: bool) -> TownEvenings:
	PlanetCfg.current = planet
	var e := TownEvenings.new()
	e.planet = planet
	e.hub_index = site
	e.world = autofree(Node.new())
	e.def = TownEvenings.town(site, planet)
	add_child_autofree(e)
	e.set_process(false)
	e.trace = e.act.trace(str(e.def["caption"]), TownEvenings.cfg(planet)["flags"], 4)
	e.add_child(e.trace)
	e._photo().visible = bool(TownEvenings.peek(site).get("done", false))
	if party:
		e.party = e.act.party()
		e.add_child(e.party)
		e._anchor = Node3D.new()
		e._anchor.position = e.act.use_at()
		e.party.add_child(e._anchor)
	return e


func _pose(sign: Model) -> Array[Transform3D]:
	var at: Array[Transform3D] = []
	for n: Node3D in sign._moving:
		at.append(n.transform)
	return at


func test_all_eight_take_their_cue_from_the_party_and_stay_with_the_photo() -> void:
	for planet: String in SITES:
		for site: int in SITES[planet]:
			GameState.flags = {}
			var e := _up(planet, site, true)
			var sign := e.act._dusk
			assert_eq(sign._kind, SITES[planet][site])
			assert_same(e.trace.get_node("ClosingTime"), sign)
			assert_null(e.party.get_node_or_null("ClosingTime"))
			assert_not_null(e.party.get_node_or_null("Flash"))
			var waiting := _pose(sign)
			e._animate(1.0)
			assert_eq(_pose(sign), waiting)
			TownEvenings.note(site, 0.499, planet)
			assert_false(TownEvenings.waiting(site))
			TownEvenings.note(site, 0.5, planet)
			assert_true(TownEvenings.waiting(site))
			e.use()
			assert_eq(e.dance_t, 0.0)
			e._animate(3.0)
			assert_ne(_pose(sign), waiting)
			e._animate(4.0)
			assert_false(e._photo().visible)
			var end_pose := _pose(sign)
			assert_ne(end_pose, waiting)
			e._animate(1.0)
			assert_true(e._photo().visible)
			assert_eq(_pose(sign), end_pose)
			e._animate(2.5)
			assert_lt(e.dance_t, 0.0)
			assert_eq(_pose(sign), end_pose)
			var wire := JSON.stringify(GameState.flags)
			GameState.flags = JSON.parse_string(wire)
			var back := _up(planet, site, false)
			assert_true(back._photo().visible)
			assert_eq(_pose(back.act._dusk), end_pose)
			assert_false(TownEvenings.finish(site, planet), "no second payment")


func test_reduced_motion_and_a_single_long_frame_share_the_same_final_pose() -> void:
	for planet: String in SITES:
		for site: int in SITES[planet]:
			GameState.flags = {}
			Settings.reduced_motion = true
			var sign := _up(planet, site, false).act._dusk
			var still := _pose(sign)
			for t: float in [-1.0, 0.0, 3.0, 7.0, -1.0]:
				sign.show_at(t, true)
				assert_eq(_pose(sign), still)
			Settings.reduced_motion = false
			var e := _up(planet, site, true)
			TownEvenings.note(site, 0.5, planet)
			e.use()
			e._animate(11.0)
			assert_eq(_pose(e.act._dusk), still, "skipped to the end of %s" % sign._kind)


func test_packing_up_for_a_storm_leaves_one_idle_sign_for_the_returning_crew() -> void:
	Settings.reduced_motion = false
	for planet: String in SITES:
		for site: int in SITES[planet]:
			GameState.flags = {}
			var e := _up(planet, site, true)
			TownEvenings.note(site, 0.5, planet)
			var sign := e.act._dusk
			var first := _pose(sign)
			e._pack_up()
			assert_null(e.party)
			assert_true(TownEvenings.waiting(site))
			assert_same(e.trace.get_node("ClosingTime"), sign)
			e.party = e.act.party()
			e.add_child(e.party)
			e._animate(0.1)
			assert_eq(_pose(sign), first)
			assert_eq(e.find_children("ClosingTime", "Node3D", true, false).size(), 1)
			assert_false(e._photo().visible)


func test_both_quality_levels_stay_over_the_existing_stands() -> void:
	for planet: String in SITES:
		for site: int in SITES[planet]:
			Settings.quality = Settings.Quality.HIGH
			var high := _cost(_up(planet, site, false))
			Settings.quality = Settings.Quality.LOW
			var low := _cost(_up(planet, site, false))
			assert_lt(low, high)
			assert_lt(low, 7000)


func _cost(e: TownEvenings) -> int:
	var sign := e.act._dusk
	var meshes := sign.find_children("*", "MeshInstance3D", true, false)
	assert_between(meshes.size(), 3, 6)
	assert_true(sign.find_children("*", "Light3D", true, false).is_empty())
	assert_true(sign.find_children("*", "CollisionObject3D", true, false).is_empty())
	var n := 0
	for node: Node in meshes:
		var m := node as MeshInstance3D
		for i: int in m.mesh.get_surface_count():
			n += (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for k: int in 29:
		sign.show_at(k * 0.25, false)
		for node: Node in meshes:
			var m := node as MeshInstance3D
			var xf := e.trace.global_transform.affine_inverse() * m.global_transform
			var box: AABB = xf * m.get_aabb()
			var frame := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			assert_true(TownEvenings.ROOM_TIGHT.encloses(frame), "%s %s" % [sign._kind, frame])
			assert_gt(box.position.y, 2.42 if e.planet == "rime" else 1.61)
		_check_travel(sign)
	return n


func _check_travel(sign: Model) -> void:
	var p := sign._moving
	match sign._kind:
		"mirrors":
			assert_gte(p[2].rotation.y, p[1].rotation.y)
			assert_gte(p[1].rotation.y, p[0].rotation.y)
		"band":
			assert_almost_eq(p[0].rotation.z, -p[1].rotation.z, 0.001)
		"sunflower":
			assert_almost_eq(p[0].position.x, -p[1].position.x, 0.001)
		"tart":
			var travel := p[0].position.x + 1.385
			for i: int in [1, 2]:
				assert_almost_eq(p[i].basis.x.x, cos(travel / 0.107), 0.001)
		"sunrise":
			assert_almost_eq(p[1].position.y + p[2].position.y, 1.537, 0.001)
