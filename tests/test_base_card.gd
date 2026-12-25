extends GutTest
## [one-step] The small base card under the compass (HubPurpose._refresh), on all five planets with their
## real bases and routes. One order at a time: while the goal card asks for something else the small card
## only names the base; it says the base's job once Lumi has begun there, or when there is no goal; while
## the goal is this base's own job it stays away, and at a base that is awake too.

const PLANETS: Array = ["verdance", "ochre", "tidewell", "rime", "anvil"]
const ERRAND := {"id": "errand", "type": "flag", "key": "an_errand", "text": "Build the signal tower"}
const LAND := 20  # hexes round each base

class World extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch
	var objectives: Objectives
	var tutorial: Tutorial
	var hud: HUD
	var launching := false

class GoalCard extends Objectives:
	var task := {}
	func current() -> Dictionary:
		return task

class Town extends HubPurpose:
	func landmark(_i: int) -> Dictionary:
		return {}
	func robots_at(_i: int) -> int:
		return 0
	func _outposts_here(_i: int) -> int:
		return 0

class Sites extends OrbitSites:
	func rocket_unlocked() -> bool:
		return true

var goal: GoalCard
var _save: Dictionary
var _prev: Array


func before_each() -> void:
	_save = GameState.to_dict()
	_prev = [CradleMode.profile, CradleMode.persist, PlanetCfg.current, HubPlan.active_planet]
	CradleMode.persist = false
	GameState.new_game()


func after_each() -> void:
	CradleMode.profile = _prev[0]
	CradleMode.persist = _prev[1]
	PlanetCfg.current = _prev[2]
	HubPlan.active_planet = _prev[3]
	GameState.from_dict(_save)


func _town(planet: String) -> Town:
	CradleMode.profile = CradleMode.default_profile()
	var k := Homeward.planet_index(planet)
	if k > 0:
		Homeward.make_planet_world(k)
		CradleMode.profile["current"] = Homeward.world_of(k)
	PlanetCfg.current = planet
	HubPlan.active_planet = planet
	GameState.flags["rocket_tier"] = 5
	var w: World = autofree(World.new())
	w.orbit = autofree(SliceOrbit.new())
	w.orbit.w = w
	var s: Sites = autofree(Sites.new())
	s.so = w.orbit
	w.orbit.sites = s
	s.sm = autofree(SiteManager.new())
	s.sm.planet_id = planet
	s.sm.cells = SphereCells.new(20 * LAND)
	s.sm.regions.resize(20)
	for i: int in 20:
		s.sm.sites.append({"cell": i, "transform": Transform3D(Basis(), Vector3(200 * i, 5, 0))})
		s.sm.regions[i] = PackedInt32Array(range(i * LAND, (i + 1) * LAND))
	var t: Town = autofree(Town.new())
	t.planet = planet
	t.sites = s
	t.sm = s.sm
	t.so = w.orbit
	s.purpose = t
	t._spot = Node3D.new()
	t.add_child(t._spot)
	t._way = Waypoint.new()
	t.add_child(t._way)
	t._build_ui()
	goal = autofree(GoalCard.new())
	goal.world = w
	goal.revealed = true
	w.objectives = goal
	return t


func _land_at(t: Town, i: int) -> void:
	t.site = i
	HubPlan.state(i).merge({"seen": true, "base": t.clean_cells(i)}, true)
	t._refresh()


## What the small card tells the player to do now ("": nothing, only the name or no card).
func _order(t: Town) -> String:
	return t._card_body.text if t._card.visible and t._card_body.visible else ""


func _names_only(t: Town, i: int) -> bool:
	var nm := HubPlan.hub_name(t.planet, i)
	return t._card.visible and _order(t) == "" and t._card_title.text == nm.to_upper() and t.card_text == nm


func _far(planet: String) -> Array:
	return HubPlan.entries(planet).filter(func(e: Dictionary) -> bool: return not HubPlan.is_home(planet, int(e["site"])))


func test_no_goal_of_any_route_meets_a_second_order(planet: String = use_parameters(PLANETS)) -> void:
	var t := _town(planet)
	var route: Array = PlanetSteps.objectives(Economy.read_json(Objectives.PATH)["objectives"], planet).duplicate()
	route.append_array(PlanetSteps.goals(Economy.read_json("res://data/goals.json")["goals"], planet))
	assert_gt(route.size(), 10)
	var wrong: Array = []
	var here := 0
	for e: Dictionary in _far(planet):
		var i := int(e["site"])
		_land_at(t, i)
		for def: Dictionary in route:
			goal.task = def
			t._refresh()
			var id := str(def.get("id", ""))
			var its_own: bool = def.get("key", "") == "hubs_woken" and (not id.begins_with("hub_wake_") or id == "hub_wake_%d" % int(e["order"]))
			here += int(its_own)
			if (t._card.visible if its_own else not _names_only(t, i)):
				wrong.append("%s with the goal %s: '%s'" % [e["name"], id, t.card_text])
	assert_eq(wrong, [])
	assert_gt(here, 0, "the goal card wakes at least one base")


func test_a_base_says_its_job_once_lumi_has_begun_there(planet: String = use_parameters(PLANETS)) -> void:
	var t := _town(planet)
	var e: Dictionary = _far(planet)[1]
	var i := int(e["site"])
	goal.task = ERRAND
	_land_at(t, i)
	assert_true(_names_only(t, i), "the goal lies elsewhere: " + t.card_text)
	t.sm.cells.set_junk(t.sm.regions[i][0], 0.0)
	t._refresh()
	assert_true(_names_only(t, i), "one clean hex is no start: the goal card asks for those too")
	FarYard.mark_built(i, FarYard.BIN)
	t._refresh()
	var job := t.step_text(i, t.current_step(i))
	assert_ne(job, "")
	assert_eq(_order(t), job, "he built the bin: the next job here")
	assert_eq(t.card_text, "%s: %s" % [HubPlan.hub_name(planet, i), job])
	GameState.from_dict(GameState.to_dict().duplicate(true))
	t._refresh()
	assert_eq(_order(t), job, "and after a load")
	goal.task = {"id": "hub_wake_%d" % int(e["order"]), "type": "stat", "key": "hubs_woken", "target": 9, "_planet": planet}
	t._refresh()
	assert_false(t._card.visible, "the goal is this base now: the goal card says it alone")
	var next := int(_far(planet)[2]["site"])
	_land_at(t, next)
	assert_true(_names_only(t, next), "the goal is the base before: " + t.card_text)
	goal.task = {}
	t._refresh()
	assert_eq(_order(t), t.step_text(next, t.current_step(next)), "no goal at all: the base may ask")


func test_a_base_that_is_awake_adds_no_order(planet: String = use_parameters(PLANETS)) -> void:
	var t := _town(planet)
	var first := int(_far(planet)[0]["site"])
	var last := int(_far(planet)[-1]["site"])  # a side base, where the planet has one
	for i: int in [first, last]:
		FarYard.mark_built(i, FarYard.BIN)
		HubPlan.state(i)["woken"] = true
	for i: int in [first, last]:
		for def: Dictionary in [ERRAND, {"id": "hub_wake_3", "type": "stat", "key": "hubs_woken", "target": 2, "_planet": planet}]:
			goal.task = def
			_land_at(t, i)
			assert_false(t._card.visible, "%s, goal %s: '%s'" % [HubPlan.hub_name(planet, i), def.id, t.card_text])
	goal.task = {}
	t._refresh()
	assert_string_contains(_order(t), HubPlan.hub_name(planet, HubPlan.next_site(planet)), "no goal: the next flight, as before")


func test_the_restart_checklist_is_an_order_too() -> void:
	var t := _town("verdance")
	var list: Tutorial = autofree(Tutorial.new())
	(t.so.w as World).tutorial = list
	_land_at(t, 7)
	assert_true(_names_only(t, 7), t.card_text)
	list.step = Tutorial.STEPS.size()
	t._refresh()
	assert_ne(_order(t), "", "the checklist is done and no goal is up yet")


func test_the_way_home_has_the_screen_to_itself() -> void:
	var t := _town("anvil")
	goal.task = {"id": "home_return", "type": "ending", "_ending": true, "text": "Return to Landing Yard on Verdance"}
	_land_at(t, 11)  # Raincatch
	assert_false(t._card.visible)
