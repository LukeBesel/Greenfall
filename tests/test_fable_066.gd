extends GutTest
## F066. Garden Row out of sequence (tools/fable/f066/garden_model.gd; docs/fable/F066.md): every
## order of walking, flying, waking, building and Continue around the Windpump, the first rocket and
## the failed flight keeps the lift coil, the story order, the way back and one reward per base.
## F066_FULL=1 searches all five modelled bases (about 2 minutes a start state) and prints the totals.

const Model := preload("res://tools/fable/f066/garden_model.gd")
const TWICE := "the landing list (orbit.hubs_flown) names a base twice"

var _save: Dictionary
var _research: Dictionary
var _active: String
var m: RefCounted


func before_each() -> void:
	_save = GameState.to_dict().duplicate(true)
	_research = Research.state().duplicate(true)
	_active = HubPlan.active_planet
	m = Model.new()
	if OS.get_environment("F066_FULL") == "":
		m.sites.assign([Model.HOME, Model.GARDEN, Model.GANTRY, Model.SIDE])


func after_each() -> void:
	m.free_nodes()
	GameState.from_dict(_save)
	var st := Research.state()
	st.clear()
	st.merge(_research)
	Research.reload()
	HubPlan.active_planet = _active
	HubPlan.reload()


func _report(name: String, r: Dictionary) -> void:
	print("[f066] %s: %d states, %d edges, complete=%s" % [name, r.states, r.edges, r.complete])
	for f: Dictionary in r.faults:
		print("[f066]   FAULT %s <- %s" % [f.faults[0], " > ".join(f.trace)])
	print("[f066]   dead ends: %d%s" % [r.dead.size(), "" if r.dead.is_empty() else "  first: " + " > ".join(r.dead[0])])
	for o: String in r.outcomes:
		print("[f066]   end: %s x%d  e.g. %s" % [o, r.outcomes[o][0], " > ".join(r.outcomes[o][1])])


func _run(trace: Array) -> void:
	m.tick()
	for a: String in trace:
		if a == "continue":
			m.do_continue()
		else:
			assert_has(m.actions(), a, "'%s' is open after %s" % [a, str(trace.slice(0, trace.find(a)))])
			m.act(a)
		m.tick()
		var bad: Array[String] = m.audit()
		bad.erase(TWICE)  # the side finding has its own test
		assert_eq(bad, [] as Array[String], "after '%s'" % a)


func _run_quiet(trace: Array) -> void:
	m.tick()
	for a: String in trace:
		if a == "continue":
			m.do_continue()
		else:
			m.act(a)
		m.tick()


## The landing list is modelled as the game keeps it, so its one known fault (the side finding in
## docs/fable/F066.md) may show up. Nothing else may.
func _clean_search(name: String) -> Dictionary:
	var r: Dictionary = m.search()
	_report(name, r)
	assert_true(r.complete, name + ": the whole space was searched")
	for f: Dictionary in r.faults:
		assert_eq(f.faults[0], TWICE, name + ": no other rule breaks")
	assert_eq(r.dead.size(), 0, name + ": every state can still reach the repaired frame")
	assert_gt(r.outcomes.size(), 0, name + ": the stretch can be finished")
	return r


func test_arriving_before_the_story_asks_keeps_coil_order_and_one_reward() -> void:
	m.start("hex")  # six steps before "Walk to Garden Row"
	_clean_search("early scout")


func test_every_order_from_the_walk_step_is_sound() -> void:
	m.start("hub_fly_2")
	var r := _clean_search("from the walk")
	assert_true(r.outcomes.has("failed flight played"))


## SIDE FINDING: the game's own landing list names a base again after every Continue (JSON turns
## the list into floats and Array.has(int) no longer finds them). The proposed comparison holds.
func test_the_landing_list_grows_after_continue_as_the_game_keeps_it() -> void:
	var trace := ["walk:9", "work", "wake", "rocket", "fly:0", "continue", "fly:9", "continue", "fly:0", "continue", "fly:9"]
	m.start("hub_fly_2")
	m.fix_flown = true
	_run_quiet(trace)
	assert_eq((GameState.orbit["hubs_flown"] as Array).size(), 2, "with the integer comparison")
	assert_eq(m.audit(), [] as Array[String])
	m.start("hub_fly_2")
	m.fix_flown = false
	_run_quiet(["walk:9", "work", "wake", "rocket", "fly:0", "continue", "fly:9", "continue", "fly:0", "continue", "fly:9"])
	assert_eq((GameState.orbit["hubs_flown"] as Array).size(), 4, "two bases, four entries: " + str(GameState.orbit["hubs_flown"]))
	assert_has(m.audit(), TWICE)


func test_a_save_with_a_home_built_rocket_is_sound() -> void:
	m.start("hub_fly_2", true)
	_clean_search("legacy home rocket")


func test_the_audit_sees_planted_faults() -> void:
	for pair: Array in [["double_gift", "its price and gift say"], ["lose_coil", "lift coil"], ["recount", "hubs_woken counts"]]:
		m.start("hub_fly_2")
		m.planted = pair[0]
		var r: Dictionary = m.search(4000)
		var hit := false
		for f: Dictionary in r.faults:
			hit = hit or str(f.faults[0]).contains(pair[1])
		assert_true(hit, "planted '%s' is reported" % pair[0])
		m.planted = ""


## The case in the task: at Garden Row before the failed flight, and back there after it.
func test_garden_row_before_and_after_the_failed_flight() -> void:
	m.start("robot")
	var cubes: float = GameState.get_currency("cubes").to_float()
	_run(["walk:9", "continue", "work", "wake", "continue"])
	assert_true(GameState.flags.get("rocket_piece_repair", false), "the coil is recovered early")
	assert_eq(m.step_id(), "robot", "the card keeps its own step")
	var paid: float = GameState.get_currency("cubes").to_float() - cubes
	_run(["walk:0", "story"])
	assert_eq(m.step_id(), "shuttle", "the walk and the wake are not asked for twice")
	assert_eq(GameState.get_currency("cubes").to_float() - cubes, paid, "and pay nothing more")
	_run(["walk:9", "rocket", "continue"])
	paid = GameState.get_currency("cubes").to_float() - cubes
	_run(["fly:7"])
	assert_true(GameState.flags.get("rocket_frame_bent", false), "the first flight fails")
	assert_eq(m.step_id(), "hub_wake_3")
	_run(["fly:9", "continue"])
	assert_eq(m.at, Model.GARDEN, "the bent rocket flies back")
	assert_true(GameState.flags.get("rocket_piece_repair", false) and GameState.flags.get("rocket_frame_bent", false))
	assert_eq(GameState.get_currency("cubes").to_float() - cubes, paid, "the return pays nothing")
	_run(["fly:0", "fly:7", "continue"])
	assert_eq(int(m.ledger.diversions), 1, "the failure does not repeat")
	_run(["work", "wake", "continue"])
	assert_false(GameState.flags.has("rocket_frame_bent"))
	assert_true(m.finished())


## FINDING: a walk into Gantry Works before the first flight removes the failed flight for good.
func test_walking_into_gantry_works_skips_the_failed_flight_today() -> void:
	m.start("hub_fly_2")
	_run(["walk:9", "work", "wake", "rocket", "walk:7", "walk:9"])
	assert_false(HubHop.first_diversion("verdance", 9, 7), "the game's rule: Gantry Works was seen on foot")
	assert_true(m.proposed_diversion(9, 7), "the candidate still fails the first flight")
	_run(["fly:7"])
	assert_eq(int(m.ledger.diversions), 0)
	assert_false(GameState.flags.get("rocket_frame_bent", false), "today the frame is never bent")
	assert_eq(m.step_id(), "hub_wake_3", "yet the card asks to reinforce the frame")


func test_the_candidate_rule_keeps_the_failed_flight_and_stays_sound() -> void:
	m.start("hub_fly_2")
	m.divert_rule = "proposed"
	var r := _clean_search("candidate rule")
	for o: String in r.outcomes:
		assert_false(o.contains("by flight") and not o.contains("before"), "no clean first flight into Gantry Works: " + o)
