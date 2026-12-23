extends GutTest
## The surprises along Sam's lamp roads (planet/planets/ochre/fun/ochre_fun_roads.gd) on a small globe
## with three bases: where they may stand, that each is built, used once and kept in the save, and that
## ground without these roads (old saves) has none. The real roads: --ochre-fun=roads.

const Roads := preload("res://planet/planets/ochre/fun/ochre_fun_roads.gd")
const Plan := preload("res://planet/planets/ochre/fun/ochre_fun_roads_plan.gd")
const Thing := preload("res://planet/planets/ochre/fun/ochre_fun_roads_thing.gd")
const Big := preload("res://planet/planets/ochre/fun/ochre_fun_roads_big.gd")

var world: Node3D
var land: OchreHinter
var part: Roads
var lumi: Node3D
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	world = Node3D.new()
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
	part = _part()


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _part() -> Roads:
	var moments := OchreMoments.new()
	moments.set_process(false)
	moments.land = land
	moments.world = world
	world.add_child(moments)
	var fun := OchreFun.new()
	fun.set_process(false)
	fun.land = land
	fun.world = world
	fun.moments = moments
	world.add_child(fun)
	var out: Roads = Roads.new()
	out.id = "roads"
	out.fun = fun
	out.all = moments
	world.add_child(out)
	return out


## A thing of this kind on the small globe's first road.
func _put(kind: String, i: int, last: bool, lamp: int = 5) -> Thing:
	var ends: Vector2i = land.road_ends[0]
	part._place(0, [ends, ends.x, kind, [lamp], {}], kind, lamp, i, last)
	assert_eq(part.spots.size(), 1, "%s finds a place" % kind)
	return part.show_spot(part.spots[part.spots.size() - 1])


func test_other_ground_has_none_of_them() -> void:
	part.plan()
	assert_eq(part.spots.size(), 0, "none of Ochre's own roads is on this globe")
	part.tick(0.3, Vector3.UP * land.terrain.R, true)
	assert_eq(part.get_child_count(), 0)


func test_the_rows_are_spread_over_the_roads() -> void:
	var kinds: Dictionary = {}
	var steps: Array = PlanetFiles.read("ochre", "route.json")["objectives"]
	for road: Array in Plan.ROADS:
		var key: String = OchreLampLine.road_key(road[0])
		var count: int = 0
		for def: Dictionary in steps:
			if def.get("key") == key:
				count = maxi(count, int(def["target"]))
				assert_true(int(def["from"]) == int(road[1]), "%s is walked the way the card says" % key)
		var at: Array = (road[3] as Array) + (road[4] as Dictionary).values()
		at.sort()
		assert_lte(int(at[0]), 5, "something early on")
		assert_between(int(at[at.size() - 1]), count - 3, count, "%s ends with its payoff" % key)
		for k: int in range(1, at.size()):
			assert_between(int(at[k]) - int(at[k - 1]), 3, 8, "%s: lamp %d to %d" % [key, at[k - 1], at[k]])
		for kind: String in [road[2]] + (road[4] as Dictionary).keys():
			assert_false(kinds.has(kind), "%s only on one road" % kind)
			kinds[kind] = true
			assert_true(Plan.SIZE.has(kind))
	assert_eq(kinds.size(), 14)


func test_the_signs_count_the_lamps_right() -> void:
	var words := Plan.new()
	var left := RegEx.create_from_string("\\d+")
	for k: int in 8:
		var m: RegExMatch = left.search(words.sign_text(k)[0])
		if m != null:
			assert_eq(int(m.get_string()), 28 - int(Plan.ROADS[0][3][k]), "Sam is right on sign %d" % k)


func test_all_of_them_stand_clear_of_the_road_and_the_lamp() -> void:
	for kind: String in Plan.SIZE:
		part.spots.clear()
		var t: Thing = _put(kind, 0, false)
		assert_gt(t.get_child_count(), 0, "%s is built" % kind)
		var gap: float = INF
		for p: Vector3 in land.roads[0]:
			gap = minf(gap, p.angle_to(part.spots[0]["dir"]) * land.terrain.R)
		assert_gt(gap - (Plan.SIZE[kind][0] as Vector2)[(Plan.SIZE[kind][0] as Vector2).min_axis_index()] * 0.5, OchreHinter.ROAD_W * 0.5)
		assert_true(land.keep_out.blocks(part.spots[0]["dir"]), "no trash under %s" % kind)
		t.near(0.3, Vector3(0, 0, 5.0))
		t.close()


func test_the_whole_row_can_be_built() -> void:
	for road: Array in Plan.ROADS:
		var n: int = (road[3] as Array).size()
		for k: int in n:
			part.spots.clear()
			_put(str(road[2]), k, k == n - 1).close()


func test_a_payoff_is_kept_and_paid_once() -> void:
	var t: Thing = _put("sign", 7, true)
	assert_true(t.has_use())
	t.call("_on_use")
	assert_eq(t.got(), 1)
	assert_false(t.has_use())
	assert_eq(part.state()["gifts"], ["sign7"])
	t.close()
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var again: Thing = part.show_spot(part.spots[0])
	assert_eq(again.got(), 1, "3.0 from the save is read as a whole number")
	assert_false(again.has_use(), "signed for good")
	again.gift(30.0)
	assert_eq((part.state()["gifts"] as Array).size(), 1)


func test_found_is_counted_once() -> void:
	part.found("hat2")
	part.found("hat2")
	assert_eq(int(GameState.stats["ochre_f_roads"]), 1)


func test_they_come_and_go_with_lumi() -> void:
	_put("tap", 0, false).close()
	part.spots[0]["node"] = null
	var at: Vector3 = (part.spots[0]["xf"] as Transform3D).origin
	part.tick(0.3, at, true)
	assert_not_null(part.spots[0]["node"])
	part.tick(0.3, -at, true)
	assert_null(part.spots[0]["node"])


func test_the_game_on_the_table_is_sound() -> void:
	var men: Array = Big.Game.START
	for n: int in Big.Game.MOVES.size() + 1:
		var where: Array = Big.Game.board(n)
		var taken: Dictionary = {}
		for k: int in men.size():
			var at: Vector2i = where[k]
			if at.x < 0:
				continue
			assert_eq((at.x + at.y) % 2, 1, "move %d: piece %d is on a dark square" % [n, k])
			assert_false(taken.has(at), "move %d: one piece a square" % n)
			taken[at] = true
	assert_eq(Big.Game.board(Big.Game.MOVES.size() + 1), Big.Game.board(0), "then they start again")


func test_the_game_moves_only_when_nobody_looks() -> void:
	var t: Thing = _put("game", 0, false)
	for k: int in 5:
		t.near(1.0, Vector3(0, 0, 40.0))
	assert_eq(t.got(), 0, "not before Lumi has seen the board")
	t.near(0.3, Vector3(0, 0, 4.0))
	for k2: int in 4:
		t.near(1.0, Vector3(0, 0, 20.0))
	assert_eq(t.got(), 1, "one move")
	t.call("_help")
	for k3: int in 30:
		t.near(1.0, Vector3(0, 0, 20.0))
	assert_eq(t.got(), 1, "his help is taken back, that is their move")
	assert_true(part.state()["helped"])
