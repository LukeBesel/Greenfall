extends GutTest
## O174 · Late-world progression with no discretionary purchases versus every available tool.
## Data check behind the real-game result in docs/opus/O174.md: on Ochre, Rime and Anvil the
## card chain (data/<planet>_route.json plus the generated hub steps, story/planet_steps.gd)
## never names a robot, so a card-only player keeps the arrival kit crew for the whole world.
## Tidewell's chain (data/chains/tidewell.json) does ask for a crew of 10.


func _cards(path: String) -> Array:
	var out: Array = []
	var stack: Array = [Economy.read_json(path)]
	while not stack.is_empty():
		var x: Variant = stack.pop_back()
		if x is Dictionary:
			if (x as Dictionary).has("id") and (x as Dictionary).has("type"):
				out.append(x)
			stack.append_array((x as Dictionary).values())
		elif x is Array:
			stack.append_array(x)
	return out


func test_a_later_routes_never_ask_for_a_robot() -> void:
	for p: String in ["ochre", "rime", "anvil"]:
		var cards := _cards("res://data/%s_route.json" % p)
		assert_gt(cards.size(), 0, p + " has a route")
		for c: Dictionary in cards:
			assert_ne(str(c.type), "robot", "%s card %s" % [p, c.id])
		for s: Dictionary in PlanetSteps.steps_for(p):
			assert_ne(str(s.get("type", "")), "robot", "%s hub step %s" % [p, s.get("id")])
		gut.p("[o174] %s route: %s" % [p, cards.map(func(c: Dictionary) -> String: return "%s(%s)" % [c.id, c.type])])


func test_b_tidewell_asks_for_a_crew() -> void:
	var robots := _cards("res://data/chains/tidewell.json").filter(func(c: Dictionary) -> bool: return str(c.type) == "robot")
	gut.p("[o174] tidewell robot cards: %s" % [robots.map(func(c: Dictionary) -> String: return "%s %s x%s" % [c.id, c.get("key"), c.get("target")])])
	assert_true(robots.any(func(c: Dictionary) -> bool: return str(c.get("key")) == "any" and int(c.get("target", 0)) >= 10))


func test_c_arrival_crews() -> void:
	for k: int in [1, 3, 4]:
		var kit := Homeward.arrival_kit(k)
		gut.p("[o174] planet %d kit robots %d, money %s, Parts %s" % [k, (kit.get("robots", []) as Array).size(), kit.get("cubes"), kit.get("parts")])
		assert_gt((kit.get("robots", []) as Array).size(), 0)
