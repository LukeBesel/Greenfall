extends GutTest
## F004. The yard an order was heading for runs out of dirty ground while the
## robot is still being built. It must go where there is work it can reach,
## be paid for once, and move no robot that already has a yard.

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


## Two yards with Bays. Home has two Scoopies and three dirty hexes; the far yard one Scoopie
## and two dirty hexes, so the next Scoopie is routed to the far yard.
func _two_yards() -> Dictionary:
	GameState.orbit = {"bot_bays": {"1": true}}
	HubPlan.state(1).woken = true
	var crew := _crew()
	var far := _g5.cell_at(-_g5.centers[100])
	crew.hubs = PackedInt32Array([100, far])
	crew.rings = 8
	crew.cells.junk.fill(0.0)
	var dirty := {100: [], far: []}
	for k: int in 3:
		crew.cells.set_junk(_g5.neighbors(100)[k], 1.0)
		dirty[100].append(_g5.neighbors(100)[k])
	for k: int in 2:
		crew.cells.set_junk(_g5.neighbors(far)[k], 1.0)
		dirty[far].append(_g5.neighbors(far)[k])
	crew.spawn("scoopie", 0, 100, 100)
	crew.spawn("scoopie", 0, 100, 100)
	crew.spawn("scoopie", 0, far, far)
	crew.tick(crew.far_every)
	var world := _world(crew)
	(world.get("orbit") as SliceOrbit).globe.sites.append({"cell": far})
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["mix"] = {"scoopie": 1}
	var f := BotFabricator.attach(world)
	f.set_process(false)
	f.only_types = ["scoopie", "haulbug"]
	f.cap = 8
	_give(5000.0, 500.0)
	var ledger := HireLedger.new()
	ledger.fleet_fn = func() -> int: return crew.robots().size()
	ledger.watch(f)
	return {"crew": crew, "world": world, "fab": f, "ledger": ledger, "far": far, "dirty": dirty}


## Where every robot is and which yard it belongs to.
func _roster(crew: SphereCrew) -> Array:
	var out := []
	for u: Dictionary in crew.units:
		out.append([str(u.name), int(u.hub), int(u.rec.cell)])
	return out


func _clear(crew: SphereCrew, cells: Array) -> void:
	for c: int in cells:
		crew.cells.set_junk(c, 0.0)


func test_the_robot_goes_to_the_yard_that_still_has_work(reload: bool = use_parameters([false, true])) -> void:
	var s := _two_yards()
	var crew: SphereCrew = s.crew
	var f: BotFabricator = s.fab
	var ledger: HireLedger = s.ledger
	watch_signals(EventBus)
	var price := BotFabricator.robot_cost("scoopie", "verdance")
	var before := _wallet()
	f.tick(1.0)
	assert_eq(BotFabricator.state("verdance").cur, "scoopie")
	assert_eq(f.projected_site("scoopie"), 1, "dispatched toward the far yard")
	# The far yard's last dirty hexes are finished while the robot is on the table.
	_clear(crew, s.dirty[s.far])
	if reload:
		ledger.unwatch()
		f = _continue(s.world, 8)
		ledger.watch(f)
	var roster := _roster(crew)
	f.tick(f.build_seconds())
	assert_eq(f.built_count(), 1)
	var newest: Dictionary = crew.units.back()
	assert_eq(str(newest.type), "scoopie")
	assert_eq(int(newest.hub), 100, "home still has free dirty ground, the far yard none")
	assert_eq(_roster(crew).slice(0, roster.size()), roster, "no robot that had a yard was moved")
	for id: String in price:
		assert_almost_eq(float(_wallet()[id]), float(before[id]) - float(price[id]), 1e-6, "%s: charged once" % id)
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1)
	assert_signal_not_emitted(EventBus, "fabricator_order_refunded")
	assert_eq(ledger.check(), [] as Array[String])
	ledger.unwatch()


func test_with_no_work_left_anywhere_the_paid_robot_still_arrives_once_and_the_line_stops() -> void:
	var s := _two_yards()
	var crew: SphereCrew = s.crew
	var f: BotFabricator = s.fab
	var ledger: HireLedger = s.ledger
	watch_signals(EventBus)
	f.tick(1.0)
	_clear(crew, s.dirty[s.far])
	_clear(crew, s.dirty[100])
	var roster := _roster(crew)
	var after_payment := _wallet()
	f.tick(f.build_seconds())
	assert_eq(f.built_count(), 1, "it was paid for: it is delivered")
	assert_eq(_roster(crew).slice(0, roster.size()), roster)
	for more: int in 4:
		crew.tick(crew.far_every)
		f.tick(f.build_seconds())
	assert_eq(f.built_count(), 1, "nothing more is ordered without work")
	assert_eq(_wallet(), after_payment)
	assert_eq(f.display_status().get("waiting_for_work", false), true)
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1)
	assert_eq(ledger.check(), [] as Array[String])
	ledger.unwatch()


func test_work_only_at_a_yard_without_a_bay_does_not_pull_the_robot_there() -> void:
	var s := _two_yards()
	var crew: SphereCrew = s.crew
	var f: BotFabricator = s.fab
	var ledger: HireLedger = s.ledger
	f.tick(1.0)
	# Home is finished. The far yard keeps its work, and the save loaded has no Bay there.
	_clear(crew, s.dirty[100])
	GameState.orbit = {"bot_bays": {}}
	ledger.unwatch()
	f = _continue(s.world, 8)
	ledger.watch(f)
	var roster := _roster(crew)
	f.tick(f.build_seconds())
	assert_eq(f.built_count(), 1)
	assert_eq(int(crew.units.back().hub), 100, "a robot never opens a yard Lumi has not staffed")
	assert_eq(_roster(crew).slice(0, roster.size()), roster)
	assert_eq(ledger.check(), [] as Array[String])
	ledger.unwatch()


## The search for a counterexample: random yards, crews, dirt and Bays, the dirt of random
## yards finished while the Scoopie is on the table, with and without Continue in between.
func test_random_yards_never_send_a_paid_scoopie_past_open_work(run_seed: int = use_parameters([4, 404, 4004])) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	var redirected := 0
	var idle_arrivals := 0
	for trial: int in 40:
		GameState.flags.erase("fabricator")
		var crew := _crew()
		var yards := [100, _g5.cell_at(-_g5.centers[100]), _g5.cell_at(_g5.centers[100].cross(Vector3(0.3, 0.9, 0.1)).normalized())]
		var count := rng.randi_range(2, 3)
		var bays := {}
		GameState.orbit = {"bot_bays": bays}
		crew.hubs = PackedInt32Array(yards.slice(0, count))
		crew.rings = 8
		crew.cells.junk.fill(0.0)
		var dirty := {}
		for i: int in count:
			HubPlan.state(i).woken = true
			if i > 0 and rng.randf() < 0.75:
				bays[str(i)] = true
			dirty[i] = []
			for k: int in rng.randi_range(0, 3):
				crew.cells.set_junk(_g5.neighbors(yards[i])[k], 1.0)
				dirty[i].append(_g5.neighbors(yards[i])[k])
			for k: int in rng.randi_range(0, 2):
				crew.spawn("scoopie", 0, yards[i], yards[i])
		crew.tick(crew.far_every)
		var world := _world(crew)
		for i: int in range(1, count):
			(world.get("orbit") as SliceOrbit).globe.sites.append({"cell": yards[i]})
		var st := BotFabricator.state("verdance")
		st["built"] = true
		st["mix"] = {}
		var f := BotFabricator.attach(world)
		f.set_process(false)
		f.only_types = ["scoopie", "haulbug"]
		f.cap = 12
		_give(5000.0, 500.0)
		var ledger := HireLedger.new()
		ledger.fleet_fn = func() -> int: return crew.robots().size()
		ledger.watch(f)
		f.enqueue("scoopie")
		f.tick(1.0)
		var label := "seed %d trial %d" % [run_seed, trial]
		assert_eq(st.cur, "scoopie", label)
		var planned := f.projected_site("scoopie")
		for i: int in count:
			if rng.randf() < 0.5:
				_clear(crew, dirty[i])
		if rng.randf() < 0.5:
			ledger.unwatch()
			f = _continue(world, 12)
			ledger.watch(f)
		var open := []
		for i: int in count:
			if (i == 0 or bays.has(str(i))) and crew.can_employ_at(yards[i], "clean", false, true):
				open.append(yards[i])
		var roster := _roster(crew)
		f.tick(f.build_seconds())
		assert_eq(f.built_count(), 1, label)
		var hub := int(crew.units.back().hub)
		var site := yards.find(hub)
		assert_true(site == 0 or bays.has(str(site)), "%s: delivered to a yard with a Bay" % label)
		if open.is_empty():
			idle_arrivals += 1
		else:
			assert_has(open, hub, "%s: open work at %s, delivered to %d" % [label, open, hub])
			if planned >= 0 and yards[planned] != hub:
				redirected += 1
		assert_eq(_roster(crew).slice(0, roster.size()), roster, "%s: nobody else moved" % label)
		assert_eq(ledger.check(), [] as Array[String], label)
		ledger.unwatch()
		f.free()
		crew.free()
	gut.p("seed %d: 40 trials, %d redirected to another yard, %d arrived with no work anywhere" % [run_seed, redirected, idle_arrivals])
	assert_gt(redirected, 0, "the search did reach the case")
