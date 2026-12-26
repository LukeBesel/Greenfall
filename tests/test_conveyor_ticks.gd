extends GutTest
## Drive the same fixed ticks in different frame batches. The actual scale reads the loose
## cube after release, so losing its exit pose or releasing it twice changes the receipts.

const BATCH: Array[int] = [1, 2, 4, 8, 16, 32]


class Belt extends Conveyor:
	var looks := 0
	var poses := 0

	func _look_around() -> void:
		looks += 1
		super._look_around()

	func _place_on_line(line: Conveyor.Line, c: JunkCube, s: float) -> void:
		poses += 1
		super._place_on_line(line, c, s)


class Yard extends Node3D:
	var launching := false
	var patch: Node3D
	var machines := Stations.new()
	var belt := Belt.new()
	var depot := Depot.new()


class Pilot extends Node3D:
	var cargo: JunkCube

	func pop_carried_cube() -> JunkCube:
		var c := cargo
		cargo = null
		return c


var _saved: Array


func before_each() -> void:
	_saved = [GameState.world, GameState.stats, GameState.flags, GameState.currencies, GameState.upgrades,
		GameState._income_log, GameState._crew_sales, JunkCube.planet_radius, Settings.reduced_motion, Loader.active]
	GameState.flags = {}
	GameState.upgrades = {}
	JunkCube.planet_radius = 0.0
	Settings.reduced_motion = true
	Loader.active = false


func after_each() -> void:
	GameState.world = _saved[0]
	GameState.stats = _saved[1]
	GameState.flags = _saved[2]
	GameState.currencies = _saved[3]
	GameState.upgrades = _saved[4]
	GameState._income_log = _saved[5]
	GameState._crew_sales = _saved[6]
	JunkCube.planet_radius = _saved[7]
	Settings.reduced_motion = _saved[8]
	Loader.active = _saved[9]


func _yard() -> Yard:
	GameState.world = {}
	GameState.stats = {}
	GameState.currencies = {}
	GameState._income_log = []
	GameState._crew_sales = []
	var y := Yard.new()
	y.position = Vector3(123, 0, 82)
	y.rotation.y = 0.53
	add_child(y)
	y.machines.world = y
	y.add_child(y.machines)
	y.machines.conveyor = y.belt
	y.belt.stations = y.machines
	y.machines.add_child(y.belt)
	y.depot.bare = true
	y.depot.position = Stations.SCALE_POS
	y.add_child(y.depot)
	return y


func _drop(y: Yard, value: int, offset: float = 0.0) -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(float(value)), {"fill": 1.0})
	y.machines.add_loose(c, y.belt.hopper_pos() + Vector3(offset, 0.5, 0))
	return c


## One tick per frame is the original ordering. In a slow frame the sale must still
## happen on that very tick, before the following physics steps and the next drawing.
func _sale_ticks(hz: int, fps: int, globe: bool = false) -> Array[int]:
	var radius := JunkCube.planet_radius
	var y := _yard()
	if globe:
		JunkCube.planet_radius = 500.0
		y.rotation.x = 0.42
		y.position = y.basis.y * JunkCube.planet_radius
	var b := y.belt
	var scale_factor := y.depot.sell_factor()
	var loads: Array[JunkCube] = []
	for value: int in BATCH:
		loads.append(_drop(y, value))
	var far: JunkCube = _drop(y, 128, 40.0) if globe else null
	var cached: Array = []
	var ticks: Array[int] = []
	var receipts: Array[int] = []
	var dt := 1.0 / hz
	var paid := 0.0
	var tick := 0
	for frame: int in 20 * fps:
		for step: int in roundi(float(hz) / fps):
			tick += 1
			b._physics_process(dt)
			var before := y.depot.cashed
			y.depot._physics_process(dt)
			if globe and tick == 1:
				cached = y.depot._at_hand
				assert_has(cached, loads[0])
				assert_does_not_have(cached, far)
			elif globe and tick == 2:
				assert_true(is_same(cached, y.depot._at_hand), "the scale reused its nearby bales")
			if y.depot.cashed != before:
				ticks.append(tick)
				var balance := GameState.get_currency("cubes").to_float()
				receipts.append(roundi((balance - paid) / scale_factor))
				paid = balance
		b._process(1.0 / fps)
	assert_eq(receipts, BATCH, "each distinct value sold once in order at %d Hz / %d fps" % [hz, fps])
	assert_eq(y.depot.cashed, BATCH.size())
	assert_almost_eq(paid, 63.0 * scale_factor, 0.0001)
	assert_true(b.held_dicts().is_empty())
	assert_almost_eq(b.distance, 20.0 * b.speed(), 0.0001)
	assert_lte(b.looks, 20 * fps)
	var line: Conveyor.Line = b.lines["depot"]
	var turn := 0.25 + 0.3 + 0.75 / b.speed()
	if not ticks.is_empty():
		assert_eq(ticks[0], ceili(turn * hz) + ceili((line.total - 0.001) * hz / b.speed()))
	y.free()
	JunkCube.planet_radius = radius
	return ticks


func test_slow_physics_sells_on_the_same_ticks_at_15_30_and_60_fps() -> void:
	var hz := TickRate.SLOW_HZ
	var reference := _sale_ticks(hz, 60)
	for fps: int in [30, 15]:
		assert_eq(_sale_ticks(hz, fps), reference, "%d Hz / %d fps" % [hz, fps])
	assert_eq(_sale_ticks(hz, 15, true), reference, "four ticks per frame on a tilted planet")


func test_full_physics_and_an_eight_step_stress_case() -> void:
	var hz := TickRate.FULL_HZ
	var reference := _sale_ticks(hz, hz)
	for fps: int in [60, 30]:
		assert_eq(_sale_ticks(hz, fps), reference, "%d Hz / %d fps" % [hz, fps])
	# Deliberately beyond TickRate.FULL_STEPS. Real 15 fps play uses slow physics above.
	assert_eq(_sale_ticks(hz, 15), reference, "eight ticks without a drawing")


func test_one_world_look_still_sees_movement_and_new_deliveries_between_ticks() -> void:
	var y := _yard()
	var b := y.belt
	var stale := _drop(y, 4, 1.1)
	var moving := _drop(y, 8, 1.1)
	for i: int in 3:
		b._physics_process(1.0 / 60.0)
	assert_eq(b.looks, 1)
	stale.free()
	moving.position.x -= 0.3
	b._physics_process(1.0 / 60.0)
	assert_eq(b._pending, moving)
	assert_eq(b.looks, 1)
	y.free()
	y = _yard()
	b = y.belt
	b._physics_process(1.0 / 60.0)
	var late := _drop(y, 16)
	b._physics_process(1.0 / 60.0)
	assert_eq(b._pending, late, "a hauler arrived after the frame's look")
	assert_eq(b.looks, 1)
	y.free()


func test_belt_moves_each_tick_but_draws_once_and_saves_between_frames() -> void:
	var y := _yard()
	var b := y.belt
	var line: Conveyor.Line = b.lines["depot"]
	var c := JunkCube.create(BigNum.from_float(7.0), {})
	assert_true(b.restore_bale(c, {"belt_to": "depot", "belt_m": 0.4}))
	var start := c.global_position
	b.poses = 0
	for i: int in 4:
		b._physics_process(1.0 / 60.0)
	assert_eq(b.poses, 0)
	assert_eq(c.global_position, start)
	assert_almost_eq(float(line.items[0]["s"]), 0.4 + b.speed() / 15.0, 0.000001)
	b._process(1.0 / 15.0)
	assert_eq(b.poses, 1)
	assert_gt(c.global_position.distance_to(start), 0.03)
	assert_almost_eq(float(b._belt_mats[0].get_shader_parameter("scroll")), b.distance, 0.00001)
	b._physics_process(1.0 / 60.0)
	var held: Array = JSON.parse_string(JSON.stringify(b.held_dicts()))
	var local := c.position
	assert_eq(held.size(), 1)
	assert_almost_eq(float(held[0].belt_m), 0.4 + b.speed() / 12.0, 0.000001)
	y.free()
	y = _yard()
	y.machines._restore_held(held)
	line = y.belt.lines["depot"]
	assert_eq(line.items.size(), 1)
	assert_lt((line.items[0].cube as JunkCube).position.distance_to(local), 0.0001)
	assert_true(GameState.get_currency("cubes").is_zero())
	y.free()


func test_a_disabled_pilot_keeps_cargo_and_a_departure_freezes_the_turntable() -> void:
	var y := _yard()
	var b := y.belt
	var pilot := Pilot.new()
	y.add_child(pilot)
	y.patch = pilot
	pilot.position = b.hopper_pos()
	pilot.cargo = _drop(y, 10)
	pilot.cargo.set_carried(true)
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	b._physics_process(0.1)
	assert_not_null(pilot.cargo, "a shuttle crossing the pad keeps its cargo")
	pilot.process_mode = Node.PROCESS_MODE_INHERIT
	b._physics_process(0.1)
	b._process(0.2)
	assert_null(pilot.cargo)
	assert_not_null(b._pending)
	var left := b._turn_left
	var moved := b.distance
	y.launching = true
	b._physics_process(4.0)
	b._process(4.0)
	y.launching = false
	Loader.active = true
	b._physics_process(4.0)
	b._process(4.0)
	Loader.active = false
	assert_eq(b._turn_left, left)
	assert_eq(b.distance, moved)
	assert_eq(b.held_dicts().size(), 1)
	b._physics_process(left + 0.0001)
	assert_null(b._pending)
	assert_eq(b.lines["depot"].items.size(), 1)
	assert_eq(b.held_dicts().size(), 1, "resuming transfers sole ownership to the belt")
	y.free()


func test_full_recycler_blocks_the_hopper_and_only_counts_a_retry_once() -> void:
	var y := _yard()
	var b := y.belt
	y.machines._spawn_recycler()
	var r := y.machines.recycler
	var line: Conveyor.Line = b.lines["recycler"]
	for i: int in Recycler.MAX_QUEUE:
		r.restore_queued(JunkCube.create(BigNum.from_float(8.0), {}), {})
	var front := JunkCube.create(BigNum.from_float(12.0), {})
	var behind := JunkCube.create(BigNum.from_float(16.0), {})
	b.restore_bale(front, {"belt_to": "recycler", "belt_m": line.total - 0.005})
	var tail := line.total - 1.3
	b.restore_bale(behind, {"belt_to": "recycler", "belt_m": tail})
	var gap: float = y.machines.def("conveyor")["gap"]
	while tail > gap + behind.size:
		tail -= gap + behind.size * 0.5
		var extra := JunkCube.create(BigNum.from_float(4.0), {})
		b.restore_bale(extra, {"belt_to": "recycler", "belt_m": tail})
	var count := line.items.size()
	y.machines.route_n = 2
	y.machines.route_count = 1
	var waiting := _drop(y, 32)
	for frame: int in 10:
		for step: int in 4:
			b._physics_process(1.0 / 60.0)
		b._process(1.0 / 15.0)
	assert_eq(line.items.size(), count)
	assert_false(line.entry_free(gap))
	assert_gt(b.looks, 1, "the blocked entrance was retried")
	assert_eq(y.machines.route_count, 1)
	assert_false(waiting.claimed or waiting.carried)
	assert_eq(float(line.items[0].s), line.total)
	assert_almost_eq(float(line.items[1].s), line.total - gap - behind.size * 0.5, 0.0001)
	assert_true(GameState.get_currency("cubes").is_zero())
	r.recycle(r.queue[0])
	b._physics_process(1.0 / 60.0)
	assert_eq(r.queue.size(), Recycler.MAX_QUEUE)
	assert_eq(r.queue.back(), front)
	assert_eq(line.items.size(), count - 1)
	assert_eq(line.items[0].cube, behind)
	for frame: int in 60:
		for step: int in 4:
			b._physics_process(1.0 / 60.0)
		b._process(1.0 / 15.0)
	assert_eq(y.machines.route_count, 2, "one admission after the retries")
	assert_eq(line.items.size(), count)
	assert_eq(line.items[-1].cube, waiting)
	assert_true(b.lines["depot"].items.is_empty())
	assert_eq(float(GameState.stats.bales_recycled), 1.0)
	assert_eq(b.held_dicts().size() + r.held_dicts().size(), Recycler.MAX_QUEUE + count)
	y.free()


func test_release_uses_the_tilted_exit_before_the_next_picture() -> void:
	var y := _yard()
	y.rotation.x = 0.42
	var b := y.belt
	var line: Conveyor.Line = b.lines["depot"]
	var c := JunkCube.create(BigNum.from_float(9.0), {})
	b.restore_bale(c, {"belt_to": "depot", "belt_m": line.total - 0.5})
	b._physics_process(0.6 / b.speed())
	var dir := line.dir_at(line.total)
	var tip := line.pts[-1] + Vector3.UP * (c.size * 0.5 + 0.01)
	var expected := b.to_global(tip + dir * 0.15)
	var velocity := b.global_basis * (dir * b.speed() + Vector3.DOWN * 0.3)
	assert_false(c.carried or c.claimed)
	assert_true(line.items.is_empty())
	assert_lt(c.global_position.distance_to(expected), 0.0001)
	assert_lt(c.linear_velocity.distance_to(velocity), 0.0001)
	b._process(0.6 / b.speed())
	assert_lt(c.global_position.distance_to(expected), 0.0001, "drawing cannot take back a loose cube")
	y.free()
