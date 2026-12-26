extends GutTest
## Exercise the actual PlanetHooks registry. Each package can land on either
## side of the two tiny registrations. A missing one has no effect on the other.

var _scripts: Dictionary
var _frame: HubFrame


func before_each() -> void:
	_scripts = PlanetHooks.scripts
	PlanetHooks.scripts = {}
	_frame = HubFrame.new()
	add_child(_frame)
	_frame.set_process(false)


func after_each() -> void:
	_frame.free()
	PlanetHooks.scripts = _scripts


func _visit(planet: String, site: int) -> Node:
	_frame.hub = site
	return PlanetHooks.run(planet, "hub", _frame, {"planet": planet, "hub": site, "world": _frame})


func test_old_clock_and_outskirts_keep_their_owners() -> void:
	assert_true(PlanetHooks.has("verdance", "finish"))
	assert_true(PlanetHooks.has("ochre", "finish"))
	assert_false(PlanetHooks.has("verdance", "outskirts"))
	assert_true(PlanetHooks.has("ochre", "outskirts"))
	var clock := _visit("verdance", 0)
	assert_true(clock is TownClock)
	assert_eq(_frame.get_child_count(), 1)
	assert_null(_visit("ochre", 0))
	assert_null(_visit("ochre", 1))
	assert_eq(_frame.get_child_count(), 1)


func test_stale_planet_and_missing_world_create_nothing() -> void:
	_frame.hub = 5
	for planet: String in ["verdance", "ochre"]:
		assert_null(PlanetHooks.run(planet, "hub", _frame, {"planet": planet, "hub": 4, "world": _frame}))
		assert_true(PlanetHooks.has(planet, "hub"))
		assert_null(PlanetHooks.run(planet, "hub", _frame, {"planet": "rime", "hub": 5, "world": _frame}))
		assert_null(PlanetHooks.run(planet, "hub", _frame, {"planet": planet, "hub": 5}))
	assert_eq(_frame.get_child_count(), 0)


func test_flat_parent_cannot_host_a_yard_repair() -> void:
	var flat := Node3D.new()
	add_child(flat)
	for planet: String in ["verdance", "ochre"]:
		assert_null(PlanetHooks.run(planet, "hub", flat, {"planet": planet, "hub": 3, "world": _frame}))
	assert_eq(flat.get_child_count(), 0)
	flat.free()


func test_each_package_visits_just_its_six_yards_and_leaves_the_save_alone() -> void:
	var original := GameState.flags.duplicate(true)
	for planet: String in ["verdance", "ochre"]:
		var path := "res://planet/planets/%s/favours/favours.gd" % planet
		var available := ResourceLoader.exists(path)
		var first := 1 if planet == "verdance" else 2
		var found := 0
		for site: int in range(1, 10):
			var visit := _visit(planet, site)
			if not available or site < first or site >= first + 6:
				assert_null(visit, "%s %d" % [planet, site])
				continue
			assert_not_null(visit, "%s %d" % [planet, site])
			if visit == null:
				continue
			assert_eq(visit.get_parent(), _frame)
			assert_eq(visit.get_script(), load(path))
			assert_true(visit.has_method("aside"))
			assert_eq(visit.call("aside"), "", "a bare frame has no woken yard")
			visit.free()
			found += 1
		assert_eq(found, 6 if available else 0, planet)
		assert_eq(_frame.get_child_count(), 0, planet)
	assert_eq(GameState.flags, original)
