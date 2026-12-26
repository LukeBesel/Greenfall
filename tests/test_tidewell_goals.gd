extends GutTest
## Tidewell's goals after the story (data/planets/tidewell/route.json "goals"): what the card shows for them.

const LOADED: Array[String] = ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5", "objectives_journey",
	"research_grant_v9", "onboard_brief", "wren_briefed"]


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


class Sites extends OrbitSites:
	var share: float = 0.0
	func planet_fraction() -> float:
		return share


var _save: Dictionary
var _prev: Array


func before_each() -> void:
	_save = GameState.to_dict()
	_prev = [CradleMode.profile, CradleMode.persist, PlanetCfg.current, HubPlan.active_planet, Homeward.hud_override, TranslationServer.get_locale()]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	TranslationServer.set_locale("en")
	for f: String in LOADED:
		GameState.flags[f] = true
	var k: int = Homeward.planet_index("tidewell")
	Homeward.make_planet_world(k)
	CradleMode.profile["current"] = Homeward.world_of(k)
	Homeward.state().drive = 5
	PlanetCfg.current = "tidewell"
	HubPlan.active_planet = "tidewell"


func after_each() -> void:
	CradleMode.profile = _prev[0]
	CradleMode.persist = _prev[1]
	PlanetCfg.current = _prev[2]
	HubPlan.active_planet = _prev[3]
	Homeward.hud_override = _prev[4]
	TranslationServer.set_locale(_prev[5])
	GameState.from_dict(_save)


func _goals() -> Array:
	return PlanetSteps.goals([], "tidewell")


## Tidewell's card with the story done and `share` of the planet clean.
func _card(share: float = 0.0) -> Objectives:
	var w := World.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	w.orbit = autofree(SliceOrbit.new())
	w.orbit.w = w
	var s: Sites = autofree(Sites.new())
	s.so = w.orbit
	s.sm = autofree(SiteManager.new())
	s.sm.planet_id = "tidewell"
	s.share = share
	w.orbit.sites = s
	Homeward.hud_override = share
	w.goals = autofree(Goals.new())
	w.goals.world = w
	w.goals.load_chain()
	var o: Objectives = autofree(Objectives.new())
	o.world = w
	o.revealed = true
	o.chain = PlanetSteps.objectives([], "tidewell")
	o.step = o.chain.size()
	w.objectives = o
	return o


## The goals before `id` are done.
func _come_to(id: String) -> void:
	var ids: Array = _goals().map(func(g: Dictionary) -> String: return str(g["id"]))
	GameState.flags["goals_done"] = ids.slice(0, ids.find(id))


## The card writes a goal's pay over its "desc" (Objectives.current()): only a "why" is ever read.
func test_every_goal_shows_its_own_line_on_the_card() -> void:
	for g: Dictionary in _goals():
		_come_to(str(g["id"]))
		var card: Dictionary = _card().current()
		assert_eq(str(card.get("id", "")), str(g["id"]), "its turn on the card")
		if g["id"] == "tw_drive_6":  # its line is in data/story_reasons.json
			continue
		assert_ne(str(g.get("why", "")), "", "%s has a line" % g["id"])
		assert_true(str(card["desc"]).begins_with(str(g.get("why", "?"))), "%s shows it: %s" % [g["id"], card["desc"]])
		assert_string_contains(str(card["desc"]), Currencies.local_unit("tidewell"), "and what it pays")
