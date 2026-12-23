extends GutTest
## A new robot looks left and right on the spot. Given another job in the middle of that it stops.

const HOME := 100

var _g: SphereGrid


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)


func _crew() -> SphereCrew:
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
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[HOME])
	crew.focus = lumi
	return crew


func _run(crew: SphereCrew, u: Dictionary, seconds: float) -> void:
	for i: int in int(seconds / 0.1):
		crew.tick(0.1)
		(u["bot"] as SphereBot).step(0.1)


func test_a_new_multibot_given_another_job_does_not_go_on_spinning() -> void:
	var crew := _crew()
	var u := crew.spawn("multibot", 0, HOME)
	var bot: SphereBot = u["bot"]
	assert_not_null(bot)
	crew.greet(u)
	_run(crew, u, 2.2)
	assert_eq(str(u["mode"]), "hello")
	assert_gt(absf(bot.look_turn), 0.1, "it is looking round")
	assert_eq(crew.set_job(u, "haul"), "")
	_run(crew, u, 1.0)
	assert_eq(str(u["mode"]), "idle", "no bales to carry: it stands")
	var before := bot.heading
	_run(crew, u, 1.0)
	assert_lt(before.angle_to(bot.heading), 0.02, "it stands still")


func test_a_new_robot_still_looks_round() -> void:
	var crew := _crew()
	var u := crew.spawn("scoopie", 0, HOME)
	crew.greet(u)
	_run(crew, u, 1.7)
	var bot: SphereBot = u["bot"]
	var before := bot.heading
	_run(crew, u, 0.8)
	assert_eq(str(u["mode"]), "hello")
	assert_gt(before.angle_to(bot.heading), 0.2)
