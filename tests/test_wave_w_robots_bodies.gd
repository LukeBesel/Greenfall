extends GutTest
## Who gets a body when a crew is past SphereCrew.max_near: the robots nearest Lumi.

const HOME := 100

var _g: SphereGrid


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)


## A clean world without a lake: every robot stands idle where it was put.
func _crew(most: int) -> SphereCrew:
	var cells := SphereCells.new(_g.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	cells.refresh_all()
	var surface := SphereSurface.new(_g.radius_m)
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.max_near = most
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	crew.focus = lumi
	_walk(crew, 0.0)
	return crew


## The unit direction `metres` along one road out of the base.
func _road(metres: float) -> Vector3:
	var up: Vector3 = _g.centers[HOME]
	return SphereMath.advance(up, SphereGrid.frame(up).x, metres / _g.radius_m)[0]


func _walk(crew: SphereCrew, metres: float) -> void:
	crew.focus.global_position = crew.surface.ground(_road(metres))


func _put(crew: SphereCrew, metres: float) -> Dictionary:
	var dir := _road(metres)
	return crew.spawn("scoopie", 0, _g.cell_at(dir), HOME, "", "", dir)


func _run(crew: SphereCrew, seconds: float, dt: float = 0.1) -> void:
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)


func test_a_robot_hired_beside_lumi_has_a_body_when_every_body_is_taken() -> void:
	var crew := _crew(3)
	var near := _put(crew, 120.0)
	var mid := _put(crew, 160.0)
	var far := _put(crew, 200.0)
	assert_eq(crew.near_count(), 3)
	var hired := _put(crew, 6.0)
	assert_not_null(hired["bot"], "the new robot can be seen")
	assert_null(far["bot"], "the farthest one gave its body up")
	assert_not_null(near["bot"])
	assert_not_null(mid["bot"])
	assert_eq(crew.near_count(), 3, "still within the budget")
	assert_eq(crew.near_units().size(), 3)


func test_bodies_follow_lumi_to_the_robots_beside_her() -> void:
	var crew := _crew(3)
	var here: Array[Dictionary] = [_put(crew, 5.0), _put(crew, 20.0), _put(crew, 35.0)]
	var there: Array[Dictionary] = [_put(crew, 185.0), _put(crew, 200.0), _put(crew, 215.0)]
	_run(crew, 2.0)
	for u: Dictionary in here:
		assert_not_null(u["bot"])
	for u: Dictionary in there:
		assert_null(u["bot"])
	_walk(crew, 200.0)
	_run(crew, 3.0)
	for u: Dictionary in there:
		assert_not_null(u["bot"], "%.0f m from Lumi" % crew._focus_dist(crew.unit_dir(u)))
	for u: Dictionary in here:
		assert_null(u["bot"])
	assert_eq(crew.near_count(), 3)


func test_no_robot_vanishes_close_to_lumi_while_she_walks() -> void:
	var crew := _crew(2)
	var behind := _put(crew, 10.0)
	var mid := _put(crew, 30.0)
	var ahead := _put(crew, 45.0)
	assert_null(ahead["bot"])
	_walk(crew, 75.0)
	_run(crew, 3.0)
	assert_not_null(behind["bot"], "65 m away it is still in plain sight")
	assert_not_null(mid["bot"])
	assert_null(ahead["bot"])
	_walk(crew, 95.0)
	_run(crew, 3.0)
	assert_null(behind["bot"], "85 m away it may go")
	assert_not_null(mid["bot"])
	assert_not_null(ahead["bot"])
	assert_eq(crew.near_count(), 2)


func test_a_hired_robot_has_a_body_also_in_a_tight_crowd() -> void:
	var crew := _crew(2)
	_put(crew, 20.0)
	var far := _put(crew, 50.0)
	var hired := _put(crew, 6.0)
	assert_not_null(hired["bot"])
	assert_null(far["bot"])
	assert_eq(crew.near_count(), 2)


func test_the_robot_that_waits_for_help_can_be_seen() -> void:
	var crew := _crew(2)
	_walk(crew, 170.0)
	_put(crew, 160.0)
	_put(crew, 180.0)
	var stuck := _put(crew, 5.0)
	assert_null(stuck["bot"])
	crew.rescue = stuck
	_walk(crew, 45.0)
	crew.tick(0.1)
	assert_not_null(stuck["bot"], "Lumi is told to walk to it")
	assert_eq(crew.near_count(), 2)


func test_two_robots_about_as_far_away_do_not_trade_a_body_back_and_forth() -> void:
	var crew := _crew(1)
	var first := _put(crew, -120.0)
	var second := _put(crew, 110.0)
	var body: Variant = first["bot"]
	assert_not_null(body)
	_run(crew, 5.0)
	assert_same(first["bot"], body)
	assert_null(second["bot"])


func test_a_crew_without_bodies_stays_without() -> void:
	var crew := _crew(0)
	for i: int in 4:
		_put(crew, 5.0 + 20.0 * i)
	_run(crew, 2.0)
	assert_eq(crew.near_count(), 0)
