extends GutTest
## B shift's camps (planet/planets/ochre/moments/ochre_moment_camps.gd) on a small globe: which camps
## are chosen, each camp's own small puzzle, saving in the middle, build/clear/build.

const Camps := preload("res://planet/planets/ochre/moments/ochre_moment_camps.gd")

class World extends Node3D:
	var interactables: Interactables


## Lumi with a model of his own that can leave his body, as when he boards the rocket.
class Walker extends Node3D:
	var model := Node3D.new()

	func _init() -> void:
		add_child(model)


var world: World
var land: OchreHinter
var all: OchreMoments
var m: Camps
var lumi: Node3D
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	lumi = Node3D.new()
	world.add_child(lumi)
	var grid := SphereGrid.for_freq(40, 20.0)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	var step: float = 1000.0 / terrain.R
	var hubs: Array[Vector3] = [Vector3.UP, Vector3(sin(step), cos(step), 0), Vector3(0, cos(step), sin(step))]
	land = OchreHinter.new()
	world.add_child(land)
	land.setup(grid, terrain, cells, hubs, 4471, null)
	land._finish_plan()
	land.set_process(false)
	land.focus = lumi
	all = OchreMoments.new()
	all.land = land
	all.world = world
	world.add_child(all)
	all.set_process(false)
	m = _new()


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _new() -> Camps:
	var n: Camps = Camps.new()
	n.id = "camps"
	n.all = all
	all.add_child(n)
	return n


## Five camps in a row, whatever this globe's own land has.
func _five(on: Camps) -> void:
	on.camps.clear()
	for i: int in Camps.KINDS.size():
		var a: float = 0.5 + i * 330.0 / land.terrain.R
		var c: Dictionary = {"kind": Camps.KINDS[i], "xf": Camps._ground(land, Vector3(0, cos(a), -sin(a)), Vector3.RIGHT), "road": i, "base": i % 3, "base_m": 300.0}
		c["dir"] = (c["xf"] as Transform3D).origin.normalized()
		if i == 0:
			c["woods"] = on._wood_places(c)
		on.camps.append(c)


func _at(kind: String, on: Camps = null) -> Dictionary:
	var who: Camps = on if on != null else m
	for c: Dictionary in who.camps:
		if c["kind"] == kind:
			lumi.global_position = (c["xf"] as Transform3D) * Vector3(0, 0, 3)
			who.tend(lumi.global_position)
			return c
	return {}


## To the marker, E, as the card leads: how many presses until this camp is done.
func _play(kind: String, stop: int = 99) -> int:
	_at(kind)
	var n: int = 0
	while not m._finished(kind) and n < stop:
		lumi.global_position = m.target()
		var words: String = world.interactables.prompt(lumi.global_position)
		assert_ne(words, "", "%s: a prompt at the marker" % kind)
		if words == "" or not world.interactables.try_use(lumi.global_position):
			break
		n += 1
	return n


func test_the_plan_takes_what_the_land_has_and_counts_the_rest_as_done() -> void:
	m.plan()
	var again: Array[Dictionary] = Camps._choose(land)
	assert_gt(m.camps.size(), 0, "this globe has a camp with free ground")
	assert_eq(again.size(), m.camps.size())
	for i: int in again.size():
		assert_eq(again[i]["xf"], m.camps[i]["xf"], "the same camps every time")
		assert_lte(float(again[i]["base_m"]), Camps.REACH_M)
		for c: int in land.grid.cells_within(again[i]["dir"], 30.0):
			for s: Array in land.solids(c):
				assert_gt(Hinterland.rect_gap(again[i]["xf"], Camps.HALF * 2.0, s[1], s[2]), 0.5, "clear of the %s" % s[0])
	assert_eq(m.count(), m.parts() - m.camps.size(), "missing camps are not asked for")


func test_every_camp_is_done_by_following_the_marker() -> void:
	_five(m)
	var presses: Dictionary = {"kettle": 6, "flag": 8, "radio": 6, "board": 6, "lamps": 3}
	var n: int = 0
	for kind: String in ["lamps", "board", "kettle", "radio", "flag"]:
		assert_eq(_play(kind), presses[kind], kind)
		n += 1
		assert_eq(m.count(), n)
	assert_true(m.is_done())
	assert_null(m.target())


func test_the_lamps_can_be_lit_from_any_state_and_in_one_way_only() -> void:
	var full: int = (1 << Camps.Props.LAMPS) - 1
	var ways: int = 0
	for now: int in 1 << Camps.TOGGLES.size():
		ways += 1 if Camps.lit_by(now) == full else 0
		assert_eq(Camps.lit_by(now ^ Camps._switches_left(now)), full)
	assert_eq(ways, 1)
	assert_eq(Camps.lit_by(0), 0, "it hangs in the dark")


func test_a_wrong_switch_can_be_thrown_back() -> void:
	_five(m)
	var c: Dictionary = _at("lamps")
	m._throw(c, 2)
	assert_eq(Camps.lit_by(m._pressed()), 0b010010)
	assert_eq(_play("lamps"), 4, "the marker takes it back too")


func test_the_radio_is_clear_at_one_place_only() -> void:
	var clear: int = 0
	for d: int in Camps.Props.NOTCHES:
		for a: int in Camps.AERIAL_WAYS:
			clear += 1 if Camps.strength(d, a) == 5 else 0
	assert_eq(clear, 1)
	_five(m)
	var c: Dictionary = _at("radio")
	for i: int in 12:
		m._tune(c, "dial")
	assert_false(m._finished("radio"), "the dial alone does not do it")


func test_a_rope_that_is_caught_holds_the_winch() -> void:
	_five(m)
	var c: Dictionary = _at("flag")
	_play("flag", 2)
	assert_eq(int(m.state()["flag"]), 2)
	assert_true((c["n"]["rope2"] as Node3D).visible)
	assert_eq(world.interactables.prompt(m._front(c, 0.0)), "", "nothing to turn at the winch")


func test_one_bundle_of_wood_at_a_time_and_it_goes_back_when_he_leaves() -> void:
	_five(m)
	var c: Dictionary = _at("kettle")
	_play("kettle", 1)
	assert_gte(m._carry, 0)
	assert_eq((c["uses"] as Array).size(), 1, "only the stove asks for E now")
	lumi.global_position = -lumi.global_position
	m.tend(lumi.global_position)
	assert_false(c.has("root"))
	assert_eq(m._carry, -1)
	_at("kettle")
	assert_eq((c["uses"] as Array).size(), 3)


func test_the_wood_is_hidden_with_him_aboard_the_rocket() -> void:
	_five(m)
	var c: Dictionary = _at("kettle")
	_play("kettle", 1)
	var wood: Node3D = c["n"]["wood%d" % m._carry]
	lumi.visible = false
	m._process(0.0)
	assert_false(wood.visible, "it does not hang over the empty pad")
	lumi.visible = true
	m._process(0.0)
	assert_true(wood.visible)


## Boarding moves his model to the cockpit; his body stays beside the ship.
func test_the_wood_goes_with_him_into_the_rocket() -> void:
	lumi = Walker.new()
	world.add_child(lumi)
	land.focus = lumi
	_five(m)
	var c: Dictionary = _at("kettle")
	_play("kettle", 1)
	var wood: Node3D = c["n"]["wood%d" % m._carry]
	m._process(0.0)
	var at: Vector3 = wood.global_position
	(lumi as Walker).model.position = Vector3(3.0, 0.0, 4.0)
	m._process(0.0)
	assert_almost_eq(wood.global_position.distance_to(at), 5.0, 0.01)


func test_a_save_in_the_middle_comes_back() -> void:
	_five(m)
	_play("kettle", 2)
	_play("flag", 4)
	_play("radio", 3)
	_play("board", 2)
	_play("lamps", 1)
	var row: Array[int] = m._board()
	var lit: int = Camps.lit_by(m._pressed())
	m.clear()
	# As a save gives it back: every whole number a float.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	m = _new()
	_five(m)
	assert_eq(m._wood().count("1"), 1)
	assert_eq(int(m.state()["flag"]), 4)
	assert_eq(m._board(), row)
	assert_eq(Camps.lit_by(m._pressed()), lit)
	var c: Dictionary = _at("board")
	assert_almost_eq((c["n"]["plate%d" % row[0]] as Node3D).position.x, Camps.Props.hook_x(0), 0.01)
	for kind: String in Camps.KINDS:
		_play(kind)
	assert_true(m.is_done())


func test_build_clear_build_leaves_nothing_behind() -> void:
	_five(m)
	var before: int = m.get_child_count()
	for i: int in 3:
		for kind: String in Camps.KINDS:
			_at(kind)
		_at("kettle")
		_play("kettle", 1)  # clear() while a tween runs and wood is carried
		m.clear()
		await wait_process_frames(2)
		assert_eq(m.get_child_count(), before)
		assert_eq(world.interactables.count(), 0)
	m.build()
	assert_true(m.camps.any(func(c: Dictionary) -> bool: return c.has("root")))


func test_finished_it_stands_finished() -> void:
	_five(m)
	m.finish_all()
	m.clear()
	for kind: String in Camps.KINDS:
		var c: Dictionary = _at(kind)
		assert_true(c.has("root"), kind)
	assert_true(m.is_done())
	var k: Dictionary = _at("kettle")
	assert_true((k["n"]["steam"] as CPUParticles3D).emitting)
	assert_eq((k["uses"] as Array).size(), 1, "the kettle can whistle")
	var r: Dictionary = _at("radio")
	assert_true(world.interactables.try_use(m._front(r, 0.0)))
	assert_false(m._radio_on(), "and the radio can be switched off")
