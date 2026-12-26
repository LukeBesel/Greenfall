extends GutTest
## The optional line on the goal card beside "Clean Verdance to N%" (story/asides.gd).

const Asides := preload("res://story/asides.gd")


func _list(rows: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Array in rows:
		out.append({"name": r[0], "site": r[1], "left": r[2]})
	return out


func test_what_can_start_now_comes_first_and_takes_turns() -> void:
	var list := _list([["Can Alley", 1, 4], ["Trash Toss", 0, 0], ["Town Dash", 0, 0]])
	assert_eq(Asides.pick(list, 0)["name"], "Trash Toss")
	assert_eq(Asides.pick(list, 1)["name"], "Town Dash")
	assert_eq(Asides.pick(list, 2)["name"], "Trash Toss", "never the one still under trash")


func test_else_the_one_with_the_least_ground_to_clear() -> void:
	var one: Dictionary = Asides.pick(_list([["Can Alley", 1, 9], ["Trash Toss", 0, 3]]), 5)
	assert_eq(one["name"], "Trash Toss")
	assert_string_contains(Asides.words(one), "3")


func test_nothing_left_means_no_line() -> void:
	assert_eq(Asides.words(Asides.pick(_list([]), 3)), "")


func test_only_beside_the_three_cleaning_goals() -> void:
	var a := Asides.new()
	var w: Node = autofree(Node.new())
	add_child(w)
	for id: String in ["hub_wake_6", "home_drive_5", "tier_1", ""]:
		assert_eq(a.line({"id": id}, w), "", id)
	assert_eq(a.line({"id": "pct_17"}, w), "", "no games and no races in this world")
	var ids: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/goals.json")) as Dictionary).values() \
		.filter(func(v: Variant) -> bool: return v is Array).reduce(func(all: Array, v: Array) -> Array: return all + v, []) \
		.map(func(g: Variant) -> String: return str(g.get("id", "")) if g is Dictionary else "")
	for id: String in Asides.GOALS:
		assert_has(ids, id, "a goal of data/goals.json")


func test_the_line_names_the_game_and_the_place() -> void:
	var t: String = Asides.words({"name": "Trash Toss", "site": 0, "left": 0})
	assert_string_contains(t, tr("Trash Toss"))
	assert_string_contains(t, HubPlan.hub_name("verdance", 0))
