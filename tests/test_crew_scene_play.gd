extends GutTest
## Play (robots/sphere/scenes/play.gd): only free robots, four small acts, each ends by itself, puts
## everything back and stops at once when work comes.

const Play := preload("res://robots/sphere/scenes/play.gd")


class Lumi extends Node3D:
	var lift: float = 0.0

	func hop_lift() -> float:
		return lift


## The song without the deck.
class Beat extends "res://robots/sphere/scenes/play.gd":
	func _song() -> bool:
		return true

	func _count() -> int:
		return floori(t * 100.0 / 120.0)

	func nods() -> int:
		return _nods


var _reduced: bool
var _crew: SphereCrew
var _stage: CrewScenes
var _lumi: Lumi


func before_each() -> void:
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false
	_crew = SphereCrew.new()
	_crew.visuals = false
	add_child_autofree(_crew)
	_crew.set_process(false)
	_crew.surface = SphereSurface.new(1840.0)
	_crew.swarm = SphereSwarm.new(_crew.surface)
	_lumi = Lumi.new()
	add_child_autofree(_lumi)
	_lumi.global_position = Vector3(0, 1840, 3)
	_crew.focus = _lumi
	_stage = CrewScenes.new(_crew)
	add_child_autofree(_stage)
	_stage.set_process(false)
	_stage._kinds.clear()  # only the scene a test starts
	_stage._wait.clear()
	_stage.memory["play"] = {"last": -1, "done": {}, "turned": 0.0, "front": Vector3.ZERO, "at": Vector3.ZERO}


func after_each() -> void:
	Settings.reduced_motion = _reduced


func _unit(u_name: String, x: float, z: float, type_id: String = "scoopie") -> Dictionary:
	var b := SphereBot.new()
	b.set_process(false)
	add_child_autofree(b)
	b.setup(_crew.surface, _crew.surface.up_at(Vector3(x, 1840, z)), Vector3.BACK)
	b.add_visual(type_id)
	SphereRobotKinds.apply(b, type_id, 0)
	_crew.swarm.add(b)
	var u: Dictionary = {"name": u_name, "type": type_id, "role": SphereRobotKinds.role_of(type_id), "bot": b, "mode": "idle",
		"job": -1, "bale": -1, "carry": [], "rec": {"cell": 0}, "log": {}, "work_t": 0.0}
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


func _start(act: int, kind: GDScript = Play) -> CrewScene:
	var s: CrewScene = kind.new()
	s.stage = _stage
	_stage.memory["play"]["done"].clear()
	_stage.memory["play"]["last"] = posmod(act - 1, 4)
	s.who = s.cast(_crew.near_units(), _lumi.global_position)
	if not s.who.is_empty():
		_stage.on.append(s)
		s.begin()
	return s


func _run(seconds: float, each: Callable = Callable()) -> void:
	for i: int in int(seconds / 0.05):
		for u: Dictionary in _crew.near_units():
			(u["bot"] as SphereBot).step(0.05)
		_stage._process(0.05)
		if each.is_valid():
			each.call()


func _put_back(s: CrewScene) -> void:
	assert_eq(_stage.on.size(), 0, "over by itself")
	for i: int in s.who.size():
		var v: RobotVisual = s.look(i)
		assert_eq([v.salute, v.attend, v.act_work, s.body(i).look_turn, s.body(i).has_goal(), s.body(i).hover], [0.0, Vector3.ZERO, false, 0.0, false, 0.0])
		assert_true((s.body(i).get_node("Badge") as Node3D).visible)


func test_only_free_robots_near_him() -> void:
	_unit("Pip", 0, -4)["mode"] = "work"
	_unit("Tin", 0, -60)
	var boat: Dictionary = _unit("Bea", 3, -4)
	boat["role"] = "skim"
	assert_eq(_start(Play.SWEEP).who.size(), 0)
	_crew._near_list[0]["mode"] = "idle"
	assert_eq(_start(Play.SWEEP).who.size(), 1)


func test_two_drive_round_each_other_and_stop_face_to_face() -> void:
	_unit("Pip", -2, -4)
	_unit("Rollo", 2, -5, "haulbug")
	var s := _start(Play.ROUND)
	assert_eq([s.act, s.who.size()], [Play.ROUND, 2])
	var least: Array[float] = [INF]
	var facing: Array[float] = [INF]
	_run(28.0, func() -> void:
		least[0] = minf(least[0], s.body(0).global_position.distance_to(s.body(1).global_position))
		if not _stage.on.is_empty() and s._part >= 3:
			facing[0] = s.body(0).heading.dot(s.body(1).heading))
	assert_gt(least[0], 2.0, "never close to touching")
	assert_lt(facing[0], -0.9, "face to face")
	_put_back(s)


func test_no_round_without_room() -> void:
	_unit("Pip", -2, -4)
	_unit("Rollo", 2, -5, "haulbug")
	_crew.swarm.obstacles = [[_crew.surface.up_at(Vector3(0, 1840, -5)), 3.0]]
	assert_ne(_start(Play.ROUND).act, Play.ROUND)


func test_a_tidy_one_sweeps_twice_and_no_work_is_done() -> void:
	var u: Dictionary = _unit("Pip", 0, -4)
	var s := _start(Play.SWEEP)
	assert_eq(s.act, Play.SWEEP)
	assert_false((s.body(0).get_node("Badge") as Node3D).visible, "no z over one that plays")
	var sweeps: Array[int] = [0]
	var was: Array[bool] = [false]
	_run(14.0, func() -> void:
		assert_false(s.body(0).working)
		var now: bool = s.look(0).act_work
		sweeps[0] += int(now and not was[0])
		was[0] = now)
	assert_eq(sweeps[0], 2)
	assert_eq([u["mode"], u["job"]], ["idle", -1])
	_put_back(s)


func test_one_copies_his_turn_and_his_hop_a_moment_late() -> void:
	_unit("Bea", 1, -3, "haulbug")
	assert_ne(_start(Play.COPY).act, Play.COPY, "he did nothing worth copying")
	_stage.on.clear()
	Play.watch(_stage)
	_lumi.rotate_y(1.2)
	Play.watch(_stage)
	var s := _start(Play.COPY)
	assert_eq(s.act, Play.COPY)
	var h0: Vector3 = s.body(0).heading
	_run(3.0)
	assert_almost_eq(h0.signed_angle_to(s.body(0).heading, s.body(0).dir), 1.2, 0.15)
	_lumi.lift = 0.5
	_run(0.3)
	assert_eq(s.body(0).hover, 0.0, "a moment late")
	var top: Array[float] = [0.0]
	_lumi.lift = 0.0
	_run(1.0, func() -> void: top[0] = maxf(top[0], s.body(0).hover))
	assert_between(top[0], 0.08, 0.14)
	_run(8.0)
	_put_back(s)


func test_cut_short_in_a_hop_it_stands_on_the_ground() -> void:
	var u: Dictionary = _unit("Bea", 1, -3, "haulbug")
	_stage.memory["play"]["turned"] = 1.0
	var s := _start(Play.COPY)
	_lumi.lift = 0.5
	_run(0.8)
	assert_gt(s.body(0).hover, 0.0)
	u["mode"] = "go"
	_run(0.05)
	_put_back(s)


func test_they_nod_to_the_song_and_stop() -> void:
	_unit("Pip", -1.5, -4)
	_unit("Rollo", 1.5, -4, "haulbug")
	var s := _start(Play.BEAT, Beat)
	assert_eq([s.act, s.who.size()], [Play.BEAT, 2])
	var low: Array[float] = [0.0]
	_run(20.0, func() -> void: low[0] = minf(low[0], s.look(0)._head_pitch))
	assert_eq(s.call("nods"), Play.NODS)
	assert_lt(low[0], -0.12, "the heads go down with it")
	_put_back(s)


func test_work_ends_it_at_once_and_keeps_its_way() -> void:
	_unit("Pip", -2, -4)
	_unit("Rollo", 2, -5, "haulbug")
	var s := _start(Play.ROUND)
	_run(3.0)
	assert_true(s.body(0).has_goal())
	var to: Vector3 = _crew.surface.up_at(Vector3(40, 1840, 0))
	s.who[0]["mode"] = "go"
	s.body(0).goal = to
	_run(0.05)
	assert_eq(_stage.on.size(), 0)
	assert_eq(s.body(0).goal, to)
	assert_false(s.body(1).has_goal(), "the other one just stops")


func test_reduced_motion_leaves_out_the_hops_and_the_beat() -> void:
	Settings.reduced_motion = true
	_unit("Pip", -1.5, -4)
	_unit("Rollo", 1.5, -4, "haulbug")
	_stage.memory["play"]["turned"] = 1.5
	for act: int in [Play.COPY, Play.BEAT]:
		assert_does_not_have([Play.COPY, Play.BEAT], _start(act, Beat).act)
		_stage.on.clear()
	var s := _start(Play.SWEEP)
	_run(14.0, func() -> void: assert_eq(s.look(0).salute, 0.0))
	_put_back(s)


func test_not_the_same_act_twice_and_not_every_minute() -> void:
	_unit("Pip", -2, -4)
	_unit("Rollo", 2, -5, "haulbug")
	var a := _start(Play.ROUND)
	var b: CrewScene = Play.new()
	b.stage = _stage
	b.who = b.cast(_crew.near_units(), _lumi.global_position)
	assert_ne(a.act, b.act)
	for act: int in 4:
		_stage.memory["play"]["done"][act] = 0.0
	_stage.clock = 200.0
	assert_eq(b.cast(_crew.near_units(), _lumi.global_position).size(), 0, "they have seen it all for now")
	assert_gt(a.pause_s(), 60.0)


func test_it_costs_next_to_nothing() -> void:
	_unit("Pip", -2, -4)
	_unit("Rollo", 2, -5, "haulbug")
	for i: int in 20:
		_unit("More-%d" % i, -12.0 + i * 1.2, -12)
	var t0: int = Time.get_ticks_usec()
	var s := _start(Play.ROUND)
	gut.p("play cast %.3f ms among 22" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var us: int = 0
	for i: int in 200:
		s.t += 0.05
		for k: int in 2:
			s.body(k).step(0.05)
		t0 = Time.get_ticks_usec()
		s.step(0.05)
		us += Time.get_ticks_usec() - t0
	gut.p("play step %.4f ms" % (us / 200000.0))
	assert_lt(us / 200000.0, 0.3)
