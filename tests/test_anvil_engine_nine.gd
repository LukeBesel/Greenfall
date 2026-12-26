extends GutTest
## The chapter Engine Nine (planet/planets/anvil/engine_nine.gd) on Anvil's real ground, with a seat that
## plays without waiting for frames: every step from where the last one leaves the train, saving, wrong
## moves, and the engine that comes round. In the whole game it is played by tools/anvil_chapters_preview.gd.

const Nine := preload("res://planet/planets/anvil/engine_nine.gd")
const Words := preload("res://planet/planets/anvil/nine_words.gd")
const Trail := preload("res://planet/planets/anvil/foundry_trail.gd")
const Seat := preload("res://planet/planets/anvil/machine_seat.gd")
const HomeLight := preload("res://planet/planets/anvil/home_light.gd")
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


## The world's own screens: the pause menu, the map.
class Screens extends SliceOrbit:
	var up := false

	func any_screen_open() -> bool:
		return up

	func set_input(_on: bool) -> void:
		pass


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


## Count the arrangements actually visited, independent of the speed of the test machine.
class SearchLine:
	extends "res://planet/planets/anvil/rail_line.gd"
	var checked: int = 0

	func _placed(now: Array, spots: Array, names: Array, places: Dictionary) -> bool:
		checked += 1
		return super(now, spots, names, places)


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
	_ground = {"planet": "anvil", "grid": grid, "terrain": terrain, "hubs": hubs, "survey": planet}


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


func _where() -> Dictionary:
	var out: Dictionary = {}
	for v: Dictionary in _nine.line.vehicles:
		out[v["id"]] = [v["track"], snappedf(float(v["m"]), 0.01)]
	return out


func test_the_parts_are_the_cards_steps() -> void:
	var steps: Array = (PlanetFiles.read("anvil", "route.json")["objectives"] as Array).filter(func(d: Dictionary) -> bool: return d.get("trail") == "rail")
	assert_eq(steps.size(), Nine.PARTS.size())
	for i: int in steps.size():
		assert_eq([steps[i]["part"], steps[i]["key"], int(steps[i]["target"])], Nine.PARTS[i])
	assert_eq(steps[0]["id"], Nine.FIRST)
	assert_eq(steps[steps.size() - 1]["id"], Nine.LAST)


func test_every_word_asked_for_is_there_and_plain() -> void:
	var code: String = FileAccess.get_file_as_string("res://planet/planets/anvil/engine_nine.gd")
	var all := PackedStringArray()
	for call_: Array in [["Words\\.hint\\(\"(\\w+)\"", Words.hint], ["Words\\.toast\\(\"(\\w+)\"", Words.toast], ["_say\\(\"(\\w+)\"", Words.wren], ["_mark_hint\\(\"(\\w+)\"", Words.hint]]:
		for m: RegExMatch in RegEx.create_from_string(call_[0]).search_all(code):
			var text: String = (call_[1] as Callable).call(m.get_string(1))
			assert_ne(text, "", m.get_string())
			all.append(text)
	for id: String in ["doors", "fuse", "brake", "climb", "waybill", "order", "chain", "book", "horn", "let_go", "load", "water", "stray", "leave_wagon"]:
		assert_ne(Words.prompt(id), "", id)
		all.append(Words.prompt(id))
	for run: String in ["run1", "water", "run2"]:
		for id: String in JSON.parse_string(FileAccess.get_file_as_string(Nine.PATH))["views"][run]:
			assert_ne(Words.wren(id), "", id)
			all.append(Words.wren(id))
	for letter: Dictionary in Words.letters().values():
		all.append(letter["body"])
	all.append_array(Words.closing())
	for text: String in all:
		assert_false(text.contains("!") or text.contains("\u2014") or text.contains("\u2013") or text.contains(" - "), text)


func test_waking_goes_one_thing_after_the_other() -> void:
	_open("wake")
	var use: Interactables = _world.interactables
	var at := func(id: String) -> bool:
		return use.try_use((_nine._anchors[id] as Node3D).global_position)
	assert_false(at.call("fuse"), "the doors come first")
	assert_true(at.call("doors"))
	assert_eq(int(GameState.stats["anvil_nine_ready"]), 1)
	assert_true(at.call("fuse"))
	assert_true(use.try_use(_nine._cab_side()), "the brake, from the ground")
	assert_eq(int(GameState.stats["anvil_nine_ready"]), 3)
	assert_true(_seat.taken(), "and he sits in the cab")


func test_from_every_step_there_is_a_way_on() -> void:
	for p: Array in Nine.PARTS.slice(1, 7):
		_open(str(p[0]))
		assert_eq(_nine.part(), str(p[0]))
		assert_eq(_nine.line.vehicles.size(), 7, "an engine, five wagons and the stray one")
		assert_false(_nine._move().is_empty(), "%s: a first move" % p[0])
		assert_true(_nine.trail_target({}) is Vector3)


func test_the_garden_train_is_made_up_with_a_save_in_the_middle() -> void:
	_open("shunt")
	var s: float = await _play(func() -> bool: return _nine.line.wagons().size() > 0)
	var was: Dictionary = _where()
	var row: Array = _nine.line.wagons().duplicate()
	_through_a_save()
	assert_eq(_where(), was, "everything where it was")
	assert_eq(_nine.line.wagons(), row)
	assert_false(_seat.taken())
	s += await _play(_part_is("run1"))
	assert_eq(_nine.line.wagons(), ["soil", "water", "saplings", "glass"])
	gut.p("shunt: %.1f min" % (s / 60.0))


func test_the_first_run_past_the_pipe_and_the_signal() -> void:
	_open("run1")
	await _play(func() -> bool: return _nine.done("hooked"))
	assert_false(_nine.done("pipe"))
	_through_a_save()
	assert_true(_nine.done("hooked"))
	await _play(func() -> bool: return _nine.done("pipe"))
	assert_true(_nine.line.gates["pipe"]["open"])
	assert_false(_nine.done("gate1"), "the signal is red until the points are right")
	await _play(_part_is("pots"))
	assert_true(_nine.done("gate1"))
	assert_true(_nine.done("run1:0"), "a garden answered the horn")
	assert_eq(int(_nine.line.points["loop_in"]), 0)


## The story asks him to climb down here. Q gives way when the player uses it for something else, E always has a key.
func test_e_climbs_down_where_the_chain_has_to_be_hooked() -> void:
	_open("run1")
	await _play(func() -> bool: return _nine.stage() == "chain" and _nine._at_aim())
	assert_eq(_nine._act(), "leave")
	_seat.bot_axis = Vector2.ZERO
	_seat.press = "interact"
	_nine._drive(DT)
	_seat.press = ""
	assert_false(_seat.taken(), "he stands beside the cab")
	assert_false(_nine.done("hooked"), "the chain is still his to hook")
	await _play(func() -> bool: return _nine.done("pipe"))


func test_the_chain_keeps_its_length_and_the_pipe_ends_beside_the_rails() -> void:
	_open("run1")
	_nine.state["hook_m"] = _nine._m("pipe") - float(_nine.cfg["chain_before_pipe_m"])
	var home: Transform3D = _nine._pipe_xf()
	var ring: Node3D = _nine.land.thing("pipe").get_node("Hook")
	var first: float = -1.0
	for i: int in 11:
		var k: float = i / 10.0
		_nine._pose_pipe(k)
		var nose := Vector3(0.0, ring.position.y, float(_nine.cfg["chain_before_pipe_m"]) - 4.0 + float(_nine.cfg["pull_m"]) * k)
		var far: float = (home.affine_inverse() * ring.global_position).distance_to(nose)
		first = far if first < 0.0 else first
		assert_almost_eq(far, first, 0.25, "at %.1f" % k)
	assert_lt((home.affine_inverse() * ring.global_position).x, -2.4, "off the rails")


func test_pots_and_water() -> void:
	_open("pots")
	await _play(_part_is("water"))
	assert_eq(str(_nine.state["pots"]), "111")
	assert_eq(_nine.line.wagons().size(), 5)
	await _play(_part_is("run2"))
	assert_almost_eq(float(_nine.state["level"]), 1.0, 0.001)


## E still down as he drives off, or as he climbs down: the water ran on beside the rails, with the spout over them.
func test_the_water_crane_stops_when_he_leaves_it() -> void:
	_open("water")
	await _play(func() -> bool: return _nine.stage() == "water" and _nine._at_aim())
	var spout: Node3D = _nine.land.thing("crane").get_node("Spout")
	var stream: Node3D = spout.get_node("Stream")
	for drives: bool in [false, true]:
		_nine._climb()
		_seat.bot_axis = Vector2.ZERO
		_seat.press = "interact"
		for i: int in 40:
			_nine._drive(DT)
		assert_true(stream.visible, "it runs while E is held")
		if drives:
			_seat.bot_axis = Vector2(0.0, 1.0)
			for i: int in 4:
				_nine._drive(DT)
			_seat.press = ""
			for i: int in 80:
				_nine._drive(DT)
		else:
			_seat.press = "drop"
			_nine._drive(DT)
			_seat.press = ""
			assert_false(_seat.taken())
			await wait_seconds(1.6)
		assert_false(stream.visible, "no more water")
		assert_almost_eq(absf(spout.rotation.y), PI * 0.5, 0.02, "and the rails are free")
	assert_lt(float(_nine.state["level"]), 1.0)


## He climbs down while the view still swings from the cab over the yard: it swung on, away from his own.
func test_his_own_view_stays_when_he_climbs_down() -> void:
	_open("deliver")
	_nine._climb()
	_nine._drive(DT)
	assert_eq(_nine._view, "yard", "it begins to rise")
	_nine._leave()
	var cam: SphereCam = _world.orbit.cam as SphereCam
	cam.distance = 9.0  # as the seat gives it back
	cam.pitch = -0.2
	await wait_seconds(1.5)
	assert_almost_eq(cam.distance, 9.0, 0.01)
	assert_almost_eq(cam.pitch, -0.2, 0.01)


## Into the side track forwards: the wagon with the pots stands in front of the engine. It coupled there, where
## no key lets go of it and nothing counts it, and the story stood still.
func test_no_other_wagon_couples_in_front() -> void:
	_open("pots")
	_nine._climb()
	var pots: Dictionary = _nine.line.vehicle("pots")
	var way: Array = [str(pots["track"]), float(pots["m"])]
	assert_true(_nine.move_train(_nine._m("gate1")))
	var line: Nine.Line = _nine.line
	assert_true(line.set_points("loop_in", 1))
	for i: int in 4000:
		var stands: bool = i % 40 == 39  # the key is let go now and then, as by somebody who tries again
		_seat.bot_axis = Vector2(0, 0.0 if stands else 0.4)
		_nine._drive(DT)
		if line._clanked and i > 3000:
			break
	assert_eq(str(line.vehicle("engine")["track"]), "loop", "he is in the side track")
	assert_true(line.wagons(1).is_empty(), "nothing hangs in front")
	assert_eq([str(line.vehicle("pots")["track"]), float(line.vehicle("pots")["m"])], way, "the wagon stands where it stood")
	_through_a_save()
	await _play(_part_is("water"))
	assert_eq(line.wagons().size(), 4)
	assert_eq(_nine.line.wagons().size(), 5, "and behind the engine it couples")


## A save from before that: the wagon hangs in front already.
func test_a_save_with_a_wagon_stuck_in_front_goes_on() -> void:
	_open("pots")
	var line: Nine.Line = _nine.line
	var e: Dictionary = line.vehicle("pots")
	var row: Array = line.train_of("engine")
	line._trains.erase(line.train_of("pots"))
	row.push_front("pots")
	e["track"] = "main"
	e["m"] = float(line.vehicle("engine")["m"]) + 7.2
	line._span.clear()
	assert_eq(line.wagons(1), ["pots"])
	_through_a_save()
	assert_true(_nine.line.wagons(1).is_empty())
	await _play(_part_is("water"))
	assert_eq(_nine.line.wagons().size(), 5)


func test_the_second_run_takes_the_coal_wagon_along() -> void:
	_open("run2")
	await _play(func() -> bool: return _nine.line.wagons(1).has("stray"))
	_through_a_save()
	assert_true(_nine.line.wagons(1).has("stray"), "still in front after a load")
	await _play(func() -> bool: return _nine.done("stray"))
	assert_lt(await _play(_part_is("deliver")), 90.0, "back off the points and on, not round by the last station")
	assert_eq(str(_nine.line.vehicle("stray")["track"]), "spur")
	assert_eq(_nine.line.wagons().size(), 5)


func test_each_wagon_comes_to_its_own_garden_with_a_save_in_the_middle() -> void:
	_open("deliver")
	await _play(func() -> bool: return int(GameState.stats.get("anvil_nine_left", 0)) == 2)
	var was: Dictionary = _where()
	_through_a_save()
	assert_eq(_where(), was)
	assert_eq(int(GameState.stats["anvil_nine_left"]), 2)
	await _play(_part_is("book"))
	for kind: String in Nine.GARDEN:
		assert_eq(str(_nine.line.vehicle(kind)["track"]), str(Nine.GARDEN[kind]), kind)


func test_no_wagon_is_left_in_another_ones_garden() -> void:
	_open("deliver")
	_nine._climb()
	_nine.line.vehicle("pots")["track"] = "garden_0"
	_nine.line.vehicle("pots")["m"] = 6.0
	assert_ne(_nine._act(), "leave_wagon")
	_nine.line.vehicle("pots")["track"] = "garden_4"
	assert_eq(_nine._act(), "leave_wagon")


func test_an_engine_left_in_the_middle_of_nowhere_comes_round() -> void:
	_open("run1")
	assert_true(_nine.move_train(900.0))
	var terrain: SphereTerrain = _ground["terrain"]
	_world.patch.global_position = _nine.engine.global_position + _nine.engine.global_basis.x * 6.0
	_nine._tend()
	assert_almost_eq(float(_nine.line.vehicle("engine")["m"]), 900.0, 0.01, "he stands beside it: it stays")
	_world.patch.global_position = terrain.ground((_ground["hubs"] as Array)[17])
	_nine._tend()
	assert_lt(float(_nine.line.vehicle("engine")["m"]), 200.0, "at the base he is at")
	assert_eq(_nine.line.wagons().size(), 4, "with its train")
	for id: String in _nine.line.train_of("engine"):
		assert_eq(str(_nine.line.vehicle(id)["track"]), "main")
	_nine.move_train(900.0)
	_world.patch.global_position = terrain.ground((_ground["hubs"] as Array)[12])
	_nine._tend()
	assert_almost_eq(float(_nine.line.vehicle("engine")["m"]), 900.0, 0.01, "not past the pipe that still lies there")


## The train backed into siding A at Roundhouse End, its nose at the points.
func _into_siding() -> void:
	var at: float = _nine.line.length("A") - 1.0
	for id: String in _nine.line.train_of("engine"):
		var v: Dictionary = _nine.line.vehicle(id)
		v["track"] = "A"
		v["m"] = at - float(v["len"]) * 0.5
		v["rev"] = _nine.line._flip[id]
		at -= float(v["len"])
	_nine.line._span.clear()
	_nine._draw_train()


## Once the work was at Kiln Street or in the quarry the engine stayed wherever he had left it, up to five kilometres
## from the base the card sends him to, after a load too. Here it is in a siding back at Roundhouse End.
func test_it_comes_round_to_the_work_at_kiln_street_and_in_the_quarry() -> void:
	var terrain: SphereTerrain = _ground["terrain"]
	for case: Array in [["pots", "fetch", 12], ["pots", "bay", 12], ["run2", "quarry", 4], ["deliver", "deliver", 4], ["book", "book", 4]]:
		var now: String = case[1]
		_open(str(case[0]))
		if now == "bay":
			await _play(func() -> bool: return _nine.stage() == "bay")
			_nine._leave()
		elif now == "quarry":
			_nine._tick_off("stray")
			_nine._tick_off("gate2")
			_nine.line.vehicle("stray")["track"] = "spur"
			_nine.line.vehicle("stray")["m"] = _nine.line.length("spur") - 6.0
			_nine._settle_gates()
		_into_siding()
		_through_a_save()
		assert_eq(_nine.stage(), now)
		var train: Array = _nine.line.train_of("engine").duplicate()
		var parked: Dictionary = _where()
		for id: String in train:
			parked.erase(id)
		_nine._tend()
		assert_eq(str(_nine.line.vehicle("engine")["track"]), "A", "%s: he is beside it, it stays" % now)
		var hub: Vector3 = terrain.ground((_ground["hubs"] as Array)[int(case[2])])
		_world.patch.global_position = hub
		_nine._tend()
		assert_lt(_nine.engine.global_position.distance_to(hub), 200.0, "%s: at the base he is at" % now)
		assert_eq(_nine.line.train_of("engine"), train, "%s: with its train" % now)
		var positions: Dictionary = _where()
		for id: String in parked:
			assert_eq(positions[id], parked[id], "%s: leaves %s parked" % [now, id])
		for i: int in range(1, train.size()):
			var gap: float = (_nine.nodes[train[i]] as Node3D).global_position.distance_to((_nine.nodes[train[i - 1]] as Node3D).global_position)
			assert_almost_eq(gap, 7.2 if i == 1 else 6.4, 0.3, "%s: one behind the other" % now)
		if now == "deliver" and _nine.engine.global_position.distance_to(hub) < 200.0:
			# A second recall would undo a short move within the yard.
			assert_true(_nine.move_train(_nine._m("quarry") + 2.0))
		var there: float = float(_nine.line.vehicle("engine")["m"])
		_world.patch.global_position = hub + (hub - _nine.engine.global_position).normalized() * 330.0
		_nine._tend()
		assert_eq(float(_nine.line.vehicle("engine")["m"]), there, "%s: it does not jump about in the yard" % now)
		if _nine.engine.global_position.distance_to(hub) > 200.0:
			continue  # without the repair: no minutes of driving for nothing
		match now:
			"fetch":
				await _play(func() -> bool: return _nine.stage() == "bay")
			"bay":
				await _play(func() -> bool: return int(GameState.stats.get("anvil_nine_pots", 0)) > 0)
			"quarry":
				await _play(_part_is("deliver"))
			"deliver":
				await _play(func() -> bool: return int(GameState.stats.get("anvil_nine_left", 0)) > 0)


func test_the_coal_wagon_stays_in_front_when_lumi_lands() -> void:
	_open("run2")
	var line: Nine.Line = _nine.line
	line.vehicle("stray")["m"] = float(line.vehicle("engine")["m"]) + 7.2
	line._span.clear()
	assert_true(line.couple("engine", "stray"))
	_into_siding()
	_through_a_save()
	line = _nine.line
	_world.patch.global_position = (_ground["terrain"] as SphereTerrain).ground((_ground["hubs"] as Array)[4])
	_world.launching = true
	_nine._tend()
	assert_eq(str(line.vehicle("engine")["track"]), "A")
	_world.launching = false
	_nine._tend()
	assert_eq(str(line.vehicle("engine")["track"]), "main")
	assert_eq(line.wagons(1), ["stray"])
	assert_eq(line.wagons(), Nine.TRAIN)
	assert_almost_eq(float(line.vehicle("engine")["m"]), _nine._m("gate2") - 12.0, 0.01)
	assert_almost_eq(float(line.vehicle("stray")["m"]), _nine._m("gate2") - 4.8, 0.01)
	var after: Dictionary = line.to_state()
	assert_false(_nine.move_train(1.0), "no room for the tail")
	assert_false(_nine.move_train(line.length("main") - 1.0), "no room for the coal wagon")
	assert_eq(line.to_state(), after)


func test_a_missing_garden_does_not_search_wagon_orders() -> void:
	var line := SearchLine.new()
	line.add_vehicle("soil", Nine.Line.WAGON_LEN, "A", 10.0)
	var sec: Dictionary = {"segs": [["A"]], "safe": 1.0, "end": 30.0, "rows": [[10.0, ["soil"], 0]], "forks": [], "leaf": true}
	var yard: Dictionary = {"secs": [sec], "room": 60.0}
	assert_eq(line._trips(yard, [], {"soil": "garden_0"}, -1), [[-1, 0]])
	assert_eq(line.checked, 0, "no such track in this yard")
	sec["leaf"] = false
	assert_eq(line._trips(yard, [], {"soil": "A"}, -1), [[-1, 0]])
	assert_eq(line.checked, 0, "a through track cannot be a destination")
	sec["leaf"] = true
	assert_eq(line._trips(yard, [], {"soil": "A"}, -1), [])
	assert_eq(line.checked, 1, "a real siding is checked")


func test_the_hint_counts_only_real_metres() -> void:
	for distance: float in [INF, -INF, NAN]:
		assert_eq(Words.metres("Pull", distance), "Pull")
	assert_eq(Words.metres("Pull", 7.75), str(TranslationServer.translate("%s  %d m")) % ["Pull", 8])


func test_after_the_chapter_it_stays_where_he_leaves_it() -> void:
	_open("nothing left")
	_into_siding()
	_world.patch.global_position = (_ground["terrain"] as SphereTerrain).ground((_ground["hubs"] as Array)[4])
	_nine._tend()
	assert_eq(str(_nine.line.vehicle("engine")["track"]), "A")


## With the points wrong he backs past the gardens and on down the line. From there no way to them was found: no mark, no
## marker, a hint with nineteen digits of metres, and seconds of standstill while every order of the wagons was tried.
func test_far_down_the_line_he_is_told_the_way_back_to_the_gardens() -> void:
	_open("deliver")
	assert_true(_nine.move_train(_nine._m("quarry") - 600.0))
	_nine._climb()
	var move: Dictionary = _nine._move()
	assert_eq(str(move.get("do", "")), "go")
	assert_true(_nine.line.route_ok)
	assert_almost_eq(_nine._left(move), 600.0, 1.0)
	assert_eq(_nine._hint(move), Words.metres(Words.hint("over_points"), 600.0))
	if move.is_empty():
		return
	await _play(func() -> bool: return int(GameState.stats.get("anvil_nine_left", 0)) > 0)


## Esc or the map just after the book was closed: the evening went by behind it, and the step was done.
func test_the_evening_waits_for_a_free_picture() -> void:
	_open("book")
	var screens := Screens.new()
	screens.cam = _world.orbit.cam
	_world.orbit = autofree(screens)
	var films := func() -> Array: return get_tree().get_nodes_in_group(StoryScene.FILMS)
	screens.up = true
	_nine._read_book()
	await wait_seconds(0.9)
	assert_eq((films.call() as Array).size(), 0, "not behind a screen")
	_world.launching = true  # on the map he chose another base
	screens.up = false
	await wait_seconds(0.2)
	assert_eq((films.call() as Array).size(), 0, "nor in the rocket")
	assert_false(_nine._busy, "the book can be read again")
	assert_eq(int(GameState.stats.get("anvil_nine_book", 0)), 0)
	_world.launching = false
	_nine._read_book()
	await wait_seconds(0.9)
	var film: Cine = (films.call() as Array)[0] if not (films.call() as Array).is_empty() else null
	assert_not_null(film, "now it is seen")
	if film == null:
		return
	film.skipped = true
	await wait_seconds(2.0)
	assert_eq(int(GameState.stats["anvil_nine_book"]), 1)
	assert_false(_nine._busy)


## He backs gently into a garden after the last delivery: the wagon coupled again, no key let go of it, and after a
## load its garden stood bare.
func test_a_delivered_wagon_stays_in_its_garden() -> void:
	_open("nothing left")
	_nine._climb()
	var line: Nine.Line = _nine.line
	line.vehicle("engine")["rev"] = false  # its back to the gardens, as when he came
	line._span.clear()
	_seat.bot_axis = Vector2(0.0, -0.3)
	for i: int in 2000:
		_nine._drive(DT)
		if line._clanked or not line.wagons().is_empty():
			break
	assert_true(line._clanked, "it came up to the wagon")
	assert_true(line.wagons().is_empty(), "and leaves it there")
	assert_true(_nine._is_home("saplings"))
	assert_true(line.couple("engine", "saplings"), "a save from before that has it on the train")
	_through_a_save()
	assert_true(_nine.line.wagons().is_empty())
	assert_true(_nine._is_home("saplings"))
	assert_true((_nine.land.thing("garden_2").get_node("After") as Node3D).visible, "the garden is green")


## The rocket can be sent off from the map while he drives: he is out of the seat before the engine hears of it. With
## no mark on the rails, as here, it kept its speed, and its sound went on at every other base.
func test_the_rocket_takes_him_off_a_running_engine() -> void:
	_open("nothing left")
	_nine._climb()
	_seat.bot_axis = Vector2(0.0, 1.0)
	for i: int in 60:
		_nine._drive(DT)
	assert_gt(_nine.line.speed, 0.5, "it runs")
	assert_false(_nine._mark.visible or _nine._pin.visible, "and nothing is marked")
	_nine._keep()
	assert_true(bool(GameState.flags[Nine.STATE]["seated"]))
	_seat.stand(Vector3.ZERO, Vector3.FORWARD)  # as the seat does when he is aboard the rocket
	_nine._tend()
	assert_eq(_nine.line.speed, 0.0, "it stands")
	assert_false(bool(GameState.flags[Nine.STATE]["seated"]), "and a load leaves him where he is")


func test_after_the_chapter_all_of_it_stays() -> void:
	_open("nothing left")
	assert_eq(_nine.part(), "")
	assert_true(_nine.done("doors"))
	for kind: String in Nine.GARDEN:
		assert_true(_nine._is_home(kind), kind)
	_nine._climb()
	_nine._drive(DT)
	assert_true(_seat.taken(), "he may still drive it")


## The chapter after this one looks for level ground beside The Pour, and without any it could not begin. Anvil is the
## same globe for everybody, so this is the place it has to find: wherever Lumi stands, and with old gates all round.
func test_the_casting_yard_of_the_last_chapter_has_its_ground() -> void:
	var ground: SphereTerrain = _ground["terrain"]
	var survey: PlanetData = _ground["survey"]
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.planet = survey
	globe.grid = _ground["grid"]
	var picks: Array[int] = globe._hub_picks(20)
	assert_eq(picks.size(), 20)
	if picks.size() < 20:
		return
	for site: int in HUBS:
		assert_lt(globe.grid.centers[picks[site]].distance_to(HUBS[site]), 0.0001, "base %d where the game has it" % site)
	var cells := SphereCells.new(globe.grid.cell_count())
	cells.state = survey.state.duplicate()
	# Give the casting yard a private pad, so the shared train fixture stays unchanged.
	var terrain := SphereTerrain.new(globe.grid, ground.seed_value)
	terrain.set_cell_elevation(survey.elevation, ground.elevation_scale, ground.elevation_offset)
	var site_pad: Dictionary = terrain.reserve_site(picks[HomeLight.SITE], OrbitPlanet.HUB_SITE_M, OrbitPlanet.SITE_BLEND_M)
	assert_false(site_pad.is_empty())
	if site_pad.is_empty():
		return
	var pad: Transform3D = site_pad["transform"]
	var how: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HomeLight.CONFIG))["place"]
	var gates := PackedVector3Array()
	for k: int in 36:
		gates.append(pad * (Vector3.BACK.rotated(Vector3.UP, TAU * k / 36.0) * 73.0))
	for k: int in 4:
		var lumi: Vector3 = pad * (Vector3.BACK.rotated(Vector3.UP, TAU * k / 4.0) * 73.0)
		var spot: Dictionary = HomeLight.pick_ground(pad, terrain, globe.grid, cells, gates if k == 0 else PackedVector3Array(), how, lumi)
		assert_false(spot.is_empty(), "there is a place, he stands at %d" % k)
		if not spot.is_empty():
			assert_lt(float(spot["uneven"]), float(how["uneven"]))
