extends GutTest
## Every base has its own setup and its own robots (owner, 8 Dec: "Make sure each station in the
## game has a full correct setup you build and start to create robot workers"). The played proof is
## tools/walk_stations.gd (--walk-stations).

var _g: SphereGrid
var _t: SphereTerrain
var _orbit: Dictionary
var _flags: Dictionary
var _active: String


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_orbit = GameState.orbit
	_flags = GameState.flags.duplicate(true)
	_active = HubPlan.active_planet
	GameState.orbit = {"schema": 1}
	HubPlan.active_planet = "verdance"


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.flags = _flags
	HubPlan.active_planet = _active
	HubPlan.reload()


func _far_hub() -> int:
	var best: int = 0
	var bd: float = 0.0
	for c: int in range(0, _g.cell_count(), 37):
		var d: float = _g.distance_m(100, c)
		if d > bd:
			bd = d
			best = c
	return best


func test_a_far_base_has_its_own_crew_spots() -> void:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var far: int = _far_hub()
	crew.hubs.append(100)
	crew.hubs.append(far)
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	var sf := SphereFleet.new()
	sf.crew = crew
	add_child_autofree(sf)
	var cap: int = sf.crew_cap()
	for k: int in cap:
		crew.spawn("scoopie", 0, 100, 100)
	assert_eq(sf.crew_size("clean"), cap, "at home: the home crew")
	assert_eq(sf.join_crew("scoopie"), "", "home's cleaning crew is full")
	lumi.global_position = surface.ground(_g.centers[far])
	assert_eq(sf.here_hub(), far, "Lumi is at the far base")
	assert_eq(sf.crew_size("clean"), 0, "the far base's crew spots are its own: none taken by home's robots")
	assert_eq(sf.join_crew("scoopie"), "clean", "a Scoopie can be built here")
	crew.spawn("scoopie", 0, far, far)
	assert_eq(sf.crew_size("clean"), 1)
	lumi.global_position = surface.ground(_g.centers[100])
	assert_eq(sf.crew_size("clean"), cap, "home's count is not changed by the far robot")
	assert_eq(sf.robot_total(), cap + 1, "the planet's total counts every base")


func test_a_far_bot_bay_brings_the_first_robot_plans() -> void:
	GameState.flags["research"] = {"done": [], "queue": [], "active": {}}
	assert_false(Research.robot_unlocked("scoopie"), "no plans before any Bot Bay")
	FarYard.mark_built(9, "bench")
	assert_false(Research.robot_unlocked("scoopie"), "the workbench does not bring them")
	FarYard.mark_built(9, "bot_bay")
	assert_true(Research.robot_unlocked("scoopie"), "a far base's Bot Bay can build its first robot")
