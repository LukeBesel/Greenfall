extends GutTest
## Who stands by the road to Garden Row (planet/sites/road_folk.gd, data/road_folk.json).

const Folk := preload("res://planet/sites/road_folk.gd")

var _saved: Dictionary
var _calm: bool
var terrain: SphereTerrain
var road: Folk
var lumi: Node3D


func before_each() -> void:
	_saved = GameState.to_dict()
	_calm = Settings.reduced_motion
	GameState.new_game()
	GameState.flags.erase(Folk.FLAG)
	terrain = SphereTerrain.new(SphereGrid.for_freq(5, 260.0))
	road = Folk.new()
	add_child_autofree(road)
	road.set_process(false)
	var start := Vector3.UP.rotated(Vector3.LEFT, -950.0 / terrain.R)
	terrain.service_road(start, Vector3.UP.rotated(Vector3.LEFT, 920.0 / terrain.R), 6.0, 34.0)
	road.lay_out(terrain, start)
	road.set_process(false)
	lumi = Node3D.new()
	add_child_autofree(lumi)


func after_each() -> void:
	Settings.reduced_motion = _calm
	GameState.from_dict(_saved)


## Lumi walks the middle of the road from a to b (metres); `id` lives through it.
func _walk(id: String, a: float, b: float, v: float = 4.6) -> void:
	var dt: float = 0.05
	var m: float = a
	road._speed = v * signf(b - a)
	while absf(b - m) > v * dt:
		m += v * dt * signf(b - a)
		lumi.global_position = terrain.ground(road.dir_at(m, 0.0))
		road.step(id, road.live[id], lumi, road.by_road(lumi.global_position), dt)


func _reload() -> void:
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))


func test_the_road_and_everyone_beside_it() -> void:
	assert_almost_eq(road.length, 1870.0, 1.0)
	assert_eq(Folk.cfg()["folk"].size(), Folk.KIN.size())
	var before: float = 0.0
	for id: String in Folk.KIN:
		var m := road.start_m(id)
		assert_between(m - before, 200.0, 350.0, "%s: room before the next one" % id)
		before = m
		var side: float = Folk.def(id)["side"]
		assert_between(absf(side), 3.0, 5.2, "%s: off the asphalt, on the clear strip" % id)
		var p := terrain.ground(road.dir_at(m, side))
		assert_true(terrain.on_service_road(p))
		var back := road.by_road(p)
		assert_almost_eq(back.x, m, 0.2)
		assert_almost_eq(back.y, side, 0.1)
		assert_gt(road.ahead(m).dot(terrain.ground(road.dir_at(m + 5.0, side)) - p), 4.0, "ahead is toward Garden Row")
	assert_lt(before, road.length - 200.0)


func test_no_road_no_folk() -> void:
	var other := Folk.new()
	add_child_autofree(other)
	other.set_process(false)
	other.lay_out(SphereTerrain.new(SphereGrid.for_freq(5, 260.0)), Vector3.UP)
	assert_false(other.is_processing())


func test_lines_are_short_and_translated_pieces_hold() -> void:
	var said: int = 0
	for id: String in Folk.KIN:
		for k: String in ["say", "take", "home"]:
			for b: Dictionary in Folk.def(id).get(k, []):
				said += 1
				assert_true(b.keys()[0] in ["lumi", "juno"])
				assert_lt(str(b.values()[0]).length(), 60)
	assert_gt(said, 5)
	var signs: Node3D = autofree(road._signs(1290.0))
	for i: int in 3:
		assert_between(4.7 - (signs.get_node("Sign%d" % i) as Node3D).position.x, 3.0, 5.2)
	assert_true(str(Folk.def("signs")["others"][0]["front"]).contains("{farther}"))
	assert_true(Folk.def("trolley").get("say", []).is_empty() and Folk.def("signs").get("say", []).is_empty(), "some of them say it all themselves")


func test_everyone_can_be_put_down_and_freed() -> void:
	for id: String in Folk.KIN:
		road._place(id)
		var n: Node3D = road.live[id]["node"]
		assert_false(n.visible, "%s is put down hidden" % id)
		assert_almost_eq(n.global_basis.y.normalized().dot(n.global_position.normalized()), 1.0, 0.001, "%s stands upright" % id)
		assert_almost_eq(terrain.altitude(n.global_position), 0.0, 0.01, "%s on the ground" % id)
		road._make_solid(id, n)
		assert_eq(n.has_node("RoadFolkBody"), not id in ["trolley", "robot"])
		assert_lt(n.find_children("*", "", true, false).size(), 45, id)
		road._free(id)
	assert_true(road.live.is_empty())


func test_trolley_follows_forty_metres_then_looks_after_him_and_stays() -> void:
	road._place("trolley")
	var m := road.start_m("trolley")
	_walk("trolley", m - 20.0, m + 20.0)
	var part: float = Folk.st()["trolley"][1]
	assert_between(part, 10.0, 25.0, "beside him")
	assert_almost_eq(float(road.live["trolley"]["m"]), m + 20.0, 3.0)
	_walk("trolley", m + 20.0, m + 70.0)
	assert_almost_eq(float(Folk.st()["trolley"][1]), 40.0, 0.2)
	var n: Node3D = road.live["trolley"]["node"]
	assert_gt(n.global_basis.z.normalized().dot((lumi.global_position - n.global_position).normalized()), 0.9, "it looks after him")
	assert_true(Folk.met("trolley"))
	road._free("trolley")
	_reload()
	road._place("trolley")
	assert_almost_eq(float(road.live["trolley"]["m"]), m + 40.0, 0.3, "what moved stays moved")
	_walk("trolley", m + 80.0, m)
	assert_almost_eq(float(road.live["trolley"]["m"]), m + 40.0, 0.3, "it had its walk")


func test_trolley_goes_the_way_he_goes() -> void:
	road._place("trolley")
	var m := road.start_m("trolley")
	_walk("trolley", m + 20.0, m - 70.0)
	assert_almost_eq(float(Folk.st()["trolley"][0]), -40.0, 0.3)


func test_robot_nods_goes_on_and_gets_further_while_away() -> void:
	GameState.stats["time_played"] = 100.0
	road._place("robot")
	var m := road.start_m("robot")
	_walk("robot", m - 30.0, m - 2.0)
	assert_true(road.live["robot"].has("greet"))
	var at: float = Folk.st()["robot"]
	_walk("robot", m - 2.0, m + 20.0)
	assert_gt(float(Folk.st()["robot"]), at, "it goes on")
	at = Folk.st()["robot"]
	road._free("robot")
	GameState.stats["time_played"] = float(GameState.stats["time_played"]) + 600.0
	_reload()
	road._place("robot")
	assert_almost_eq(float(Folk.st()["robot"]), at + 30.0, 0.5)
	road._free("robot")
	for i: int in 30:
		GameState.stats["time_played"] = float(GameState.stats["time_played"]) + 9000.0
		road._place("robot")
		_walk("robot", m + 40.0, m + 41.0)
		road._free("robot")
	assert_almost_eq(float(Folk.st()["robot"]), road.robot_room(), 0.1, "it stops to read the signs")
	assert_gt(road.start_m("robot") - road.robot_room(), road.start_m("signs") + 6.0, "clear of the last one")


func test_phone_rings_until_he_is_there_and_once_more_behind_him() -> void:
	road._place("phone")
	var m := road.start_m("phone")
	_walk("phone", m - 60.0, m - 40.0)
	assert_lte(float(road.live["phone"].get("ring", 0.0)), 0.0, "too far")
	_walk("phone", m - 40.0, m - 20.0)
	assert_gt(float(road.live["phone"]["ring"]), 0.0)
	_walk("phone", m - 20.0, m)
	assert_lte(float(road.live["phone"]["ring"]), 0.0, "it stops")
	assert_true(road.line.is_empty())
	_walk("phone", m, m + 13.5)
	assert_gt(float(road.live["phone"]["ring"]), 0.0, "and rings behind him")
	assert_false(road.line.is_empty())
	road._free("phone")
	road.line = {}
	road._place("phone")
	_walk("phone", m - 40.0, m - 15.0)
	assert_lte(float(road.live["phone"].get("ring", 0.0)), 0.0, "the second time it keeps still till he has passed")
	_walk("phone", m - 15.0, m + 14.0)
	assert_true(road.line.is_empty(), "the thought is not repeated")


func test_lines_come_once() -> void:
	road._place("scarecrow")
	var m := road.start_m("scarecrow")
	_walk("scarecrow", m - 20.0, m)
	assert_eq(road.line["beats"].size(), 3)
	road.line = {}
	road._free("scarecrow")
	_reload()
	road._place("scarecrow")
	_walk("scarecrow", m - 20.0, m)
	assert_true(road.line.is_empty())


func test_gnome_comes_along_once_and_survives_a_load() -> void:
	road.registry = Interactables.new()
	add_child_autofree(road.registry)
	road._place("gnome")
	var n: Node3D = road.live["gnome"]["node"]
	JunkCube.planet_radius = terrain.R
	assert_true(road.registry.nearest(n.global_position).is_empty(), "no E while he is hidden")
	n.visible = true
	assert_true(bool(road.registry.nearest(n.global_position)["low"]), "the job's things keep E")
	assert_true(road.registry.try_use(n.global_position))
	JunkCube.planet_radius = 0.0
	assert_eq(int(Folk.st()["gnome"]), 1)
	assert_eq(road.live.keys(), [Folk.CRATE], "his crate stays")
	assert_almost_eq((road.live[Folk.CRATE]["node"] as Node3D).global_position.distance_to(road._where(Folk.CRATE)), 0.0, 0.05)
	road.take_gnome()
	_reload()
	assert_eq(int(Folk.st()["gnome"]), 1, "he is still along")


func test_gnome_gets_a_clear_place_on_the_yard() -> void:
	var up := Vector3(0.3, 0.8, 0.5).normalized()
	var pad := Transform3D(SphereGrid.frame(up), up * 1840.0)
	var from := pad * Vector3(-400, 0, 100)
	var taken: Array = [[pad.origin, 5.0], [pad * Vector3(-9, 0, 2), 3.6]]
	var p := Folk.home_spot(pad, from, taken, func(_p: Vector3) -> bool: return true)
	for t: Array in taken:
		assert_gt(p.distance_to(t[0]), float(t[1]))
	assert_lt(p.distance_to(from), pad.origin.distance_to(from), "on the side he came from")


func test_turning_keeps_their_size() -> void:
	Settings.reduced_motion = true
	road._place("gnome")
	var man: Node3D = road.live["gnome"]["node"].get_node("Gnome")
	var tall := man.global_basis.get_scale().x
	_walk("gnome", road.start_m("gnome") - 12.0, road.start_m("gnome") + 8.0)
	assert_almost_eq(man.global_basis.get_scale().x, tall, 0.001, "the gnome on his crate")
	road._place("robot")
	var n: Node3D = road.live["robot"]["node"]
	var big := n.scale.x
	_walk("robot", road.start_m("robot") - 15.0, road.start_m("robot") + 5.0)
	assert_gt(big, 1.1)
	assert_almost_eq(n.scale.x, big, 0.001)


func test_calm_motion_keeps_signs_still() -> void:
	Settings.reduced_motion = true
	road._place("signs")
	var m := road.start_m("signs")
	_walk("signs", m - 20.0, m)
	assert_false(road.live["signs"].has("argued"))
