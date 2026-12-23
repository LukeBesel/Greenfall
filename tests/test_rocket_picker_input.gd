extends GutTest
## [v14travel] The rocket's list (ui/rocket_picker.gd) with each way a player picks a base: a mouse
## click on Fly, the keyboard (arrows, Enter) and a controller (d-pad, A). On a controller A is both
## "interact" (the key that opens the list at the rocket) and "ui_accept" (press the focused button).

var _p: RocketPicker
var _picked: Array[int] = []


func before_each() -> void:
	_picked.clear()
	_p = RocketPicker.new()
	add_child_autofree(_p)
	_p.entries_fn = func() -> Array:
		return [{"site": 0, "name": "Landing Yard", "km": 2.0, "tag": "HOME", "home": true}, {"site": 9, "name": "Garden Row", "km": 1.5, "tag": "NEXT STOP"}]
	_p.picked.connect(func(s: int) -> void: _picked.append(s))
	await get_tree().process_frame


func _ev(action: String, joy: bool) -> InputEvent:
	for ev: InputEvent in InputMap.action_get_events(action):
		if joy and ev is InputEventJoypadButton:
			return ev.duplicate()
		if not joy and ev is InputEventKey:
			return ev.duplicate()
	return null


func _tap(action: String, joy: bool) -> void:
	var ev: InputEvent = _ev(action, joy)
	assert_not_null(ev, "%s has a %s binding" % [action, "controller" if joy else "key"])
	if ev == null:
		return
	for down: bool in [true, false]:
		var e: InputEvent = ev.duplicate()
		if e is InputEventJoypadButton:
			(e as InputEventJoypadButton).pressed = down
		elif e is InputEventKey:
			(e as InputEventKey).pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame


func _open() -> void:
	_p.open()
	await get_tree().process_frame
	await get_tree().process_frame


func test_controller_a_on_the_focused_fly_flies() -> void:
	await _open()
	var f: Control = get_viewport().gui_get_focus_owner()
	assert_true(f is Button and (f as Button).text == "Fly", "the first Fly takes the focus on open")
	await _tap("ui_down", true)
	f = get_viewport().gui_get_focus_owner()
	assert_true(f is Button and f != null, "d-pad down keeps the focus on a button")
	await _tap("ui_accept", true)
	assert_eq(_picked, [9], "d-pad down, A: flies to the second row's base (list open after: %s)" % _p.is_open)


## [rush] The A that opened the list and the taps right after it do not take off; a rested A does.
func test_a_hammered_controller_a_does_not_fly() -> void:
	Input.action_press("interact")
	_p.open()
	Input.action_release("interact")
	for i: int in 4:
		await _tap("ui_accept", true)
	assert_eq(_picked, [] as Array[int], "hammering A at the rocket picks nothing")
	assert_true(_p.is_open)
	await get_tree().create_timer(TapGuard.REST_MS / 1000.0 + 0.1, true, false, true).timeout
	await _tap("ui_accept", true)
	assert_eq(_picked, [0], "a new press of A flies")


func test_keyboard_enter_on_the_focused_fly_flies() -> void:
	await _open()
	await _tap("ui_accept", false)
	assert_eq(_picked, [0], "Enter on the focused Fly flies")


class ClimbStops extends OrbitSites:
	var locked := false

	func destinations() -> Array:
		var gantry := {"site": 7, "name": HubPlan.hub_name("verdance", 7), "km": 1.8, "tag": "NEXT STOP",
			"offer": tr(OrbitSites.destination_offer("verdance", 7))}
		if locked:
			gantry["locked"] = "Offline"
		return [{"site": 0, "name": "Landing Yard", "km": 1.2, "home": true}, gantry]


func _climb_stops() -> ClimbStops:
	GameState.orbit = {"hub_plan": {"9": {"woken": true}}, "rocket_site": 9}
	var stops: ClimbStops = autofree(ClimbStops.new())
	stops.sm = autofree(SiteManager.new())
	stops.sm.sites.resize(10)
	_p.entries_fn = stops._picker_destinations
	return stops


func test_first_climb_focus_and_offer_retire_after_gantry_arrival(joy: bool = use_parameters([true, false])) -> void:
	var orbit := GameState.orbit
	var stops := _climb_stops()
	_p.planets_open = func() -> bool: return true
	_p.open_planets = func() -> void: pass
	var view := get_viewport()
	await _open()
	assert_eq(_p.offered_sites(), [0, 7])
	assert_true(_p._hint.is_visible_in_tree())
	assert_has(_p._hint._parts, ["glyph", "ui_accept"])
	assert_has(_p._hint._parts, ["glyph", "ui_cancel"])
	assert_eq(stops._picker_destinations()[1].offer, tr(Objectives.goal_reason({"id": "hub_fly_3"})))
	assert_true(_p._list.get_child(1).is_ancestor_of(view.gui_get_focus_owner()))
	await _tap("ui_up", joy)
	assert_eq(view.gui_get_focus_owner(), _p._first, "one press still reaches Home")
	await _tap("ui_up", joy)
	assert_eq(view.gui_get_focus_owner(), _p._foot.get_child(0))
	await _tap("ui_cancel", joy)
	assert_true(_picked.is_empty())
	await _open()
	await _tap("ui_accept", joy)
	assert_eq(_picked, [7], "confirm flies to Gantry Works")
	HubPlan.state(7)["seen"] = true
	await _open()
	assert_eq(view.gui_get_focus_owner(), _p._first, "ordinary return trips start at Home")
	assert_eq(stops._picker_destinations()[1].offer, tr(OrbitSites.destination_offer("verdance", 7)))
	_p.close()
	GameState.orbit = orbit


func test_locked_climb_keeps_home_available() -> void:
	var orbit := GameState.orbit
	var stops := _climb_stops()
	stops.locked = true
	await _open()
	assert_eq(stops._picker_destinations()[1].offer, tr(OrbitSites.destination_offer("verdance", 7)))
	await _tap("ui_accept", true)
	assert_eq(_picked, [0])
	GameState.orbit = orbit


class FlightCard extends Objectives:
	var card := {}

	func current() -> Dictionary:
		return card


class FlightYard extends Node3D:
	var objectives: Objectives
	var orbit: SliceOrbit
	var patch: Patch


class RouteStops extends OrbitSites:
	var rows := []

	func destinations() -> Array:
		return rows.duplicate(true)


func test_return_to_gantry_follows_the_unfinished_repair_after_a_supply_hop(joy: bool = use_parameters([true, false])) -> void:
	var saved := [GameState.orbit, GameState.flags, PlanetCfg.current]
	PlanetCfg.current = "verdance"
	GameState.flags = {"rocket_tier": 1, "rocket_frame_bent": true}
	var stops := _climb_stops()
	GameState.orbit.rocket_owned = true
	HubPlan.state(7).seen = true
	stops.sm.sites[7] = {"transform": Transform3D(Basis.IDENTITY, Vector3(2000, 0, 0))}
	stops.sm.sites[9] = {"transform": Transform3D.IDENTITY}  # [o080] the rocket's pad (rocket_site 9), where rocket_spot stands below
	stops.so = autofree(SliceOrbit.new())
	stops.so.sites = stops
	stops.purpose = autofree(HubPurpose.new())
	stops.purpose.sites = stops  # [o080] as HubPurpose.attach: the card asks it where the rocket is
	stops.purpose.sm = stops.sm
	stops.purpose.site = 9
	var yard: FlightYard = autofree(FlightYard.new())
	yard.orbit = stops.so
	stops.so.w = yard
	var ob: Objectives = autofree(Objectives.new())
	yard.objectives = ob
	ob.world = yard
	ob.revealed = true
	ob.chain = [{"id": "hub_wake_3", "key": "hubs_woken", "type": "stat", "target": 2}]
	var card := ob.current()
	# [o080] The rocket is the way back to Gantry Works (no walk is shorter), so the card names it with the
	# beam on the rocket (was "Back to %s" while the beam stood on the rocket, O080 F1).
	assert_eq(card.desc, tr("Next stop, %s. Pick it at the rocket.") % HubPlan.hub_name("verdance", 7))
	assert_eq(ob.progress(false, card), [-1.0, ""], "the repair has no partial credit while the pad loads")
	stops.rocket_spot = Node3D.new()
	add_child_autofree(stops.rocket_spot)
	yard.patch = Patch.new()
	yard.patch.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(yard.patch)
	var old_radius := JunkCube.planet_radius
	JunkCube.planet_radius = 0.0
	yard.patch.position.x = 29
	assert_eq(ob.progress(false, card), [-1.0, tr("Rocket") + "  ·  " + tr("%d m") % 29])
	yard.patch.position.x = 4
	assert_eq(ob.progress(false, card), [-1.0, tr("Rocket")])
	JunkCube.planet_radius = old_radius
	assert_eq(stops._picker_destinations()[1].offer, tr(OrbitSites.destination_offer("verdance", 7)),
		"returning for the repair never repeats the failed climb")
	await _open()
	var view := get_viewport()
	assert_true(_p._list.get_child(1).is_ancestor_of(view.gui_get_focus_owner()))
	await _tap("ui_up", joy)
	assert_eq(view.gui_get_focus_owner(), _p._first, "Home remains one press away")
	await _tap("ui_cancel", joy)
	await _open()
	await _tap("ui_accept", joy)
	assert_eq(_picked, [7], "confirm returns to the unfinished crane")
	ob.situation_to = "home"
	assert_eq(ob.flight_destination(card), "", "a supply hint can still send Lumi home")
	ob.situation_to = ""
	assert_eq(ob.flight_destination(card.merged({"_supply_upgrade": true})), "")
	stops.purpose.site = 7
	assert_eq(ob.flight_destination(card), "", "already at the repair")
	stops.purpose.site = 9
	HubPlan.state(7).seen = false
	assert_eq(ob.flight_destination(card), "", "a repair cannot replace the first flight")
	HubPlan.state(7).seen = true
	HubPlan.state(7).woken = true
	await _open()
	assert_eq(view.gui_get_focus_owner(), _p._first, "a completed repair leaves Home first")
	_p.close()
	GameState.orbit = saved[0]
	GameState.flags = saved[1]
	PlanetCfg.current = saved[2]


func test_later_flights_follow_the_active_card_only_when_available(joy: bool = use_parameters([true, false])) -> void:
	var saved := [GameState.orbit, GameState.flags, PlanetCfg.current]
	PlanetCfg.current = "verdance"
	GameState.flags = {"rocket_tier": 3}
	GameState.orbit = {"rocket_owned": true, "rocket_site": 7, "hub_plan": {"9": {"woken": true}, "7": {"woken": true}}}
	var stops: RouteStops = autofree(RouteStops.new())
	stops.sm = autofree(SiteManager.new())
	stops.sm.sites.resize(10)
	stops.so = autofree(SliceOrbit.new())
	var yard: FlightYard = autofree(FlightYard.new())
	stops.so.w = yard
	var ob: FlightCard = autofree(FlightCard.new())
	yard.objectives = ob
	_p.entries_fn = stops._picker_destinations
	for site: int in [0, 9, 8, 2, 4]:
		stops.rows.append({"site": site, "name": HubPlan.hub_name("verdance", site), "home": site == 0, "km": 1.2})
	await _open()
	assert_eq(get_viewport().gui_get_focus_owner(), _p._first, "no flight card keeps Home first")
	_p.close()
	ob.card = {"id": "hub_fly_4", "_survey_stop": HubPlan.hub_name("verdance", 9)}
	await _open()
	await _tap("ui_accept", joy)
	assert_eq(_picked, [9], "a named survey flight takes priority")
	ob.card.erase("_survey_stop")
	stops.rows[2].locked = "Offline"
	await _open()
	await _tap("ui_accept", joy)
	assert_eq(_picked, [9, 0], "a locked destination leaves focus on Home")
	stops.rows[2].erase("locked")
	for order: int in [4, 5, 6]:
		ob.card = {"id": "hub_fly_%d" % order}
		await _open()
		await _tap("ui_accept", joy)
		HubPlan.state(ob.plan_site(order))["woken"] = true
	assert_eq(_picked, [9, 0, 8, 2, 4], "confirm follows Signal Heights, Fairground and Stack Works")
	GameState.orbit = saved[0]
	GameState.flags = saved[1]
	PlanetCfg.current = saved[2]


func test_return_survey_focus_follows_the_named_flight_from_a_far_yard(joy: bool = use_parameters([true, false])) -> void:
	var survey := {"stop": HubPlan.hub_name("verdance", 6)}
	_p.entries_fn = func() -> Array:
		var rows := []
		for site: int in [0, 2, 6]:
			rows.append({"site": site, "home": site == 0, "name": HubPlan.hub_name("verdance", site), "km": 2.5})
		OrbitSites._return_offers(rows, survey.stop)
		return rows
	var view := get_viewport()
	await _open()
	assert_eq(_p.offered_sites(), [0, 6, 2])
	assert_true(_p._list.get_child(1).is_ancestor_of(view.gui_get_focus_owner()))
	await _tap("ui_up", joy)
	assert_eq(view.gui_get_focus_owner(), _p._first, "Home stays one press away")
	await _tap("ui_cancel", joy)
	assert_true(_picked.is_empty())
	await _open()
	await _tap("ui_accept", joy)
	assert_eq(_picked, [6], "confirm flies to the marked stop")
	survey.stop = ""
	await _open()
	assert_eq(view.gui_get_focus_owner(), _p._first, "Home regains focus when the survey moves on")
	_p.close()


func _offer_passengers(chosen: Array) -> void:
	var pair := [{"type": "scoopie", "name": "Tack"}, {"type": "haulbug", "name": "Tin"}]
	_p.entries_fn = func() -> Array:
		return [{"site": 4, "name": "Locked", "km": 1.0, "locked": "Offline", "rides": pair},
			{"site": 0, "name": "Landing Yard", "km": 1.2, "rides": pair},
			{"site": 7, "name": "Gantry Works", "km": 1.8}]
	_p.picked_with_robot.connect(func(i: int, passenger: Dictionary) -> void:
		assert_true(is_same(passenger, pair[0]) or is_same(passenger, pair[1]))
		chosen.append([i, passenger.name]))
	_p.planets_open = func() -> bool: return true
	_p.open_planets = func() -> void: chosen.append("space")


func test_passenger_is_an_explicit_side_choice_and_back_never_boards(joy: bool = use_parameters([true, false])) -> void:
	var chosen := []
	_offer_passengers(chosen)
	await _open()
	var view := get_viewport()
	assert_eq(_p._list.get_child(0).find_children("*", "Button", true, false).size(), 1, "no passenger on a locked row")
	assert_eq(view.gui_get_focus_owner(), _p._first)
	await _tap("ui_up", joy)
	assert_eq(view.gui_get_focus_owner(), _p._foot.get_child(0))
	await _tap("ui_down", joy)
	await _tap("ui_right", joy)
	assert_eq(view.gui_get_focus_owner().tooltip_text, "Tack")
	await _tap("ui_down", joy)
	assert_eq(view.gui_get_focus_owner().tooltip_text, "Tin")
	await _tap("ui_left", joy)
	assert_eq(view.gui_get_focus_owner(), _p._first)
	await _tap("ui_down", joy)
	assert_true(_p._list.get_child(2).is_ancestor_of(view.gui_get_focus_owner()))
	await _tap("ui_up", joy)
	await _tap("ui_right", joy)
	await _tap("ui_cancel", joy)
	assert_false(_p.is_open)
	assert_eq(chosen, [])
	await _open()
	await _tap("ui_right", joy)
	if joy:
		await _tap("ui_down", joy)
	await _tap("ui_accept", joy)
	assert_eq(chosen, [[0, "Tin" if joy else "Tack"]])
	assert_eq(_picked, [], "one passenger flight never emits a second ordinary hop")
	await _open()
	await _tap("ui_accept", joy)
	assert_eq(_picked, [0])
	assert_eq(chosen.size(), 1, "a plain Fly never reuses a previous choice")


func test_mouse_can_choose_a_passenger_at_125_percent() -> void:
	var scale_before := Settings.ui_scale
	var view := get_viewport()
	var size_before := get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	Settings.ui_scale = 1.25
	Settings.apply_ui_scale()
	var chosen := []
	_offer_passengers(chosen)
	var overlay := get_tree().root.get_node_or_null("GutRunner/GutLayer") as CanvasLayer
	var shown: bool = overlay and overlay.visible
	if overlay:
		overlay.visible = false
	await _open()
	await wait_process_frames(3)
	var ride := _p._list.get_child(1).find_children("*", "Button", true, false).back() as Button
	var rect := UIFeel.screen_rect(ride)
	assert_true(view.get_visible_rect().encloses(rect))
	assert_eq(ride.tooltip_text, "Tin")
	var move := InputEventMouseMotion.new()
	move.position = rect.get_center()
	move.global_position = move.position
	move.relative = move.position - view.get_mouse_position()
	view.push_input(move, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = move.position
		click.global_position = click.position
		view.push_input(click, true)
		await get_tree().process_frame
	assert_eq(chosen, [[0, "Tin"]])
	assert_eq(_picked, [])
	if overlay:
		overlay.visible = shown
	get_tree().root.size = size_before
	Settings.ui_scale = scale_before
	Settings.apply_ui_scale()


func test_reopening_after_a_long_flight_list_shows_the_focused_row_at_125_percent() -> void:
	var scale_before := Settings.ui_scale
	var size_before := get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	Settings.ui_scale = 1.25
	Settings.apply_ui_scale()
	_p.entries_fn = func() -> Array:
		var rows := []
		for i: int in 9:
			rows.append({"site": i, "name": "Town %d" % i, "km": i + 1, "robots": "2 waiting",
				"rides": [{"type": "scoopie", "name": "Tack"}, {"type": "haulbug", "name": "Tin"}]})
		return rows
	await _open()
	for i: int in 8:
		await _tap("ui_down", true)
	assert_gt(_p._scroll.scroll_vertical, 0)
	await _tap("ui_accept", true)
	assert_eq(_picked, [8])
	for i: int in 2:
		await _open()
		assert_eq(get_viewport().gui_get_focus_owner(), _p._first)
		assert_true(_p._scroll.get_global_rect().encloses(_p._first.get_global_rect()), "the first Fly must be visible before any input")
		await _tap("ui_right", true)
		assert_true(_p._scroll.get_global_rect().encloses(get_viewport().gui_get_focus_owner().get_global_rect()))
		await _tap("ui_cancel", true)
	get_tree().root.size = size_before
	Settings.ui_scale = scale_before
	Settings.apply_ui_scale()


func test_e_closes_the_list_without_flying() -> void:
	await _open()
	await _tap("interact", false)
	assert_false(_p.is_open, "E closes the list")
	assert_eq(_picked, [], "and flies nowhere")


func test_controller_back_cancels_and_reopening_starts_at_home() -> void:
	await _open()
	var first := get_viewport().gui_get_focus_owner()
	await _tap("ui_up", true)
	assert_eq(get_viewport().gui_get_focus_owner(), first, "no shortcut before Other planets is available")
	await _tap("ui_down", true)
	await _tap("ui_cancel", true)
	assert_false(_p.is_open)
	assert_eq(_picked, [])
	await _open()
	await _tap("ui_accept", true)
	assert_eq(_picked, [0])


func test_other_planets_is_one_press_from_the_first_available_flight() -> void:
	_p.entries_fn = func() -> Array:
		var rows: Array = []
		for i: int in 9:
			rows.append({"site": i, "name": "Base %d" % i, "km": i, "locked": "Offline" if i == 0 else ""})
		return rows
	_p.planets_open = func() -> bool: return true
	var opened: Array = []
	_p.open_planets = func() -> void: opened.append(true)
	await _open()
	var view := get_viewport()
	var buttons := _p._list.find_children("*", "Button", true, false)
	var other := _p._foot.get_child(0)
	assert_eq(view.gui_get_focus_owner(), buttons[1], "skip the unavailable first row")
	await _tap("ui_up", true)
	assert_eq(view.gui_get_focus_owner(), other)
	await _tap("ui_down", true)
	assert_eq(view.gui_get_focus_owner(), buttons[1])
	await _tap("ui_down", true)
	assert_eq(view.gui_get_focus_owner(), buttons[2], "normal order is unchanged")
	await _tap("ui_up", true)
	await _tap("ui_up", true)
	await _tap("ui_cancel", true)
	assert_false(_p.is_open)
	assert_true(opened.is_empty() and _picked.is_empty(), "Back commits no choice")
	await _open()
	assert_eq(view.gui_get_focus_owner(), _p._first, "cancel restores the first available flight")
	await _tap("ui_up", false)
	await _tap("ui_accept", false)
	assert_eq(opened.size(), 1, "the keyboard shortcut opens Other planets once")
	assert_true(_picked.is_empty())


func test_first_departure_does_not_pull_focus_from_local_repairs_or_funding() -> void:
	var keep := [CradleMode.profile, CradleMode.persist, GameState.flags, GameState.currencies, Homeward.hud_override]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.currencies = {"cubes": BigNum.from_float(1200000), "parts": BigNum.from_float(300)}
	Homeward.state().seen = ["ochre"]
	var stops: RouteStops = autofree(RouteStops.new())
	stops.so = autofree(SliceOrbit.new())
	stops.so.w = autofree(FlightYard.new())
	var fit := {"id": "home_drive_5"}
	var fly := {"id": "home_land_1"}
	Homeward.hud_override = 0.14
	assert_false(stops._prefer_planets(fit))
	Homeward.hud_override = 0.15
	GameState.flags["verdance_repair_route"] = true
	assert_false(stops._prefer_planets(fit), "the survey cannot bypass the five workshop receipts")
	GameState.flags.erase("verdance_repair_route")
	GameState.currencies["parts"] = BigNum.from_float(299)
	assert_false(stops._prefer_planets(fit), "a missing Part leaves the local list first")
	GameState.currencies["parts"] = BigNum.from_float(300)
	assert_true(stops._prefer_planets(fit), "the last Part makes the drive available")
	assert_false(stops._prefer_planets({"id": "home_drive_5", "_launch_work": {"cue": "claim"}}))
	assert_false(stops._prefer_planets({"id": "home_drive_5", "_survey_stop": "Stack Works"}))
	assert_false(stops._prefer_planets(fly))
	Homeward.state().drive = 5
	assert_true(stops._prefer_planets(fly), "after buying Mk V the rocket still offers Ochre")
	assert_false(stops._prefer_planets(fit), "a retired purchase cannot hijack the next flight")
	Homeward.make_planet_world(1)
	assert_false(stops._prefer_planets(fly), "a stale launch objective cannot replace a return visit")
	CradleMode.profile = keep[0]
	CradleMode.persist = keep[1]
	GameState.flags = keep[2]
	GameState.currencies = keep[3]
	Homeward.hud_override = keep[4]


func test_verdance_tool_trip_focuses_other_planets_only_when_required(joy: bool = use_parameters([true, false])) -> void:
	var keep := [CradleMode.profile, CradleMode.persist, GameState.orbit, GameState.flags, Homeward.hud_override]
	var size_before := get_tree().root.size
	var scale_before := Settings.ui_scale
	get_tree().root.size = Vector2i(1280, 720)
	Settings.ui_scale = 1.25
	Settings.apply_ui_scale()
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	Homeward.state().drive = 5
	Homeward.hud_override = 0.35
	GameState.flags = {"rocket_tier": 3}
	GameState.orbit = {"rocket_owned": true, "rocket_site": 3}
	var stops: RouteStops = autofree(RouteStops.new())
	stops.sm = autofree(SiteManager.new())
	stops.sm.sites.resize(10)
	stops.hop = autofree(HubHop.new())
	stops.so = autofree(SliceOrbit.new())
	stops.so.cam = autofree(SphereCam.new())
	var yard: FlightYard = autofree(FlightYard.new())
	stops.so.w = yard
	var ob: FlightCard = autofree(FlightCard.new())
	yard.objectives = ob
	for site: int in 10:
		HubPlan.state(site).woken = true
		if site != 3:
			stops.rows.append({"site": site, "home": site == 0, "name": HubPlan.hub_name("verdance", site), "km": 2.5})
	var m := SystemMap.new()
	add_child_autofree(m)
	stops.so.layers = autofree(OrbitLayers.new())
	stops.so.layers.system_map = m
	stops.picker = _p
	_p.entries_fn = stops._picker_destinations
	_p.planets_open = Homeward.system_open
	_p.open_planets = stops._open_planets
	var view := get_viewport()
	ob.card = {"id": "home_restore", "_drill_option": StoryArc.tool_goal("deep_drill")}
	stops.open_rocket()
	await wait_process_frames(3)
	assert_eq(view.gui_get_focus_owner(), _p._first, "the early drill offer leaves local flights first")
	await _tap("ui_cancel", joy)
	Homeward.hud_override = 0.68
	ob.card = Objectives._return_trip()
	assert_true(ob.card.has("_tool_trip"))
	stops.open_rocket()
	await wait_process_frames(3)
	var other := _p._foot.get_child(0) as Button
	assert_eq(view.gui_get_focus_owner(), other)
	assert_true(view.get_visible_rect().encloses(other.get_global_rect()))
	await _tap("ui_down", joy)
	assert_eq(view.gui_get_focus_owner(), _p._first)
	assert_true(_p._scroll.get_global_rect().encloses(_p._first.get_global_rect()))
	await _tap("ui_up", joy)
	assert_eq(view.gui_get_focus_owner(), other)
	await _tap("ui_accept", joy)
	assert_true(_picked.is_empty(), "confirm must not fly to Landing Yard")
	assert_true(m.is_open)
	assert_eq(m.selected, 1, "the drill is on Ochre")
	assert_eq(m._zoom_planet, -1, "one press only opens the overview")
	m.close_map()
	if m.on_here.is_valid():
		m.on_here.call()
		await wait_process_frames(3)
		assert_eq(view.gui_get_focus_owner(), _p._first, "choosing local bases overrides the tool trip")
		_p.close()
	get_tree().root.size = size_before
	Settings.ui_scale = scale_before
	Settings.apply_ui_scale()
	CradleMode.profile = keep[0]
	CradleMode.persist = keep[1]
	GameState.orbit = keep[2]
	GameState.flags = keep[3]
	Homeward.hud_override = keep[4]


func test_other_planets_offers_verdance_then_keeps_a_deliberate_choice_without_reusing_zoom(joy: bool = use_parameters([true, false])) -> void:
	var keep := [CradleMode.profile, CradleMode.persist, GameState.flags]
	var size_before := get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.profile.worlds.append({"index": 1, "planet": "ochre"})
	CradleMode.profile.current = 1
	Homeward.state().drive = 5
	Homeward.state().pct.verdance = 0.15
	GameState.flags = {}
	var m := SystemMap.new()
	add_child_autofree(m)
	m.on_here = _p.open
	_p.planets_open = func() -> bool: return true
	_p.open_planets = m.open_map.bind(false, true)
	_p.entries_fn = func() -> Array: return []
	await _open()
	await _tap("ui_accept", joy)
	assert_true(m.is_open)
	assert_eq(m.selected, 0, "Other planets from Ochre offers the flight back")
	assert_eq(get_viewport().gui_get_focus_owner(), m._first)
	assert_eq(m._first.text, tr("Launch"))
	assert_eq(m._accept_hint.template, tr("{ui_accept}  zoom"))
	var actions := []
	for n: Node in m._accept_hint.get_parent().find_children("*", "", true, false):
		if n is PromptGlyph:
			var glyph := n as PromptGlyph
			actions.append(glyph.action)
			assert_eq(glyph._spec, PromptGlyph.spec_for(glyph.action, joy))
	assert_eq(actions, ["ui_left", "ui_right", "ui_accept", "ui_cancel"])
	await _tap("ui_accept", joy)
	assert_eq(m._zoom_planet, 0, "the first accept only zooms")
	assert_eq(m._accept_hint.template, tr("{ui_accept}  confirm"))
	var footer := m._accept_hint.get_parent() as HFlowContainer
	assert_true(get_viewport().get_visible_rect().encloses(footer.get_global_rect()))
	for hint: Control in footer.get_children():
		assert_true(footer.get_global_rect().encloses(hint.get_global_rect()))
	await _tap("ui_cancel", joy)
	assert_true(m.is_open)
	assert_eq(m._zoom_planet, -1)
	assert_eq(m._accept_hint.template, tr("{ui_accept}  zoom"))
	if m.selected != 1:
		await _tap("ui_right", joy)
	assert_eq(m.selected, 1)
	await _tap("ui_accept", joy)
	await _tap("ui_accept", joy)
	assert_true(_p.is_open, "choosing local bases returns to the rocket")
	await _tap("ui_accept", joy)
	assert_true(m.is_open)
	assert_eq(m.selected, 1, "the player's explicit choice survives reopening")
	assert_eq(m._zoom_planet, -1, "no stale zoom to turn the next accept into a launch")
	await _tap("ui_cancel", joy)
	assert_false(m.is_open, "Back from the overview returns control")
	m.close_map()
	_p.close()
	assert_false(get_tree().paused)
	get_tree().root.size = size_before
	CradleMode.profile = keep[0]
	CradleMode.persist = keep[1]
	GameState.flags = keep[2]


func test_return_to_verdance_after_reloading_the_drill_with_tidewell_open(joy: bool = use_parameters([true, false])) -> void:
	var keep := [CradleMode.profile, CradleMode.persist, GameState.flags, RemoteProgress.sample, Settings.last_input_pad]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	Homeward.make_planet_world(1)
	CradleMode.profile.current = 1
	Homeward.state().drive = 5
	Homeward.state().pct.verdance = 0.68
	Homeward.state().pct.ochre = 1375.0 / 5499.0
	Homeward.mark_beat(Homeward.leave_story_beat(1))  # Ochre's story has come to its way onward
	assert_eq(Homeward.grant_techs(1), ["deep_drill"] as Array[String])
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	RemoteProgress.sample = {"world": CradleMode.worlds()[0], "snap": {}}
	assert_true(Homeward.has_tech("deep_drill"))
	assert_eq(SystemMap.launch_blocker(null, 2), "", "the same survey opens Tidewell")

	var m := SystemMap.new()
	add_child_autofree(m)
	m.on_here = _p.open
	_p.planets_open = Homeward.system_open
	_p.open_planets = m.open_map.bind(false, true)
	_p.entries_fn = func() -> Array: return [{"site": 0, "name": "Old Haul Depot", "km": 2.0, "home": true}]
	await _open()
	await _tap("ui_up", joy)
	await _tap("ui_accept", joy)
	assert_true(m.is_open)
	assert_eq(m.selected, 1, "two real destinations leave the choice on Ochre")
	await _tap("ui_right", joy)
	assert_eq(m.selected, 0, "Verdance is next in orbital order")
	assert_eq(get_viewport().gui_get_focus_owner(), m._first)
	# Observe the button without attaching a world or starting a real flight.
	var launches: Array[int] = []
	if m._first:
		assert_eq(m._first.text, tr("Launch"))
		assert_false(m._first.disabled)
		m._first.pressed.connect(func() -> void: launches.append(m.selected))
	await _tap("ui_accept", joy)
	assert_eq(m._zoom_planet, 0)
	assert_true(launches.is_empty())
	await _tap("ui_accept", joy)
	assert_eq(launches, [0] as Array[int])
	assert_false(m.is_open)
	assert_true(_picked.is_empty())
	m.close_map()
	_p.close()
	CradleMode.profile = keep[0]
	CradleMode.persist = keep[1]
	GameState.flags = keep[2]
	RemoteProgress.sample = keep[3]
	Settings.last_input_pad = keep[4]


func test_return_rewards_and_passengers_fit_at_large_scale_in_each_language() -> void:
	var locale := TranslationServer.get_locale()
	var scale_before := Settings.ui_scale
	var size_before := get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	Settings.ui_scale = 1.5
	Settings.apply_ui_scale()
	_p.entries_fn = func() -> Array:
		var rows := []
		for i: int in [0, 6, 5, 1, 3]:
			var row := {"site": i, "km": 1.2, "name": HubPlan.hub_name("verdance", i),
				"fare": 33000.0 if i > 0 else 0.0, "town": HubPlan.town_name("verdance", i), "state": tr("New"),
				"offer": tr(str(HubPlan.entry("verdance", i).get("desc", "")))}
			if i > 0:
				row.gift = HubPlan.entry("verdance", i).gift
				row.rides = [{"type": "scoopie", "name": "Tack"}, {"type": "haulbug", "name": "Tin"}]
			if i == 6:
				row.tag = tr("NEXT STOP")
			rows.append(row)
		return rows
	_p.open_planets = func() -> void: pass
	_p.planets_open = func() -> bool: return true
	_p.planet_line_fn = func() -> String:
		return "%s  ·  %s" % [tr("Bases awake: %d of %d") % [6, 6], tr("You can fly with what you have.")]
	for lang: String in ["en", "de", "es", "fr", "pt_BR", "ja", "zh_CN"]:
		TranslationServer.set_locale(lang)
		await _open()
		await wait_process_frames(4)
		var win := get_viewport().get_visible_rect().grow(1.0)
		assert_true(win.encloses(_p._foot.get_global_rect()), lang + " footer")
		assert_true(win.encloses(_p._scroll.get_global_rect()), lang + " flights")
		var right := _p._scroll.get_global_rect().end.x + 1.0
		for item: Node in _p._list.find_children("*", "Control", true, false):
			if item is CurrencyIcon or item is Button or item is Label:
				assert_lte((item as Control).get_global_rect().end.x, right, lang + " " + item.name)
		_p.close()
		await get_tree().process_frame
	get_tree().root.size = size_before
	Settings.ui_scale = scale_before
	Settings.apply_ui_scale()
	TranslationServer.set_locale(locale)


func test_first_orbit_focus_steps_from_zoom_to_purchase_then_launch(joy: bool = use_parameters([true, false])) -> void:
	await _first_drive_purchase(joy, false)


func test_first_drive_bought_on_verdance_offers_ochre_without_launching(joy: bool = use_parameters([true, false])) -> void:
	await _first_drive_purchase(joy, true)


func _first_drive_purchase(joy: bool, from_verdance: bool) -> void:
	var keep := [CradleMode.profile, CradleMode.persist, GameState.flags, GameState.stats,
		GameState.currencies, Homeward.hud_override]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.from_float(1200000), "parts": BigNum.from_float(300)}
	Homeward.hud_override = 0.15
	Homeward.state().seen = ["ochre"]
	var m := SystemMap.new()
	add_child_autofree(m)
	m.on_here = _p.open
	m.open_map(false, true)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(m.selected, 1)
	assert_eq(get_viewport().gui_get_focus_owner(), m._first)
	assert_eq(m._first.text, tr("Build the drive"))
	if from_verdance:
		await _tap("ui_left", joy)
		assert_eq(m.selected, 0)
		assert_eq(m._first.text, tr("Bases on this planet"))
	await _tap("ui_accept", joy)
	assert_eq(m._zoom_planet, 0 if from_verdance else 1)
	if from_verdance:
		await _tap("ui_down", joy)
	var build := get_viewport().gui_get_focus_owner() as Button
	assert_eq(build.text if build else "", tr("Build the drive"))
	assert_true(m._accept_hint.visible, "show the next press before purchase")
	assert_eq(GameState.get_currency("parts").to_float(), 300.0, "zoom spends nothing")
	await _tap("ui_accept", joy)
	assert_eq(Homeward.drive(), 5)
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)
	assert_true(m.is_open, "buying the drive never launches")
	assert_eq(m.selected, 1)
	assert_eq(m._zoom_planet, 1)
	assert_eq(get_viewport().gui_get_focus_owner(), m._first)
	assert_eq(m._first.text, tr("Launch"))
	assert_false(m._first.disabled)
	m.close_map()
	CradleMode.profile = keep[0]
	CradleMode.persist = keep[1]
	GameState.flags = keep[2]
	GameState.stats = keep[3]
	GameState.currencies = keep[4]
	Homeward.hud_override = keep[5]

func test_no_confirmation_hint_while_all_stops_are_blocked() -> void:
	await _open()
	_p.close()
	_p.blocker_fn = func() -> String: return "Grounded"
	await _open()
	assert_null(_p._first)
	assert_does_not_have(_p._hint._parts, ["glyph", "ui_accept"])
	assert_has(_p._hint._parts, ["glyph", "ui_cancel"])
