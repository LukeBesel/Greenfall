extends GutTest
## The late works (data/late_works.json, systems/late/late_works.gd): what is offered when, and what it costs.
## The world side (ground, films, colliders, save and back) is played by --walk-late-works.

const PLANET := "ochre"

var _flags: Dictionary
var _districts: Dictionary
var _currencies: Dictionary
var _orbit: Dictionary
var _planet: String


func before_each() -> void:
	_flags = GameState.flags
	_districts = GameState.districts
	_currencies = GameState.currencies
	_orbit = GameState.orbit
	_planet = PlanetCfg.current_or("verdance")
	GameState.flags = {}
	GameState.currencies = {}
	GameState.orbit = {"schema": 1}
	PlanetCfg.use_planet(PLANET)


func after_each() -> void:
	GameState.flags = _flags
	GameState.districts = _districts
	GameState.currencies = _currencies
	GameState.orbit = _orbit
	PlanetCfg.use_planet(_planet)


func _wake_all(but: int = 0) -> void:
	var left: int = but
	for e: Dictionary in HubPlan.entries(PLANET):
		var site: int = int(e["site"])
		if HubPlan.is_main(PLANET, site) and not HubPlan.is_home(PLANET, site):
			HubPlan.state(site)["woken"] = left <= 0
			left -= 1


func _late() -> LateWorks:
	var l := LateWorks.new()
	for d: Dictionary in LateWorks.defs():
		l.works[str(d["id"])] = {"def": d, "root": null, "clear": true}
	autofree(l)
	return l


func test_the_data_has_what_every_work_needs() -> void:
	for planet: String in ["ochre", "tidewell", "rime", "anvil"]:
		var ids: Array[String] = []
		var works := LateWorks.defs(planet)
		assert_false(works.is_empty(), planet + " has late works")
		for d: Dictionary in works:
			var id: String = d["id"]
			assert_false(id in ids, "%s once" % id)
			for key: String in ["name", "desc", "model", "pos", "size", "board", "sketch", "stages"]:
				assert_true(d.has(key), "%s has %s" % [id, key])
			assert_true(str(d["model"]).begins_with("res://planet/late/%s/" % planet), "%s: its own planet's model" % id)
			assert_eq(int(d["base"]), 0)
			var last := 0.0
			assert_false((d["stages"] as Array).is_empty(), id + " has stages")
			for s: Dictionary in d["stages"]:
				for key: String in ["name", "desc", "caption"]:
					assert_ne(str(s.get(key, "")), "", "%s: %s" % [id, key])
				assert_eq((s["cost"] as Dictionary).keys(), ["cubes"], "%s: in the planet's own money" % id)
				assert_gt(float(s["cost"]["cubes"]), last, "%s: each stage costs more" % id)
				last = float(s["cost"]["cubes"])
			if d.has("needs"):
				assert_true(str(d["needs"]["work"]) in ids, "%s: what it needs comes before it" % id)
				assert_between(int(d["needs"]["stage"]), 1, LateWorks.def(str(d["needs"]["work"]), planet)["stages"].size())
			ids.append(id)


func test_no_two_works_share_ground_but_the_slide_and_its_tower() -> void:
	var defs: Array = LateWorks.defs(PLANET)
	for i: int in defs.size():
		var size := Vector2(defs[i]["size"][0], defs[i]["size"][1])
		var at := Vector2(defs[i]["pos"][0], defs[i]["pos"][1])
		assert_gt(at.length() - size.length() * 0.5, 21.0, "%s stays off the pad" % defs[i]["id"])
		assert_lt(at.length() + size.length() * 0.5, 140.0, "%s stays short of the roads" % defs[i]["id"])
		for j: int in i:
			if defs[i].get("needs", {}).get("work", "") == defs[j]["id"]:
				continue
			var other := Vector2(defs[j]["size"][0], defs[j]["size"][1])
			var gap: float = at.distance_to(Vector2(defs[j]["pos"][0], defs[j]["pos"][1]))
			assert_gt(gap, (size.length() + other.length()) * 0.5, "%s clear of %s" % [defs[i]["id"], defs[j]["id"]])


func test_they_open_when_the_last_base_is_awake_and_stay_open() -> void:
	_wake_all(1)
	assert_false(LateWorks.is_open(), "one base sleeps")
	assert_false(LateWorks.offered("night_sun"))
	_wake_all()
	assert_true(LateWorks.is_open())
	assert_true(LateWorks.offered("night_sun"))
	assert_true(LateWorks.offered("palm_house"))
	_wake_all(1)
	assert_true(LateWorks.is_open(), "open once, open for good")


func test_planets_without_works_offer_nothing() -> void:
	PlanetCfg.use_planet("verdance")
	assert_eq(LateWorks.defs(), [])
	assert_false(LateWorks.is_open())
	assert_null(LateWorks.attach(null))
	assert_eq(LateWorks.rows(null), [])


func test_the_slide_waits_for_the_top_of_its_tower() -> void:
	_wake_all()
	LateWorks.state()["night_sun"] = 2
	assert_false(LateWorks.offered("long_slide"))
	LateWorks.state()["night_sun"] = 3
	assert_true(LateWorks.offered("long_slide"))


func test_stages_go_up_to_the_last_and_no_further() -> void:
	_wake_all()
	LateWorks.state()["palm_house"] = 99
	assert_eq(LateWorks.stage("palm_house"), LateWorks.stages("palm_house").size(), "a save from a longer list")
	assert_eq(LateWorks.next_stage("palm_house"), {})
	assert_false(LateWorks.offered("palm_house"))
	LateWorks.state()["palm_house"] = -1
	assert_eq(LateWorks.stage("palm_house"), 0)
	assert_eq(LateWorks.stage("no_such_work"), 0)


func test_no_sale_without_the_money_or_before_it_is_offered() -> void:
	var l: LateWorks = _late()
	GameState.currencies["cubes"] = BigNum.from_float(1.0e12)
	_wake_all(1)
	assert_false(l.buy("night_sun"), "not open")
	_wake_all()
	assert_false(l.buy("long_slide"), "its tower is missing")
	assert_false(l.buy("no_such_work"))
	GameState.currencies["cubes"] = BigNum.from_float(float(LateWorks.cost("night_sun")["cubes"]) - 1.0)
	assert_false(l.buy("night_sun"), "one short")
	assert_eq(LateWorks.state(), {})


func test_the_ground_it_takes_covers_the_footprint_and_the_slides_run() -> void:
	var d: Dictionary = LateWorks.def("night_sun", PLANET)
	var own: Array = LateWorks.plots(d)[0]
	assert_eq((own[1] as Vector2).x * 2.0, float(d["size"][0]))
	assert_eq((own[1] as Vector2).y * 2.0, float(d["size"][1]) + LateWorks.APRON_M)
	assert_eq(LateWorks.plots(LateWorks.def("long_slide", PLANET)).size(), 3, "its own ground and the two strips of the run")


class RideStage extends "res://tools/late_ride_test.gd":
	func _run() -> void:  # only its little round world
		pass


## The crews can finish the planet while Lumi rides. The film of that moment waits until he is down: he got off in
## the middle of it, with the panels over it and his keys live.
func test_no_story_picture_starts_in_the_middle_of_a_ride() -> void:
	var stage := RideStage.new()
	var radius: float = JunkCube.planet_radius
	JunkCube.planet_radius = stage.R
	add_child_autofree(stage)
	await stage._set_up(Vector3(-0.2, -0.9, 0.3).normalized(), 2.6, true)
	assert_false(StoryScene.busy(stage.w))
	assert_true(bool(stage.ride.call("start")))
	assert_true(StoryScene.busy(stage.w), "he is on his way up")
	await stage._ticks(40)
	stage.ride.call("finish")
	assert_true(await wait_until(func() -> bool: return not stage.ride.call("busy"), 5.0))
	assert_false(StoryScene.busy(stage.w), "and the picture may start")
	JunkCube.planet_radius = radius


## The card leads to every drawing on the pad, one after the other, and is done when he stood before each.
func test_the_card_leads_to_each_drawing() -> void:
	_wake_all()
	var late := _late()
	assert_eq(LateWorks._unseen(), "night_sun")
	late._saw("night_sun")
	assert_false(GameState.flags.get(LateWorks.SEEN, false), "there is another one")
	assert_eq(LateWorks._unseen(), "palm_house")
	late._saw("palm_house")
	assert_true(GameState.flags[LateWorks.SEEN])
	assert_eq(LateWorks._unseen(), "")


func test_the_prompt_says_the_price() -> void:
	_wake_all()
	assert_string_contains(_late()._prompt("night_sun"), "(%s)" % Currencies.cost_text(LateWorks.cost("night_sun")))
