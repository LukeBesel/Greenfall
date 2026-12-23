extends GutTest
## Varied world events (systems/events.gd, systems/event_visitors.gd, data/events.json): the draw does
## not repeat itself, a robot of the globe's crew gets the hiccups and always works on afterwards, and
## the passers-by keep their place through a save.

const R := 1840.0


## Everything the director needs from a slice, on a small globe.
class FakeWorld extends Node3D:
	var field: HexField
	var patch: Node3D
	var fleet: SphereFleet
	var launching: bool = false
	var interactables: Interactables


class Director extends WorldEvents:
	var line: Array[Vector3] = []

	func find_walk(_walk: Dictionary) -> Array[Vector3]:
		return line

	func _gp(p: Vector3) -> Vector3:
		return p.normalized() * R

	func context() -> Dictionary:
		return {"planted": 9, "robots": _hiccup_robots().size(), "max_hex_level": 1}

	func _start_rain(_d: Dictionary, _force: bool) -> bool:
		return true

	func _update_rain(_delta: float) -> void:
		if float(active["left"]) <= 0.0:
			_finish(true)


var _before: Dictionary
var _planet_radius: float
var _g: SphereGrid
var _t: SphereTerrain
var _hub: int = 100


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_before = GameState.to_dict()
	_planet_radius = JunkCube.planet_radius
	GameState.new_game()
	GameState.stats["hexes_cleaned"] = 10


func after_each() -> void:
	JunkCube.planet_radius = _planet_radius
	GameState.from_dict(_before)


func _world(robots: int = 0) -> FakeWorld:
	var w := FakeWorld.new()
	add_child_autofree(w)
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	JunkCube.planet_radius = R
	w.patch.global_position = Vector3(0, R, 0)
	if robots > 0:
		JunkCube.planet_radius = _g.radius_m
		var surface := SphereSurface.new(_g.radius_m)
		surface.height_fn = _t.height
		surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
		surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
		var crew := SphereCrew.new()
		crew.visuals = false
		w.add_child(crew)
		crew.setup(_g, SphereCells.new(_g.cell_count()), null, surface, SphereSwarm.new(surface))
		crew.set_process(false)
		crew.hub_cell = _hub
		crew.depot_cell = _hub
		w.patch.global_position = surface.ground(_g.centers[_hub])
		crew.focus = w.patch
		w.fleet = SphereFleet.new()
		w.fleet.crew = crew
		w.add_child(w.fleet)
		for i: int in robots:
			crew.spawn("scoopie", 0, _hub)
	return w


func _director(w: FakeWorld) -> Director:
	var ev := Director.new()
	ev.world = w
	w.add_child(ev)
	ev.set_process(false)
	ev.rng.seed = 7
	ev._loaded = true
	return ev


func _reload(w: FakeWorld, old: Director) -> Director:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	old.active = {}
	old.free()
	GameState.from_dict(d)
	var ev: Director = _director(w)
	ev._loaded = false
	return ev


func _run(crew: SphereCrew, ev: WorldEvents, seconds: float) -> void:
	for i: int in int(seconds / 0.1):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(0.1)
		if ev != null:
			ev._process(0.1)
		crew.tick(0.1)


# --- The draw ------------------------------------------------------------------------------------

func test_the_first_ten_events_are_varied() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var skip: int = int(WorldEvents.sched()["no_repeat"])
	var rains: int = 0
	for game: int in 1000:
		# The plants come first or later, two robots from the start.
		var plants_at: int = game % 6
		var recent: Array = []
		var kinds: Dictionary = {}
		for i: int in 10:
			var ctx: Dictionary = {"planted": 4 if i >= plants_at else 0, "robots": 2, "max_hex_level": 1, "flags": {}}
			var id: String = WorldEvents.pick_event(WorldEvents.defs(), WorldEvents.eligible_ids(ctx), recent.slice(-4), rng.randf(), skip)
			assert_ne(id, "")
			if not recent.is_empty() and id == str(recent[-1]):
				fail_test("%s twice in a row in game %d" % [id, game])
				return
			recent.append(id)
			kinds[id] = true
			rains += 1 if id == "rain_shower" else 0
		if kinds.size() < 4:
			fail_test("only %s in game %d" % [str(recent), game])
			return
	assert_lt(rains / 1000.0, 2.5, "rain is one of several: %.2f in ten" % (rains / 1000.0))
	assert_gt(rains, 0, "it still rains")


func test_two_kinds_take_turns() -> void:
	var defs: Array = [{"id": "a"}, {"id": "b"}]
	var recent: Array = []
	for i: int in 12:
		var id: String = WorldEvents.pick_event(defs, {"a": true, "b": true}, recent, 0.3, 3)
		if i > 0:
			assert_ne(id, str(recent[-1]))
		recent.append(id)


func test_the_same_one_waits_while_another_has_no_room() -> void:
	var w: FakeWorld = _world()
	var ev: Director = _director(w)  # no line: no passer-by finds a place, no robots
	WorldEvents.persist_state()["recent"] = ["rain_shower"]
	assert_false(ev.start_random(), "rain just was: look again later")
	for i: int in 5:
		if ev.start_random():
			break
	assert_eq(str(ev.active.get("id", "")), "rain_shower", "but events do not stop for ever")


func test_new_events_stay_on_verdance_and_show_no_clock() -> void:
	for id: String in ["runaway_trolley", "duck_parade", "lost_balloon"]:
		var d: Dictionary = WorldEvents.def(id)
		assert_eq(d["only_on"], ["verdance"], id)
		assert_true(bool(d["calm"]) and not bool(d["clock"]), id)
		assert_string_contains(str(d["toast"]), "%s")
		assert_eq((d["reward"] as Dictionary).keys(), ["income_s"], id)
		assert_lte(float(d["reward"]["income_s"]), float(WorldEvents.def("rain_shower")["reward"]["income_s"]), id)
		assert_gt((WorldEvents.cfg()["thoughts"][id] as Array).size(), 1, id)
		var v: EventVisitor = EventVisitor.make(id)
		assert_not_null(v)
		v.free()
	assert_false(bool(WorldEvents.def("robot_hiccup")["clock"]))


# --- Hiccups on the globe ------------------------------------------------------------------------

func test_a_robot_of_the_crew_stops_hiccups_and_works_on() -> void:
	var w: FakeWorld = _world(2)
	var crew: SphereCrew = w.fleet.crew
	var ev: Director = _director(w)
	_run(crew, ev, 3.0)
	assert_eq(int(ev.context()["robots"]), 2)
	for u: Dictionary in crew.robots():
		u["carry"] = [{"value": 5.0}]
	assert_true(ev.start("robot_hiccup"))
	var sick: Dictionary = ev.active["unit"]
	var bot: SphereBot = sick["bot"]
	var job: int = int(sick["job"])
	var at: Vector3 = bot.dir
	_run(crew, ev, 12.0)
	assert_eq(bot.dir, at, "it stands still")
	assert_true(crew.is_held(sick))
	assert_eq(int(sick["job"]), job, "and keeps its job")
	assert_eq((sick["carry"] as Array).size(), 1, "and its load")
	assert_gt(int(ev.active["hics"]), 4)
	var e: Dictionary = w.interactables.nearest(bot.global_position)
	assert_true(bool(e.get("low", false)), "E is there, behind anything the job needs")
	var parts: float = GameState.get_currency("parts").to_float()
	assert_true(w.interactables.try_use(bot.global_position))
	assert_true(ev.active.is_empty())
	assert_gt(GameState.get_currency("parts").to_float(), parts, "paid as the data says")
	assert_eq(int(WorldEvents.persist_state()["done"]["robot_hiccup"]), 1)
	sick["carry"] = []
	_run(crew, ev, 8.0)
	assert_false(bot.held)
	assert_gt(bot.dir.angle_to(at) * _g.radius_m, 0.5, "it works on")
	assert_true(w.interactables.nearest(bot.global_position).is_empty(), "no E left behind")


func test_a_hiccup_nobody_mends_ends_by_itself() -> void:
	var w: FakeWorld = _world(1)
	var ev: Director = _director(w)
	_run(w.fleet.crew, ev, 1.0)
	assert_true(ev.start("robot_hiccup"))
	var bot: SphereBot = ev.active["unit"]["bot"]
	ev.active["left"] = 0.5
	_run(w.fleet.crew, ev, 1.5)
	assert_true(ev.active.is_empty())
	assert_false(bot.held)
	assert_false((WorldEvents.persist_state()["done"] as Dictionary).has("robot_hiccup"))


func test_a_hold_runs_out_when_nobody_asks_again() -> void:
	var w: FakeWorld = _world(1)
	var crew: SphereCrew = w.fleet.crew
	_run(crew, null, 1.0)
	var u: Dictionary = crew.robots()[0]
	crew.hold(u, 1.0)
	_run(crew, null, 0.5)
	assert_true((u["bot"] as SphereBot).held)
	_run(crew, null, 1.0)
	assert_false((u["bot"] as SphereBot).held)


func test_a_sick_robot_that_leaves_view_or_the_crew_ends_it() -> void:
	var w: FakeWorld = _world(1)
	var crew: SphereCrew = w.fleet.crew
	var ev: Director = _director(w)
	_run(crew, ev, 1.0)
	assert_true(ev.start("robot_hiccup"))
	var u: Dictionary = ev.active["unit"]
	crew._demote(u)
	assert_false(crew.is_held(u), "a far robot is never held")
	crew.focus = null
	_run(crew, ev, 7.0)
	assert_true(ev.active.is_empty())
	crew.focus = w.patch
	_run(crew, ev, 1.0)
	assert_true(ev.start("robot_hiccup"))
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))  # the crew is made anew
	_run(crew, ev, 0.3)
	assert_true(ev.active.is_empty())


func test_a_flight_lets_the_robot_go() -> void:
	var w: FakeWorld = _world(1)
	var ev: Director = _director(w)
	_run(w.fleet.crew, ev, 1.0)
	assert_true(ev.start("robot_hiccup"))
	w.launching = true
	ev._process(0.1)
	assert_true(ev.active.is_empty())


func test_the_hiccup_comes_back_after_a_load() -> void:
	var w: FakeWorld = _world(3)
	var crew: SphereCrew = w.fleet.crew
	var ev: Director = _director(w)
	_run(crew, ev, 1.0)
	assert_true(ev.start("robot_hiccup"))
	var who: String = str(ev.active["robot_name"])
	_run(crew, ev, 2.0)
	var left: float = float(ev.active["left"])
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	ev = _reload(w, ev)
	watch_signals(EventBus)
	_run(crew, ev, 0.2)
	assert_eq(str(ev.active.get("robot_name", "")), who)
	assert_almost_eq(float(ev.active["left"]), left, 0.5)
	assert_signal_not_emitted(EventBus, "toast")
	assert_true(crew.is_held(ev.active["unit"]))


# --- Passers-by ----------------------------------------------------------------------------------

func _beside(x: float, z: float) -> Vector3:
	return Vector3(x, R, z).normalized() * R


func _passer(id: String) -> Array:
	var w: FakeWorld = _world()
	var ev: Director = _director(w)
	ev.line = [_beside(4, -10), _beside(4, 10)]
	assert_true(ev.start(id), id)
	return [w, ev, ev.active["visitor"]]


func _wait(ev: Director, seconds: float) -> void:
	for i: int in int(seconds / 0.05):
		if ev.active.is_empty():
			return
		ev.active["left"] = float(ev.active["left"]) - 0.05
		ev._update_visitor(0.05)
		ev._keep_saved()


func test_the_trolley_halts_and_a_push_sends_it_on() -> void:
	var a: Array = _passer("runaway_trolley")
	var ev: Director = a[1]
	var v: EventVisitor = a[2]
	assert_false(v.can_use())
	_wait(ev, 20.0)
	assert_true(v.can_use(), "it came to a halt and waits")
	var at: float = v.along
	assert_between(at, 9.0, 13.0)
	(a[0] as FakeWorld).patch.global_position = v.global_position + Vector3(0, 0, -1.8)
	assert_true((a[0] as FakeWorld).interactables.try_use((a[0] as FakeWorld).patch.global_position))
	ev._update_visitor(0.05)
	assert_true(ev.active.is_empty())
	assert_eq(int(WorldEvents.persist_state()["done"]["runaway_trolley"]), 1)
	assert_ne(ev._thought, "", "Lumi has a thought about it")
	for i: int in 200:
		v.step(0.05)
	assert_gt(v.along, at + 5.0, "it rolled on, away from him")
	assert_false(v.can_use())


func test_the_trolley_stops_short_of_lumi() -> void:
	var a: Array = _passer("runaway_trolley")
	(a[0] as FakeWorld).patch.global_position = _beside(4, -5)
	_wait(a[1], 12.0)
	assert_true((a[2] as EventVisitor).can_use())
	assert_gt((a[2] as EventVisitor).global_position.distance_to(_beside(4, -5)), 0.9)


func test_the_ducks_pass_and_lumi_may_join() -> void:
	var a: Array = _passer("duck_parade")
	var ev: Director = a[1]
	_wait(ev, 60.0)
	assert_true(ev.active.is_empty(), "they went their way")
	assert_false((WorldEvents.persist_state()["done"] as Dictionary).has("duck_parade"), "nothing counted, nothing lost")
	assert_eq(ev._thought, "")
	a = _passer("duck_parade")
	ev = a[1]
	var ducks: EventVisitor = a[2]
	for i: int in 400:
		if ev.active.is_empty():
			break
		var last: Vector3 = ducks.get("_pos")[-1]
		(a[0] as FakeWorld).patch.global_position = last - ducks.ahead(last.normalized()) * 1.5
		_wait(ev, 0.05)
	assert_eq(int(WorldEvents.persist_state()["done"].get("duck_parade", 0)), 1, "the last duckling")


func test_the_ducks_go_round_somebody_in_the_way() -> void:
	var a: Array = _passer("duck_parade")
	(a[0] as FakeWorld).patch.global_position = _beside(4, 0)
	_wait(a[1], 90.0)
	assert_true((a[1] as Director).active.is_empty(), "they got past him")


func test_robots_wait_for_the_ducks() -> void:
	var w: FakeWorld = _world(1)
	var crew: SphereCrew = w.fleet.crew
	_run(crew, null, 1.0)
	var ev: Director = _director(w)
	var bot: SphereBot = crew.robots()[0]["bot"]
	var u: Vector3 = bot.dir
	var side: Vector3 = SphereMath.any_perpendicular(u)
	var on := func(m: float) -> Vector3: return (bot.global_position + side * 3.0 + side.cross(u) * m).normalized() * bot.global_position.length()
	var v: EventVisitor = EventVisitor.make("duck_parade")
	ev.add_child(v)
	v.setup(ev, WorldEvents.def("duck_parade")["walk"], on.call(-3.0), on.call(12.0), 0.0, 0)
	v.global_position = Vector3.ZERO
	v.step(0.05)
	# The director's flat test ground is another radius; put the ducks where the robot sees them.
	var row: Array[Vector3] = [on.call(0.0)]
	v.set("_pos", row)
	v.set("_crew_t", 0.0)
	v.call("_make_way", 0.05)
	assert_true(crew.is_held(crew.robots()[0]))


func test_the_balloon_goes_up_at_a_touch() -> void:
	var a: Array = _passer("lost_balloon")
	var ev: Director = a[1]
	var v: EventVisitor = a[2]
	_wait(ev, 2.0)
	assert_false(ev.active.is_empty())
	(a[0] as FakeWorld).patch.global_position = v.global_position.normalized() * R + Vector3(0.4, 0, 0)
	_wait(ev, 0.1)
	assert_true(ev.active.is_empty())
	assert_eq(int(WorldEvents.persist_state()["done"]["lost_balloon"]), 1)
	var h: float = v.global_position.length()
	for i: int in 100:
		v.step(0.05)
	assert_gt(v.global_position.length(), h + 3.0)


func test_a_passer_by_is_where_it_was_after_a_load() -> void:
	var toasts: Array = []
	var hear := func(text: String, _kind: String = "") -> void: toasts.append(text)
	EventBus.toast.connect(hear)
	for id: String in ["runaway_trolley", "duck_parade", "lost_balloon"]:
		var a: Array = _passer(id)
		var ev: Director = a[1]
		_wait(ev, 5.0)
		var along: float = float(ev.active["along"])
		var pos: Vector3 = ev.active["pos"]
		ev = _reload(a[0], ev)
		toasts.clear()
		ev._process(0.01)
		assert_eq(str(ev.active.get("id", "")), id)
		assert_almost_eq(float(ev.active["along"]), along, 0.2, id)
		assert_lt((ev.active["pos"] as Vector3).distance_to(pos), 0.6, id)
		assert_eq(toasts.size(), 0, id)
		ev.cancel()
		GameState.flags.erase("events")
	EventBus.toast.disconnect(hear)


func test_lumi_far_away_ends_it() -> void:
	var a: Array = _passer("duck_parade")
	(a[0] as FakeWorld).patch.global_position = _beside(400, 0)
	_wait(a[1], 0.1)
	assert_true((a[1] as Director).active.is_empty())


# --- Finding a line ------------------------------------------------------------------------------

func test_the_longest_clear_stretch() -> void:
	assert_eq(WorldEvents._longest(-5, 5, func(t: int) -> bool: return t != 0 and t != 4), Vector2i(-5, -1))
	assert_eq(WorldEvents._longest(0, 6, func(_t: int) -> bool: return true), Vector2i(0, 6))
	assert_eq(WorldEvents._longest(0, 6, func(_t: int) -> bool: return false), Vector2i.ZERO)
	assert_false(WorldEvents._swept({Vector2i(2, 3): true}, Vector2(1.6, 3.4)))
	assert_true(WorldEvents._swept({Vector2i(2, 3): true}, Vector2(4.1, 3.4)))


func test_the_ducks_have_legs() -> void:
	for young: bool in [false, true]:
		var m: Mesh = EventProps.duck_mesh(young)
		assert_gt(m.get_faces().size(), FaunaModels.mesh("duck").get_faces().size(), "legs on top of the swimming duck")
		assert_almost_eq(m.get_aabb().position.y, 0.0, 0.01, "standing on its feet")
