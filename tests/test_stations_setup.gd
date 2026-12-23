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


## On the round world the CD Player stands on a tilted spot far from y = 0. Bought, it dropped to
## "y = 0" and left its spot until the next load.
func test_a_bought_cd_player_lands_on_its_own_spot() -> void:
	var r := Radio.new()
	add_child_autofree(r)
	var up: Vector3 = Vector3(0.3, 0.5, -0.8).normalized()
	var rest := Vector3(0.3, 0.5, -0.8).normalized() * 1500.0
	r.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), rest)
	r.set_built(true, true)
	assert_almost_eq((r.position - rest).dot(up), 1.4, 0.01, "it starts 1.4 m above its spot, along the spot's up")
	await wait_seconds(0.7)
	assert_lt(r.position.distance_to(rest), 0.01, "and comes to rest on the spot (%s m off)" % str(r.position.distance_to(rest)))


## An unbuilt Locker was an invisible wall on its spot: its collider is on only once it stands.
func test_an_unbuilt_locker_is_not_a_wall() -> void:
	var had: Dictionary = GameState.world.duplicate(true)
	var w := Node3D.new()
	add_child_autofree(w)
	var lk := LockerCabinet.new()
	w.add_child(lk)
	lk.setup(w)
	await wait_physics_frames(2)
	var shapes: Array[Node] = lk.find_children("*", "CollisionShape3D", true, false)
	assert_gt(shapes.size(), 0, "the Locker has a collider")
	if not LockerCabinet.is_built():
		assert_false(lk.visible)
		for c: Node in shapes:
			assert_true((c as CollisionShape3D).disabled, "not built: nothing to walk into")
	# FIXED_Y stands along the planet's axis: on the round world the sign lay on its side in the roof.
	assert_eq((lk.get_node("LockerSign") as Label3D).billboard, BaseMaterial3D.BILLBOARD_ENABLED)
	lk._show(true)
	await wait_physics_frames(2)
	for c: Node in shapes:
		assert_false((c as CollisionShape3D).disabled, "built: it is solid")
	GameState.world = had


## Every far base's chain asks for its own Bot Bay and a first robot before the wake: no base is
## restored without a crew of its own.
func test_every_far_base_asks_for_a_bot_bay_and_a_robot_before_the_wake() -> void:
	for e: Dictionary in HubPlan.entries("verdance"):
		var s: int = int(e["site"])
		if HubPlan.is_home("verdance", s):
			continue
		var ch: Array = HubPlan.chain("verdance", s)
		var ids: Array = ch.map(func(d: Dictionary) -> String: return str(d["do"]) + (":" + str(d["id"]) if d.has("id") else ""))
		var bench: int = ids.find("build:bench")
		var bay: int = ids.find("build:bot_bay")
		var robot: int = ids.find("robot")
		var wake: int = ids.find("wake")
		assert_true(bench >= 0 and bay > bench and robot > bay and wake > robot, "base %d: bench, Bot Bay, a robot, then the wake (%s)" % [s, str(ids)])
		assert_gte(int((ch[robot] as Dictionary).get("count", 0)), 1)

## [playtest] A far base's Bot Bay outlives a save. SliceOrbit.save_world rebuilds GameState.orbit
## and carries over only SliceOrbit.kept_keys: without "bot_bays" the arc bot paid for Gantry
## Works' Bot Bay again at every autosave (once a minute) and the base's chain never moved on.
func test_a_far_bot_bay_survives_a_save() -> void:
	BotBay.mark_built("7")
	assert_true(FarYard.is_built(7, "bot_bay"), "base 7's Bot Bay is built")
	GameState.orbit = {"schema": 1}.merged(SliceOrbit.kept_keys(GameState.orbit))  # what save_world writes
	assert_true(BotBay.built("7"), "still built after a save")
	assert_true(FarYard.is_built(7, "bot_bay"), "the base's build step stays done after a save")
