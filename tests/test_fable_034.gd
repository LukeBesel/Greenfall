extends GutTest
## [f034] The way out of a footprint that has grown over a robot (systems/fable/f034/safe_exit.gd)
## against what the crew does today (the real SphereCrew._free_spot and its eviction).
## docs/fable/F034.md has the numbers.

const SafeExit := preload("res://systems/fable/f034/safe_exit.gd")
const FootprintRoute := preload("res://systems/fable/f031/footprint_route.gd")

var _g5: SphereGrid
var _t5: SphereTerrain
var _plane: FootprintRoute
var _r: float


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)
	_r = _g5.radius_m
	_plane = FootprintRoute.new(_g5.centers[100], _r)


func _at(x: float, y: float) -> Vector3:
	return _plane.to_dir(Vector2(x, y))


func _crew(circles: Array) -> SphereCrew:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_r)
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.swarm.obstacles = circles
	return crew


func _clear(p: Vector3, circles: Array) -> float:
	return SphereObstacles.swept_clearance(p, p, circles, _r)


## Cut off from the yard beyond doubt: no way for the body, nor for one 10 cm slimmer (a gap
## within the planner's grid step of the body's width is not counted against either side).
func _cut_off(planner: FootprintRoute, q: Vector3, anchor: Vector3, body: float) -> bool:
	return not planner.reachable(q, anchor, body) and not planner.reachable(q, anchor, body - 0.1)


func test_a_robot_already_clear_is_left_alone() -> void:
	var r: Dictionary = SafeExit.new(_r).find(_at(5, 0), 0.45, [[_at(0, 0), 1.75]])
	assert_false(r["trapped"])
	assert_eq(r["spot"], _at(5, 0))
	assert_eq(float(r["moved_m"]), 0.0)


func test_just_inside_an_edge_it_steps_out_not_three_metres_off() -> void:
	# The telescope's drum (r 1.75) lands with a Scoopie 30 cm inside its edge.
	var drum: Array = [[_at(0, 0), 1.75]]
	var at: Vector3 = _at(1.45, 0)
	var crew := _crew(drum)
	var old: Vector3 = crew._free_spot(at)
	var old_m: float = at.angle_to(old) * _r
	var r: Dictionary = SafeExit.new(_r).find(at, 0.35, drum)
	assert_true(r["trapped"])
	assert_true(r["ok"])
	assert_almost_eq(float(r["moved_m"]), 0.3 + 0.35 + 0.04, 0.02, "edge + body: 0.69 m")
	assert_gte(_clear(r["spot"], drum), 0.35, "the whole body is out")
	assert_gte(old_m, 2.99, "today: %.1f m, the first ring" % old_m)
	gut.p("30 cm inside a 1.75 m drum: today's spot is %.2f m away, the safe exit %.2f m" % [old_m, r["moved_m"]])


func test_it_does_not_leave_through_the_station_next_door() -> void:
	# Two machines 1.0 m apart (too narrow for a Haul Bug, 0.9 m, to stand between with slack on
	# both... it fits a 0.35 m Scoopie only). The robot is inside A on the side facing B.
	var a: Array = [_at(0, 0), 2.0]
	var b: Array = [_at(4.6, 0), 2.0]  # faces 0.6 m apart
	var both: Array = [a, b]
	var at: Vector3 = _at(1.7, 0)
	var r: Dictionary = SafeExit.new(_r).find(at, 0.45, both)
	assert_true(r["ok"])
	assert_gte(_clear(r["spot"], both), 0.45)
	assert_gte(SphereObstacles.swept_clearance(at, r["spot"], [b], _r), 0.45, "the line out never comes within a body of B")
	assert_lt(_plane.to_plane(r["spot"]).x, 2.7, "it leaves round A's own edge, not across B")
	# Today: where does the first free ring spot lie, and what does the jump pass through?
	var crew := _crew(both)
	var old: Vector3 = crew._free_spot(at)
	gut.p("between two stations: today's spot %s (clear %.2f m, line clears B by %.2f m), safe exit %s moved %.2f m" % [
		_plane.to_plane(old).snappedf(0.01), _clear(old, both), SphereObstacles.swept_clearance(at, old, [b], _r), _plane.to_plane(r["spot"]).snappedf(0.01), r["moved_m"]])


func test_it_does_not_step_into_a_walled_pocket() -> void:
	# A ring of posts round a 2 m yard beside the machine: clear ground inside, no way out of it.
	var circles: Array = [[_at(0, 0), 2.0]]
	for k: int in 24:
		var p := Vector2(4.4, 0) + Vector2.from_angle(TAU * k / 24.0) * 2.3
		if p.distance_to(Vector2.ZERO) > 2.3:
			circles.append([_at(p.x, p.y), 0.4])
	var at: Vector3 = _at(1.75, 0)
	var anchor: Vector3 = _at(-12, 0)
	var free: Dictionary = SafeExit.new(_r).find(at, 0.35, circles)
	assert_true(free["ok"])
	assert_gt(_plane.to_plane(free["spot"]).x, 2.0, "without an anchor the nearest clear ground is the pocket")
	var r: Dictionary = SafeExit.new(_r).find(at, 0.35, circles, anchor)
	assert_true(r["ok"], "with one, a way out that leads to the yard")
	var way: Dictionary = FootprintRoute.new(at, _r).plan(r["spot"], anchor, 0.35)  # empty planner: only the shape of the answer
	assert_true(way["ok"])
	var planner := FootprintRoute.new(at, _r)
	planner.set_circles("all", circles)
	assert_true(planner.reachable(r["spot"], anchor, 0.35), "the chosen spot reaches the anchor round the real obstacles")
	assert_false(planner.reachable(free["spot"], anchor, 0.35), "the pocket spot does not")


func test_water_and_distance_are_refused_not_guessed() -> void:
	var drum: Array = [[_at(0, 0), 1.75]]
	var at: Vector3 = _at(1.45, 0)
	var east_wet: Callable = func(d: Vector3) -> bool: return _plane.to_plane(d).x < 1.0
	var r: Dictionary = SafeExit.new(_r).find(at, 0.35, drum, Vector3.ZERO, east_wet)
	assert_true(r["ok"])
	assert_lt(_plane.to_plane(r["spot"]).x, 1.0, "the dry side, though the wet edge is nearer")
	var huge: Array = [[_at(0, 0), 30.0]]
	var lost: Dictionary = SafeExit.new(_r).find(_at(0, 0), 0.35, huge)
	assert_true(lost["trapped"])
	assert_false(lost["ok"], "30 m inside a footprint: said, not solved by a jump")
	assert_eq(lost["spot"], _at(0, 0))


func test_a_crowded_yard_against_todays_eviction() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 34
	var town: Array = []
	while town.size() < 320:
		var p := Vector2(rng.randf_range(-45, 45), rng.randf_range(-45, 45))
		if p.length() > 6.0:
			town.append([_at(p.x, p.y), rng.randf_range(0.4, 2.6)])
	var crew := _crew(town)
	var anchor: Vector3 = _at(0, 0)
	var exit := SafeExit.new(_r)
	var planner := FootprintRoute.new(anchor, _r)
	planner.set_circles("all", town)
	var rows: Dictionary = {}
	for body: float in [0.35, 0.45, 0.65]:
		var old: Dictionary = {"n": 0, "moved": 0.0, "max": 0.0, "clip": 0, "inside": 0, "cross": 0, "pocket": 0}
		var new: Dictionary = {"n": 0, "moved": 0.0, "max": 0.0, "clip": 0, "inside": 0, "cross": 0, "pocket": 0, "refused": 0}
		var trials: int = 0
		while trials < 150:
			# A robot standing in a spot a machine has just grown over: inside one circle's edge band.
			var ob: Array = town[rng.randi() % town.size()]
			var at: Vector3 = SphereMath.advance(ob[0], SphereMath.any_perpendicular(ob[0]).rotated(ob[0], rng.randf() * TAU), rng.randf_range(0.2, 1.0) * float(ob[1]) / _r)[0]
			if not crew._inside_building(at):
				continue
			trials += 1
			var holding: Array = []
			var others: Array = []
			for o: Array in town:
				if at.angle_to(o[0]) * _r < float(o[1]) + body:
					holding.append(o)
				else:
					others.append(o)
			var q0: Vector3 = crew._free_spot(at)
			old["n"] += 1
			old["moved"] += at.angle_to(q0) * _r
			old["max"] = maxf(old["max"], at.angle_to(q0) * _r)
			old["inside"] += 1 if q0 == at else 0
			old["clip"] += 1 if _clear(q0, town) < body else 0
			old["cross"] += 1 if q0 != at and SphereObstacles.swept_clearance(at, q0, others, _r) < body else 0
			old["pocket"] += 1 if q0 != at and _cut_off(planner, q0, anchor, body) else 0
			var r: Dictionary = exit.find(at, body, town, anchor)
			if not bool(r["ok"]):
				new["refused"] += 1
				continue
			var q1: Vector3 = r["spot"]
			new["n"] += 1
			new["moved"] += float(r["moved_m"])
			new["max"] = maxf(new["max"], float(r["moved_m"]))
			new["clip"] += 1 if _clear(q1, town) < body else 0
			new["cross"] += 1 if SphereObstacles.swept_clearance(at, q1, others, _r) < body else 0
			new["pocket"] += 1 if _cut_off(planner, q1, anchor, body) else 0
		gut.p("body %.2f m, 150 trapped robots. today: mean move %.1f m (max %.1f), still inside %d, body in a wall %d, jump across another footprint %d, no way back to the yard %d" % [
			body, old["moved"] / old["n"], old["max"], old["inside"], old["clip"], old["cross"], old["pocket"]])
		gut.p("body %.2f m, safe exit: found %d (refused %d), mean move %.1f m (max %.1f), body in a wall %d, across another footprint %d, no way back %d" % [
			body, new["n"], new["refused"], new["moved"] / maxf(1.0, new["n"]), new["max"], new["clip"], new["cross"], new["pocket"]])
		assert_eq(int(new["clip"]), 0, "body %.2f: every exit clears the whole body" % body)
		assert_eq(int(new["cross"]), 0, "none crosses a footprint the robot was not in")
		assert_eq(int(new["pocket"]), 0, "none ends cut off from the yard")
		assert_gt(int(old["clip"]) + int(old["cross"]) + int(old["pocket"]), 0, "today's spot does at least one of those")
		assert_lt(float(new["moved"]) / maxf(1.0, new["n"]), float(old["moved"]) / old["n"], "and the safe exit is nearer on average")
		assert_lte(float(new["max"]), SafeExit.MAX_M)
		rows[body] = [old, new]
	assert_eq(SafeExit.recovery_s(SafeExit.MAX_M, 1.6), 7.5, "the slowest robot (1.6 m/s) is out within 7.5 s at worst")
