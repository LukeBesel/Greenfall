extends GutTest
## After the crash at Gantry Works nothing flies the wreck or opens its flight list until the
## crane mends the frame.

const GANTRY := 7
const GARDEN := 9
var _saved: Array


func before_each() -> void:
	_saved = [GameState.orbit, GameState.flags, GameState.stats.duplicate(), GameState.currencies.duplicate(), PlanetCfg.current]
	PlanetCfg.current = "verdance"
	GameState.orbit = {"rocket_site": GANTRY, "rocket_owned": true, "hub_plan": {str(GARDEN): {"woken": true}, str(GANTRY): {"seen": true}}}
	GameState.flags = {"rocket_frame_bent": true}


func after_each() -> void:
	GameState.orbit = _saved[0]
	GameState.flags = _saved[1]
	GameState.stats = _saved[2]
	GameState.currencies = _saved[3]
	PlanetCfg.current = _saved[4]


class PadWorld extends Node3D:
	var launching := false
	var orbit: SliceOrbit


func _sites() -> OrbitSites:
	var w: PadWorld = autofree(PadWorld.new())
	var so: SliceOrbit = autofree(SliceOrbit.new())
	so.w = w
	w.orbit = so
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.so = so
	so.sites = sites
	sites.sm = autofree(SiteManager.new())
	sites.sm.planet_id = "verdance"
	sites.sm.sites.resize(10)
	sites.sm.nearest = GANTRY
	sites.hop = autofree(HubHop.new())
	sites.picker = add_child_autofree(RocketPicker.new())
	return sites


func test_no_route_flies_or_opens_the_list_before_the_repair() -> void:
	var sites := _sites()
	assert_true(OrbitSites.grounded())
	sites.open_rocket()
	assert_false(sites.picker.is_open, "E at the pad")
	sites._open_picker(true)
	assert_false(sites.picker.is_open, "Bases on this planet, from the planet map")
	assert_false(await sites.hop_to(GARDEN))
	assert_false(await sites.hop_to(0), "not even home")
	assert_false(sites._begin_launch(), "another planet or the Cradle")
	assert_false(sites.so.w.launching)
	assert_false(sites.hop.flying)
	assert_eq(sites.rocket_site(), GANTRY)


func test_the_prompt_names_the_repair_and_offers_no_key() -> void:
	var sites := _sites()
	assert_eq((autofree(HUD.new()) as HUD)._prompt_text(sites.rocket_prompt()), OrbitSites.grounded_text(), "the HUD shows it")
	assert_string_contains(sites.rocket_prompt(), HubPlan.landmark_name("verdance", GANTRY))
	assert_false(sites.rocket_prompt().begins_with("E "))
	assert_eq(OrbitSites.boarding_prompt(sites.so.w, Vector3.ZERO), "", "a carried bale can still be put down")


func test_a_save_and_continue_keeps_the_wreck_down() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.orbit = {}
	GameState.flags = {}
	assert_false(OrbitSites.grounded())
	GameState.from_dict(saved)
	assert_true(OrbitSites.grounded(), "site numbers come back as decimals")


func test_the_crane_frees_the_ship() -> void:
	HubPlan.wake("verdance", GANTRY)
	assert_false(OrbitSites.grounded())
	assert_eq(_sites().rocket_prompt(), tr("E   Rocket: choose where to fly"))


func test_an_older_save_with_the_wreck_elsewhere_can_fly_back() -> void:
	GameState.orbit["rocket_site"] = GARDEN
	assert_false(OrbitSites.grounded())


func test_the_guide_never_sends_lumi_to_the_wreck_to_fly_home() -> void:
	var ob: Objectives = autofree(Objectives.new())
	assert_null(ob.away_rocket())
	assert_false(ob.needs_home())
