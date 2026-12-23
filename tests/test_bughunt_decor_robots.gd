extends GutTest
## Bug hunt: robots drove straight through Garden Mode's statues, fountains and benches (globe
## robots never touch physics, and Decor never gave its colliders to SphereCrew.set_obstacles as
## the yard machines do). Real world, home base and a far base: a placed statue is an obstacle a
## robot drives round, picking it up frees the spot, a saved one is an obstacle after a load. And
## the guard that goes with it: no decoration goes down on a robot, and none may close the last
## way into a piece of ground (a ring of statues would shut a robot in, or out).

const FAR: int = 9
const DT: float = 1.0 / 60.0

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary
var _toasts: Array[String] = []
var _unit: Dictionary = {}


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro", "garden", "hop-skip"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _so().layers == null or _so().hub_frame == null or _world.get("codex") == null or LateDirector.of(_world) == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	await _ticks(60)
	EventBus.toast.connect(_on_toast)
	# A fresh world is junk all round the yard: clean the ground near home, as a late garden has it.
	var d: Decor = _decor()
	var f: SphereField = _world.field
	for x: int in range(-48, 49, 6):
		for z: int in range(-48, 49, 6):
			var h: int = f.hex_at(d.to_global(Vector3(x, 0, z)))
			if f.force_clean(h):
				_so().globe.write_cell(h)  # the crew's cells learn it, as after real cleaning
	await _ticks(30)


func after_all() -> void:
	EventBus.toast.disconnect(_on_toast)
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func _on_toast(text: String, _kind: String) -> void:
	_toasts.append(text)


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _crew() -> SphereCrew:
	return _so().crews.crew


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _decor() -> Decor:
	return _so().hub_frame.node("Decor") as Decor


func _taken() -> String:
	return TranslationServer.translate("Something is already here")


## The crew's unit direction of the frame-local ground point (x, z).
func _dir(d: Decor, x: float, z: float) -> Vector3:
	return _crew().surface.up_at(d.to_global(Vector3(x, d.ground_y(Vector3(x, 0, z)), z)))


func _circles(key: String) -> Array:
	return _crew()._site_obs.get(key, [])


## A corner cell where a `w` x `w` m block of ground takes statues, with nothing the robots steer
## round within `clear_m` of its middle (so only the decorations under test shape a drive).
func _open_block(d: Decor, w: int, clear_m: float, span: int = 40) -> Vector2i:
	for x: int in range(-span, span + 1, 2):
		for z: int in range(-span, span + 1, 2):
			var ok: bool = true
			for i: int in range(0, w, 2):
				for j: int in range(0, w, 2):
					ok = ok and d.place_block_reason("statue", Vector2i(x + i, z + j), 0) == ""
			if ok and _crew().swarm.obstacles_near(_dir(d, x + w * 0.5, z + w * 0.5), clear_m).is_empty():
				return Vector2i(x, z)
	return Vector2i(9999, 9999)


## Drives one Haul Bug from `from` to `to` as the crew does (its own think and step), and returns
## [nearest it came to `watch` (m), how far from `to` it ended (m)].
func _drive(from: Vector3, to: Vector3, watch: Vector3) -> Array:
	var crew: SphereCrew = _crew()
	crew.set_process(false)
	if _unit.is_empty():
		_unit = crew.spawn("haulbug", 0, crew.grid.cell_at(from), -1, "Garden Tester", "", from)
		if _unit.bot == null:
			crew._promote(_unit)
	var bot: SphereBot = _unit.bot
	bot.set_process(false)
	bot.path.clear()
	bot.goal = Vector3.ZERO
	bot.dir = from
	bot.heading = SphereMath.heading_to(from, to, bot.heading)
	bot.moving_speed = 0.0
	bot.go_via([to])
	_unit.mode = "go"
	_unit.job = -1
	_unit.stall_best = INF
	_unit.stall_t = 0.0
	crew._yard_drive.update(crew)
	var task: int = crew._yard_drive._task
	var deadline: int = Time.get_ticks_msec() + 5000
	while task >= 0 and not WorkerThreadPool.is_task_completed(task) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	crew._yard_drive.update(crew)
	var nearest: float = INF
	for frame: int in 2400:
		if not bot.has_goal():
			break
		crew._think(_unit, DT)
		bot.step(DT)
		nearest = minf(nearest, bot.dir.angle_to(watch) * crew.surface.radius)
	var off: float = bot.dir.angle_to(to) * crew.surface.radius
	_unit.mode = "idle"
	crew.set_process(true)
	return [nearest, off]


func test_a_statue_is_driven_round_and_picking_it_up_frees_the_spot() -> void:
	var d: Decor = _decor()
	var crew: SphereCrew = _crew()
	assert_not_null(d, "the home base has its decor")
	if d == null:
		return
	assert_eq(_circles("decor0").size(), 0, "no decoration yet: nothing for the robots to steer round")
	var cell: Vector2i = _open_block(d, 2, 11.0)
	assert_ne(cell.x, 9999, "open ground for a statue near the home base")
	if cell.x == 9999:
		return
	var mid: Vector3 = _dir(d, cell.x + 1.0, cell.y + 1.0)
	var from: Vector3 = _dir(d, cell.x - 7.0, cell.y + 1.0)
	var to: Vector3 = _dir(d, cell.x + 9.0, cell.y + 1.0)
	var free_run: Array = await _drive(from, to, mid)
	assert_lt(float(free_run[0]), 0.3, "with nothing there the robot's way leads over the spot")
	assert_lt(float(free_run[1]), 2.6, "and it arrives")
	# Placed: the crew knows it at once.
	var t0: int = Time.get_ticks_usec()
	assert_eq(d.place_block_reason("statue", cell, 0), "")
	gut.p("the robots' check for one placement took %d us" % (Time.get_ticks_usec() - t0))
	assert_true(d.place("statue", cell, 0, false, false), "the statue goes down")
	var circ: Array = _circles("decor0")
	assert_eq(circ.size(), 1, "the statue is one obstacle circle for the crew")
	if circ.size() == 1:
		assert_lt((circ[0][0] as Vector3).angle_to(mid) * crew.surface.radius, 0.05, "at the statue")
		assert_almost_eq(float(circ[0][1]), 0.78, 0.05, "as wide as its plinth")
	assert_false(crew.swarm.obstacles_near(mid, 0.1).is_empty(), "the near robots steer round it")
	var round_run: Array = await _drive(from, to, mid)
	assert_gt(float(round_run[0]), 0.78, "the robot drives round the statue, never through it (%.2f m from its middle)" % float(round_run[0]))
	assert_lt(float(round_run[1]), 2.6, "and still arrives (%.2f m off)" % float(round_run[1]))
	# Picked up: the spot is free again.
	assert_eq(str(d.remove(d.item_at(cell), false).get("t", "")), "statue")
	assert_eq(_circles("decor0").size(), 0, "picked up: no obstacle left")
	assert_true(crew.swarm.obstacles_near(mid, 0.1).is_empty(), "for the near robots either")
	var again: Array = await _drive(from, to, mid)
	assert_lt(float(again[0]), 0.3, "the robot's way leads over the spot again")
	assert_lt(float(again[1]), 2.6, "and it arrives")


## One statue near a hex's middle closed the whole 17 m hex to the crew's routes (a building's
## rule): in a real run with 43 decorations round the yard the Haul Bugs drove five times the
## straight way and hauled 18 bales instead of 31. Decorations are steered round, no hex closes.
func test_a_statue_closes_no_hex_to_the_crews_routes() -> void:
	var d: Decor = _decor()
	var crew: SphereCrew = _crew()
	var blocked0: int = crew.blocked.size()
	var tried: int = 0
	for x: int in range(-42, 43, 6):
		for z: int in range(-42, 43, 6):
			var h: int = crew.grid.cell_at(_dir(d, x, z))
			var mid: Vector3 = d.to_local(crew.surface.ground(crew.grid.centers[h]))
			var cell: Vector2i = Decor.cell_at(mid) - Vector2i(1, 1)
			if tried >= 3 or crew.blocked.has(h) or d.place_block_reason("statue", cell, 0) != "":
				continue
			tried += 1
			assert_true(d.place("statue", cell, 0, false, false), "a statue on the middle of hex %d" % h)
			assert_gt(_circles("decor0").size(), 0, "is steered round")
			assert_false(crew.blocked.has(h), "and hex %d stays open to routes" % h)
			assert_eq(crew.blocked.size(), blocked0, "as every other hex does")
			d.remove(d.item_at(cell), false)
	assert_gt(tried, 0, "a hex middle near the home base takes a statue")
	assert_eq(crew.blocked.size(), blocked0, "all picked up: the routes' closed hexes are as before")


func test_low_solid_kinds_count_and_flat_ones_do_not() -> void:
	var d: Decor = _decor()
	var cell: Vector2i = _open_block(d, 2, 4.0)
	assert_ne(cell.x, 9999, "open ground near the home base")
	if cell.x == 9999:
		return
	for t: String in ["fountain", "bench", "lumi_sculpture", "statue"]:
		assert_true(d.place(t, cell, 1, false, false), "%s goes down" % t)
		assert_gt(_circles("decor0").size(), 0, "%s is an obstacle for the robots" % t)
		d.remove(d.item_at(cell), false)
		assert_eq(_circles("decor0").size(), 0, "%s picked up: none left" % t)
	for t: String in ["path", "flower_bed", "planter", "lamp", "bird_bath", "wren_kite"]:
		assert_true(d.place(t, cell, 0, false, false), "%s goes down" % t)
		assert_eq(_circles("decor0").size(), 0, "%s has no collider: robots pass as Lumi does" % t)
		d.remove(d.item_at(cell), false)


func test_no_decoration_goes_down_on_a_robot() -> void:
	var d: Decor = _decor()
	var crew: SphereCrew = _crew()
	var cell: Vector2i = _open_block(d, 2, 4.0)
	assert_ne(cell.x, 9999, "open ground near the home base")
	if cell.x == 9999:
		return
	var away: Vector3 = _dir(d, cell.x - 9.0, cell.y + 1.0)
	await _drive(away, away, away)  # (makes the test's robot)
	crew.set_process(false)
	var bot: SphereBot = _unit.bot
	for off: Vector2 in [Vector2(1.0, 1.0), Vector2(2.3, 1.0), Vector2(1.0, -0.3)]:
		bot.dir = _dir(d, cell.x + off.x, cell.y + off.y)
		assert_eq(d.place_block_reason("statue", cell, 0), _taken(), "a statue on a robot standing at %s of it" % str(off))
		assert_false(d.place("statue", cell, 0, false, false), "is not placed")
		assert_eq(d.place_block_reason("path", cell, 0), "", "a path stone under a robot is no trap")
	bot.dir = away
	assert_eq(d.place_block_reason("statue", cell, 0), "", "the robot gone, the statue fits")
	crew.set_process(true)


func test_a_ring_of_statues_cannot_be_closed() -> void:
	var d: Decor = _decor()
	var cell: Vector2i = _open_block(d, 6, 9.0)
	assert_ne(cell.x, 9999, "6 x 6 m of open ground near the home base")
	if cell.x == 9999:
		return
	# Eight statues round a 2 x 2 m middle; the last one (a side, not a corner) would close it.
	var last := Vector2i(2, 0)
	var placed: Array[Vector2i] = []
	for i: int in 3:
		for j: int in 3:
			var at := Vector2i(i * 2, j * 2)
			if at == Vector2i(2, 2) or at == last:
				continue
			assert_true(d.place("statue", cell + at, 0, false, false), "statue %d of the ring goes down (a gap is still open)" % (placed.size() + 1))
			placed.append(cell + at)
	assert_eq(d.place_block_reason("statue", cell + Vector2i(2, 2), 0), "", "a statue in the middle shuts nothing in")
	assert_eq(d.place_block_reason("statue", cell + last, 0), _taken(), "the statue that closes the ring is refused")
	assert_eq(d.place_block_reason("fountain", cell + last, 0), _taken(), "a fountain there too")
	assert_eq(d.place_block_reason("bench", cell + last, 0), _taken(), "and a bench across the gap")
	assert_false(d.place("statue", cell + last, 0, false, false), "it is not placed")
	assert_eq(d.place_block_reason("path", cell + last, 0), "", "a path stone in the gap is fine")
	assert_eq(d.place_block_reason("lamp", cell + last, 0), "", "a lamp too (no collider)")
	# The placer says so, as for any blocked spot.
	var placer: GardenPlacer = LateDirector.of(_world).placer
	if placer.open():
		placer.select("statue")
		placer.rot = 0
		placer.move_to(cell + last)
		_toasts.clear()
		assert_false(placer.try_place(), "the placer refuses the closing statue")
		assert_true(_toasts.has(_taken()), "and says why (%s)" % str(_toasts))
		placer.close()
	else:
		fail_test("Garden Mode did not open")
	# A robot left in the middle still drives out through the gap.
	var inside: Vector3 = _dir(d, cell.x + 3.0, cell.y + 3.0)
	var outside: Vector3 = _dir(d, cell.x + 3.0, cell.y - 8.0)
	var out_run: Array = await _drive(inside, outside, inside)
	assert_lt(float(out_run[1]), 2.6, "a robot in the middle of the open ring drives out (%.2f m off)" % float(out_run[1]))
	for c: Vector2i in placed:
		d.remove(d.item_at(c), false)
	assert_eq(_circles("decor0").size(), 0, "all picked up: nothing left for the robots")
	assert_eq(d.place_block_reason("statue", cell + last, 0), "", "and the gap takes a statue again")


func test_saved_decor_blocks_after_a_load_and_at_a_far_base() -> void:
	var d: Decor = _decor()
	var cell: Vector2i = _open_block(d, 2, 4.0)
	assert_ne(cell.x, 9999, "open ground near the home base")
	if cell.x == 9999:
		return
	# An old save's statue, with a second one next to it closing nothing: both load, both block.
	var saved: Variant = GameState.world.get("decor")
	GameState.world["decor"] = {"items": [{"t": "statue", "x": cell.x, "z": cell.y, "r": 0}, {"t": "path", "x": cell.x + 3, "z": cell.y, "r": 0}]}
	var old := Decor.new()
	_so().hub_frame.add_child(old)
	old.setup(_world)
	assert_eq(old.items.size(), 2, "the saved decorations load")
	assert_eq(_circles("decor0").size(), 1, "the saved statue is an obstacle after the load")
	assert_eq(str(old.remove(old.item_at(cell), false).get("t", "")), "statue", "and can be picked up")
	assert_eq(_circles("decor0").size(), 0, "which frees it for the robots")
	old.queue_free()
	GameState.world["decor"] = saved
	d.persist_save()
	# A far base keeps its own list.
	assert_true(await _so().sites.hop_to(FAR), "the hop to base %d" % FAR)
	var t0: int = Time.get_ticks_msec()
	while (_decor() == null or _decor().hub_index != FAR) and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	await _ticks(30)
	var fd: Decor = _decor()
	assert_not_null(fd, "the far base has its decor")
	if fd == null:
		return
	var key: String = "decor%d" % FAR
	var fcell: Vector2i = _open_block(fd, 2, 0.0)
	assert_ne(fcell.x, 9999, "open ground for a statue at base %d" % FAR)
	if fcell.x == 9999:
		return
	assert_true(fd.place("statue", fcell, 0, false, false), "a statue at base %d" % FAR)
	assert_eq(_circles(key).size(), 1, "is an obstacle for that base's robots")
	assert_eq(_circles("decor0").size(), 0, "and not at home")
	fd.remove(fd.item_at(fcell), false)
	assert_eq(_circles(key).size(), 0, "picked up: gone")
