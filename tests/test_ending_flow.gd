extends GutTest
## [ending] The end of Verdance with the other planets open: the onward cut's table, what the save
## owes after a close in the middle, the numbers and the credits' sources.

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


func test_the_onward_cut_has_room_for_every_line() -> void:
	for at_yard: bool in [true, false]:
		var cut: Dictionary = VerdanceEnding.onward_cut(at_yard)
		var end: float = 0.0
		for p: Array in cut["parts"]:
			assert_eq(float(p[1]), end, "no gap before %s" % p[0])
			assert_gte(float(p[2]) - float(p[1]), 5.0)
			end = float(p[2])
		assert_eq(float(cut["total"]), end)
		var said: float = 0.0
		for l: Array in cut["lines"]:
			assert_gte(float(l[0]), said, "lines never overlap: %s" % l[1])
			assert_lte(str(l[1]).length(), 60)
			said = float(l[0]) + float(l[2])
		assert_lt(said, float(cut["total"]) - 5.0, "the last line is over before the title")


func test_away_from_the_yard_the_two_yard_pictures_are_left_out() -> void:
	var ids: Array = (VerdanceEnding.onward_cut(false)["parts"] as Array).map(func(p: Array) -> String: return p[0])
	assert_eq(ids, ["look", "space", "rest"])


func test_a_close_after_any_step_owes_the_rest() -> void:
	GameState.flags.erase(VerdanceEnding.STEP)
	assert_false(VerdanceEnding.owes_rest(), "a save from before this ending owes nothing by itself")
	for id: String in ["film", "stats", "credits"]:
		GameState.flags[VerdanceEnding.STEP] = id
		assert_true(VerdanceEnding.owes_rest(), id)
		assert_eq(EndingWatch.owed(), "rest", id)
	GameState.flags[VerdanceEnding.STEP] = "done"
	assert_false(VerdanceEnding.owes_rest())
	assert_eq(EndingWatch.owed(), "")


func test_numbers_come_from_the_save() -> void:
	GameState.stats["time_played"] = 7260.0
	GameState.stats["hexes_cleaned"] = 1234
	GameState.stats["robots_built"] = 17
	GameState.stats["plants_sprouted"] = 4321
	GameState.stats["cubes_earned_total"] = BigNum.new(1500000.0).serialize()
	GameState.flags["eggs_found"] = ["a", "b"]
	GameState.flags["shards_found"] = [1, 2, 3]
	GameState.flags["treasures"] = ["t"]
	GameState.flags["trinkets"] = []
	var by: Dictionary = {}
	for v: Array in EndingStats.values():
		by[v[0]] = v
	assert_eq(by.size(), 8)
	assert_eq(float(by["time"][2]), 7260.0)
	assert_eq(float(by["hexes"][2]), 1234.0)
	assert_eq(float(by["robots"][2]), 17.0)
	assert_eq(float(by["plants"][2]), 4321.0)
	assert_almost_eq(float(by["cubes"][2]), 1500000.0, 1.0)
	assert_eq(float(by["finds"][2]), 6.0)


func test_an_empty_save_still_has_numbers() -> void:
	GameState.stats = {}
	GameState.flags = {}
	for v: Array in EndingStats.values():
		if v[0] != "songs":  # some songs are there from the start
			assert_eq(float(v[2]), 0.0, str(v[0]))
		assert_ne(EndingStats.shown(0.0, str(v[3])), "")


func test_licenses_group_makers_by_source_and_keep_notes_out() -> void:
	var text: String = ""
	var head: String = ""
	var under: Dictionary = {}
	for e: Array in LicensesPage.entries():
		text += str(e[1]) + "\n"
		if e[0] == "head":
			head = str(e[1])
		elif e[0] == "name":
			under[str(e[1])] = head
	assert_true(str(under.get("Quaternius", "")).contains("QUATERNIUS"))
	assert_true(str(under.get("Rahul Chaudhary", "")).contains("POLY HAVEN"))
	for no: String in ["Review the", "The table below", "`", ".md", "https://"]:
		assert_false(text.contains(no), no)


## From landing to the flight to Ochre the card always has a goal, and the last ones lead to the film
## and past it: 15% clean, the drive, the landing.
func test_there_is_always_a_next_goal_until_ochre() -> void:
	GameState.flags = {}
	GameState.stats = {}
	var g := Goals.new()
	add_child_autofree(g)
	g.set_process(false)
	var order: Array[String] = []
	for step: int in g.chain.size():
		var i: int = g.verdance_card_index()
		assert_gte(i, 0, "a goal after %s" % (order[-1] if order else "landing"))
		if i < 0:
			return
		assert_ne(str(g.chain[i].get("text", "")), "", str(g.chain[i]["id"]))
		assert_gt(g.target_of(i), 0.0)
		order.append(str(g.chain[i]["id"]))
		g._done[order[-1]] = true
		if order[-1] == "home_land_1":
			break
	assert_has(order, "home_drive_5")
	assert_eq(order[-1], "home_land_1")
	assert_lt(order.find("home_drive_5"), order.find("home_land_1"))
	assert_gte(g.verdance_card_index(), 0, "and still something to do for who stays")
