extends GutTest
## [bughunt] The last seed is planted on Verdance and Lumi flies on to another planet before the
## launch home. Flags belong to one planet's save, so the card and the map there still said "Plant
## the last seed at Landing Yard on Verdance."

var _keep: Array
var _profile: Dictionary


func before_each() -> void:
	_keep = [GameState.flags, GameState.stats]
	_profile = CradleMode.profile
	GameState.flags = {}
	GameState.stats = {}
	CradleMode.profile = CradleMode.default_profile()
	DevHooks.args["open-planets"] = true
	Homeward.state()["drive"] = 7
	for d: Dictionary in Homeward.planets():
		Homeward.state()["pct"][d["id"]] = 1.0
	Homeward.make_planet_world(4)


func after_each() -> void:
	DevHooks.args.erase("open-planets")
	GameState.flags = _keep[0]
	GameState.stats = _keep[1]
	CradleMode.profile = _profile


func _to(world: int) -> void:
	CradleMode.profile["current"] = world
	GameState.flags = {}


func _bed() -> HomewardDirector:
	var d: HomewardDirector = autofree(HomewardDirector.new())
	d._bed = autofree(Node3D.new())
	var sprout := Node3D.new()
	sprout.name = "Sprout"
	d._bed.add_child(sprout)
	for i: int in 2:
		var leaf := Node3D.new()
		leaf.name = "Leaf%d" % i
		sprout.add_child(leaf)
	add_child(d._bed)
	d.world = autofree(Hands.new())
	return d


class Hands:
	extends Node
	var wren: Variant = null


func test_another_planet_knows_the_seed_is_planted() -> void:
	assert_eq(Homeward.current_planet(), 0)
	var plant := tr("Plant the last seed at Landing Yard on Verdance.")
	var launch := tr("Launch from Landing Yard on Verdance.")
	_to(1)
	assert_eq(Homeward.current_planet(), 4)
	assert_eq(StoryArc.route_hint(), plant, "not planted yet")
	_to(0)
	_bed()._use_bed()
	assert_eq(StoryArc.route_hint(), launch)
	_to(1)
	assert_eq(StoryArc.route_hint(), launch, "planted, and said so on Anvil too")
	assert_eq(Objectives.home_route(false)["id"], "home_return")
	assert_eq(str(Objectives.home_route(false)["desc"]), launch)
	Homeward.state()["beats"] = Homeward.sanitize(JSON.parse_string(JSON.stringify(Homeward.state())))["beats"]
	assert_eq(StoryArc.route_hint(), launch, "and after Continue")


func test_verdance_goes_by_its_own_save() -> void:
	Homeward.mark_beat("home_last_seed")
	assert_eq(StoryArc.route_hint(), tr("Plant the last seed at Landing Yard on Verdance."), "its save is from before the planting: the bed still asks")
