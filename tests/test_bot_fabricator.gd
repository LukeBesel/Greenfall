extends GutTest
## [orbC] The Bot Fabricator (robots/fabricator/bot_fabricator.gd) and the crew's near budget.

var _g5: SphereGrid
var _t5: SphereTerrain
var _flags: Dictionary
var _cur: Dictionary
var _upgrades: Dictionary
var _profile: Dictionary
var _stats: Dictionary


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_upgrades = GameState.upgrades.duplicate()
	_profile = CradleMode.profile.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = {}
	for id: String in ["cubes", "parts"]:
		_cur[id] = GameState.get_currency(id).to_float()


func after_each() -> void:
	GameState.flags = _flags
	GameState.upgrades = _upgrades
	CradleMode.profile = _profile
	GameState.stats = _stats
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))


func _crew() -> SphereCrew:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	return crew


func _fab(crew: SphereCrew, sites: Array) -> BotFabricator:
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = "test_planet"
	f.set_process(false)
	BotFabricator.state("test_planet")["built"] = true
	f.cap = 6
	f.only_types = ["scoopie", "haulbug"]
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, sites, t, tier)
	return f


func _give(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.currencies["parts"] = BigNum.from_float(parts)


func test_mix_order_follows_the_weights() -> void:
	var mix: Dictionary = {"scoopie": 3, "haulbug": 1}
	var made: Dictionary = {}
	var allowed: Array[String] = ["scoopie", "haulbug", "seedling"]
	for i: int in 8:
		var t: String = BotFabricator.next_type(mix, made, allowed)
		made[t] = int(made.get(t, 0)) + 1
	assert_eq(int(made.get("scoopie", 0)), 6)
	assert_eq(int(made.get("haulbug", 0)), 2)
	assert_false(made.has("seedling"), "weight 0 is never built")
	assert_eq(BotFabricator.next_type({}, {}, allowed), "", "empty mix builds nothing")


func test_fleet_cap_scales_with_planet_size_into_the_hundreds() -> void:
	var caps: Dictionary = {}
	for id: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		caps[id] = BotFabricator.cap_for_cells(GlobeSpec.cells_for(int(GlobeSpec.of(id)["frequency"])))
	assert_lt(int(caps["ochre"]), int(caps["verdance"]))
	assert_lt(int(caps["verdance"]), int(caps["tidewell"]))
	assert_lt(int(caps["tidewell"]), int(caps["rime"]))
	assert_lt(int(caps["rime"]), int(caps["anvil"]))
	assert_gte(int(caps["tidewell"]), 100, "hundreds from the Fabricator's planet on")
	assert_gte(int(caps["anvil"]), 300)


func test_builds_robots_pays_and_stops_at_the_cap() -> void:
	var crew: SphereCrew = _crew()
	var sites: Array = [{"cell": 100}, {"cell": 3000}]
	var f: BotFabricator = _fab(crew, sites)
	_give(1e7, 1e6)
	var c0: float = GameState.get_currency("cubes").to_float()
	var bs: float = float(BotFabricator.cfg()["build_s"])
	for i: int in 10:
		f.tick(bs * 0.5)
		f.tick(bs * 0.5 + 0.01)
	assert_eq(crew.robots().size(), 6, "stops at the fleet cap")
	assert_eq(f.status, "No room for more robots.")
	var per: float = float(BotFabricator.robot_cost("scoopie")["cubes"])
	assert_lt(GameState.get_currency("cubes").to_float(), c0 - per * 3.0, "paid cubes for its robots")
	var hubs: Dictionary = {}
	for u: Dictionary in crew.robots():
		hubs[int(u["hub"])] = int(hubs.get(int(u["hub"]), 0)) + 1
	assert_eq(int(hubs.get(100, 0)), 3, "new robots spread over the hubs")
	assert_eq(int(hubs.get(3000, 0)), 3)
	assert_eq(int((BotFabricator.state("test_planet")["made"] as Dictionary).get("scoopie", 0)), 5, "3:1 mix after 6 robots: 5 + 1 (ties go to the bigger share)")


func test_no_line_on_any_planet_builds_faster_than_one_a_minute() -> void:
	for id: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var line: Dictionary = BotFabricator.settings(id)
		assert_gte(float(line.build_s), 60.0, id)
		for arm: Dictionary in line.get("upgrades", []):
			assert_gte(float(arm.build_s), 60.0, id + ", upgraded")
	var crew: SphereCrew = _crew()
	var f: BotFabricator = _fab(crew, [{"cell": 100}])
	f.cap = 50
	BotFabricator.state("test_planet")["level"] = f.max_level()
	_give(1e12, 1e9)
	for i: int in 605:
		f.tick(1.0)
	assert_eq(crew.robots().size(), 10, "ten in ten minutes with endless money")
	f.tick(3600.0)
	f.tick(1.0)
	assert_eq(crew.robots().size(), 11, "an hour-long stall does not pay out a burst")


func test_waits_for_money_and_pauses() -> void:
	var crew: SphereCrew = _crew()
	var f: BotFabricator = _fab(crew, [{"cell": 100}])
	_give(0.0, 0.0)
	f.tick(100.0)
	assert_eq(crew.robots().size(), 0)
	assert_eq(f.status, "Waiting for cubes and parts.")
	_give(1e7, 1e6)
	f.set_paused(true)
	f.tick(100.0)
	assert_eq(crew.robots().size(), 0)
	assert_eq(f.status, "Paused.")
	f.set_paused(false)
	f.tick(1.0)
	f.tick(f.build_seconds())
	assert_eq(crew.robots().size(), 1)


func test_weights_clamp_and_persist_in_flags() -> void:
	var crew: SphereCrew = _crew()
	var f: BotFabricator = _fab(crew, [{"cell": 100}])
	f.set_weight("drip", 99)
	assert_eq(f.weight("drip"), int(BotFabricator.cfg()["max_weight"]))
	f.set_weight("drip", -3)
	assert_eq(f.weight("drip"), 0)
	var st: Variant = JSON.parse_string(JSON.stringify(GameState.flags["fabricator"]["test_planet"]))
	assert_true(st is Dictionary and (st as Dictionary).has("mix"), "plain JSON state (saved with the flags)")


func test_unlock_from_the_third_planet() -> void:
	GameState.flags.erase("fabricator_unlocked")
	assert_eq(Homeward.planet_index(str(BotFabricator.cfg()["unlock_planet"])), 2, "Tidewell is the 3rd planet")
	var w := Node.new()
	add_child_autofree(w)
	if not DevHooks.has("fabricator"):
		assert_false(BotFabricator.unlocked(w), "not on Verdance")
		assert_false(HubBuilds.listed(w, "bot_fabricator"), "no spoilers at the workbench")
	GameState.flags["fabricator_unlocked"] = true
	assert_true(BotFabricator.unlocked(w))
	var e: Dictionary = HubBuilds.entry(w, "bot_fabricator")
	assert_eq(str(e["name"]), "Bot Fabricator")
	assert_gt(float((e["cost"] as Dictionary).get("parts", 0)), 0.0)


func test_near_budget_keeps_hundreds_cheap() -> void:
	var crew: SphereCrew = _crew()
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = crew.surface.ground(_g5.centers[100])
	crew.focus = lumi
	crew.max_near = 20
	var ring: PackedInt32Array = _g5.cells_around(100, 3)
	for i: int in 120:
		crew.spawn("scoopie", 0, ring[i % ring.size()])
	crew.tick(0.3)
	assert_eq(crew.robots().size(), 120)
	assert_lte(crew.near_count(), 20, "only the budget is real")
	var real: int = 0
	for u: Dictionary in crew.robots():
		real += 1 if u["bot"] != null else 0
	assert_eq(real, crew.near_count())


func _verdance_fab() -> BotFabricator:
	var f := _fab(_crew(), [{"cell": 100}])
	f.planet_id = "verdance"
	GameState.flags.erase("fabricator")
	BotFabricator.state(f.planet_id)["built"] = true
	f.set_paused(true)
	f.set_protected_funds(true)
	return f


func test_panel_keeps_the_mix_and_spending_controls_in_a_narrow_pane() -> void:
	var f := _verdance_fab()
	_give(1e7, 1e6)
	var p := FabricatorPanel.new()
	p.fab = f
	p.size.x = 300
	add_child_autofree(p)
	await wait_process_frames(4)
	assert_lte(p.get_combined_minimum_size().x, 300.0)
	assert_eq(p._steps.size(), f.only_types.size() * 2)
	for b: Button in p._steps:
		assert_lte(b.get_global_rect().end.x, p.get_global_rect().end.x)
		assert_gte(b.size.x, 44.0)
	assert_string_contains(p._status.text, "Robots 0 / 6")
	assert_eq(p._funds.accessibility_name, Currencies.cost_text(f.reserve(), 1.0, true))
	assert_eq(p._funds.get_child(0).currency, "cubes")
	assert_eq(p._funds.get_child(3).currency, "parts")
	assert_false(p._clock.visible)
	assert_false(p._progress.visible)
	assert_true(p._reserve.button_pressed)
	assert_eq(p._pause.text, "Start building")
	var old_weight := f.weight("scoopie")
	p._steps[1].pressed.emit()
	assert_eq(f.weight("scoopie"), old_weight + 1)
	assert_eq(p._counts.scoopie.text, str(old_weight + 1))
	assert_true(f.paused(), "changing the mix does not start the line")
	assert_eq(GameState.get_currency("cubes").to_float(), 1e7)
	p._pause.pressed.emit()
	assert_false(f.paused())
	assert_eq(p._pause.text, "Pause")
	f.tick(f.build_seconds() * 0.5)
	p._pause.pressed.emit()
	assert_true(f.paused())
	assert_eq(p._pause.text, "Resume")
	assert_true(p._clock.visible)
	assert_eq(p._clock.text, "1:00")
	assert_true(p._progress.visible)
	assert_eq(p._progress.value, 0.5)
	assert_true(f.upgrade())
	f.tick(100.0)
	p.refresh()
	assert_eq(p._clock.text, "0:45", "the new arm shortens the time remaining while paused")
	assert_eq(p._progress.value, 0.5)
	p._pause.pressed.emit()
	assert_string_contains(p._status.text, "50%")
	f.tick(44.9)
	p.refresh()
	assert_eq(p._clock.text, "0:01", "a paid order never promises zero seconds while unfinished")
	f.tick(0.2)
	p.refresh()
	assert_false(p._clock.visible)
	assert_false(p._progress.visible)


func test_roster_changes_keep_focus_on_the_same_model_and_rewire_the_pad() -> void:
	var f := _verdance_fab()
	var row := Button.new()
	add_child_autofree(row)
	var panel := FabricatorPanel.new()
	panel.fab = f
	add_child_autofree(panel)
	panel.focus_controls(row)
	var haul_plus := panel._steps[3]
	haul_plus.grab_focus()
	# Change the live list in place, including a model above the selection.
	f.only_types.insert(1, "skimmer")
	panel.refresh()
	assert_eq(panel._steps.size(), 6)
	assert_eq(get_viewport().gui_get_focus_owner(), haul_plus)
	assert_eq(panel._steps[5], haul_plus)
	assert_eq(haul_plus.get_node(haul_plus.focus_neighbor_top), panel._steps[3])
	panel._steps[3].pressed.emit()
	assert_eq(f.weight("skimmer"), 1)
	assert_eq(panel._counts.skimmer.text, "1")
	f.only_types.erase("haulbug")
	panel.refresh()
	assert_eq(get_viewport().gui_get_focus_owner(), panel._pause)
	assert_false(panel._counts.has("haulbug"))
	assert_eq(panel._steps.size(), 4)
	assert_eq(panel._reserve.get_node(panel._reserve.focus_neighbor_top), panel._steps[2])
	await get_tree().process_frame  # Removed mix rows use queue_free().


func test_line_shows_the_real_shortfall_without_spending_or_advancing() -> void:
	var f := _fab(_crew(), [{"cell": 100}])
	f.set_mix({})
	assert_eq(f.display_status().tag, "IDLE")
	assert_string_contains(f.status_line(), "Set a mix")
	f.enqueue("haulbug")
	var price := BotFabricator.robot_cost("haulbug")
	_give(price.cubes - 3.0, price.parts - 1.0)
	assert_string_contains(f.status_line(), "Haul Bug")
	assert_string_contains(f.status_line(), Currencies.amount_text("cubes", 3.0))
	assert_string_contains(f.status_line(), Currencies.amount_text("parts", 1.0))
	_give(price.cubes, price.parts - 1.0)
	assert_eq(f.display_status().tag, "IDLE")
	assert_false(f.status_line().contains(Currencies.amount_text("cubes", 3.0)))
	assert_eq(f.queue(), ["haulbug"])
	assert_eq(GameState.get_currency("cubes").to_float(), price.cubes)
	_give(price.cubes, price.parts)
	assert_eq(f.display_status().tag, "ACTIVE")
	f.tick(0.5 * BotFabricator.cfg()["build_s"])
	assert_string_contains(f.status_line(), "50%")
	f.set_paused(true)
	assert_eq(f.display_status().tag, "PAUSED")
	assert_string_contains(f.status_line(), "Paused.")
	assert_string_contains(f.status_line(), "Haul Bug")
	assert_string_contains(f.status_line(), "50%", "a paid order remains visible during a pause")
	f.set_paused(false)
	assert_string_contains(f.status_line(), "50%", "the empty mix does not cancel a paid order")
	f.cap = 1
	f.tick(BotFabricator.cfg()["build_s"])
	assert_eq(f.display_status().tag, "FULL")
	assert_string_contains(f.status_line(), "No room")
	assert_eq(f.built_count(), 1)
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)


func _tap(event: InputEvent) -> void:
	for down: bool in [true, false]:
		var edge := event.duplicate() as InputEvent
		edge.set("pressed", down)
		get_viewport().push_input(edge, true)
		await wait_process_frames(2)


func _pad(button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	await _tap(ev)


func test_bay_confirm_enters_controls_and_back_returns_to_the_same_row() -> void:
	var mode := Input.mouse_mode
	var pad := Settings.last_input_pad
	var pointer := UIFeel.pointer_mode()
	GameState.flags["bench_tier"] = 4
	Research.grant("salvage_logic")
	Research.unlock_story("haul_rig")
	var f := _verdance_fab()
	f.set_mix({"scoopie": 2, "haulbug": 1})
	f.name = "BotFabricator"
	var price := BotFabricator.robot_cost("scoopie", f.planet_id)
	_give(price.cubes, price.parts)
	var bench := UpgradesScreen.new()
	bench.solo = "bots"
	bench.fleet = autofree(Fleet.new())
	bench.fleet.world = self
	add_child_autofree(bench)
	bench.open_screen()
	var menu := bench._panel as ListDetail
	menu.set_category("fabricator")
	await wait_process_frames(4)
	# The status and next-order labels must follow input without polling.
	menu.set_process(false)
	var row := menu.first_button()
	var p := menu._d_custom as FabricatorPanel
	assert_eq(get_viewport().gui_get_focus_owner(), row)
	assert_eq(menu._find("fabricator").tag, "PAUSED")
	assert_string_contains(menu._counter.text, "ROBOTS BUILT")
	assert_string_contains(menu._counter.text, "SCOOPIE")
	var type_id := f.only_types[0]
	var weight := f.weight(type_id)
	await _pad(JOY_BUTTON_A)
	assert_eq(get_viewport().gui_get_focus_owner(), p._pause)
	assert_true(f.paused(), "entering the panel does not also start spending")
	await _pad(JOY_BUTTON_A)
	assert_false(f.paused())
	assert_eq(menu._find("fabricator").tag, "SAVING", "the reserve holds the order")
	assert_string_contains(p._help.text, "resumes automatically")
	assert_eq(p._reserve.accessibility_name, "Keep in reserve")
	await _pad(JOY_BUTTON_DPAD_UP)
	assert_eq(get_viewport().gui_get_focus_owner(), p._reserve)
	await _pad(JOY_BUTTON_A)
	assert_false(f.protected_funds())
	assert_eq(p._reserve.text, "Off")
	assert_false(p._help.text.contains("resumes automatically"))
	assert_eq(menu._find("fabricator").tag, "ACTIVE")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(get_viewport().gui_get_focus_owner(), p._pause)
	f.tick(f.build_seconds() * 0.5)
	await _pad(JOY_BUTTON_A)
	assert_true(f.paused())
	assert_eq(p._pause.text, "Resume")
	assert_eq(menu._find("fabricator").tag, "PAUSED")
	assert_string_contains(menu._counter.text, "HAUL BUG")
	await _pad(JOY_BUTTON_A)
	assert_false(f.paused())
	assert_eq(menu._find("fabricator").tag, "ACTIVE")
	assert_string_contains(p._status.text, "50%")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(get_viewport().gui_get_focus_owner(), p._steps[0])
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	assert_eq(get_viewport().gui_get_focus_owner(), p._steps[1])
	await _pad(JOY_BUTTON_A)
	assert_eq(f.weight(type_id), weight + 1)
	assert_string_contains(menu._counter.text, "SCOOPIE")
	await _pad(JOY_BUTTON_B)
	assert_true(bench.is_open)
	assert_eq(get_viewport().gui_get_focus_owner(), row)
	menu._did_ms = Time.get_ticks_msec()
	menu._do("fabricator")
	assert_eq(get_viewport().gui_get_focus_owner(), row, "ignore an immediate repeat")
	menu._did_ms -= ListDetail.REACT_MS + 1
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	await _tap(key)
	assert_eq(get_viewport().gui_get_focus_owner(), p._pause)
	await _tap(key)
	assert_true(f.paused())
	assert_eq(menu._find("fabricator").tag, "PAUSED")
	assert_eq(get_viewport().gui_get_focus_owner(), p._pause)
	key.keycode = KEY_ESCAPE
	await _tap(key)
	assert_true(bench.is_open)
	assert_eq(get_viewport().gui_get_focus_owner(), row)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	var upgrade := menu._find("fabricator_upgrade")
	assert_eq(get_viewport().gui_get_focus_owner(), menu._rows.fabricator_upgrade)
	assert_eq(upgrade.state, "short")
	assert_eq(upgrade.price, f.upgrade_cost())
	assert_eq(menu._d_req.text, ListDetail.need_text(upgrade.price))
	assert_true(menu._d_btn.disabled)
	assert_string_contains(upgrade.table[0][1], "%ds" % roundi(f.build_seconds()))
	assert_string_contains(upgrade.table[1][1], "%ds" % roundi(f.build_seconds(2)))
	_give(1e7, 1e6)
	menu.refresh()
	assert_false(menu._d_btn.disabled)
	await _pad(JOY_BUTTON_A)
	assert_eq(f.level(), 2)
	assert_true(f.paused(), "buying an arm leaves the line paused")
	assert_eq(get_viewport().gui_get_focus_owner(), menu._rows.fabricator_upgrade)
	menu._did_ms = Time.get_ticks_msec()
	menu._do("fabricator_upgrade")
	assert_eq(f.level(), 2, "double press buys one upgrade")
	menu._did_ms -= ListDetail.REACT_MS + 1
	await _pad(JOY_BUTTON_A)
	assert_eq(f.level(), f.max_level())
	assert_eq(menu._find("fabricator_upgrade").state, "done")
	assert_false(menu._d_btn.visible)
	await _pad(JOY_BUTTON_DPAD_UP)
	assert_eq(get_viewport().gui_get_focus_owner(), row)
	assert_string_contains(menu._d_eyebrow.text, Economy.tier_name(f.level() - 1))
	assert_false((menu._d_custom as FabricatorPanel)._reserve.button_pressed)
	await _pad(JOY_BUTTON_B)
	assert_false(bench.is_open)
	Input.mouse_mode = mode
	Settings.last_input_pad = pad
	if UIFeel.get_feel():
		UIFeel.get_feel().pointer = pointer


func test_queue_comes_before_the_mix_and_api() -> void:
	var crew: SphereCrew = _crew()
	var f: BotFabricator = _fab(crew, [{"cell": 100}])
	_give(1e7, 1e6)
	f.set_mix({"scoopie": 1})
	f.enqueue("haulbug")
	f.enqueue("haulbug")
	assert_eq(f.upcoming(4), ["haulbug", "haulbug", "scoopie", "scoopie"] as Array[String])
	var bs: float = float(BotFabricator.cfg()["build_s"])
	for i: int in 3:
		f.tick(0.01)
		f.tick(bs)
	assert_eq(f.built_count(), 3)
	assert_eq(int((BotFabricator.state("test_planet")["made"] as Dictionary).get("haulbug", 0)), 2)
	assert_true(f.queue().is_empty())
	assert_eq(f.cap_now(), 6)
	assert_eq(f.mix(), {"scoopie": 1})


func test_build_next_checks_the_local_table_roster_and_current_work() -> void:
	var f := _verdance_fab()
	var st := BotFabricator.state(f.planet_id)
	st.built = false
	assert_true(f.priority_options().is_empty())
	assert_false(f.prioritize("haulbug"))
	st.built = true
	f.planet_id = "test_planet"  # no planet data, so the older campaign line
	BotFabricator.state(f.planet_id).built = true
	assert_true(f.priority_options().is_empty())
	assert_false(f.prioritize("haulbug"))
	f.planet_id = "ochre"  # [planet-features] Verdance's orders on every planet
	BotFabricator.state(f.planet_id).built = true
	assert_eq(f.priority_options(), ["scoopie", "haulbug"])
	f.planet_id = "verdance"
	var jobs := ["haulbug", "skimmer"]
	f.work_fn = func(id: String) -> bool: return jobs.has(id)
	assert_eq(f.priority_options(), ["haulbug"])
	assert_false(f.prioritize("skimmer"), "work alone cannot unlock a model")
	jobs.erase("haulbug")
	assert_false(f.prioritize("haulbug"), "another worker took the job after the preview")
	assert_true(f.priority_options().is_empty())
	assert_true(f.queue().is_empty())
	jobs.append("scoopie")
	f.tick(2.1)
	assert_eq(f.priority_options(), ["scoopie"], "the survey refreshes while paused")
	assert_true(f.prioritize("scoopie"))
	f.cap = 0
	assert_true(f.cancel_priority(), "a lost slot must not trap an unpaid order")
	assert_true(f.queue().is_empty())


func test_build_next_waits_for_savings_then_pays_once_before_returning_to_the_mix() -> void:
	var f := _verdance_fab()
	f.set_mix({"scoopie": 1})
	var keep := f.reserve()
	var driver := BotFabricator.robot_cost("haulbug", f.planet_id)
	var cleaner := BotFabricator.robot_cost("scoopie", f.planet_id)
	_give(keep.cubes + driver.cubes, keep.parts + driver.parts - 1)
	watch_signals(EventBus)
	assert_true(f.prioritize("haulbug"), "a zero-weight model can be requested once")
	assert_true(f.priority_options().is_empty())
	assert_false(f.prioritize("scoopie"))
	assert_eq(f.upcoming(2), ["haulbug", "scoopie"])
	f.tick(f.build_seconds())
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	assert_true(f.paused())
	assert_eq(f.queue(), ["haulbug"])
	f.set_paused(false)
	f.tick(f.build_seconds())
	assert_eq(f.display_status().tag, "SAVING")
	assert_eq(f.queue(), ["haulbug"], "the cheaper mix cannot skip the request")
	assert_signal_not_emitted(EventBus, "fabricator_order_paid")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), keep.cubes + driver.cubes, 0.001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), keep.parts + driver.parts - 1, 0.001)
	_give(keep.cubes + driver.cubes, keep.parts + driver.parts)
	f.tick(f.build_seconds() * 0.5)
	assert_signal_emitted_with_parameters(EventBus, "fabricator_order_paid", ["haulbug", driver])
	assert_true(f.queue().is_empty())
	assert_false(f.cancel_priority(), "an order already in assembly is paid")
	for id: String in keep:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(keep[id]), 0.001)
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	f.tick(f.build_seconds() * 0.5)
	assert_eq(f.fleet_size(), 1)
	assert_eq(BotFabricator.state(f.planet_id).made, {"haulbug": 1})
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1)
	assert_eq(f.mix().keys(), ["scoopie"])
	assert_eq(f.weight("scoopie"), 1)
	_give(keep.cubes + cleaner.cubes, keep.parts + cleaner.parts)
	f.tick(f.build_seconds())
	assert_eq(f.fleet_size(), 2)
	assert_eq(BotFabricator.state(f.planet_id).made, {"haulbug": 1, "scoopie": 1})
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 2)
	for id: String in keep:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(keep[id]), 0.001)


func test_build_next_cancel_drop_and_refund_cannot_claim_a_later_hire() -> void:
	var f := _verdance_fab()
	_give(1e7, 1e6)
	f.set_paused(false)
	f.set_mix({})
	var st := BotFabricator.state("verdance")
	var sites := [{"cell": 100}]
	var workers := _crew()
	f.count_fn = func() -> int: return workers.units.size()
	f.spawn_fn = func(kind: String, tier: int) -> bool:
		return BotFabricator.spawn_on_globe(workers, sites, kind, tier, f._record_delivery.bind(sites))
	for reason: String in ["cancel", "clear", "drop", "refund"]:
		assert_true(f.prioritize("haulbug"))
		match reason:
			"cancel":
				assert_true(f.cancel_priority())
			"clear":
				f.clear_queue()
			"drop":
				f.only_types = ["scoopie"]
				f.tick(1.0)
				f.only_types = ["scoopie", "haulbug"]
			"refund":
				f.tick(1.0)
				f.cap = f.fleet_size()
				assert_true(f.refund_full_order())
				f.cap = 6
		assert_true(f.queue().is_empty())
		f.enqueue("haulbug")
		f.tick(f.build_seconds())
		assert_eq(st.deliveries[0].type, "haulbug")
		assert_false(st.has("latest_request"), reason + " must not mark a legacy order as requested")
	assert_eq(f.fleet_size(), 4)


func test_build_next_counts_the_paid_slot_even_while_paused() -> void:
	var f := _verdance_fab()
	f.cap = 1
	_give(1e7, 1e6)
	f.set_paused(false)
	f.tick(f.build_seconds() * 0.5)
	f.set_paused(true)
	assert_eq(f.fleet_size(), 0)
	assert_true(f.priority_options().is_empty())
	assert_false(f.prioritize("haulbug"))
	f.cap = 2
	assert_true(f.prioritize("haulbug"))
	f.set_paused(false)
	f.tick(f.build_seconds() * 0.5)
	assert_eq(f.queue(), ["haulbug"], "finish the paid Scoopie first")
	f.tick(f.build_seconds())
	assert_eq(f.fleet_size(), 2)
	assert_true(f.priority_options().is_empty())
	assert_false(f.prioritize("scoopie"))


func test_cancel_priority_during_shuttle_only_removes_the_first_unpaid_order() -> void:
	var f := _verdance_fab()
	_give(1e7, 1e6)
	f.set_paused(false)
	f.tick(f.build_seconds() * 0.5)
	f.set_paused(true)
	assert_true(f.prioritize("haulbug"))
	f.enqueue("scoopie")  # Older saves can have more than one unpaid request.
	BotFabricator.state(f.planet_id).shuttle = true
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	var st := BotFabricator.state(f.planet_id)
	var paid: Dictionary = st.paid.duplicate()
	watch_signals(EventBus)
	assert_true(f.cancel_priority())
	assert_eq(f.queue(), ["scoopie"])
	assert_true(f.cancel_priority())
	assert_false(f.cancel_priority())
	assert_true(f.paused())
	assert_true(f.shuttle_on())
	assert_true(f.priority_options().is_empty())
	assert_false(f.prioritize("haulbug"), "a shuttle cannot start a new hiring queue")
	assert_eq(st.cur, "scoopie")
	assert_eq(st.t, 0.5)
	assert_eq(st.paid, paid)
	f.set_paused(false)
	f.tick(f.build_seconds() * 0.5)
	assert_eq(f.fleet_size(), 1)
	assert_signal_not_emitted(EventBus, "fabricator_order_paid")
	assert_signal_not_emitted(EventBus, "fabricator_order_refunded")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 1e7 - paid.cubes, 0.001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 1e6 - paid.parts, 0.001)


func test_fabricator_bots_wear_their_types_design() -> void:
	# Locker designs reach every robot of a type through SphereCrew.dress_hooks (no Fabricator option).
	var crew: SphereCrew = _crew()
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = crew.surface.ground(_g5.centers[100])
	crew.focus = lumi
	var seen: Array = []
	var hook: Callable = func(_b: Node3D, _v: Node3D, t: String, _tier: int) -> void: seen.append(t)
	SphereCrew.dress_hooks.append(hook)
	var f: BotFabricator = _fab(crew, [{"cell": 100}])
	_give(1e7, 1e6)
	f.tick(0.01)
	f.tick(float(BotFabricator.cfg()["build_s"]))
	SphereCrew.dress_hooks.erase(hook)
	assert_eq(crew.robots().size(), 1)
	assert_eq(seen, ["scoopie"], "the new near robot was dressed as its type")


func test_near_bales_are_real_cubes_and_lumi_can_take_them() -> void:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	var crew := SphereCrew.new()
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))  # visuals on: a bale view
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g5.centers[100])
	crew.focus = lumi
	crew.bales.append({"id": 1, "cell": 100, "dir": _g5.centers[100], "value": 9.0, "units": 10.0, "claimed": ""})
	crew.bales.append({"id": 2, "cell": 3000, "dir": _g5.centers[3000], "value": 9.0, "units": 10.0, "claimed": ""})
	crew.bale_view.sync()
	assert_not_null(crew.bale_view.cube_of(1), "the near bale is a JunkCube")
	assert_null(crew.bale_view.cube_of(2), "the far one stays a record")
	var cube: JunkCube = crew.bale_view.cube_of(1)
	cube.carried = true  # Lumi picked it up
	crew.bale_view.sync()
	assert_eq(crew.bales.size(), 1, "Lumi's bale is no longer the crew's")
	assert_eq(int(crew.bales[0]["id"]), 2)


func test_arrival_kits_grow_planet_by_planet() -> void:
	# [orbC] data/homeward.json planets[k].arrival: later planets start further along.
	var prev_tier: int = 0
	var prev_bots: int = 0
	for k: int in range(1, Homeward.planets().size()):
		var a: Dictionary = Homeward.arrival_kit(k)
		assert_false(a.is_empty(), "planet %d has an arrival kit" % k)
		assert_gte(int(a.get("research_tier", 0)), prev_tier)
		assert_gte((a.get("robots", []) as Array).size(), prev_bots)
		prev_tier = int(a.get("research_tier", 0))
		prev_bots = (a.get("robots", []) as Array).size()
	assert_true(Homeward.arrival_kit(0).is_empty(), "Verdance starts from nothing")


func test_apply_arrival_grants_bots_tiers_and_money() -> void:
	var a: Dictionary = Homeward.arrival_kit(Homeward.planet_index("rime")).duplicate(true)
	a.erase("research_tier")  # research effects outlive the flags this test restores
	GameState.flags.erase("late_start_robots")
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	GameState.currencies["parts"] = BigNum.from_float(0.0)
	Homeward.apply_kit(a)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(a["cubes"]), 0.01)
	assert_almost_eq(GameState.get_currency("parts").to_float(), float(a["parts"]), 0.01)
	assert_eq((GameState.flags.get("late_start_robots", []) as Array).size(), (a["robots"] as Array).size())
	for t: String in a.get("robot_tier", {}):
		assert_gte(int(GameState.flags.get("tier_" + t, 0)), int(a["robot_tier"][t]))


func test_arrival_keeps_the_best_earned_levels_with_room_for_local_growth() -> void:
	CradleMode.profile = CradleMode.default_profile()
	assert_true(Homeward.arrival_upgrades(2).is_empty(), "old profiles without a fleet record still work")
	GameState.upgrades = {"bot_scoopie_scoop_rate": 9, "bot_haulbug_carry": 5, "bot_scoopie_capacity": 1,
		"bot_multibot_speed": 4, "auto_compactor": 1, "unknown": 5}
	Homeward.archive_crew_upgrades(CradleMode.current_world())
	# A level learned twice stays one level. A later planet can never
	# contribute to an earlier one, even after a detour back to Verdance.
	Homeward.make_planet_world(1)["crew_upgrades"] = {"bot_scoopie_capacity": 1}
	Homeward.make_planet_world(4)["crew_upgrades"] = {"bot_scoopie_speed": 6}
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	assert_true(Homeward.arrival_upgrades(0).is_empty())
	assert_true(Homeward.arrival_upgrades(-1).is_empty())
	for k: int in range(1, 5):
		var levels := Homeward.arrival_upgrades(k)
		assert_eq(levels, {"bot_scoopie_scoop_rate": k, "bot_haulbug_carry": k, "bot_scoopie_capacity": 1})
		assert_lt(int(levels["bot_haulbug_carry"]), Economy.upgrade_max("bot_haulbug_carry"))


func test_earned_fleet_upgrades_help_both_local_and_away_crews_once() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.upgrades = {"bot_scoopie_scoop_rate": 4, "bot_haulbug_carry": 3}
	Homeward.archive_crew_upgrades(CradleMode.current_world())
	Homeward.make_planet_world(2)  # Tidewell
	CradleMode.profile["current"] = 1
	GameState.upgrades = {}
	_give(0.0, 0.0)
	var kit := Homeward.apply_arrival(2)
	var learned := GameState.upgrades
	assert_eq(learned, {"bot_scoopie_scoop_rate": 2, "bot_haulbug_carry": 2})
	assert_string_contains(WorldBanner.crew_text(), "Scoopie +2")
	assert_string_contains(WorldBanner.crew_text(), "Haul Bug +2")
	assert_true(Homeward.apply_arrival(2).is_empty())
	assert_eq(GameState.flags["late_start_robots"], kit["robots"], "one starter crew")
	assert_eq(GameState.get_currency("cubes").to_float(), float(kit["cubes"]), "one starting balance")

	var crew := _crew()
	var sf := SphereFleet.new()
	sf.crew = crew
	add_child_autofree(sf)
	var scoop := sf.spawn_kit("scoopie", "Cleaner")
	var haul := sf.spawn_kit("haulbug", "Hauler")
	var shown := false
	for row: Dictionary in BenchBots.rows(sf, Callable()):
		if row["id"] == "bot_scoopie_scoop_rate":
			shown = ["Levels from earlier crews", "+2"] in row["table"]
	assert_true(shown, "the Bot Bay explains the starting level")
	var saved: Array = crew.to_dict()["robots"]
	var faster := CrewRate.unit_rate("scoopie", int(scoop["tier"]))
	var larger := Economy.robot_stat("haulbug", "carry", int(haul["tier"]))
	# Hold Mk tiers, research and fleet size fixed. Only the earned levels change.
	GameState.upgrades = {}
	var plain := CrewRate.unit_rate("scoopie", int(scoop["tier"]))
	assert_almost_eq(faster / plain, 1.3, 0.0001, "two pickup upgrades mean 30% more work on screen")
	assert_gt(larger, Economy.robot_stat("haulbug", "carry", int(haul["tier"])))
	var ordinary := RemoteProgress.compute(crew.to_dict()["robots"], 60.0)
	var away := RemoteProgress.compute(saved, 60.0)
	assert_almost_eq(float(away["units"]), float(ordinary["units"]) * 1.3, 0.0001, "the saved crew retains its speed")
	assert_gt(float(away["cubes"]), float(ordinary["cubes"]))
	assert_eq(float(RemoteProgress.compute(saved, 0.0)["units"]), 0.0, "no work while closed")


func test_sphere_fleet_builds_workbench_robots_into_the_crew() -> void:
	# [orbC] On the globe world.fleet is a SphereFleet: the Bots tab builds into the SphereCrew.
	var crew: SphereCrew = _crew()
	var sf := SphereFleet.new()
	sf.crew = crew
	add_child_autofree(sf)
	Research.grant("salvage_logic")
	_give(1e6, 1e5)
	assert_eq(sf.build_block_reason("scoopie"), "", "buildable like on a flat district")
	var c0: float = GameState.get_currency("cubes").to_float()
	var r: Robot = sf.build("scoopie", crew.surface.ground(_g5.centers[100]))
	assert_not_null(r, "the flat API's return value")
	assert_eq(crew.count("scoopie"), 1, "it joined the crew")
	assert_eq(sf.count("scoopie"), 1)
	assert_eq(sf.crew_size("clean"), 1)
	assert_lt(GameState.get_currency("cubes").to_float(), c0, "paid")
	assert_gt(sf.build_cost("scoopie").to_float(), Economy.robots["scoopie"]["cost"] * 1.0, "the next one costs more, as on the flat")
	assert_eq(sf.robot_total(), 1)
	await get_tree().process_frame
	assert_false(is_instance_valid(r), "the temporary workbench robot was freed")
	assert_eq(crew.count("scoopie"), 1, "the crew keeps the real robot")


## [away] The arrival kit's robots on a new planet are crew robots of the start hub at their Mk tier
## (the kit's robot_tier raises flags.tier_<type>), free, saved with the crew: never flat Robot
## nodes by the globe's centre (LateDirector._arrive_new_world).
func test_arrival_kit_robots_join_the_globe_crew_at_their_tier() -> void:
	var crew: SphereCrew = _crew()
	var sf := SphereFleet.new()
	sf.crew = crew
	add_child_autofree(sf)
	_give(0.0, 0.0)
	Homeward.apply_kit({"robots": [], "robot_tier": {"scoopie": 1}})
	var a: Dictionary = sf.spawn_kit("scoopie", "Heir-1")
	var b: Dictionary = sf.spawn_kit("haulbug", "Heir-2")
	assert_eq(crew.robots().size(), 2, "both joined the crew")
	assert_eq(int(a["tier"]), 1, "the kit's Mk tier")
	assert_eq(int(b["tier"]), int(GameState.flags.get("tier_haulbug", 0)))
	assert_eq(int(a["hub"]), crew.hub_cell, "the start hub's robots")
	assert_eq(str(a["name"]), "Heir-1")
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0, "a kit costs nothing")
	assert_eq(sf.get_children().filter(func(n: Node) -> bool: return n is Robot).size(), 0, "no flat Robot node")
	assert_eq((crew.to_dict()["robots"] as Array).size(), 2, "saved with the crew")
	assert_true(sf.spawn_kit("no_such_robot", "X").is_empty())

func test_arm_preview_prices_the_current_order_and_warns_about_manual_spending() -> void:
	var f := _verdance_fab()
	var arm := f.upgrade_cost()
	var floor_ := f.reserve()
	_give(1e7, 1e6)
	f.set_paused(false)
	f.tick(60.0)
	f.set_paused(true)
	_give(arm.cubes + floor_.cubes - 1, arm.parts + floor_.parts - 2)
	var row := BenchBots._fabricator_upgrade(f)
	var warning := str(row.get("spend_warning", ""))
	assert_eq(row.state, "ready", "a voluntary spend remains available")
	assert_eq(row.price, arm)
	assert_string_contains(row.desc, "Scoopie")
	assert_string_contains(row.desc, "1:00 → 0:45")
	assert_string_contains(warning, Currencies.amount_text("cubes", 1))
	assert_string_contains(warning, Currencies.amount_text("parts", 2))
	assert_string_contains(ListDetail.tag_tip(row), warning)
	f.set_protected_funds(false)
	assert_false(BenchBots._fabricator_upgrade(f).has("spend_warning"))
	f.set_protected_funds(true)
	_give(arm.cubes + floor_.cubes, arm.parts + floor_.parts)
	assert_false(BenchBots._fabricator_upgrade(f).has("spend_warning"), "exact savings")
	GameState.flags.rocket_piece_fuel = true
	Homeward.state().drive = 4
	assert_true(BenchBots._fabricator_upgrade(f).has("spend_warning"), "the drive raises the target")
	_give(1e7, 1e6)
	assert_true(row.act.call())
	assert_false(row.act.call(), "a second click cannot buy the next arm at its higher price")
	assert_eq(f.level(), 2)
	assert_true(f.paused())
	assert_string_contains(BenchBots._fabricator_upgrade(f).desc, "0:45 → 0:30")


func test_verdance_arms_keep_the_paid_progress_and_upgrade_only_when_funded() -> void:
	var f := _verdance_fab()
	assert_eq(f.weight("scoopie"), 2)
	assert_eq(f.weight("haulbug"), 1)
	assert_eq(f.build_seconds(), 120.0)
	assert_eq(f.max_level(), 3)
	assert_eq(f.upcoming(3), ["scoopie", "haulbug", "scoopie"])
	var floor_ := f.reserve()
	var price := BotFabricator.robot_cost("scoopie", f.planet_id)
	_give(floor_.cubes + price.cubes - 1, floor_.parts + price.parts)
	f.set_paused(false)
	f.tick(2.0)
	assert_eq(f.display_status().tag, "SAVING")
	assert_string_contains(f.status_line(), Currencies.amount_text("cubes", 1))
	assert_eq(f.built_count(), 0)
	_give(floor_.cubes + price.cubes, floor_.parts + price.parts)
	f.tick(60.0)
	assert_eq(f.upcoming(1), ["haulbug"], "count the paid Scoopie in the next order preview")
	assert_string_contains(f.status_line(), "50%")
	for k: String in price:
		assert_almost_eq(GameState.get_currency(k).to_float(), float(floor_[k]), 0.001)
	var arm := f.upgrade_cost()
	_give(arm.cubes, arm.parts - 1)
	assert_false(f.upgrade())
	assert_eq(f.level(), 1)
	assert_eq(GameState.get_currency("cubes").to_float(), arm.cubes)
	_give(arm.cubes, arm.parts)
	f.set_paused(true)
	assert_true(f.upgrade())
	f.tick(99.0)
	assert_eq(f.built_count(), 0)
	GameState.flags["fabricator"] = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	assert_true(f.paused())
	assert_eq(f.level(), 2)
	assert_eq(f.build_seconds(), 90.0)
	assert_true(f.protected_funds())
	f.set_paused(false)
	assert_string_contains(f.status_line(), "50%")
	f.tick(45.0)
	assert_eq(f.built_count(), 1)
	f.tick(120.0)
	assert_eq(f.built_count(), 1)
	arm = f.upgrade_cost()
	_give(arm.cubes, arm.parts)
	assert_true(f.upgrade())
	assert_eq(f.build_seconds(), 60.0)
	assert_false(f.upgrade())
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)


func test_verdance_full_line_stops_speed_purchases_but_not_local_hires() -> void:
	var fleet := SphereFleet.new()
	fleet.crew = _crew()
	add_child_autofree(fleet)
	Research.grant("salvage_logic")
	var f := _fab(fleet.crew, [{"cell": 100}])
	f.planet_id = "verdance"
	f.cap = BotFabricator.cap_for_cells(GlobeSpec.cells_for(int(GlobeSpec.of(f.planet_id).frequency)))
	assert_eq(f.cap_now(), 98)
	GameState.flags.erase("fabricator")
	BotFabricator.state(f.planet_id)["built"] = true
	f.set_mix({"haulbug": 1})
	_give(1e7, 1e6)
	for i: int in 97:
		fleet.crew.spawn("haulbug", 0, 100)
	f.tick(f.build_seconds() * 0.5)
	assert_true(f.upgrade(), "the last paid worker can still benefit from a faster arm")
	assert_eq(f.cap_now(), 98)
	var offer := BenchBots._fabricator_upgrade(f)
	assert_eq(offer.state, "ready")
	f.tick(f.build_seconds() * 0.5)
	assert_eq(f.built_count(), 1)
	for count: int in [98, 99]:
		if count == 99:
			f.set_paused(true)
			# [X006] The planet cap holds at the bench too; only a paid Bay order goes one over.
			assert_null(fleet.build("scoopie", Vector3.ZERO), "no new hire past the planet cap")
			assert_eq(fleet.build_block_reason("scoopie"), tr("No room for more robots."))
			fleet.crew.spawn("scoopie", 0, 100)  # stands in for that one paid Bay robot
		assert_eq(f.fleet_size(), count)
		var cubes := GameState.get_currency("cubes").to_float()
		var parts := GameState.get_currency("parts").to_float()
		assert_false(offer.act.call(), "a stale Bay button cannot charge for a useless arm")
		assert_eq(f.level(), 2)
		assert_eq(GameState.get_currency("cubes").to_float(), cubes)
		assert_eq(GameState.get_currency("parts").to_float(), parts)
		var row := BenchBots._fabricator_upgrade(f)
		assert_eq(row.state, "busy")
		assert_eq(row.tag, tr("Full").to_upper())
		assert_string_contains(ListDetail.block_reason(row), tr("No room for more robots."))
		assert_eq(row.table[1], [tr("Robots"), "98 / 98" if count == 98 else "99 (%s)" % tr("Full")])
		assert_eq(row.action, "")
		assert_true(row.price.is_empty())
	await get_tree().process_frame  # the Bay queues its temporary preview for deletion


## A full planet used to refuse the one robot a new base needs before it can be woken, and only a
## woken base can be sent a robot: that base stayed asleep for good.
func test_full_planet_still_lets_a_new_base_hire_its_first_robot() -> void:
	const FAR := 1500
	var fleet := SphereFleet.new()
	fleet.crew = _crew()
	add_child_autofree(fleet)
	Research.grant("salvage_logic")
	fleet.crew.hubs = PackedInt32Array([100, FAR])
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	fleet.crew.focus = lumi
	_give(1e7, 1e6)
	for i: int in fleet.planet_cap():
		fleet.crew.spawn("haulbug", 0, 100)
	lumi.global_position = fleet.crew.surface.center_fn.call(100) * _g5.radius_m
	assert_eq(fleet.build_block_reason("scoopie"), tr("No room for more robots."), "the home base keeps the limit")
	lumi.global_position = fleet.crew.surface.center_fn.call(FAR) * _g5.radius_m
	assert_eq(fleet.here_hub(), FAR)
	assert_eq(fleet.build_block_reason("scoopie"), "", "the first robot here")
	var plan: Variant = GameState.orbit.get("hub_plan")
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = {"1": {"type": "scoopie", "left": 60.0}}
	assert_eq(fleet.build_block_reason("scoopie"), tr("No room for more robots."), "its first is already on order")
	GameState.flags.erase("bay_orders_" + PlanetSteps.planet())
	var first := fleet.crew.spawn("scoopie", 0, FAR, FAR)
	assert_eq(fleet.build_block_reason("scoopie"), tr("No room for more robots."), "only the first")
	GameState.orbit["hub_plan"] = {"1": {"woken": true}}
	fleet.crew.transfer(first, 100)
	assert_true(fleet.crew.hub_robots(FAR).is_empty())
	assert_eq(fleet.build_block_reason("scoopie"), tr("No room for more robots."), "an emptied base is not a new one")
	if plan == null:
		GameState.orbit.erase("hub_plan")
	else:
		GameState.orbit["hub_plan"] = plan


## Many bases of Ochre, Tidewell and Anvil ask for two robots before they can be woken, one of them for
## a Dredger. On a full planet only the first robot had a place, so the base stayed asleep for good.
func test_full_planet_still_hires_every_robot_a_new_base_asks_for() -> void:
	var fleet := SphereFleet.new()
	fleet.crew = _crew()
	add_child_autofree(fleet)
	Research.grant("salvage_logic")
	Research.grant(Research.robot_requirement("dredger"))
	_give(1e7, 1e6)
	var plan: Variant = GameState.orbit.get("hub_plan")
	var old := PlanetCfg.current
	GameState.orbit.erase("hub_plan")
	fleet.crew.hubs = PackedInt32Array(range(100, 4100, 200))
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	fleet.crew.focus = lumi
	var full := tr("No room for more robots.")
	var several := 0
	for pid: String in ["ochre", "tidewell", "rime", "anvil"]:
		PlanetCfg.current = pid
		fleet.crew.from_dict({})
		while fleet.robot_total() < fleet.planet_cap():
			fleet.crew.spawn("haulbug", 0, 100, 100)
		for entry: Dictionary in HubPlan.entries(pid):
			var site: int = int(entry["site"])
			for step: Dictionary in HubPlan.chain(pid, site):
				if step["do"] != "robot":
					continue
				var hub: int = fleet.crew.hubs[site]
				var where := "%s, base %d" % [pid, site]
				lumi.global_position = fleet.crew.surface.center_fn.call(hub) * _g5.radius_m
				var own := str(step.get("kind", "scoopie"))
				if own != "scoopie":  # another robot came first: the one it asks for still has a place
					fleet.crew.spawn("scoopie", 0, hub, hub)
					assert_eq(fleet.build_block_reason("scoopie"), full, where + ": not what it asks for")
				for k: int in int(step["count"]):
					assert_eq(fleet.build_block_reason(own), "", "%s: robot %d of %d" % [where, k + 1, int(step["count"])])
					if k == int(step["count"]) - 1:
						GameState.flags["bay_orders_" + pid] = {str(site): {"type": own, "left": 60.0}}
						assert_eq(fleet.build_block_reason(own), full, where + ": the last one is on order")
						GameState.flags.erase("bay_orders_" + pid)
					fleet.crew.spawn(own, 0, hub, hub)
				assert_eq(fleet.build_block_reason(own), full, where + ": it has what it asks for")
				several += int(int(step["count"]) > 1)
	assert_gt(several, 0, "some bases ask for two")
	PlanetCfg.current = old
	if plan != null:
		GameState.orbit["hub_plan"] = plan


## The Fabricator can fill a planet before its card asks for the planet's own robot ("Run 8 Sand
## Sifters"): with no room for the last of them the card stood on that step for good.
func test_full_planet_still_builds_the_robot_the_card_asks_for() -> void:
	var fleet := SphereFleet.new()
	fleet.crew = _crew()
	add_child_autofree(fleet)
	var world := CardWorld.new()
	add_child_autofree(world)
	fleet.world = world
	_give(1e7, 1e6)
	Research.grant("salvage_logic")
	var old := PlanetCfg.current
	for own: Array in [["ochre", "sand_sifter"], ["rime", "frost_plow"]]:
		PlanetCfg.current = own[0]
		world.objectives.step = {}
		while fleet.robot_total() < fleet.planet_cap():
			fleet.crew.spawn("haulbug", 0, 100)
		assert_true(fleet.robot_total() >= fleet.planet_cap(), own[0])
		assert_eq(fleet.build_block_reason(own[1]), tr("No room for more robots."), "the card asks for nothing")
		world.objectives.step = {"type": "robot", "key": own[1], "target": 1}
		assert_eq(fleet.build_block_reason(own[1]), "", own[1])
		assert_eq(fleet.build_block_reason("scoopie"), tr("No room for more robots."), "only the robot it asks for")
		fleet.crew.spawn(own[1], 0, 100)
		assert_eq(fleet.build_block_reason(own[1]), tr("No room for more robots."), "enough of them now")
	PlanetCfg.current = old


func test_verdance_manual_last_hire_refunds_only_the_paid_order_once() -> void:
	GameState.flags.erase("fabricator")
	var crew := _crew()
	var f := _fab(crew, [{"cell": 100}])
	f.planet_id = "verdance"
	BotFabricator.state(f.planet_id)["built"] = true
	f.set_protected_funds(true)
	f.cap = 1
	f.set_mix({})
	f.enqueue("haulbug")
	var price := BotFabricator.robot_cost("haulbug", f.planet_id)
	var keep := f.reserve()
	var earned := GameState.production_earnings()
	_give(keep.cubes + price.cubes, keep.parts + price.parts)
	f.tick(60.0)
	for id: String in price:
		assert_eq(GameState.get_currency(id).to_float(), float(keep[id]))
	f.set_paused(true)
	crew.spawn("scoopie", 0, 100)
	GameState.flags["fabricator"] = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	f.tick(0.01)
	assert_true(f.paused())
	assert_eq(BotFabricator.state(f.planet_id).cur, "", "a stranded save is settled without resuming")
	f.set_paused(false)
	assert_eq(f.display_status().tag, "FULL")
	assert_eq(BotFabricator.state(f.planet_id).cur, "")
	assert_false(BotFabricator.state(f.planet_id).has("paid"))
	GameState.flags["fabricator"] = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	f.tick(120.0)
	f.cap = 2
	f.tick(120.0)
	assert_eq(f.fleet_size(), 1)
	assert_eq(f.built_count(), 0)
	assert_eq(GameState.production_earnings(), earned)
	for id: String in price:
		assert_eq(GameState.get_currency(id).to_float(), float(keep[id] + price[id]))


func test_manual_hire_settles_a_paused_order_before_the_bay_closes() -> void:
	GameState.flags.erase("fabricator")
	Research.grant("salvage_logic")
	var fleet := SphereFleet.new()
	fleet.crew = _crew()
	add_child_autofree(fleet)
	var yard := Node.new()
	add_child_autofree(yard)
	fleet.world = yard
	var f := _fab(fleet.crew, [{"cell": 100}])
	f.name = "BotFabricator"
	f.reparent(yard)
	f.planet_id = "verdance"
	f.cap = 1
	BotFabricator.state(f.planet_id).built = true
	f.set_mix({"haulbug": 1})
	f.enqueue("haulbug")
	f.enqueue("scoopie")
	_give(5000, 1000)
	var hire := fleet.build_cost("scoopie").to_float()
	var parts := fleet.build_parts("scoopie").to_float()
	var earned := GameState.production_earnings()
	f.tick(1.0)
	f.set_paused(true)
	var order := BotFabricator.state(f.planet_id)
	assert_eq(order.cur, "haulbug")
	assert_false(f.refund_full_order(), "a slot still exists")
	watch_signals(EventBus)
	assert_not_null(fleet.build("scoopie", Vector3.ZERO))
	assert_eq(order.cur, "", "the hire settles the order even while paused")
	assert_false(order.has("paid"))
	assert_eq(f.queue(), ["scoopie"])
	assert_true(f.paused())
	assert_eq(f.built_count(), 0)
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	f.tick(1.0)
	f.set_paused(false)
	f.tick(1.0)
	assert_signal_emit_count(EventBus, "fabricator_order_refunded", 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 5000.0 - hire, 1e-8)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 1000.0 - parts, 1e-8)
	assert_eq(GameState.production_earnings(), earned)
	await get_tree().process_frame


func test_legacy_verdance_order_returns_the_old_price_even_after_enabling_the_reserve() -> void:
	var f := _verdance_fab()
	var old := BotFabricator.state(f.planet_id)
	old.erase("protected")
	old.cur = "scoopie"
	old.t = 0.5
	var paid := BotFabricator.robot_cost("scoopie")
	_give(0, 0)
	f.set_protected_funds(true)
	f.set_paused(false)
	f.cap = 0
	f.tick(60.0)
	for id: String in paid:
		assert_eq(GameState.get_currency(id).to_float(), float(paid[id]))


func test_other_planets_hold_the_paid_order_until_a_slot_opens() -> void:
	var f := _fab(_crew(), [{"cell": 100}])
	var price := BotFabricator.robot_cost("scoopie", f.planet_id)
	_give(price.cubes, price.parts)
	f.tick(0.5 * f.build_seconds())
	f.cap = 0
	f.tick(0.5 * f.build_seconds())
	assert_eq(f.display_status().tag, "FULL")
	for id: String in price:
		assert_eq(GameState.get_currency(id).to_float(), 0.0)
	f.cap = 1
	f.tick(0.1)
	assert_eq(f.built_count(), 1)


func test_held_delivery_survives_failed_dispatch_and_reload() -> void:
	var f := _verdance_fab()
	f.set_mix({})
	f.enqueue("haulbug")
	f.enqueue("scoopie")
	f.set_paused(false)
	f.set_protected_funds(false)
	var bill := BotFabricator.robot_cost("haulbug", f.planet_id)
	_give(bill.cubes, bill.parts)
	f.tick(60.0)
	var spawn := f.spawn_fn
	f.spawn_fn = func(_id: String, _tier: int) -> bool: return false
	f.tick(60.0)
	f.tick(1.0)
	assert_eq(f.built_count(), 0)
	for id: String in bill:
		assert_eq(GameState.get_currency(id).to_float(), 0.0)
	assert_string_contains(f.status_line(), "Waiting for delivery.")
	GameState.flags["fabricator"] = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	assert_false(f.protected_funds())
	f.spawn_fn = spawn
	f.tick(0.1)
	f.tick(120.0)
	assert_eq(f.built_count(), 1)
	assert_eq(f.fleet_size(), 1)
	assert_eq(f.queue(), ["scoopie"])
	assert_eq(int(BotFabricator.state("verdance").made.haulbug), 1)
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)


func test_unbuilt_table_at_the_bay_is_a_read_only_plan_until_purchase() -> void:
	var mode := Input.mouse_mode
	var pad := Settings.last_input_pad
	var pointer := UIFeel.pointer_mode()
	GameState.flags["bench_tier"] = 3
	Research.grant("salvage_logic")
	Research.unlock_story("haul_rig")
	GameState.flags.erase("fabricator")
	GameState.flags["fabricator_unlocked"] = true
	GameState.flags.erase("rocket_piece_plates")
	var bench := UpgradesScreen.new()
	bench.solo = "bots"
	bench.fleet = autofree(Fleet.new())
	bench.fleet.world = self
	var has_plan := func(row: Dictionary) -> bool: return row.id == "fabricator_preview"
	assert_false(BenchBots.rows(bench.fleet, Callable()).any(has_plan), "a campaign unlock alone is too early")
	GameState.flags["rocket_piece_plates"] = true
	_give(4999, 200)
	add_child_autofree(bench)
	bench.open_screen()
	var menu := bench._panel as ListDetail
	await wait_process_frames(4)
	assert_ne(menu._cat, "fabricator", "leave staffing selected")
	var key := InputEventKey.new()
	key.keycode = KEY_LEFT
	for i: int in BenchBots.CATS.size():
		if menu._cat == "fabricator":
			break
		await _tap(key)
	assert_eq(menu._sel, "fabricator_preview")
	assert_string_contains(menu._d_desc.text, "Workbench → Upgrades → Base")
	assert_eq(menu._counter.text, "Verdance")
	assert_string_contains(menu._d_req.text, "1 cube")
	assert_false(menu._d_btn.visible)
	assert_false(menu._d_cost.visible)
	var rows: Array = menu._find(menu._sel).get("table", [])
	assert_eq(rows.size(), 3)
	if rows.size() == 3:
		for i: int in rows.size():
			var chips := menu._d_table.get_child(2 * i + 1) as HBoxContainer
			assert_not_null(chips)
			if chips:
				assert_eq(chips.accessibility_name, rows[i][1])
				assert_eq(chips.get_child_count(), 4)
				assert_true(chips.get_child(0) is CurrencyIcon)
				assert_true(chips.get_child(2) is CurrencyIcon)
				assert_false(chips.get_child(1).text.begins_with("+"))
		assert_eq(rows[0][1], Currencies.cost_text(BotFabricator.cost("verdance"), 1.0, true))
		assert_string_contains(rows[1][0], "Scoopie")
		assert_eq(rows[2][1], Currencies.cost_text(BotFabricator.reserve_for(self, "verdance"), 1.0, true))
	_give(5000, 200)
	menu.refresh()
	assert_string_contains(menu._d_req.text, "save")
	_give(20000, 800)
	menu.refresh()
	assert_string_contains(menu._d_req.text, "Enough for the table")
	var refusals := Refuse._last.duplicate()
	key.keycode = KEY_ENTER
	await _tap(key)
	await _pad(JOY_BUTTON_A)
	assert_eq(Refuse._last, refusals)
	assert_eq(menu._sel, "fabricator_preview")
	assert_eq(GameState.get_currency("cubes").to_float(), 20000.0)
	assert_eq(GameState.get_currency("parts").to_float(), 800.0)
	assert_false(BotFabricator.built(self))
	bench.close_screen()
	Input.mouse_mode = mode
	Settings.last_input_pad = pad
	if UIFeel.get_feel():
		UIFeel.get_feel().pointer = pointer


func test_unbuilt_table_separates_the_price_worker_and_protected_balance() -> void:
	Research.grant("salvage_logic")
	Research.grant("haul_rig")
	var yard = autofree(preload("res://scenes/slice.gd").new())
	yard.hub = autofree(Hub.new())
	yard.hub.data = Hub._hub_cfg()
	yard.hub.level = 2
	GameState.flags.erase("fabricator")
	GameState.flags["fabricator_unlocked"] = true
	GameState.flags["rocket_piece_plates"] = true
	Homeward.state()["drive"] = 0
	var table := BotFabricator.cost("verdance")
	_give(table.cubes, table.parts)
	var worker := BotFabricator.robot_cost("scoopie", "verdance")
	for stage: int in [2, 3, 5]:
		yard.hub.level = stage
		GameState.flags["rocket_piece_fuel"] = stage == 5
		var builds := BenchLists.upgrades(yard).filter(func(row: Dictionary) -> bool: return row.id == "bot_fabricator")
		assert_eq(builds.size(), 1)
		if builds.is_empty():
			return
		var row: Dictionary = builds[0]
		assert_eq(row.state, "ready", "only the table must be affordable")
		assert_eq(row.price, table)
		var details: Array = ListDetail.squeeze_table(row.table)[3]
		assert_eq(details.size(), 2)
		if details.size() != 2:
			return
		assert_string_contains(details[0][0], "Scoopie")
		assert_string_contains(details[0][0], "120s")
		assert_eq(details[0][1], Currencies.cost_text(worker, 1.0, true))
		var keep := BotFabricator.reserve_for(yard, "verdance")
		assert_eq(details[1][0], "Drive reserve" if stage == 5 else "Keep in reserve")
		assert_eq(details[1][1], Currencies.cost_text(keep, 1.0, true))
		assert_eq(keep.parts, 300.0)
		assert_eq(keep.cubes, 1200000.0 if stage == 5 else 12500.0)
		var balance := func() -> Dictionary:
			return BenchLists.upgrades(yard).filter(func(item: Dictionary) -> bool: return item.id == "bot_fabricator")[0]
		assert_string_contains(row.get("spend_warning", ""), "Scoopie", "the mix may choose another worker if there is no cleaning job")
		assert_string_contains(row.get("spend_warning", ""), Currencies.exact_text(keep.cubes + worker.cubes))
		assert_string_contains(row.get("spend_warning", ""), Currencies.exact_text(keep.parts + worker.parts))
		_give(table.cubes + keep.cubes + worker.cubes, table.parts + keep.parts + worker.parts - 1)
		assert_string_contains(balance.call().get("spend_warning", ""), "1 part more")
		_give(table.cubes + keep.cubes + worker.cubes, table.parts + keep.parts + worker.parts)
		var funded: Dictionary = balance.call()
		assert_false(funded.has("spend_warning"))
		assert_string_contains(funded.get("ready_note", ""), "Scoopie")
		assert_string_contains(ListDetail.tag_tip(funded), funded.get("ready_note", ""))
		assert_eq(funded.price, table, "a funded order is still separate from the table")
		_give(table.cubes - 1, table.parts)
		assert_false(balance.call().has("ready_note"))
		assert_false(balance.call().has("spend_warning"), "show the purchase shortfall alone")
		_give(table.cubes, table.parts)
		assert_false(BotFabricator.built(yard))
		assert_true(GameState.can_afford_all(table))


## F191: the fourth wake (38,000) is dearer than the usual 12,500. The line keeps earning helpers
## until the player can pay, then it may not take the next base away again.
func test_automatic_orders_never_take_back_an_affordable_wake() -> void:
	var f := _verdance_fab()
	GameState.flags.erase("rocket_piece_fuel")
	GameState.flags.erase("rocket_piece_plates")
	var usual: Dictionary = f.settings("verdance")["reserve"]
	for entry: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(int(entry.site)).woken = HubPlan.woken_count("verdance") < 3 and not HubPlan.is_home("verdance", int(entry.site))
	assert_eq(HubPlan.woken_count("verdance"), 3)
	var wake := HubPlan.wake_cost("verdance")
	assert_gt(float(wake.cubes), float(usual.cubes))
	var bot := BotFabricator.robot_cost("scoopie", "verdance")
	f.set_mix({"scoopie": 1})
	f.set_paused(false)
	# Still saving: one cube or one Part short of the wake, the line works as before.
	_give(float(wake.cubes) - 1.0, 5000.0)
	assert_eq(f.reserve().cubes, usual.cubes)
	f.tick(0.01)
	assert_eq(BotFabricator.state("verdance")["cur"], "scoopie", "a line that waits here would only delay the wake")
	assert_true(f.reserve().cubes == usual.cubes)
	# Affordable: no automatic order may go below it, up to the last cube.
	BotFabricator.state("verdance")["cur"] = ""
	BotFabricator.state("verdance").erase("paid")
	var most := float(wake.cubes) + float(bot.cubes) - 1.0
	_give(most, 5000.0)
	assert_eq(float(f.reserve().cubes), float(wake.cubes))
	f.tick(0.01)
	assert_eq(BotFabricator.state("verdance")["cur"], "")
	assert_eq(GameState.get_currency("cubes").to_float(), most)
	_give(most + 1.0, 5000.0)
	f.tick(0.01)
	assert_eq(BotFabricator.state("verdance")["cur"], "scoopie")
	assert_true(GameState.can_afford_all(wake), "the next base is still paid for")
	# The player's own buys are never held back, and the switch still turns the rule off.
	assert_true(GameState.spend("cubes", BigNum.from_float(1000.0)))
	assert_eq(f.reserve().cubes, usual.cubes, "after a purchase of their own the line goes on as before")
	BotFabricator.state("verdance")["cur"] = ""
	BotFabricator.state("verdance").erase("paid")
	f.set_protected_funds(false)
	_give(float(wake.cubes), 5000.0)
	f.tick(0.01)
	assert_eq(BotFabricator.state("verdance")["cur"], "scoopie")


func test_gantry_orders_follow_the_depot_reserve(override_savings: bool = use_parameters([false, true])) -> void:
	var f := _verdance_fab()
	var yard = autofree(preload("res://scenes/slice.gd").new())
	f.world = yard
	var hub := Hub.new()
	autofree(hub)
	yard.hub = hub
	hub.data = Hub._hub_cfg()
	hub.level = 2
	GameState.flags.erase("rocket_piece_fuel")
	GameState.flags.erase("rocket_piece_plates")
	var standard := f.reserve()
	assert_eq(standard.parts, 300.0, "the Workshop alone does not change a legacy line")
	GameState.flags.rocket_piece_plates = true
	var card := Objectives.new()
	autofree(card)
	card.world = yard
	var depot := card._price_for({"id": "base3", "type": "hub_level", "target": 3})
	var driver := BotFabricator.robot_cost("haulbug", f.planet_id)
	var keep := f.reserve()
	assert_eq(keep.parts, maxf(standard.parts, depot.parts), "the larger of the usual reserve and the Depot bill")
	assert_eq(keep.cubes, standard.cubes)
	_give(keep.cubes + driver.cubes, keep.parts)
	f.set_paused(false)
	f.tick(0.1)
	assert_eq(f.display_status().tag, "SAVING", "the mix must leave the Depot funded")
	assert_true(f.prioritize("haulbug"))
	var mix := FabricatorPanel.new()
	mix.fab = f
	add_child_autofree(mix)
	var priority := FabricatorPanel.Priority.new(f)
	add_child_autofree(priority)
	for protected: bool in [true, false, true]:
		f.set_protected_funds(protected)
		mix.refresh()
		priority.refresh()
		assert_eq(priority._reserve_row.visible, protected)
		assert_eq(f.display_status().tag, "SAVING" if protected else "ACTIVE")
		for panel: Variant in [mix, priority]:
			assert_string_contains(panel._status.text, "Haul Bug")
			assert_eq(panel._status.text.contains("You still need 40 parts."), protected)
			if protected:
				assert_eq(panel._funds.get_child(4).text, Currencies.exact_text(keep.parts))
		for row: BenchKit.CostRow in [mix._costs.haulbug, priority._prices.haulbug]:
			assert_eq(row.get_child(4).text, Currencies.exact_text(driver.parts))
			assert_eq(row.get_child(4).get_theme_color("font_color"), BenchKit.SHORT if protected else BenchKit.OK)
	f.tick(0.1)
	assert_eq(f.queue(), ["haulbug"])
	if override_savings:
		f.set_protected_funds(false)
	else:
		GameState.add_currency("parts", BigNum.from_float(driver.parts))
	f.tick(0.1)
	assert_eq(BotFabricator.state(f.planet_id).cur, "haulbug")
	assert_eq(GameState.can_afford_all(keep), not override_savings)
	assert_eq(f.protected_funds(), not override_savings)
	hub.level = 3
	assert_eq(f.reserve(), standard)
	await wait_process_frames(2)


func test_verdance_protects_the_drive_and_only_ships_to_open_yards() -> void:
	var orbit := GameState.orbit.duplicate(true)
	GameState.orbit = {}
	var f := _verdance_fab()
	var sites := [{"cell": 100}, {"cell": 101}, {"cell": 102}, {"cell": 103}]
	BotBay.mark_built("1")
	HubPlan.state(2)["woken"] = true
	BotBay.mark_built("3")
	HubPlan.state(3)["woken"] = true
	assert_eq(f.delivery_sites(sites), [sites[0], sites[3]])
	GameState.orbit = orbit
	GameState.flags["rocket_piece_fuel"] = true
	Homeward.state()["drive"] = 0
	var bill: Dictionary = Homeward.drive_def(5).cost
	assert_eq(f.reserve(), bill)
	assert_true(f.drive_reserve_active())
	_give(1.0, bill.parts)
	f.set_paused(false)
	assert_eq(f.display_status().tag, "IDLE", "the wallet cannot pay even the worker price")
	var gap := float(bill.cubes) + float(BotFabricator.robot_cost("scoopie", f.planet_id).cubes) - 1.0
	assert_string_contains(f.status_line(), Currencies.exact_text(gap), "display the exact price including the drive reserve")
	_give(bill.cubes, bill.parts)
	f.tick(f.build_seconds())
	assert_eq(f.display_status().tag, "SAVING")
	assert_eq(f.fleet_size(), 0)
	assert_eq(GameState.get_currency("cubes").to_float(), bill.cubes)
	Homeward.state()["drive"] = 5
	assert_false(f.drive_reserve_active())
	f.tick(f.build_seconds())
	assert_eq(f.fleet_size(), 0, "the 300 Parts reserve still applies")
	f.set_protected_funds(false)
	f.tick(f.build_seconds())
	assert_eq(f.fleet_size(), 1)


func test_fabricated_workers_do_not_raise_manual_bay_prices() -> void:
	var fleet := SphereFleet.new()
	fleet.crew = _crew()
	add_child_autofree(fleet)
	fleet.crew.spawn("scoopie", 0, 100)
	var before := fleet.build_cost("scoopie").to_float()
	var parts := fleet.build_parts("scoopie").to_float()
	var line := BotFabricator.state("verdance")
	line.built = true
	line.made = {"scoopie": 25}
	for i in 25:
		fleet.crew.spawn("scoopie", 0, 100)
	assert_eq(fleet.count("scoopie"), 26)
	assert_eq(fleet.build_cost("scoopie").to_float(), before)
	assert_eq(fleet.build_parts("scoopie").to_float(), parts)


func test_verdance_holds_a_paid_order_during_loading_and_after_departure_save() -> void:
	var f := _verdance_fab()
	var yard = autofree(preload("res://scenes/slice.gd").new())
	f.world = yard
	var prior := Loader.active
	var keep := f.reserve()
	var first := BotFabricator.robot_cost("scoopie", f.planet_id)
	var next := BotFabricator.robot_cost("haulbug", f.planet_id)
	_give(keep.cubes + first.cubes + next.cubes, keep.parts + first.parts + next.parts)
	f.set_paused(false)
	f.tick(f.build_seconds() - 1.0)
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	var st := BotFabricator.state(f.planet_id)
	var saved := st.duplicate(true)
	assert_eq(st.cur, "scoopie")
	for loading in [true, false]:
		Loader.active = loading
		yard.launching = not loading
		f._process(2.0)
		f._process(1.0)
		assert_eq(st, saved, "hold the last second until the world is playable")
		assert_eq(f.fleet_size(), 0)
		for id: String in next:
			assert_almost_eq(GameState.get_currency(id).to_float(), keep[id] + next[id], 0.0001)
	yard.launching = false
	f._process(2.0)
	assert_eq(f.built_count(), 1)
	assert_eq(f.fleet_size(), 1)
	f._process(1.0)
	assert_eq(st.cur, "haulbug")
	assert_eq(f.fleet_size(), 1)
	for id: String in next:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(keep[id]), 0.0001)
	Loader.active = prior


func test_yard_workpiece_follows_paid_progress_across_pause_and_rebind() -> void:
	var f := _verdance_fab()
	f.world = autofree(preload("res://scenes/slice.gd").new())
	_give(1e7, 1e6)
	var table := FabricatorModel.new()
	add_child_autofree(table)
	f.bind_table(table)
	assert_false(table._chassis.visible)
	f.set_paused(false)
	f.tick(60.0)
	assert_true(table.building)
	assert_true(table._housing.visible)
	assert_false(table._visor.visible)
	f.set_paused(true)
	assert_false(table.is_processing())
	assert_true(table._housing.visible)
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	var restored := FabricatorModel.new()
	add_child_autofree(restored)
	f.bind_table(restored)
	assert_false(restored.is_processing())
	assert_true(restored._chassis.visible)
	assert_true(restored._housing.visible)
	assert_false(restored._visor.visible)
	f.set_paused(false)
	f.tick(30.0)
	assert_true(restored._visor.visible)
	f.tick(30.0)
	assert_false(restored._chassis.visible)
	assert_eq(f.fleet_size(), 1)


func _attached_verdance_fab(crew: SphereCrew) -> BotFabricator:
	var world = autofree(preload("res://scenes/slice.gd").new())
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	world.orbit = orbit
	orbit.crews = autofree(OrbitCrews.new())
	orbit.crews.crew = crew
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.spec = {"id": "verdance"}
	orbit.globe.grid = _g5
	orbit.globe.sites.append({"cell": 100})
	GameState.flags.erase("fabricator")
	var st := BotFabricator.state("verdance")
	st.built = true
	var f := BotFabricator.attach(world)
	f.only_types = ["scoopie", "haulbug"]
	f.set_mix({"scoopie": 2, "haulbug": 1})
	return f


func test_automatic_mix_moves_to_waiting_loads_then_sleeps_and_restarts() -> void:
	var crew := _crew()
	crew.cells.junk.fill(0.0)
	var f := _attached_verdance_fab(crew)
	var st := BotFabricator.state(f.planet_id)
	_give(20000.0, 1000.0)
	watch_signals(EventBus)
	crew.bales.append({"cell": 100, "claimed": ""})
	assert_eq(f.upcoming(1), ["haulbug"])
	assert_string_contains(f.status_line(), "Haul Bug")
	f.tick(1.0)
	assert_eq(st.cur, "haulbug")
	assert_eq(crew.bales[0].claimed, "")
	crew.bales[0].claimed = "Tin"
	f.tick(f.build_seconds())
	assert_eq(f.built_count(), 1, "the paid worker ships even if the job has gone")
	crew.tick(crew.far_every)
	var price := BotFabricator.robot_cost("haulbug", "verdance")
	for i: int in 5:
		f.tick(f.build_seconds())
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1)
	assert_eq(st.cur, "")
	assert_true(f.upcoming(3).is_empty())
	assert_eq(f.mix(), {"scoopie": 2, "haulbug": 1})
	assert_eq(f.only_types, ["scoopie", "haulbug"])
	assert_eq(f.status, "Waiting for work.")
	assert_string_contains(f.status_line(), f.status)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 20000.0 - price.cubes, 1e-8)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 1000.0 - price.parts, 1e-8)
	crew.cells.set_junk(100, 0.6)
	f.tick(2.1)
	assert_eq(st.cur, "scoopie")
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 2)
	assert_false(crew.is_claimed(100))


func test_remote_cleaner_gets_the_last_block_before_another_payment(scenario: String = use_parameters(["delivery", "continue", "staffed"])) -> void:
	var crew := _crew()  # No focus. All workers use the distant crew step.
	crew.cells.junk.fill(0.0)
	crew.cells.set_junk(100, 1.0)
	var f := _attached_verdance_fab(crew)
	if scenario == "staffed":
		crew.spawn("haulbug", 0, 100)
		crew.tick(crew.far_every)
	else:
		f.set_mix({"scoopie": 1})
	_give(20000.0, 1000.0)
	watch_signals(EventBus)
	f.tick(f.build_seconds())
	assert_eq(crew.count("scoopie"), 1)
	if scenario == "continue":
		crew.tick(crew.far_every)
		assert_true(crew.is_claimed(100))
		var save: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
		var world := f.world
		f.free()
		GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
		f = BotFabricator.attach(world)
		f.only_types = ["scoopie", "haulbug"]
		crew.from_dict(save)
	assert_false(crew.is_claimed(100))
	# The builder may run first, even on a frame longer than a crew step.
	f.tick(crew.far_every * 2.0)
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1)
	for frame: int in 2:
		crew.tick(crew.far_every * 0.5)
		f.tick(crew.far_every * 0.5)
	assert_true(crew.is_claimed(100))
	assert_eq(BotFabricator.state(f.planet_id).cur, "")
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1)
	var cost := BotFabricator.robot_cost("scoopie", f.planet_id)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 20000.0 - cost.cubes, 1e-8)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 1000.0 - cost.parts, 1e-8)
	crew.cells.set_junk(_g5.neighbors(100)[0], 1.0)
	f.tick(2.1)
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 2)


func test_paid_driver_waits_for_restored_yard_claims(crew_steps: bool = use_parameters([true, false])) -> void:
	var orbit := GameState.orbit
	GameState.orbit = {"bot_bays": {"1": true}}
	HubPlan.state(1).woken = true
	var crew := _crew()
	var far := _g5.cell_at(-_g5.centers[100])
	crew.hubs = PackedInt32Array([100, far])
	crew.rings = 8
	crew.cells.junk.fill(0.0)
	for hub: int in crew.hubs:
		crew.cells.set_junk(hub, 1.0)
		crew.cells.set_junk(_g5.neighbors(hub)[0], 1.0)
		crew.spawn("scoopie", 0, hub, hub)
		crew.spawn("haulbug", 0, hub, hub)
	crew.spawn("haulbug", 0, far, far)
	for i: int in 5:
		crew.bales.append({"id": i + 1, "cell": far, "claimed": "", "value": 12.0})
	crew.tick(crew.far_every)
	var f := _attached_verdance_fab(crew)
	var world := f.world
	var slice_orbit: SliceOrbit = world.get("orbit")
	slice_orbit.globe.sites.append({"cell": far})
	f.set_mix({"haulbug": 1})
	_give(20000.0, 1000.0)
	watch_signals(EventBus)
	f.tick(f.build_seconds() - crew.far_every * 0.25)
	assert_eq(f.projected_site("haulbug"), 1)
	var save: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	f.free()
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	f = BotFabricator.attach(world)
	crew.from_dict(save)
	var st := BotFabricator.state("verdance")
	f.tick(crew.far_every * 0.5)
	assert_eq(st.cur, "haulbug", "the builder ran before the distant crew")
	assert_eq(st.t, 1.0)
	assert_eq(f.built_count(), 0)
	if crew_steps:
		crew.tick(crew.far_every)
	else:
		f.tick(crew.far_every)  # A simulation without a crew clock must still deliver.
	f.tick(0.01)
	assert_eq(f.built_count(), 1)
	if crew_steps:
		assert_eq(crew.units.back().hub, far, "home has a waiting driver and the far yard still has pickups")
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1)
	GameState.orbit = orbit


func test_multibot_covers_one_final_bale_after_continue(scenario: String = use_parameters(["idle", "extra", "cleaning"])) -> void:
	var crew := _crew()
	crew.cells.junk.fill(0.0)
	if scenario == "cleaning":
		crew.cells.set_junk(100, 1.0)
	# The Multibot searches before the Scoopies press their last loads.
	crew.spawn("multibot", 0, 100)
	var loads := 2 if scenario == "extra" else 1
	for i: int in loads:
		var cleaner := crew.spawn("scoopie", 0, 100)
		cleaner.hopper = 0.25
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	var f := _attached_verdance_fab(crew)
	_give(20000.0, 1000.0)
	watch_signals(EventBus)
	crew.tick(crew.far_every)
	var multi := crew.units[0]
	assert_eq(multi.role, "clean")
	assert_eq(multi.job, 100 if scenario == "cleaning" else -1)
	assert_eq(crew.bales_waiting(100), loads)
	assert_false(crew.claims_pending())
	f.tick(0.1)
	if scenario != "idle":
		var price := BotFabricator.robot_cost("haulbug", f.planet_id)
		assert_signal_emitted_with_parameters(EventBus, "fabricator_order_paid", ["haulbug", price])
		return
	assert_signal_not_emitted(EventBus, "fabricator_order_paid")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 20000.0, 0.001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 1000.0, 0.001)
	crew.tick(1.0)
	assert_eq(multi.mode, "to_bale")
	assert_eq(crew.bales_waiting(100), 0)


func test_due_shuttle_waits_for_the_paid_cleaners_first_claim(reload_crew: bool = use_parameters([false, true])) -> void:
	var orbit := GameState.orbit
	GameState.orbit = {}
	for entry: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(int(entry.site)).woken = true
	var crew := _crew()
	crew.cells.junk.fill(0.0)
	crew.cells.set_junk(100, 1.0)
	var f := _attached_verdance_fab(crew)
	var checks := []
	f.shuttle_fn = func() -> Dictionary:
		checks.append(crew.is_claimed(100))
		return {}
	_give(20000.0, 1000.0)
	f.tick(f.build_seconds() * 0.5)
	assert_true(f.toggle_shuttle())
	f.tick(f.build_seconds() * 0.5)
	assert_eq(crew.count("scoopie"), 1, "the paid worker finishes first")
	if reload_crew:
		crew.tick(crew.far_every)
		assert_true(crew.is_claimed(100))
		crew.from_dict(crew.to_dict())
		GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	var st := BotFabricator.state("verdance")
	assert_false(crew.is_claimed(100))
	f.tick(crew.far_every * 0.5)
	assert_true(checks.is_empty(), "the shuttle must not send a second worker to the last block")
	assert_eq(float(st.get("shuttle_s", 0.0)), 0.0, "keep the check due")
	crew.tick(crew.far_every)
	f.tick(crew.far_every * 0.5)
	assert_eq(checks, [true], "check immediately after the distant worker claims the block")
	assert_eq(st.shuttle_s, float(BotFabricator.settings("verdance").shuttle_s))
	GameState.orbit = orbit


func test_resuming_hiring_waits_for_a_shuttle_passenger_to_work(kind: String = use_parameters(["scoopie", "haulbug"])) -> void:
	var crew := _crew()
	crew.cells.junk.fill(0.0)
	var far := _g5.cell_at(-_g5.centers[100])
	var passenger := crew.spawn(kind, 0, far, far)
	crew.tick(crew.far_every)
	if kind == "scoopie":
		crew.cells.set_junk(100, 1.0)
	else:
		crew.bales.append({"cell": 100, "claimed": "", "id": 1, "value": 10.0})
	var f := _attached_verdance_fab(crew)
	f.set_mix({kind: 1})
	_give(20000.0, 1000.0)
	watch_signals(EventBus)
	crew.transfer(passenger, 100)
	assert_eq(passenger.mode, "hello")
	f.tick(crew.far_every)
	crew.tick(crew.far_every)
	assert_eq(passenger.mode, "idle")
	f.tick(crew.far_every)
	crew.tick(crew.far_every)
	assert_false(crew.claims_pending())
	f.tick(crew.far_every)
	assert_signal_not_emitted(EventBus, "fabricator_order_paid")
	assert_eq(f.fleet_size(), 1)


func test_build_next_can_start_before_the_new_worker_claims_its_block() -> void:
	var crew := _crew()
	crew.cells.junk.fill(0.0)
	crew.cells.set_junk(100, 1.0)
	var f := _attached_verdance_fab(crew)
	_give(20000.0, 1000.0)
	watch_signals(EventBus)
	f.tick(f.build_seconds() * 0.5)
	assert_true(f.prioritize("scoopie"))
	f.tick(f.build_seconds() * 0.5)
	assert_eq(crew.count("scoopie"), 1)
	f.tick(crew.far_every * 0.5)
	assert_eq(BotFabricator.state(f.planet_id).get("paid_request"), "scoopie")
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 2)


func test_last_bale_taken_before_visual_sync_cannot_trigger_a_hire(taken: String = use_parameters(["carried", "claimed"])) -> void:
	var crew := _crew()
	crew.cells.junk.fill(0.0)
	var view := SphereBales.new()
	view.crew = crew
	crew.add_child(view)
	crew.bale_view = view
	var cube := JunkCube.create(BigNum.from_float(17.0), SphereBales.bale_info(10.0))
	crew.add_child(cube)
	cube.global_position = crew.surface.ground(_g5.centers[100])
	view.adopt(cube)
	var f := _attached_verdance_fab(crew)
	_give(0.0, 0.0)
	f.tick(0.1)
	assert_eq(f.upcoming(1), ["haulbug"])
	cube.set(taken, true)  # Lumi picked it up or a depot started collecting it.
	_give(20000.0, 1000.0)
	watch_signals(EventBus)
	f.tick(0.1)
	assert_eq(crew.bales.size(), 1, "the next visual sync still owns record cleanup")
	assert_eq(f.status, "Waiting for work.")
	assert_signal_not_emitted(EventBus, "fabricator_order_paid")
	assert_false(f.prioritize("haulbug"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 20000.0, 1e-8)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 1000.0, 1e-8)
	view.sync()
	assert_true(crew.bales.is_empty())
	crew.bales.append({"id": 2, "cell": 100, "claimed": ""})
	f.tick(2.1)
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1, "a new unclaimed record can still hire a driver")


func test_mix_preview_is_cached_but_cannot_charge_for_a_stale_job() -> void:
	var f := _verdance_fab()
	var demand := {"open": true, "checks": 0}
	f.work_fn = func(_t: String) -> bool:
		demand.checks += 1
		return demand.open
	f.set_mix({"scoopie": 1})
	f.set_paused(false)
	_give(0.0, 0.0)
	f.tick(0.1)
	for i: int in 60:
		f.upcoming(1)
		f.display_status()
	assert_eq(demand.checks, 1)
	demand.open = false
	_give(20000.0, 1000.0)
	f.tick(0.1)
	assert_eq(demand.checks, 2)
	assert_eq(f.status, "Waiting for work.")
	assert_true(f.upcoming(1).is_empty())
	assert_almost_eq(GameState.get_currency("parts").to_float(), 1000.0, 1e-8)
	f.enqueue("haulbug")
	assert_eq(f.upcoming(2), ["haulbug"])
	f.tick(0.1)
	assert_eq(BotFabricator.state("verdance").cur, "haulbug")
	assert_true(f.queue().is_empty(), "explicit orders can stage a worker ahead of cleanup")


func test_shuttle_preview_keeps_the_saved_order_and_explains_the_first_payment() -> void:
	var f := _verdance_fab()
	var st := BotFabricator.state(f.planet_id)
	st["shuttle"] = true
	f.enqueue("haulbug")
	var row := BenchBots._shuttle_row(f)
	assert_eq(row.action, "Stop shuttle")
	assert_eq(row.desc, "Paused.")
	f.set_paused(false)
	var price := BotFabricator.robot_cost("haulbug", f.planet_id)
	var keep := f.reserve()
	_give(keep.cubes + price.cubes, keep.parts + price.parts - 1.0)
	row = BenchBots._shuttle_row(f)
	assert_eq(row.action, "Resume hiring")
	assert_string_contains(row.desc, "Keep in reserve")
	assert_string_contains(row.desc, f.order_shortfall("haulbug"))
	assert_false(row.desc.contains("automatically"))
	assert_string_contains(row.desc, "Haul Bug")
	assert_string_contains(row.desc, Currencies.cost_text(price, 1.0, true))
	_give(keep.cubes + price.cubes, keep.parts + price.parts)
	row = BenchBots._shuttle_row(f)
	assert_string_contains(row.desc, "The Fabricator charges for each new robot as soon as work starts.")
	assert_true(row.price.is_empty(), "switching modes is free")
	assert_true(f.shuttle_on())
	assert_eq(f.queue(), ["haulbug"])
	assert_true(row.act.call())
	assert_eq(GameState.get_currency("parts").to_float(), keep.parts + price.parts)
	f.tick(0.1)
	assert_eq(st.cur, "haulbug")
	for id: String in keep:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(keep[id]), 0.00001)


func test_shuttle_preview_quotes_a_queued_request_behind_paid_work() -> void:
	var f := _verdance_fab()
	var st := BotFabricator.state(f.planet_id)
	f.set_mix({"scoopie": 1})
	f.set_paused(false)
	_give(1e7, 1e6)
	f.tick(f.build_seconds() * 0.75)
	assert_eq(st.cur, "scoopie")
	assert_true(f.prioritize("haulbug"))
	st["shuttle"] = true
	var price := BotFabricator.robot_cost("haulbug", f.planet_id)
	var keep := f.reserve()
	_give(keep.cubes + price.cubes, keep.parts + price.parts - 1.0)
	var row := BenchBots._shuttle_row(f)
	assert_eq(row.action, "Resume hiring")
	assert_string_contains(row.desc, f.status_line())
	assert_string_contains(row.desc, "Haul Bug")
	assert_string_contains(row.desc, Currencies.cost_text(price, 1.0, true))
	assert_string_contains(row.desc, "Keep in reserve")
	assert_string_contains(row.desc, f.order_shortfall("haulbug"))
	assert_false(row.desc.contains("automatically"))
	assert_true(row.price.is_empty())
	assert_true(f.shuttle_on())
	assert_eq(f.queue(), ["haulbug"])
	assert_eq(st.paid, BotFabricator.robot_cost("scoopie", f.planet_id))
	assert_almost_eq(st.t, 0.75, 0.00001)
	_give(keep.cubes + price.cubes, keep.parts + price.parts)
	row = BenchBots._shuttle_row(f)
	assert_string_contains(row.desc, "The Fabricator charges for each new robot as soon as work starts.")
	assert_true(row.act.call())
	f.tick(f.build_seconds())
	assert_eq(f.queue(), ["haulbug"])
	assert_eq(GameState.get_currency("parts").to_float(), keep.parts + price.parts)
	f.tick(0.1)
	assert_eq(st.cur, "haulbug")
	for id: String in keep:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(keep[id]), 0.00001)
	st["shuttle"] = true
	row = BenchBots._shuttle_row(f)
	assert_string_contains(row.desc, f.status_line())
	assert_false(row.desc.contains("Scoopie"), "do not quote a mix choice before the paid worker arrives")


func test_shuttle_preview_waits_for_work_or_a_mix() -> void:
	var f := _verdance_fab()
	f.set_paused(false)
	BotFabricator.state(f.planet_id)["shuttle"] = true
	f.work_fn = func(_type: String) -> bool: return false
	var row := BenchBots._shuttle_row(f)
	assert_eq(row.desc, "Waiting for work.")
	f.set_mix({})
	row = BenchBots._shuttle_row(f)
	assert_eq(row.action, "Stop shuttle")
	assert_eq(row.desc, "Set a mix to start.")


class CardWorld extends Node:
	var objectives := CardStep.new()


class CardStep extends RefCounted:
	var step: Dictionary = {}

	func current() -> Dictionary:
		return step


class ShuttleSurvey extends SiteManager:
	var reads := 0

	func live_counts() -> Vector2i:
		reads += 1
		return super.live_counts()


func test_full_bay_explains_free_moves_without_promising_another_hire() -> void:
	var orbit := GameState.orbit
	GameState.orbit = {}
	var f := _verdance_fab()
	f.cap = 98
	f.count_fn = f.cap_now
	f.shuttle_fn = func() -> Dictionary: return {}
	f.set_paused(false)
	var panel := FabricatorPanel.new()
	panel.fab = f
	add_child_autofree(panel)
	var priority := FabricatorPanel.Priority.new(f)
	add_child_autofree(priority)
	var hint := tr("Crew shuttle moves spare robots for free.")
	assert_false(panel._help.text.contains(hint), "the locked shuttle is not offered")
	for entry: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(int(entry.site)).woken = true
	for on: bool in [false, true]:
		if on:
			assert_true(f.toggle_shuttle())
		for view in [panel, priority]:
			view.refresh()
			assert_string_contains(view._help.text, hint)
			assert_eq((view._status.text + view._help.text).count(tr("No room for more robots.")), 1)
			assert_false(view._help.text.contains("Switch off"))
	f.set_paused(true)
	panel.refresh()
	assert_false(panel._help.text.contains(hint))
	assert_string_contains(panel._status.text, tr("Paused."))
	f.set_paused(false)
	f.enqueue("haulbug")
	panel.refresh()
	priority.refresh()
	assert_string_contains(panel._help.text, "Cancel it under Build next")
	assert_string_contains(priority._help.text, "Unpaid. Cancel")
	assert_false(priority._buttons.haulbug.disabled)
	GameState.orbit = orbit


func test_shuttle_idles_at_the_last_surveyed_block_without_resuming_hiring() -> void:
	var orbit := GameState.orbit
	GameState.orbit = {}
	var f := _verdance_fab()
	var yard = autofree(preload("res://scenes/slice.gd").new())
	f.world = yard
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.sites = autofree(OrbitSites.new())
	var sm: ShuttleSurvey = autofree(ShuttleSurvey.new())
	yard.orbit.sites.sm = sm
	sm.cells = SphereCells.new(11)  # One payable street outside the survey.
	for entry: Dictionary in HubPlan.entries("verdance"):
		var i := int(entry.site)
		HubPlan.state(i).woken = true
		sm.sites.append({"cell": i})
		sm.built.append(1)
		sm._region_of[i] = i
		if i != 9:
			sm.cells.set_junk(i, 0.0)
	var trips := []
	f.shuttle_fn = func() -> Dictionary:
		trips.append(true)
		return {}
	_give(1e7, 1e6)
	f.set_paused(false)
	assert_true(f.toggle_shuttle())
	f.enqueue("haulbug")
	var st := BotFabricator.state("verdance")
	st["shuttle_s"] = 15.0
	assert_eq(f.display_status().tag, "ACTIVE")
	f.tick(1.0)
	assert_eq(st.shuttle_s, 14.0)
	sm.cells.set_junk(9, 0.0)
	assert_eq(f.display_status().tag, "IDLE", "the last street clears before the next dispatch")
	var before := sm.reads
	for i: int in 120:
		f.tick(1.0)
	assert_eq(sm.reads - before, 2, "only the two scheduled dispatches need a survey read")
	assert_eq(f.display_status().tag, "IDLE")
	assert_string_contains(f.status_line(), "10 of 10 bases clean")
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	f.tick(120.0)
	assert_eq(f.display_status().tag, "IDLE")
	assert_true(trips.is_empty())
	assert_true(f.shuttle_on())
	assert_eq(f.queue(), ["haulbug"])
	assert_eq(GameState.get_currency("cubes").to_float(), 1e7)
	assert_eq(GameState.get_currency("parts").to_float(), 1e6)
	assert_true(f.toggle_shuttle(), "only the player resumes hiring")
	f.tick(30.0)
	assert_true(f.toggle_shuttle())
	assert_string_contains(f.status_line(), "Haul Bug", "a paid order takes priority over the idle shuttle")
	f.tick(f.build_seconds() - 30.0)
	assert_eq(f.built_count(), 1)
	assert_eq(f.display_status().tag, "IDLE")
	f.cap = f.fleet_size()
	assert_eq(FabricatorPanel.full_help(f, f.display_status()), tr("No room for more robots."))
	assert_string_contains(BenchBots._shuttle_row(f).desc, "10 of 10 bases clean")
	assert_true(f.toggle_shuttle())
	assert_eq(FabricatorPanel.full_help(f, f.display_status()), "", "the full status already explains the limit")
	assert_eq(BenchBots._shuttle_row(f).desc, "10 of 10 bases clean")
	assert_true(f.toggle_shuttle())
	sm.cells = SphereCells.new(11)
	assert_eq(f.display_status().tag, "ACTIVE", "a different survey can have work")
	GameState.orbit = orbit


func test_crew_shuttle_honors_paid_work_and_pauses_the_queue_until_hiring_resumes() -> void:
	var orbit := GameState.orbit
	GameState.orbit = {}
	var f := _verdance_fab()
	var trips := []
	f.shuttle_fn = func() -> Dictionary:
		trips.append(trips.size())
		return {"from": 1, "site": 0, "type": "scoopie", "name": "Bolt-%d" % trips.size()}
	assert_false(f.toggle_shuttle(), "no taking helpers from the opening yards")
	for entry: Dictionary in HubPlan.entries(f.planet_id):
		HubPlan.state(int(entry.site)).woken = true
	assert_true(f.shuttle_available())
	assert_false(f.shuttle_on(), "Continue with a pre-shuttle save keeps normal hiring")
	f.set_paused(false)
	_give(1e7, 1e6)
	f.tick(30.0)
	f.enqueue("haulbug")
	var st := BotFabricator.state(f.planet_id)
	var mix := f.mix().duplicate()
	var wallet := [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]
	assert_eq(st.cur, "scoopie")
	var row := BenchBots._shuttle_row(f)
	assert_true(row.setting)
	assert_eq(row.action, "Use shuttle")
	assert_true(row.act.call())
	assert_true(f.shuttle_on())
	assert_string_contains(BenchBots._shuttle_row(f).desc, f.status_line())
	assert_true(f.upcoming().is_empty())
	watch_signals(f)
	f.tick(f.build_seconds() - 30.0)
	assert_signal_emit_count(f, "robot_made", 1)
	assert_true(trips.is_empty())
	assert_eq(f.built_count(), 1)
	var paid_total := GameState.stats.duplicate(true)
	f.cap = f.fleet_size()
	row = BenchBots._shuttle_row(f)
	assert_eq(row.action, "Stop shuttle")
	assert_string_contains(row.desc, f.status_line())
	assert_string_contains(row.desc, "No room for more robots.")
	f.tick(0.1)
	assert_eq(trips.size(), 1, "even a full line can send a free worker")
	assert_eq(f.display_status().tag, "ACTIVE")
	assert_eq(st.deliveries[0]["from"], 1)
	f.tick(15.0)
	f.set_paused(true)
	f.tick(80.0)
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	st = BotFabricator.state(f.planet_id)
	assert_true(f.shuttle_on())
	assert_eq(st.shuttle_s, 45.0)
	f.set_paused(false)
	var yard = autofree(preload("res://scenes/slice.gd").new())
	f.world = yard
	yard.orbit = autofree(SliceOrbit.new())
	var sites: OrbitSites = autofree(OrbitSites.new())
	yard.orbit.sites = sites
	sites.hop = autofree(HubHop.new())
	sites.picker = autofree(RocketPicker.new())
	sites.hop.flying = true
	f.tick(90.0)
	sites.hop.flying = false
	sites.picker.is_open = true
	f.tick(90.0)
	sites.picker.is_open = false
	assert_eq(st.shuttle_s, 45.0, "a flight or passenger choice holds the shuttle")
	f.tick(44.5)
	assert_eq(trips.size(), 1)
	f.tick(0.5)
	f.tick(60.0)
	f.tick(60.0)
	assert_signal_emit_count(f, "worker_moved", 4)
	assert_signal_emit_count(f, "robot_made", 1)
	assert_eq(st.deliveries.size(), 3)
	assert_eq(st.deliveries[0].name, "Bolt-4")
	assert_eq(f.queue(), ["haulbug"])
	assert_eq(f.mix(), mix)
	assert_eq(GameState.stats, paid_total)
	assert_eq([GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()], wallet)
	f.cap = 6
	assert_true(BenchBots._shuttle_row(f).act.call())
	f.tick(0.1)
	assert_eq(st.cur, "haulbug")
	assert_true(f.queue().is_empty())
	GameState.orbit = orbit


func test_live_crew_sale_cannot_turn_cancel_into_a_second_order() -> void:
	var f := _verdance_fab()
	f.set_mix({"scoopie": 1})
	var keep := f.reserve()
	var cost := BotFabricator.robot_cost("haulbug", f.planet_id)
	_give(keep.cubes + cost.cubes - 1, keep.parts + cost.parts)
	var panel := FabricatorPanel.Priority.new(f)
	add_child_autofree(panel)
	var driver: Button = panel._buttons.haulbug
	driver.pressed.emit()
	f.set_paused(false)
	f.tick(0.2)
	panel.refresh()
	assert_eq(f.queue(), ["haulbug"])
	assert_eq(driver.text, tr("Cancel"))
	assert_true(panel._buttons.scoopie.disabled)
	var income := GameState._income_log.duplicate()
	var sales := GameState._crew_sales.duplicate()
	GameState.add_crew_sale(BigNum.from_float(1.0))
	GameState._income_log = income
	GameState._crew_sales = sales
	f.tick(0.2)
	assert_eq(BotFabricator.state(f.planet_id).cur, "haulbug")
	# The button still says Cancel until the bench refreshes.
	panel._last_press = -10000
	driver.pressed.emit()
	assert_true(f.queue().is_empty())
	assert_eq(driver.text, tr("Queue"))
	assert_eq(BotFabricator.state(f.planet_id).cur, "haulbug")
	assert_eq(f.mix(), {"scoopie": 1})
	for id: String in keep:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(keep[id]), 0.001)
	await wait_process_frames(2)  # Allow replaced price controls to exit.


func test_holding_return_on_cancel_across_payment_never_queues_a_second_robot() -> void:
	var f := _verdance_fab()
	var keep := f.reserve()
	var cost := BotFabricator.robot_cost("haulbug", f.planet_id)
	_give(keep.cubes + cost.cubes - 1, keep.parts + cost.parts)
	assert_true(f.prioritize("haulbug"))
	f.set_paused(false)
	var panel := FabricatorPanel.Priority.new(f)
	add_child_autofree(panel)
	var driver: Button = panel._buttons.haulbug
	driver.grab_focus()
	await wait_process_frames(2)
	assert_eq(driver.text, tr("Cancel"))
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	get_viewport().push_input(enter, true)
	assert_true(driver.button_pressed)
	# A sale covers the missing cube before the next menu refresh.
	_give(keep.cubes + cost.cubes, keep.parts + cost.parts)
	f.tick(0.2)
	panel.refresh()
	assert_eq(BotFabricator.state(f.planet_id).cur, "haulbug")
	assert_eq(driver.text, tr("Queue"))
	assert_false(driver.disabled)
	panel._last_press -= ListDetail.REACT_MS + 1
	enter = enter.duplicate()
	enter.pressed = false
	get_viewport().push_input(enter, true)
	assert_true(f.queue().is_empty(), "releasing Cancel cannot accept the new label")
	assert_eq(BotFabricator.state(f.planet_id).cur, "haulbug")
	panel._last_press -= ListDetail.REACT_MS + 1
	await _tap(enter)
	assert_eq(f.queue(), ["haulbug"], "a fresh Return press can still queue one")


func test_priority_reports_the_unpaid_gap_while_a_different_worker_is_building() -> void:
	var f := _verdance_fab()
	f.set_mix({"scoopie": 1})
	f.set_paused(false)
	var keep := f.reserve()
	var cost := BotFabricator.robot_cost("haulbug", f.planet_id)
	_give(1e7, 1e6)
	f.tick(f.build_seconds() * 0.5)
	assert_true(f.prioritize("haulbug"))
	var p := FabricatorPanel.Priority.new(f)
	add_child_autofree(p)
	_give(keep.cubes + cost.cubes - 12, keep.parts + cost.parts - 1)
	p.refresh()
	assert_true(p._assembly.visible)
	assert_almost_eq(p._assembly.value, 0.5, 0.001)
	assert_string_contains(p._status.text, "Scoopie")
	assert_string_contains(p._help.text, "You still need 12 cubes, 1 part.")
	assert_eq(p._buttons.haulbug.text, "Cancel")
	_give(keep.cubes + cost.cubes, keep.parts + cost.parts - 1)
	f.set_paused(true)
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	p.refresh()
	assert_almost_eq(p._assembly.value, 0.5, 0.001)
	assert_string_contains(p._status.text, "Scoopie")
	assert_string_contains(p._help.text, "Start the line in Bot Fabricator.")
	assert_eq((p._status.text + p._help.text).count("You still need 1 part."), 1)
	f.set_protected_funds(false)
	p.refresh()
	assert_false(p._help.text.contains("You still need"))
	assert_string_contains(p._help.text, "Start the line in Bot Fabricator.")
	f.set_paused(false)
	p.refresh()
	assert_eq(p._help.text, "Unpaid. Cancel before assembly starts.")
	f.set_protected_funds(true)
	f.tick(f.build_seconds())
	p.refresh()
	assert_false(p._assembly.visible)
	assert_string_contains(p._status.text, "You still need 1 part.")
	assert_false(p._help.text.contains("You still need"), "show the missing amount once")
	assert_eq(f.queue(), ["haulbug"])
	await wait_process_frames(2)


func test_empty_wallet_explains_auto_start_for_mix_and_priority() -> void:
	var f := _verdance_fab()
	_give(0.0, 0.0)
	f.set_paused(false)
	var p := FabricatorPanel.new()
	p.fab = f
	add_child_autofree(p)
	assert_string_contains(p._help.text, "Keep cleaning")
	assert_string_contains(p._status.text, "You still need")
	assert_false(p._progress.visible)
	assert_true(f.prioritize("haulbug"))
	var priority := FabricatorPanel.Priority.new(f)
	add_child_autofree(priority)
	assert_string_contains(priority._help.text, "starts automatically")
	f.set_paused(true)
	p.refresh()
	priority.refresh()
	assert_false(p._help.text.contains("starts automatically"))
	assert_false(priority._help.text.contains("starts automatically"))
	assert_string_contains(priority._help.text, "Start the line in Bot Fabricator.")
	assert_string_contains(priority._help.text, f.order_shortfall("haulbug"))
	f.set_paused(false)
	f.set_protected_funds(false)
	p.refresh()
	assert_string_contains(p._help.text, "starts automatically")
	assert_false(p._help.text.contains("reserve"))
	_give(400.0, 40.0)
	f.tick(0.2)
	p.refresh()
	assert_false(p._help.text.contains("starts automatically"))
	assert_true(p._progress.visible)
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)
	await wait_process_frames(2)


func test_queued_order_explains_automatic_restart_after_a_paid_print_and_continue() -> void:
	var f := _verdance_fab()
	var keep := f.reserve()
	var arm := f.upgrade_cost()
	var driver := BotFabricator.robot_cost("haulbug", f.planet_id)
	var cleaner := BotFabricator.robot_cost("scoopie", f.planet_id)
	_give(keep.cubes + arm.cubes + cleaner.cubes + driver.cubes,
		keep.parts + arm.parts + cleaner.parts + driver.parts - 1)
	f.set_paused(false)
	f.tick(f.build_seconds() * 0.5)
	assert_true(f.prioritize("haulbug"))
	assert_true(f.upgrade(), "a manual arm purchase leaves the next order one Part short")
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	watch_signals(EventBus)
	var panel := FabricatorPanel.new()
	panel.fab = f
	add_child_autofree(panel)
	var restart := tr("Building resumes automatically when the reserve is safe.")
	assert_true(panel._receipt.visible)
	assert_string_contains(panel._status.text, "Scoopie")
	assert_false(panel._help.text.contains(restart), "the paid print is still running")
	f.tick(f.build_seconds() * 0.5)
	f.tick(0.1)
	panel.refresh()
	assert_eq(f.built_count(), 1)
	assert_signal_not_emitted(EventBus, "fabricator_order_paid")
	assert_eq(f.queue(), ["haulbug"])
	assert_false(panel._receipt.visible)
	assert_string_contains(panel._status.text, "You still need 1 part.")
	assert_eq(panel._help.text, restart)
	GameState.add_currency("parts", BigNum.from_float(1))
	f.tick(0.1)
	panel.refresh()
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1)
	assert_true(panel._receipt.visible)
	assert_string_contains(panel._status.text, "Haul Bug")
	assert_false(panel._help.text.contains(restart))
	for id: String in keep:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(keep[id]), 0.001)
	await wait_process_frames(2)


func test_both_fabricator_menus_quote_only_the_price_but_protect_the_reserve() -> void:
	var f := _verdance_fab()
	var cost := BotFabricator.robot_cost("haulbug", f.planet_id)
	var keep := f.reserve()
	_give(keep.cubes + cost.cubes, keep.parts + cost.parts - 1)
	var mix := FabricatorPanel.new()
	mix.fab = f
	add_child_autofree(mix)
	var priority := FabricatorPanel.Priority.new(f)
	add_child_autofree(priority)
	for protected: bool in [true, false, true]:
		f.set_protected_funds(protected)
		mix.refresh()
		priority.refresh()
		assert_false(priority._buttons.haulbug.disabled, "unpaid orders can still queue")
		for row: BenchKit.CostRow in [mix._costs.haulbug, priority._prices.haulbug]:
			assert_eq(row.get_child(1).text, Currencies.exact_text(cost.cubes))
			assert_eq(row.get_child(4).text, Currencies.exact_text(cost.parts))
			assert_eq(row.get_child(1).get_theme_color("font_color"), BenchKit.OK)
			assert_eq(row.get_child(4).get_theme_color("font_color"), BenchKit.SHORT if protected else BenchKit.OK)
	assert_false(f._pay_robot("haulbug"))
	_give(keep.cubes + cost.cubes, keep.parts + cost.parts)
	mix.refresh()
	priority.refresh()
	for row: BenchKit.CostRow in [mix._costs.haulbug, priority._prices.haulbug]:
		assert_eq(row.get_child(4).get_theme_color("font_color"), BenchKit.OK)
	assert_true(f._pay_robot("haulbug"))
	for id: String in keep:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(keep[id]), 0.001)
	await wait_process_frames(2)


func test_mix_explains_an_unpaid_override_before_income_can_pay_it(zero_share: bool = use_parameters([true, false])) -> void:
	var f := _verdance_fab()
	var jobs := {"haulbug": true}
	f.work_fn = func(id: String) -> bool: return jobs.get(id, false)
	var cost := BotFabricator.robot_cost("haulbug", f.planet_id)
	var keep := f.reserve()
	_give(keep.cubes + cost.cubes, keep.parts + cost.parts - 1)
	assert_true(f.prioritize("haulbug"))
	f.set_paused(false)
	var panel := FabricatorPanel.new()
	panel.fab = f
	add_child_autofree(panel)
	assert_eq(panel._help.text, tr("Building resumes automatically when the reserve is safe."))
	if zero_share:
		f.set_weight("haulbug", 0)
	else:
		jobs.haulbug = false
	f.tick(2.1)
	panel.refresh()
	assert_string_contains(panel._status.text, "You still need 1 part.")
	assert_eq(panel._help.text, tr("One order ahead of the mix. Cancel it under Build next before work starts."))
	assert_eq(f.queue(), ["haulbug"])
	var priority := FabricatorPanel.Priority.new(f)
	add_child_autofree(priority)
	priority._buttons.haulbug.pressed.emit()
	assert_true(f.queue().is_empty())
	GameState.add_currency("parts", BigNum.from_float(1))
	f.tick(2.1)
	panel.refresh()
	assert_false(panel._receipt.visible, "no job eligible in the automatic mix")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), keep.cubes + cost.cubes, 0.001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), keep.parts + cost.parts, 0.001)
	await wait_process_frames(2)


func test_unpaid_order_stays_removable_if_a_hire_or_last_bale_changes_the_plan() -> void:
	var f := _verdance_fab()
	var jobs := {"haulbug": true}
	f.work_fn = func(id: String) -> bool: return jobs.get(id, false)
	_give(0, 0)
	var panel := FabricatorPanel.Priority.new(f)
	add_child_autofree(panel)
	var price := panel._prices.haulbug
	var before := price._sig
	panel._buttons.haulbug.pressed.emit()
	f.set_paused(false)
	panel.refresh()
	assert_true(panel._reserve_row.visible)
	assert_eq(panel._funds.accessibility_name, Currencies.cost_text(f.reserve(), 1.0, true))
	assert_string_contains(panel._status.text, "You still need")
	f.set_protected_funds(false)
	panel.refresh()
	assert_false(panel._reserve_row.visible)
	f.set_paused(true)
	f.set_protected_funds(true)
	_give(1e7, 1e6)
	jobs.haulbug = false
	f.tick(2.1)
	panel.refresh()
	assert_ne(before, price._sig, "prices react to crew earnings")
	assert_string_contains(panel._help.text, tr("This order will still build even if no jobs remain."))
	f.cap = f.fleet_size()
	panel.refresh()
	assert_string_contains(panel._help.text, tr("No room for more robots."))
	assert_false(panel._help.text.contains(tr("Start the line in Bot Fabricator.")))
	assert_false(panel._buttons.haulbug.disabled)
	panel._last_press = -10000
	panel._buttons.haulbug.pressed.emit()
	assert_true(f.queue().is_empty())
	assert_eq(GameState.get_currency("cubes").to_float(), 1e7)
	assert_eq(GameState.get_currency("parts").to_float(), 1e6)
	await wait_process_frames(2)  # Old price controls are freed at the end of the frame.


func test_build_next_estimates_open_bays_without_moving_or_paying_for_workers() -> void:
	var orbit := GameState.orbit
	GameState.orbit = {"bot_bays": {"7": true}}
	var f := _verdance_fab()
	var crew := _crew()
	var sites := [{"cell": 100}]
	for i: int in range(1, 8):
		sites.append({"cell": 300 + i})
	HubPlan.state(7).woken = true
	crew.spawn("scoopie", 0, 307, 307)
	var calls := []
	f.route_fn = func(kind: String) -> int:
		calls.append(kind)
		return f.route_now(crew, sites, kind)
	_give(2000, 200)
	var panel := FabricatorPanel.Priority.new(f)
	add_child_autofree(panel)
	var driver := panel._buttons.haulbug
	var gantry := HubPlan.hub_name("verdance", 7)
	assert_true(panel._names.haulbug.text.ends_with("→  " + gantry))
	assert_true(driver.accessibility_name.contains(gantry))
	for i in 10:
		panel.refresh()
	assert_eq(calls.count("haulbug"), 1, "a UI refresh reuses the existing survey")
	assert_true(f.queue().is_empty())
	assert_eq(crew.units.size(), 1)
	assert_eq(GameState.get_currency("parts").to_float(), 200.0)
	driver.pressed.emit()
	assert_true(panel._names.haulbug.text.contains(gantry))
	assert_false(panel._names.scoopie.text.contains("→"), "other rows cannot be ordered while waiting")
	GameState.orbit.bot_bays.clear()
	f.tick(2.1)
	panel.refresh()
	assert_true(panel._names.haulbug.text.ends_with("→  " + HubPlan.hub_name("verdance", 0)))
	assert_eq(f.queue(), ["haulbug"], "an estimate never reserves an assignment")
	assert_eq(GameState.get_currency("cubes").to_float(), 2000.0)
	GameState.orbit = orbit


func test_receipt_stays_with_paid_worker_during_a_route_change() -> void:
	var f := _verdance_fab()
	var st := BotFabricator.state("verdance")
	st.cur = "scoopie"
	st.t = 0.35
	st.paid = {"cubes": 137, "parts": 29}
	st.queue = ["haulbug"]
	var route := {"scoopie": 0, "haulbug": 7}
	f.route_fn = func(id: String) -> int: return route[id]
	_give(0, 0)
	var mix := FabricatorPanel.new()
	mix.fab = f
	add_child_autofree(mix)
	var priority := FabricatorPanel.Priority.new(f)
	add_child_autofree(priority)
	for panel: Variant in [mix, priority]:
		var slip: FabricatorPanel.Receipt = panel._receipt
		assert_true(slip.visible)
		assert_eq(slip.price.get_child(1).text, "137")
		assert_eq(slip.price.get_child(4).text, "29")
		assert_eq(slip.price.get_child(1).get_theme_color("font_color"), BenchKit.OK)
		assert_string_contains(slip.route.text, HubPlan.hub_name("verdance", 0))
		assert_false(slip.route.text.contains(HubPlan.hub_name("verdance", 7)))
	route.scoopie = 7
	f.tick(2.1)
	for panel: Variant in [mix, priority]:
		panel.refresh()
		assert_string_contains(panel._receipt.route.text, HubPlan.hub_name("verdance", 7))
	assert_eq(st.cur, "scoopie")
	assert_eq(st.t, 0.35)
	assert_eq(st.queue, ["haulbug"])
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	f.set_paused(false)
	f.tick(f.build_seconds())
	for panel: Variant in [mix, priority]:
		panel.refresh()
		assert_false(panel._receipt.visible, "an unpaid request gets no receipt")
	await wait_process_frames(2)


func test_stalled_bales_cannot_trigger_a_driver_payment_until_retry() -> void:
	var crew := _crew()
	crew.cells.junk.fill(0.0)
	var driver := crew.spawn("haulbug", 0, 100)
	crew.tick(crew.far_every)  # Finish the first job search before adding the loads.
	for id: int in [1, 2]:
		crew.bales.append({"id": id, "cell": 100, "claimed": "", "value": 10.0})
	var f := _attached_verdance_fab(crew)
	f.set_mix({"haulbug": 1})
	f.set_protected_funds(true)
	_give(0.0, 0.0)
	f.tick(0.1)
	assert_eq(f.upcoming(1), ["haulbug"], "one idle driver cannot cover both bales")
	crew._skip[100] = crew._t + SphereCrew.SKIP_S
	var keep := f.reserve()
	var price := BotFabricator.robot_cost("haulbug", "verdance")
	_give(keep.cubes + price.cubes, keep.parts + price.parts)
	watch_signals(EventBus)
	f.tick(0.1)  # The cached preview still has an order.
	assert_true(f.upcoming(1).is_empty())
	crew.tick(SphereCrew.SKIP_S)
	f.tick(SphereCrew.SKIP_S)
	assert_eq(driver.bale, -1)
	assert_eq(crew.bales_waiting(100), 0, "the retry deadline itself is still blocked")
	assert_signal_not_emitted(EventBus, "fabricator_order_paid")
	for id: String in keep:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(keep[id] + price[id]), 0.001)
	crew.tick(0.1)
	f.tick(2.1)
	assert_signal_emitted_with_parameters(EventBus, "fabricator_order_paid", ["haulbug", price])
	for id: String in keep:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(keep[id]), 0.001)


## F239 found the paid order could spill into a whole extra tick at 1 Hz.
## Check both clocks one tick before, exactly on, and after the deadline.
func test_assembly_deadlines(hz: int = use_parameters([1, 10, 30, 60, 120])) -> void:
	var f := _verdance_fab()
	f.set_paused(false)
	f.set_protected_funds(false)
	f.set_mix({"scoopie": 1})
	var workers := []
	f.count_fn = func() -> int: return workers.size()
	f.spawn_fn = func(id: String, _tier: int) -> bool:
		workers.append(id)
		return true
	_give(1e5, 1e4)
	var dt := 1.0 / hz
	for tick in range(roundi(f.build_seconds() * hz) - 1):
		f.tick(dt)
	assert_true(workers.is_empty())
	var paid := GameState.get_currency("cubes").to_float()
	f.tick(dt)
	assert_eq(workers, ["scoopie"], "automatic delivery at %d Hz" % hz)
	assert_eq(GameState.get_currency("cubes").to_float(), paid)
	f.set_paused(true)
	f.tick(dt)
	assert_eq(workers.size(), 1)

	var fleet: SphereFleet = autofree(SphereFleet.new())
	var order := {"type": "scoopie", "left": SphereFleet.ASSEMBLY_SECONDS}
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = {BotBay.HOME: order}
	for tick in range(roundi(SphereFleet.ASSEMBLY_SECONDS * hz) - 1):
		fleet.advance_orders(dt)
	assert_gt(float(order.left), 0.0)
	fleet.advance_orders(dt)
	assert_eq(float(order.left), 0.0, "manual Bay at %d Hz" % hz)
	fleet.advance_orders(dt)
	assert_true(is_same(fleet.bay_orders().get(BotBay.HOME), order), "still awaiting manual release")
