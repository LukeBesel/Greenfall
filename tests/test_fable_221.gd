extends GutTest
## [F221] Reachability of every earned paint, part, suit and worker look, from the game's own data
## and rules. docs/fable/F221.md lists the evidence per source.

const Graph := preload("res://systems/fable/f221/unlock_graph.gd")
const Scan := preload("res://systems/fable/f221/source_scan.gd")
const Reach := preload("res://systems/fable/f221/reach.gd")
const StarterGrant := preload("res://systems/fable/f221/starter_grant.gd")

var reach: Reach
var _flags: Dictionary
var _stats: Dictionary


func before_all() -> void:
	reach = Reach.new()
	reach.run()


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


func test_graph_holds_every_item_the_data_lists() -> void:
	var g := reach.graph
	for s: Dictionary in LumiStyle.swatches():
		assert_true(g.needs.has("swatch:%s" % s["id"]))
	var parts := 0
	for slot: String in Graph.STYLE_SLOTS:
		for o: Dictionary in LumiStyle.options(slot):
			parts += 1
			assert_true(g.needs.has("%s:%s" % [slot, o["id"]]))
	assert_gt(parts, 25)
	for p: Dictionary in RobotBuilder.all_parts():
		assert_true(g.needs.has("part:%s" % p["id"]))
	for s: Dictionary in Contracts.shop():
		assert_true(g.needs.has("livery:%s" % s["id"]))
	for id: String in Designs.ids():
		assert_true(g.needs.has("design:" + id) and g.needs.has("theme:" + id))
	for n: String in g.needs:
		assert_false(n.begins_with("unknown:"), "every condition type is one the game can read: %s" % n)


func test_graph_agrees_with_the_games_own_unlock_check() -> void:
	# With nothing earned and no Locker, the game opens exactly the items the graph calls free.
	GameState.flags = {}
	GameState.stats = {}
	for s: Dictionary in LumiStyle.swatches():
		var node := "swatch:%s" % s["id"]
		var free: bool = (reach.graph.needs[node] as Array).has([])
		assert_eq(LumiStyle.swatch_unlocked(str(s["id"])), free, node)
	for slot: String in Graph.STYLE_SLOTS:
		for o: Dictionary in LumiStyle.options(slot):
			var node := "%s:%s" % [slot, o["id"]]
			assert_eq(LumiStyle.option_unlocked(slot, str(o["id"])), (reach.graph.needs[node] as Array).has([]), node)


func test_every_lumi_item_suit_and_livery_can_be_opened() -> void:
	for n: String in reach.blocked():
		assert_true(n.begins_with("part:"), "%s cannot be opened: %s" % [n, reach.graph.blockers(n, reach.got)])


func test_no_item_needs_itself() -> void:
	assert_eq(reach.cycles(), [] as Array[String])


func test_a_loop_and_a_dead_source_are_caught_when_they_exist() -> void:
	var g := Graph.new()
	g.kind = {"part:medal": "item", "ach:show_off": "ach", "stat:medal_worn": "source", "stat:gone": "source", "swatch:ghost": "item", "swatch:plain": "item"}
	g.needs = {
		"part:medal": [["ach:show_off"]],          # opened by an achievement...
		"ach:show_off": [["stat:medal_worn"]],     # ...for wearing the medal
		"stat:medal_worn": [[]],
		"stat:gone": [[]],
		"swatch:ghost": [["stat:gone"]],
		"swatch:plain": [[]],
	}
	var live := {"stat:medal_worn": false, "stat:gone": false}
	var got := g.closure(live)
	assert_true(got.has("swatch:plain"))
	assert_false(got.has("part:medal"))
	assert_false(got.has("swatch:ghost"))
	assert_eq(g.self_cycles(live, {"stat:medal_worn": ["part:medal"]}), ["part:medal"] as Array[String])
	assert_eq(g.blockers("swatch:ghost", got), ["stat:gone"] as Array[String])


func test_scanner_tells_written_pattern_and_absent_apart() -> void:
	assert_eq(reach.scan.find("contracts_done").state, "written")
	assert_eq(reach.scan.find("egg_mural").state, "pattern")
	assert_eq(reach.scan.find("f221_no_such_counter").state, "absent")
	assert_eq(reach.scan.line_with("F221 no such line"), "")


## REPRODUCTION (docs/fable/F221.md). Delete when the Locker hands out its starter looks again.
func test_two_robot_parts_cannot_be_earned_in_this_build() -> void:
	assert_eq(reach.blocked(), ["part:bobble_plant", "part:lucky_clover"] as Array[String])
	assert_false(reach.live["builder_node"], "nothing in the game makes a RobotBuilder node")


func test_starter_grant_gives_the_two_looks_once_under_the_same_rule() -> void:
	GameState.flags = {}
	GameState.stats = {}
	assert_false(StarterGrant.grant(), "no Locker, no gift")
	GameState.flags["locker_owned"] = true
	assert_false(StarterGrant.grant(), "no robot yet")
	GameState.inc_stat("robots_built")
	assert_true(StarterGrant.grant())
	assert_eq(RobotBuilder.count("treads"), 1)
	assert_eq(RobotBuilder.count("bobble_plant"), 1)
	assert_false(StarterGrant.grant(), "once")
	assert_eq(RobotBuilder.count("bobble_plant"), 1)
	# Through a save: the flag travels, nothing is given twice.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_false(StarterGrant.grant())
	# A save whose old Builder node already gave them keeps what it has.
	GameState.flags = {"locker_owned": true}
	RobotBuilder.st()["starter"] = true
	assert_false(StarterGrant.grant())
	assert_eq(RobotBuilder.count("bobble_plant"), 0)
	# Treads bought first are not doubled.
	GameState.flags = {"locker_owned": true}
	RobotBuilder.add_part("treads")
	assert_true(StarterGrant.grant())
	assert_eq(RobotBuilder.count("treads"), 1)
	assert_eq(RobotBuilder.count("bobble_plant"), 1)
