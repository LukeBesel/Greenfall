extends GutTest
## Each route starts from zero on the same finite starter patch. Work seconds
## count scoop pulses and press cycles. Walking, shopping, streaks, random
## finds and manual sales of robot bales are omitted.

const SliceWorld := preload("res://scenes/slice.gd")
const HOME := 100
const SEED := 4471


## The first affordable level of an upgrade counts once, even if a later
## purchase leaves the wallet too low and the player saves up again.
class PaceTrace:
	var unlocked := {}
	var first_pair := 0.0
	var lumpy := 0
	var perfect_at_power := 0
	var juno_sales := 0
	var field_bales := 0
	var longest_loads := 0
	var longest_time := 0.0
	var load_gap := ""
	var time_gap := ""
	var last := "start"
	var last_load := 0
	var last_time := 0.0
	var milestones := 0

	func mark(what: String, loads: int) -> void:
		var now := float(GameState.stats["time_played"])
		if loads - last_load > longest_loads:
			longest_loads = loads - last_load
			load_gap = last + " to " + what
		if now - last_time > longest_time:
			longest_time = now - last_time
			time_gap = last + " to " + what
		if loads != last_load or now != last_time:
			milestones += 1
		last = what
		last_load = loads
		last_time = now


var _saved: Dictionary
var _profile: Dictionary
var _planet_id: String
var _clock: float
var _sim_accum: float
var _income: Array[Vector2]
var _crew_sales: Array[Vector2]
var _world: SliceWorld
var _field: SphereField
var _crew: SphereCrew
var _fleet: SphereFleet
var _player: Patch
var _cells := PackedInt32Array()
var _pieces := PackedInt32Array()
var _next_cell := 0
var _next_piece := 0
var _loads := 0
var _work_s := 0.0
var _route := ""
var _trace: PaceTrace
var _hold_to_full := false
var _leave_hex_bales := false


func before_each() -> void:
	_saved = GameState.to_dict()
	_profile = CradleMode.profile
	_planet_id = PlanetCfg.current
	PlanetCfg.current = "verdance"
	_clock = GameState._clock
	_sim_accum = GameState._sim_accum
	_income = GameState._income_log.duplicate()
	_crew_sales = GameState._crew_sales.duplicate()
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Research.reload()
	_next_cell = 0
	_next_piece = 0
	_pieces.clear()
	_loads = 0
	_work_s = 0.0
	_trace = PaceTrace.new()
	_hold_to_full = false
	_leave_hex_bales = false
	_world = autofree(SliceWorld.new())
	_world.hub = Hub.new()
	_world.hub.visuals = false
	add_child_autofree(_world.hub)
	_world.depot = Depot.new()
	_world.depot.world = _world
	add_child_autofree(_world.depot)
	_player = autofree(Patch.new())
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.w = _world
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	_world.orbit.globe = globe
	var grid := SphereGrid.for_hex_size(5, 10.0)
	var terrain := SphereTerrain.new(grid, SEED)
	globe.cells = SphereCells.new(grid.cell_count())
	globe.cells.set_junk(HOME, 0.0)
	_field = SphereField.new(grid, terrain, globe.cells, SEED)
	globe.field = _field
	_world.field = _field
	_cells = grid.cells_within(grid.centers[HOME], StartArea.radius_m(), HOME)
	for cell: int in _cells:
		_field.small_only[cell] = true
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	_crew = SphereCrew.new()
	_crew.visuals = false
	add_child_autofree(_crew)
	_crew.set_process(false)  # only the simulated clock advances this crew
	_crew.setup(grid, globe.cells, _field, surface, SphereSwarm.new(surface))
	_crew.hub_cell = HOME
	_crew.depot_cell = HOME
	_crew.cell_cleaned.connect(_world.orbit.on_hex_clean.bind(true))
	_fleet = autofree(SphereFleet.new())
	_fleet.crew = _crew
	_fleet.world = _world
	_world.fleet = _fleet
	_world.hex_levels = autofree(HexLevels.new())
	_world.hex_levels.world = _world
	_world.hex_levels.sparse = true
	_world.hex_levels.celebrate = false
	_world.hex_levels.setup()
	_world.goals = Goals.new()
	_world.goals.world = _world
	_world.goals.driven = true
	add_child_autofree(_world.goals)
	_world.objectives = autofree(Objectives.new())
	_world.objectives.world = _world
	_world.objectives.chain = PlanetSteps.objectives(Economy.read_json(Objectives.PATH)["objectives"])
	_world.lumi_level = LumiLevel.new()
	_world.lumi_level.world = _world
	add_child_autofree(_world.lumi_level)
	_world.lumi_level.leveled.connect(func(lv: int, _reward: String) -> void: _trace.mark("Lumi %d" % lv, _loads))
	EventBus.cube_cashed.connect(_on_sale)
	await get_tree().process_frame  # connect the goal XP listener in LumiLevel._hook_late


func after_each() -> void:
	EventBus.cube_cashed.disconnect(_on_sale)
	CradleMode.profile = _profile
	PlanetCfg.current = _planet_id
	GameState.from_dict(_saved)
	GameState._clock = _clock
	GameState._sim_accum = _sim_accum
	GameState._income_log = _income
	GameState._crew_sales = _crew_sales
	Research.reload()


func _balance(id: String) -> float:
	return GameState.get_currency(id).to_float()


func _report(action: String) -> String:
	return "[opening-pace] %s %s | %d loads, %d scoops, %.0fs work, %d clean, %.1f cubes, %d Parts" % [
		_route, action, _loads, int(GameState.stats.get("junk_scooped", 0)), _work_s,
		int(GameState.stats["hexes_cleaned"]), _balance("cubes"), int(_balance("parts"))]


func _on_sale(value: BigNum, _pos: Vector3) -> void:
	if int(GameState.stats["cubes_cashed"]) <= 2:
		_trace.first_pair += value.to_float()


## Use the bench's real lock, price and cap checks. Do not count money from
## goals, XP or earlier loose loads as part of the two-bale budget.
func _watch_upgrades() -> void:
	var pair := int(GameState.stats["cubes_cashed"]) == 2
	var choices: Array[String] = []
	var ready: Array[String] = []
	for id: String in Economy.upgrade_order:
		if Economy.upgrade_defs[id].get("tab", "patch") != "patch" or not Economy.is_unlocked(id) or Economy.is_maxed(id):
			continue
		var price := Economy.upgrade_cost(id)
		if not GameState.get_currency("cubes").gte(price):
			continue
		var key := "%s %d" % [id, GameState.level_of(id) + 1]
		if not _trace.unlocked.has(key):
			_trace.unlocked[key] = _loads
			_trace.mark("can buy " + key, _loads)
		if pair:
			ready.append(id)
			if price.to_float() <= _trace.first_pair:
				choices.append(id)
	if pair:
		print("[opening-trace] %s first two bales %.2f cubes buy %s | wallet %.2f buys %s" % [
			_route, _trace.first_pair, choices, _balance("cubes"), ready])
		assert_has(ready, "carry_stack", "the player can buy a second slot")
		# Two overfilled bales need some change from buying the Baler
		# to cover Pressure. The two-street chest route has 8.99 total.
		if not _hold_to_full or GameState.level_of("scoop_speed") > 0:
			assert_has(ready, "compactor_pressure", "the player can choose higher sale value")
		if not _hold_to_full:
			assert_has(choices, "carry_stack", "two starter bales buy an extra carrying slot")
			assert_has(choices, "compactor_pressure", "two starter bales can instead increase each sale")
		var both := Economy.upgrade_cost("carry_stack").add(Economy.upgrade_cost("compactor_pressure"))
		assert_false(GameState.can_afford("cubes", both), "a first purchase still requires a choice")


## Completing a story step also pays any earlier goals satisfied in order.
func _check_steps() -> void:
	var objectives := _world.objectives
	while objectives.step < objectives.chain.size():
		var goal: Dictionary = objectives.chain[objectives.step]
		if goal["id"] == "base2" or objectives.value_of(goal) < objectives.target_of(goal):
			break
		objectives.complete()
		_trace.mark(str(goal["id"]), _loads)


func _advance(seconds: float) -> void:
	# Bound the sampling error during long spells of crew-only work.
	while seconds > 0.0:
		var dt := minf(seconds, 10.0)
		seconds -= dt
		GameState._physics_process(dt)
		if _fleet.robot_total() > 0:
			var waiting := _crew.cashed == 0.0
			_crew.run_far(dt, 0.5)
			if waiting and _crew.cashed > 0.0:
				_trace.mark("first unattended sale", _loads)
				print("[opening-trace] %s first unattended sale %.0fs after hiring a Scoopie" % [
					_route, _trace.last_time - float(GameState.flags["first_robot_t"])])
			for id: String in Research.check_story(_world):
				_trace.mark("plans " + id, _loads)
		_world.hex_levels.step(dt)
		_check_steps()


## Take the same bite as Patch._take_piece, without animating the flight.
## A swept piece or a cell a Scoopie has already finished yields nothing.
func _scoop() -> bool:
	while true:
		if _next_piece >= _pieces.size():
			if _next_cell >= _cells.size():
				return false
			_pieces = _field.materialize(_cells[_next_cell])
			_next_cell += 1
			_next_piece = 0
			continue
		var pid := _pieces[_next_piece]
		if _field.piece_alive[pid] == 0 or not Pace.can_lift(_field, pid):
			_next_piece += 1
			continue
		var cell := _field.piece_hex[pid]
		var kind: String = Economy.junk_ids[_field.piece_type[pid]]
		var volume := _field.bite(pid)
		var clean := _field.remove_piece(pid) if _field.is_whole_take(pid, volume) else _field.check_clean(cell)
		_field.cells.set_junk(cell, 0.0 if clean else 1.0 - _field.removed_fraction(cell))
		if clean:
			_world.orbit.on_hex_clean(cell, true, {}, true)
		_player.compartment.reserve(volume)
		_player.compartment.add(kind, volume)
		_world.salvage_materials(kind, volume)
		GameState.add_junk_removed(kind, volume)
		EventBus.junk_scooped.emit(kind, Vector3.ZERO)
		_world.tutorial._progress("scoop")
		return true
	return false


func _sell_load(at_scale: bool = true) -> bool:
	if _leave_hex_bales and _trace.juno_sales == 0:
		# Approximate the street walk before Juno marks a block by
		# alternating loads between two neighbours of the empty pad.
		var cell := _cells[1 + _loads % 2]
		_field.materialize(cell)
		_pieces = _field.pieces_in(cell)
		_next_piece = 0
	var chest := _player.compartment
	var capacity := _player.capacity()
	var pulses := 0
	while chest.can_accept(capacity):
		if not _scoop():
			return false
		pulses += 1
		if not _hold_to_full and Pace.baler_unlocked() and Pace.press_rule(chest.ratio(capacity), false):
			break
	_loads += 1
	var seconds := ceilf(float(pulses) / _player.stat("pickup_count")) / _player.stat("scoop_rate")
	if Pace.baler_unlocked():
		seconds += Patch.CUBE_TIME
	_work_s += seconds
	_advance(seconds)
	if Pace.dump_allowed():
		var paid := Pace.dump_compartment(_player, Vector3.ZERO)
		_check_steps()
		_watch_upgrades()
		return paid > 0.0
	if not Pace.baler_unlocked():
		return false
	var info := Economy.evaluate_cube(chest.take_all(), capacity)
	# Patch awards these at ejection, including bales left in the field.
	if info["perfect"]:
		GameState.inc_stat("perfect_cubes")
	elif info["lumpy"]:
		GameState.inc_stat("lumpy_cubes")
		_trace.lumpy += 1
	if info["pure"]:
		GameState.inc_stat("pure_cubes")
	GameState.inc_stat("cubes_made")
	EventBus.cube_made.emit(info)
	if at_scale:
		# This fixture skips the intake animation that disposes of the bale.
		var bale := JunkCube.create(info["value"], info)
		_world.depot._cash(bale)
		bale.free()
	else:
		_trace.field_bales += 1
	_check_steps()
	_watch_upgrades()
	return true


func _earn(label: String, cost: Dictionary, min_hexes: int = 0) -> bool:
	_check_steps()
	var start := _loads
	var parts_only := 0
	var hexes_only := 0
	while not Hub.can_pay(cost) or int(GameState.stats["hexes_cleaned"]) < min_hexes:
		if Hub.can_pay(cost):
			hexes_only += 1
		elif int(GameState.stats["hexes_cleaned"]) >= min_hexes and Objectives.parts_only_short(cost):
			parts_only += 1
		# The controller walk presses in place for Juno's first outlined
		# block. Only make a scale trip afterwards if still short for the Bay.
		var in_field := _leave_hex_bales and label == "bot_bay" and int(GameState.stats["hexes_cleaned"]) < min_hexes
		if not _sell_load(not in_field):
			fail_test(_report("%s blocked in the starter area, need %s and %d hexes" % [label, cost, min_hexes]))
			return false
	var checkpoint := "%s (%.1f cubes + %d Parts)" % [label, float(cost.get("cubes", 0.0)), int(cost.get("parts", 0))]
	print(_report(checkpoint) + " | +%d loads, %d for Parts alone, %d for hexes alone" % [_loads - start, parts_only, hexes_only])
	return true


func _build(id: String) -> bool:
	var entry := HubBuilds.entry(_world, id)
	if not _earn(id, entry["cost"], 1 if id == "bot_bay" else 0):
		return false
	var cubes := _balance("cubes")
	var parts := _balance("parts")
	if id == "generator":
		assert_true(_fleet.can_build("scoopie"), _report("a Scoopie was affordable before buying the generator"))
	if id == "bot_bay":
		var rows: Array = BenchLists.upgrades(_world).filter(func(row: Dictionary) -> bool: return row["id"] == id)
		assert_eq(rows.size(), 1, "the starter Bay is offered once at the workbench")
		if rows.size() == 1:
			var details: Array = ListDetail.squeeze_table(rows[0]["table"])[3]
			assert_has(details, [tr("Reward"), L10nFmt.rewards(entry["grants"]), entry["grants"]],
				"the kit and both currency icons appear separately from the price")
	if not HubBuilds.build(_world, id):
		fail_test(_report("%s blocked by %s" % [id, HubBuilds.entry(_world, id)["reason"]]))
		return false
	_trace.mark("built " + id, _loads)
	if id == "bot_bay":
		var first_hire := _fleet.build_cost("scoopie").to_float()
		assert_almost_eq(_balance("cubes"), cubes - float(entry["cost"]["cubes"]) + first_hire, 0.001, "the kit funds the first Scoopie even at zero balance")
		assert_eq(_balance("parts"), parts - float(entry["cost"]["parts"]) + float(entry["grants"]["parts"]), "the starter kit pays its Parts")
		assert_true(_fleet.can_build("scoopie"), _report("the seeded opening funds a Scoopie as soon as the Bay stands"))
		print(_report("after the starter kit"))
	return true


func _check_kit_after_reload() -> void:
	var cubes := _balance("cubes")
	var parts := _balance("parts")
	GameState.from_dict(GameState.to_dict())
	_world.goals.load_chain()
	for index: int in _world.goals.chain.size():
		var id: String = _world.goals.chain[index]["id"]
		if id in ["baler_1", "bale_1", "cash_1"] or (id == "perfect_1" and _trace.perfect_at_power > 0):
			assert_true(_world.goals.is_done(index), "saved the first batch of Baler goals")
			_world.goals.complete(index)
	assert_true(BotBay.built(), "the Bot Bay persists on Continue")
	assert_false(HubBuilds.listed(_world, "bot_bay"), "Continue does not list a second kit")
	assert_false(HubBuilds.build(_world, "bot_bay"))
	assert_almost_eq(_balance("cubes"), cubes, 0.001, "no second cube grant after reloading")
	assert_eq(_balance("parts"), parts, "no second Parts grant after reloading")


func _hire(id: String, min_hexes: int) -> bool:
	var cost := {"cubes": _fleet.build_cost(id).to_float(), "parts": _fleet.build_parts(id).to_float()}
	if not _earn("%s #%d" % [id, _fleet.count(id) + 1], cost, min_hexes):
		return false
	var rows := BenchBots.rows(_fleet, Callable()).filter(func(r: Dictionary) -> bool: return r["id"] == "build_" + id)
	if rows.is_empty() or rows[0]["state"] != "ready":
		fail_test(_report("%s blocked by %s" % [id, _fleet.build_block_reason(id)]))
		return false
	var money := _balance("cubes")
	var parts := _balance("parts")
	var price: Dictionary = rows[0]["price"]
	assert_eq(price, cost)
	assert_eq(Currencies.cost_text(price), rows[0]["table"][-1][1])
	assert_true(rows[0]["act"].call())
	assert_almost_eq(money - _balance("cubes"), roundf(float(price["cubes"])), 0.001, "Bot Bay charges whole cubes")
	assert_almost_eq(parts - _balance("parts"), roundf(float(price["parts"])), 0.001, "Bot Bay charges whole Parts")
	_trace.mark("%s #%d" % [id, _fleet.count(id)], _loads)
	Research.check_story(_world)
	_check_steps()
	return true


func _buy_perk(id: String) -> void:
	var row := BenchLists._upgrade_item(id, "lumi")
	var before := _balance("cubes")
	var capacity := _player.carry_cap()
	var value := _player.stat("cube_value_mult")
	assert_eq(row["state"], "ready")
	assert_true(row["act"].call())
	assert_almost_eq(before - _balance("cubes"), float(row["price"]["cubes"]), 0.001)
	if id == "carry_stack":
		assert_eq(_player.carry_cap(), capacity + 1)
	else:
		assert_gt(_player.stat("cube_value_mult"), value)
	_trace.mark("bought " + id, _loads)


func _opening_anchor() -> void:
	# tools/verdance_pace.py checks these measurements against its starting balances.
	var stats := GameState.stats
	var dumps := int(stats["junk_dumps"])
	var made := int(stats["cubes_made"])
	var sold := int(stats["cubes_cashed"])
	assert_eq(dumps + made, _loads)
	assert_eq(sold + _trace.field_bales, made, "every press is either sold or left in the field")
	print("[opening-anchor] ", JSON.stringify({
		"route": _route, "loads": _loads, "dumps": dumps, "sold": sold, "juno": _trace.juno_sales,
		"perfect_at_power": _trace.perfect_at_power, "work": roundi(_work_s), "clean": int(stats["hexes_cleaned"]),
		"cubes": snappedf(_balance("cubes"), 0.1), "parts": int(_balance("parts")),
		"earned": snappedf(BigNum.from_serialized(stats["cubes_earned_total"]).to_float(), 0.1),
	}))


func _play_opening(generator: bool, perk: String = "", speed_first: bool = false) -> void:
	_route = perk if perk != "" else ("detour" if generator else "standard")
	if _leave_hex_bales:
		_route = "scoop_speed_first" if speed_first else "chest_first"
	if _hold_to_full:
		_route = "scoop_speed_held" if speed_first else "chest_held"
		if not _leave_hex_bales:
			_route = "scoop_speed_sold_held"
	_world.tutorial = autofree(Tutorial.new())
	_world.tutorial.world = _world
	Camp.set_bench_ok(true)
	_world.tutorial._process(0.0)
	assert_true(_sell_load(), "a first loose load sells")
	_world.tutorial._process(0.0)
	if speed_first:
		# Walk-opening's wrong purchase after the third bin trip.
		while int(GameState.stats["junk_dumps"]) < 3:
			if not _sell_load():
				fail_test("a loose load stopped selling before the third dump")
				return
		if not _earn("Scoop Speed", {"cubes": Economy.upgrade_cost("scoop_speed").to_float()}):
			return
		assert_eq(Economy.buy_upgrade("scoop_speed"), 1)
		assert_eq(Economy.buy_upgrade("compartment_size"), 0, "the wrong purchase spent the chest budget")
		if not _earn("Chest Size", {"cubes": Economy.upgrade_cost("compartment_size").to_float()}):
			return
	print(_report("Chest Size (%.1f cubes)" % Economy.upgrade_cost("compartment_size").to_float()))
	assert_eq(Economy.buy_upgrade("compartment_size"), 1, _report("the saved budget must buy Chest Size"))
	_world.tutorial._process(0.0)
	assert_true(_world.tutorial.done(), "repair, scoop, dump, upgrade")
	if not _earn("Baler", {"cubes": Economy.upgrade_cost("baler").to_float()}):
		return
	assert_eq(Economy.buy_upgrade("baler"), 1)
	assert_false(Pace.dump_allowed())
	for sale: int in 3:
		assert_false(_world.goals._done.has("perfect_1"), "no press reward before power")
		assert_true(_sell_load(), "bale %d" % (sale + 1))
		if sale == 1 and perk != "":
			_buy_perk(perk)
	assert_eq(int(GameState.stats["cubes_cashed"]), 3)
	assert_has(_trace.unlocked, "compactor_pressure 1", "every route offers Pressure by the third sale")
	_trace.perfect_at_power = int(GameState.stats.get("perfect_cubes", 0))
	assert_eq(_world.goals._done.has("perfect_1"), _trace.perfect_at_power > 0, "only an earned Perfect pays at power")
	if not _earn("Signal Tower", SignalTower.next_cost()):
		return
	var tower := SignalTower.new()
	add_child_autofree(tower)
	tower._use()
	var glim: GlimDirector = autofree(GlimDirector.new())
	YardBuilds.events.built.connect(glim._on_yard_built)
	glim._tick_repair()
	if not _build("glim"):
		return
	_trace.juno_sales = int(GameState.stats["cubes_cashed"])
	if _leave_hex_bales:
		# Finish the first street, then use the second street's remaining
		# pieces. Don't generate either block again or lose a partial bite.
		_pieces = _field.pieces_in(_cells[1]).duplicate()
		_pieces.append_array(_field.pieces_in(_cells[2]))
		_next_piece = 0
		_next_cell = 3
	if not _build("bot_bay"):
		return
	assert_true(Research.robot_unlocked("scoopie"))
	if generator:
		if not _build("generator"):
			return
		var remaining := [_balance("cubes"), _balance("parts")]
		assert_null(_fleet.build("scoopie", Vector3.ZERO), _report("the generator spent the robot budget"))
		assert_eq([_balance("cubes"), _balance("parts")], remaining, "a refused build spends neither currency")
	var detour := _loads
	if not _hire("scoopie", 1):
		return
	_opening_anchor()
	if _hold_to_full:
		print(_report("first hire with %d of %d bales overfilled" % [_trace.lumpy, int(GameState.stats["cubes_made"])]))
		assert_gt(_trace.lumpy, 0)
	var loads_per_hex := ceili(SphereField.FLAT_HEX_VOL / (_player.capacity() * Pace.PRESS_AT))
	assert_lte(_loads - detour, loads_per_hex, _report("recover the first Scoopie within one hex worth of loads"))
	if generator:
		print(_report("recovered from the generator purchase in %d loads" % (_loads - detour)))
	if not _hire("scoopie", 3):
		return
	# Use the ordinary play-clock unlock, without setting the objective's bypass flag.
	assert_false(Research.robot_unlocked("haulbug"))
	var elapsed := float(GameState.stats["time_played"]) - float(GameState.flags["first_robot_t"])
	# Give the crew the rest of its seven minutes and a clock tick at the boundary.
	var crew_only := maxf(0.0, 420.0 - elapsed) + 1.0 / GameState.SIM_HZ
	_advance(crew_only)
	print(_report("crew worked %.0fs without manual collection" % crew_only))
	assert_true(Research.robot_unlocked("haulbug"), _report("the Haul Bug plans should be ready after seven crew minutes"))
	assert_gt(_crew.bales_waiting(HOME), 0, _report("the Scoopies must leave bales"))
	assert_eq(_crew.cashed, 0.0, "cleaners cannot sell their own bales")
	# The plans can arrive before the ten-hex story step. Buy immediately,
	# then let the crew finish that step without another manual collection.
	if not _hire("haulbug", 0):
		return
	var before := _balance("cubes")
	_advance(120.0)
	assert_gt(_crew.cashed, 0.0, _report("no unattended sale after two crew minutes"))
	assert_gte(_balance("cubes") - before + 0.001, _crew.cashed, "the sale must reach Lumi's wallet")
	print(_report("crew sold %.1f cubes in 120 s" % _crew.cashed))
	var objectives := _world.objectives
	for minute: int in 5:
		if objectives.chain[objectives.step]["id"] == "base2":
			break
		_advance(60.0)
	assert_eq(str(objectives.chain[objectives.step]["id"]), "base2", _report("the crew should reach the Workshop objective on its own"))
	_trace.mark("Workshop objective", _loads)
	print("[opening-trace] %s %d milestones | longest gaps %d loads (%s), %.0fs simulated (%s) | upgrades by load %s" % [
		_route, _trace.milestones, _trace.longest_loads, _trace.load_gap, _trace.longest_time, _trace.time_gap, _trace.unlocked])
	assert_lte(_trace.longest_loads, loads_per_hex, _report("no entire hex without a new opportunity or reward: " + _trace.load_gap))
	assert_lte(_trace.longest_time, 600.0, _report("ten simulated minutes without progress: " + _trace.time_gap))
	_check_kit_after_reload()
