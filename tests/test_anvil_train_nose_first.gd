extends GutTest
## The train job on the last planet (planet/planets/anvil/engine_nine.gd): the wagon that is to be fetched from
## the station's side track couples behind the engine only. Coupled in front nothing let go of it, and the job
## had no way on. The set-up is that of tests/test_anvil_engine_nine.gd; the player drives by hand here.

const Nine := preload("res://planet/planets/anvil/engine_nine.gd")
const Words := preload("res://planet/planets/anvil/nine_words.gd")
const Trail := preload("res://planet/planets/anvil/foundry_trail.gd")
const Seat := preload("res://planet/planets/anvil/machine_seat.gd")
const FREQ: int = 256
## Where the game puts Anvil's sites 17, 12 and 4.
const HUBS: Dictionary = {
	17: Vector3(0.199186027, 0.975680828, 0.09149842),
	12: Vector3(0.336147934, 0.843968034, -0.417998224),
	4: Vector3(-0.373582959, 0.58044225, -0.723548591),
}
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
	func say(_text: String) -> void:
		pass
	func turn_view(_a: float) -> void:
		pass


static var _ground: Dictionary = {}

var _old: Array
var _world: World
var _trail: Trail
var _nine: Nine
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
	for site: int in HUBS:
		var c: int = grid.cell_at((HUBS[site] as Vector3).normalized())
		terrain.reserve_site(c, 82.0, 40.0)
		hubs[site] = grid.centers[c]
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
	_world.objectives.chain = (route["objectives"] as Array).filter(func(d: Dictionary) -> bool: return d.get("trail") == "rail")
	if part != "":
		GameState.stats = {}
	for p: Array in Nine.PARTS:
		if p[0] == part or part == "":
			break
		GameState.stats[p[1]] = p[2]
	if part != "":
		GameState.flags = {}
	_world.objectives.step = 0
	_trail = Trail.new()
	_trail.ctx = _ground
	_trail.world = _world
	_seat = QuickSeat.new()
	_seat.world = _world
	_seat.lumi = _world.patch
	_trail.seat = _seat
	_trail.add_child(_seat)
	_world.add_child(_trail)
	_nine = Nine.new()
	_trail.add_child(_nine)
	_nine.setup(_trail)
	_nine.set_process(false)
	_nine.cfg["load_s"] = 0.02
	_world.patch.global_position = terrain.ground((_ground["hubs"] as Array)[17])
	_nine._lay_out()
	_nine.land.set_process(false)


## The test player at the controls until `until` holds. Returns the seconds of play it took.
func _play(until: Callable, most: float = 700.0) -> float:
	var t: float = 0.0
	if not _seat.taken():
		_nine._climb()
	while t < most and not bool(until.call()):
		_seat.press = ""
		if _nine._busy:
			await get_tree().process_frame
			continue
		if not _seat.taken():
			if _nine._chain_wanted():
				_nine._hook_chain()
			_nine._climb()
		_nine.trail_play({}, DT)
		_nine._drive(DT)
		t += DT
	assert_true(bool(until.call()), "after %.0f s: %s, engine on %s" % [t, _nine.stage(), _nine.line.vehicle("engine")])
	return t


func _part_is(id: String) -> Callable:
	return func() -> bool: return _nine.part() == id


## What a save and a load do to the flags and stats: numbers come back as floats.
func _through_a_save() -> void:
	_nine._keep()
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	_open()


## The player's own hand: full forward (1), full back (-1) or nothing (0) until `until` holds or `most` seconds
## are over. After a clank he lets go of the key and presses it again: that is how a wagon couples.
func _by_hand(way: float, until: Callable, most: float) -> void:
	var t: float = 0.0
	while t < most and not bool(until.call()):
		var let_go: bool = _nine.line._clanked and _nine.line.speed == 0.0
		_seat.press = ""
		_seat.bot_axis = Vector2(0.0, 0.0 if let_go else way)
		_nine._drive(DT)
		t += DT
	_seat.bot_axis = Vector2.ZERO


func _stop() -> void:
	_by_hand(0.0, func() -> bool: return _nine.line.speed == 0.0, 40.0)
	assert_eq(_nine.line.speed, 0.0, "set-up: it stands")


## One tap on A (-1) or D (1).
func _tap(side: float) -> void:
	_seat.press = ""
	_seat.bot_axis = Vector2(side, 0.0)
	_nine._drive(DT)
	_seat.bot_axis = Vector2.ZERO
	_nine._drive(DT)


## Whether the engine's middle is on the main line, and how far along.
func _on_main(from_m: float, to_m: float) -> bool:
	var v: Dictionary = _nine.line.vehicle("engine")
	return str(v["track"]) == "main" and float(v["m"]) > from_m and float(v["m"]) < to_m


## Back out until the engine is before the first points of the side track, then stand.
func _back_out() -> void:
	_by_hand(-1.0, func() -> bool: return _on_main(-INF, _nine._m("gate1") - 5.0), 120.0)
	assert_true(_on_main(-INF, _nine._m("gate1") - 5.0), "set-up: he is back before the points: %s" % _nine.line.vehicle("engine"))
	_stop()


## Past the side track on the main line, as when he first came in, then stand: from here the job knows the way.
func _drive_past() -> void:
	_tap(1.0)
	assert_eq(int(_nine.line.points["loop_in"]), 0, "set-up: the points are straight")
	_by_hand(1.0, func() -> bool: return _on_main(_nine._m("kiln") - 18.0, INF), 120.0)
	_stop()
	assert_false(_nine._move().is_empty(), "the job knows a way to the wagon")


## At the station with the four garden wagons: out over the points, the points to the side track, and in with
## the engine first, up to the wagon and against it for a while.
func _nose_in() -> void:
	_open("pots")
	assert_eq(_nine.stage(), "fetch", "set-up: the wagon is what comes next")
	_nine._climb()
	_back_out()
	_tap(-1.0)
	assert_eq(int(_nine.line.points["loop_in"]), 1, "set-up: the points are set to the side track")
	_by_hand(1.0, func() -> bool: return not _nine.line.wagons(1).is_empty(), 60.0)
	_stop()
	assert_eq(str(_nine.line.vehicle("engine")["track"]), "loop", "set-up: he is in the side track")
	assert_eq(_nine.line.wagons(), ["soil", "water", "saplings", "glass"], "set-up: with his train")


## What an older save holds: the wagon in front.
func _hang_it_in_front() -> void:
	_nose_in()
	if _nine.line.wagons(1).is_empty():
		assert_true(_nine.line.couple("engine", "pots"), "set-up: nose and wagon touch")
	assert_eq(_nine.line.wagons(1), ["pots"], "set-up: it hangs in front")


func _fetched() -> bool:
	return _nine.line.made(Nine.TRAIN) == 5


## Holds before and after the repair: when this one fails, the set-up is wrong.
func test_out_and_past_the_side_track_it_is_fetched() -> void:
	_open("pots")
	_nine._climb()
	_back_out()
	_drive_past()
	await _play(_fetched, 400.0)


func test_the_wagon_does_not_couple_in_front_and_can_still_be_fetched() -> void:
	var said: Array = []
	var hear: Callable = func(text: String, _kind: String) -> void: said.append(text)
	EventBus.toast.connect(hear)
	_nose_in()
	EventBus.toast.disconnect(hear)
	assert_eq(_nine.line.wagons(1), [], "however gently he pushes")
	assert_true(said.has(Words.hint("back_in")), "he is told how: %s" % [said])
	assert_almost_eq(float(_nine.line.vehicle("pots")["m"]), _nine._m("pots"), 0.01, "it was not pushed")
	_back_out()
	_drive_past()
	await _play(_fetched, 400.0)


func test_a_save_with_the_wagon_in_front_is_put_right() -> void:
	_hang_it_in_front()
	_through_a_save()
	assert_eq(_nine.line.wagons(1), [], "nothing in front any more")
	assert_eq(_nine.line.wagons(), ["soil", "water", "saplings", "glass"], "his train as it was")
	assert_eq(str(_nine.line.vehicle("pots")["track"]), "loop")
	assert_almost_eq(float(_nine.line.vehicle("pots")["m"]), _nine._m("pots"), 0.01, "on its mark")
	assert_false(_nine._move().is_empty(), "the job knows a way to it")
	await _play(_fetched, 400.0)


## He turned into the side track before he had stopped at the station: the step before is still open.
func test_so_is_one_from_just_before_the_station() -> void:
	_hang_it_in_front()
	GameState.stats["anvil_nine_way1"] = 9
	_through_a_save()
	assert_eq(_nine.part(), "run1")
	assert_eq(_nine.line.wagons(1), [], "nothing in front any more")
	await _play(_part_is("pots"), 200.0)
	await _play(_fetched, 400.0)
