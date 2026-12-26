extends GutTest
## [sysmap] The solar-system map's layout (ui/system_map.gd): orbit lanes in AU order with room
## for each planet's rings, and a zoom framing that makes the selected globe large on screen.
## [sysmap2] Discovery and unlock order (systems/homeward.gd) and the clean view: no 3D text, only
## discovered planets shown, the orrery framed clear of the info panel.

var _profile: Dictionary
var _flags: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.flags = _flags


func _set_pct(vals: Dictionary) -> void:
	for id: String in vals:
		(Homeward.state()["pct"] as Dictionary)[id] = float(vals[id])


func _map() -> SystemMap:
	var m := SystemMap.new()
	autofree(m)
	m._layout_orbits()
	return m


func test_orbits_follow_au_and_leave_ring_room() -> void:
	var m := _map()
	var n: int = Homeward.planets().size()
	assert_eq(m._orbit_rs.size(), n)
	var order: Array[int] = []
	for k: int in n:
		order.append(k)
	order.sort_custom(func(a: int, b: int) -> bool: return SolarSystem.orbit_au(m._pid_of(a)) < SolarSystem.orbit_au(m._pid_of(b)))
	assert_gt(m._orbit_rs[order[0]] - m._reach(order[0]), SystemMap.SUN_ZONE - 0.001, "first lane clears the suns")
	for i: int in range(1, order.size()):
		var a: int = order[i - 1]
		var b: int = order[i]
		assert_gt(m._orbit_rs[b] - m._orbit_rs[a], maxf(m._reach(a) + m._globe_r(b), m._reach(b) + m._globe_r(a)), "%s and %s: no ring reaches the other globe" % [m._pid_of(a), m._pid_of(b)])


func test_ringed_planets_reach_past_twice_their_radius() -> void:
	var m := _map()
	for k: int in Homeward.planets().size():
		if SystemMap.RING_REACH.has(m._pid_of(k)):
			assert_gt(m._ring_out(k), m._globe_r(k) * 2.1)


func test_zoom_fills_the_screen() -> void:
	var m := _map()
	var t: float = tan(deg_to_rad(42.0) * 0.5)
	for k: int in Homeward.planets().size():
		var eye: float = m._zoom_dist(k) * 1.52
		var globe_share: float = m._globe_r(k) / (eye * t)  # of the screen height
		var ring_share: float = m._ring_out(k) / (eye * t)
		assert_gt(globe_share, 0.3, "%s globe is big when zoomed" % m._pid_of(k))
		assert_lt(ring_share, 0.81, "%s rings stay on screen" % m._pid_of(k))


# --- [sysmap2] Discovery and unlock order -------------------------------------------------------

func test_start_of_game_only_verdance_is_known() -> void:
	assert_true(Homeward.discovered(0))
	for k: int in range(1, Homeward.planets().size()):
		assert_false(Homeward.discovered(k), "%s hidden at the start" % Homeward.planet_def(k)["id"])
	assert_eq(Homeward.discovered_count(), 1)


func test_planets_are_discovered_strictly_in_campaign_order() -> void:
	var at: float = float(Homeward.cfg().get("discover_at", 0.25))
	_set_pct({"verdance": at})
	assert_true(Homeward.discovered(1), "Ochre shows once Verdance reaches discover_at")
	assert_false(Homeward.discovered(2))
	# A later planet's predecessor alone is not enough: the chain must be unbroken.
	assert_false(Homeward.discovered_of(3, [0.0, 0.0, 1.0, 0.0, 0.0], [], []), "Rime needs Ochre and Tidewell first")
	assert_true(Homeward.discovered_of(3, [1.0, 1.0, 1.0, 0.0, 0.0], [], []))
	var rime: float = Homeward.leave_pct(3)
	assert_false(Homeward.discovered_of(4, [1.0, 1.0, 1.0, rime - 0.01, 0.0], [], []))
	assert_true(Homeward.discovered_of(4, [1.0, 1.0, 1.0, rime, 0.0], [], []))


func test_discovered_is_not_unlocked_until_chart_and_drive() -> void:
	_set_pct({"verdance": 0.3})
	assert_true(Homeward.discovered(1))
	assert_false(Homeward.unlocked(1), "no chart and no drive yet")
	_set_pct({"verdance": 0.6})
	assert_false(Homeward.unlocked(1), "charted, but the Mk V drive is missing")
	Homeward.state()["drive"] = 5
	assert_true(Homeward.unlocked(1))
	assert_false(Homeward.unlocked(2), "Tidewell is not even discovered")
	assert_ne(SystemMap.launch_blocker(null, 2), "")


class LaunchYard extends Node:
	var patch: Patch
	var launching := false


func _launch_status(m: SystemMap) -> String:
	var panel: PanelContainer = autofree(m._info_panel())
	return (panel.get_child(0).get_child(2) as Label).text


func _launch_line_count(m: SystemMap, line: String) -> int:
	var panel: PanelContainer = autofree(m._info_panel())
	var found := 0
	for item in panel.find_children("*", "Label", true, false):
		if item.text == line:
			found += 1
	return found


func test_first_launch_briefing_keeps_the_drill_on_the_ready_card() -> void:
	_set_pct({"verdance": 0.15})
	var m := _map()
	m.selected = 1
	m.travel = true
	var script := HomewardDirector.exit_lines("drive_built")
	assert_false(script.is_empty())
	var label := " ".join(script)
	for phase: int in 3:
		if phase == 1:
			Homeward.state().drive = 5
		if phase == 2:
			Homeward.make_planet_world(1)
		assert_eq(_launch_line_count(m, label), int(phase == 1), "only on the first ready launch")


func test_first_ochre_launch_explains_the_return_after_blockers_and_cargo() -> void:
	_set_pct({"verdance": 0.15})
	var m := _map()
	m.selected = 1
	m.travel = true
	var blocker := SystemMap.launch_blocker(null, 1)
	assert_ne(blocker, "")
	assert_eq(_launch_status(m), blocker)
	Homeward.state().drive = 5
	assert_eq(_launch_status(m), tr("You can fly straight back to Verdance."))
	assert_eq(m._first.text, tr("Launch"))
	assert_false(m._first.disabled)
	m.travel = false
	assert_eq(_launch_status(m), tr("Ready to launch"), "the survey map keeps its status")
	m.travel = true
	var yard: LaunchYard = autofree(LaunchYard.new())
	yard.patch = autofree(Patch.new())
	m.world = yard
	yard.patch.compartment.reserve(1.875)
	assert_eq(_launch_status(m), tr("Your load stays on %s.") % Homeward.planet_name(0))
	m.world = null
	Homeward.make_planet_world(1)
	assert_eq(_launch_status(m), tr("Ready to launch"), "regular visits keep the launch status")


func test_parts_notice_only_on_a_ready_first_flight_with_or_without_cargo() -> void:
	var m := _map()
	m.selected = 1
	m.travel = true
	var note := tr("New planets start with no Parts.")
	_set_pct({"verdance": 0.15})
	assert_eq(_launch_line_count(m, note), 0, "drive missing")
	Homeward.state().drive = 6
	assert_eq(_launch_line_count(m, note), 1, "empty load")
	m._locked = true
	assert_eq(_launch_line_count(m, note), 0, "already in flight")
	m._locked = false
	m.travel = false
	assert_eq(_launch_line_count(m, note), 0, "survey only")
	m.travel = true
	var yard: LaunchYard = autofree(LaunchYard.new())
	yard.patch = autofree(Patch.new())
	yard.patch.compartment.add("metal", 1.0)
	m.world = yard
	GameState.flags.erase(CradleMode.CampaignParts.OWN)
	for k: int in range(1, Homeward.planets().size()):
		var origin := Homeward.current_planet()
		_set_pct({Homeward.planet_def(origin).id: Homeward.leave_pct(origin)})
		(Homeward.state()["beats"] as Array).append(Homeward.leave_story_beat(origin))
		m.selected = k
		assert_eq(_launch_status(m), tr("Your load stays on %s.") % Homeward.planet_name(origin))
		assert_eq(float(Homeward.arrival_kit(k).get("parts", 0.0)), 0.0, Homeward.planet_name(k))
		assert_eq(_launch_line_count(m, note), 1, Homeward.planet_name(k))
		Homeward.make_planet_world(k)
		assert_eq(_launch_line_count(m, note), 0, "already visited")
		CradleMode.profile["current"] = Homeward.world_of(k)
		GameState.flags[CradleMode.CampaignParts.OWN] = true
	m.selected = 0
	assert_eq(_launch_status(m), tr("Your load stays on %s.") % Homeward.planet_name(Homeward.current_planet()))
	assert_eq(_launch_line_count(m, note), 0, "return to Verdance")
	# Older Ochre and Verdance share Parts. The load still stays on Ochre.
	GameState.flags.erase(CradleMode.CampaignParts.OWN)
	CradleMode.profile["current"] = Homeward.world_of(1)
	assert_eq(_launch_status(m), tr("Your load stays on %s.") % Homeward.planet_name(1))
	assert_eq(_launch_line_count(m, note), 0, "shared legacy purse")


func test_telescope_spots_only_the_next_planet() -> void:
	assert_false(Homeward.spot(2), "can't skip ahead")
	assert_true(Homeward.spot(1))
	assert_true(Homeward.discovered(1))
	assert_false(Homeward.spot(1), "already known")
	assert_true(Homeward.spot(2))
	assert_eq(Homeward.discovered_count(), 3)
	assert_eq(Homeward.sanitize(Homeward.state())["seen"], ["ochre", "tidewell"], "seen survives a load")


# --- [sysmap2] Clean view ------------------------------------------------------------------------

func _labels_under(n: Node) -> int:
	var c: int = 1 if n is Label3D else 0
	for ch: Node in n.get_children():
		c += _labels_under(ch)
	return c


func test_map_has_no_3d_text_and_shows_only_discovered_planets() -> void:
	_set_pct({"verdance": 1.0, "ochre": 0.3})
	var m := SystemMap.new()
	add_child_autofree(m)
	m.open_map()
	assert_eq(_labels_under(m._vp), 0, "no Label3D in the orrery")
	var shown: int = 0
	for k: int in m._planets.size():
		if m._planets[k].visible:
			shown += 1
			assert_true(Homeward.discovered(k))
		assert_eq(m._orbits[k].visible, m._planets[k].visible, "orbit lines only for known planets")
	assert_eq(shown, 3, "Verdance, Ochre and Tidewell")
	m._cycle(1)
	assert_true(Homeward.discovered(m.selected), "cycling skips hidden planets")
	m._select(4, true)
	assert_ne(m.selected, 4, "hidden planets can't be selected")
	m.close_map()
	assert_false(get_tree().paused)


func test_planet_meter_shows_the_first_job_and_never_rounds_up_to_departure_or_restoration() -> void:
	_set_pct({"verdance": 1323.0 / 8726.0, "ochre": 3.0 / 5499.0})
	for requirement: Array in Homeward.planet_def(0).needs_tech:
		Homeward.techs().append(requirement[0])
	var m := SystemMap.new()
	add_child_autofree(m)
	m.open_map()
	for sample: Array in [
		[1, 3.0 / 5499.0, "0.055%"],
		[0, 1308.0 / 8726.0, "14.98%"],
		[0, 0.15, "15.00%"],
		[0, 1309.0 / 8726.0, "15.00%"],
		[0, 8725.0 / 8726.0, "99.98%"],
		[0, 1.0, "100.00%"],
	]:
		m.selected = sample[0]
		_set_pct({Homeward.planet_def(m.selected).id: sample[1]})
		m._rebuild_cards()
		var bar := m._panel.find_children("*", "ProgressBar", true, false)[0] as ProgressBar
		var label := bar.get_parent().get_child(1) as Label
		assert_eq(label.text, sample[2])
		assert_almost_eq(bar.value, sample[1], 0.0000001)
	m.close_map()


func test_last_street_keeps_both_readings_in_the_same_meter() -> void:
	var prior := Homeward.hud_override
	var locale := TranslationServer.get_locale()
	_set_pct({"verdance": 0.68})
	Homeward.state().drive = 5
	var m := SystemMap.new()
	add_child_autofree(m)
	m.open_map()
	m.selected = 0
	Homeward.hud_override = 8725.0 / 8726.0
	assert_eq(m._progress_label(0, Homeward.clean_share(0)), "99.98% clean  ·  68.00% restored")
	Homeward.hud_override = 1.0
	for lang in ["en", "fr", "de", "es", "pt_BR", "ja", "zh_CN"]:
		TranslationServer.set_locale(lang)
		m._rebuild_cards()
		for frame in 4:
			await get_tree().process_frame
		var bar := m._panel.find_children("*", "ProgressBar", true, false)[0] as ProgressBar
		var label := bar.get_parent().get_child(1) as Label
		assert_eq(label.text, (tr("%s%% clean") % "100.00") + "  ·  " + (tr("%s restored") % "68.00%"), lang)
		assert_almost_eq(bar.value, 0.68, 0.000001)
		assert_gte(bar.size.x, 44.0, lang)
		assert_lte(m._panel.size.x, SystemMap.PANEL_W + 1.0, lang)
	TranslationServer.set_locale(locale)
	Homeward.hud_override = prior
	m.close_map()


func test_overview_fits_left_of_the_panel() -> void:
	_set_pct({"verdance": 1.0, "ochre": 1.0, "tidewell": 1.0, "rime": 1.0})
	var m := SystemMap.new()
	add_child_autofree(m)
	m.open_map()
	var known: Array[int] = [0, 1, 2, 3, 4]
	var fr: Rect2 = m.free_rect()
	var bx: Rect2 = m._overview_box(m._ov_xf, known)
	var t: float = tan(deg_to_rad(SystemMap.FOV) * 0.5)
	var shift: Vector2 = m._ov_off / (SystemMap.NEAR * t)
	var on_screen := Rect2(bx.position - shift, bx.size)
	assert_true(fr.grow(0.01).encloses(on_screen), "every orbit stays in the free area: %s in %s" % [on_screen, fr])
	m.close_map()


func test_rocket_prices_show_exact_cubes_and_parts_and_leave_the_free_drive_clear() -> void:
	var m := _map()
	m.travel = true
	for level: int in [4, 5, 6]:
		Homeward.state().drive = level
		var box := VBoxContainer.new()
		add_child_autofree(box)
		if level == 5:
			Homeward.state().seen = ["ochre", "tidewell", "rime"]
		m._drive_row(box, 3 if level == 5 else 0)
		await get_tree().process_frame
		if level == 6:
			assert_eq(box.get_child_count(), 2, "the last drive needs no money")
			continue
		assert_eq(box.get_child_count(), 3)
		if box.get_child_count() < 3:
			continue
		var row := box.get_child(1) as BenchKit.CostRow
		assert_not_null(row)
		if not row:
			continue
		assert_eq(row.get_child(0).currency, "cubes")
		assert_eq(row.get_child(1).text, Currencies.exact_text(1200000))
		assert_eq(row.get_child(3).currency, "parts")
		assert_eq(row.get_child(4).text, "300" if level == 4 else "500")
		assert_eq(row.accessibility_name, Currencies.cost_text(Homeward.next_drive().cost, 1.0, true))
		assert_lte(row.get_combined_minimum_size().x, SystemMap.PANEL_W - 28)


func test_drive_and_controls_fit_at_720p_with_150_percent_interface() -> void:
	var locale := TranslationServer.get_locale()
	var balances := GameState.currencies
	GameState.currencies = {"cubes": BigNum.from_float(55)}
	_set_pct({"verdance": 0.15})
	Homeward.state().seen = ["ochre"]
	var view := SubViewport.new()
	view.size = Vector2i(853, 480)
	add_child_autofree(view)
	var m := SystemMap.new()
	view.add_child(m)
	m.travel = true
	m._root.show()
	m._cards = Control.new()
	m._root.add_child(m._cards)
	m._cards.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m._layout_orbits()
	for lang in ["en", "fr", "pt_BR"]:
		TranslationServer.set_locale(lang)
		for k in [0, 1]:
			m.selected = k
			m._rebuild_cards()
			for frame in 6:
				await get_tree().process_frame
			assert_true(view.get_visible_rect().encloses(m._panel.get_global_rect()), lang)
			var buttons := m._panel.find_children("*", "Button", true, false)
			assert_eq(buttons.size(), 2)
			if buttons.size() == 2:
				assert_eq(buttons[1].text, tr("You still need %s.") % L10nFmt.amount("cubes", 1199945, false, "", true))
				assert_false(buttons[1].clip_text)
	TranslationServer.set_locale(locale)
	GameState.currencies = balances


func test_optional_departure_log_separates_funding_and_the_actual_gate() -> void:
	var prior := GameState.currencies
	var stats := GameState.stats
	GameState.currencies = {"cubes": BigNum.from_float(0.0), "parts": BigNum.from_float(0.0)}
	GameState.stats = {"time_played": 120.0, "distance_m": 27.0, "cubes_cashed": 3}
	var logbook: ClarityLog = autofree(ClarityLog.new())
	var start := logbook.departure_sample()
	assert_string_contains(start, "survey=0 drive=saving")
	assert_string_contains(start, "walked=27 sales=3")
	assert_eq(logbook.departure_sample(), "")
	GameState.stats.junk_scooped = 7
	GameState.stats.robot_bales = 4
	GameState.currencies.parts = BigNum.from_float(102.0)
	assert_eq(logbook.departure_sample(), "", "robot income does not flood the log")
	GameState.stats.time_played += 60.0
	var tick := logbook.departure_sample()
	assert_string_contains(tick, "t=180.0")
	assert_string_contains(tick, "scoops=7 crew_bales=4 blocks=0/0 cubes=0 parts=102")
	for id: String in Homeward.drive_def(5).cost:
		GameState.currencies[id] = BigNum.from_float(Homeward.drive_def(5).cost[id])
	assert_string_contains(logbook.departure_sample(), "survey=0 drive=funded")
	_set_pct({"verdance": 0.15})
	assert_string_contains(logbook.departure_sample(), "survey=1 drive=buyable")
	Homeward.state().drive = 5
	assert_string_contains(logbook.departure_sample(), "drive=launchable")
	logbook.world = autofree(LaunchYard.new())
	logbook.world.set("launching", true)
	assert_string_contains(logbook.departure_sample(), "drive=boarding")
	Homeward.make_planet_world(1)
	assert_eq(logbook.departure_sample(), "")
	GameState.currencies = prior
	GameState.stats = stats
