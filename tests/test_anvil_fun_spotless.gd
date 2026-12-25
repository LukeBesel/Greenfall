extends GutTest
## A finished base's plaque (planet/planets/anvil/fun/spotless.gd). The closing itself is played by
## --fun-play=spotless --fun-clean=1.0.

const Props := preload("res://planet/planets/anvil/fun/events_props.gd")
const Spotless := preload("res://planet/planets/anvil/fun/spotless.gd")


func test_every_base_has_a_line_of_its_own() -> void:
	var seen: Dictionary = {}
	for e: Dictionary in HubPlan.entries("anvil"):
		var line: String = Spotless._line_of(int(e["site"]))
		assert_ne(line, "", str(e["name"]))
		assert_lt(line.length(), 90, str(e["name"]) + " fits on the plate")
		seen[line] = true
	assert_eq(seen.size(), 20)


func test_no_plaque_tells_what_the_counting_robot_counted() -> void:
	for e: Dictionary in HubPlan.entries("anvil"):
		assert_eq(Spotless._line_of(int(e["site"])).to_lower().find("garden"), -1, str(e["name"]))


func test_the_name_stands_on_the_plate() -> void:
	var stone: Node3D = autofree(Props.plaque("Coilworks", "All of them round."))
	var words: Array = stone.get_node("Plate").get_children().map(func(n: Node) -> String: return (n as Label3D).text)
	assert_eq(words, ["Coilworks", "All of them round."])


func test_a_finished_base_is_remembered_after_a_load() -> void:
	var before: Variant = GameState.flags.get(AnvilFun.FLAG)
	GameState.flags[AnvilFun.FLAG] = JSON.parse_string(JSON.stringify({"spotless": {"done": {"3": 1}}}))
	var part: Node = autofree(Spotless.new())
	assert_true(part.call("is_done", 3))
	assert_false(part.call("is_done", 4))
	GameState.flags.erase(AnvilFun.FLAG)
	assert_false(part.call("is_done", 3), "a save from before any of this")
	if before != null:
		GameState.flags[AnvilFun.FLAG] = before
	else:
		GameState.flags.erase(AnvilFun.FLAG)
