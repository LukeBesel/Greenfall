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


func test_with_the_hud_hidden_this_card_still_says_the_job() -> void:
	var was := Settings.hud_mode
	var t := _town("anvil")
	goal.task = ERRAND
	Settings.hud_mode = Settings.HudMode.HIDDEN
	_land_at(t, 11)
	assert_eq(_order(t), t.step_text(11, t.current_step(11)), "the goal card is off the screen: no second order")
	Settings.hud_mode = Settings.HudMode.MINIMAL
	t._refresh()
	assert_true(_names_only(t, 11), "the goal card is back: " + t.card_text)
	Settings.hud_mode = was


func test_the_way_home_has_the_screen_to_itself() -> void:
	var t := _town("anvil")
	goal.task = {"id": "home_return", "type": "ending", "_ending": true, "text": "Return to Landing Yard on Verdance"}
	_land_at(t, 11)  # Raincatch
	assert_false(t._card.visible)


# --- [base-card] Its letters, in front of masts and ladders ------------------------------------------

## Raincatch with its job on the card, so both lines show, in the tree where Text size reaches them.
func _raincatch(factor: float) -> Town:
	var t := _town("anvil")
	t.remove_child(t._layer)
	add_child_autofree(t._layer)
	ReadableUI.set_scale(factor, get_tree())
	goal.task = ERRAND
	FarYard.mark_built(11, FarYard.BIN)
	_land_at(t, 11)
	return t


func test_the_letters_stand_out_whatever_is_behind_the_card(factor: float = use_parameters([1.0, 1.3])) -> void:
	var t := _raincatch(factor)
	assert_ne(_order(t), "")
	var lines := {t._card_title: UITheme.ICE, t._card_body: UITheme.CREAM}
	for l: Label in lines:
		var px := l.get_theme_font_size("font_size")
		var edge := l.get_theme_constant("outline_size")
		var shade := l.get_theme_constant("shadow_outline_size")
		assert_gte(edge, ceili(px * 0.4), "the dark edge grows with the letters (%d px)" % px)
		assert_gt(shade, edge, "a softer shadow round the edge")
		var ink := l.get_theme_color("font_outline_color")
		var soft := l.get_theme_color("font_shadow_color")
		assert_between(soft.a, 0.2, 0.6, "soft: the card stays see-through")
		var seen: Array[Color] = []
		for world: Color in [Color.WHITE, Color(0.8, 0.85, 0.9), Color.BLACK]:
			var bg := world
			for layer: Color in [Color(ObjectiveCard.PLATE, ObjectiveCard.PLATE_ALPHA), soft, ink]:
				bg = ColorCheck.over(layer, bg)
			seen.append(bg)
			assert_gte(ColorCheck.contrast(lines[l], bg), 7.0, "on %s" % world.to_html(false))
		assert_lt(ColorCheck.contrast(seen[0], seen[2]), 1.3, "a white mast on a black sky does not show beside a letter")
	assert_eq(t._card_body.get_theme_font_size("font_size"), roundi(15 * factor))
	ReadableUI.set_scale(Settings.text_factor(), get_tree())


func test_a_long_job_in_large_letters_keeps_clear_of_the_goal_card() -> void:
	var was := TranslationServer.get_locale()
	var t := _raincatch(1.3)
	var screen := t._card.get_parent() as Control
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.size = Vector2(1280, 720)
	var wrapped := 0
	for lang: String in Settings.SYSTEM_LOCALES:
		TranslationServer.set_locale(lang)
		# Rime's heat pipe has the longest job of all bases.
		t._card_body.text = TranslationServer.translate("Pull the lever and send warmth down the pipe. Joints mended: %d / %d") % [0, 5]
		t._fit_body()
		await wait_process_frames(3)
		assert_lte(t._card.get_global_rect().end.x, 1280.0 - HudReadable.SAFE - ObjectiveCard.W, lang)
		assert_eq(t._card_body.get_visible_line_count(), t._card_body.get_line_count(), lang)
		wrapped += int(t._card_body.get_line_count() > 1)
	assert_gt(wrapped, 0, "the longest take a second line")
	TranslationServer.set_locale("en")
	t._refresh()
	await wait_process_frames(3)
	assert_eq(t._card_body.get_line_count(), 1, "a short job is one line again: " + _order(t))
	assert_lt(t._card.size.y, 70.0, "and the card is low again")
	TranslationServer.set_locale(was)
	ReadableUI.set_scale(Settings.text_factor(), get_tree())


func test_the_card_itself_looks_as_before() -> void:
	var t := _raincatch(1.0)
	assert_eq(ObjectiveCard.PLATE_ALPHA, 0.5, "see-through")
	assert_true(t._card.is_in_group(ObjectiveCard.QUIET))
	assert_eq(t._card.get_theme_stylebox("panel").get_minimum_size(), Vector2(23, 9))
	assert_eq(t._card_title.get_theme_color("font_color"), UITheme.ICE)
	assert_eq(t._card_body.get_theme_color("font_color"), UITheme.CREAM)
	assert_eq(t._card_title.get_theme_font_size("font_size"), 12)
	assert_eq(t._card_body.get_theme_font_size("font_size"), 15)
	ReadableUI.set_scale(Settings.text_factor(), get_tree())


func test_every_language_has_the_cards_letters() -> void:
	var was := TranslationServer.get_locale()
	var t := _raincatch(1.0)
	for lang: String in Settings.SYSTEM_LOCALES:
		TranslationServer.set_locale(lang)
		t._refresh()
		var words := {t._card_title: HubPlan.hub_name("anvil", 11).to_upper(), t._card_body: ""}
		for step: Dictionary in t.steps(11):
			words[t._card_body] += t.step_text(11, step)
		for l: Label in words:
			var font := l.get_theme_font("font")
			var missing := ""
			for c: String in str(words[l]):
				if c != " " and not font.has_char(c.unicode_at(0)):
					missing += c
			assert_eq(missing, "", lang)
	TranslationServer.set_locale(was)
	ReadableUI.set_scale(Settings.text_factor(), get_tree())
