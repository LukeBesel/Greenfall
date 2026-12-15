extends GutTest
## [F061] Quest states from a fresh crash through Garden Row (docs/fable/F061.md).
## The search (tools/fable/f061/quest_search.gd) runs the game's own goal rules on a small world
## (systems/fable/f061/quest_world.gd). F061_WIDE=1 adds the slow passes and prints the tables.

const QuestWorld := preload("res://systems/fable/f061/quest_world.gd")
const QuestSearch := preload("res://tools/fable/f061/quest_search.gd")
const PlansGuard := preload("res://systems/fable/f061/plans_guard.gd")
const GroundProbe := preload("res://tools/fable/f061/ground_probe.gd")
const STUCK_KINDS: Array[String] = ["blank", "stuck", "loop", "back", "reload"]
const CARD_PATH: Array[String] = ["repair_bench", "dump", "dump", "dump", "buy_chest", "buy_baler", "sell", "sell", "sell", "tower",
	"juno", "clean", "bot_bay", "scoopie", "clean", "scoopie", "clean", "clean", "haulbug", "base2", "west_bank", "west_bank", "bridge",
	"cross", "east_bank", "cross", "walk", "garden_work", "garden_work", "garden_work", "garden_work", "garden_work", "wake"]

var q: QuestWorld
var srch: QuestSearch
var wide := false


func before_all() -> void:
	wide = OS.get_environment("F061_WIDE") != ""


func before_each() -> void:
	q = QuestWorld.new()
	q.open(self)
	srch = QuestSearch.new(q)


func after_each() -> void:
	q.close()


func _none(kinds: Array[String], what: String) -> void:
	for kind: String in kinds:
		var f := srch.shortest(kind)
		assert_eq(srch.count(kind), 0, "%s: %s %s" % [what, kind, str(f)])


func test_the_card_leads_a_new_landing_to_the_windpump() -> void:
	var fresh := q.fresh()
	srch.explore(fresh, 0, "fresh")
	assert_eq(srch.card_path(q.key(fresh)), CARD_PATH, "the card's own way, move by move")
	assert_eq(QuestSearch.trip(CARD_PATH), "HEHG", "home bank, east bank, back over the bridge, Garden Row")
	var budget := 3 if wide else 2
	var n := srch.explore(fresh, budget, "fresh")
	assert_false(srch.hit_limit)
	assert_gt(n, 1000, "states within %d off-card moves" % budget)
	_none(STUCK_KINDS + (["coil"] as Array[String]), "fresh crash")
	var trips := srch.trips()
	for shape: String in trips:
		assert_false("EHE" in shape, "no state sends Lumi over the bridge three times: %s" % shape)
	if wide:
		print("[F061] fresh crash, %d off-card moves: %d states, trips %s" % [budget, n, str(trips)])


func test_early_errands_never_strand_the_card() -> void:
	var fresh := q.fresh()
	srch.explore(fresh, 0, "fresh")
	var path := srch.card_states(fresh)
	assert_eq(path.size(), CARD_PATH.size() + 1)
	var starts := 0
	var states := 0
	for i: int in path.size():
		for name: String in QuestSearch.DETOURS:
			var got: Dictionary = srch.after(path[i], QuestSearch.DETOURS[name])
			if (got.made as Array).size() != (QuestSearch.DETOURS[name] as Array).size():
				continue  # this state does not allow the whole errand
			starts += 1
			states += srch.explore(got.s, 0, name)
			_none(STUCK_KINDS + (["coil"] as Array[String]), "%s after %d card moves" % [name, i])
			var k0: String = q.key(got.s)
			q.restore(srch.states[_last(k0)].s)
			assert_true(q.arrived(), "%s after %d card moves: the card still ends at the Windpump" % [name, i])
	assert_gt(starts, 250)
	if wide:
		print("[F061] early errands: %d starts, %d states" % [starts, states])


func _last(k: String) -> String:
	var seen: Dictionary = {}
	while srch.next_on_card.has(k) and not seen.has(k):
		seen[k] = true
		k = srch.next_on_card[k][0]
	return k


func test_older_saves_follow_the_card_to_the_windpump() -> void:
	q.fresh()
	var saves := srch.old_saves()
	assert_gt(saves.size(), 350)
	var states := 0
	var coil: Dictionary = {}
	for e: Dictionary in saves:
		var s := q.start(e.save)
		states += srch.explore(s, 1 if wide else 0, e.name)
		_none(STUCK_KINDS, e.name)
		if srch.count("coil") > 0:
			coil[e.name] = srch.shortest("coil").trace
	if wide:
		print("[F061] older saves: %d starts, %d states, rocket before the coil in %d: %s" % [saves.size(), states, coil.size(), str(coil)])
		for name: String in coil:
			assert_string_contains(name, "v4 order, on 'shuttle'", "only the main line's shuttle step")


## The one fault. A save of the main line's goal order that stood on "Build the shuttle" keeps
## flags.shuttle_plans through the load, so Garden Row's rocket spot is open before the coil.
func _main_line_save(river: String) -> Dictionary:
	q.fresh()
	for e: Dictionary in srch.old_saves():
		if e.family == "v4 order" and e.step == "shuttle" and e.river == river and not e.rocket:
			return e.save
	return {}


func test_main_line_save_can_build_the_rocket_before_the_coil(river: String = use_parameters(["no river", "old shore", "bridge down", "both banks done"])) -> void:
	var save := _main_line_save(river)
	assert_false(save.is_empty())
	var s := q.start(save)
	assert_eq(q.step_id(), "hub_fly_2", "the load puts it on the walk")
	assert_true(GameState.flags.get("shuttle_plans", false), "PENDING INTEGRATION: the load keeps the plans (remove with the fix)")
	srch.explore(s, 1, river)
	_none(STUCK_KINDS, river)
	assert_gt(srch.count("coil"), 0, "PENDING INTEGRATION: the rocket can be built before the Windpump wakes")
	var trace: Array = srch.shortest("coil").trace
	assert_eq(trace[-1], "*rocket")
	assert_eq(trace[-2], "walk", "on arrival, with nothing done at Garden Row")
	var unguarded := srch.card_path(q.key(s))
	# The same save with the proposed rule.
	q.guard = PlansGuard
	s = q.start(save)
	assert_false(GameState.flags.has("shuttle_plans"))
	srch.explore(s, 2, river)
	_none(STUCK_KINDS + (["coil"] as Array[String]), river + ", guarded")
	assert_eq(srch.card_path(q.key(s)), unguarded, "the card's way is the same")
	q.restore(srch.states[_last(q.key(s))].s)
	assert_true(q.arrived())
	q.make("walk")  # the card after the wake is "Build the rocket"
	assert_eq(q.card_id(), "shuttle")
	assert_true(GameState.flags.get("shuttle_plans", false), "the step gives the plans back when it starts")
	assert_true(q.can("rocket"), "and the rocket spot opens then")


func test_the_rule_changes_no_other_save() -> void:
	q.fresh()
	var changed: Array[String] = []
	for e: Dictionary in srch.old_saves():
		q.guard = null
		var plain := q.key(q.start(e.save))
		q.guard = PlansGuard
		if q.key(q.start(e.save)) != plain:
			changed.append(str(e.name))
	q.guard = PlansGuard
	var fresh := q.fresh()
	srch.explore(fresh, 0, "fresh, guarded")
	assert_eq(srch.card_path(q.key(fresh)), CARD_PATH)
	for name: String in changed:
		assert_string_contains(name, "v4 order, on 'shuttle'")
	assert_eq(changed.size(), 5, "one per river state without a home rocket: %s" % str(changed))


## The same fault on the game's own functions alone, without the search or its world.
func test_real_load_leaves_the_rocket_spot_open() -> void:
	var garden := FarYard.rocket_base("verdance")
	assert_gt(garden, 0)
	GameState.flags = {"objective_step": Objectives.ORDER_V4.find("shuttle"), "shuttle_plans": true,
		"objectives_v2": true, "objectives_v3": true, "objectives_v4": true}
	GameState.orbit = {}
	GameState.world = {}
	Bellford.inst = null
	var o: Objectives = autofree(Objectives.new())
	o.chain = Economy.read_json(Objectives.PATH)["objectives"]
	o.step = int(GameState.flags["objective_step"])
	o._drop_zone_step()
	o._late_rocket_steps()
	o._drop_planting_steps()
	o._journey_steps()
	assert_eq(str(o.chain[o.step].id), "hub_fly_2")
	assert_false(HubPlan.woken(garden))
	assert_true(FarYard.rocket_wanted("verdance", garden), "PENDING INTEGRATION: open before the Windpump wakes")
	assert_true(PlansGuard.apply(o))
	assert_false(FarYard.rocket_wanted("verdance", garden))
	assert_false(PlansGuard.apply(o), "a second load has nothing to take back")
	# The order just before the walk is already handled by the game.
	var before: Array[String] = []
	for d: Dictionary in o.chain:
		before.append(str(d.id))
	before.erase("shuttle")
	before.insert(before.find("hub_fly_2"), "shuttle")
	GameState.flags = {"objective_step": before.find("shuttle"), "shuttle_plans": true, "objectives_v2": true,
		"objectives_v3": true, "objectives_v4": true, "objectives_v5": true}
	o.step = int(GameState.flags["objective_step"])
	o._journey_steps()
	assert_false(FarYard.rocket_wanted("verdance", garden))


## The world above walks to Garden Row from the home bank. On the globe's own placement (the shore
## choice and the river side it may flip, which a plain BellfordRiver.carve does not do) that holds.
func test_garden_row_stands_on_the_home_side_of_the_wend() -> void:
	var g := GroundProbe.new()
	g.build(4471)
	var r := g.report()
	g.free_all()
	if wide:
		print("[F061] ground, seed 4471: %s" % str(r))
	assert_true(r.shore_chosen, "the shore base was chosen with the river in place")
	assert_false(r.garden_east_of_river_line, "Garden Row is on the home side of the river's line")
	assert_true(r.straight_line_dry, "the straight line from the home pad crosses no water")
	assert_between(float(r.straight_m), 1000.0, 1900.0, "data/journey.json second.from_home_m")
	assert_gt(float(r.home_to_garden_m), 0.0, "a walk on land from home, no bridge")
	assert_gt(float(r.east_town_to_garden_m), float(r.home_to_garden_m) + 500.0, "from the east town with no bridge it is much farther")
	assert_gt(float(r.home_to_east_town_no_bridge_m), 2000.0, "the way round the Wend to the east town is long")
