extends GutTest
## Welcome (robots/sphere/scenes/welcome.gd): once when Lumi is back after a long trip, free robots
## wave and robots at work nod; everything is put back, and robots with work are let go.

const Welcome := preload("res://robots/sphere/scenes/welcome.gd")

static var _grid: SphereGrid

var _reduced: bool
var _crew: SphereCrew
var _stage: CrewScenes
var _lumi: Node3D


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false
	_crew = SphereCrew.new()
	_crew.visuals = false
	add_child_autofree(_crew)
	_crew.set_process(false)
	_crew.grid = _grid
	_crew.surface = SphereSurface.new(_grid.radius_m)
	_crew.swarm = SphereSwarm.new(_crew.surface)
	_crew.hubs = [100]
	_lumi = Node3D.new()
	add_child_autofree(_lumi)
	_crew.focus = _lumi
	_put_lumi(0.0)
	_stage = CrewScenes.new(_crew)
	add_child_autofree(_stage)
	_stage.set_process(false)
	_stage._kinds.clear()  # only the scene a test starts
	_stage._wait.clear()


func after_each() -> void:
	Settings.reduced_motion = _reduced


## Lumi stands `m` metres from the base's middle, looking away from it.
func _put_lumi(m: float) -> void:
	_lumi.global_position = _at(0.0, -m)
	_lumi.global_basis = SphereMath.basis_from_up_fwd(_crew.surface.up_at(_lumi.global_position), SphereMath.any_perpendicular(_grid.centers[100]))


func _at(right: float, ahead: float) -> Vector3:
	var up: Vector3 = _grid.centers[100]
	var f: Vector3 = SphereMath.any_perpendicular(up)
	return _crew.surface.ground((up * _grid.radius_m + f * ahead + f.cross(up) * right).normalized())


func _unit(u_name: String, right: float, ahead: float, mode: String = "idle", type_id: String = "scoopie") -> Dictionary:
	var b := SphereBot.new()
	b.set_process(false)
	add_child_autofree(b)
	b.setup(_crew.surface, _crew.surface.up_at(_at(right, ahead)))
	b.add_visual(type_id)
	SphereRobotKinds.apply(b, type_id, 0)
	var u: Dictionary = {"name": u_name, "type": type_id, "role": SphereRobotKinds.role_of(type_id), "bot": b, "mode": mode,
		"job": -1 if mode == "idle" else 7, "bale": -1, "carry": [], "rec": {"cell": 100}, "log": {}, "work_t": 0.0}
	var badge := Node3D.new()
	badge.name = "Badge"
	b.add_child(badge)
	var l := BotLife.new()
	l.name = "Life"
	l.set_process(false)
	b.add_child(l)
	l.setup(_crew, u)
	_crew._near_list.append(u)
	return u


func _yard() -> void:
	for spec: Array in [["Pip", -4.0, 7.0], ["Tin", 0.0, 9.0], ["Bea", 5.0, 6.0]]:
		_unit(spec[0], spec[1], spec[2])
	_unit("Gus", -7.0, 3.0, "work")


func _watch(seconds: float) -> void:
	for i: int in ceili(seconds / 5.0):
		_stage.clock += 5.0
		Welcome.watch(_stage)


func _away_and_back() -> void:
	_watch(5.0)
	_put_lumi(400.0)
	_watch(300.0)
	_put_lumi(0.0)
	_watch(5.0)


func _cast() -> CrewScene:
	_stage.clock += 2.0
	var s: CrewScene = Welcome.new()
	s.stage = _stage
	s.who = s.cast(_crew.near_units(), _lumi.global_position)
	return s


func _begin(s: CrewScene) -> void:
	_stage.on.append(s)
	s.begin()


func _run(seconds: float, each: Callable = Callable()) -> void:
	for i: int in int(seconds / 0.05):
		for u: Dictionary in _crew.near_units():
			(u["bot"] as SphereBot).step(0.05)
		_stage._process(0.05)
		if each.is_valid():
			each.call()


func test_only_after_a_long_trip_and_once() -> void:
	_yard()
	assert_eq(_cast().who.size(), 0, "a start at home is no return")
	_watch(30.0)
	_put_lumi(90.0)
	_watch(600.0)
	_put_lumi(0.0)
	_watch(5.0)
	assert_eq(_cast().who.size(), 0, "a day about his own yard is no return")
	_put_lumi(400.0)
	_watch(40.0)
	_put_lumi(0.0)
	_watch(5.0)
	assert_eq(_cast().who.size(), 0, "nor a quick errand")
	_away_and_back()
	var s := _cast()
	assert_eq(s.who.size(), 4)
	_begin(s)
	assert_eq(_cast().who.size(), 0, "one welcome a return")
	_put_lumi(400.0)
	_watch(200.0)
	_put_lumi(0.0)
	_watch(5.0)
	assert_eq(_cast().who.size(), 0, "not again within minutes")


func test_out_of_the_rocket_onto_a_base_he_was_not_at() -> void:
	_yard()
	_lumi.visible = false
	Welcome.watch(_stage)
	assert_eq(_cast().who.size(), 0, "not while he flies")
	_lumi.visible = true
	Welcome.watch(_stage)
	assert_eq(_cast().who.size(), 4)


func test_a_flight_soon_after_loading_counts() -> void:
	_yard()
	_put_lumi(400.0)
	_watch(20.0)
	_lumi.visible = false
	_watch(20.0)
	_lumi.visible = true
	_put_lumi(0.0)
	_watch(5.0)
	assert_eq(_cast().who.size(), 4)


func test_free_robots_wave_in_turn_the_worker_nods_and_all_is_put_back() -> void:
	_yard()
	_away_and_back()
	var s := _cast()
	assert_eq((s.who[3] as Dictionary)["name"], "Gus", "the one at work comes last, for a nod")
	_begin(s)
	var gus: SphereBot = s.body(3)
	var gus_at: Vector3 = gus.global_position
	var first: Dictionary = {}
	_run(14.5, func() -> void:
		assert_eq((gus.visual as RobotVisual).salute, 0.0)
		for i: int in 3:
			assert_gt(s.body(i).global_position.distance_to(_lumi.global_position), 3.5, "a polite distance")
			if s.look(i).salute > 0.3 and not first.has(i):
				first[i] = s.t)
	assert_eq(first.size(), 3, "each of the free ones waved")
	var times: Array = first.values()
	times.sort()
	assert_gt(float(times[1]) - float(times[0]), 0.2, "one after another")
	assert_gt(float(times[2]) - float(times[1]), 0.2)
	assert_almost_eq(gus.global_position.distance_to(gus_at), 0.0, 0.001)
	assert_eq(_stage.on.size(), 0, "over by itself")
	for i: int in 3:
		assert_lt(s.body(i).heading.angle_to(SphereMath.tangent_dir(_lumi.global_position - s.body(i).global_position, s.body(i).dir)), 0.5, "turned to him")
		assert_eq([s.look(i).salute, s.look(i).attend, s.body(i).look_turn, s.body(i).has_goal()], [0.0, Vector3.ZERO, 0.0, false])
		assert_true((s.body(i).get_node("Badge") as Node3D).visible)


func test_one_that_gets_work_drives_off_and_the_rest_go_on() -> void:
	_yard()
	_away_and_back()
	var s := _cast()
	_begin(s)
	_run(1.2)
	var u: Dictionary = s.who[0]
	var to: Vector3 = _crew.surface.up_at(_at(30.0, 30.0))
	u["mode"] = "go"
	u["job"] = 3
	s.body(0).goal = to
	_run(0.05)
	assert_eq(s.body(0).goal, to, "its way to work is its own")
	assert_eq([s.look(0).salute, s.body(0).look_turn], [0.0, 0.0])
	assert_eq(_stage.on.size(), 1)


func test_reduced_motion_turns_but_lifts_nothing() -> void:
	Settings.reduced_motion = true
	_yard()
	_away_and_back()
	var s := _cast()
	_begin(s)
	_run(14.5, func() -> void:
		for i: int in 3:
			assert_eq(s.look(i).salute, 0.0))
	assert_eq(_stage.on.size(), 0)


func test_it_costs_next_to_nothing() -> void:
	_yard()
	_away_and_back()
	var s := _cast()
	_begin(s)
	var us: int = 0
	var n: int = 0
	while s.t < 6.0:
		s.t += 0.05
		var t0: int = Time.get_ticks_usec()
		s.step(0.05)
		us += Time.get_ticks_usec() - t0
		n += 1
	gut.p("welcome step %.4f ms" % (us / 1000.0 / n))
	assert_lt(us / 1000.0 / n, 0.3)
