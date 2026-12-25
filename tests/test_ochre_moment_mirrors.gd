extends GutTest
## Sam's light line (planet/planets/ochre/moments/ochre_moment_mirrors.gd): the beam's way, that each
## row can be solved and with how few presses, and what is kept when Lumi leaves in the middle.

const Mirrors := preload("res://planet/planets/ochre/moments/ochre_moment_mirrors.gd")
const SHORTEST: Array[int] = [5, 12, 16]


## Without the planet's own bases: Mirror Field's frame is given.
class Here extends Mirrors:
	var frame: Transform3D
	func site_xf(_site: int = -1) -> Transform3D:
		return frame


class World extends Node3D:
	var interactables: Interactables


var world: World
var all: OchreMoments
var m: Here
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	var grid := SphereGrid.for_freq(40, 20.0)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	var land := OchreHinter.new()
	world.add_child(land)
	var hubs: Array[Vector3] = [Vector3.UP]
	land.setup(grid, terrain, cells, hubs, 4471, null)
	land.set_process(false)
	all = OchreMoments.new()
	world.add_child(all)
	all.set_process(false)
	all.land = land
	all.world = world
	m = _new_one()


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _new_one() -> Here:
	var it := Here.new()
	it.id = "mirrors"
	it.all = all
	it.frame = Transform3D(Basis(), all.land.terrain.ground(Vector3.UP))
	all.add_child(it)
	return it


func _start(k: int) -> Array:
	return Mirrors.ROWS[k]["start"]


func _press(k: int, i: int) -> void:
	m.press_mirror(k, i)
	await wait_seconds(Mirrors.TURN_S + 0.2)


## The test player: only what target() leads to.
func _play_row(k: int) -> int:
	var n: int = 0
	while m.row() == k and n < 40:
		var i: int = m.next_mirror(k)
		var p: Vector2 = Mirrors.ROWS[k]["mirrors"][i]
		assert_almost_eq((m.target() as Vector3).distance_to(m.on_ground(p.x, p.y).origin), 0.0, 0.01)
		m.press_mirror(k, i)
		n += 1
		if m.turns_of(k) == Mirrors.solve(k, m.turns_of(k)):
			await wait_seconds(Mirrors.TURN_S + 0.2)
	return n


## Every state there is, by plain counting up of presses: the shortest way to a lit row.
func _shortest_by_all_states(k: int) -> int:
	var n: int = _start(k).size()
	var best: int = 1000
	for s: int in int(pow(8, n)):
		var o: Array = []
		var rest: int = s
		for i: int in n:
			o.append(rest % 8)
			@warning_ignore("integer_division")
			rest /= 8
		var cost: int = Mirrors.presses(_start(k), o)
		if cost < best and Mirrors.solved(k, o):
			best = cost
	return best


func test_every_row_starts_dark_and_can_be_solved() -> void:
	for k: int in Mirrors.ROWS.size():
		var start: Array = _start(k)
		assert_true((Mirrors.trace(k, start)["lit"] as Array).is_empty(), "row %d starts dark" % k)
		var t0: int = Time.get_ticks_msec()
		var then: Array = Mirrors.solve(k, start)
		gut.p("row %d: %s -> %s, %d presses, worked out in %d ms" % [k, start, then, Mirrors.presses(start, then), Time.get_ticks_msec() - t0])
		assert_eq(then.size(), start.size())
		assert_true(Mirrors.solved(k, then), "row %d" % k)
		assert_eq(Mirrors.presses(start, then), SHORTEST[k])


func test_the_solver_finds_the_shortest() -> void:
	for k: int in 2:
		assert_eq(_shortest_by_all_states(k), SHORTEST[k], "row %d" % k)


func test_the_second_and_third_row_need_every_mirror() -> void:
	for k: int in [1, 2]:
		var then: Array = Mirrors.solve(k, _start(k))
		for i: int in then.size():
			for turn: int in 8:
				var o: Array = then.duplicate()
				o[i] = turn
				assert_eq(Mirrors.solved(k, o), turn == int(then[i]), "row %d, mirror %d at %d" % [k, i, turn])


## The garden's pump lamp and the glass wheel's colours on the sand shone before any beam had come there.
func test_nothing_shines_before_its_beam_comes() -> void:
	m.build()
	assert_false(m._colours.visible, "no light through the coloured glass yet")
	for key: String in m._lamps:
		assert_false((m._lamps[key] as OmniLight3D).visible, "lamp %s" % key)
	m.clear()
	m.finish_all()
	m.build()
	assert_true(m._colours.visible, "all rows are lit")
	for key: String in m._lamps:
		assert_true((m._lamps[key] as OmniLight3D).visible, "lamp %s" % key)
	m.clear()


func test_the_tyre_and_the_sand_end_the_beam() -> void:
	var rays: Array = Mirrors.trace(1, _start(1))["rays"]  # it starts straight at the boiler, the tyre between
	assert_eq(rays[-1][2], "stop")
	assert_gt((rays[-1][1] as Vector2).y, 1.5)
	var o: Array = Mirrors.solve(1, _start(1))
	o[2] = 3  # away over the open floor
	rays = Mirrors.trace(1, o)["rays"]
	assert_eq(rays[-1][2], "sand")


func test_a_moving_mirror_wakes_nothing_further_on() -> void:
	var o: Array = Mirrors.solve(0, _start(0)).map(func(v: int) -> float: return float(v))
	assert_true(Mirrors.solved(0, o))
	o[0] += 0.02
	assert_true((Mirrors.trace(0, o)["lit"] as Array).is_empty())


func test_the_splitter_makes_two_beams() -> void:
	var o: Array = _start(2).duplicate()
	o[0] = 5
	var t: Dictionary = Mirrors.trace(2, o)
	assert_true((t["met"] as Array).has(1) and (t["met"] as Array).has(4), "both the mirror behind it and the one beside it")


func test_played_by_its_marker_with_a_break_in_the_middle() -> void:
	m.build()
	assert_eq(world.interactables.count(), 2)
	assert_eq(await _play_row(0), SHORTEST[0])
	assert_eq(m.count(), 1)
	assert_eq(world.interactables.count(), 4)
	await _press(1, 0)
	await _press(1, 0)
	var kept: Array = m.turns_of(1)
	m.clear()
	assert_eq(world.interactables.count(), 0)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))  # whole numbers come back as 3.0
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	m.free()
	m = _new_one()
	m.build()
	assert_eq(m.turns_of(1), kept)
	assert_eq(m.count(), 1)
	assert_eq(await _play_row(1), SHORTEST[1] - 2)
	assert_eq(m.count(), 2)
	await _play_row(2)
	assert_eq(m.count(), 4)
	assert_true(m.is_done())
	assert_null(m.target())
	assert_eq(world.interactables.count(), 1, "the glass wheel, for fun")
	m.turn_glass()
	assert_eq(int(m.state()["c"]), 1)
	m.clear()
	m.build()
	for k: int in 3:
		assert_true(Mirrors.solved(k, m.turns_of(k)))
	m.clear()


func test_closed_while_the_last_mirror_turned() -> void:
	m.build()
	var then: Array = Mirrors.solve(0, _start(0))
	for i: int in then.size():
		for n: int in posmod(int(then[i]) - int(_start(0)[i]), 8):
			m.press_mirror(0, i)
	assert_eq(m.count(), 0, "still turning")
	m.clear()
	m.build()
	assert_eq(m.count(), 1)
	m.clear()


func test_a_mirror_turned_too_far_still_leads_on() -> void:
	m.build()
	for n: int in 5:
		m.press_mirror(0, 0)
	assert_true(m.next_mirror(0) >= 0)
	await wait_seconds(Mirrors.TURN_S + 0.2)
	await _play_row(0)
	assert_eq(m.count(), 1)
	m.clear()


func test_finished_at_once() -> void:
	m.finish_all()
	m.build()
	m.clear()
	m.build()
	assert_true(m.is_done())
	for k: int in 3:
		assert_true(Mirrors.solved(k, m.turns_of(k)))
	m.clear()
