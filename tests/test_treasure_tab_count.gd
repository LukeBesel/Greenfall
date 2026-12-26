extends GutTest
## A planet is still on the shelf when the only thing kept there came from a robot.

var _was: Array


func before_each() -> void:
	_was = [GameState.flags, TreasureShelf.shown, TreasureShelf.selected]
	GameState.flags = {}
	TreasureShelf.shown = "rime"
	TreasureShelf.selected = ""


func after_each() -> void:
	GameState.flags = _was[0]
	TreasureShelf.shown = _was[1]
	TreasureShelf.selected = _was[2]


func _check_tab(count: int, newest: String) -> void:
	var body := HBoxContainer.new()
	add_child_autofree(body)
	var panel := Node.new()
	add_child_autofree(panel)
	TreasureShelf.build(panel, body, func(_b: Control) -> void: pass, func() -> void: pass)
	var want := "%s  %d/%d" % [Tunes.planet_name("rime"), count, Treasures.all("rime").size()]
	var matches := 0
	for button: Button in body.find_children("*", "Button", true, false):
		if button.text == want:
			matches += 1
	assert_eq(matches, 1, want)
	assert_eq(TreasureShelf.selected, newest)


func test_crew_only_tab_survives_the_flight_and_load() -> void:
	assert_false("rime" in TreasureShelf.shelf_planets("verdance"))
	var crew_id := str(Treasures.crew("rime")[0]["id"])
	var wire := JSON.stringify({"treasures": [crew_id, "tin_rocket", crew_id]})
	GameState.flags = JSON.parse_string(wire)
	assert_true("rime" in TreasureShelf.shelf_planets("verdance"))
	_check_tab(1, crew_id)
	assert_eq(Treasures.found_on("rime"), 0)
	assert_false(Treasures.set_done("rime"))
	assert_eq_deep(GameState.flags["treasures"], JSON.parse_string(wire)["treasures"])


func test_every_slot_counts_and_last_pickup_wins_across_rows() -> void:
	# Rime's first letter item was actually the last thing picked up.
	var ids: Array = ["tin_rocket"]
	for d: Dictionary in Treasures.all("rime"):
		if d["id"] != "thermos":
			ids.append(d["id"])
	ids.append("thermos")
	GameState.flags["treasures"] = ids
	_check_tab(Treasures.all("rime").size(), "thermos")
	assert_true(Treasures.set_done("rime"))
	assert_eq(Treasures.found_on("rime"), Treasures.total_on("rime"))
