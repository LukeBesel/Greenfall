extends "res://tests/support/opening_pace.gd"
## Spend the same wallet from the first scoop through a paid Mk V. The walk
## tools check the actual geography, flight controls and Continue. This test
## uses a small globe, no rendering, and a deterministic schedule of actions.
## Logged times are simulated work and waiting, not human play times.

const PLANET := "verdance"

class FlightScene extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch
	var interactables: Interactables

class Pilot extends Patch:
	func _ready() -> void:
		pass

class Yard extends HubPurpose:
	var counter: Node3D
	func bench_point() -> Variant:
		return counter.global_position if counter else super()

	func _refresh() -> void:
		pass  # no 3D landmark or guide
	func show_title(_i: int, _first: bool = false) -> void:
		pass

class Bridge extends BellfordBridge:
	func set_fixed(on: bool, _animate: bool) -> void:
		fixed = on

class YardCrew extends OrbitCrews:
	func work_cell(c: int, left: float) -> void:
		# Write to both the loaded piece ledger and the distant-cell ledger.
		# There is no junk renderer to notify on this globe.
		SphereWork.write_cell(globe.cells, globe.field, c, left)

class WeighStation extends Outposts:
	func _sweep(_i: int) -> void:
		pass  # no 3D footprints

class Ruin extends Outpost:
	func set_level(new_level: int, _animate: bool, _done: Callable = Callable()) -> void:
		level = new_level  # no construction meshes on the test globe

var _old: Array
var _scene: FlightScene
var _sm: SiteManager
var _yard: Yard
var _builds: FarYard
var _river: Bellford
var _keepers: BaseKeepers
var _focus: Node3D
var _clock_after_hire := 0.0
var _max_gap := 0.0
var _max_label := ""
var _prev := 0.0


func before_each() -> void:
	_yard = null
	_scene = null
	_old = [get_tree().current_scene, HubPlan.active_planet, Bellford.inst, CradleMode.persist,
		Homeward.hud_override, Objectives.quiet_until_ms]
	CradleMode.persist = false
	Homeward.hud_override = -1.0
	HubPlan.active_planet = PLANET
	Bellford.inst = null
	await super()
	GameState.flags["verdance_repair_route"] = true


func after_each() -> void:
	get_tree().current_scene = _old[0]
	HubPlan.active_planet = _old[1]
	Bellford.inst = _old[2]
	CradleMode.persist = _old[3]
	Homeward.hud_override = _old[4]
	Objectives.quiet_until_ms = _old[5]
	Hub.invalidate_trade_cache()
	if _scene:
		_scene.free()
	await get_tree().process_frame  # release the queued sold bales and robot stand-ins
	super()


func _attach_sites() -> void:
	# Keep all ten regions in the denominator from the start. Put their
	# centres in an even spiral around the existing starter patch.
	var so := _world.orbit
	var globe := so.globe
	var grid := _field.grid
	globe.grid = grid
	globe.terrain = _field.terrain
	globe.surface = _crew.surface
	globe.shore_v = 5
	var n := HubPlan.entries(PLANET).size()
	var sites: Array[Dictionary] = []
	var hubs := PackedInt32Array()
	var rot := Quaternion(Vector3.UP, grid.centers[HOME])
	for i: int in n:
		var theta := PI * (3.0 - sqrt(5.0)) * i
		var y := 1.0 - 2.0 * i / n
		var r := sqrt(1.0 - y * y)
		var cell := grid.cell_at(rot * Vector3(r * cos(theta), y, r * sin(theta)))
		hubs.append(cell)
		sites.append({"cell": cell})
		globe.cells.flags[cell] |= SphereCells.F_HUB
	assert_eq(hubs[0], HOME)
	_crew.hubs = hubs
	_crew.max_near = 0  # the test advances every active crew as a distant record
	_crew.rings = SphereWork.REGION_RINGS  # match Verdance, even on this smaller globe
	_focus = Node3D.new()
	add_child_autofree(_focus)
	_crew.focus = _focus
	_sm = autofree(SiteManager.new())
	_sm.setup(globe, PLANET, sites, SEED)
	globe.site_manager = _sm
	so.sites = autofree(OrbitSites.new())
	so.sites.sm = _sm
	so.sites.so = so
	so.crews = autofree(YardCrew.new())
	so.crews.setup(globe)
	so.crews.crew = _crew
	_keepers = autofree(BaseKeepers.new())
	_keepers.sites = so.sites
	_yard = autofree(Yard.new())
	_yard.so = so
	_yard.sm = _sm
	_yard.sites = so.sites
	so.sites.purpose = _yard
	_builds = FarYard.new()
	_builds.so = so
	_builds.sm = _sm
	_builds.sites = so.sites
	add_child_autofree(_builds)
	_builds.set_process(false)
	_scene = FlightScene.new()
	_scene.orbit = so
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene
	Hub.invalidate_trade_cache()
	# Match Bellford's two measured population sizes on seed 4471.
	# The east bank extends outside the 18-ring home region.
	_river = autofree(Bellford.new())
	_river.so = so
	_river.bridge = autofree(Bridge.new())
	for cell: int in grid.cells_around(HOME, 30):
		if globe.cells.has_flag(cell, SphereCells.F_HUB):
			continue
		if _river.west_cells.size() < 1599:
			_river.west_cells.append(cell)
		elif _river.east_cells.size() < 445:
			_river.east_cells.append(cell)
	Bellford.inst = _river
	_river._measure()
	_visit(0)
	_world.objectives.revealed = true
	_clock_after_hire = float(GameState.stats["time_played"])
	_prev = _clock_after_hire
	assert_eq(_river.crossing_task()["id"], "wend_approach")
	assert_true(Homeward.first_repair_route(), "the fresh profile needs all five fittings")
	assert_false(Homeward.leave_ready(0))
	assert_false(Homeward.buy_drive())


func _target(cells: PackedInt32Array) -> void:
	_cells = cells
	_pieces = PackedInt32Array()
	_next_cell = 0
	_next_piece = 0


func _visit(site: int) -> void:
	_sm.nearest = site
	_yard.site = site
	var h := _crew.hubs[site]
	_focus.global_position = _crew.grid.centers[h] * _crew.grid.radius_m
	assert_eq(_fleet.here_hub(), h)
	_target(_sm.regions[site].slice(1))  # the pad itself has no junk
	if site > 0:
		_yard._enter(site, site != FarYard.rocket_base(PLANET))
		_check_steps()


func _check_steps() -> void:
	if not _yard:
		super()
		return
	var o := _world.objectives
	while o.step < o.chain.size():
		var task: Dictionary = o.chain[o.step]
		# Objectives._refresh applies a step's flag once that step is shown.
		if task.has("sets_flag"):
			GameState.flags[task["sets_flag"]] = true
		if o.value_of(task) < o.target_of(task):
			return
		o.complete()
	o._fold_front()


func _advance(seconds: float) -> void:
	if not _yard:
		super(seconds)
		return
	GameState._physics_process(seconds)
	_crew.run_far(seconds)
	_keepers._process(seconds)
	_world.hex_levels.step(seconds)
	Research.update()
	_check_steps()


func _mark(label: String) -> void:
	var t := float(GameState.stats["time_played"])
	if t - _prev > _max_gap:
		_max_gap = t - _prev
		_max_label = label
	_prev = t
	_yard._update_levels()
	_check_steps()
	var pc := _sm.planet_counts()
	print("[departure] +%.1fm %s | %d loads, %d/%d clean, %d keepers, %d robots, %d cubes, %d Parts" % [
		(t - _clock_after_hire) / 60.0, label, _loads, pc.x, pc.y, _keepers.cleared, _fleet.robot_total(),
		int(_balance("cubes")), int(_balance("parts"))])


## Keep selling real loads. Between bales allow time for movement, aiming
## and unloading. Empty stock or an unreachable goal fails at the exact gate.
func _work(label: String, cost: Dictionary, ready: Callable = Callable(), at_scale: bool = true) -> bool:
	var start := _loads
	while not Hub.can_pay(cost) or (ready.is_valid() and not ready.call()):
		if _loads - start >= 300 or not _sell_load(at_scale):
			fail_test(_report("%s stalled after %d loads, need %s" % [label, _loads - start, cost]))
			return false
		_advance(10.0)
	return true


func _equipment(ids: Array) -> bool:
	for id: String in ids:
		if not _work(id, {"cubes": Economy.upgrade_cost(id).to_float()}):
			return false
		if Economy.buy_upgrade(id) != 1:
			fail_test(_report("blocked upgrade " + id))
			return false
	return true


func _base() -> bool:
	var cost: Dictionary = _world.hub.level_def(_world.hub.level + 1)["cost"]
	if not _work("home base", cost):
		return false
	if not _world.hub.upgrade():
		fail_test(_report("home base refused " + str(cost)))
		return false
	_mark("home level %d" % _world.hub.level)
	return true


func _cross() -> bool:
	# Exercise each live card, with the same per-job safety bound as other work.
	var starter := (Economy.read_json("res://data/bellford.json")["starter"] as Dictionary)
	var goal := int(starter["west_blocks"])
	for milestone: int in range(30, goal, 10):
		_river._measure()
		assert_eq(_river.crossing_task().need, goal)
		assert_eq(_river.crossing_task().stage, int(starter["west_stage"]))
		assert_false(_river._can_repair())
		var reached := func() -> bool:
			_river._measure()
			return _river.totals.west.x >= milestone
		if not _work("west %d" % milestone, {}, reached):
			return false
		_mark("west %d" % milestone)
		if milestone == 30:
			if not _equipment(["lift_strength"]):
				return false
			_mark("Lift Strength II")
	assert_eq(_river.crossing_task().need, goal)
	var condition := func() -> bool:
		_river._measure()
		return _river.shares.west >= _river.west_needed()
	if not _work("bridge", _river.cost(), condition):
		return false
	assert_eq(_river.crossing_task()["id"], "wend_repair")
	var parts := _balance("parts")
	_river.use()
	assert_true(Bellford.bridge_fixed())
	assert_almost_eq(parts - _balance("parts"), float(_river.cost()["parts"]), 0.000001)
	var task := _river.crossing_task()
	assert_eq(task["id"], "wend_east")
	_mark("Wend repaired")
	assert_eq(Pace.lift_class(), Pace.SIZE_LARGE)
	assert_false(task.desc.contains("Lift Strength II"), "the heavy-junk hint retires at Lift II")
	assert_gte(_river.totals.west.x, goal)
	_target(_river.east_cells)
	for bank: String in ["east", "west"]:
		if bank == "west":
			_target(_river.west_cells)
		var bank_clean := func() -> bool:
			_river._measure()
			return _river.shares[bank] >= _river.bank_goal()
		# No free trips to a scale over the river. Leave those bales behind.
		if not _work(bank + " bank", {}, bank_clean, bank != "east"):
			return false
		_mark("%s %s" % [bank, _river.totals[bank]])
	assert_false(Bellford.crossing_due())
	assert_true(bool(GameState.flags.get(Bellford.FLAG_BANKS, false)))
	return true


func _hire_here(id: String) -> bool:
	var hub := _fleet.here_hub()
	var cost := {"cubes": _fleet.build_cost(id).to_float(), "parts": _fleet.build_parts(id).to_float()}
	if not _work(id, cost):
		return false
	var n := _crew.hub_robots(hub).size()
	assert_true(FarYard.is_built(_yard.site, "bot_bay"))
	if _fleet.build(id, _focus.global_position) == null:
		fail_test(_report("crew refused: " + _fleet.build_block_reason(id)))
		return false
	assert_eq(_crew.hub_robots(hub).size(), n + 1, "the robot joined this local crew")
	return true


func _outpost(site: int) -> bool:
	var op := WeighStation.new()
	add_child_autofree(op)
	op.world = _world
	_world.outposts = op
	op.hub_index = site
	op.cfg = Outposts.load_cfg()
	op._globe = true
	var cell := _sm.regions[site][14]
	op.spots.append({"hex": cell})
	_target(PackedInt32Array([cell]) + _sm.regions[site])
	if not _work("Weigh Station", op.repair_cost(), func() -> bool: return op.clean_fraction(0) >= op.clean_needed()):
		return false
	assert_true(op.repair(0, false), op.repair_block(0))
	_mark("Weigh Station")
	return op.repaired_count() == 1


func test_workshop_prices_the_first_arm_once_and_preserves_an_older_purchase() -> void:
	CradleMode.worlds().append({"index": 1, "planet": "ochre"})
	# The earned west-bank save had 1,890 spendable cubes at 15 blocks.
	var id := "magnet_arm"
	GameState.currencies["cubes"] = BigNum.from_float(1890)
	GameState.upgrades = {"lift_strength": 2, "scoop_width": 3, "compartment_size": 3, "multi_lock": 1}
	assert_eq(Economy.buy_upgrade(id), 0, "even a full wallet still needs the Workshop")
	GameState.world["hub_level"] = 2
	GameState.upgrades["scoop_width"] = 2
	assert_eq(Economy.buy_upgrade(id), 0, "still needs Width III")
	GameState.upgrades["scoop_width"] = 3
	GameState.upgrades["lift_strength"] = 1
	assert_eq(Economy.buy_upgrade(id), 0, "still needs Lift II")
	GameState.upgrades["lift_strength"] = 2
	assert_eq(GameState.level_of(id), 0)
	assert_almost_eq(_balance("cubes"), 1890.0, 0.0001)
	var rows := BenchLists.upgrades(null).filter(func(r: Dictionary) -> bool: return r.id == id)
	assert_eq(rows.size(), 1, "the workbench lists one arm")
	if rows.is_empty():
		return
	var row: Dictionary = rows.front()
	assert_eq(row.state, "ready")
	assert_eq(row.price.cubes, 750.0)
	assert_almost_eq(Economy.cost_for_n(id, 2).to_float(), 3600.0, 0.0001)
	assert_true(row.act.call())
	assert_almost_eq(_balance("cubes"), 1140.0, 0.0001)
	assert_eq(Economy.buy_upgrade(id, 0), 0, "Buy Max cannot repeat the first price")
	for level: int in range(1, Economy.upgrade_max(id)):
		var original := Currencies.price_units(1500.0 * pow(1.9, level))
		assert_almost_eq(Economy.upgrade_cost(id, level).to_float(), original, 0.0001)
	# A player who already paid 1,500 keeps the arm and the remainder.
	GameState.currencies["cubes"] = BigNum.from_float(390)
	GameState.from_dict(GameState.to_dict())
	assert_eq(GameState.level_of(id), 1)
	assert_almost_eq(_balance("cubes"), 390.0, 0.0001)
	assert_almost_eq(Economy.upgrade_cost(id).to_float(), 2850.0, 0.0001)


func test_bridge_prompt_counts_the_same_blocks_as_the_mission() -> void:
	_attach_sites()
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(hud)
	_scene.interactables = autofree(Interactables.new())
	_river.so.w = _scene
	_river.bridge.repair_anchor = Node3D.new()
	_scene.add_child(_river.bridge.repair_anchor)
	_river._register()
	GameState.currencies.parts = BigNum.from_float(_river.cost().parts)
	for cleared: int in [0, 1, 15, 16]:
		_river.totals.west = Vector2i(cleared, 1599)
		_river.shares.west = cleared / 1599.0
		var task := _river.crossing_task()
		var text := hud._prompt_text(_scene.interactables.prompt(Vector3.ZERO))
		if cleared < 16:
			assert_eq(task["need"], 16)
			assert_eq(_river.prompt(), "%s  %d / %d" % [task["text"], task["have"], task["need"]])
			assert_eq(text, _river.prompt(), "an early visit shows the live count without offering a button")
		else:
			assert_eq(task["id"], "wend_repair")
			assert_string_contains(_river.prompt(), Outposts.cost_text(_river.cost()))
			assert_string_contains(text, Settings.glyph("interact"))
			assert_string_contains(text, Outposts.cost_text(_river.cost()))
	GameState.flags[Bellford.FLAG_FIXED] = true
	assert_eq(_river.prompt(), "")
	assert_eq(_scene.interactables.prompt(Vector3.ZERO), "")


func test_continue_at_ten_clears_keeps_the_driver_and_earns_the_last_workshop_part() -> void:
	_attach_sites()
	var so := _world.orbit
	so.globe.sites.append({"cell": HOME, "transform": Transform3D(Basis(), _focus.position)})
	for kind: String in ["scoopie", "scoopie", "haulbug"]:
		_crew.spawn(kind, 0, HOME)
	_crew.units.back().log.hauled = 1.0
	var price: Dictionary = _world.hub.level_def(2).cost
	GameState.currencies.cubes = BigNum.from_float(price.cubes)
	GameState.currencies.parts = BigNum.from_float(price.parts - 1)
	GameState.stats.hexes_cleaned = 10
	# Save as the tenth block clears, before the next objective refresh.
	var index := _world.objectives.chain.find_custom(func(d: Dictionary) -> bool: return d.id == "hex10")
	GameState.flags.merge({"objective_step": index, "onboard_brief": true, "bench_tier": 2,
		"objectives_v2": true, "objectives_v3": true, "objectives_v4": true,
		"objectives_v5": true, "objectives_journey": true}, true)
	GameState.orbit.robots = so.crews.save_crew()
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	_crew.from_dict({})
	# SliceOrbit builds Objectives before restore_world brings back the crew.
	var o := Objectives.new()
	o.world = _world
	o.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(o)
	o.waypoint.process_mode = Node.PROCESS_MODE_DISABLED  # The fixture has no live SliceOrbit tree.
	_world.objectives = o
	so.crews.restore_crew(so, GameState.orbit)
	o.restore_away_hexes(_sm)
	assert_eq(o.current().id, "base2")
	assert_eq(o.chimes, 0, "Continue quietly counts the early hire")
	assert_eq(_fleet.count("haulbug"), 1)
	assert_eq(_crew.units.back().log.hauled, 1.0)
	assert_eq(o.step_price(), price)
	assert_eq(o.step_target(o.current()).to, "hex")
	var workshop := func(row: Dictionary) -> bool: return row.id == "hub_level"
	var row: Dictionary = BenchLists.upgrades(_world).filter(workshop)[0]
	assert_eq(row.state, "short")
	assert_false(row.act.call())
	assert_eq(_balance("cubes"), float(price.cubes))
	assert_eq(_balance("parts"), float(price.parts - 1))
	assert_eq(HexSalvage.pay(), 1)
	assert_eq(o.step_target(o.current()).to, "bench")
	assert_eq(o.step_target(o.current()).pos, _world.bench_pos())
	assert_eq(o.bench_row(), ["patch", "hub_level"])
	row = BenchLists.upgrades(_world).filter(workshop)[0]
	assert_eq(row.state, "ready")
	assert_true(row.act.call())
	assert_eq(_world.hub.level, 2)
	assert_eq(_balance("cubes"), 0.0)
	assert_eq(_balance("parts"), 0.0)
	o._catch_up()
	assert_eq(o.current().id, "wend_approach")


func test_expanded_workshop_previews_the_wend_without_changing_the_purchase() -> void:
	_attach_sites()
	_river.so.w = _scene
	var o := _world.objectives
	o.chain = o.chain.filter(func(d: Dictionary) -> bool: return d.id == "base2")
	var workshop: Dictionary = _world.hub.level_def(2).cost
	GameState.currencies.cubes = BigNum.from_float(workshop.cubes)
	GameState.currencies.parts = BigNum.zero()
	var panel := GoalsPanel.new()
	panel.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(panel)
	var card := panel.objective
	for i: int in 15:
		_field.cells.set_junk(_river.west_cells[i], 0.0)
	_river._measure()
	card.bind(o)
	card._process(0.1)
	var description := Objectives.texts(o.current())[1]
	assert_eq(card._why.text, description, "the compact card stays with the Workshop")
	panel.expanded = true
	card._process(0.1)
	assert_string_contains(card._why.text, description)
	assert_string_contains(card._why.text, "15 / 16")
	assert_eq(card._price, workshop)
	assert_eq(o.step_target(o.current()).to, "hex")
	assert_lte(card.get_combined_minimum_size().x, ObjectiveCard.W)
	_field.cells.set_junk(_river.west_cells[15], 0.0)
	_river._measure()
	card._process(0.1)
	assert_string_contains(card._why.text, Outposts.cost_text(_river.cost()))
	assert_false(card._why.text.contains("15 / 16"))
	assert_eq(card._price, workshop, "the bridge repair has its own bill")
	assert_eq(o.bench_row(), ["patch", "hub_level"])
	assert_eq(o.step_target(o.current()).to, "hex")
	GameState.currencies.parts = BigNum.from_float(workshop.parts)
	card._process(0.1)
	assert_string_contains(card._why.text, description)
	assert_string_contains(card._why.text, Currencies.cost_text(workshop, 1.0, true))
	assert_false(card._why.text.contains("Wend Bridge"), "a funded Workshop takes priority")
	panel.expanded = false
	card._process(0.1)
	assert_eq(card._title.text, tr("Build %s") % tr("Workshop"))
	assert_string_contains(card._why.text, tr("Upgrades"))
	assert_true(card._why.visible)
	assert_false(card._chips.visible)
	assert_false(card._count.visible, "level 1 / 2 is not a remaining bill")
	assert_false(card._pips.visible)
	assert_false(card._bar.visible)
	card._process(12.0)
	assert_true(card._why.visible, "workshop directions stay beside the cost")
	assert_true(card._reward_row.visible)
	assert_eq(card._reward_row.get_child(0).text, tr("Cost"))
	assert_eq(card._reward_row.get_child(1).currency, "cubes")
	assert_eq(card._reward_row.get_child(2).text, Currencies.exact_text(workshop.cubes))
	assert_eq(card._reward_row.get_child(3).currency, "parts")
	assert_eq(card._reward_row.get_child(4).text, Currencies.exact_text(workshop.parts))
	assert_lte(card.get_combined_minimum_size().x, ObjectiveCard.W)
	panel.expanded = true
	_river.use()
	assert_true(Bellford.bridge_fixed())
	card._process(0.1)
	assert_eq(card._price, workshop)
	assert_eq(card._why.text, description, "an early repair retires the preview")


func test_the_bridge_quote_survives_the_walk_and_tracks_the_last_part() -> void:
	_attach_sites()
	_river.so.w = _scene
	for i: int in 16:
		_field.cells.set_junk(_river.west_cells[i], 0.0)
	_river._measure()
	var o := _world.objectives
	o.chain = o.chain.filter(func(d: Dictionary) -> bool: return d.id == "hub_fly_2")
	assert_eq(o.current().id, "wend_repair")
	assert_eq(ObjectiveCard.picture_of(o.current()), "bridge")
	var bill := _river.cost()
	GameState.currencies.parts = BigNum.from_float(bill.parts - 1)
	var card := ObjectiveCard.new()
	card.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(card)
	card.bind(o)
	card._process(12.0)
	assert_true(card._chips.visible)
	assert_false(card._reward_row.visible)
	GameState.currencies.parts = BigNum.from_float(bill.parts)
	card._process(0.1)
	assert_string_contains(card._why.text, Settings.glyph("interact"))
	assert_true(card._why.visible)
	assert_true(card._reward_row.visible)
	assert_false(card._chips.visible)
	card._process(60.0)
	assert_true(card._why.visible, "keep the interaction key visible")
	assert_true(card._reward_row.visible)
	assert_eq(card._reward_row.get_child(1).currency, "parts")
	assert_eq(card._reward_row.get_child(2).text, Currencies.exact_text(bill.parts))
	assert_false(card._count.visible)
	var radio := Subtitles.new()
	var prev := Subtitles.current
	add_child_autofree(radio)
	radio.queue_line("Crossing", "wren")
	card._process(0.1)
	assert_false(card._reward_row.visible, "one voice at a time")
	radio.clear()
	Subtitles.current = prev
	GameState.currencies.parts = BigNum.from_float(bill.parts - 1)
	card._process(0.1)
	assert_true(card._chips.visible)
	assert_false(card._reward_row.visible, "a detour can spend the last Part")


func test_gantry_wake_boosts_a_second_crew_sale_in_the_same_frame() -> void:
	_attach_sites()
	assert_true(_yard.wake(_world.objectives.plan_site(2), true))
	var gantry := _world.objectives.plan_site(3)
	var cost := HubPlan.wake_cost(PLANET)
	GameState.currencies.cubes = BigNum.from_float(cost.cubes)
	GameState.currencies.parts = BigNum.from_float(cost.parts)
	var cfg := Hub.far_cfg()
	var first := 32.0 * float(cfg.sell_growth) / float(cfg.pace)
	_crew.cash(32.0, HOME)
	assert_almost_eq(_crew.cashed, first, 0.001)
	assert_true(_yard.wake(gantry))
	var before := _balance("cubes")
	_crew.cash(32.0, _crew.hubs[gantry])
	var boosted := first * float(cfg.sell_growth)
	assert_almost_eq(_balance("cubes") - before, boosted, 0.001)
	assert_almost_eq(_crew.cashed, first + boosted, 0.001)


func test_gantry_tracks_the_crew_clearing_the_ruin_then_charges_for_the_repair() -> void:
	_attach_sites()
	var o := _world.objectives
	var site := o.plan_site(3)
	HubPlan.state(o.plan_site(2))["woken"] = true
	_visit(site)
	HubPlan.state(site)["clean_best"] = 4
	FarYard.mark_built(site, FarYard.BIN)
	FarYard.mark_built(site, "bench")
	FarYard.mark_built(site, "bot_bay")
	_crew.spawn("scoopie", 0, _crew.hubs[site], _crew.hubs[site])
	o.chain = o.chain.filter(func(d: Dictionary) -> bool: return d["id"] == "hub_wake_3")
	o.step = 0
	o.waypoint = autofree(Waypoint.new())
	var op := WeighStation.new()
	add_child_autofree(op)
	op.world = _world
	_world.outposts = op
	op.cfg = Outposts.load_cfg()
	op._globe = true
	for entry: Dictionary in HubPlan.entries(PLANET):
		op.hub_index = int(entry["site"])
		if op.hub_index != site and HubPlan.is_main(PLANET, op.hub_index):
			assert_eq(op.repair_cost(), {"cubes": 450.0, "parts": 26.0})
			op._set_level(0, 1)
			assert_eq(op.repair_cost(), {"cubes": 720.0, "parts": 42.0})
	op.hub_index = site
	assert_eq(op.repair_cost(), {"cubes": 450.0, "parts": 26.0}, "repairs in other towns do not change this bill")
	for cell: int in [_sm.regions[site][14], _sm.regions[site][15]]:
		var ruin := Ruin.new()
		op.add_child(ruin)
		ruin.position = _field.hex_center(cell)
		ruin.anchor = Node3D.new()
		ruin.add_child(ruin.anchor)
		ruin.anchor.position.x = 1.0
		op.items.append(ruin)
		op.spots.append({"hex": cell})
		_world.orbit.crews.work_cell(cell, 0.5)
	assert_eq(_yard.current_step(site)["do"], "outposts")
	var guide := preload("res://systems/glim/glim_guide.gd").new()
	o._refresh()
	assert_eq(o.target_hex, op.spots[0]["hex"])
	assert_eq(o.step_target(o.current())["pos"], op.items[0].anchor.global_position)
	assert_eq(o.progress()[1], "50% / 90%")
	assert_true(o.step_price().is_empty())
	var first := guide.town_cue(o, o.current())
	assert_string_contains(first.text, "marked hex")
	var remote := int(op.spots[1]["hex"])
	_world.orbit.crews.work_cell(remote, 0.1001)
	assert_string_contains(op.prompt(1), "89% / 90%")
	assert_false(op.repair(1, false), "just below the gate")
	_world.orbit.crews.work_cell(remote, 0.1)
	assert_eq(op.clean_fraction(1), op.clean_needed())
	assert_string_contains(op.prompt(1), "Repair outpost")
	GameState.currencies["cubes"] = BigNum.from_float(450.0)
	GameState.currencies["parts"] = BigNum.from_float(25.0)
	assert_eq(o.step_price(), op.repair_cost(1))
	assert_eq(o.step_target(o.current())["to"], "hex", "one Part short")
	assert_false(op.repair(1, false))
	GameState.currencies["parts"] = BigNum.from_float(26.0)
	o._refresh()
	assert_eq(o.target_hex, -1)
	assert_eq(o.step_target(o.current())["pos"], op.items[1].anchor.global_position, "the crew finished this hex")
	assert_eq(guide.town_cue(o, o.current()).id, first.id, "one Juno cue for both phases")
	assert_true(op.repair(1, false))
	assert_eq(_balance("cubes"), 0.0)
	assert_eq(_balance("parts"), 0.0)
	assert_eq(_yard.current_step(site)["do"], "wake")
	assert_string_contains(o.current()["desc"], "Gantry Crane")
	assert_eq(o.step_price(), HubPlan.wake_cost(PLANET))


func _station() -> bool:
	var site := HubPlan.next_site(PLANET)
	var first := site == FarYard.rocket_base(PLANET)
	var label := HubPlan.hub_name(PLANET, site)
	assert_true(HubPlan.listed(PLANET, site))
	assert_false(_yard.needs_supply_upgrade(site))
	if not first:
		assert_true(Hub.rocket_built())
		# The 3D HubHop and OrbitSites callbacks normally record this landing.
		GameState.orbit["rocket_owned"] = true
		GameState.orbit["rocket_site"] = site
		if HubPlan.restored_main(PLANET) == 2:
			GameState.flags["rocket_frame_bent"] = true
	_visit(site)
	for n: int in 9:
		var step := _yard.current_step(site)
		match step.get("do", ""):
			"clean":
				var target := int(step["need"])
				if not _work(label, {}, func() -> bool: return _yard.cleaned_here(site) >= target):
					return false
				_mark("%s clear %d" % [label, target])
			"build":
				var id := str(step["id"])
				if not _work(id, FarYard.cost(PLANET, id)):
					return false
				assert_true(_builds.build(site, id))
			"robot":
				if not _hire_here("scoopie"):
					return false
			"outposts":
				if not _outpost(site):
					return false
			"wake":
				if not _work(label, HubPlan.wake_cost(PLANET)):
					return false
				assert_true(_yard.wake(site))
				assert_eq(Hub.far_restored(), HubPlan.woken_count(PLANET))
				_mark(label)
				if first:
					assert_true(FarYard.rocket_wanted(PLANET, site))
					if not _work("first rocket", YardBuilds.def("shuttle")["cost"]):
						return false
					assert_true(_builds.build_rocket(site))
					assert_true(_world.orbit.sites.rocket_unlocked())
					_mark("First rocket")
				return HubPlan.restored_main(PLANET) == HubPlan.main_total(PLANET) or _hire_here("haulbug")
			_:
				break
	fail_test(_report("station blocked: %s %s" % [label, _yard.current_step(site)]))
	return false


func _research() -> bool:
	_visit(0)
	if not _work("tower II", SignalTower.next_cost()):
		return false
	var tower := SignalTower.new()
	add_child_autofree(tower)
	tower._use()
	_mark("tower II")
	if not _work("research desk", BenchTiers.next_cost()):
		return false
	assert_true(BenchTiers.buy(_world), BenchTiers.block_reason(_world))
	var beam := "scoop_beam"
	if not _work(beam, {"cubes": Research.cost(beam).to_float()}):
		return false
	assert_true(Research.start(beam))
	_advance(Research.duration(beam) + 1.0)
	assert_true(Research.has(beam))
	_mark("Scoop Beam")
	return true


func _rocket_upgrade() -> bool:
	assert_true(HubPlan.at_limit(PLANET))
	if not _work("rocket", RocketTiers.next_def()["cost"]):
		return false
	assert_true(RocketTiers.upgrade(), RocketTiers.blocker())
	assert_false(HubPlan.at_limit(PLANET))
	_mark("rocket Mk %d" % RocketTiers.tier())
	return true


## Every raw bale is either on the ground, in a hopper, carried, or sold.
## The difference between these two snapshots must be precisely what reached
## the wallet after one application of the trade multiplier. The test feeds
## no player bales into the crew and every cleaner is the same model.
func _raw_sold() -> float:
	var collected := 0.0
	var pending := 0.0
	for robot: Dictionary in _crew.robots():
		collected += float(robot["log"]["junk"]) - float(robot["hopper"])
		for value: float in robot["carry"]:
			pending += value
	for bale: Dictionary in _crew.bales:
		pending += float(bale["value"])
	return CrewRate.units_value(_crew.robots(), collected) - pending


func _accept_offer(row: String) -> bool:
	var card := _world.objectives.current()
	assert_true(ObjectiveCard.why_stays(_world.objectives, card))
	assert_eq(_world.objectives.step_target(card)["to"], "hex", "players can still clear the highlighted hex")
	var target := BenchBots.opening_row(_fleet, _world.objectives.bench_row())
	assert_eq(target, ["bots", row], "the local bay opens on the recommended row")
	for entry: Dictionary in BenchBots.rows(_fleet, func() -> Vector3: return _focus.global_position):
		if entry["id"] == row and entry["state"] == "ready":
			if entry["act"].call():
				_mark(row)
				return true
	fail_test(_report("missing offer: " + row))
	return false


func _awaiting_drive() -> Node3D:
	_attach_sites()
	var o := _world.objectives
	var site := o.plan_site(6)
	_visit(site)
	for entry: Dictionary in HubPlan.entries(PLANET):
		var s: int = entry["site"]
		if s > 0 and HubPlan.is_main(PLANET, s):
			HubPlan.state(s)["woken"] = true
			GameState.flags["rocket_piece_" + str(entry["piece"]["id"])] = true
	GameState.orbit["rocket_owned"] = true
	GameState.orbit["rocket_site"] = site
	GameState.upgrades["compartment_size"] = 1
	FarYard.mark_built(site, FarYard.BIN)
	FarYard.mark_built(site, "bench")
	FarYard.mark_built(site, "bot_bay")
	Research.grant("haul_rig")
	_crew.spawn("scoopie", 1, _crew.hubs[site], _crew.hubs[site])
	_crew.spawn("haulbug", 0, HOME, HOME)  # this hauler can't sell the local crew's bales
	var pad := Node3D.new()
	add_child_autofree(pad)
	pad.position = Vector3(4, 5, 6)
	_world.orbit.sites.rocket_spot = pad
	o.step = o.chain.size()
	_world.goals.chain = _world.goals.chain.filter(func(g: Dictionary) -> bool: return g["id"] == "home_drive_5")
	Homeward.hud_override = 0.25
	return pad


func test_funded_flight_keeps_the_real_price_and_rocket_directions_together() -> void:
	_awaiting_drive()
	var o := _world.objectives
	var cost: Dictionary = Homeward.next_drive()["cost"]
	GameState.currencies["cubes"] = BigNum.from_float(cost.cubes)
	GameState.currencies["parts"] = BigNum.from_float(cost.parts)
	var card := ObjectiveCard.new()
	card.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(card)
	card.bind(o)
	card._set_texts(o.current())
	assert_eq(o.current().id, "home_drive_5")
	assert_true(card._reward_row.visible)
	assert_string_contains(card._why.text, "Other planets")
	assert_eq(card._reward, cost)
	assert_eq(card._reward_row.get_child(0).text, tr("Cost"))
	assert_lte(card.get_combined_minimum_size().x, ObjectiveCard.W)


## [last-tenth] The card of the funded drive also says what to do meanwhile: the next town, one at a
## time, and once Lumi is there, how to wake it.
func test_the_funded_drive_names_the_next_town_and_helps_there() -> void:
	_awaiting_drive()
	var o := _world.objectives
	var cost: Dictionary = Homeward.next_drive()["cost"]
	GameState.currencies["cubes"] = BigNum.from_float(cost.cubes)
	GameState.currencies["parts"] = BigNum.from_float(cost.parts)
	GameState.flags["rocket_tier"] = RocketTiers.max_tier()
	var town := FreePlay.next_town(PLANET)
	assert_gt(town, 0, "an optional town is left")
	assert_false(HubPlan.is_main(PLANET, town))
	var card := ObjectiveCard.new()
	card.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(card)
	card.bind(o)
	card._set_texts(o.current())
	assert_string_contains(card._why.text, HubPlan.hub_name(PLANET, town))
	assert_string_contains(card._why.text, "Other planets")
	assert_eq(card._reward, cost)
	_visit(town)
	o._refresh_route()
	assert_eq(o.current().get("id"), "visit_%d" % town, "in the town the card leads its wake-up")
	HubPlan.state(town)["woken"] = true
	o._refresh_route()
	assert_eq(o.current().get("id"), "home_drive_5")
	assert_ne(FreePlay.next_town(PLANET), town, "the next one follows")


func test_launch_from_the_drive_purchase_saves_only_the_earned_reward() -> void:
	_awaiting_drive()
	var goals := _world.goals
	goals.load_chain()
	var flight := goals.chain.filter(func(g: Dictionary) -> bool: return g.id in ["home_drive_5", "home_land_1"])
	goals.chain = flight
	var cost: Dictionary = Homeward.next_drive().cost
	GameState.currencies.cubes = BigNum.from_float(cost.cubes)
	GameState.currencies.parts = BigNum.from_float(cost.parts)
	assert_eq(_world.objectives.current().id, "home_drive_5")
	assert_true(Homeward.buy_drive())
	HomewardDirector.on_drive_built(_world, true)
	# The player can launch from the same paused map without a world tick.
	var boarding := GameState.to_dict()
	assert_eq(BigNum.from_serialized(boarding.currencies.cubes).to_float(), 5000.0)
	assert_eq(boarding.flags.get("goals_done", []).count("home_drive_5"), 1)
	assert_eq(_world.objectives.current().id, "home_land_1")
	GameState.from_dict(boarding)
	Homeward.make_planet_world(1)
	Homeward.mirror_stats()
	goals.load_chain()
	goals.chain = flight
	assert_true(_world.objectives._fold_front())
	assert_eq(_balance("cubes"), 10000.0, "only the landing reward is left on return")
	assert_eq(GameState.flags.goals_done.count("home_drive_5"), 1)


func test_early_fifteen_percent_keeps_the_drive_bill_and_offers_only_small_local_help() -> void:
	var pad := _awaiting_drive()
	var o := _world.objectives
	var cost: Dictionary = Homeward.next_drive()["cost"]
	var reserve := float(cost.parts) + _fleet.build_parts("haulbug").to_float()
	GameState.currencies["cubes"] = BigNum.from_float(110000)
	GameState.currencies["parts"] = BigNum.from_float(reserve - 1.0)
	assert_eq(Homeward.repair_blocker(), "")
	assert_ne(o.bench_row(), ["bots", "build_haulbug"], "keep every flight Part in reserve")
	GameState.currencies["parts"] = BigNum.from_float(reserve)
	assert_eq(o.current().id, "home_drive_5")
	assert_eq(o.step_price(), cost)
	assert_almost_eq(float(o.progress()[0]), 110000.0 / float(cost.cubes), 0.0001)
	assert_string_contains(o.current().desc, "Haul Bug")
	# Near the price the player can simply ignore the offer and keep selling.
	GameState.currencies["cubes"] = BigNum.from_float(float(cost.cubes) * 0.9)
	assert_eq(o.bench_row(), [])
	assert_string_contains(o.current().desc, "Sell full bales")
	GameState.currencies["cubes"] = BigNum.from_float(float(cost.cubes))
	assert_eq(o.step_target(o.current()).pos, pad.position)
	assert_false(o.current().has("_launch_work"))
	GameState.currencies["cubes"] = BigNum.from_float(110000)
	if not _accept_offer("build_haulbug"):
		return
	assert_eq(_balance("parts"), float(cost.parts))
	for tool: String in ["compartment_size", "multi_lock"]:
		assert_eq(o.bench_row(), ["patch", tool])
		assert_string_contains(o.current().desc, Economy.upgrade_defs[tool].name)
		assert_eq(o.step_price(), cost)
		assert_eq(o.step_target(o.current()).to, "hex")
		assert_eq(Economy.buy_upgrade(tool), 1)
	assert_eq(o.bench_row(), [])
	assert_string_contains(o.current().desc, "Sell full bales")
	GameState.currencies["cubes"] = BigNum.from_float(float(cost.cubes))
	GameState.currencies["parts"] = BigNum.from_float(float(cost.parts) - 1.0)
	assert_eq(o.step_target(o.current()).to, "hex")
	assert_string_contains(o.current().desc, "Parts")
	GameState.currencies["parts"] = BigNum.from_float(float(cost.parts))
	assert_eq(o.step_target(o.current()).pos, pad.position)
	assert_true(Homeward.buy_drive())


func test_last_cube_request_leads_from_the_field_to_a_paid_claim_then_the_rocket() -> void:
	var pad := _awaiting_drive()
	var o := _world.objectives
	_yard.counter = Node3D.new()
	add_child_autofree(_yard.counter)
	_yard.counter.position = Vector3(6, 7, 8)
	_world.patch = Pilot.new()
	_world.patch.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(_world.patch)
	var bill: Dictionary = Homeward.next_drive()["cost"]
	GameState.currencies["cubes"] = BigNum.from_float(110302.0)
	GameState.currencies["parts"] = BigNum.from_float(5992.0)
	GameState.world["hub_level"] = 5
	GameState.flags["bench_tier"] = 3
	var board: Contracts = autofree(Contracts.new())
	_world.contracts = board
	board.world = _world
	var screen: UpgradesScreen = autofree(UpgradesScreen.new())
	screen.fleet = _fleet
	_world.patch.position = _yard.counter.position + Vector3.RIGHT * 7.0
	assert_eq(o.bench_row(), ["bots", "build_haulbug"])
	_world.patch.position = _yard.counter.position
	assert_eq(screen.objective_row(), ["patch", "bench_tier"], "skipping the hauler still allows board jobs")
	assert_true(BenchTiers.buy(_world))
	_world.patch.position += Vector3.RIGHT * 40.0
	Contracts.slots().clear()
	for tpl: String in ["clean_hexes", "scoop"]:
		var job := Contracts.make_offer(Contracts.template(tpl), 3)
		Contracts.accept_slot(job, board.live_value(job))
		Contracts.slots().append(job)
	var order: Dictionary = Contracts.slots()[1]
	var n := int(order.n)
	GameState.inc_stat("hexes_cleaned", 7)
	GameState.inc_stat("junk_scooped", n - 1)
	Contracts.step(Contracts.state(), 0.5, board.live_value, board.new_offer)
	assert_eq(Contracts.slots()[0].state, "done")
	var task := o.current()
	assert_eq(task.id, "home_drive_5")
	assert_eq(task._launch_work.get("cue"), "request", "a finished Parts job and an affordable hauler can both wait")
	assert_string_contains(task.desc, Contracts.text_of(order))
	assert_string_contains(task.desc, "%d/%d" % [n - 1, n])
	assert_false(task.desc.contains("Reward"), "don't show the drive bonus as the order's value")
	assert_eq(o.step_target(task).to, "hex")
	assert_eq(o.step_price(), bill)
	# Other deliveries have covered most of the bill. This pickup finishes
	# the order. The player still has to claim it to receive any money.
	GameState.currencies["cubes"] = BigNum.from_float(float(bill.cubes) - 1.0)
	assert_eq(o.current()._launch_work.get("cue"), "fund_drive", "a last sale beats unfinished work")
	EventBus.junk_scooped.emit("metal", Vector3.ZERO)
	Contracts.step(Contracts.state(), 0.5, board.live_value, board.new_offer)
	assert_false(Homeward.cost_ok(bill))
	assert_eq(o.current()._launch_work.get("cue"), "claim")
	assert_eq(o.step_target(o.current()).pos, _yard.counter.position)
	assert_eq(screen.objective_row(), ["contracts", "claim"])
	GameState.currencies["cubes"] = BigNum.from_float(float(bill.cubes))
	assert_eq(o.step_target(o.current()).pos, pad.position, "a last crew sale can bypass the claim")
	GameState.currencies["cubes"] = BigNum.from_float(float(bill.cubes) - 1.0)
	var price := WorldEvents.progress_cubes(float(order.income_s))
	var before := _balance("cubes")
	assert_eq(board.claim(1), price)
	assert_eq(board.claim(1), 0.0)
	assert_almost_eq(_balance("cubes"), before + price, 0.0001)
	assert_false(o.current().has("_launch_work"))
	assert_eq(o.step_target(o.current()).pos, pad.position)
	assert_true(Homeward.buy_drive(), "the other request never gates launch")


func _finish_work(active: bool, cost: Dictionary) -> void:
	var o := _world.objectives
	if not _accept_offer("build_haulbug"):
		return
	assert_eq(_fleet.robot_total(), 13)
	if active:
		if not _accept_offer("build_scoopie"):
			return
		assert_eq(_fleet.crew_size("clean"), 2)
	else:
		assert_true(_fleet.upgrade_tier("scoopie"))
	# No new yard or extra multiplier during this interval.
	var cfg := Hub.far_cfg()
	var trade := pow(float(cfg["sell_growth"]), 5) / float(cfg["pace"])
	assert_almost_eq(Hub.trade_mult(), trade, 0.0001)
	var paid := _crew.cashed
	var raw := _raw_sold()
	var prior_sales := 0.0
	var start := float(GameState.stats["time_played"])
	_max_gap = 0.0
	_prev = start
	var previous := ""
	var funded := false
	var begin_loads := _loads
	while float(GameState.stats["time_played"]) - start < 3600.0:
		Homeward.store_current(Homeward.measure_current())
		var card := o.current()
		var step := str(card.get("id", ""))
		if step != previous:
			_mark("goal " + step)
			previous = step
		if not funded and Homeward.cost_ok(cost):
			_mark("drive funded")
			funded = true
		if funded:
			assert_true(Homeward.cost_ok(cost), "every suggested purchase must keep the drive funded")
			var offered := str(card.get("_launch_work", {}).get("bay", ""))
			if not offered.is_empty():
				assert_true(offered in ["tier_scoopie", "tier_haulbug"], "only a shared upgrade can use surplus")
				var req := _fleet.tier_requirements(offered.trim_prefix("tier_"))
				assert_true(req.get("ok", false))
				assert_gte(_balance("cubes") - req.cost.to_float(), float(cost.cubes))
				assert_gte(_balance("parts") - req.parts.to_float(), float(cost.parts))
		if Homeward.leave_ready(0) and funded:
			break
		if not active:
			_advance(60.0)
		elif step == "tier_1":
			prior_sales = _raw_sold() - raw
			assert_almost_eq(_crew.cashed - paid, prior_sales * trade, 0.01, "Mk I sales reconcile before upgrading")
			if not _fleet.upgrade_tier("scoopie"):
				fail_test(_report("the advertised Mk II upgrade failed"))
				return
			_mark("Mk II Scoopies")
			# The higher efficiency applies to new bales, not old stock.
			raw = _raw_sold()
		elif _fleet.tier_of("haulbug") == 0 and card.get("_launch_work", {}).get("bay", "") == "tier_haulbug":
			if not _accept_offer("tier_haulbug"):
				return
		else:
			if step == "pct_25" and not funded:
				assert_eq(o.step_price(), cost)
			if not _sell_load(not funded):
				fail_test(_report("out of local junk before Mk V"))
				return
			_advance(10.0)
	var raw_delta := prior_sales + _raw_sold() - raw
	assert_gt(raw_delta, 0.0)
	assert_almost_eq(_crew.cashed - paid, raw_delta * trade, 0.01, "each delivered bale was paid exactly once")
	if active:
		assert_eq(_fleet.tier_of("scoopie"), 1)
		assert_eq(_fleet.tier_of("haulbug"), 1)
		assert_gt(_loads, begin_loads)
	else:
		assert_eq(_loads, begin_loads)
	print("[departure] %s last stretch %.1fm, +%d loads, longest payoff gap %.1fm before %s, verified %.0f raw × %.2f = %.0f crew sales" % [
		"active" if active else "crew only", (float(GameState.stats["time_played"]) - start) / 60.0,
		_loads - begin_loads, _max_gap / 60.0, _max_label, raw_delta, trade, _crew.cashed - paid])
	assert_lte(_max_gap, 20.0 * 60.0, "a milestone or purchase opportunity within 20 simulated minutes")


func _drive(active: bool) -> void:
	assert_eq(HubPlan.restored_main(PLANET), 6)
	assert_eq(_fleet.robot_total(), 12)
	assert_false(GameState.flags.get("rocket_frame_bent", false))
	assert_eq(Homeward.repair_blocker(), "")
	assert_eq(_world.objectives.step, _world.objectives.chain.size(), "all story objectives paid in order")
	assert_eq(RocketTiers.tier(), 3)
	var cost: Dictionary = Homeward.next_drive()["cost"]
	assert_false(Homeward.leave_ready(0))
	assert_false(Homeward.buy_drive())
	_finish_work(active, cost)
	_mark("ready for Mk V")
	assert_true(Homeward.leave_ready(0), Homeward.leave_text(0))
	assert_ne(SystemMap.launch_blocker(null, 1), "", "Ochre needs Mk V")
	var wallet := [_balance("cubes"), _balance("parts")]
	assert_true(Homeward.buy_drive(), Homeward.drive_blocker())
	assert_eq(Homeward.drive(), 5)
	assert_almost_eq(_balance("cubes"), wallet[0] - float(cost["cubes"]), 0.001)
	assert_almost_eq(_balance("parts"), wallet[1] - float(cost["parts"]), 0.001)
	assert_eq(SystemMap.launch_blocker(null, 1), "", "the system map permits the flight")
	_mark("paid Mk V")


func test_earn_a_flight_from_a_fresh_verdance(active = use_parameters([true, false])) -> void:
	_play_opening(false, "compactor_pressure")
	GameState.flags["wend_local_route"] = true
	_attach_sites()
	if not _equipment(["lift_strength", "scoop_speed", "carry_stack"]) or not _base():
		return
	if not _equipment(["multi_lock", "compartment_size", "scoop_speed"]) or not _cross():
		return
	if not _equipment(["compartment_size", "carry_stack", "multi_lock"]) or not _station():
		return
	if not _equipment(["compartment_size", "compactor_pressure", "tread_speed"]) or not _station():
		return
	if not _research() or not _rocket_upgrade() or not _base():
		return
	if not _equipment(["compartment_size", "carry_stack", "scoop_speed"]) or not _station():
		return
	if not _base() or not _equipment(["compartment_size", "compactor_pressure"]) or not _station():
		return
	if not _rocket_upgrade() or not _base():
		return
	if not _equipment(["compartment_size", "carry_stack"]) or not _station():
		return
	_drive(active)


func test_a_slow_west_bank_brings_back_the_crew_tip_and_follows_the_order() -> void:
	_attach_sites()
	_river.so.w = _scene
	GameState.flags["bench_tier"] = 2  # the start yard's Bot Bay
	Research.grant("salvage_logic")
	var o := _world.objectives
	o.chain = o.chain.filter(func(d: Dictionary) -> bool: return d.id == "hub_fly_2")
	o.step = 0
	var price := {"cubes": _fleet.build_cost("scoopie").to_float(), "parts": _fleet.build_parts("scoopie").to_float()}
	var repair := _river.cost()
	GameState.currencies.cubes = BigNum.from_float(float(price.cubes) + float(repair.get("cubes", 0)))
	GameState.currencies.parts = BigNum.from_float(float(price.parts) + float(repair.get("parts", 0)))
	var task := o.current()
	assert_eq(task.id, "wend_approach")
	assert_false(task.has("_launch_work"), "the bank speaks first")
	o._tip_tick(Objectives.BANK_TIP_S, task)
	task = o.current()
	assert_string_contains(task._launch_work.bay, "build_")
	assert_eq(task.desc, task._launch_work.why)
	assert_eq(o.step_target(task).row, ["bots", task._launch_work.bay])
	assert_eq(o.step_target(task).to, "hex", "the beam stays on the cleaning")
	GameState.currencies.parts = BigNum.from_float(float(price.parts) + float(repair.get("parts", 0)) - 1.0)
	assert_false(o.current().get("_launch_work", {}).has("bay"), "the bridge's Parts are never offered away")
	GameState.currencies.parts = BigNum.zero()
	assert_eq(o.current().get("_launch_work", {}).get("cue"), "parts")
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = {"0": {"type": "scoopie", "paid": price, "left": 30.0}}
	task = o.current()
	assert_eq(task._launch_work.cue, "assembling")
	assert_string_contains(task.desc, "Keep cleaning")
	GameState.flags["bay_orders_" + PlanetSteps.planet()]["0"].left = 0.0
	task = o.current()
	assert_eq(task._launch_work.cue, "release")
	assert_eq(o.step_target(task).row, ["bots", "build_scoopie"])
	assert_ne(o.step_target(task).to, "hex", "a finished robot is worth the walk")
	GameState.flags.erase("bay_orders_" + PlanetSteps.planet())
	o._tip_tick(1.0, {"id": "wend_repair", "type": "other"})
	assert_false(o.current().has("_launch_work"), "a new job starts its own clock")
