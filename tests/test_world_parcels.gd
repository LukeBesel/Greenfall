extends GutTest
## Parcels between worlds (story/world_parcels.gd): when Lumi is asked, what the profile keeps, and Ochre's trees
## (story/parcels/ochre_trees.gd).

const Trees := preload("res://story/parcels/ochre_trees.gd")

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


func test_every_parcel_names_real_places_and_has_its_words() -> void:
	var ids: Array[String] = []
	for d: Dictionary in WorldParcels.all():
		assert_false(ids.has(str(d["id"])), "an id is used once")
		ids.append(str(d["id"]))
		assert_gt(Homeward.planet_index(str(d["to"])), Homeward.planet_index(str(d["from"])), "from an earlier planet")
		assert_true(HubPlan.is_main(str(d["to"]), int(d["base"])), "a base everybody wakes")
		assert_gt((d["offers"] as Array).size(), int(d["picks"]), "there is a choice")
		assert_true(ResourceLoader.exists(WorldParcels.WORK % str(d["id"])), "it has a script")
		assert_true(str(d["pick"]).contains("%%d of %d" % int(d["picks"])) or not str(d["pick"]).contains("%"), str(d["pick"]))
		for key: String in ["title", "ask", "yes", "no", "go", "away", "pick", "pick_why", "pick_prompt", "stow", "stow_why", "stow_prompt", "packed_line", "back", "back_why", "hop", "hop_why", "done"]:
			assert_ne(str(d.get(key, "")), "", "%s: %s" % [d["id"], key])


func test_ochres_trees_exist() -> void:
	for kind: String in _d["offers"] + _d["packed"]:
		assert_has(FloraKit.TREES, kind)
	assert_true(str(_d["plant"]).contains("%%d of %d" % Trees.trees(_d)))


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
	s["met"] = true
	s["spots"] = [[1.0, 2.0, 3.0]]
	s["own"] = {"row": [1.0, 0.0, 0.0], "set": [[1.0, 2.0, 3.0, "oak", 1700000000.0]]}
	var back: Dictionary = Homeward.sanitize(JSON.parse_string(JSON.stringify(Homeward.state())))
	assert_eq(back["parcels"][str(_d["id"])], s)
	assert_true((back["parcels"][str(_d["id"])]["taken"] as Array).has(4), "whole numbers, not 4.0")
	assert_eq(WorldParcels.sanitize("broken"), {})
	assert_eq(WorldParcels.sanitize({"x": 3, "y": {"at": "nonsense", "spots": [[1.0]], "own": 4}}), {"y": {"spots": []}})


func test_what_lumi_chose_is_planted_first() -> void:
	WorldParcels.state(str(_d["id"]))["taken"] = [3, 1, 2]
	var hold: Array = Trees.cargo(_d)
	assert_eq(hold.size(), Trees.trees(_d))
	assert_eq(hold[0], _d["offers"][3])
	assert_eq(hold[3], _d["packed"][0])


func test_each_tree_takes_some_of_the_wind_and_the_last_one_the_rest() -> void:
	var before: float = Trees.wind(_d)
	assert_eq(before, 1.0)
	for i: int in Trees.trees(_d):
		Trees.planted(_d).append([0.0, 0.0, 1.0, "oak", 0.0])
		assert_lt(Trees.wind(_d), before)
		before = Trees.wind(_d)
	assert_almost_eq(before, 0.0, 0.0001)


func test_the_trees_grow_up() -> void:
	var now: float = WorldParcels.clock()
	assert_almost_eq(Trees.grown(now), 0.0, 0.01)
	assert_almost_eq(Trees.grown(now - Trees.GROW_S * 2.0), 1.0, 0.001)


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


## On a planet whose story was over, the card went on saying "Fly to Tidewell" after Lumi had said yes.
func test_a_trip_lumi_said_yes_to_goes_before_the_way_on() -> void:
	WorldParcels.state(str(_d["id"]))["at"] = "go"
	var was: WorldParcels = WorldParcels.here
	var trips: WorldParcels = autofree(WorldParcels.new())
	trips.def = _d
	WorldParcels.here = trips
	var card: Objectives = autofree(Objectives.new())
	card.revealed = true
	for id: String in ["onward_flight", "home_restore", "return_yard", "home_return", "home_last_seed", "home_launch"]:
		card._home_route = {"id": id, "type": "ending", "_ending": true, "_home_route": true, "text": id}
		WorldParcels.offer = false
		assert_eq(card.current()["id"], id, "no trip: %s" % id)
		var before: int = card.position()
		WorldParcels.offer = true
		var trip: bool = id in ["onward_flight", "home_restore", "return_yard"]
		assert_eq(card.current()["id"] != id, trip, "with a trip: %s" % id)
		assert_eq(card.position() != before, trip, "the card changes: %s" % id)
	WorldParcels.offer = false
	WorldParcels.here = was
