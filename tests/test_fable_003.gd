extends GutTest
## F003. A prepaid order that meets a hand hire, a missing Bay or a retired
## robot type in an older save still becomes exactly one robot or one refund.

const HireLedger := preload("res://systems/fable/f001/hire_ledger.gd")

var _g5: SphereGrid
var _t5: SphereTerrain
var _flags: Dictionary
var _stats: Dictionary
var _orbit: Dictionary
var _upgrades: Dictionary
var _profile: Dictionary
var _cur: Dictionary = {}


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_orbit = GameState.orbit
	_upgrades = GameState.upgrades.duplicate()
	_profile = CradleMode.profile.duplicate(true)
	for id: String in HireLedger.IDS:
		_cur[id] = GameState.get_currency(id).to_float()
	GameState.flags.erase("fabricator")
	GameState.flags.erase("whole_carry")


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.orbit = _orbit
	GameState.upgrades = _upgrades
	CradleMode.profile = _profile
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))
	assert_false(EventBus.is_blocking_signals())


func _give(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.currencies["parts"] = BigNum.from_float(parts)


func _wallet() -> Dictionary:
	return {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float()}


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


## The yard as the game wires it: BotFabricator.attach on a slice with a globe and a crew.
func _world(crew: SphereCrew) -> Node:
	var world = autofree(preload("res://scenes/slice.gd").new())
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	world.orbit = orbit
	orbit.crews = autofree(OrbitCrews.new())
	orbit.crews.crew = crew
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.spec = {"id": "verdance"}
	orbit.globe.grid = _g5
	orbit.globe.sites.append({"cell": 100})
	return world


## Continue: the save's JSON round trip and a new node on the same world.
func _continue(world: Node, cap: int) -> BotFabricator:
	var old := BotFabricator.of(world)
	if old:
		old.free()
	GameState.flags["fabricator"] = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	var f := BotFabricator.attach(world)
	f.set_process(false)
	f.only_types = ["scoopie", "haulbug"]
	f.cap = cap
	return f


## A Fabricator save from before receipts, the reserve switch and arms.
func _old_save(cur: String, t: float) -> Dictionary:
	GameState.flags["fabricator"] = {"verdance": {"built": true, "paused": false, "mix": {"scoopie": 3, "haulbug": 1, "seedling": 1},
		"queue": [], "made": {"scoopie": 2, "seedling": 1}, "cur": cur, "t": t}}
	return GameState.flags.fabricator.verdance


func test_an_old_order_for_a_retired_robot_is_delivered_once_as_a_scoopie(type: String = use_parameters(["seedling", "drip"])) -> void:
	var crew := _crew()
	var world := _world(crew)
	_old_save(type, 0.5)
	_give(0.0, 0.0)
	var f := _continue(world, 6)
	var st := BotFabricator.state("verdance")
	watch_signals(f)
	f.tick(f.build_seconds())
	f.tick(1.0)
	f = _continue(world, 6)
	f.tick(f.build_seconds())
	assert_eq(crew.robots().size(), 1, "one paid order, one robot")
	assert_eq(str(crew.robots()[0].type), "scoopie", "the crew's own rule for a retired type: it cleans")
	assert_eq(st.cur if GameState.flags.fabricator.verdance == st else GameState.flags.fabricator.verdance.cur, "")
	assert_eq(_wallet(), {"cubes": 0.0, "parts": 0.0}, "nothing more was charged and nothing came back")


func test_an_old_order_for_a_retired_robot_is_refunded_once_when_the_fleet_is_full() -> void:
	var crew := _crew()
	var world := _world(crew)
	_old_save("seedling", 1.0)
	_give(0.0, 0.0)
	crew.spawn("scoopie", 0, 100)
	var f := _continue(world, 1)
	watch_signals(EventBus)
	f.tick(1.0)
	var back := _wallet()
	assert_gt(float(back.cubes), 0.0)
	assert_eq(back, BotFabricator.robot_cost("scoopie", ""), "the old Scoopie price, as for any order from before receipts")
	var refunds: Array = get_signal_parameters(EventBus, "fabricator_order_refunded")
	assert_true(Economy.robots.has(str(refunds[0])), "the refund names a model the wallet display knows")
	for again: int in 3:
		f = _continue(world, 1)
		f.tick(f.build_seconds())
	assert_eq(_wallet(), back, "once")
	assert_eq(crew.robots().size(), 1)
	assert_signal_emit_count(EventBus, "fabricator_order_refunded", 1)


## Two yards, the far one with waiting bales, and a paid Haul Bug that is finished but held
## back because the restored drivers have not claimed their loads yet (as after Continue).
func _held_driver(far_bay: bool) -> Dictionary:
	GameState.orbit = {"bot_bays": {"1": true} if far_bay else {}}
	HubPlan.state(1).woken = true
	Research.grant("salvage_logic")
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
	for i: int in 5:
		crew.bales.append({"id": i + 1, "cell": far, "claimed": "", "value": 12.0})
	crew.tick(crew.far_every)
	var world := _world(crew)
	(world.get("orbit") as SliceOrbit).globe.sites.append({"cell": far})
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["mix"] = {"haulbug": 1}
	var f := BotFabricator.attach(world)
	f.set_process(false)
	f.only_types = ["scoopie", "haulbug"]
	f.cap = 6
	_give(20000.0, 1000.0)
	var ledger := HireLedger.new()
	ledger.fleet_fn = func() -> int: return crew.robots().size()
	ledger.watch(f)
	f.tick(f.build_seconds() - crew.far_every * 0.25)
	var save: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	ledger.unwatch()
	f = _continue(world, 6)
	crew.from_dict(save)
	ledger.watch(f)
	f.tick(crew.far_every * 0.5)
	st = BotFabricator.state("verdance")
	assert_eq(st.cur, "haulbug")
	assert_eq(st.t, 1.0, "finished")
	assert_eq(f.built_count(), 0, "and held until the yard's drivers have looked")
	var fleet := SphereFleet.new()
	fleet.crew = crew
	fleet.world = world
	add_child_autofree(fleet)
	return {"crew": crew, "world": world, "fab": f, "ledger": ledger, "fleet": fleet, "far": far, "paid": (st.paid as Dictionary).duplicate()}


func _hire(s: Dictionary, type: String) -> void:
	var fleet: SphereFleet = s.fleet
	assert_true(fleet.can_build(type), fleet.build_block_reason(type))
	(s.ledger as HireLedger).manual({"cubes": fleet.build_cost(type).to_float(), "parts": fleet.build_parts(type).to_float()})
	(s.ledger as HireLedger).hire()
	assert_not_null(fleet.build(type, Vector3.ZERO))


func test_a_hand_hire_into_the_last_slot_refunds_the_finished_order_once() -> void:
	var s := _held_driver(true)
	var crew: SphereCrew = s.crew
	var f: BotFabricator = s.fab
	var ledger: HireLedger = s.ledger
	f.cap = crew.robots().size() + 1
	watch_signals(EventBus)
	var before := _wallet()
	var price := {"cubes": (s.fleet as SphereFleet).build_cost("scoopie").to_float(), "parts": (s.fleet as SphereFleet).build_parts("scoopie").to_float()}
	_hire(s, "scoopie")
	var st := BotFabricator.state("verdance")
	assert_eq(st.cur, "", "the hire took the slot the order was waiting for")
	for id: String in before:
		assert_almost_eq(float(_wallet()[id]), float(before[id]) - float(price[id]) + float(s.paid[id]), 1e-6, "%s: the hire is paid, the order is returned" % id)
	assert_eq(ledger.check(), [] as Array[String])
	var after := _wallet()
	var size := crew.robots().size()
	for again: int in 3:
		ledger.unwatch()
		f = _continue(s.world, size)
		ledger.watch(f)
		crew.tick(crew.far_every)
		f.tick(f.build_seconds())
		assert_eq(ledger.check(), [] as Array[String])
	assert_eq(_wallet(), after, "no second refund and no new order at a full fleet")
	assert_eq(crew.robots().size(), size)
	assert_eq(f.built_count(), 0)
	assert_signal_emit_count(EventBus, "fabricator_order_refunded", 1)
	ledger.unwatch()
	await get_tree().process_frame


func test_a_hand_hire_that_leaves_room_does_not_cost_the_finished_order() -> void:
	var s := _held_driver(true)
	var crew: SphereCrew = s.crew
	var f: BotFabricator = s.fab
	var ledger: HireLedger = s.ledger
	f.cap = crew.robots().size() + 2
	f.set_paused(true)  # nothing new is ordered: this is about the one that is paid
	watch_signals(EventBus)
	_hire(s, "scoopie")
	assert_eq(BotFabricator.state("verdance").cur, "haulbug", "still owed")
	f.set_paused(false)
	f.set_mix({})
	# The new hire still has its first job to claim, so the hold may last its full length:
	# one crew step of line time, never more.
	var waited := 0.0
	while f.built_count() == 0 and waited < crew.far_every * 3.0:
		f.tick(0.25)
		waited += 0.25
	assert_eq(f.built_count(), 1)
	assert_lte(waited, crew.far_every + 0.5, "the hold is bounded by one crew step")
	assert_eq(crew.units.back().type, "haulbug")
	f.tick(f.build_seconds())
	assert_eq(f.built_count(), 1, "once")
	assert_signal_not_emitted(EventBus, "fabricator_order_refunded")
	assert_eq(ledger.check(), [] as Array[String])
	ledger.unwatch()
	await get_tree().process_frame


func test_an_order_bound_for_a_yard_whose_bay_is_gone_is_delivered_once_to_an_open_yard() -> void:
	var s := _held_driver(true)
	var crew: SphereCrew = s.crew
	var f: BotFabricator = s.fab
	var ledger: HireLedger = s.ledger
	assert_eq(f.projected_site("haulbug"), 1, "it was heading for the far yard")
	# The older save marks no Bay at that base.
	GameState.orbit = {"bot_bays": {}}
	ledger.unwatch()
	f = _continue(s.world, 6)
	ledger.watch(f)
	f.set_mix({})
	watch_signals(EventBus)
	var before := _wallet()
	crew.tick(crew.far_every)
	f.tick(crew.far_every)
	f.tick(0.01)
	assert_eq(f.built_count(), 1)
	assert_eq(int(crew.units.back().hub), 100, "the home yard takes it")
	f.tick(f.build_seconds())
	assert_eq(f.built_count(), 1)
	assert_eq(_wallet(), before, "no second charge and no refund")
	assert_signal_not_emitted(EventBus, "fabricator_order_paid")
	assert_signal_not_emitted(EventBus, "fabricator_order_refunded")
	assert_eq(ledger.check(), [] as Array[String])
	ledger.unwatch()


func test_an_old_paused_order_over_a_smaller_fleet_limit_is_refunded_once_at_its_old_price() -> void:
	var crew := _crew()
	var world := _world(crew)
	var st := _old_save("haulbug", 1.7)  # older lines let progress run past 1
	st["paused"] = true
	_give(10.0, 1.0)
	crew.spawn("scoopie", 0, 100)
	crew.spawn("haulbug", 0, 100)
	var f := _continue(world, 1)  # the fleet is already over today's limit
	watch_signals(EventBus)
	f.tick(0.01)
	var old_price := BotFabricator.robot_cost("haulbug", "")
	assert_eq(_wallet(), {"cubes": 10.0 + float(old_price.cubes), "parts": 1.0 + float(old_price.parts)})
	assert_true(f.paused(), "settled without starting the line")
	f.set_protected_funds(true)
	for again: int in 3:
		f = _continue(world, 1)
		f.tick(1.0)
		f.set_paused(false)
		f.tick(f.build_seconds())
	assert_eq(_wallet(), {"cubes": 10.0 + float(old_price.cubes), "parts": 1.0 + float(old_price.parts)})
	assert_eq(crew.robots().size(), 2)
	assert_signal_emit_count(EventBus, "fabricator_order_refunded", 1)
