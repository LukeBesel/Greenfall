extends GutTest
## The surprises along Sam's lamp roads (planet/planets/ochre/fun/ochre_fun_roads.gd) on a small globe
## with three bases: where they may stand, that each is built, used once and kept in the save, and that
## ground without these roads (old saves) has none. The real roads: --ochre-fun=roads.

const Roads := preload("res://planet/planets/ochre/fun/ochre_fun_roads.gd")
const Plan := preload("res://planet/planets/ochre/fun/ochre_fun_roads_plan.gd")
const Thing := preload("res://planet/planets/ochre/fun/ochre_fun_roads_thing.gd")
const Big := preload("res://planet/planets/ochre/fun/ochre_fun_roads_big.gd")
const Lifts := preload("res://tests/test_road_lifts.gd")


## Another small surprise of the game.
class Other extends Node:
	var going: bool = false
	func _init() -> void:
		add_to_group(Surprises.GROUP)
	func surprise_on() -> bool:
		return going


## Races without a course: only whether one is on.
class NoCourses extends Races:
	func _ready() -> void:
		pass


var world: Node3D
var land: OchreHinter
var part: Roads
var lumi: Node3D
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, Loader.active]
	Loader.active = false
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
	Loader.active = _old[2]


func _part() -> Roads:
	var moments := OchreMoments.new()
	moments.set_process(false)
	moments.land = land
	moments.world = world
	world.add_child(moments)
	var fun := OchreFun.new()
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


## The ground as if nobody had taken any of it.
func _fresh_ground() -> void:
	land.keep_out = YardKeepOut.new()
	land.keep_out.radius = land.terrain.R


## A thing of this kind on the small globe's first road.
func _put(kind: String, i: int, last: bool, lamp: int = 5) -> Thing:
	_fresh_ground()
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


func test_a_payoff_is_kept_once() -> void:
	var t: Thing = _put("sign", 7, true)
	assert_true(t.has_use())
	t.call("_on_use")
	assert_eq(t.got(), 1)
	assert_false(t.has_use())
	t.close()
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var again: Thing = part.show_spot(part.spots[0])
	assert_eq(again.got(), 1, "3.0 from the save is read as a whole number")
	assert_false(again.has_use(), "signed for good")


func test_nothing_pays() -> void:
	var before: String = JSON.stringify(GameState.currencies) + str(GameState.parts)
	for road: Array in Plan.ROADS:
		var n: int = (road[3] as Array).size()
		for k: int in n:
			_use_all(str(road[2]), k, k == n - 1)
		for kind: String in road[4]:
			_use_all(kind, 0, false)
	assert_eq(JSON.stringify(GameState.currencies) + str(GameState.parts), before)


func _use_all(kind: String, i: int, last: bool) -> void:
	part.spots.clear()
	part.cut()
	part.fun.end_turn("roads", 0.0)
	var t: Thing = _put(kind, i, last)
	t.near(0.3, Vector3(0, 0, 5.0))
	# The last blank board has a sheet to pull off and nothing to paint.
	for what: String in (["_pull"] if kind == "blank" and last else ["_on_use", "_pull", "_five", "_help"]):
		if t.has_use() and t.has_method(what):
			if kind == "hat":
				t.call(what, t.find_children("*", "MeshInstance3D", true, false)[0])
			else:
				t.call(what)
	t.close()


func test_one_begins_at_a_time() -> void:
	var glove: Thing = _put("glove", 1, false)
	part.spots.clear()
	var rain: Thing = _put("rain", 1, false, 9)
	glove.near(0.3, Vector3(0, 0, 8.0))
	assert_true(glove.get("_on"))
	assert_eq(part.fun.holder, "roads")
	assert_eq(Surprises.on(world), "surprise", "the others wait for it")
	rain.near(0.3, Vector3(0, 0, 8.0))
	assert_false(rain.get("_open"), "the umbrella waits for the glove")
	part._tend_talk(1.0)
	assert_eq(part.fun.holder, "", "and it is soon over")
	rain.near(0.3, Vector3(0, 0, 8.0))
	assert_true(rain.get("_open"))


func test_it_waits_for_the_others_but_a_key_press_works() -> void:
	var other := Other.new()
	world.add_child(other)
	other.going = true
	var glove: Thing = _put("glove", 1, false)
	glove.near(0.3, Vector3(0, 0, 8.0))
	assert_false(glove.get("_on"))
	assert_eq(part.fun.holder, "")
	part.spots.clear()
	var tap: Thing = _put("tap", 1, false, 9)
	tap.call("_on_use")
	assert_eq(tap.got(), 1, "what the player asks for happens")
	assert_eq(part.fun.holder, "", "without taking the turn")
	other.going = false
	glove.near(0.3, Vector3(0, 0, 8.0))
	assert_true(glove.get("_on"))


func test_a_race_takes_the_turn_away() -> void:
	var races := NoCourses.new()
	races.name = "Races"
	world.add_child(races)
	races.set_process(false)
	var glove: Thing = _put("glove", 6, true)
	glove.near(0.3, Vector3(0, 0, 8.0))
	assert_eq(part.fun.holder, "roads")
	part.fun.parts["roads"] = part
	races.run = {"id": "x"}
	part.fun.yield_to_race()
	assert_eq(part.fun.holder, "")
	glove.set("_on", false)
	glove.near(0.3, Vector3(0, 0, 8.0))
	assert_false(glove.get("_on"), "nothing begins during a race")
	races.run = {}


func test_nothing_runs_when_lumi_is_far() -> void:
	var hat: Thing = _put("hat", 0, false)
	var at: Vector3 = (part.spots[0]["xf"] as Transform3D).origin
	part.tick(0.3, at, true)
	assert_true(hat.is_processing(), "it looks at him")
	part.tick(0.3, (at + (part.spots[0]["xf"] as Transform3D).basis.x * 100.0).normalized() * at.length(), true)
	assert_not_null(part.spots[0]["node"], "it is still in sight")
	assert_false(hat.is_processing())
	assert_false(part.is_processing() or part.fun.is_processing())


func test_it_keeps_clear_of_what_wants_a_lift() -> void:
	_put("sign", 0, false).close()
	var xf: Transform3D = part.spots[0]["xf"]
	var size: Vector2 = Plan.SIZE["sign"][0]
	part.spots.clear()
	assert_false(part._free(xf, size), "the ground is taken")
	_fresh_ground()
	assert_true(part._free(xf, size))
	var at: Vector3 = (xf * Vector3(0.5, 0, 0)).normalized()
	GameState.flags["road_lifts"] = {"boat": {"s": 0, "met": false, "at": [at.x, at.y, at.z]}, "vane": {"s": 0, "met": false}}
	assert_false(part._free(xf, size), "the boat stands there")
	at = (xf * Vector3(6.0, 0, 0)).normalized()
	GameState.flags["road_lifts"]["boat"]["at"] = [at.x, at.y, at.z]
	assert_true(part._free(xf, size))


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


# --- The real Ochre ------------------------------------------------------------------------------------

## Its ground, bases and roads as OrbitPlanet makes them for a new game (as in tests/test_ochre_signs.gd).
func _real_ochre() -> OchreHinter:
	var spec: Dictionary = GlobeSpec.of("ochre")
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.spec = spec
	globe.planet_id = "ochre"
	globe.seed_value = int(spec["seed"])
	globe.mix = PlanetCfg.block("ochre", "mix")
	globe.grid = SphereGrid.for_freq(int(spec["frequency"]), GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(globe.seed_value, maxi(SphereGrid.level_of_freq(int(spec["frequency"])), 0), GlobeSpec.HEX_M, GeoSphere.from_grid(globe.grid))
	globe.planet.mix = globe.mix
	globe.planet.generate()
	var heights: PackedFloat32Array = globe.planet.elevation.duplicate()
	heights.sort()
	globe.terrain = SphereTerrain.new(globe.grid, globe.seed_value)
	globe.terrain.set_cell_elevation(globe.planet.elevation, 14.0, heights[int(heights.size() * float(globe.mix.get("water_fraction", 0.25)))])
	globe.cells = SphereCells.new(globe.planet.cell_count())
	globe.cells.junk = globe.planet.junk.duplicate()
	globe.cells.state = globe.planet.state.duplicate()
	globe.cells.biome = globe.planet.biome.duplicate()
	globe._place_hubs(int(spec["hub_count"]), true)
	var hubs: Array[Vector3] = []
	for c: int in globe.hubs:
		hubs.append(globe.grid.centers[c])
	var real := OchreHinter.new()
	world.add_child(real)
	real.setup(globe.grid, globe.terrain, globe.cells, hubs, globe.seed_value, null)
	real._finish_plan()
	real.set_process(false)
	real.focus = lumi
	return real


## The same ground without trash.
func _clean_field(real: OchreHinter) -> SphereField:
	var cells := SphereCells.new(real.grid.cell_count())
	cells.junk.fill(0.0)
	for c: int in real.grid.cell_count():
		cells.state[c] = 5 if real.cells.state[c] == 5 else 1
	var field := SphereField.new(real.grid, real.terrain, cells)
	field.keep_out = real.keep_out.blocks
	return field


## Where the toy boat waits in a new game: [its place, whether a road runs over its hex].
func _boat(real: OchreHinter, field: SphereField) -> Array:
	GameState.flags.erase("road_lifts")
	var s: Lifts.Stage = Lifts.Stage.new()
	s.field = field
	s.dirs = real.hub_dirs
	s.land = real
	s.setup("ochre", real.terrain)
	s.built[0] = Transform3D(SphereGrid.frame(real.hub_dirs[0]), real.terrain.ground(real.hub_dirs[0]))
	world.add_child(s)
	lumi.global_position = real.terrain.ground(real.hub_dirs[0])
	for k: int in 60:
		s._look(lumi)
	var at: Vector3 = s._kept_dir("boat")
	s.free()
	GameState.flags.erase("road_lifts")
	return [at, at != Vector3.ZERO and real.is_track_cell(real.grid.cell_at(at))]


## All 69, clear of the signs, the side moments and the things that want a lift, and a drive along all eight roads:
## never two at once.
func test_the_real_roads() -> void:
	land.free()
	land = _real_ochre()
	part.all.land = land
	part.fun.land = land
	var signs := OchreSigns.new()
	signs.setup(land, world)
	world.add_child(signs)
	signs.set_process(false)
	signs.plan()
	assert_eq(signs.places.size(), 6)
	var field: SphereField = _clean_field(land)
	var before: Array = _boat(land, field)
	lumi.global_position = land.terrain.ground(land.hub_dirs[0])
	var t0: int = Time.get_ticks_usec()
	part.plan()
	gut.p("%d places chosen in %.1f ms" % [part.spots.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	var names: Array = part.spots.map(func(s: Dictionary) -> String: return "%s%d" % [s["kind"], s["i"]])
	for road: Array in Plan.ROADS:
		assert_gte(part._road(road[0]), 0, "Ochre has the road %s" % road[0])
		for k: int in (road[3] as Array).size():
			assert_has(names, "%s%d" % [road[2], k])
		for kind: String in road[4]:
			assert_has(names, kind + "0")
	assert_eq(names.size(), 69)
	for spot: Dictionary in part.spots:
		for sign_: Transform3D in signs.places:
			assert_gt((spot["xf"] as Transform3D).origin.distance_to(sign_.origin), 3.0, "%s%d" % [spot["kind"], spot["i"]])
	var after: Array = _boat(land, field)
	gut.p("the boat: a road over its hex %s before ours stood there, %s after" % [before[1], after[1]])
	assert_ne(after[0], Vector3.ZERO, "the boat still finds a place")
	assert_eq(after[1], before[1], "as good a one as without ours")
	await _drive_all()


func _drive_all() -> void:
	var other := Other.new()
	world.add_child(other)
	var built: Dictionary = {}
	var turns: int = 0
	var waited: int = 0
	var slowest: float = 0.0
	var step: int = 0
	for road: Array in Plan.ROADS:
		for p: Vector3 in part._walk(part._road(road[0]), road):
			step += 1
			lumi.global_position = land.mesh_ground(p) + p * 0.5
			if other.going:
				other.going = step % 120 < 20
			elif step % 120 == 0 and Surprises.on(world) == "":
				other.going = true
				waited += 1
			var had: bool = part.fun.holder != ""
			var t0: int = Time.get_ticks_usec()
			part.tick(0.4, lumi.global_position, true)
			slowest = maxf(slowest, (Time.get_ticks_usec() - t0) / 1000.0)
			if other.going and part.fun.holder != "":
				fail_test("two at once at step %d" % step)
				return
			if part.fun.holder != "" and not had:
				turns += 1
			for spot: Dictionary in part.spots:
				if spot["node"] != null:
					built["%s%d" % [spot["kind"], spot["i"]]] = true
			if step % 8 == 0:
				await get_tree().process_frame
	gut.p("%d steps, %d turns, %d other surprises, the slowest look %.1f ms" % [step, turns, waited, slowest])
	assert_eq(built.size(), 69, "each of them was put up as he came by")
	assert_gt(turns, 15)
	assert_gt(waited, 5)
