extends GutTest
## Regression for the former ground trail. One badge or one edge cue, never both.


func test_guide_clears_the_tool_dock_radio_and_mission_card() -> void:
	var frame := Rect2(0, 0, 1280, 720).grow(-Waypoint.EDGE_INSET)
	var panels: Array[Rect2] = [Rect2(360, 552, 560, 150), Rect2(24, 624, 430, 72),
			Rect2(956, 24, 300, 138), Rect2()]
	var cue := Waypoint.Badge.clear_position(Vector2(640, 686), frame, panels)
	assert_eq(cue.y, frame.end.y, "the rear cue stays on the bottom edge")
	var left := Waypoint.Badge.clear_position(Vector2(150, 686), frame, panels)
	assert_lt(left.x, frame.get_center().x, "WREN keeps a left-hand cue on the left")
	for at: Vector2 in [cue, Vector2(150, 686), Vector2(1100, 100), Vector2(1246, 50)]:
		var p := Waypoint.Badge.clear_position(at, frame, panels)
		assert_eq(p, p.clamp(frame.position, frame.end))
		for panel: Rect2 in panels:
			assert_false(panel.grow(Waypoint.EDGE_INSET).has_point(p))
	var bench := Vector2(815, 190)
	assert_eq(Waypoint.Badge.clear_position(bench, frame, panels), bench)


func test_the_badge_tracks_the_target_and_yields_to_the_edge_cue() -> void:
	var w := Waypoint.new()
	add_child_autofree(w)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	w._badge.track(cam, Vector3(0, 0, -10), true, 1.0)
	assert_true(w._badge.visible)
	assert_true(w._badge._bench)
	assert_false(w.arrow.visible)
	assert_eq(w._badge.position, cam.unproject_position(Vector3(0, 0, -10)))
	w._badge.track(cam, Vector3(0, 0, 10), false, 1.0)
	assert_false(w._badge.visible)
	assert_true(w.arrow.visible)
	assert_true(w.arrow.position.is_finite())
	w._badge.clear()
	assert_false(w.arrow.visible)
	assert_false(w._badge.visible)


func test_the_badge_handles_a_target_at_camera_origin() -> void:
	var w := Waypoint.new()
	add_child_autofree(w)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	w._badge.track(cam, cam.global_position, false, 1.0)
	assert_engine_error_count(0)
	assert_true(w.arrow.position.is_finite())
	w._badge.track(null, Vector3.ZERO, false, 1.0)
	assert_false(w.arrow.visible)
	assert_false(w._badge.visible)


class BenchWorld extends Node:
	func bench_pos() -> Vector3:
		return Vector3(10, 0, 0)


func test_the_bench_glyph_stays_on_the_machine_when_the_walk_point_is_offset() -> void:
	var w := Waypoint.new()
	var yard := BenchWorld.new()
	add_child_autofree(yard)
	add_child_autofree(w)
	w.world = yard
	w._raw = yard.bench_pos()
	w._target = Vector3(10, 0, 2)
	w._settle(0.016)
	assert_eq(w._bench_anchor, yard.bench_pos())
	assert_eq(w._shown, w._target)
	w._alpha = 1.0
	w.set_target(null)
	w._settle(0.016)
	assert_eq(w._bench_anchor, yard.bench_pos(), "a short dropout keeps the same icon")
	w._alpha = 0.0
	w._settle(1.0)
	assert_null(w._bench_anchor)


class Arrival extends Node3D:
	var patch: Patch
	var hud: HUD


func test_the_renewal_title_has_no_prompt_or_arrow_to_the_next_job() -> void:
	var yard := Arrival.new()
	add_child_autofree(yard)
	yard.patch = Patch.new()
	yard.add_child(yard.patch)
	yard.patch.set_physics_process(false)
	yard.hud = HUD.new()
	yard.add_child(yard.hud)
	var cam := Camera3D.new()
	yard.add_child(cam)
	cam.current = true
	var w := Waypoint.new()
	w.world = yard
	yard.add_child(w)
	var goal := Vector3(0.0, 0.0, 15.0)
	w.set_target(goal)
	w._process(1.0)
	assert_true(w.arrow.visible)
	var audit: ClarityLog = autofree(ClarityLog.new(yard))
	assert_false(audit._guide_off())
	yard.hud.hold_corner(4.0, true, true)
	assert_true(audit._guide_off())
	yard.hud._process(0.4)
	w._process(0.4)
	assert_eq(yard.hud._top_left.modulate.a, 0.0)
	assert_false(yard.hud._prompt_mc.visible)
	assert_false(w.arrow.visible)
	assert_eq(w._target, goal)
	var next := Vector3(0.0, 1.0, -12.0)
	w.set_target(next)
	w._process(0.4)
	assert_false(w.visible)
	yard.hud._process(4.0)
	w._process(1.0)
	assert_false(yard.hud.all_held())
	assert_false(audit._guide_off())
	assert_eq(yard.hud._top_left.modulate.a, 1.0)
	assert_true(yard.hud._prompt_mc.visible)
	assert_true(w._badge.visible)
	assert_false(w.arrow.visible)
	yard.hud.hold_corner(4.0, true)
	assert_true(audit._guide_off())
	yard.hud._process(0.4)
	assert_eq(yard.hud._top_left.modulate.a, 1.0, "the wallet stays visible on a normal landing")
	yard.hud.hold_corner(0.0)
	yard.hud._process(0.016)
	assert_true(yard.hud._prompt_mc.visible, "fast launch releases the title early")


func test_distant_destination_stays_above_local_horizon_on_either_bank() -> void:
	var origin := Vector3.UP * 1500
	for side: float in [-1.0, 1.0]:
		var goal := origin.rotated(Vector3.FORWARD, side * 1.3)
		var aim := Waypoint.bearing_point(origin, goal)
		assert_gt(aim.y, origin.y)
		assert_gt(aim.x * side, 0.0)
		assert_true(aim.is_finite())


func test_command_target_clears_when_the_guide_changes() -> void:
	var w := Waypoint.new()
	add_child_autofree(w)
	var goal := Vector3(20, 0, 50)
	w.set_target(goal)
	w._settle(0.1)
	assert_eq(w.command_target(), goal)
	w.set_target(null)
	assert_null(w.command_target())


func test_distance_uses_card_units_and_resets_for_local_tools() -> void:
	var w := Waypoint.new()
	add_child_autofree(w)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	var pt := Vector3(0, 0, -20)
	w._badge.track(cam, pt, false, 1.0, 0.0, null, 1700.0)
	assert_eq(w._badge._distance, Objectives.dist_text(1700.0))
	w._badge.track(cam, pt, false, 1.0, 0.0, null, 47.0)
	assert_eq(w._badge._distance, tr("%d m") % 47)
	w._badge.track(cam, pt, true, 1.0)
	assert_eq(w._badge._distance, "")


func test_home_tracks_heading_and_yields_to_other_panels() -> void:
	var here := Vector3.UP * 1800
	var home := here + Vector3.FORWARD * 140
	assert_eq(Waypoint.home_direction(here, home, Basis.IDENTITY), Vector2.UP)
	assert_true(Waypoint.home_direction(here, home, Basis(Vector3.UP, PI / 2)).is_equal_approx(Vector2.RIGHT))
	assert_true(Waypoint.home_direction(here, home, Basis(Vector3.UP, PI)).is_equal_approx(Vector2.DOWN))
	assert_true(Waypoint.home_direction(here, home, Basis(Vector3.RIGHT, -PI / 2)).is_equal_approx(Vector2.UP))
	var screen := Rect2(0,0,960,540)
	var occupied := Rect2(260,0,440,120)
	var slot := Waypoint.Badge.home_slot(screen, [occupied])
	assert_true(screen.has_point(slot))
	assert_false(occupied.has_point(slot))
	assert_false(Waypoint.Badge.home_slot(screen, [screen]).is_finite())


func test_home_deduplication_and_panel_reservation() -> void:
	var yard := Vector3(0, 100, 0)
	assert_true(Waypoint.home_goal(yard + Vector3(5, 0, 0), yard))
	assert_false(Waypoint.home_goal(yard.rotated(Vector3.RIGHT, 0.5), yard))
	assert_false(Waypoint.home_goal(null, yard))
	var marker := Waypoint.new()
	marker._home = Control.new()
	marker._home.position = Vector2(200, 150)
	marker._put_up(marker._home, [])
	assert_eq(marker.home_rect(), Rect2(132, 128, 136, 44))
	marker._up.clear()
	assert_false(marker.home_rect().has_area())
	marker._home.free()
	marker.free()


func test_route_strip_hands_off_at_street_range_and_reserves_home_space() -> void:
	var w := Waypoint.new()
	w._lead_cache = 1
	add_child_autofree(w)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	var here := Vector3.UP * 1800
	w._track_route(here, here + Vector3.FORWARD * 47, null)
	assert_false(w.route_rect().has_area())
	w._track_route(here, here + Vector3.FORWARD * 1500, null)
	assert_true(w.route_rect().has_area())
	assert_eq(w._route_dir, Vector2.UP)
	var view := get_viewport().get_visible_rect()
	var home_at := Waypoint.Badge.home_slot(view, [w.route_rect()])
	assert_false(w.route_rect().intersects(Rect2(home_at - Vector2(68, 22), Vector2(136, 44))))


func test_named_bearing_reserves_both_edges_and_keeps_distance_in_tight_spaces() -> void:
	var font := ThemeDB.fallback_font
	var view := Rect2(0, 0, 1280, 720)
	var occupied: Array[Rect2] = [Rect2(0,0,190,80), Rect2(920,12,340,164), Rect2(10,550,520,130)]
	var at := Waypoint.Badge.home_slot(view, occupied)
	var size := Waypoint.Badge.route_size(at, view, occupied, font, "Garden Row")
	assert_eq(size, Waypoint.Badge.NAMED)
	var reserved := Rect2(at - size * 0.5, size)
	var home := Waypoint.Badge.home_slot(view, [reserved])
	assert_false(reserved.intersects(Rect2(home - Vector2(68, 22), Vector2(136, 44))))
	occupied.append(Rect2(at + Vector2(80,-12), Vector2(240,72)))
	assert_eq(Waypoint.Badge.route_size(at, view, occupied, font, "Garden Row"), Waypoint.Badge.COMPACT)
	assert_eq(Waypoint.Badge.route_size(at, view, [], font, "Far too long for a single translated destination"), Waypoint.Badge.COMPACT)
	assert_eq(Waypoint.Badge.route_size(Vector2(75,40), view, [], font, "Garden Row"), Waypoint.Badge.COMPACT)


func test_navigator_preserves_center_and_wraps_home_and_robot_bearings() -> void:
	var nav := Waypoint.Badge.Navigator.new()
	add_child_autofree(nav)
	var view := Rect2(0, 0, 1280, 720)
	var goal := Rect2(926, 8, 330, 112)
	var slot := nav.slot(view, [goal])
	assert_true(slot.has_area())
	assert_false(slot.intersects(goal))
	assert_eq(slot.get_center().x, 640.0)
	assert_false(nav.slot(view, [Rect2(530, 20, 220, 100)]).has_area())
	nav.size = slot.size
	assert_eq(nav.bearing_x(0), nav.size.x / 2)
	assert_eq(nav.bearing_x(-170), 16.0)
	assert_eq(nav.bearing_x(170), nav.size.x - 16)
	assert_almost_eq(nav.angle(Vector2.RIGHT), 90.0, 0.001)
	assert_almost_eq(nav.angle(Vector2.LEFT), -90.0, 0.001)
	var here := Vector3.BACK * 1000
	var north := -SphereGrid.frame(here).z
	var camera := SphereGrid.frame(here)
	for yaw: float in [-179.0, -1.0, 0.0, 1.0, 179.0]:
		var basis := camera.rotated(here.normalized(), deg_to_rad(-yaw))
		var heading := -nav.angle(Waypoint.home_direction(here, north, basis))
		assert_almost_eq(heading, yaw, 0.001)
		var target := north.rotated(here.normalized(), deg_to_rad(1))
		var relative := nav.angle(Waypoint.home_direction(here, target, basis))
		assert_almost_eq(wrapf(heading + relative, -180, 180), -1.0, 0.001)


func test_navigator_samples_nearby_crew_using_command_roles() -> void:
	var nav := Waypoint.Badge.Navigator.new()
	var crew := SphereCrew.new()
	add_child_autofree(nav)
	add_child_autofree(crew)
	var here := Vector3.BACK * 1000
	for offset: int in [30, -40, 90]:
		var d := (here + Vector3.RIGHT * offset).normalized()
		crew.units.append({"bot": null, "rec": {"dir": d}, "role": "clean" if offset > 0 else "haul"})
	nav.scan(crew, here, SphereGrid.frame(here), 0.1)
	assert_eq(nav.roles, ["clean", "haul"] as Array[String])
	assert_almost_eq(nav.contacts[0].x, 90.0, 0.01)
	assert_almost_eq(nav.contacts[1].x, -90.0, 0.01)
	crew.units.clear()
	nav.scan(crew, here, SphereGrid.frame(here), 0.2)
	assert_true(nav.contacts.is_empty())


func test_homebound_bearings_share_the_house_unless_a_turn_is_needed() -> void:
	assert_true(Waypoint.same_heading(179, -179))
	assert_true(Waypoint.same_heading(-2, 1))
	assert_false(Waypoint.same_heading(45, 90))


func test_convoy_counts_group_by_role_across_north() -> void:
	var nav := Waypoint.Badge.Navigator.new()
	add_child_autofree(nav)
	nav.contacts.assign([Vector2(359, 0.4), Vector2(1, 0.6), Vector2(0, 0.7), Vector2(34, 0.8)])
	nav.roles.assign(["haul", "haul", "clean", "haul"])
	var groups := nav.groups()
	assert_eq(groups.size(), 3)
	assert_eq(groups[0].n, 2)
	assert_eq(groups[0].role, "haul")
	assert_eq(groups[1].n, 1)
	assert_eq(groups[1].role, "clean")
	nav.heading = 180.0
	assert_true(nav.groups().is_empty())


func test_personal_pin_round_trip_and_removal() -> void:
	var old := Waypoint.personal_point()
	var pin := Vector3(1500.5, -4, 101)
	Waypoint.set_personal(pin)
	assert_eq(Waypoint.personal_point(), pin)
	Waypoint.set_personal(Vector3.INF)
	assert_eq(Waypoint.personal_point(), pin)
	Waypoint.set_personal(Vector3.ZERO)
	assert_eq(Waypoint.personal_point(), Vector3.ZERO)
	Waypoint.set_personal(old)


func test_side_events_keep_the_compass_and_mission_card_free() -> void:
	for width: float in [853.0, 960.0, 1280.0, 1920.0]:
		var view := Vector2(width, width * 0.5625)
		var wallet := Rect2(18, 16, 160, 86)
		var mission := Rect2(width - 322, 16, 304, 136)
		for pin: bool in [false, true]:
			var at := EventHUD.event_slot(view, wallet, mission, 320, pin)
			var card := Rect2(at, Vector2(320, 110))
			var nav := Waypoint.Badge.Navigator.slot(Rect2(Vector2.ZERO, view), [wallet, mission, card], pin)
			assert_true(nav.has_area(), "signal keeps navigation at %d" % width)
			assert_true(Rect2(Vector2.ZERO, view).encloses(card))
			for panel: Rect2 in [wallet, mission, nav]:
				assert_false(card.intersects(panel))


func test_selected_pin_then_nearest_contact_wins_label_conflicts() -> void:
	var nav := Waypoint.Badge.Navigator.new()
	add_child_autofree(nav)
	var font := nav.get_theme_default_font()
	nav.destination = "Garden Row  1.8 km"
	nav.home = "25 m"
	nav.goal_m = 1800
	nav.home_m = 25
	for width: float in [184.0, 275.0, 620.0]:
		nav.size = Vector2(width, 106)
		nav.home_angle = 0
		nav.route_angle = 0
		nav.personal = ""
		var pins := nav.layout_pins(font)
		assert_eq(pins.size(), 1)
		assert_eq(pins[0].kind, "home")
		nav.personal = "2.7 km"
		assert_eq(nav.layout_pins(font)[0].kind, "pin")
		for i in range(-180, 181, 10):
			nav.route_angle = i
			nav.home_angle = -i
			var boxes: Array[Rect2] = []
			for pin: Dictionary in nav.layout_pins(font):
				assert_true(Rect2(Vector2.ZERO, nav.size).encloses(pin.box))
				for box: Rect2 in boxes:
					assert_false(box.intersects(pin.box))
				boxes.append(pin.box)


func test_bot_bay_badge_uses_the_machine_but_keeps_the_walk_point() -> void:
	var yard := BenchWorld.new()
	add_child_autofree(yard)
	var bay := BotBay.new()
	yard.add_child(bay)
	bay.position = Vector3(25, 0, 10)
	bay.add_to_group("bot_bay")
	var w := Waypoint.new()
	add_child_autofree(w)
	w.world = yard
	w._raw = bay.stand_point()
	w._target = w._raw
	w._settle(0.016)
	assert_true(w.station_marker())
	assert_eq(w._bench_anchor, bay.global_position)
	assert_eq(w._shown, bay.stand_point())
	w._raw = Vector3(32, 0, 10)
	w._adopt(w._raw)
	assert_false(w.station_marker())

func test_compass_stays_legible_when_home_and_goal_trade_places() -> void:
	var nav := Waypoint.Badge.Navigator.new()
	add_child_autofree(nav)
	nav.size = Vector2(280, 106)
	nav.home = "20 m"
	nav.destination = "Garden Row  20 m"
	nav.home_m = 20.0
	var font := nav.get_theme_default_font()
	for hz: int in [30, 60, 120]:
		var changes := 0
		var previous := ""
		for frame in range(2 * hz):
			nav.route_angle = wrapf(360.0 * frame / hz, -180.0, 180.0)
			nav.home_angle = nav.route_angle
			nav.personal_angle = nav.route_angle
			nav.goal_m = 20.0 + (0.1 if frame % 2 else -0.1)
			nav.personal = "500 m" if frame >= hz and frame < hz + 3 else ""
			var current: String = nav.layout_pins(font)[0].kind
			if nav.personal != "":
				assert_eq(current, "pin")
			if frame > 0 and previous != current:
				changes += 1
			previous = current
		assert_eq(changes, 2, "only entering and leaving the pin at %d Hz" % hz)
	nav.goal_m = 21.0
	assert_eq(nav.layout_pins(font)[0].kind, "home")
	nav.goal_m = 19.0
	assert_eq(nav.layout_pins(font)[0].kind, "goal")
	nav.goal_m = 20.1
	assert_eq(nav.layout_pins(font)[0].kind, "goal")
	nav.reset_priority()
	assert_eq(nav.layout_pins(font)[0].kind, "home", "fresh target starts with the nearest")


func test_compass_keeps_distant_walk_when_standalone_route_card_has_no_room() -> void:
	var w := Waypoint.new()
	w._lead_cache = 1
	add_child_autofree(w)
	w.set_process(false)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	var here := Vector3.UP * 1800.0
	var goal := here.rotated(Vector3.RIGHT, -0.9)
	var orb := SliceOrbit.new()
	autofree(orb)
	w.set_target(goal)
	w._adopt(goal)
	assert_false(w._route.visible)
	var slot := Rect2(100, 10, 330, 106)
	w._track_nav(orb, here, slot, true, 0.016)
	assert_eq(w._nav.destination, Waypoint.Badge.distance_text(OrbitUp.ground_dist(here, goal)))
	assert_almost_eq(w._nav.goal_m, OrbitUp.ground_dist(here, goal), 0.01)
	w.set_target(null)
	w._track_nav(orb, here, slot, false, 0.016)
	assert_eq(w._nav.destination, "")
