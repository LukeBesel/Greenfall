extends GutTest
## The last order (planet/planets/ochre/ochre_last_haul.gd) on a small globe with a road made by hand:
## how OH-3 drives, waits and stops, what is saved, and old saves. The whole chapter is played by
## tools/ochre_switch_preview.gd (--ochre-haul --autoplay).

const ROAD_M: float = 600.0

class Steps extends Objectives:
	func _process(_delta: float) -> void:
		pass


## Lumi as far as a film asks for him.
class Walker extends Node3D:
	var sphere_motor := SphereMotor.new()


class World extends Node3D:
	var patch: Walker
	var objectives: Objectives
	var interactables: Interactables
	var orbit: SliceOrbit


class Screens extends SliceOrbit:
	var open: bool = false

	func any_screen_open() -> bool:
		return open


## Only whether his pages are up.
class Juno extends JunoHub:
	func _ready() -> void:
		pass
	func _input(_event: InputEvent) -> void:
		pass


## At the truck stop, with the last scene only counted.
class AtStop extends OchreLastHaul:
	var films: int = 0

	func _on_stop(_local: Vector3) -> Variant:
		return Transform3D(Basis(), line.land.focus.global_position)

	func _farewell() -> void:
		films += 1


var world: World
var line: OchreLampLine
var haul: OchreLastHaul
var lumi: Node3D
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {OchreLampLine.DONE: true}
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
	var step: float = 620.0 / terrain.R
	var hubs: Array[Vector3] = [Vector3.UP, Vector3(sin(step), cos(step), 0), Vector3(0, cos(step), sin(step))]
	var land := OchreHinter.new()
	world.add_child(land)
	land.setup(grid, terrain, cells, hubs, 4471, null)
	land._finish_plan()
	land.set_process(false)
	land.focus = lumi
	line = OchreLampLine.new()
	line.land = land
	world.add_child(line)
	line.set_process(false)
	for i: int in 200:
		if line.ready_:
			break
		line._build(12)
	haul = line._haul
	haul.set_process(false)


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


## A straight road of four equal drives with one stone in the first.
func _road() -> void:
	GameState.stats = {}
	var r: float = line.land.terrain.R
	for i: int in int(ROAD_M / 4.0) + 1:
		haul._path.append(Vector3(sin(i * 4.0 / r), cos(i * 4.0 / r), 0.0))
		haul._along.append(i * 4.0)
	haul._stop_m = [0.0, 150.0, 300.0, 450.0, 600.0]
	haul._leave_m = [0.0, 150.0, 300.0, 450.0, 600.0]
	haul._snags = [{"m": 60.0, "kind": "stone"}]
	_ask("ochre_haul_1")
	haul._build_truck()


func _ask(key: String) -> void:
	if world.objectives == null:
		world.objectives = autofree(Steps.new())
	world.objectives.chain = [{"id": key, "trail": "haul", "part": "drive" if key.begins_with("ochre_haul") else "load", "key": key}]
	world.objectives.step = 0


func _drive(seconds: float, follow: bool = true) -> void:
	for i: int in int(seconds * 10.0):
		if follow:
			lumi.global_position = haul.truck.global_position + haul.truck.global_basis.x * 12.0
		haul._roll(0.1)


func test_an_old_save_without_these_roads_has_the_load_brought() -> void:
	assert_true(haul._path.is_empty(), "this small globe has no such roads")
	for key: String in OchreLastHaul.DRIVES:
		assert_eq(int(GameState.stats[key]), OchreLastHaul.TENTHS)
	assert_eq(int(GameState.stats["ochre_load_green"]), OchreLastHaul.PIECES)
	assert_false(GameState.stats.has("ochre_garden"), "the garden is still planted by hand")


## The card shows a full step for about two seconds before it goes on, and asks where it is.
func test_an_old_save_without_these_roads_has_no_marker_for_them() -> void:
	for key: String in ["ochre_load_glass", "ochre_haul_1", "ochre_load_green", "ochre_haul_4"]:
		_ask(key)
		assert_eq(haul._mark(world.objectives.chain[0]), [null, false], key)


func test_he_stops_before_a_stone_until_it_is_rolled_aside() -> void:
	_road()
	_drive(20.0)
	assert_almost_eq(float(haul._state["at"]), 60.0 - OchreLastHaul.STOP_SHORT, 0.3)
	haul._tend_snags(world.interactables)
	haul._clear_snag(0)
	_drive(30.0)
	assert_almost_eq(float(haul._state["at"]), 150.0, 0.3, "and halts at the end of the drive")
	assert_eq(int(GameState.stats["ochre_haul_1"]), OchreLastHaul.TENTHS)


## A bale lay beside the stone on a played save: E took it up and put it down, and never the stone.
func test_his_stone_keeps_e_with_a_bale_beside_it() -> void:
	_road()
	_drive(20.0)
	haul._tend_snags(world.interactables)
	var stone: Vector3 = (haul._snag_nodes[0] as Node3D).global_position
	assert_true(world.interactables.at_build(stone, stone.normalized()), "Patch asks this before a bale")
	haul._clear_snag(0)
	assert_false(world.interactables.at_build(stone, stone.normalized()), "rolled aside, bales can be handled there")


func test_he_waits_for_lumi_when_she_is_far_away() -> void:
	_road()
	lumi.global_position = haul.truck.global_position * 1.5
	_drive(5.0, false)
	assert_eq(float(haul._state["at"]), 0.0)


func test_a_fallen_crate_holds_him_until_it_is_back() -> void:
	_road()
	haul._snags = [{"m": 40.0, "kind": "crate"}]
	_drive(15.0)
	var at: float = haul._state["at"]
	assert_between(at, 40.0, 60.0, "he brakes when it falls")
	assert_gte(float(haul._state["off"]), 0.0)
	assert_eq(int(GameState.flags[OchreLastHaul.STATE]["done"].size()), 1, "saved")
	haul._tend_fallen(world.interactables)
	assert_true(haul.trail_press(world.objectives.chain[0]), "the marker stands on the crate")
	haul._put_back()
	await wait_seconds(1.2)
	_drive(15.0)
	assert_gt(float(haul._state["at"]), at + 50.0)


func test_what_was_loaded_is_still_loaded_after_a_restart() -> void:
	_road()
	haul._state["load_glass"] = "110100"
	haul._save()
	var again := OchreLastHaul.new()
	line.add_child(again)
	again.setup(line)
	assert_eq(again._state["load_glass"], "110100")
	assert_eq(again._state["garden"], "000000")


## What a save really gives back: every number of the file is a float.
func _continue() -> OchreLastHaul:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	var again := OchreLastHaul.new()
	line.add_child(again)
	again.setup(line)
	return again


func test_a_stone_rolled_aside_ahead_of_him_stays_aside_after_a_restart() -> void:
	_road()
	lumi.global_position = haul.truck.global_position
	haul._tend_snags(world.interactables)
	haul._clear_snag(0)
	var again := _continue()
	again._snags = haul._snags
	assert_eq(again._next_snag(), -1)


func test_a_game_closed_while_the_last_piece_flies_counts_it() -> void:
	_road()
	GameState.stats["ochre_load_glass"] = 5
	haul._state["load_glass"] = "111111"
	haul._save()
	var again := _continue()
	GameState.stats["ochre_load_glass"] = 5.0  # this small globe has no roads, so setup counted it as brought
	again._recount()
	assert_eq(int(GameState.stats["ochre_load_glass"]), OchreLastHaul.PIECES, "nothing is left to load, so the step must be done")


## The pause menu, opened right after the last plant: the scene played behind it, and the HUD never came back.
func test_the_last_scene_waits_while_a_screen_is_open() -> void:
	world.orbit = autofree(Screens.new())
	var at_stop := AtStop.new()
	line.add_child(at_stop)
	at_stop.setup(line)
	at_stop.set_process(false)
	at_stop._state["garden"] = "111110"
	at_stop._tend_garden(world.interactables, true)
	(world.orbit as Screens).open = true
	at_stop._plant(5)
	for i: int in 40:
		at_stop._process(0.1)
	assert_eq(at_stop.films, 0, "not under the open screen")
	(world.orbit as Screens).open = false
	for i: int in 40:
		at_stop._process(0.1)
	assert_eq(at_stop.films, 1, "once, when it is closed")


## Closed in the last scene and continued: the world runs behind the loading screen for some seconds.
func test_the_last_scene_waits_for_the_loading_screen() -> void:
	var at_stop := AtStop.new()
	line.add_child(at_stop)
	at_stop.setup(line)
	at_stop.set_process(false)
	at_stop._state["garden"] = "111110"
	at_stop._tend_garden(world.interactables, true)
	at_stop._plant(5)
	var prior: bool = Loader.active
	Loader.active = true
	for i: int in 40:
		at_stop._process(0.1)
	Loader.active = prior
	assert_eq(at_stop.films, 0, "not behind it")
	for i: int in 40:
		at_stop._process(0.1)
	assert_eq(at_stop.films, 1, "once, when it is gone")


## Without his controls he only brakes: from the boost he slid through the picture and on.
func test_lumi_stands_still_in_the_last_scene() -> void:
	world.patch = Walker.new()
	world.add_child(world.patch)
	world.patch.sphere_motor.hv = Vector3(18.4, 0.0, 0.0)
	haul._farewell()
	assert_eq(world.patch.sphere_motor.hv, Vector3.ZERO)
	haul.free()  # and the film with it


## Juno's robots page does not stop the game, so any_screen_open() leaves it out: the scene began under his tabs.
func test_the_last_scene_waits_while_the_robots_page_is_open() -> void:
	world.orbit = autofree(Screens.new())
	var juno := Juno.new()
	juno.name = "JunoHub"
	world.add_child(juno)
	var at_stop := AtStop.new()
	line.add_child(at_stop)
	at_stop.setup(line)
	at_stop.set_process(false)
	at_stop._state["garden"] = "111110"
	at_stop._tend_garden(world.interactables, true)
	at_stop._plant(5)
	juno.is_open = true
	juno.page = "robots"
	for i: int in 40:
		at_stop._process(0.1)
	assert_eq(at_stop.films, 0, "not under his tabs")
	juno.is_open = false
	for i: int in 40:
		at_stop._process(0.1)
	assert_eq(at_stop.films, 1, "once, when he is put away")


func test_the_middle_of_the_garden_stays_free_for_the_lizard() -> void:
	var front: Vector3 = Basis(Vector3.UP, OchreLastHaul.OH7_YAW) * Vector3.RIGHT
	for i: int in OchreLastHaul.PIECES:
		var off: Vector3 = OchreLastHaul.bed_at(i) - OchreLastHaul.OH7
		assert_gt(absf(off.cross(front).y), 3.0, "bed %d" % i)
		assert_gt(off.dot(front), 13.5, "clear of his bumper")
		assert_gt(OchreLastHaul.bed_at(i).distance_to(SitePrefab.default_pad(12.0)), 6.5, "clear of the rocket")
