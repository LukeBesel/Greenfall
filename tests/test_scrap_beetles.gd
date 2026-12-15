extends GutTest

const Beetles := preload("res://planet/sites/scrap_beetles.gd")


func test_beetle_reward_is_once_per_cell_even_on_continue() -> void:
	var flags := {}
	assert_false(Beetles.claim(flags, -1))
	assert_true(Beetles.claim(flags, 173))
	assert_false(Beetles.claim(flags, 173))
	var restored: Dictionary = JSON.parse_string(JSON.stringify(flags))
	assert_false(Beetles.claim(restored, 173))
	assert_true(Beetles.claim(restored, 174))


func test_toss_uses_local_up_and_aim_cone() -> void:
	var a := Vector3(1000, 0, 0)
	var b := Vector3(1000, 0, -12)
	assert_true(Beetles.in_reach(b - a, Vector3.FORWARD))
	assert_false(Beetles.in_reach(b - a, Vector3.BACK))
	assert_false(Beetles.in_reach((b - a) * 2, Vector3.FORWARD))
	assert_eq(Beetles.arc(a, b, Vector3.RIGHT, 0), a)
	assert_gt(Beetles.arc(a, b, Vector3.RIGHT, 0.5).x, a.x)
	assert_eq(Beetles.arc(a, b, Vector3.RIGHT, 1), b)


func test_clear_resets_inflight_tin_and_body() -> void:
	var bugs := Beetles.new()
	add_child_autofree(bugs)
	bugs.set_physics_process(false)
	bugs._model()
	assert_eq(bugs._legs.size(), 6)
	bugs._tin.show()
	bugs.cell = 3
	bugs.hits = 1
	bugs._flight = 0.3
	bugs._clear()
	assert_false(bugs._tin.visible)
	assert_false(bugs.visible)
	assert_eq(bugs.cell, -1)
	assert_eq(bugs.hits, 0)
	assert_lt(bugs._flight, 0.0)


func test_only_dirty_open_country_can_spawn_a_beetle() -> void:
	var bugs := Beetles.new()
	add_child_autofree(bugs)
	bugs.set_physics_process(false)
	bugs.lumi = Patch.new()
	add_child_autofree(bugs.lumi)
	bugs.lumi.set_physics_process(false)
	bugs.sites = autofree(OrbitSites.new())
	bugs.sites.sm = autofree(SiteManager.new())
	bugs.sites.so = autofree(SliceOrbit.new())
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	bugs.sites.so.globe = globe
	globe.grid = SphereGrid.for_freq(16)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.terrain = SphereTerrain.new(globe.grid)
	var yard := globe.terrain.ground(globe.grid.centers[0])
	bugs.sites.sm.sites.append({"transform": Transform3D(Basis.IDENTITY, yard)})
	bugs.lumi.global_position = yard
	bugs._find()
	assert_eq(bugs.cell, -1, "never on a base")
	for i: int in range(0, globe.grid.cell_count(), 31):
		bugs.lumi.global_position = globe.terrain.ground(globe.grid.centers[i])
		bugs._find()
		if bugs.cell >= 0:
			break
	assert_gte(bugs.cell, 0, "at least one real survey cell qualifies")
	assert_gte(bugs.global_position.distance_to(yard), Beetles.MIN_YARD_M)
	globe.cells.state.fill(1)
	if bugs.cell >= 0:
		bugs._clear()
	bugs._find()
	assert_eq(bugs.cell, -1, "restoration clears encounters")
