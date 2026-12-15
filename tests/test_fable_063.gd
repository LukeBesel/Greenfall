extends GutTest
## F063: every river card can be done from the bank it points to, and the card's route crosses
## the Wend out and back once and no more (Garden Row is on the home side). The game's own Bellford and Objectives decide every card
## (systems/fable/f061/story_rig.gd); the river is set to every mix of old and new totals.

const Rig := preload("res://systems/fable/f061/story_rig.gd")
const Search := preload("res://tools/fable/f061/quest_search.gd")
const Ground := preload("res://systems/fable/f061/real_ground.gd")

var rig: Rig


func after_each() -> void:
	if rig:
		rig.close()
	rig = null


func _open(town: GDScript = Bellford) -> void:
	rig = Rig.new()
	rig.town_script = town
	rig.open()


## Every river state an old or new save can hold at the walk step: [west, east, fixed, place].
func _rivers(local: bool) -> Array:
	rig.fresh(true, local)
	var repair := rig.town._blocks_needed(Rig.WEST, rig.town.west_needed())
	var goal_w := rig.town._blocks_needed(Rig.WEST, rig.town.bank_goal())
	var goal_e := rig.town._blocks_needed(Rig.EAST, rig.town.bank_goal())
	var wests: Array[int] = []
	for n: int in [10, repair - 1, repair, goal_w - 1, goal_w, Rig.WEST]:
		if n >= 10 and n not in wests:
			wests.append(n)
	var out: Array = []
	for w: int in wests:
		for e: int in [0, goal_e - 1, goal_e, Rig.EAST]:
			for fixed: bool in [false, true]:
				for place: String in ["home", "east"]:
					out.append([w, e, fixed, place])
	return out


## The card's route from that river to the rocket: the sides its jobs are on, in order.
func _sides(local: bool, river: Array) -> Dictionary:
	rig.fresh(true, local)
	rig.play(Rig.TO_WALK)
	rig.set_river(int(river[0]), int(river[1]), bool(river[2]), str(river[3]))
	var s := Search.new(rig)
	s.explore(false, 0)
	return s.card_route()


func _sweep(local: bool) -> Dictionary:
	var out := {"cases": 0, "stuck": 0, "most_crossings": 0, "worst": []}
	for river: Array in _rivers(local):
		var route := _sides(local, river)
		out.cases += 1
		if str(route.stuck_at) != "":
			out.stuck += 1
			gut.p("stuck: %s" % [river])
		if int(route.crossings) > int(out.most_crossings):
			out.most_crossings = int(route.crossings)
			out.worst = [river, route.cards, route.sides]
	return out


func test_no_river_state_asks_for_more_than_one_trip_out_and_back() -> void:
	_open()
	var seen: Array = []
	for local: bool in [true, false]:
		var r := _sweep(local)
		gut.p("local route %s: %s" % [local, r])
		assert_eq(int(r.cases), 96)
		assert_eq(int(r.stuck), 0, "every river card can be moved by its own job")
		assert_eq(int(r.most_crossings), 2, "home bank, east bank, home side again for Garden Row")
		seen.append(int(r.most_crossings))
	assert_eq(seen[0], seen[1], "an older profile crosses no more often than a new landing")


func test_the_east_bank_is_never_asked_for_twice() -> void:
	_open()
	for local: bool in [true, false]:
		for river: Array in _rivers(local):
			var route := _sides(local, river)
			assert_lte((route.cards as Array).count("wend_east"), 1, "%s" % [river])
			assert_lte((route.sides as Array).count("east"), 1, "%s: one stay on the east bank" % [river])


## Each river card names a job on one bank, and the game lets it be done from there.
func test_each_river_card_is_feasible_where_it_points() -> void:
	_open()
	for local: bool in [false, true]:
		for river: Array in _rivers(local):
			rig.fresh(true, local)
			rig.play(Rig.TO_WALK)
			rig.set_river(int(river[0]), int(river[1]), bool(river[2]), "home")
			var card := rig.card()
			if str(card.get("type", "")) != "river":
				continue
			match str(card.id):
				"wend_approach", "wend_west":
					assert_eq(card.bank, "west")
					assert_true(rig.can("clean"), "%s: west blocks are left to clean from home" % [river])
				"wend_repair":
					assert_true(rig.can("repair"), "%s: the controls answer from the home bank" % [river])
				"wend_east":
					assert_true(Bellford.bridge_fixed(), "%s: the east bank is only asked for over a repaired bridge" % [river])
					assert_true(rig.can("cross"))
					rig.do("cross")
					assert_true(rig.can("clean"), "%s: east blocks are left to clean" % [river])


## The repair card without the Parts: it still stands on the home bank and says how to earn them.
func test_a_repair_that_cannot_be_paid_keeps_lumi_on_the_home_bank() -> void:
	_open()
	rig.fresh(true, true)
	rig.play(Rig.TO_WALK)
	var need := rig.town._blocks_needed(Rig.WEST, rig.town.west_needed())
	rig.set_river(need, 0, false, "home")
	assert_eq(rig.card_id(), "wend_repair")
	GameState.spend_all({"parts": GameState.get_currency("parts").to_float()})
	assert_false(rig.town._can_repair())
	var card := rig.town.crossing_task()
	assert_eq(card.id, "wend_repair")
	assert_eq(card.bank, "repair")
	assert_string_contains(str(card.desc), "parts")
	assert_gt(Rig.WEST - need, 1000, "more than a thousand home blocks are still there to dig")


func test_the_real_repair_controls_stand_on_the_home_bank() -> void:
	var g := Ground.new()
	g.build()
	g.town.bridge = BellfordBridge.new()
	add_child(g.town.bridge)
	g.town.bridge.setup(g.globe, g.geo, false)
	var old := Bellford.inst
	Bellford.inst = g.town
	var spot := Bellford.repair_spot()
	assert_false(Bellford.on_east(spot), "the controls are on the west end")
	assert_lt(spot.distance_to(g.globe.grid.centers[g.home].normalized() * spot.length()), 600.0, "within the home town")
	assert_lt(g.path_m(g.dry_path(g.home, g.globe.grid.cell_at_exact(spot))), 900.0, "and a dry walk from the pad reaches them")
	Bellford.inst = old
	g.town.bridge.free()
	g.free_all()
