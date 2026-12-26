extends GutTest
## The lens of the Pan Light (story/parcels/tidewell_lens.gd): the glass, the lighthouse it goes into, the three
## marks, and what the profile keeps.

const Lens := preload("res://story/parcels/tidewell_lens.gd")
const Props := preload("res://story/parcels/tidewell_lens_props.gd")

var _was: Variant
var _d: Dictionary
var _w: Lens


func before_each() -> void:
	_was = Homeward.state().get("parcels")
	Homeward.state()["parcels"] = {}
	_d = WorldParcels.all().filter(func(e: Dictionary) -> bool: return str(e["id"]) == "tidewell_lens")[0]
	_w = Lens.new()
	_w.def = _d
	_w.set_process(false)


func after_each() -> void:
	_w.free()
	if _was == null:
		Homeward.state().erase("parcels")
	else:
		Homeward.state()["parcels"] = _was
	WorldParcels.offer = false


func test_it_has_its_words() -> void:
	for key: String in ["clear_why", "cloudy", "cloudy_why", "down_prompt", "fetch", "fetch_why", "fetch_prompt", "fit", "fit_why", "fit_prompt", "crank", "crank_why", "crank_prompt", "turn_why"]:
		assert_ne(str(_d.get(key, "")), "", key)
	assert_true(str(_d["turn_why"]).contains("%d of 3"))
	assert_eq((_d["marks"] as Array).size(), 3)
	for m: String in _d["marks"]:
		assert_ne(str(_d["turn"].get(m, "")), "", m)
		assert_has(Lens.MARKS, m)
		assert_has(Props.LAMPS, m)


func test_the_home_base_counts_as_awake() -> void:
	assert_true(HubPlan.is_home("tidewell", int(_d["base"])))
	assert_true(WorldParcels._base_awake(_d))


func test_there_are_enough_clear_pieces_and_any_three_will_do() -> void:
	assert_gte((_d["offers"] as Array).count("clear"), int(_d["picks"]))
	assert_gt((_d["offers"] as Array).count("cloudy"), 0)
	WorldParcels.state("tidewell_lens")["taken"] = [0, 2, 4]
	assert_eq(Lens.cloudy(_d), 0.0)
	WorldParcels.state("tidewell_lens")["taken"] = [1.0, 3.0, 4.0]
	assert_almost_eq(Lens.cloudy(_d), 2.0 / 3.0, 0.001)
	assert_eq(_w._kinds(), ["cloudy", "cloudy", "clear"])


func test_the_profile_keeps_it_through_json() -> void:
	Lens.seen(_d).append(1)
	WorldParcels.own(_d)["fit"] = true
	WorldParcels.own(_d)["lit"] = 2
	Homeward.state()["parcels"] = WorldParcels.sanitize(JSON.parse_string(JSON.stringify(Homeward.state()["parcels"])))
	assert_true(Lens.has_seen(_d, 1))
	assert_false(Lens.has_seen(_d, 0))
	assert_true(Lens.fitted(_d))
	assert_eq(Lens.lit(_d), 2)


## The lens hangs on the lighthouse's own turning part, in the ring that is there in every state.
func test_the_light_looks_where_the_script_says() -> void:
	for level: int in [1, 2, 3]:
		var light: HubLandmarkNode = add_child_autofree(HubLandmarks.create("lighthouse", level, 1, "tidewell"))
		_w._light = light
		WorldParcels.own(_d)["fit"] = true
		add_child(_w)
		_w._build_lens()
		for deg: float in [0.0, 105.0, 242.0]:
			_w._az = deg_to_rad(deg)
			_w._seize()
			var out: Vector3 = light.global_basis.inverse() * _w._lens.global_basis.z
			assert_almost_eq(out.x, sin(deg_to_rad(deg)), 0.001)
			assert_almost_eq(out.z, cos(deg_to_rad(deg)), 0.001)
		assert_false(light.is_processing(), "nothing else turns it meanwhile")
		_w._let_go()
		assert_eq(light.is_processing(), light.powered, "and it turns by itself again")
		remove_child(_w)
		_w._pool.free()


## The marks are apart from each other, so that the light rests on one at a time.
func test_the_marks_are_apart() -> void:
	for a: String in Lens.MARKS:
		for b: String in Lens.MARKS:
			if a != b:
				assert_gt(absf(angle_difference(deg_to_rad(Lens.MARKS[a][0]), deg_to_rad(Lens.MARKS[b][0]))), deg_to_rad(Lens.NEAR_DEG * 4.0))


func test_every_look_can_be_built() -> void:
	for kind: String in ["clear", "cloudy", "dusty"]:
		(add_child_autofree(Props.piece(kind, 1.0, true)) as Node3D).show()
		add_child_autofree(Props.find(kind, 2))
	for m: String in Lens.MARKS:
		var n: Node3D = add_child_autofree(Props.mark(m))
		assert_not_null(n.get_node("Lamp/Glow"))
	assert_gt(Props.third(false).get_surface_count(), 0)
	assert_eq(add_child_autofree(Props.deck(6.8)).mesh.get_surface_count() > 0, true)
