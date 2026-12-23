extends GutTest
## A robot with somewhere to go gets there: it is not walled in by the gentle snow of its own base,
## and it finds the way out of a corner it was pushed into.

var _grid: SphereGrid
var _land: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)
	_land = SphereTerrain.new(_grid, 7)


func _crew() -> SphereCrew:
	var surface := SphereSurface.new(_grid.radius_m)
	surface.height_fn = _land.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_grid, SphereCells.new(_grid.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.set_process(false)
	return crew


func _bot(crew: SphereCrew, kind: String) -> SphereBot:
	var u := crew.spawn(kind, 0, 100)
	if u.bot == null:
		crew._promote(u)
	(u.bot as SphereBot).set_process(false)
	return u.bot


func _at(crew: SphereCrew, from: Vector3, ahead: Vector3, x: float, z: float) -> Vector3:
	var r := crew.surface.radius
	return (from + ahead * z / r + ahead.cross(from).normalized() * x / r).normalized()


## A cup of wall pieces open to the back, the goal straight on behind it and the end of the way far off.
func test_a_robot_in_a_corner_finds_the_way_out(kind: String = use_parameters(["scoopie", "haulbug", "frost_plow"])) -> void:
	var crew := _crew()
	var bot := _bot(crew, kind)
	var start := bot.dir
	var ahead := SphereMath.any_perpendicular(start)
	var walls: Array = []
	for i: int in range(-6, 7):
		walls.append([_at(crew, start, ahead, i * 1.25, 5.0), 1.0])
	for i: int in 6:
		for side: float in [-7.5, 7.5]:
			walls.append([_at(crew, start, ahead, side, 5.0 - i * 1.25), 1.0])
	crew.swarm.obstacles = walls
	bot.heading = ahead
	var full := bot.speed
	var end := _at(crew, start, ahead, 0.0, 75.0)
	bot.go_via([_at(crew, start, ahead, 0.0, 16.0), end] as Array[Vector3])
	crew.units[0].mode = "go"
	var inside := 0
	var t := 0.0
	while bot.has_goal() and t < 170.0:
		t += 1.0 / 30.0
		crew._t += 1.0 / 30.0
		crew._think(crew.units[0], 1.0 / 30.0)
		bot.step(1.0 / 30.0)
		crew._yard_drive.update(crew)
		# The search is ready by the next step, however busy the computer is: the test's clock would
		# run on without it, and after eight seconds the crew gives the job up.
		while crew._yard_drive._task >= 0 and not WorkerThreadPool.is_task_completed(crew._yard_drive._task):
			OS.delay_usec(100)
		for w: Array in walls:
			inside += 1 if bot.dir.angle_to(w[0]) * crew.surface.radius < float(w[1]) - 0.3 else 0
	assert_lt(bot.dir.angle_to(end) * crew.surface.radius, 3.0, "%s arrives (%.0f s)" % [kind, t])
	assert_lt(t, 170.0)
	assert_eq(inside, 0, "and not through the wall")
	crew._think(crew.units[0], 1.0 / 30.0)
	assert_eq(bot.speed, full, "at its own speed again")
	assert_false(crew.units[0].has("way_out"))


## Rime's snow: a drift two metres high and 14 m wide is driven over, a bank as steep as a wall is not.
func test_gentle_ground_of_a_base_is_no_wall() -> void:
	var planet := PlanetCfg.current
	PlanetCfg.use_planet("rime")
	var surface := SphereSurface.new(2000.0)
	for wide: float in [14.0, 1.2]:
		var p := SitePrefab.new()
		p.planet_id = "rime"
		add_child_autofree(p)
		p.global_transform = Transform3D(Basis.IDENTITY, surface.ground(Vector3.UP))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = wide * 0.5
		cone.height = 2.0
		cone.rings = 0
		var mi := MeshInstance3D.new()
		mi.name = "SiteIce"
		mi.mesh = cone
		p.add_child(mi)
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = cone.create_trimesh_shape()
		b.add_child(cs)
		p.add_child(b)
		b.position.y = 1.0
		var walls := SphereObstacles.circles(p, surface)
		if wide > 5.0:
			assert_eq(walls.size(), 0, "a gentle drift")
		else:
			assert_gt(walls.size(), 0, "a steep bank")
		mi.name = "Shed"
		assert_gt(SphereObstacles.circles(p, surface).size(), 0, "a building of the same shape is a wall")
	PlanetCfg.use_planet(planet)
