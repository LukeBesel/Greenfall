extends GutTest
## The first rocket stopped the game for 11.7 s on a 2019 MacBook (24 Dec 2026): nothing of it is in the world
## until it is built, and nothing had prepared its shaders. They are in data/shader_preheat.json now, and
## RobotsAhead draws the rocket once ahead. tests/test_finds_ready.gd looks at every later rocket.

var _old: Dictionary


func before_each() -> void:
	_old = GameState.to_dict()
	GameState.new_game()


func after_each() -> void:
	GameState.from_dict(_old)


## The rocket as the launch pad gets it.
func _parked() -> ShipModel:
	var hop := HubHop.new()
	add_child_autofree(hop)
	return hop.park(Transform3D.IDENTITY, ShipTiers.look())


func test_every_shader_of_the_rocket_is_prepared() -> void:
	var listed: Array = ShaderPreheat._listed("") + ShaderPreheat._listed("later_")
	var seen: Dictionary = {}
	for n: Node in _parked().find_children("*", "MeshInstance3D", true, false):
		for m: Material in ShaderWarmup._materials_of(n as MeshInstance3D):
			if m is ShaderMaterial:
				seen[(m as ShaderMaterial).shader.resource_path] = true
	assert_gt(seen.size(), 4, "the hull, the tiles, the metal, the marks, the face")
	assert_eq(seen.keys().filter(func(path: String) -> bool: return path not in listed), [])


func test_the_loading_screen_does_not_wait_for_the_rocket() -> void:
	assert_eq(ShaderPreheat._listed("").filter(func(item: Variant) -> bool: return item is String and "shuttle" in item), [])


func test_all_that_the_first_rocket_draws_is_drawn_ahead() -> void:
	assert_false(Hub.rocket_built(), "a new game has none")
	var ahead: Dictionary = {}
	for make: Callable in RobotsAhead.machines():
		var shown: Node3D = make.call()
		add_child_autofree(shown)
		for n: Node in shown.find_children("*", "GeometryInstance3D", true, false):
			ahead[RobotsAhead.key_of(n as GeometryInstance3D)] = true
	var missing: Dictionary = {}
	var parts: Array[Node] = _parked().find_children("*", "GeometryInstance3D", true, false)
	assert_gt(parts.size(), 10)
	for n: Node in parts:
		var key: String = RobotsAhead.key_of(n as GeometryInstance3D)
		if key != "" and not ahead.has(key):
			missing[key] = str(n.name)
	assert_eq(missing.values(), [])


func test_drawing_ahead_leaves_nothing_in_the_save() -> void:
	GameState.flags.erase("ship_style")
	var before: Dictionary = GameState.flags.duplicate(true)
	for make: Callable in RobotsAhead.machines():
		autofree(make.call())
	assert_eq(GameState.flags, before)


func test_a_rocket_that_stands_is_not_drawn_ahead() -> void:
	var without: int = RobotsAhead.machines().size()
	GameState.orbit["rocket_owned"] = true
	assert_true(Hub.rocket_built())
	assert_eq(RobotsAhead.machines().size(), without - 1, "it is in the world already")
