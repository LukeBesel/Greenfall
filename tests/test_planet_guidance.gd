extends GutTest
## [planet-guide] Verdance's guidance on the other planets: chapters on a planet's own route, a
## step's own hint, side-base visits, funded actions, return offers and pay on the card. The planets'
## real route.json, planet.json and currencies are used; only the chapter lists are fixtures.

const OTHERS: Array = ["ochre", "tidewell", "rime", "anvil"]
const HOME := 17
const Route := preload("res://story/survey_route.gd")
const LOADED: Array[String] = ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5", "objectives_journey", "research_grant_v9", "onboard_brief", "wren_briefed"]

class World extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch
	var field: SphereField
	var fleet: Fleet
	var goals: Goals
	var objectives: Objectives
	var wren: Wren
	var hud: Node
	func any_modal_open() -> bool:
		return false

class Notes extends Node:
	var notes: Array = []
	func notify(text: String, _kind: String = "info") -> void:
		notes.append(text)

class Walker extends Patch:
	func _ready() -> void:
		pass

class Town extends HubPurpose:
	var task := {}
	func current_step(_i: int) -> Dictionary:
		return task
	func step_text(_i: int, _d: Dictionary) -> String:
		return "Local work."

class Yard extends SphereFleet:
	func here_hub() -> int:
		return HOME

class Sites extends OrbitSites:
	func rocket_unlocked() -> bool:
		return true
	func planet_fraction() -> float:
		return 0.2

var _save: Dictionary
var _prev: Array


func before_each() -> void:
	_save = GameState.to_dict()
	_prev = [CradleMode.profile, CradleMode.persist, PlanetCfg.current, HubPlan.active_planet, Homeward.hud_override, Subtitles.current, Chapters._cfg, Objectives.quiet_until_ms]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Subtitles.current = null
	Objectives.quiet_until_ms = 0
	for f: String in LOADED:
		GameState.flags[f] = true


func after_each() -> void:
	CradleMode.profile = _prev[0]
	CradleMode.persist = _prev[1]
	PlanetCfg.current = _prev[2]
	HubPlan.active_planet = _prev[3]
	Homeward.hud_override = _prev[4]
	Subtitles.current = _prev[5]
	Chapters._cfg = _prev[6]
	Objectives.quiet_until_ms = _prev[7]
	GameState.from_dict(_save)


## Lands on a planet of the campaign: its world is the current one.
func _land(planet: String, drive: int = 5) -> void:
	var k := Homeward.planet_index(planet)
	Homeward.make_planet_world(k)
	CradleMode.profile["current"] = Homeward.world_of(k)
	Homeward.state().drive = drive
	PlanetCfg.current = planet
	HubPlan.active_planet = planet


func _world() -> World:
	var w := World.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	w.hud = Notes.new()
	w.add_child(w.hud)
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	return w


## The card as a load makes it, on the planet's real chain.
func _card(w: World) -> Objectives:
	var o := Objectives.new()
	add_child_autofree(o)
	o.set_process(false)
	o.world = w
	w.objectives = o
	return o


func _bare_card(w: World, chain: Array) -> Objectives:
	var o: Objectives = autofree(Objectives.new())
	o.world = w
	o.revealed = true
	o.chain = chain
	w.objectives = o
	return o


func _ids(planet: String) -> Array:
	return PlanetSteps.objectives([], planet).map(func(d: Dictionary) -> String: return str(d.id))


func _sites(w: World, planet: String, site: int) -> Town:
	w.orbit = autofree(SliceOrbit.new())
	w.orbit.w = w
	var s: Sites = autofree(Sites.new())
	s.so = w.orbit
	w.orbit.sites = s
	s.sm = autofree(SiteManager.new())
	s.sm.planet_id = planet
	for i: int in 20:
		s.sm.sites.append({"cell": i, "transform": Transform3D(Basis(), Vector3(200 * i, 5, 0))})
	var hp: Town = autofree(Town.new())
	hp.planet = planet
	hp.site = site
	hp.sites = s
	hp.sm = s.sm
	hp.so = w.orbit
	s.purpose = hp
	return hp


# --- Chapters ---------------------------------------------------------------------------------------

func _fixture(ids: Array) -> Array:
	return [{"id": "arrive", "title": "Boots down", "starts_at": ids[0], "line": "First line.", "done": "First done."},
		{"id": "quarter", "title": "First flight", "starts_at": "hub_fly_2", "line": "Second line.", "done": "Second done."},
		{"id": "third", "title": "Third base", "starts_at": "hub_wake_3", "line": "Third line.", "done": "Third done."},
		{"id": "last", "title": "The way on", "starts_at": ids[-1], "line": "Last line.", "done": "Last done."}]


func test_chapters_follow_the_planets_own_route(planet: String = use_parameters(OTHERS)) -> void:
	var ids := _ids(planet)
	Chapters._cfg = {planet: _fixture(ids)}
	PlanetCfg.current = "verdance"  # the lookup names its planet: the globe may be another one
	assert_eq(Chapters.story_ids(planet), ids)
	var starts: Array = [0, ids.find("hub_fly_2"), ids.find("hub_wake_3"), ids.size() - 1]
	for i: int in starts.size():
		assert_eq(Chapters.start_pos(Chapters.entry(i, planet), [], planet), starts[i])
	for s: int in ids.size():
		var want := 0
		for i: int in starts.size():
			if s >= int(starts[i]):
				want = i
		assert_eq(Chapters.of_step(s, [], planet), want, "%s: %s" % [planet, ids[s]])
		assert_eq(Chapters.of_step(s, ids, planet), want)
	assert_eq(Chapters.of_goal("", [], planet), 3, "after the route: the last chapter")


func test_a_chapter_can_start_at_the_planets_own_goal() -> void:
	Chapters._cfg = {"tidewell": [{"id": "a", "title": "A", "starts_at": "tw_pad"}, {"id": "b", "title": "B", "starts_at": "tw_sea20"}]}
	assert_eq(Chapters.of_step(_ids("tidewell").size() - 1, [], "tidewell"), 0)
	assert_eq(Chapters.of_goal("tw_drive_6", [], "tidewell"), 0)
	assert_eq(Chapters.of_goal("tw_sea20", [], "tidewell"), 1)
	assert_eq(Chapters.of_goal("tw_pct30", [], "tidewell"), 1)
	assert_eq(Chapters.start_pos({"starts_at": "home_drive_5"}, [], "tidewell"), -1, "Verdance's goals are not on this list")


func test_the_card_and_wren_mark_a_chapter_on_a_real_route() -> void:
	_land("ochre")
	var ids := _ids("ochre")
	Chapters._cfg = {"ochre": _fixture(ids)}
	GameState.flags["objective_step"] = ids.find("hub_fly_2") - 1
	GameState.flags["route_ids"] = Array(ids)
	var w := _world()
	var o := _card(w)
	assert_eq(o.chapter_label(), "Chapter 1 · Boots down")
	var view := ObjectiveCard.new()
	view.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(view)
	view.bind(o)
	assert_eq(view._chapter.text, "Chapter 1 · Boots down")
	GameState.flags["signal_tower"] = 1
	o.complete()
	assert_eq(ids[o.step], "hub_fly_2")
	assert_eq(o.chapter_label(), "Chapter 2 · First flight")
	assert_true(str((w.hud as Notes).notes[-1]).ends_with("First done."))
	o._hold = 0.0
	o._narrate()
	var heard: Array = w.wren._queue.map(func(l: Dictionary) -> String: return str(l.text))
	assert_true("Second line." in heard, "the id 'quarter' is only special on Verdance: %s" % [heard])
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_chapters_have_no_effect_until_a_planet_has_them() -> void:
	_land("rime")
	Chapters._cfg = {"verdance": [{"id": "x", "title": "X", "starts_at": "tower"}]}
	assert_eq(_card(_world()).chapter_label(), "")


# --- A step's own hint --------------------------------------------------------------------------------

func test_a_route_step_shows_its_own_hint_once_the_player_is_stuck() -> void:
	_land("ochre")
	var steps: Array = PlanetSteps.expand_own([{"id": "a", "text": "Do it", "desc": "Why.", "hint": "Try the {cube} key.", "type": "stat", "key": "cubes_cashed", "target": 3},
		{"id": "b", "text": "Next", "desc": "Why.", "type": "stat", "key": "cubes_cashed", "target": 9}], "ochre")
	var w := _world()
	w.patch = Walker.new()
	w.add_child(w.patch)
	var o := _bare_card(w, steps)
	o.waypoint = autofree(Waypoint.new())
	assert_eq(Objectives.texts(o.current())[1], "Why.", "the hint waits")
	o._refresh()
	assert_eq(o.situation, "")
	for i: int in ceili((Objectives.NUDGE_S + 1.0) / Objectives.REFRESH_S):
		o._nudge_tick(Objectives.REFRESH_S, o.current())
	o._refresh()
	assert_eq(o.situation, Objectives.glyphs("Try the {cube} key."))
	o.step = 1
	o._refresh()
	assert_eq(o.situation, "", "it leaves with its step")


# --- Percent steps, side bases and markers -------------------------------------------------------------

func test_the_route_itself_says_where_a_flight_or_a_visit_is_offered() -> void:
	var offers := {"ochre": ["ochre_green", "ochre_seed", "ochre_power", "ochre_charge"], "tidewell": ["tw_pct10", "tw_pct15", "tw_pct20", "tw_pct25"], "rime": ["rime_pipes", "rime_pct10"], "anvil": ["anvil_trail"]}
	for planet: String in OTHERS:
		var chain := PlanetSteps.objectives([], planet)
		assert_eq(chain.filter(Objectives.offers_survey_flight).map(func(d: Dictionary) -> String: return d.id), offers[planet])
		for d: Dictionary in chain:
			assert_eq(Objectives.yard_survey(d), d.type == "planet_pct", d.id)
			assert_eq(Route.surveys(d, planet), d.type == "planet_pct", "%s: planet-wide marker" % d.id)
	for d: Dictionary in Economy.read_json("res://data/goals.json").goals:
		assert_false(Objectives.yard_survey(d))
		if d.id in ["pct_17", "pct_21", "pct_25"]:
			assert_false(Route.surveys(d, "verdance"), "Verdance's milestones keep their launch work")


func test_away_work_counts_for_any_landing_step() -> void:
	# Before the first flight the landing yard counts, after it the whole planet.
	for planet: String in OTHERS:
		var chain := PlanetSteps.objectives([], planet)
		assert_eq(chain[0].key, "hexes_cleaned", planet)
		assert_true(Objectives.crew_lesson(chain[0]))
	assert_false(Objectives.crew_lesson({"id": "hex20", "key": "hexes_cleaned"}), "Verdance keeps its two")


func test_funded_work_at_a_far_base_names_its_action_and_local_price(planet: String = use_parameters(OTHERS)) -> void:
	_land(planet)
	var w := _world()
	var hp := _sites(w, planet, 1)
	var wake: Dictionary = PlanetSteps.steps_for(planet).filter(func(d: Dictionary) -> bool: return d.id == "hub_wake_2")[0]
	var o := _bare_card(w, [wake])
	hp.task = {"do": "build", "id": "bench"}
	var bill := FarYard.cost(planet, "bench")
	assert_false(o.current().has("_yard_offer"), "not before it is paid for")
	for id: String in bill:
		GameState.currencies[id] = BigNum.from_float(float(bill[id]))
	assert_eq(o.current().get("_yard_offer"), tr("Build %s") % FarYard.title("bench"))
	hp.task = {"do": "wake"}
	bill = HubPlan.wake_cost(planet)
	for id: String in bill:
		GameState.currencies[id] = BigNum.from_float(float(bill[id]))
	assert_eq(o.current().get("_yard_offer"), tr("Wake %s") % HubPlan.landmark_name(planet, 1))


func test_the_landmark_waits_for_its_price_everywhere() -> void:
	for planet: String in OTHERS:
		_land(planet)
		GameState.flags["rocket_tier"] = 5
		GameState.currencies = {}
		var hp := _sites(_world(), planet, 1)
		assert_false(hp._landmark_due(true, true), planet)
		var bill := HubPlan.wake_cost(planet)
		for id: String in bill:
			GameState.currencies[id] = BigNum.from_float(float(bill[id]))
		assert_true(hp._landmark_due(true, true), planet)


func test_side_bases_join_the_count_after_the_main_path(planet: String = use_parameters(OTHERS)) -> void:
	_land(planet)
	var main := HubPlan.main_total(planet)
	var total := HubPlan.entries(planet).size()
	assert_eq(HubPlan.awake_progress(planet), Vector2i(1, main))
	for e: Dictionary in HubPlan.entries(planet):
		if HubPlan.is_main(planet, e.site) and e.site != 0:
			HubPlan.state(e.site)["woken"] = true
	assert_eq(HubPlan.awake_progress(planet), Vector2i(main, main), "the ending of this planet's route")
	if main == total:
		return  # every base is on this planet's main path
	HubPlan.state(HubPlan.next_site(planet))["woken"] = true
	assert_eq(HubPlan.awake_progress(planet), Vector2i(main + 1, total))


# --- Coming back ----------------------------------------------------------------------------------------

func test_a_return_visit_offers_one_paid_survey_then_the_rest_of_the_land() -> void:
	_land("tidewell", 6)
	Homeward.make_planet_world(Homeward.planet_index("rime"))
	CradleMode.profile["current"] = Homeward.world_of(Homeward.planet_index("tidewell"))
	Homeward.hud_override = 0.2
	assert_eq(Homeward.current_planet(), Homeward.planet_index("tidewell"))
	assert_true(Goals.can_revisit(Homeward.current_planet()))
	var w := _world()
	_sites(w, "tidewell", 0)
	w.orbit.layers = autofree(OrbitLayers.new())
	w.goals = autofree(Goals.new())
	w.goals.world = w
	w.goals.load_chain()
	var own: int = w.goals.chain.size()
	w.goals.current()
	assert_eq(w.goals.chain.size(), own + 1)
	var job: Dictionary = w.goals.chain[-1]
	assert_true(Goals.is_return(job.id))
	assert_false(str(job.text).contains("Verdance"))
	assert_false(tr(Objectives.goal_reason(job)).contains("Verdance"))
	assert_gt(float(job.target), 0.2)
	assert_eq(job.reward, w.goals.cfg.verdance_return_reward)
	# Another load keeps the accepted finish line.
	w.goals.load_chain()
	w.goals.current()
	assert_eq(w.goals.chain[-1].target, job.target)


func test_no_return_survey_before_flying_on_or_with_the_feature_off() -> void:
	_land("ochre", 5)
	assert_false(Goals.can_revisit(1), "Lumi has not left yet")
	Homeward.make_planet_world(2)
	CradleMode.profile["current"] = Homeward.world_of(1)
	assert_true(Goals.can_revisit(1))
	assert_false(Goals.can_revisit(4), "nothing after the last planet")
	var block: Dictionary = PlanetCfg.all()["ochre"]
	block["features"] = {"guidance": false}
	assert_false(Goals.can_revisit(1))
	assert_false(Objectives.crew_lesson({"_planet": "ochre", "key": "hexes_cleaned"}))
	assert_eq(HubPlan.awake_progress("ochre").y, HubPlan.main_total("ochre"))
	block.erase("features")


func test_back_on_ochre_the_card_never_goes_blank() -> void:
	_land("ochre", 5)
	Homeward.make_planet_world(2)
	CradleMode.profile["current"] = Homeward.world_of(1)
	Homeward.hud_override = 0.2
	Homeward.mark_beat(StoryArc.exit_beat(2))
	var w := _world()
	var hp := _sites(w, "ochre", 0)
	w.goals = autofree(Goals.new())
	w.goals.world = w
	var o := _bare_card(w, PlanetSteps.objectives([], "ochre"))
	o.step = o.chain.size()
	o._refresh_route()
	assert_eq(o.current().get("id"), "home_restore")
	assert_eq(o.current().get("target"), 0.25)
	# Landing at an unfinished side base puts its own steps on the card. (All of Ochre's bases are on
	# its main path: two are taken off it here.)
	var plan: Dictionary = HubPlan.planet_data("ochre")["hub_defaults"]
	var was: Variant = plan["main_path"]
	plan["main_path"] = 6
	var side: int = HubPlan.entries("ochre")[-1].site
	for e: Dictionary in HubPlan.entries("ochre"):
		HubPlan.state(e.site)["woken"] = e.site != 0 and e.site != side
	HubPlan.state(side)["seen"] = true
	hp.site = side
	hp.task = {"do": "clean", "have": 0, "need": 6}
	o._refresh_route()
	assert_eq(o.current().text, tr("Wake %s") % HubPlan.hub_name("ochre", side))
	hp.site = 0
	o._refresh_route()
	assert_eq(o.current().get("id"), "home_restore")
	plan["main_path"] = was


func test_a_sleeping_side_base_says_how_to_wake_it_on_the_first_stay_too() -> void:
	_land("anvil", 6)
	assert_false(Goals.can_revisit(Homeward.current_planet()), "Lumi has not flown on")
	var side: int = HubPlan.entries("anvil")[-1].site  # Old Smelt
	assert_false(HubPlan.is_main("anvil", side))
	for step: Dictionary in HubPlan.chain("anvil", side):
		assert_ne(step["do"], "robot", "its crew rides in: by then one robot costs thousands of Parts")
	for e: Dictionary in HubPlan.entries("anvil"):
		HubPlan.state(e.site)["woken"] = e.site != 0 and e.site != side
	HubPlan.state(side)["seen"] = true
	var w := _world()
	var hp := _sites(w, "anvil", side)
	hp.task = {"do": "clean", "have": 0, "need": 6}
	w.goals = autofree(Goals.new())
	w.goals.world = w
	w.goals.chain = [{"id": "anvil_g_pct100", "text": "Finish cleaning Anvil", "type": "planet_pct", "target": 1.0, "reward": {}}]
	var o := _bare_card(w, PlanetSteps.objectives([], "anvil"))
	o.step = o.chain.size()
	o._refresh_route()
	assert_eq(o.current().text, tr("Wake %s") % HubPlan.hub_name("anvil", side))
	HubPlan.state(side)["woken"] = true
	o._refresh_route()
	assert_eq(o._visiting_yard, -1, "awake: back to the goal")


func test_a_percent_goal_shows_its_pay_on_the_card() -> void:
	_land("tidewell", 6)
	var w := _world()
	w.goals = autofree(Goals.new())
	w.goals.world = w
	w.goals.chain = [{"id": "tw_pct30", "text": "Clean 30% of Tidewell", "type": "planet_pct", "target": 0.0, "reward": {"cubes": 500}, "why": "The reef needs it."}]
	var o := _bare_card(w, [])
	assert_string_contains(o.current().desc, "The reef needs it.", "a goal may say why itself")
	assert_string_contains(o.current().desc, Currencies.local_unit("tidewell"))
	o._goal_seen = 0
	var seen := []
	o.completed.connect(func(_i: int) -> void: seen.append(o.survey_payment.duplicate()))
	o._complete_goal()
	assert_eq(seen[0].get("reward"), {"cubes": 500})
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


# --- The first crew, in local money ------------------------------------------------------------------------

func test_the_next_hire_is_quoted_in_local_money() -> void:
	_land("rime")
	var w := _world()
	w.fleet = autofree(Yard.new())
	w.fleet.world = w
	w.fleet.crew = autofree(SphereCrew.new())
	w.fleet.crew.hub_cell = HOME
	w.fleet.crew.planet_id = "rime"
	for i: int in 2:
		w.fleet.crew.units.append({"type": "scoopie", "role": "clean", "hub": HOME})
	GameState.flags["bench_tier"] = 2
	Research.grant("salvage_logic")
	Research.unlock_story("haul_rig")
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	var o := _bare_card(w, [PlanetSteps.objectives([], "rime")[0]])
	var card := o.current()
	assert_eq(card.get("_hire_name"), tr("Haul Bug"))
	assert_string_contains(card.desc, Currencies.local_unit("rime"))
	assert_false(str(card.desc).contains("cube"), card.desc)
	GameState.currencies = {"cubes": w.fleet.build_cost("haulbug"), "parts": w.fleet.build_parts("haulbug")}
	assert_true(o.current().get("_haul_offer", false))


func test_every_planet_has_the_guidance_by_default() -> void:
	for planet: String in OTHERS + ["verdance"]:
		assert_true(PlanetSteps.guided(planet), planet)


func test_a_planets_story_file_can_word_the_generated_steps() -> void:
	for pid: String in OTHERS:
		var steps: Dictionary = PlanetFiles.read(pid, "story.json").get("steps", {})
		var ids: Array = PlanetSteps.steps_for(pid).map(func(d: Dictionary) -> String: return str(d.id))
		for id: String in steps:
			assert_true(id in ids, "%s: %s is a base step" % [pid, id])
			assert_eq(PlanetSteps._by_planet(pid, id), str(steps[id].why))
		assert_eq(PlanetSteps._by_planet(pid, "no_such_step"), "")
