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


func test_recycler_needs_hub_level_2() -> void:
	var s := _stations()
	_rich()
	assert_string_starts_with(s.block_reason("recycler"), "Requires")
	assert_false(s.build("recycler"))
	GameState.world["hub_level"] = 2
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
	s.persist_save()
	GameState.world["stations"] = JSON.parse_string(JSON.stringify(s.state()))
	s.remove_from_group("stations")
	var restored := _stations()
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


func test_bale_station_cards_quote_and_charge_the_exact_local_max() -> void:
	var stations := _stations()
	_rich()
	GameState.world["hub_level"] = 2
	for machine: String in ["conveyor", "auto_baler", "recycler"]:
		assert_true(stations.build(machine))
	var panel: StationsPanel
	for entry: Dictionary in BenchLists.builds(stations):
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
