extends GutTest
## Bale automation: station building/costs, auto-route, auto-baler pressing, recycler payout,
## the robot dump hook and the station upgrades.

var _cur: Dictionary
var _world: Dictionary
var _stats: Dictionary
var _ups: Dictionary
var _flags: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_world = GameState.world
	_stats = GameState.stats.duplicate(true)
	_ups = GameState.upgrades.duplicate()
	_flags = GameState.flags.duplicate(true)
	GameState.flags = {}
	for id: String in ["conveyor", "auto_baler", "recycler"]:
		Research.grant(id)  # stations are research-gated (Stations.block_reason)
	GameState.currencies = {}
	GameState.world = {}
	GameState.upgrades = {}


func after_each() -> void:
	GameState.currencies = _cur
	GameState.world = _world
	GameState.stats = _stats
	GameState.upgrades = _ups
	GameState.flags = _flags


func _rich() -> void:
	for k: String in Currencies.IDS:  # [money]
		GameState.add_currency(k, BigNum.from_float(1.0e6))


func _stations() -> Stations:
	var s := Stations.new()
	add_child_autofree(s)
	return s


func _bale(fill: float = 0.9, dominant: String = "metal") -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(40.0), {"fill": fill, "volume": fill * 12.0, "dominant": dominant, "colors": [Color(0.5, 0.5, 0.5)]})
	add_child_autofree(c)
	return c


func test_conveyor_costs_parts() -> void:
	var s := _stations()
	GameState.add_currency("cubes", BigNum.from_float(10000))
	assert_false(s.build("conveyor"), "needs parts")
	GameState.add_currency("parts", BigNum.from_float(100))
	assert_true(s.build("conveyor"))
	assert_true(s.built("conveyor"))
	assert_true(GameState.world["stations"]["conveyor"])
	assert_lt(GameState.get_currency("cubes").to_float(), 10000.0)
	assert_false(s.build("conveyor"), "only once")


## The base level is asked for by the research (data/research.json), not a second time by the build.
func test_a_researched_recycler_builds_at_any_base_level() -> void:
	var s := _stations()
	_rich()
	assert_eq(HubBuilds.base_level("recycler"), 4)
	assert_eq(s.block_reason("recycler"), "")
	assert_true(s.build("recycler"))
	assert_not_null(s.recycler)


func test_auto_route_every_nth() -> void:
	var s := _stations()
	assert_eq(s.next_route(), "depot", "no recycler: always the scale")
	_rich()
	GameState.world["hub_level"] = 2
	s.build("recycler")
	assert_eq(s.next_route(), "depot", "route off by default")
	s.cycle_route()
	assert_eq(s.route_n, 4)
	var to_rec: int = 0
	for i: int in 8:
		if s.next_route() == "recycler":
			to_rec += 1
	assert_eq(to_rec, 2)
	s.cycle_route()
	s.cycle_route()
	assert_eq(s.route_n, 1)
	assert_eq(s.next_route(), "recycler")
	s.cycle_route()
	assert_eq(s.route_n, 0, "wraps back to off")


func test_a_blocked_belt_does_not_advance_auto_route(dest: String = use_parameters(["depot", "recycler"])) -> void:
	var before := 1 if dest == "depot" else 3
	GameState.world["stations"] = {"conveyor": true, "recycler": true, "route_n": 4, "route_count": before}
	var s := _stations()
	var belt := s.conveyor
	var line: Conveyor.Line = belt.lines[dest]
	var previous := _bale()
	previous.claimed = true
	previous.set_carried(true)
	line.items.append({"cube": previous, "s": 0.0})
	var waiting := _bale()
	waiting.global_position = belt.to_global(belt.hopper_pos() + Vector3.UP * 0.5)
	for i: int in 3:
		belt._try_feed()
		assert_eq(s.route_count, before)
		assert_null(belt._pending)
		assert_false(waiting.claimed)
	line.items[0]["s"] = 2.0
	belt._try_feed()
	assert_eq(belt._pending, waiting)
	assert_eq(belt._pending_dest, dest)
	assert_eq(s.route_count, before + 1)


func _continue_stations(s: Stations) -> Stations:
	s.persist_save()
	GameState.world["stations"] = JSON.parse_string(JSON.stringify(s.state()))
	s.remove_from_group("stations")
	s.process_mode = Node.PROCESS_MODE_DISABLED
	return _stations()


func test_continue_keeps_both_belts_turntable_and_recycler_in_their_assigned_routes() -> void:
	GameState.world["stations"] = {"conveyor": true, "recycler": true, "route_n": 2, "route_count": 3}
	var s := _stations()
	var belt := s.conveyor
	for dest: String in ["depot", "recycler"]:
		var c := JunkCube.create(BigNum.from_float(12.0 if dest == "depot" else 16.0), {"dominant": "glass"})
		belt.add_child(c)
		c.claimed = true
		c.set_carried(true)
		if dest == "depot":
			c.set_meta("crew_delivery", true)
		var line: Conveyor.Line = belt.lines[dest]
		line.items.append({"cube": c, "s": 1.75})
	var queued := JunkCube.create(BigNum.from_float(20.0), {"dominant": "metal"})
	s.recycler.add_child(queued)
	s.recycler.feed(queued)
	var pending := JunkCube.create(BigNum.from_float(24.0), {"dominant": "plastic"})
	s.add_child(pending)
	pending.set_meta("crew_delivery", true)
	pending.position = belt.hopper_pos() + Vector3.UP * 0.5
	belt._try_feed()
	assert_eq(belt._pending, pending)
	assert_eq(s.route_count, 4)
	assert_eq(belt._pending_dest, "recycler")
	var restored := _continue_stations(s)
	var cv := restored.conveyor
	assert_eq(restored.route_count, 4)
	assert_eq(restored.next_route(false), "depot", "the next new arrival is the fifth bale")
	for dest: String in ["depot", "recycler"]:
		var line: Conveyor.Line = cv.lines[dest]
		assert_eq(line.items.size(), 1)
		if line.items.is_empty():
			return
		var c: JunkCube = line.items[0].cube
		assert_true(c.claimed and c.carried)
		assert_eq(c.value.to_float(), 12.0 if dest == "depot" else 16.0)
		assert_eq(c.has_meta("crew_delivery"), dest == "depot")
		assert_eq(line.items[0].s, 1.75)
	assert_not_null(cv._pending)
	assert_eq(restored.recycler.queue.size(), 1)
	if not cv._pending or restored.recycler.queue.is_empty():
		return
	assert_eq(cv._pending_dest, "recycler")
	assert_true(cv._pending.has_meta("crew_delivery"))
	assert_eq(cv._pending.value.to_float(), 24.0)
	assert_eq(restored.recycler.queue[0].value.to_float(), 20.0)
	restored.persist_save()
	assert_eq(restored.state().held.size(), 4, "a second save keeps every unpaid bale once")
	assert_eq(restored.route_count, 4)
	assert_true(GameState.get_currency("cubes").is_zero())
	assert_true(GameState.get_currency("parts").is_zero())


func test_continue_near_the_end_of_a_full_recycler_queue_opens_one_slot_after_one_payout() -> void:
	# A previous save has the assigned queue but no processing timers.
	var held := []
	for value: int in [8, 12, 16]:
		held.append({"value": value, "recycler_queue": true, "dominant": "metal", "volume": 10.0})
	held.append({"value": 20, "belt_to": "recycler", "belt_m": 100.0, "crew_delivery": true,
		"dominant": "metal", "volume": 10.0})
	GameState.world["stations"] = {"conveyor": true, "recycler": true, "route_n": 2, "route_count": 8, "held": held}
	var s := _stations()
	var before := float(GameState.stats.get("bales_recycled", 0.0))
	var duration := float(s.def("recycler").process_time)
	assert_null(s.recycler._cur)
	s.recycler._physics_process(duration - 0.05)
	assert_true(GameState.get_currency("cubes").is_zero())
	var restored := _continue_stations(s)
	var r := restored.recycler
	var line: Conveyor.Line = restored.conveyor.lines["recycler"]
	assert_eq(r.queue.size(), Recycler.MAX_QUEUE)
	assert_false(r.can_feed())
	assert_not_null(r._cur)
	if not r._cur:
		return
	assert_eq(r._cur, r.queue[0])
	assert_almost_eq(r._t, duration - 0.05, 0.0001)
	assert_almost_eq(r._cur.scale.x, s.recycler._cur.scale.x, 0.001)
	assert_false(r._cur.has_meta("arriving"))
	restored.conveyor._advance(line, 1.0, 0.02)
	assert_eq(line.items.size(), 1, "the fourth bale must wait")
	r._physics_process(0.02)
	assert_true(GameState.get_currency("parts").is_zero())
	assert_true(GameState.get_currency("cubes").is_zero())
	r._physics_process(0.04)
	assert_eq(float(GameState.stats.bales_recycled), before + 1.0)
	assert_eq(r.queue.size(), 2)
	var first_parts := GameState.get_currency("parts").to_float()
	assert_gt(first_parts, 0.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 2.0, 0.001)
	restored.conveyor._advance(line, 1.0, 0.02)
	assert_true(line.items.is_empty())
	assert_eq(r.queue.size(), Recycler.MAX_QUEUE)
	assert_eq(restored.route_count, 8)
	# Save again before the second bale starts, with the fourth arriving.
	var resumed := _continue_stations(restored)
	r = resumed.recycler
	assert_null(r._cur)
	assert_eq(r.queue.size(), 3)
	assert_true(r.queue.back().has_meta("crew_delivery"))
	assert_eq(GameState.get_currency("parts").to_float(), first_parts)
	for value: int in [12, 16, 20]:
		r._physics_process(duration - 0.05)
		assert_not_null(r._cur)
		if not r._cur:
			return
		assert_eq(r._cur.value.to_float(), float(value))
		r._physics_process(0.06)
	assert_true(r.queue.is_empty())
	assert_eq(float(GameState.stats.bales_recycled), before + 4.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 14.0, 0.001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), first_parts * 4.0, 0.001)
	assert_eq(resumed.route_count, 8)


class LaunchYard extends Node:
	var launching := true


func test_no_machine_advances_after_the_departure_save_and_a_cancel_resumes_once() -> void:
	GameState.world["stations"] = {"conveyor": true, "baler": {}, "recycler": true, "held": [
		{"value": 8, "recycler_queue": true, "recycler_elapsed_s": 100.0}]}
	var s := _stations()
	var yard := LaunchYard.new()
	add_child_autofree(yard)
	s.world = yard
	s.baler.accept({"metal": 15.0}, Vector3.ZERO)
	s.baler._start_press()
	for machine: Node in [s.baler, s.conveyor, s.recycler]:
		machine._physics_process(0.1)
	assert_eq(s.baler.press_progress(), 0.0)
	assert_eq(s.conveyor.distance, 0.0)
	assert_eq(s.recycler.queue.size(), 1)
	assert_true(GameState.get_currency("cubes").is_zero())
	assert_true(GameState.get_currency("parts").is_zero())
	yard.launching = false
	var previous := Loader.active
	Loader.active = true
	for i in 80:
		for machine: Node in [s.baler, s.conveyor, s.recycler]:
			machine._physics_process(0.1)
	Loader.active = previous
	assert_eq(s.baler.press_progress(), 0.0)
	assert_eq(s.conveyor.distance, 0.0)
	assert_eq(s.recycler.queue.size(), 1, "even an overdue load waits for the yard to appear")
	assert_true(GameState.get_currency("cubes").is_zero())
	assert_true(GameState.get_currency("parts").is_zero())
	for machine: Node in [s.baler, s.conveyor, s.recycler]:
		machine._physics_process(0.1)
		machine._physics_process(0.1)
	assert_gt(s.baler.press_progress(), 0.0)
	assert_gt(s.conveyor.distance, 0.0)
	assert_true(s.recycler.queue.is_empty())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 2.0, 0.001)


func test_a_saved_recycler_timer_past_the_current_duration_waits_for_play_to_pay() -> void:
	GameState.world["stations"] = {"recycler": true, "held": [
		{"value": 8, "recycler_queue": true, "recycler_elapsed_s": 100.0}]}
	var s := _stations()
	assert_eq(s.recycler._t, float(s.def("recycler").process_time))
	s = _continue_stations(s)
	assert_true(GameState.get_currency("cubes").is_zero())
	assert_true(GameState.get_currency("parts").is_zero())
	s.recycler._physics_process(0.01)
	assert_true(s.recycler.queue.is_empty())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 2.0, 0.001)


func test_recycler_destroys_bale_and_pays_parts() -> void:
	var s := _stations()
	_rich()
	GameState.world["hub_level"] = 2
	s.build("recycler")
	var parts0: float = GameState.get_currency("parts").to_float()
	var c := _bale(1.0, "metal")
	var kg: float = c.mass
	var got: Dictionary = s.recycler.recycle(c)
	assert_gt(float(got["parts"]), 0.0)
	assert_almost_eq(GameState.get_currency("parts").to_float() - parts0, float(got["parts"]), 1.0)  # [v10pace] Parts are whole; the rest is carried
	assert_eq(float(GameState.stats.get("bales_recycled", 0.0)), float(_stats.get("bales_recycled", 0.0)) + 1.0)
	assert_almost_eq(float(GameState.stats.get("junk_destroyed_kg", 0.0)) - float(_stats.get("junk_destroyed_kg", 0.0)), kg, 0.01)
	assert_true(c.is_queued_for_deletion(), "gone for good")
	# Recycling beats the scoop salvage rate for the same junk by a wide margin.
	var scoop_rate: float = 12.0 * 0.5 * 0.3
	assert_gt(float(got["parts"]), scoop_rate * 2.0)


func test_recycler_yield_upgrade() -> void:
	var s := _stations()
	_rich()
	GameState.world["hub_level"] = 2
	s.build("recycler")
	var base: Dictionary = s.recycler.recycle(_bale(1.0, "plastic"))
	GameState.upgrades["recycler_yield"] = 4
	var up: Dictionary = s.recycler.recycle(_bale(1.0, "plastic"))
	assert_gt(float(up["parts"]), float(base["parts"]))


func test_upgrade_multipliers() -> void:
	assert_almost_eq(Stations.belt_mult(), 1.0, 0.001)
	assert_almost_eq(Stations.baler_mult(), 1.0, 0.001)
	GameState.upgrades["belt_speed"] = 2
	GameState.upgrades["baler_speed"] = 1
	assert_gt(Stations.belt_mult(), 1.0)
	assert_gt(Stations.baler_mult(), 1.0)
	assert_eq(str(Economy.upgrade_defs["recycler_yield"]["tab"]), "hub")


func test_build_list_enters_controls_and_previews_routes_without_sending_a_bale() -> void:
	GameState.world = {"hub_level": 2, "stations": {"conveyor": true, "recycler": true, "route_n": 4, "route_count": 2}}
	var stations := _stations()
	_rich()
	var menu := ListDetail.new()
	menu.modules = true
	menu.categories = BenchLists.UPGRADE_CATS
	menu.provider = func() -> Array: return BenchLists.upgrades(stations)
	menu.size = Vector2(728, 380)
	add_child_autofree(menu)
	assert_true(menu.select_id("stations_ctl"))
	var panel := menu._d_custom as StationsPanel
	var row: Button = menu._rows["stations_ctl"]
	row.grab_focus()
	row.pressed.emit()
	assert_eq(get_viewport().gui_get_focus_owner(), panel._route_btn)
	assert_eq(stations.route_count, 2)
	assert_string_contains(panel._next.text, "3 / 4")
	assert_string_contains(panel._next.text, tr("Depot"))
	assert_eq(stations.next_route(), "depot")
	menu.refresh()
	assert_string_contains(panel._next.text, "4 / 4")
	assert_string_contains(panel._next.text, tr("Recycler"))
	assert_eq(stations.route_count, 3)
	panel._route_btn.pressed.emit()
	assert_eq(stations.route_n, 2)
	assert_eq(stations.route_count, 0)
	assert_string_contains(panel._next.text, "1 / 2")
	assert_eq(panel._route_btn.get_node(panel._route_btn.focus_neighbor_left), row)
	assert_eq(panel._route_btn.get_node(panel._route_btn.focus_neighbor_bottom), panel._cards[0]._btn1)
	for i in 4:
		await get_tree().process_frame
	var pane := menu._detail.get_parent() as ScrollContainer
	for item: Control in [panel, panel._route_btn, panel._cards[0], panel._cards[1], panel._cards[2]]:
		assert_lte(item.size.x, pane.size.x, "a machine can scroll vertically without widening the detail pane")
	panel._route_btn.pressed.emit()
	assert_false(panel._next.visible, "all bales now go to one machine")


func test_bale_station_cards_quote_and_charge_the_exact_local_max() -> void:
	var stations := _stations()
	_rich()
	GameState.world["hub_level"] = 2
	for machine: String in ["conveyor", "auto_baler", "recycler"]:
		assert_true(stations.build(machine))
	var panel: StationsPanel
	for entry: Dictionary in BenchLists.upgrades(stations):
		if entry.id == "stations_ctl":
			panel = entry.custom.call(stations) as StationsPanel
	assert_not_null(panel)
	if not panel:
		return
	var old := PlanetCfg.current
	PlanetCfg.current = "ochre"
	add_child_autofree(panel)
	assert_eq(panel._cards.size(), 3)
	for card: UpgradeCard in panel._cards:
		var id := card.upgrade_id
		var cap := Economy.upgrade_max(id)
		var total := Currencies.price_units(Economy.cost_for_n(id, cap).to_float())
		assert_true(card._btnmax.is_visible_in_tree(), id)
		GameState.currencies["cubes"] = BigNum.from_float(total - 1.0)
		panel.refresh()
		var lower := Economy.cost_for_n(id, cap - 1).to_float()
		assert_string_contains(card._btnmax.tooltip_text, Currencies.cost_text({"cubes": lower}, 1.0, true))
		GameState.currencies["cubes"] = BigNum.from_float(total)
		panel.refresh()
		assert_false(card._btn1.disabled)
		assert_false(card._btnmax.disabled)
		assert_string_contains(card._btnmax.tooltip_text, Currencies.cost_text({"cubes": total}, 1.0, true))
		card._btnmax.pressed.emit()
		assert_eq(GameState.level_of(id), cap)
		assert_true(GameState.get_currency("cubes").is_zero())
		for other: UpgradeCard in panel._cards:
			assert_true(other._btnmax.disabled, other.upgrade_id + " must refresh its own quote")
			assert_true(other._btn1.disabled)
	PlanetCfg.current = old


class MovingFrontier extends Stations:
	var target := Vector3(25.0, 0.0, 6.0)
	var scans := 0

	func frontier_pos() -> Vector3:
		scans += 1
		return target


func test_frontier_move_charges_once_and_rechecks_the_preview_before_payment() -> void:
	var s := MovingFrontier.new()
	add_child_autofree(s)
	_rich()
	assert_true(s.build("auto_baler"))
	var panel := StationsPanel.new()
	panel.compact = true
	add_child_autofree(panel)
	var fee := float(s.def("auto_baler").relocate_cost.cubes)
	var balance := GameState.get_currency("cubes").to_float()
	for i in 4:
		panel.refresh()
	assert_eq(s.scans, 1, "the preview reuses the placement scan")
	assert_true(panel._relocate.disabled)
	assert_eq(panel._relocate.text, tr("Already at the frontier"))
	assert_false(s.relocate_baler())
	assert_eq(GameState.get_currency("cubes").to_float(), balance)
	var first := s.target
	s.target += Vector3.RIGHT * 12.0
	s._frontier_until = 0
	panel.refresh()
	assert_false(panel._relocate.disabled)
	s.target = first
	panel._relocate.pressed.emit()
	assert_eq(GameState.get_currency("cubes").to_float(), balance, "the frontier returned before the click")
	assert_true(panel._relocate.disabled)
	s.target += Vector3.RIGHT * 12.0
	s._frontier_until = 0
	panel.refresh()
	panel._relocate.pressed.emit()
	assert_eq(s.baler.position.x, s.target.x)
	assert_true(panel._relocate.disabled)
	assert_false(s.relocate_baler())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), balance - fee, 0.001)


func test_ground_seating_does_not_make_the_same_frontier_a_paid_move() -> void:
	var radius := JunkCube.planet_radius
	JunkCube.planet_radius = 1840.0
	GameState.world["stations"] = {"baler": {"pos": [240.0, 0.0]}}
	var s := MovingFrontier.new()
	s.target = Vector3.RIGHT * 240.0
	s.position = Vector3.UP * JunkCube.planet_radius
	add_child_autofree(s)
	s.baler.global_position = s.to_global(s.target).normalized() * (JunkCube.planet_radius + 8.0)
	assert_true(s.baler_at_frontier())
	s.baler.position.x += 12.0
	assert_false(s.baler_at_frontier())
	JunkCube.planet_radius = radius


func test_auto_baler_presses_a_bale() -> void:
	var s := _stations()
	_rich()
	assert_true(s.build("auto_baler"))
	var b: AutoBaler = s.baler
	assert_true(b.is_in_group("baler_station"))
	b.accept({"metal": 9.0, "glass": 6.0}, Vector3.ZERO)
	assert_almost_eq(b.store_fill, 15.0, 0.001)
	b._start_press()
	assert_eq(b.phase, "press")
	assert_almost_eq(b.store_fill, 15.0 - b.bale_cap(), 0.001)
	b._press(b._dur * 0.5)
	assert_not_null(b._bale, "bale strapped at the bottom of the stroke")
	assert_gt(b._bale.value.to_float(), 0.0)
	b._press(b._dur * 0.6)
	assert_eq(b.phase, "idle")


func test_robot_dumps_into_baler() -> void:
	var s := _stations()
	_rich()
	s.build("auto_baler")
	var r := Robot.new()
	r.type_id = "scoopie"
	add_child_autofree(r)
	r.global_position = s.baler.global_position + Vector3(3, 0, 3)
	r.hopper.add("metal", 10.0)
	assert_true(Stations.claim_dump(r))
	assert_true(r.has_meta("dump_to"))
	r.global_position = s.baler.dump_point()
	Stations.dump_step(r)
	assert_true(r.hopper.is_empty())
	assert_false(r.has_meta("dump_to"))
	assert_almost_eq(s.baler.store_fill, 10.0, 0.001)
	r.hopper.add("metal", 10.0)
	r.global_position = s.baler.global_position + Vector3(200, 0, 0)
	assert_false(Stations.claim_dump(r), "out of service range: bale on the spot")


func test_haul_drop_prefers_closer_feeder() -> void:
	var s := _stations()
	var r := Node3D.new()
	add_child_autofree(r)
	var depot_pos := Vector3(0, 0, -1.8)
	r.global_position = Vector3(12, 0, -1)
	assert_eq(Stations.haul_drop(r, depot_pos), depot_pos, "no conveyor yet")
	_rich()
	s.build("conveyor")
	assert_eq(Stations.haul_drop(r, depot_pos), s.conveyor.hopper_pos())
	r.global_position = Vector3(-6, 0, 0)
	assert_eq(Stations.haul_drop(r, depot_pos), depot_pos)


func test_save_state_roundtrip() -> void:
	var s := _stations()
	_rich()
	s.build("auto_baler")
	s.baler.accept({"plastic": 5.0}, Vector3.ZERO)
	s.persist_save()
	var st: Dictionary = GameState.world["stations"]
	assert_true(st.has("baler"))
	s.remove_from_group("stations")
	var s2 := _stations()
	assert_not_null(s2.baler)
	assert_almost_eq(s2.baler.store_fill, 5.0, 0.001)


func test_hub_panel_shows_stations_section() -> void:
	var s := _stations()
	var hub := Hub.new()
	add_child_autofree(hub)
	var hp := HubPanel.new()
	hp.hub = hub
	add_child_autofree(hp)
	var sp: StationsPanel = null
	for c: Node in hp.find_children("*", "", true, false):  # [ui2] inside a card
		if c is StationsPanel:
			sp = c
	assert_not_null(sp)
	_rich()
	s.build("conveyor")
	hp.refresh()
	assert_true(sp.visible)
	# Refresh detaches the old yard rows and prices, then queues their deletion.
	# Allow one complete frame before GUT counts detached nodes.
	await get_tree().process_frame
	await get_tree().process_frame


func test_max_never_spends_income_that_arrives_after_the_quote() -> void:
	var s := _stations()
	_rich()
	assert_true(s.build("conveyor"))
	GameState.currencies["cubes"] = BigNum.from_float(809.0)
	var card := UpgradeCard.new("belt_speed")
	add_child_autofree(card)
	assert_false(card._btnmax.disabled)
	assert_string_contains(card._btnmax.tooltip_text, Currencies.cost_text({"cubes": 300.0}, 1.0, true))
	GameState.add_currency("cubes", BigNum.from_float(1.0))
	card._btnmax.pressed.emit()
	assert_eq(GameState.level_of("belt_speed"), 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 510.0, 0.001)
	assert_string_contains(card._btnmax.tooltip_text, Currencies.cost_text({"cubes": 510.0}, 1.0, true))
	card._btnmax.pressed.emit()
	assert_eq(GameState.level_of("belt_speed"), 2)
	assert_true(GameState.get_currency("cubes").is_zero())


func test_stale_max_refreshes_instead_of_buying_a_different_level() -> void:
	var s := _stations()
	_rich()
	assert_true(s.build("conveyor"))
	GameState.currencies["cubes"] = BigNum.from_float(810.0)
	var card := UpgradeCard.new("belt_speed")
	add_child_autofree(card)
	assert_eq(Economy.buy_upgrade("belt_speed", 1), 1)
	card._btnmax.pressed.emit()
	assert_eq(GameState.level_of("belt_speed"), 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 510.0, 0.001)
	assert_string_contains(card._btnmax.tooltip_text, Currencies.cost_text({"cubes": 510.0}, 1.0, true))


func test_max_quote_stays_put_during_a_controller_press() -> void:
	var pad := Settings.last_input_pad
	var s := _stations()
	_rich()
	assert_true(s.build("conveyor"))
	GameState.currencies["cubes"] = BigNum.from_float(809.0)
	var card := UpgradeCard.new("belt_speed")
	add_child_autofree(card)
	await wait_process_frames(2)
	card._btnmax.grab_focus()
	for down: bool in [true, false]:
		var edge := InputEventJoypadButton.new()
		edge.button_index = JOY_BUTTON_A
		edge.pressed = down
		get_viewport().push_input(edge, true)
		await wait_process_frames(2)
		if down:
			assert_true(card._btnmax.button_pressed)
			GameState.add_currency("cubes", BigNum.from_float(1.0))
			card.refresh()
			assert_string_contains(card._btnmax.tooltip_text, Currencies.cost_text({"cubes": 300.0}, 1.0, true))
	assert_eq(GameState.level_of("belt_speed"), 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 510.0, 0.001)
	assert_string_contains(card._btnmax.tooltip_text, Currencies.cost_text({"cubes": 510.0}, 1.0, true))
	Settings.last_input_pad = pad


func test_max_requotes_if_the_wallet_no_longer_covers_the_batch() -> void:
	var s := _stations()
	_rich()
	assert_true(s.build("conveyor"))
	GameState.currencies["cubes"] = BigNum.from_float(810.0)
	var card := UpgradeCard.new("belt_speed")
	add_child_autofree(card)
	assert_string_contains(card._btnmax.tooltip_text, Currencies.cost_text({"cubes": 810.0}, 1.0, true))
	assert_true(GameState.spend("cubes", BigNum.from_float(1.0)))
	card._btnmax.pressed.emit()
	assert_eq(GameState.level_of("belt_speed"), 0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 809.0, 0.001)
	assert_string_contains(card._btnmax.tooltip_text, Currencies.cost_text({"cubes": 300.0}, 1.0, true))


func test_a_paused_story_holds_the_hopper_the_press_and_an_overdue_recycler() -> void:
	var income := GameState._income_log
	GameState._income_log = []
	GameState.world["stations"] = {"conveyor": true, "baler": {}, "recycler": true, "held": [
		{"value": 8, "recycler_queue": true, "recycler_elapsed_s": 100.0}]}
	var s := _stations()
	var waiting := _bale()
	waiting.global_position = s.conveyor.to_global(s.conveyor.hopper_pos() + Vector3.UP * 0.5)
	s.baler.accept({"metal": s.baler.bale_cap()}, Vector3.ZERO)
	var pause := StoryPause.new()
	add_child_autofree(pause)
	pause.set_paused(true)
	for machine: Node in [s.baler, s.conveyor, s.recycler]:
		machine._physics_process(0.0)
	pause.set_paused(false)
	assert_false(waiting.claimed)
	assert_eq(s.baler.phase, "idle")
	assert_eq(s.recycler.queue.size(), 1)
	assert_true(GameState.get_currency("cubes").is_zero())
	assert_true(GameState.get_currency("parts").is_zero())
	for machine: Node in [s.baler, s.conveyor, s.recycler]:
		machine._physics_process(0.1)
		machine._physics_process(0.1)
	assert_eq(s.conveyor._pending, waiting)
	assert_eq(s.baler.phase, "press")
	assert_true(s.recycler.queue.is_empty())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 2.0, 0.001)
	GameState._income_log = income
