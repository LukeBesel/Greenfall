extends GutTest
## Sam's lamp line (planet/planets/ochre/ochre_lamp_line.gd) on a small globe of its own with three
## bases: where the lamps stand, how they wake, what is saved and what the card is told. The real
## roads and the switch's film are run by tools/ochre_switch_preview.gd.

## Lumi as far as a film asks for him.
class Walker extends Node3D:
	var sphere_motor := SphereMotor.new()


class World extends Node3D:
	var patch: Walker


## The switch on the step that asks for it.
class Switch extends OchreLampSwitch:
	func open() -> bool:
		return true


var world: World
var land: OchreHinter
var line: OchreLampLine
var lumi: Node3D
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	world = World.new()
	add_child_autofree(world)
	lumi = Node3D.new()
	world.add_child(lumi)
	var grid := SphereGrid.for_freq(40, 20.0)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var step: float = 620.0 / terrain.R
	var hubs: Array[Vector3] = [Vector3.UP, Vector3(sin(step), cos(step), 0), Vector3(0, cos(step), sin(step))]
	land = OchreHinter.new()
	world.add_child(land)
	land.setup(grid, terrain, cells, hubs, 4471, null)
	land._finish_plan()
	land.set_process(false)
	land.focus = lumi
	line = _line()


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _line() -> OchreLampLine:
	var out := OchreLampLine.new()
	out.land = land
	world.add_child(out)
	out.set_process(false)
	for i: int in 200:
		if out.ready_:
			break
		out._build(12)
	return out


func _by(k: int) -> Vector3:
	return line._xf[k].origin


func test_a_lamp_stands_every_forty_metres_beside_the_road() -> void:
	assert_true(line.ready_)
	assert_gte(line.roads.size(), 2)
	assert_eq(land.road_ends.size(), land.roads.size(), "every road knows its two bases")
	for k: int in range(1, line._dir.size()):
		if line._road[k] == line._road[k - 1]:
			assert_almost_eq(_by(k).distance_to(_by(k - 1)), 40.0, 6.0)
	for k: int in line._dir.size():
		var gap: float = INF
		for p: Vector3 in land.roads[line._road[k]]:
			gap = minf(gap, p.angle_to(line._dir[k]) * land.terrain.R)
		assert_between(gap, OchreHinter.ROAD_W * 0.5 + 0.5, OchreHinter.ROAD_W * 0.5 + 2.5)


func test_the_lamps_stay_dark_until_the_story_comes_to_them() -> void:
	assert_false(line.open())
	GameState.flags["ochre_line_open"] = true
	assert_true(line.open())


func test_a_lamp_wakes_as_lumi_passes_and_stays_awake_in_the_save() -> void:
	var road: Dictionary = line.roads[0]
	var def := {"trail": "road", "key": road["key"], "from": 0}
	lumi.global_position = _by(0)
	assert_eq(line.next_lamp(def), 0)
	line._wake_near(lumi.global_position)
	assert_eq(int(GameState.stats[road["key"]]), 1)
	assert_eq(int(GameState.stats[OchreLampLine.TOTAL]), 1)
	assert_eq(line.next_lamp(def), 1, "on to the next one")
	assert_eq(line.trail_target(def), _by(1))
	line._wake_near(_by(0))
	assert_eq(int(GameState.stats[road["key"]]), 1, "counted once")
	var again: OchreLampLine = _line()
	assert_eq(again._lit[0], 1, "kept in the save")
	assert_eq(again._lit.count(1), 1)
	assert_eq(int(GameState.stats[road["key"]]), 1)


func test_a_buried_lamp_waits_for_its_hex() -> void:
	var k: int = 4
	var def := {"trail": "road", "key": line.roads[0]["key"], "from": 0}
	for i: int in k:
		line._wake_near(_by(i))
	lumi.global_position = _by(k)
	land.cells.state[line._hex[k]] = 0
	land.cells.junk[line._hex[k]] = 1.0
	assert_true(land.cells.is_dirty(line._hex[k]))
	line._wake_near(_by(k))
	assert_eq(line.next_lamp(def), k)
	assert_eq(line.trail_hex(def), line._hex[k], "the hex to clean")
	land.cells.junk[line._hex[k]] = 0.0
	land.cells.state[line._hex[k]] = 1
	assert_eq(line.trail_hex(def), -1)
	line._wake_near(_by(k))
	assert_eq(line.next_lamp(def), k + 1)


func test_the_light_runs_out_from_the_depot() -> void:
	assert_eq(line.base_wave(0), 0.0)
	for site: int in [1, 2]:
		assert_between(line.base_wave(site), 200.0, 2500.0)
	var first: int = line.roads[0]["from"]
	assert_lt(line._wave[first], line._wave[first + int(line.roads[0]["n"]) - 1], "the first road leaves the depot")


## Without his controls he only brakes: from the boost he slid on, away from the tower, behind the film.
func test_lumi_stands_still_when_the_switch_is_thrown() -> void:
	world.patch = Walker.new()
	world.add_child(world.patch)
	world.patch.sphere_motor.hv = Vector3(18.4, 0.0, 0.0)
	var switch_ := Switch.new()
	switch_.line = line
	line.add_child(switch_)
	switch_.set_process(false)
	switch_.throw_switch()
	assert_true(StoryScene.busy(world), "the film is on")
	assert_eq(world.patch.sphere_motor.hv, Vector3.ZERO)
	switch_.free()  # and the film with it


func test_a_half_lit_road_goes_on_from_its_dark_end() -> void:
	var road: Dictionary = line.roads[0]
	var ends: Vector2i = road["ends"]
	var def := {"trail": "road", "key": road["key"], "from": ends.x}
	assert_eq(line._start_base(def, ends.x), ends.x, "a dark road starts where the card says")
	for i: int in int(road["n"]) - 1:
		line._lit[int(road["from"]) + i] = 1
	assert_eq(line._start_base(def, ends.x), ends.y)


func test_the_card_goes_on_where_an_old_save_has_no_such_road() -> void:
	assert_eq(line._road_of({"key": "ochre_road_4_7"}), -1, "this small globe has no such road")
	assert_eq(int(GameState.stats["ochre_road_4_7"]), 60, "its step counts as done")
	assert_eq(int(GameState.stats["ochre_road_0_5"]), 65, "a road asked for in halves too")


func test_a_short_road_meets_the_card_when_all_of_it_is_lit() -> void:
	var road: Dictionary = line.roads[0]
	road["key"] = "ochre_road_0_5"
	road["n"] = mini(int(road["n"]), 9)
	GameState.stats.erase("ochre_road_0_5")
	for i: int in int(road["n"]) - 1:
		line._wake(int(road["from"]) + i)
	assert_eq(int(GameState.stats["ochre_road_0_5"]), int(road["n"]) - 1)
	line._wake(int(road["from"]) + int(road["n"]) - 1)
	assert_eq(int(GameState.stats["ochre_road_0_5"]), 65)
