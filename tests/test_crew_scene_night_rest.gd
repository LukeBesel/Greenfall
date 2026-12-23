extends GutTest
## Robots with nothing to do rest together at night (robots/sphere/scenes/night_rest.gd): only free
## ones, one after another, and each is let go in good order for work, at dawn, or when Lumi leaves.

const NightRest := preload("res://robots/sphere/scenes/night_rest.gd")
const DT: float = 0.05

class World extends Node:
	var sky_director: SkyDirector


var _grid: SphereGrid
var _reduced: bool
var _crew: SphereCrew
var _stage: CrewScenes
var _sky: SkyDirector
var _lumi: Node3D


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false
	seed(5)
	var sf := SphereSurface.new(_grid.radius_m)
	sf.cell_fn = func(p: Vector3, _h: int) -> int: return _grid.cell_at(p)
	sf.center_fn = func(c: int) -> Vector3: return _grid.centers[c]
	var world := World.new()
	add_child_autofree(world)
	_sky = SkyDirector.new()
	autofree(_sky)
	_sky.daylight = 0.0
	world.sky_director = _sky
	_lumi = Node3D.new()
	add_child_autofree(_lumi)
	_crew = SphereCrew.new()
	add_child_autofree(_crew)
	_crew.setup(_grid, SphereCells.new(_grid.cell_count()), null, sf, SphereSwarm.new(sf))
	_crew.cells.junk.fill(0.0)
	_crew.world = world
	_crew.focus = _lumi
	_crew.hub_cell = 100
	_crew.depot_cell = 100
	_crew.set_process(false)
	_stage = _crew.get_node("Scenes")
	_stage.set_process(false)
	_put_lumi(20.0)


func after_each() -> void:
	Settings.reduced_motion = _reduced


func _at(x: float, z: float) -> Vector3:
	var up: Vector3 = _grid.centers[100]
	var a := SphereMath.any_perpendicular(up)
	return (up + (a * z + a.cross(up) * x) / _crew.surface.radius).normalized()


func _put_lumi(z: float) -> void:
	var d := _at(0.0, z)
	_lumi.global_transform = Transform3D(SphereMath.basis_from_up_fwd(d, SphereMath.any_perpendicular(d)), _crew.surface.ground(d))


func _robots(n: int) -> void:
	for i: int in n:
		var u := _crew.spawn("scoopie", 0, 100)
		if u.bot == null:
			_crew._promote(u)
		var b: SphereBot = u.bot
		b.set_process(false)
		b.dir = _at(i * 3.0 - 4.0, 1.5 * (i % 2))
		b._apply_transform(0.0)
		u["idle"] = "zone clean"


func _cast() -> CrewScene:
	var s: CrewScene = NightRest.new()
	s.stage = _stage
	s.who = s.cast(_crew.near_units(), _lumi.global_position)
	if s.who.is_empty():
		return null
	_stage.on.append(s)
	s.begin()
	return s


func _run(seconds: float, each: Callable = Callable()) -> void:
	for i: int in int(seconds / DT):
		for u: Dictionary in _crew.units:
			(u.bot as SphereBot).step(DT)
		_stage._process(DT)
		if each.is_valid():
			each.call()


func _asleep() -> int:
	return _crew.units.filter(func(u: Dictionary) -> bool: return ((u.bot as SphereBot).visual as RobotVisual).mood == RobotVisual.MOOD_REST).size()


func _all_free() -> void:
	for u: Dictionary in _crew.units:
		var b: SphereBot = u.bot
		assert_true(b.get_node("Life").is_processing(), "its own life goes on")
		assert_eq(b.look_turn, 0.0)
		assert_eq((b.visual as RobotVisual).attend, Vector3.ZERO)
		assert_eq((b.visual as RobotVisual).mood, RobotVisual.MOOD_READY)


func test_only_at_night_and_only_free_robots() -> void:
	_robots(3)
	_sky.daylight = 1.0
	assert_null(_cast(), "not by day")
	_sky.daylight = 0.0
	_crew.units[0]["mode"] = "work"
	_crew.units[1]["idle"] = "out of seeds"  # it waits for the player and shows it
	assert_null(_cast(), "one alone is no group")
	_crew.units[1]["idle"] = ""
	assert_null(_cast(), "between two jobs is not free")
	_crew.units[1]["idle"] = "no bales"
	var s := _cast()
	assert_not_null(s)
	if s != null:
		assert_eq(s.who.size(), 2)
		assert_false(_stage.in_scene(_crew.units[0]))
		assert_false(s.takes_place())


func test_nobody_rests_where_a_cleaner_has_work() -> void:
	_robots(4)
	_crew.cells.junk.fill(1.0)
	assert_null(_cast())


func test_they_come_together_and_fall_asleep_one_after_another() -> void:
	_robots(5)
	var s := _cast()
	assert_not_null(s)
	var n: int = s.who.size()
	var counts: Array[int] = []
	var closest: Array[float] = [INF]
	_run(60.0, func() -> void:
		if counts.is_empty() or counts[-1] != _asleep():
			counts.append(_asleep())
		for a: Dictionary in _crew.units:
			for b: Dictionary in _crew.units:
				if not is_same(a, b):
					closest[0] = minf(closest[0], (a.bot as SphereBot).global_position.distance_to((b.bot as SphereBot).global_position)))
	for k: int in range(1, counts.size()):
		assert_lte(absi(counts[k] - counts[k - 1]), 1, "never two at once")
	assert_gte(_asleep(), n - 1, "all rest, but one may look round")
	assert_gt(closest[0], 0.7, "nobody drives into another")
	for u: Dictionary in s.who:
		var b: SphereBot = u.bot
		var to := SphereMath.tangent_dir(s._hearth - b.global_position, b.dir)
		assert_lt(b.heading.angle_to(to), 0.2, "turned to the middle")
		assert_between(b.global_position.distance_to(s._hearth), 1.1, 3.5)
	assert_not_null(_stage.get_node_or_null("NightLantern"))


func test_work_takes_one_and_the_others_sleep_on() -> void:
	_robots(4)
	var s := _cast()
	while s.who.size() < 3:  # the size of a group is up to chance
		s.end()
		_stage.on.clear()
		s = _cast()
	_run(45.0)
	var n: int = s.who.size()
	var u: Dictionary = s.who[0]
	var b: SphereBot = u.bot
	var at := b.global_position
	var to := _at(60.0, 0.0)
	u["mode"] = "go"
	b.go_via([to] as Array[Vector3])
	_stage._process(DT)
	assert_false(_stage.in_scene(u))
	assert_eq(b.goal, to, "its way to work stays")
	assert_eq(b.global_position, at, "no jump")
	assert_true(b.get_node("Life").is_processing())
	assert_eq((b.visual as RobotVisual).mood, RobotVisual.MOOD_READY)
	assert_eq(s.who.size(), n - 1)
	assert_eq(_stage.on.size(), 1)
	_run(3.0)
	assert_gt(b.global_position.distance_to(at), 2.0, "it drives off")


func test_dawn_wakes_them_in_turn_and_puts_everything_back() -> void:
	_robots(4)
	var s := _cast()
	_run(45.0)
	assert_gt(_asleep(), 1)
	_sky.daylight = 1.0
	var counts: Array[int] = [_asleep()]
	_run(40.0, func() -> void:
		if counts[-1] != _asleep():
			counts.append(_asleep()))
	for k: int in range(1, counts.size()):
		assert_eq(counts[k - 1] - counts[k], 1, "one after another")
	assert_eq(_stage.on.size(), 0, "over by itself")
	_all_free()
	await wait_seconds(0.1)
	assert_true(s._lantern == null)


func test_the_lantern_goes_out_when_the_group_breaks_up() -> void:
	_robots(2)
	_cast()
	_run(40.0)
	assert_not_null(_stage.get_node_or_null("NightLantern"))
	for u: Dictionary in _crew.units:
		u["mode"] = "go"
	_run(DT)
	assert_eq(_stage.on.size(), 0)
	_all_free()
	await wait_seconds(2.0)
	assert_null(_stage.get_node_or_null("NightLantern"), "nothing is left behind")


func test_one_or_two_look_up_at_lumi_and_the_others_sleep_on() -> void:
	_robots(5)
	var s := _cast()
	while s.who.size() < 4:
		s.end()
		_stage.on.clear()
		s = _cast()
	_run(50.0)
	var n: int = s.who.size()
	var d := _crew.surface.up_at(s._hearth)
	_lumi.global_position = _crew.surface.ground(d)
	var least: Array[int] = [n]
	_run(6.0, func() -> void: least[0] = mini(least[0], _asleep()))
	assert_between(n - least[0], 1, 3, "one or two (and perhaps one that looks round)")
	_put_lumi(40.0)
	_run(3.0)
	assert_gte(_asleep(), n - 1, "asleep again")


func test_reduced_motion_nobody_looks_round() -> void:
	Settings.reduced_motion = true
	_robots(3)
	var s := _cast()
	_run(40.0)
	var least: Array[int] = [99]
	var n: int = s.who.size()
	_run(100.0, func() -> void: least[0] = mini(least[0], _asleep()))
	assert_eq(least[0], n)


func test_two_groups_at_most_and_none_by_the_wall_or_the_depot() -> void:
	_robots(12)
	_crew.swarm.obstacles = [[_at(3.0, 6.0), 2.0], [_at(12.0, -5.0), 3.0]]
	_crew.depot_points = {100: _at(-6.0, 0.0)}
	var groups: int = 0
	for k: int in 40:
		var s := _cast()
		if s == null:
			continue
		groups += 1
		for p: Vector3 in s._seats:
			for o: Array in _crew.swarm.obstacles:
				assert_gt(_crew.surface.up_at(p).distance_to(o[0]) * _crew.surface.radius, float(o[1]) + 0.7)
		assert_gt(s._hearth.distance_to(_crew.surface.ground(_at(-6.0, 0.0))), 8.5)
	assert_eq(groups, 2)


func test_what_it_costs() -> void:
	_robots(24)
	_crew.swarm.obstacles = []
	for i: int in 200:
		_crew.swarm.obstacles.append([_at(randf_range(-60, 60), randf_range(-60, 60)), randf_range(0.3, 2.0)])
	var worst: int = 0
	var sum: int = 0
	for k: int in 60:
		var s: CrewScene = NightRest.new()
		s.stage = _stage
		var t0 := Time.get_ticks_usec()
		s.cast(_crew.near_units(), _lumi.global_position)
		var us := Time.get_ticks_usec() - t0
		worst = maxi(worst, us)
		sum += us
	_crew.swarm.obstacles = []
	var g := _cast()
	assert_not_null(g)
	var steps: int = 0
	var most: int = 0
	for i: int in 1200:
		for u: Dictionary in _crew.units:
			(u.bot as SphereBot).step(DT)
		var t1 := Time.get_ticks_usec()
		g.t += DT
		g.step(DT)
		var us1 := Time.get_ticks_usec() - t1
		steps += us1
		most = maxi(most, us1)
	gut.p("cast: mean %.3f ms, worst %.3f ms; step with %d robots: mean %.4f ms, worst %.3f ms" % [sum / 60000.0, worst / 1000.0, g.who.size(), steps / 1200000.0, most / 1000.0])
	assert_lt(steps / 1200000.0, 0.2)
