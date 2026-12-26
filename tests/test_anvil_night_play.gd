extends GutTest
## The chapter Night shift (planet/planets/anvil/night_shift.gd) on Anvil's real ground, with a seat that
## plays without waiting for frames and a Lumi who is set down at each place: every step from where the last one
## leaves it, wrong fuses, wrong ways, saves with a half laid cable and in the middle of the board. In the whole
## game, on foot, it is played by tools/anvil_chapters_preview.gd.

const Night := preload("res://planet/planets/anvil/night_shift.gd")
const Trail := preload("res://planet/planets/anvil/foundry_trail.gd")
const Seat := preload("res://planet/planets/anvil/machine_seat.gd")
const FREQ: int = 256
const SITE: int = 2
const HUB := Vector3(-0.833647, -0.321598, 0.449008)  # where the game puts Furnace Row
const DT: float = 0.05


class Steps extends Objectives:
	func _process(_delta: float) -> void:
		pass


class World extends Node3D:
	var objectives: Objectives
	var interactables: Interactables
	var patch: Patch
	var orbit: SliceOrbit
	var hud: CanvasLayer
	var launching := false


## The seat of the test: the keys count at once, Lumi and the view stay where they are.
class QuickSeat extends Seat:
	var press := ""
	var line := ""
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)
	func sit(on: Node3D, _opts: Dictionary) -> void:
		_seated = true
		machine = on
	func stand(_at: Vector3, _fwd: Vector3) -> void:
		_seated = false
		machine = null
	func axis() -> Vector2:
		return bot_axis
	func pressed(action: String) -> bool:
		return press == action
	func held(action: String) -> bool:
		return press == action
	func bot_press(action: String) -> void:
		press = action
	func set_keys(_keys: Array) -> void:
		pass
	func say(text: String) -> void:
		line = text


static var _ground: Dictionary = {}

var _old: Array
var _world: World
var _night: Night
var _seat: QuickSeat


func before_all() -> void:
	var grid: SphereGrid = SphereGrid.for_freq(FREQ, GlobeSpec.HEX_M)
	var entry: Dictionary = AnvilEnv.planet_entry()
	var seed_v: int = int(entry["globe"]["seed"])
	var planet := PlanetData.new(seed_v, SphereGrid.level_of_freq(FREQ), GlobeSpec.HEX_M, GeoSphere.from_grid(grid))
	planet.mix = entry["mix"]
	planet.generate()
	var heights: PackedFloat32Array = planet.elevation.duplicate()
	heights.sort()
	var terrain := SphereTerrain.new(grid, seed_v)
	terrain.set_cell_elevation(planet.elevation, 14.0, heights[int(heights.size() * float(entry["mix"]["water_fraction"]))])
	var hubs: Array[Vector3] = []
	hubs.resize(20)
	hubs.fill(Vector3.DOWN)
	var c: int = grid.cell_at(HUB.normalized())
	terrain.reserve_site(c, 82.0, 40.0)
	hubs[SITE] = grid.centers[c]
	_ground = {"planet": "anvil", "grid": grid, "terrain": terrain, "hubs": hubs}


func after_all() -> void:
	_ground = {}


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	_close()
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _close() -> void:
	if is_instance_valid(_world):
		_world.free()


## The chapter with every step before `part` met; "" keeps the stats and flags as they are.
func _open(part: String = "") -> void:
	_close()
	_world = World.new()
	add_child(_world)
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.w = _world  # scenes/slice.gd does that: the last film takes the controls through it
	var terrain: SphereTerrain = _ground["terrain"]
	var ball := SphereSurface.new(terrain.R)
	var cam := SphereCam.new()
	cam.surface = ball
	_world.add_child(cam)
	_world.orbit.cam = cam
	_world.patch = Patch.new()
	_world.patch.input = PlayerInput.new()
	_world.patch.enable_sphere(ball, cam)
	_world.add_child(_world.patch)
	_world.patch.process_mode = Node.PROCESS_MODE_DISABLED
	cam.process_mode = Node.PROCESS_MODE_DISABLED
	_world.objectives = autofree(Steps.new())
	var route: Dictionary = PlanetFiles.read("anvil", "route.json")
	_world.objectives.chain = (route["objectives"] as Array).filter(func(d: Dictionary) -> bool: return d.get("trail") == "night")
	if part != "":
		GameState.stats = {}
		GameState.flags = {}
	for p: Array in Night.PARTS:
		if p[0] == part or part == "":
			break
		GameState.stats[p[1]] = p[2]
	_world.objectives.step = 0
	var trail := Trail.new()
	trail.ctx = _ground
	trail.world = _world
	_seat = QuickSeat.new()
	_seat.world = _world
	_seat.lumi = _world.patch
	trail.seat = _seat
	trail.add_child(_seat)
	_world.add_child(trail)
	_night = Night.new()
	trail.add_child(_night)
	_night.setup(trail)
	_night.set_process(false)
	_night.set_physics_process(false)
	_world.patch.global_position = terrain.ground((_ground["hubs"] as Array)[SITE])
	_night._lay_out()


## What a save and a load do to the flags and stats: numbers come back as floats.
func _through_a_save() -> void:
	_night._keep()
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	_open()


## He walks there, the cable with him.
func _go(to: Vector2) -> void:
	var from: Vector2 = _night._flat(_world.patch.global_position)
	var way := PackedVector2Array([to])
	if _night._cable() != null:
		way = _night._cable().way_round(from, to)
	for q: Vector2 in way:
		while from.distance_to(q) > 0.01:
			from = from.move_toward(q, 0.5)
			_put(from)
			_night._was = _night._hand()
			_night._carry(DT)


func _put(at: Vector2) -> void:
	_world.patch.global_transform = _night._stand(at, 0.0)


func _hang(p: String) -> void:
	_go(_night._cable().pylons[p])
	_night._clock += 2.0
	assert_true(_night._pylon_wanted(p), "E is for %s" % p)
	_night._use_pylon(p)


func _lay_line() -> void:
	if not _night.carrying():
		_put(_night._cable().end)
		_night._take_end()
	for p: String in _night._cable().plan():
		_hang(p)


func _hung() -> int:
	return _night._n({"line1": "anvil_night_hung1", "line2": "anvil_night_hung2", "line3": "anvil_night_hung3"}[_night.part()])


## The test player at the board until `until` holds.
func _play_board(until: Callable) -> void:
	if not _seat.taken():
		_night._sit()
	var t: float = 0.0
	while t < 240.0 and _seat.taken() and not bool(until.call()):
		_seat.press = ""
		_night._play_board(DT)
		_night._at_the_board(DT)
		_night._run_lights(DT)
		t += DT


func _never() -> bool:
	return false


func test_the_fuses() -> void:
	_open("fuses")
	for amps: int in [60, 10, 20]:
		_night._take_fuse(amps)
		assert_true(_night._in_hand.visible)
		var right: int = (_night.cfg["boxes"] as Array).map(func(a: Variant) -> int: return int(a)).find(amps)
		_night._use_box((right + 1) % 3)
		assert_eq(int(_night.state["fuse"]), amps, "a wrong box gives it back")
		if amps == 10:
			_through_a_save()
			assert_eq(int(_night.state["fuse"]), 10, "in his hand after a load")
			assert_eq(_night._n("anvil_night_ready"), 1)
		_night._use_box(right)
		assert_eq(int(_night.state["fuse"]), 0)
	assert_eq(_night.part(), "line1")


func _all_fuses() -> void:
	for amps: int in [20, 60, 10]:
		_night._take_fuse(amps)
		_night._use_box((_night.cfg["boxes"] as Array).map(func(a: Variant) -> int: return int(a)).find(amps))


## Hangs the first pylons of the way, walks on with the end in his hand, and there the game is saved and loaded.
func _lay_line_with_a_save(pylons: int) -> void:
	_put(_night._cable().end)
	_night._take_end()
	var way: Array[String] = _night._cable().plan()
	for p: String in way.slice(0, pylons):
		_hang(p)
	_go(_night._cable().pylons[way[pylons - 1]].lerp(_night._cable().pylons[way[pylons]], 0.4))
	var before: Array = [_night.part(), _night.line_now(), _hung(), _night._cable().hung.duplicate()]
	var left: float = _night._cable().left()
	assert_true(_night.carrying())
	_through_a_save()
	assert_eq([_night.part(), _night.line_now(), _hung(), _night._cable().hung.duplicate()], before, "the half laid cable")
	assert_almost_eq(_night._cable().left(), left, 0.1, "as many metres on the drum")
	_lay_line()


## From the first fuse to the lit streets, with a load wherever a player is likeliest to stop.
func test_the_whole_chapter_in_one_go() -> void:
	_open("fuses")
	_all_fuses()
	assert_eq(_night.part(), "line1")
	_lay_line_with_a_save(1)
	assert_eq(_night.part(), "street")
	_play_board(_never)
	assert_eq(_night.part(), "line2")
	_lay_line_with_a_save(2)
	assert_eq(_night.part(), "share")
	_play_board(func() -> bool: return _night.board.running() >= 2 and _night.board.settled())
	_night._stand_up()
	_through_a_save()
	_play_board(_never)
	assert_eq([_night.part(), _night.line_now()], ["line3", "line3"])
	_lay_line_with_a_save(1)
	assert_eq(_night.line_now(), "line4")
	_lay_line_with_a_save(1)
	assert_eq(_night.part(), "on")
	for p: Array in Night.PARTS.slice(0, 6):
		assert_eq(int(GameState.stats[p[1]]), p[2], "the card's %s" % p[0])
	_night._throw_main()
	var film: Cine = _night.get_children().filter(func(n: Node) -> bool: return n is Cine)[0]
	assert_eq(_night.part(), "on", "who leaves during the film sees it again")
	film.skipped = true
	await wait_until(func() -> bool: return not _night._busy, 15.0)
	assert_eq(_night.part(), "", "skipped or not, it is done")
	assert_true(_night.done("lit"))
	assert_true((_world.patch.input as PlayerInput).enabled, "he has the controls back")
	_through_a_save()
	assert_eq(_night.part(), "")


## A save that was past the chapter before it came: the card never asks, the substation waits all the same.
func test_who_was_past_it_can_still_play_it() -> void:
	_open("fuses")
	_world.objectives.step = _world.objectives.chain.size()
	assert_lt(int(_night.trail.call("steps_until", Night.FIRST)), 0, "his card is past it")
	assert_eq(_night.part(), "fuses")
	assert_true((_night.lines["line1"] as Night.Cable).hung.is_empty(), "nothing hangs yet")
	_all_fuses()
	_lay_line()
	assert_eq(_night.part(), "street")


func test_every_line_and_board_one_after_the_other() -> void:
	_open("line1")
	_lay_line()
	assert_eq(_night.part(), "street")
	assert_true((_night.lines["line1"] as Night.Cable).done())
	_play_board(_never)
	assert_eq(_night.part(), "line2", "he gets up when all of it runs")
	assert_false(_seat.taken())
	_lay_line()
	assert_eq(_night.part(), "share")
	_play_board(_never)
	assert_eq(_night.part(), "line3")
	_lay_line()
	assert_eq([_night.part(), _night.line_now(), _hung()], ["line3", "line4", 3], "the other half from the dance hall")
	assert_false(_night.carrying())
	_through_a_save()
	assert_eq([_night.part(), _night.line_now(), _hung()], ["line3", "line4", 3], "after a load")
	_lay_line()
	assert_eq(_night.part(), "on")


func test_a_save_with_a_half_laid_cable() -> void:
	_open("line2")
	_put(_night._cable().start)
	_night._take_end()
	_hang("b2")
	_go(Vector2(-137.0, 51.0))
	var left: float = _night._cable().left()
	_through_a_save()
	assert_eq(_night._cable().hung, ["b2"] as Array[String])
	assert_almost_eq(_night._cable().left(), left, 0.1)
	assert_false(_night.carrying(), "it lies beside him")
	assert_eq(_hung(), 1)
	_lay_line()
	assert_eq(_night.part(), "share")


func test_the_wrong_way_ends_at_an_empty_drum_and_back() -> void:
	_open("line2")
	_put(_night._cable().start)
	_night._take_end()
	for p: String in ["b1", "b3", "b5", "b8"]:
		_hang(p)
	assert_eq(_hung(), 4)
	assert_true(_night._cable().plan().is_empty())
	_go(_night._cable().pylons["b9"])
	assert_lt(_night._cable().room(), -Night.Cable.HAND_M)
	_night._use_pylon("b9")
	assert_eq(_hung(), 4, "it does not reach")
	_go(_night._cable().pylons["b8"])
	for k: int in 3:
		_night._clock += 2.0
		_night._use_pylon(_night._cable().hung.back())
		assert_true(_night.carrying())
	assert_eq(_night._cable().hung, ["b1"] as Array[String])
	_night._wind_back()
	assert_eq([_hung(), _night.carrying()], [0, false], "all of it back on the drum")
	_lay_line()
	assert_eq(_night.part(), "share")


func test_the_street_board_trips_and_goes_on_after_a_save() -> void:
	_open("street")
	_night._sit()
	for i: int in [0, 2, 1]:
		_night._pick = i
		_night._press_switch()
		for k: int in 90:
			_seat.press = ""
			_night._at_the_board(DT)
	assert_false(_night.board.breaker, "lamps and canteen first: the pump is too much")
	assert_string_contains(_seat.line, "breaker")
	assert_eq(_night._n("anvil_night_lit1"), 0)
	_through_a_save()
	assert_eq([Array(_night.board.on), _night.board.breaker, _seat.taken()], [[1, 1, 1], false, false])
	_play_board(_never)
	assert_eq(_night.part(), "line2")


func test_the_share_board_in_the_middle_of_it() -> void:
	_open("share")
	assert_eq(Array(_night.board.on), [0, 1, 0, 0, 0], "the canteen street is on already")
	_play_board(func() -> bool: return _night.board.running() >= 3 and _night.board.settled())
	_night._stand_up()
	var on: Array = Array(_night.board.on)
	_through_a_save()
	assert_eq(Array(_night.board.on), on)
	_play_board(_never)
	assert_eq(_night.part(), "line3")


func test_everything_stands_on_the_ground() -> void:
	_open("fuses")
	for id: String in _night._pylons:
		var pole: Node3D = _night._pylons[id]
		assert_almost_eq(pole.global_position.length(), _night._height(_night._flat(pole.global_position)), 0.05, id)
	for street: String in _night._lights:
		for l: Dictionary in _night._lights[street]:
			var n: Node3D = l["node"]
			var up: float = n.global_position.length() - _night._height(_night._flat(n.global_position))
			match l["make"]:
				"lamp", "pump": assert_almost_eq(up, 0.0, 0.05)
				"string": assert_between(up, 3.4, 6.4)
	var p := Vector2(-150.0, 95.0)
	assert_almost_eq(_night._flat(_night._ground(p)).distance_to(p), 0.0, 0.05, "there and back")


func test_after_the_end_nothing_is_asked_and_the_streets_stay() -> void:
	_open("on")
	GameState.stats["anvil_night_on"] = 1
	_night._tick_off("lit")
	_through_a_save()
	assert_eq(_night.part(), "")
	for id: String in Night.LINES:
		assert_true((_night.lines[id] as Night.Cable).done(), id)
	_night._give("street", true)
	for k: int in 60:
		_night._run_lights(0.1)
	for l: Dictionary in _night._lights["street"]:
		assert_eq(float(l["k"]), 1.0)
