extends GutTest
## Parcels between worlds (story/world_parcels.gd): when Lumi is asked, what the profile keeps, the wind.

var _was: Variant
var _d: Dictionary


func before_each() -> void:
	_was = Homeward.state().get("parcels")
	Homeward.state()["parcels"] = {}
	_d = WorldParcels.all()[0]


func after_each() -> void:
	if _was == null:
		Homeward.state().erase("parcels")
	else:
		Homeward.state()["parcels"] = _was
	WorldParcels.offer = false


func test_every_parcel_names_real_places_and_trees() -> void:
	var ids: Array[String] = []
	for d: Dictionary in WorldParcels.all():
		assert_false(ids.has(str(d["id"])), "an id is used once")
		ids.append(str(d["id"]))
		assert_gt(Homeward.planet_index(str(d["to"])), Homeward.planet_index(str(d["from"])), "from an earlier planet")
		assert_true(HubPlan.is_main(str(d["to"]), int(d["base"])), "a base everybody wakes")
		assert_gt((d["offers"] as Array).size(), int(d["picks"]), "there is a choice")
		for kind: String in d["offers"] + d["packed"]:
			assert_has(FloraKit.TREES, kind)
		for key: String in ["pick", "plant"]:
			assert_eq(str(d[key]).count("%d"), 1, key)
		assert_true(str(d["plant"]).contains("of %d" % WorldParcels.trees(d)))
		assert_true(str(d["pick"]).contains("of %d" % int(d["picks"])))


func test_nobody_is_asked_before_the_way_on_is_open() -> void:
	assert_eq(WorldParcels.due(), {}, "a fresh game on Verdance")


func test_a_parcel_under_way_is_due_on_every_planet_until_it_is_done() -> void:
	WorldParcels.state(str(_d["id"]))["at"] = "go"
	assert_eq(str(WorldParcels.due().get("id")), str(_d["id"]))
	WorldParcels.state(str(_d["id"]))["at"] = "done"
	assert_eq(WorldParcels.due(), {})


func test_the_profile_keeps_it_through_json() -> void:
	var s: Dictionary = WorldParcels.state(str(_d["id"]))
	s["at"] = "back"
	s["taken"] = [4, 0, 2]
	s["row"] = [1.0, 0.0, 0.0]
	s["met"] = true
	s["spots"] = [[1.0, 2.0, 3.0]]
	s["set"] = [[1.0, 2.0, 3.0, "oak", 1700000000.0]]
	var back: Dictionary = Homeward.sanitize(JSON.parse_string(JSON.stringify(Homeward.state())))
	assert_eq(back["parcels"][str(_d["id"])], s)
	assert_true((back["parcels"][str(_d["id"])]["taken"] as Array).has(4), "whole numbers, not 4.0")
	assert_eq(WorldParcels.sanitize("broken"), {})
	assert_eq(WorldParcels.sanitize({"x": 3, "y": {"at": "nonsense", "set": [[1.0]]}}), {"y": {"set": []}})


func test_what_lumi_chose_is_planted_first() -> void:
	WorldParcels.state(str(_d["id"]))["taken"] = [3, 1, 2]
	var hold: Array = WorldParcels.cargo(_d)
	assert_eq(hold.size(), WorldParcels.trees(_d))
	assert_eq(hold[0], _d["offers"][3])
	assert_eq(hold[3], _d["packed"][0])


func test_each_tree_takes_some_of_the_wind_and_the_last_one_the_rest() -> void:
	var s: Dictionary = WorldParcels.state(str(_d["id"]))
	s["set"] = []
	var before: float = WorldParcels.wind(_d)
	assert_eq(before, 1.0)
	for i: int in WorldParcels.trees(_d):
		(s["set"] as Array).append([0.0, 0.0, 1.0, "oak", 0.0])
		assert_lt(WorldParcels.wind(_d), before)
		before = WorldParcels.wind(_d)
	assert_almost_eq(before, 0.0, 0.0001)


func test_the_trees_grow_up() -> void:
	var now: float = Time.get_unix_time_from_system()
	assert_almost_eq(WorldParcels.grown(now), 0.0, 0.01)
	assert_almost_eq(WorldParcels.grown(now - WorldParcels.GROW_S * 2.0), 1.0, 0.001)


func test_not_now_is_taken_for_an_answer() -> void:
	var p := WorldParcels.new()
	p.def = _d
	p._asking = true
	p.answer(0)
	assert_true(p._asking, "not again in this visit")
	assert_eq(WorldParcels.at(_d), "")
	assert_eq(int(WorldParcels.state(str(_d["id"]))["no"]), 1)
	p.answer(1)
	assert_eq(WorldParcels.at(_d), "go")
	p.free()
