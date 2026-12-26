extends GutTest
## Exercise the real opening cards, prices, camp records and guide clock.
## Only the marker coordinates and the streamed tower's presence are supplied.

const Voice := preload("res://systems/glim/glim_guide.gd")
const WORLDS := ["ochre", "tidewell", "rime", "anvil"]


class Card extends Objectives:
	func step_target(_def: Dictionary) -> Dictionary:
		return {"to": "hex"}

	func situation_target() -> Array:
		return [] if situation_to.is_empty() else [Vector3.ONE]


class Yard extends Node3D:
	var patch: Patch
	var objectives: Objectives
	var tutorial: Tutorial
	var orbit: SliceOrbit
	var fleet: SphereFleet
	var depot: Depot
	var music: Node
	var hud: CanvasLayer
	var wren: Wren
	var launching := false
	var menu := false

	func any_screen_open() -> bool:
		return menu


var _prev: Array
var _yard: Yard
var _card: Card
var _camp: Camp
var _bar: Subtitles
var _voice: Voice
var _price: float


func before_each() -> void:
	_prev = [GameState.flags, GameState.stats, GameState.upgrades, GameState.currencies,
		GameState.world, GameState.orbit, PlanetCfg.current, HubPlan.active_planet,
		CradleMode.profile, CradleMode.persist, Settings.subtitles_enabled, Settings.guide_level,
		Subtitles.current, Subtitles.film_holds_toasts, Subtitles.chat_up, Subtitles.race_holds,
		Subtitles._forced_low, SaidLately.lines, Loader.active]
	GameState.flags = {"glim_repaired": true, "wren_briefed": true, "signal_tower": 0}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState.world = {}
	GameState.orbit = {}
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Settings.subtitles_enabled = true
	Settings.guide_level = Access.Guide.NORMAL
	Subtitles.film_holds_toasts = false
	Subtitles.chat_up = false
	Subtitles.race_holds = false
	Subtitles._forced_low = 0
	SaidLately.lines = []
	Loader.active = false


func after_each() -> void:
	GameState.flags = _prev[0]
	GameState.stats = _prev[1]
	GameState.upgrades = _prev[2]
	GameState.currencies = _prev[3]
	GameState.world = _prev[4]
	GameState.orbit = _prev[5]
	PlanetCfg.current = _prev[6]
	HubPlan.active_planet = _prev[7]
	CradleMode.profile = _prev[8]
	CradleMode.persist = _prev[9]
	Settings.subtitles_enabled = _prev[10]
	Settings.guide_level = _prev[11]
	Subtitles.current = _prev[12]
	Subtitles.film_holds_toasts = _prev[13]
	Subtitles.chat_up = _prev[14]
	Subtitles.race_holds = _prev[15]
	Subtitles._forced_low = _prev[16]
	SaidLately.lines = _prev[17]
	Loader.active = _prev[18]


func _land(planet: String, baler: bool) -> void:
	Homeward.make_planet_world(Homeward.planet_index(planet))
	CradleMode.profile["current"] = 1
	PlanetCfg.current = planet
	HubPlan.active_planet = planet
	if baler:
		CradleMode.profile["travel_upgrades"] = {"baler": 1}
		CradleMode._keep_travel_upgrades(CradleMode.profile.travel_upgrades, GameState.upgrades)
	assert_eq(Pace.baler_unlocked(), baler)
	Camp.set_bin_ok(false)
	Camp.set_bench_ok(false)
	_yard = add_child_autofree(Yard.new())
	_yard.process_mode = Node.PROCESS_MODE_DISABLED
	_yard.patch = autofree(Patch.new())
	var tower := Node3D.new()
	tower.name = "SignalTower"
	_yard.add_child(tower)
	_camp = Camp.new()
	_camp.name = "Camp"
	_camp.world = _yard
	_yard.add_child(_camp)
	_card = autofree(Card.new())
	_card.world = _yard
	_card.chain = PlanetSteps.objectives([], planet)
	_card.revealed = true
	_yard.objectives = _card
	_bar = Subtitles.new()
	_yard.add_child(_bar)
	_voice = Voice.new()
	_price = float(SignalTower.next_cost()["cubes"])
	assert_eq(_card.current().get("key"), "hexes_cleaned")
	assert_eq(_card.chain[1].id, "tower")


## A fresh quiet turn after the full gap and bar budget. Report the line
## that reached the bar, including the first page of a longer translation.
func _turn() -> Array[String]:
	_bar.clear()
	_bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	var heard: Array[String] = []
	for i: int in 3:
		var line := _voice.tick(Voice.GAP_S + 1.0 if i == 0 else Voice.CHECK_S, _yard)
		if not line.is_empty():
			assert_eq(_bar.current_text(), Subtitles.chunks(line)[0])
			if PlanetCfg.current == "rime" and _card.step == 0:
				assert_lt(line.length(), 70, "Rime's first landing cue")
			heard.append(line)
	return heard


func _resume() -> void:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	_voice = Voice.new()


func test_travelling_baler_and_early_tower_once(planet: String = use_parameters(WORLDS)) -> void:
	_land(planet, true)
	assert_eq(_turn(), [tr("Build the trash bin first. Its scale takes your bales.")])
	_camp.build_bin(false)
	assert_false(_bar.is_busy("glim"), "hand off to the bin's own instructions")
	assert_eq(_voice.tick(Voice.CHECK_S, _yard), "", "keep the normal gap")
	assert_eq(_turn(), [tr("Build the workbench on its marked spot first.")])
	Camp.set_bench_ok(true)
	GameState.stats["hexes_cleaned"] = 1
	GameState.currencies["cubes"] = BigNum.from_float(_price)
	assert_eq(_turn(), [tr("We can buy a signal tower, Lumi. Look under Base at the workbench.")])
	assert_eq(_card.step, 0, "the cleanup stays on the card")
	_resume()
	_card.step = 1
	assert_eq(_turn(), [], "the same tower was already offered on the cleanup card")
	for id: String in [Voice.FIRST_BIN, Voice.FIRST_BENCH, "tower"]:
		assert_true(GameState.flags.glim_guide.has(id))


func test_loose_load_earnings_and_local_tower_once(planet: String = use_parameters(WORLDS)) -> void:
	_land(planet, false)
	_card.situation_to = "bin"
	assert_eq(_turn(), [tr("Let's build the trash bin, Lumi. You can empty your chest there.")])
	_resume()
	assert_eq(_turn(), [], "no second bin or loose delivery before it stands")
	_camp.build_bin(false)
	_card.situation_to = "bench"
	_card.step = 1
	assert_eq(_turn(), [tr("Build the workbench on its marked spot first.")])
	_resume()
	assert_eq(_turn(), [])
	Camp.set_bench_ok(true)
	_card.situation_to = ""
	GameState.currencies["cubes"] = BigNum.from_float(_price - 1.0)
	assert_eq(_turn(), [tr("Empty your chest at the bin to earn money for the tower.")])
	assert_eq(_turn(), [])
	assert_false(GameState.flags.glim_guide.has("tower"))
	GameState.currencies["cubes"] = BigNum.from_float(_price)
	var own := Voice._planet_line(_card.current())
	assert_ne(own, "")
	assert_eq(_turn(), [own])
	_resume()
	assert_eq(_turn(), [])


func test_a_standing_tower_leaves_the_local_opening_alone(planet: String = use_parameters(WORLDS)) -> void:
	_land(planet, true)
	GameState.flags["signal_tower"] = 1
	var opening := _card.current()
	var cue := _voice.task_cue(opening, {"to": "hex"}, _card)
	assert_eq(_turn(), [cue.text])
	assert_true(GameState.flags.glim_guide.has(opening.id))
	_card.step = 1
	assert_eq(_turn(), [])
	assert_false(GameState.flags.glim_guide.has("tower"))


func test_spending_the_price_or_moving_before_the_line_keeps_it_pending(planet: String = use_parameters(WORLDS)) -> void:
	_land(planet, false)
	Camp.set_bin_ok(true)
	Camp.set_bench_ok(true)
	_card.step = 1
	GameState.currencies["cubes"] = BigNum.from_float(_price)
	for i: int in 2:
		assert_eq(_voice.tick(Voice.CHECK_S, _yard), "")
	GameState.currencies["cubes"] = BigNum.zero()
	assert_eq(_voice.tick(Voice.CHECK_S, _yard), "")
	GameState.currencies["cubes"] = BigNum.from_float(_price)
	_yard.patch.velocity = Vector3.RIGHT
	assert_eq(_turn(), [])
	_yard.patch.velocity = Vector3.ZERO
	_yard.patch.sphere_motor = SphereMotor.new()
	_yard.patch.sphere_motor.hv = Vector3.RIGHT
	assert_eq(_turn(), [])
	_yard.patch.sphere_motor.hv = Vector3.ZERO
	_yard.patch.sphere_motor.grounded = false
	assert_eq(_turn(), [])
	_yard.patch.sphere_motor.grounded = true
	_yard.menu = true
	assert_eq(_turn(), [])
	_yard.menu = false
	assert_false(GameState.flags.has("glim_guide"))
	assert_eq(_turn(), [Voice._planet_line(_card.current())])


func test_bench_first_and_an_empty_landing_with_a_kit() -> void:
	_land("anvil", true)
	# A kit may already pay for the tower. The free bench is still required.
	GameState.currencies["cubes"] = BigNum.from_float(_price)
	for i: int in 2:
		assert_eq(_voice.tick(Voice.CHECK_S, _yard), "")
	Camp.set_bench_ok(true)
	assert_eq(_turn(), [tr("Build the trash bin first. Its scale takes your bales.")])
	_camp.build_bin(false)
	assert_eq(_turn(), [tr("We can buy a signal tower, Lumi. Look under Base at the workbench.")])
	assert_false(GameState.flags.glim_guide.has(Voice.FIRST_BENCH))


func test_pad_between_yards_and_live_load_take_priority() -> void:
	_land("tidewell", true)
	_yard.orbit = autofree(SliceOrbit.new())
	var sites: OrbitSites = autofree(OrbitSites.new())
	_yard.orbit.sites = sites
	sites.purpose = autofree(HubPurpose.new())
	sites.purpose.sm = autofree(SiteManager.new())
	sites.purpose.site = -1
	sites.purpose.sm.nearest = 2
	assert_true(_voice._first_buy(_card, _card.current(), {}).is_empty())
	sites.purpose.sm.nearest = 0
	sites.hop = autofree(HubHop.new())
	sites.hop.flying = true
	assert_eq(_turn(), [])
	sites.hop.flying = false
	Settings.guide_level = Access.Guide.OFF
	assert_eq(_turn(), [])
	Settings.guide_level = Access.Guide.NORMAL
	_yard.patch._cubing = 0.1
	assert_eq(_turn(), [])
	_yard.patch._cubing = 0.0
	_yard.patch.carried.append(autofree(JunkCube.new()))
	_card.situation_to = "depot"
	assert_eq(_turn(), [tr("Build the trash bin first. Its scale takes your bales.")])
	_camp.build_bin(false)
	assert_eq(_turn(), [tr("I'll lead you to the scale. Bring that bale!")])
	_yard.patch.carried.clear()
	_card.situation_to = "bin"
	assert_eq(_turn(), [], "a stale loose-load marker cannot overrule the Baler")
	_card.situation_to = ""
	_camp.repairing = true
	assert_eq(_turn(), [])
	_camp.repairing = false
	assert_eq(_turn(), [tr("Build the workbench on its marked spot first.")])
