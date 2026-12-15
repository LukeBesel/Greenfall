extends GutTest
## [journey] Old saves keep their place in the goal chain through the real migration path (the
## flag-gated steps Objectives._ready runs in order), not only through remap_step on its own:
##  - a main-line save (ORDER_V4: planting, "shuttle" before hub_fly_2; flags up to objectives_v4),
##  - a save of the planting-free chain from before the walk ("goals v5": flags up to objectives_v5,
##    no objectives_journey; "shuttle" still in front of hub_fly_2),
##  - an older save in ORDER_V3 (flags up to objectives_v3).
## Each lands on the step it had not finished yet, and a second load (save, quit, Continue) leaves
## it there. A save that already built its rocket at home keeps it: the rocket is built and open,
## its step completes itself, and Garden Row asks for no second one.

var _flags: Dictionary
var _stats: Dictionary
var _orbit: Dictionary
var _world: Dictionary
var _now: Array[String] = []


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_orbit = GameState.orbit
	_world = GameState.world
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {}
	GameState.world = {}
	_now.clear()
	for d: Dictionary in Economy.read_json("res://data/objectives.json").get("objectives", []):
		_now.append(str(d["id"]))


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.orbit = _orbit
	GameState.world = _world


## The chain's step after Objectives._ready's migrations, for a save at `old_step` with `flags`.
## Runs them twice (the second time is the next Continue) and checks they agree.
func _load(old_step: int, flags: Array[String]) -> int:
	GameState.flags = {"objective_step": old_step}
	for f: String in flags:
		GameState.flags[f] = true
	var at: Array[int] = []
	for pass_i: int in 2:
		var o := Objectives.new()
		o.chain = Economy.read_json("res://data/objectives.json").get("objectives", [])
		o.step = int(GameState.flags.get("objective_step", 0))
		o._drop_zone_step()
		o._late_rocket_steps()
		o._drop_planting_steps()
		o._journey_steps()
		at.append(o.step)
		GameState.flags["objective_step"] = o.step
		o.free()
	assert_eq(at[1], at[0], "a second load leaves the step where the first put it")
	return at[0]


func _id(i: int) -> String:
	return _now[i] if i < _now.size() else "all done +%d" % (i - _now.size())


func test_the_chain_is_the_one_these_saves_map_onto() -> void:
	assert_eq(_now, ["dump3", "compartment", "baler", "power", "tower", "glim", "hex", "bench2", "robot", "hex3", "robot2", "hex10",
		"haul", "base2", "hub_fly_2", "hub_wake_2", "shuttle", "hub_fly_3", "hub_wake_3", "tower2", "research1", "hex20",
		"rocket_tier_2", "base3", "hub_fly_4", "hub_wake_4"] as Array[String], "this file's tables are written for this chain")


## The main line's chain (claude/kind-wright-rhxixd): every step id lands where it should.
func test_main_line_saves_land_on_the_step_they_had_not_finished() -> void:
	var want: Dictionary = {"dump3": "dump3", "compartment": "compartment", "scoop_size": "baler", "baler": "baler",
		"power": "power", "tower": "tower", "glim": "glim", "hex": "hex", "bench2": "bench2", "robot": "robot",
		"hex2": "hex3", "hex3": "hex3", "seed": "robot2", "robot2": "robot2", "haul": "hex10", "hex10": "hex10",  # [v13goals] ten hexes come before the Haul Bug now: a save on the Haul Bug owes them first
		"map": "base2", "base2": "base2",
		"shuttle": "hub_fly_2",  # saving up for the rocket at home: the walk to Garden Row now
		"hub_fly_2": "hub_fly_2",  # the rocket stands at home: it flies there (see the rocket test)
		"hub_wake_2": "hub_wake_2", "hub_fly_3": "hub_fly_3", "hub_wake_3": "hub_wake_3", "tower2": "tower2",
		"research1": "research1", "hex20": "hex20", "rocket_tier_2": "rocket_tier_2", "base3": "base3",
		"hub_fly_4": "hub_fly_4", "hub_wake_4": "hub_wake_4"}
	var order: Array[String] = Objectives.ORDER_V4
	assert_eq(want.size(), order.size(), "a landing for every old step")
	for i: int in order.size():
		var got: String = _id(_load(i, ["objectives_v2", "objectives_v3", "objectives_v4"]))
		assert_eq(got, str(want[order[i]]), "main-line save on '%s'" % order[i])
	assert_eq(_id(_load(order.size(), ["objectives_v2", "objectives_v3", "objectives_v4"])), _id(_now.size()), "all done stays all done")
	assert_true(GameState.flags.get("objectives_journey", false), "marked as in today's order")


## The planting-free chain from before the walk (the goals branch): "shuttle" before hub_fly_2.
func test_saves_from_before_the_walk_land_on_the_step_they_had_not_finished() -> void:
	var before: Array[String] = _now.duplicate()
	before.erase("shuttle")
	before.insert(before.find("hub_fly_2"), "shuttle")
	var flags: Array[String] = ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5"]
	for i: int in before.size():
		var want: String = before[i]
		if want == "shuttle":
			want = "hub_fly_2"  # not built yet: walk first, it is built at Garden Row
		assert_eq(_id(_load(i, flags)), want, "goals-v5 save on '%s'" % before[i])


## ORDER_V3 saves: never a step later than one they had not finished.
func test_v3_saves_skip_nothing() -> void:
	var before: Array[String] = Objectives.ORDER_V3
	for i: int in before.size():
		var at: int = _load(i, ["objectives_v2", "objectives_v3"])
		for j: int in range(i, before.size()):
			if before[j] in _now:
				assert_lte(at, _now.find(before[j]), "v3 save on '%s': '%s' is still ahead" % [before[i], before[j]])


## A main-line save that built its rocket on the home pad and had not flown yet.
func test_a_rocket_built_at_home_still_flies() -> void:
	GameState.orbit = {"rocket_site": 0}
	var at: int = _load(Objectives.ORDER_V4.find("hub_fly_2"), ["objectives_v2", "objectives_v3", "objectives_v4"])
	assert_eq(_id(at), "hub_fly_2")
	GameState.flags["yard_global"] = {"shuttle": true}  # where the main line kept it (data/camp.json shuttle: global)
	assert_true(Hub.rocket_built(), "the home rocket is still built")
	assert_true(Hub.rocket_open(1), "and open: the rocket's list flies from the home pad")
	assert_false(FarYard.rocket_wanted("verdance", FarYard.rocket_base("verdance")), "Garden Row asks for no second rocket")
	GameState.flags["shuttle_plans"] = true
	assert_false(FarYard.rocket_wanted("verdance", FarYard.rocket_base("verdance")), "not even once the step asks for one")
	assert_false(HubBuilds.listed(null, "shuttle"), "nor does the home Build tab")
	var o := Objectives.new()
	var sh: Dictionary = o_def("shuttle")
	assert_eq(o.value_of(sh), o.target_of(sh), "'Build the rocket' completes itself when it comes")
	o.free()


func o_def(id: String) -> Dictionary:
	for d: Dictionary in Economy.read_json("res://data/objectives.json").get("objectives", []):
		if str(d["id"]) == id:
			return d
	return {}


func test_unbuilt_legacy_shuttle_plans_wait_for_the_garden_wake() -> void:
	var before := _now.duplicate()
	before.erase("shuttle")
	before.insert(before.find("hub_fly_2"), "shuttle")
	GameState.flags = {"objective_step": before.find("shuttle"), "shuttle_plans": true}
	var o: Objectives = autofree(Objectives.new())
	o.chain = Economy.read_json(Objectives.PATH)["objectives"]
	o.step = int(GameState.flags["objective_step"])
	o._journey_steps()
	assert_eq(_id(o.step), "hub_fly_2")
	assert_false(GameState.flags.has("shuttle_plans"))
