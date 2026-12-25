extends GutTest
## The ball run at Furnace Row (planet/planets/anvil/ball_run.gd): its rules, one trip of the ball, the
## ground it takes, and the whole thing played with E from the lost ball to the tune, with saves between.

const BallRun := preload("res://planet/planets/anvil/ball_run.gd")
const Track := preload("res://planet/planets/anvil/ball_run_track.gd")
const Ride := preload("res://planet/planets/anvil/ball_run_ride.gd")
const FRAME: float = 1.0 / 30.0


class World extends Node3D:
	var interactables: Interactables
	var patch: Node3D
	var field: SphereField


var world: World
var run: BallRun
var _old: Array
var _grid: SphereGrid
var _terrain: SphereTerrain
var _pad: Transform3D


func before_all() -> void:
	_grid = SphereGrid.for_freq(64, 10.0)
	_terrain = SphereTerrain.new(_grid)
	_pad = _terrain.reserve_site(100, OrbitPlanet.HUB_SITE_M, OrbitPlanet.SITE_BLEND_M)["transform"]


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, GameState.currencies, JunkCube.planet_radius, GameState.orbit]
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = GameState.currencies.duplicate()
	JunkCube.planet_radius = _terrain.R
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	world.patch = Node3D.new()
	world.add_child(world.patch)
	world.field = SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()))
	run = null


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	GameState.currencies = _old[2]
	JunkCube.planet_radius = _old[3]
	GameState.orbit = _old[4]


# --- Tools -------------------------------------------------------------------------------------------

func _ground() -> Transform3D:
	return BallRun.pick_ground(_pad, _terrain, _grid, world.field.cells, PackedVector3Array())["xf"]


## The run as the save has it, with Lumi in front of it.
func _open() -> void:
	run = BallRun.new()
	run.ctx = {"terrain": _terrain, "grid": _grid, "cells": world.field.cells}
	run.set_process(false)
	world.add_child(run)


func _first_time() -> void:
	_open()
	run.keep_place(_ground())
	var hexes: Array[int] = BallRun.hexes_for_ball(world.field, _all_cells(), run.place().origin, PackedVector3Array())
	var at: Vector3 = _terrain.ground(_grid.centers[hexes[0]])
	run._state["spot"] = [at.x, at.y, at.z, hexes[0]]
	run._keep()
	_come()


func _all_cells() -> PackedInt32Array:
	return _grid.cells_within(_pad.origin.normalized(), 160.0)


func _come() -> void:
	world.patch.global_position = run.place() * Vector3(0.0, 0.0, 12.0)
	run._look()
	_frames(14)


func _frames(n: int) -> void:
	for i: int in n:
		run._process(FRAME)


## Away through a save file: every number comes back as a float.
func _reload() -> void:
	world.remove_child(run)
	run.free()
	assert_eq(world.interactables.count(), 0, "nothing of it takes E any more")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	_open()
	_come()


func _stand(at: Vector3) -> void:
	world.patch.global_position = at


func _stand_at(p: Vector2) -> void:
	_stand(run.place() * Vector3(p.x, run.ground_y(p.x, p.y), p.y))


func _words() -> String:
	return world.interactables.prompt(world.patch.global_position)


func _press() -> void:
	assert_true(_words().begins_with("E   "), "E does something here: %s" % _words())
	world.interactables.try_use(world.patch.global_position)


func _clean_spot() -> void:
	world.field.hex_clean[int((run._state["spot"] as Array)[3])] = 1


## From the lost ball to the ball under the magnet.
func _bring_the_ball() -> void:
	_clean_spot()
	_stand(run.spot_at())
	_press()
	_stand_at(Track.PAD)
	_press()


## E at every post until its chute points the right way.
func _set_right() -> int:
	var presses: int = 0
	var right: Array[int] = Track.solution()
	for n: int in Track.POSTS:
		_stand_at(Track.foot(n))
		while int((run._state["turns"] as Array)[n]) != right[n]:
			_press()
			presses += 1
			_frames(25)
	return presses


## E under the magnet, and Lumi watches until the ball is back.
func _send() -> PackedInt32Array:
	_stand_at(Track.PAD)
	_press()
	_stand_at(Vector2(0.0, 13.0))
	for i: int in 3000:
		_frames(1)
		if run.ride.at == Ride.REST:
			break
	assert_eq(run.ride.at, Ride.REST, "the ball came home")
	return run.ride.rung.duplicate()


func _money() -> Array[float]:
	return [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]


# --- The rules -----------------------------------------------------------------------------------------

func test_one_setting_rings_all_eight() -> void:
	var full: Array = range(Track.POSTS) + [Track.BOWL]
	assert_eq(Array(Track.route(Track.solution())), full)
	var good: int = 0
	var turns: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	for code: int in 1 << (2 * Track.POSTS):
		for n: int in Track.POSTS:
			turns[n] = (code >> (2 * n)) & 3
		if Track.route(turns).size() == Track.POSTS + 1:
			good += 1
	assert_eq(good, 1, "only one")


func test_as_it_is_found_it_plays_a_little_and_needs_work() -> void:
	var first: PackedInt32Array = Track.route(Track.START)
	assert_between(first.size(), 2, 4, "the first trip rings something")
	assert_false(first.has(Track.BOWL))
	var right: Array[int] = Track.solution()
	var presses: int = 0
	for n: int in Track.POSTS:
		var need: int = posmod(Track.START[n] - right[n], 4)
		assert_between(need, 1, 2, "post %d" % n)
		presses += need
	assert_eq(presses, 10)


func test_the_way_home_keeps_clear_of_the_posts() -> void:
	for n: int in Track.POSTS:
		for way: int in 4:
			if Track.next_of(n, way) >= 0:
				continue
			_clear_of_posts(Track.way_home(n, way), "post %d, way %d" % [n, way])
	var from_bowl: PackedVector2Array = Track.way_from_bowl()
	_clear_of_posts(from_bowl.slice(1), "the bowl")


func _clear_of_posts(path: PackedVector2Array, what: String) -> void:
	assert_eq(path[path.size() - 1], Track.PAD, what)
	for i: int in range(1, path.size()):
		for n: int in Track.POSTS + 1:
			var foot: Vector2 = Track.foot(n)
			var near: float = Geometry2D.get_closest_point_to_segment(foot, path[i - 1], path[i]).distance_to(foot)
			assert_gt(near, Ride.R + 0.4, "%s passes post %d" % [what, n])
		assert_lt(absf(path[i].x), Track.HALF.x, what)
		assert_lt(absf(path[i].y), Track.HALF.y, what)


# --- One trip ------------------------------------------------------------------------------------------

func _flat(_x: float, _z: float) -> float:
	return 0.0


func _trip(turns: Array, what: String) -> Ride:
	var ride := Ride.new()
	ride.turns = turns
	ride.send()
	var rang: Array[int] = []
	var ends: int = 0
	var was: Vector3 = ride.ball
	for i: int in 4000:
		for e: Array in ride.step(1.0 / 60.0, _flat):
			if str(e[0]) == "ring":
				rang.append(int(e[1]))
			elif str(e[0]) == "home":
				ends += 1
		if ride.ball.distance_to(was) > 0.3 or ride.ball.y < Ride.R - 0.001:
			fail_test("%s: the ball jumps or sinks at %s" % [what, ride.ball])
			break
		was = ride.ball
		if ride.at == Ride.REST:
			break
	assert_eq(ends, 1, what + " ends at the magnet")
	var due: Array = Array(Track.route(turns))
	due.erase(Track.BOWL)
	assert_eq(rang, Array(due, TYPE_INT, "", null), what)
	return ride


func test_the_ball_always_comes_home() -> void:
	_trip(Track.START, "as found")
	_trip(Track.solution(), "all right")
	for n: int in Track.POSTS:
		for way: int in 4:
			var turns: Array = Track.solution()
			turns[n] = way
			_trip(turns, "post %d turned to %d" % [n, way])


func test_it_waits_for_lumi_but_not_for_ever() -> void:
	var ride := Ride.new()
	ride.turns = Track.START
	ride.send()
	for i: int in 4000:
		ride.step(1.0 / 60.0, _flat)
		if ride.at == Ride.HOME and ride._x > 2.0:
			break
	ride.blocked = true
	var stood: Vector3 = ride.ball
	for i: int in 60:
		ride.step(1.0 / 60.0, _flat)
	assert_lt(ride.ball.distance_to(stood), 0.01, "it waits")
	for i: int in 3000:
		ride.step(1.0 / 60.0, _flat)
	assert_eq(ride.at, Ride.REST, "and is home in the end, though he never moved")


func test_a_chute_does_not_turn_under_the_ball() -> void:
	var ride := Ride.new()
	ride.turns = Track.solution()
	ride.turning = 1
	ride.send()
	for i: int in 900:
		ride.step(1.0 / 60.0, _flat)
	assert_eq(ride.at, Ride.PLATE, "it lies on the first plate until that chute stands still")
	assert_true(ride.holds(0))
	assert_false(ride.holds(1))
	ride.turning = 0
	ride.step(1.0 / 60.0, _flat)
	assert_eq(ride.at, Ride.CHUTE)


# --- The ground ------------------------------------------------------------------------------------------

func test_it_stands_level_outside_the_base() -> void:
	var spot: Dictionary = BallRun.pick_ground(_pad, _terrain, _grid, world.field.cells, PackedVector3Array())
	assert_false(spot.is_empty(), "there is room round a base")
	assert_lt(float(spot["uneven"]), BallRun.UNEVEN_M + 0.001)
	var xf: Transform3D = spot["xf"]
	assert_almost_eq(xf.basis.determinant(), 1.0, 0.001)
	assert_gt((_pad.origin - xf.origin).normalized().dot(xf.basis.z), 0.95, "its front looks at the base")
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			assert_gt((xf * Vector3(x * Track.HALF.x, 0, z * Track.HALF.y)).distance_to(_pad.origin), 65.0, "outside the base's own jobs")


func test_it_keeps_off_things_water_and_lumi() -> void:
	var cells: SphereCells = world.field.cells
	var first: Transform3D = _ground()
	var next: Transform3D = BallRun.pick_ground(_pad, _terrain, _grid, cells, PackedVector3Array([first.origin]))["xf"]
	var q: Vector3 = next.affine_inverse() * first.origin
	assert_true(absf(q.x) > Track.HALF.x or absf(q.z) > Track.HALF.y, "what stands there stays free")
	var away: Transform3D = BallRun.pick_ground(_pad, _terrain, _grid, cells, PackedVector3Array(), null, first.origin)["xf"]
	assert_gt(away.origin.distance_to(first.origin), BallRun.APART_M - 0.1, "not on top of Lumi")
	cells.state.fill(OrbitPlanet.WATER)
	assert_true(BallRun.pick_ground(_pad, _terrain, _grid, cells, PackedVector3Array()).is_empty(), "never on water")


func test_the_lost_ball_lies_near_under_trash_where_lumi_can_go() -> void:
	var from: Vector3 = _ground().origin
	var region: PackedInt32Array = _all_cells()
	var hexes: Array[int] = BallRun.hexes_for_ball(world.field, region, from, PackedVector3Array())
	assert_gt(hexes.size(), 5)
	var at: Vector3 = _terrain.ground(_grid.centers[hexes[0]])
	assert_between(at.distance_to(from), BallRun.BALL_NEAR_M, BallRun.BALL_FAR_M)
	assert_eq(TargetReach.for_field(world.field).reach(at), "", "Lumi gets there")
	world.field.hex_clean[hexes[0]] = 1
	assert_ne(BallRun.hexes_for_ball(world.field, region, from, PackedVector3Array())[0], hexes[0], "a dirty hex first")
	for c: int in region:
		world.field.hex_clean[c] = 1
	assert_eq(BallRun.hexes_for_ball(world.field, region, from, PackedVector3Array()).size(), hexes.size(), "an old save with all clean has a place too")


## The base's rocks and the canteen's chairs lie within 65 m. A chair and the ball in one hex lie on one spot.
func test_the_lost_ball_lies_outside_the_base() -> void:
	var from: Vector3 = _ground().origin
	var any: Array[int] = BallRun.hexes_for_ball(world.field, _all_cells(), from, PackedVector3Array())
	var out: Array[int] = BallRun.hexes_for_ball(world.field, _all_cells(), from, PackedVector3Array(), PackedVector3Array([_pad.origin]))
	assert_between(out.size(), 5, any.size() - 1, "some are left out, and enough are left")
	for c: int in out:
		assert_gt(_terrain.ground(_grid.centers[c]).distance_to(_pad.origin), BallRun.BASE_M)
	var jobs: int = 0
	for step: Dictionary in HubPlan.chain("anvil", BallRun.SITE):
		if step["do"] == "job":
			jobs += 1
			assert_lt(float(step["far"]), BallRun.BASE_M, "the base's own job ends before the ball's land begins")
	assert_eq(jobs, 1)


## After Continue the run may look for its ground before the chairs and Edwin's things stand there again.
func test_it_keeps_off_what_only_the_save_knows() -> void:
	var first: Vector3 = _ground().origin
	var plate: Vector3 = _pad.affine_inverse() * (first + _pad.basis.x * 3.0)
	GameState.orbit = {"hub_plan": {"2": {"jobs": {"chairs": {"spots": [[first.x, first.y, first.z, 5.0]]}}}}}
	GameState.flags["treasure_spots"] = {"name_plate": {"hub": 2.0, "hex": 1.0, "pos": [plate.x, plate.y, plate.z], "yaw": 0.0}}
	var spots: PackedVector3Array = BallRun.saved_spots(_pad)
	assert_eq(spots.size(), 2, "a chair and the nameplate")
	assert_lt(spots[0].distance_to(first), 0.01)
	assert_lt(spots[1].distance_to(first + _pad.basis.x * 3.0), 0.01, "a find is saved in the base's own frame")
	var ground: Transform3D = BallRun.pick_ground(_pad, _terrain, _grid, world.field.cells, spots)["xf"]
	for p: Vector3 in spots:
		var q: Vector3 = ground.affine_inverse() * p
		assert_true(absf(q.x) > Track.HALF.x or absf(q.z) > Track.HALF.y, "not on top of it")
	GameState.flags["treasures"] = ["name_plate"]
	assert_eq(BallRun.saved_spots(_pad).size(), 1, "what Lumi has already is not in the way")


# --- Played from start to end --------------------------------------------------------------------------------

func test_the_ball_is_found_by_cleaning() -> void:
	_first_time()
	_stand_at(Track.PAD)
	assert_true(_words().begins_with("~ "), "the empty magnet only tells")
	_stand(run.spot_at())
	assert_true(_words().begins_with("~ "), "nothing to pick up under the trash")
	world.interactables.try_use(world.patch.global_position)
	assert_true(run.ball_is("lost"))
	assert_false(world.interactables.at_build(world.patch.global_position, world.patch.global_position.normalized()), "a bale there keeps E")
	_clean_spot()
	run._look()
	assert_true((run._find.get_node("Ball") as Node3D).visible)
	_press()
	assert_true(run.ball_is("held"))
	assert_not_null(run._hand, "he carries it")
	_stand_at(Track.PAD)
	_press()
	assert_true(run.ball_is("home"))
	assert_null(run._hand)


## The ball under its trash only tells what it is. A chair of the base's job on the same spot must keep E.
func test_the_ball_never_takes_the_key_from_the_bases_work() -> void:
	_first_time()
	var chair := Node3D.new()
	world.add_child(chair)
	chair.global_position = run.spot_at()
	var due: Array[bool] = [true]
	world.interactables.register(chair, 2.6, "E   chair", func() -> void: due[0] = false, func() -> bool: return due[0])
	_stand(run.place() * Vector3(0.0, 0.0, BallRun.CLEAR_M + 40.0))
	run._look()
	_come()  # the ball is registered anew, after the chair
	_stand(run.spot_at())
	assert_eq(_words(), "E   chair")
	_press()
	assert_false(due[0], "the chair was picked up")
	assert_true(_words().begins_with("~ "))
	_clean_spot()
	_press()
	assert_true(run.ball_is("held"))


func test_played_to_the_end_and_paid_once() -> void:
	_first_time()
	_bring_the_ball()
	var before: Array[float] = _money()
	assert_eq(_send(), PackedInt32Array([0, 5]), "the first trip, as the run is found")
	assert_false(run.is_done())
	assert_eq(_money(), before, "nothing is lost and nothing is paid yet")
	assert_eq(_set_right(), 10)
	assert_eq(_send(), PackedInt32Array([0, 1, 2, 3, 4, 5, 6, 7]))
	assert_true(run.is_done())
	var after: Array[float] = _money()
	assert_almost_eq(after[0] - before[0], float(BallRun.GIFT["cubes"]), 0.5)
	assert_almost_eq(after[1] - before[1], float(BallRun.GIFT["parts"]), 0.01)
	_frames(60)
	assert_eq(run._painted, Track.POSTS, "all of it is painted")
	for lamp: Node3D in run._lamps:
		assert_true(lamp.visible, "the lamps stay lit")
	_send()
	assert_eq(_money(), after, "a second time it is for the tune only")
	_reload()
	assert_true(run.is_done())
	assert_eq(run._painted, Track.POSTS)
	_send()
	assert_eq(_money(), after, "nor after a load")


func test_afterwards_the_ball_goes_by_itself() -> void:
	_first_time()
	_bring_the_ball()
	_set_right()
	_send()
	_frames(60)
	_stand_at(Vector2(0.0, 13.0))
	assert_eq(run.ride.at, Ride.REST)
	_frames(int((BallRun.IDLE_S + 1.0) / FRAME))
	assert_ne(run.ride.at, Ride.REST, "it is on its way again")


func test_a_short_cut_is_no_mistake() -> void:
	_first_time()
	_bring_the_ball()
	run._state["turns"] = [0, 0, 1, 1, 2, 1, 0, 0]
	run.ride.turns = run._state["turns"]
	assert_eq(_send(), PackedInt32Array([0, 1, 2, 3]))
	assert_false(run.is_done())
	assert_true((run._state["said"] as Array).has("short"))


func test_a_save_keeps_every_step() -> void:
	_first_time()
	var place: Transform3D = run.place()
	var spot: Vector3 = run.spot_at()
	_reload()
	assert_lt(run.place().origin.distance_to(place.origin), 0.01)
	assert_gt(run.place().basis.x.dot(place.basis.x), 0.9999)
	assert_lt(run.spot_at().distance_to(spot), 0.01)
	assert_true(run.ball_is("lost"))
	_clean_spot()
	_stand(run.spot_at())
	_press()
	_reload()
	assert_true(run.ball_is("held"), "still in his hands")
	assert_not_null(run._hand)
	_stand_at(Track.PAD)
	_press()
	_stand_at(Track.foot(3))
	_press()
	_reload()
	assert_true(run.ball_is("home"))
	assert_eq(int((run._state["turns"] as Array)[3]), posmod(Track.START[3] - 1, 4), "the turned chute stays turned")
	_stand_at(Track.PAD)
	_press()
	_frames(200)
	_reload()
	assert_true(run.ball_is("home"), "a trip under way starts again from the magnet")
	assert_eq(run.ride.at, Ride.REST)
	_set_right()
	assert_eq(_send().size(), Track.POSTS)
	assert_true(run.is_done())


func test_a_broken_save_is_put_right() -> void:
	GameState.flags[BallRun.STATE] = {"at": [1.0, 2.0], "spot": "?", "ball": 7.0, "turns": [1.0], "said": 3.0}
	_open()
	assert_false(run._state.has("at"))
	assert_false(run._state.has("spot"))
	assert_true(run.ball_is("lost"))
	assert_eq((run._state["turns"] as Array).size(), Track.POSTS)


func test_it_comes_and_goes_with_lumi() -> void:
	_first_time()
	var uses: int = world.interactables.count()
	assert_eq(uses, Track.POSTS + 2, "eight posts, the magnet and the ball")
	_stand(run.place() * Vector3(0.0, 0.0, BallRun.CLEAR_M + 40.0))
	run._look()
	assert_null(run.yard)
	assert_eq(world.interactables.count(), 0)
	_come()
	assert_not_null(run.yard)
	assert_eq(world.interactables.count(), uses)


## Nobody shouts, and no long dashes (docs: how the radio speaks).
func test_its_words_are_calm() -> void:
	var src: String = FileAccess.get_file_as_string("res://planet/planets/anvil/ball_run.gd")
	var found: Array[RegExMatch] = RegEx.create_from_string("tr\\(\"([^\"]+)\"\\)").search_all(src)
	assert_gt(found.size(), 12)
	var seen: Array[String] = []
	for m: RegExMatch in found:
		var text: String = m.get_string(1)
		assert_false("!" in text or "—" in text or " - " in text, text)
		assert_false(seen.has(text), "twice: " + text)
		seen.append(text)
