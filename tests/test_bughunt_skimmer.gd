extends GutTest
## A Skimmer that is already built pays its goal, also when the planet was clean before the goal came up.

class FakeFleet:
	extends Node
	var skimmers: int = 0
	func count(type_id: String) -> int:
		return skimmers if type_id == "skimmer" else 0

class FakeWorld:
	extends Node
	var fleet: FakeFleet

var _keep: Dictionary


func before_each() -> void:
	_keep = {"flags": GameState.flags, "stats": GameState.stats, "cur": GameState.currencies,
		"pct": (Homeward.state()["pct"] as Dictionary).duplicate()}
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}


func after_each() -> void:
	GameState.flags = _keep["flags"]
	GameState.stats = _keep["stats"]
	GameState.currencies = _keep["cur"]
	Homeward.state()["pct"] = _keep["pct"]


func _skimmer_goal(built: int) -> Goals:
	var w := FakeWorld.new()
	w.fleet = FakeFleet.new()
	w.fleet.skimmers = built
	w.add_child(w.fleet)
	add_child_autofree(w)
	var g := Goals.new()
	g.world = w
	w.add_child(g)
	g.set_process(false)
	g.chain = g.chain.filter(func(d: Dictionary) -> bool: return str(d["id"]) == "skimmer_1")
	(Homeward.state()["pct"] as Dictionary)["verdance"] = 1.0
	return g


func test_a_built_skimmer_pays_its_goal_on_a_clean_planet() -> void:
	var g := _skimmer_goal(1)
	assert_eq(g.chain.size(), 1)
	assert_gte(Homeward.stored_pct(0), 1.0 - Homeward.SHARE_EPS)
	assert_eq(g.check(), 0, "the Skimmer is there: the goal finishes")
	assert_eq(GameState.get_currency("cubes").to_float(), float(g.reward_of(0)["cubes"]))
	assert_eq(g.check(), -1, "and pays once")


func test_no_skimmer_is_asked_for_on_a_clean_planet() -> void:
	assert_eq(_skimmer_goal(0).current(), [] as Array[int])
