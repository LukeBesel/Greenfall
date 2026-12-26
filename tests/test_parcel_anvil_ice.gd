extends GutTest
## Clean ice for Anvil (story/parcels/anvil_ice.gd): the knock on Rime, the path the ice can't leave, and the
## spring with its pots.

const Ice := preload("res://story/parcels/anvil_ice.gd")
const Props := preload("res://story/parcels/anvil_ice_props.gd")

var _was: Variant
var _d: Dictionary
var _w: Ice


func before_each() -> void:
	_was = Homeward.state().get("parcels")
	Homeward.state()["parcels"] = {}
	_d = WorldParcels.all().filter(func(e: Dictionary) -> bool: return str(e["id"]) == "anvil_ice")[0]
	_w = Ice.new()
	_w.def = _d
	add_child_autofree(_w)


func after_each() -> void:
	if _was == null:
		Homeward.state().erase("parcels")
	else:
		Homeward.state()["parcels"] = _was
	WorldParcels.offer = false


func test_it_has_all_its_words() -> void:
	for key: String in ["knock_prompt", "clear_prompt", "cloudy_prompt", "push", "push_why", "middle_prompt", "run", "run_why"]:
		assert_ne(str(_d.get(key, "")), "", key)
	for key: String in ["arrive", "land", "last"]:
		assert_gt((_d[key] as Array).size(), 0, key)
	assert_false(JSON.stringify(_d).contains("—"), "no long dashes")


func test_enough_blocks_are_clear_and_some_are_cloudy() -> void:
	var clear: Array = (_d["offers"] as Array).filter(func(n: Variant) -> bool: return float(n) > 0.0)
	assert_gte(clear.size(), int(_d["picks"]), "he can take clear ice only")
	assert_lt(clear.size(), (_d["offers"] as Array).size(), "and has something to listen for")


func test_the_big_block_shows_what_he_chose() -> void:
	WorldParcels.state("anvil_ice")["taken"] = [1, 0, 4]
	assert_eq(WorldParcels.taken(_d).map(_w.clarity), [0.0, 1.0, 1.0])
	var block: Node3D = Props.big_block([0.0, 1.0, 1.0])
	var seen: Array = block.find_children("*", "MeshInstance3D", true, false).map(func(m: Node) -> float:
		return ((m as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("clarity"))
	assert_eq(seen, [0.0, 1.0, 1.0])
	block.free()


func test_what_is_done_comes_back_from_the_profile() -> void:
	var own: Dictionary = WorldParcels.own(_d)
	own["ice"] = [7.5, -0.4]
	own["pots"] = 3
	var back: Dictionary = Homeward.sanitize(JSON.parse_string(JSON.stringify(Homeward.state())))
	Homeward.state()["parcels"] = back["parcels"]
	assert_eq(_w.ice_at(), Vector2(7.5, -0.4))
	assert_eq(_w.pots_open(), 3)
	assert_false(_w._in())
	WorldParcels.own(_d)["in"] = true
	assert_true(_w._in())


func test_a_new_parcel_starts_at_the_beginning_of_the_path() -> void:
	assert_eq(_w.ice_at(), Vector2.ZERO)
	assert_eq(_w.pots_open(), 0)


func test_lumi_leans_on_the_face_he_stands_at() -> void:
	assert_eq(Ice._face(Vector3(0.2, 0, 1.4)).normalized(), Vector2(0, -1), "behind it")
	assert_eq(Ice._face(Vector3(-1.5, 0, 0.3)).normalized(), Vector2(-1, 0), "to its left")
	assert_eq(Ice._face(Vector3(0.1, 0, 0.1)), Vector2.ZERO, "inside")


func test_water_runs_downhill_from_the_basin_to_the_last_pot() -> void:
	var y: float = INF
	for i: int in 30:
		var p: Vector3 = Props.run_at(lerpf(Props.RUN_X.x, Props.RUN_X.y, i / 29.0))
		assert_lt(p.y, y)
		y = p.y
	assert_lt(Props.run_at(Props.RUN_X.x).y, Props.POOL_Y + 0.001, "the channel starts under the pool's surface")
	for i: int in Props.POTS:
		assert_gt(Props.run_at(Props.pot_x(i)).y, Props.pot_at(i).y + 0.72 * 0.88, "the water falls into pot %d" % (i + 1))


func test_the_pots_stand_apart_and_the_new_one_is_the_last() -> void:
	for i: int in Props.POTS:
		assert_gt(Props.pot_at(i).distance_to(Props.pot_at(i + 1)), 1.1, "pots %d and %d" % [i + 1, i + 2])
		assert_gt(Props.pot_at(i + 1).x, Props.pot_at(i).x)


func test_the_ramp_is_gentle_and_meets_the_rim() -> void:
	assert_almost_eq(Props.ramp_y(Props.BASIN_R), Props.RIM_Y, 0.001)
	assert_almost_eq(Props.ramp_y(Props.RAMP_Z), 0.0, 0.001)
	assert_lt(rad_to_deg(atan2(Props.RIM_Y, Props.RAMP_Z - Props.BASIN_R)), 12.0)


func test_a_dry_plant_and_one_in_flower_are_the_same_plant() -> void:
	for i: int in Props.POTS:
		var up: Props.Soup = Props._plant_arrays(Props.KINDS[i], i, false)
		var dry: Props.Soup = Props._plant_arrays(Props.KINDS[i], i, true)
		assert_gt(up.v.size(), 0)
		assert_eq(up.v.size(), dry.v.size())
		var high := func(v: PackedVector3Array) -> float:
			var y: float = 0.0
			for p: Vector3 in v:
				y = maxf(y, p.y)
			return y
		assert_gt(high.call(up.v), high.call(dry.v) * 1.3, "it stands up")
