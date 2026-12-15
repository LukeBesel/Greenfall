extends GutTest
## [yard-obstacles] Home-yard builds made after load (Bot Fabricator, telescope, lamps, radio) must
## become robot obstacles at once: YardSite notices its solids changed and asks OrbitCrews to
## re-measure the home site (OrbitCrews.refresh_site), as FarYard._block does for far yards.

var _g5: SphereGrid
var _t5: SphereTerrain


class FakeCrews:
	extends Node
	var calls: Array = []
	func refresh_site(p: Node) -> void:
		calls.append(p)


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func _crew() -> SphereCrew:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	return crew


## A site prefab on cell 100 holding one machine whose collider starts off (not built yet).
func _site(crew: SphereCrew) -> Array:
	var p := SitePrefab.new()
	add_child_autofree(p)
	var at: Vector3 = crew.surface.ground(_g5.centers[100])
	p.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, at.normalized())), at)
	var b := StaticBody3D.new()
	p.add_child(b)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 3, 3)
	cs.shape = box
	cs.position = Vector3(0, 1.5, 0)
	cs.disabled = true
	b.add_child(cs)
	return [p, cs]


func test_refresh_site_picks_up_a_machine_built_after_load() -> void:
	var crew := _crew()
	var s: Array = _site(crew)
	var p: SitePrefab = s[0]
	var cs: CollisionShape3D = s[1]
	var sm := SiteManager.new()
	autofree(sm)
	sm.prefabs = [p]
	var oc := OrbitCrews.new()
	autofree(oc)
	oc.crew = crew
	oc._sm = sm
	oc.refresh_site(p)
	assert_false(crew._site_obs.has("site0"), "nothing built yet: no obstacle")
	cs.disabled = false  # YardSite._show(model, true) after the build
	oc.refresh_site(p)
	assert_true(crew._site_obs.has("site0"), "the newly built machine is an obstacle without a reload")
	assert_gt((crew._site_obs.get("site0", []) as Array).size(), 0)
	assert_gt(crew.blocked.size(), 0, "its cells are blocked for routes")


func test_refresh_site_ignores_unknown_sites() -> void:
	var crew := _crew()
	var p: SitePrefab = _site(crew)[0]
	var sm := SiteManager.new()
	autofree(sm)
	var oc := OrbitCrews.new()
	autofree(oc)
	oc.crew = crew
	oc._sm = sm
	oc.refresh_site(p)
	assert_true(crew._site_obs.is_empty())


func test_yard_site_tells_the_crews_when_its_solids_change() -> void:
	var world := Node3D.new()
	add_child_autofree(world)
	var fake := FakeCrews.new()
	fake.name = "Crews"
	world.add_child(fake)
	var y := YardSite.new()
	autofree(y)
	y.world = world
	y.prefab = SitePrefab.new()
	autofree(y.prefab)
	var radio := Node3D.new()
	radio.visible = false
	autofree(radio)
	y._radio = radio
	var before: String = y.solid_signature()
	YardSite._show(radio, true)
	assert_ne(y.solid_signature(), before, "a shown model changes the signature")
	y._refresh_crew()
	assert_eq(fake.calls.size(), 1)
	assert_eq(fake.calls[0], y.prefab)


## Sample the actual construction transforms on a tilted site. A refresh
## during any one frame can define the crew's routes until the next load.
func test_machine_rise_keeps_full_robot_footprint() -> void:
	var crew := _crew()
	var site: SitePrefab = _site(crew)[0]
	var scope := Telescope.new()
	site.add_child(scope)
	scope._spawn(false)
	var depot := Depot.new()
	site.add_child(depot)
	var tank := Node3D.new()
	site.add_child(tank)
	var net := WaterNet.new()
	autofree(net)
	net._build_tank(tank)
	for model: Node3D in [scope._model, depot._chute, tank]:
		var full := SphereObstacles.circles(model, crew.surface)
		assert_false(full.is_empty(), model.name)
		for height: float in [0.02, 0.05, 0.24, 0.5, 1.08]:
			model.scale = Vector3(1.0, height, 1.0)
			var current := SphereObstacles.circles(model, crew.surface)
			assert_eq(current.size(), full.size(), "%s at %s" % [model.name, height])
			for i: int in mini(current.size(), full.size()):
				assert_true((current[i][0] as Vector3).is_equal_approx(full[i][0]))
				assert_almost_eq(float(current[i][1]), float(full[i][1]), 0.001)
		model.scale = Vector3.ONE


func _drive_case(crew: SphereCrew, kind: String) -> SphereBot:
	crew.set_process(false)
	var unit := crew.spawn(kind, 0, 100)
	if unit.bot == null:
		crew._promote(unit)
	var bot: SphereBot = unit.bot
	bot.set_process(false)
	var start := bot.dir
	var heading := SphereMath.any_perpendicular(start)
	var obstacle: Vector3 = SphereMath.advance(start, heading, 9.0 / crew.surface.radius)[0]
	var end: Vector3 = SphereMath.advance(start, heading, 18.0 / crew.surface.radius)[0]
	crew.swarm.obstacles = [[obstacle, 1.3]]
	bot.heading = heading
	bot.go_via([end])
	unit.mode = "go"
	crew._yard_drive.update(crew)
	assert_gte(crew._yard_drive._task, 0)
	return bot


func _finish_drive(crew: SphereCrew) -> void:
	var task: int = crew._yard_drive._task
	var deadline := Time.get_ticks_msec() + 5000
	while task >= 0 and not WorkerThreadPool.is_task_completed(task) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	crew._yard_drive.update(crew)
	assert_eq(crew._yard_drive._task, -1)


func test_visible_crew_drives_around_a_machine_without_changing_destination() -> void:
	for kind: String in ["scoopie", "haulbug", "scrap_cutter"]:
		var crew := _crew()
		var bot := _drive_case(crew, kind)
		var end := bot.goal
		await _finish_drive(crew)
		assert_false(bot.path.is_empty(), kind)
		if not bot.path.is_empty():
			assert_eq(bot.path.back(), end)
		var separation := INF
		for frame: int in 1800:
			if not bot.has_goal():
				break
			crew._think(crew.units[0], 1.0 / 60.0)
			bot.step(1.0 / 60.0)
			separation = minf(separation, bot.dir.angle_to(crew.swarm.obstacles[0][0]) * crew.surface.radius)
		assert_gt(separation, 1.3 + bot.body_radius, kind)
		assert_false(bot.has_goal(), kind)
		assert_lt(bot.dir.angle_to(end) * crew.surface.radius, 2.6, kind)


func test_detour_ignores_old_job_changed_buildings_water_and_moved_robot() -> void:
	for fault: String in ["job", "build", "water", "moved", "demoted"]:
		var crew := _crew()
		var bot := _drive_case(crew, "haulbug")
		match fault:
			"job": bot.goal = _g5.centers[300]
			"build": crew.set_obstacles("new", [[bot.goal, 1.0]])
			"water": crew.cells.state.fill(5)
			"moved": bot.dir = _g5.centers[300]
			"demoted":
				crew._demote(crew.units[0])
				await _finish_drive(crew)
				assert_null(crew.units[0].bot)
				continue
		var original := bot.goal
		await _finish_drive(crew)
		assert_eq(bot.goal, original, fault)
		assert_true(bot.path.is_empty(), fault)


func test_yard_search_serializes_two_orders_and_releases_work_on_exit() -> void:
	var crew := _crew()
	var first := _drive_case(crew, "scoopie")
	var original_task := crew._yard_drive._task
	var unit := crew.spawn("haulbug", 0, 100)
	if not unit.bot:
		crew._promote(unit)
	var second: SphereBot = unit.bot
	second.set_process(false)
	second.dir = first.goal
	second.go_via([first.dir])
	unit.mode = "to_depot"
	var drive := crew._yard_drive
	assert_eq(drive._task, original_task)
	await _finish_drive(crew)
	assert_false(first.path.is_empty())
	assert_true(second.path.is_empty())
	drive.update(crew)
	assert_eq(drive._owner, second.get_instance_id())
	assert_gte(drive._task, 0)
	crew.get_parent().remove_child(crew)
	assert_eq(drive._task, -1)
	assert_null(drive._job)
