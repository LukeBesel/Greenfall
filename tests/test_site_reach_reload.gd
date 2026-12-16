extends GutTest
## Re-dressing an Ochre prefab replaces Content, but not the prefab or
## its anchor root. Force the change in the middle of a budgeted flood.

class WatchedSite extends SitePrefab:
	var after_audit: Callable
	var passes := 0

	func anchor_names() -> PackedStringArray:
		passes += 1
		if passes == 2 and after_audit.is_valid():
			after_audit.call()  # the flood ended, the separate spot search is starting
		return super.anchor_names()


var site: WatchedSite
var terrain: SphereTerrain
var _previous: Array
var _pad_at_change: Transform3D


func before_each() -> void:
	_previous = [SiteReach._tree, SiteReach._play_us, SiteReach._since, SiteReach.frames_yielded]
	SiteReach.play_budget(get_tree(), 0)
	var grid := SphereGrid.new()
	grid.radius_m = 1840.0
	terrain = SphereTerrain.new(grid)
	terrain.set_noise(0.0, 1.0, 0.0, 1.0)
	site = WatchedSite.new()
	site.planet_id = "ochre"
	site.position = Vector3.UP * terrain.R
	add_child_autofree(site)
	site.build()


func after_each() -> void:
	SiteReach._tree = _previous[0]
	SiteReach._play_us = _previous[1]
	SiteReach._since = _previous[2]
	SiteReach.frames_yielded = _previous[3]


func _box(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	body.position = at
	parent.add_child(body)


func _redress() -> void:
	_pad_at_change = site.anchor_local("rocket_pad")
	site.set_stage(2)


func _change_on_yield(action: Callable = Callable()) -> void:
	SiteReach.play_budget(get_tree(), 1)
	SiteReach._since = 0
	get_tree().process_frame.connect(func() -> void:
		SiteReach.play_budget(get_tree(), 0)
		if action.is_valid():
			action.call()
		else:
			_redress()
	, CONNECT_ONE_SHOT)


func test_replaced_collision_owner_cancels_the_old_flood() -> void:
	# A low slab remains in the physics space after the old model is gone.
	# The next ground ray must never ask a freed Content about this hit.
	var land := site.anchor_local("rocket_pad") * Vector3(4.5, 0.0, 3.0)
	_box(site, land - Vector3.UP * 0.05, Vector3(3.0, 0.1, 3.0))
	await get_tree().physics_frame
	var old := site.content
	_change_on_yield()
	var result := await SiteReach.audit(site, terrain, old)
	assert_true(SiteReach._alive(site))
	assert_false(is_instance_valid(old))
	assert_eq(site.stage, 2)
	assert_true(result.is_empty(), "an interrupted flood has no usable grid")


func test_whole_site_audit_also_discards_a_mixed_grid() -> void:
	var old := site.content
	_change_on_yield(func() -> void:
		site.content = Node3D.new()
		site.add_child(site.content)
	)
	var result := await SiteReach.audit(site, terrain)
	assert_true(SiteReach._alive(old), "even two live builds cannot share a grid")
	assert_ne(site.content, old)
	assert_true(result.is_empty())


func test_queued_collision_group_cancels_even_if_content_survives() -> void:
	var group := Node3D.new()
	site.content.add_child(group)
	_change_on_yield(group.queue_free)
	var result := await SiteReach.audit(site, terrain, group)
	assert_true(SiteReach._alive(site.content))
	assert_true(result.is_empty())


func _block_landing() -> void:
	var land := site.anchor_local("rocket_pad") * Vector3(4.5, 0.0, 3.0)
	_box(site.content, land + Vector3.UP * 1.5, Vector3(2.0, 3.0, 2.0))
	await get_tree().physics_frame
	assert_false(SiteReach.free_at(site, terrain, land, site.content))


func test_rebuild_during_anchor_search_never_exposes_the_old_pad_move() -> void:
	await _block_landing()
	var original := site.anchor_local("rocket_pad")
	site.set_anchor("locker", Vector3.ZERO)
	site.after_audit = _change_on_yield
	watch_signals(site)
	var moved := await SiteReach.fix_anchors(site, terrain)
	assert_eq(site.stage, 2)
	assert_eq(_pad_at_change, original, "a pending correction stays private")
	assert_eq(site.anchor_local("rocket_pad"), original, "the new content has no obstruction")
	assert_false(moved.has("rocket_pad"))
	assert_true(moved.has("locker"), "the replacement received its own complete pass")
	assert_signal_emit_count(site, "anchors_moved", 1)
	assert_signal_emitted_with_parameters(site, "anchors_moved", [moved])


func test_stable_build_still_moves_a_blocked_landing() -> void:
	await _block_landing()
	watch_signals(site)
	var moved := await SiteReach.fix_anchors(site, terrain)
	assert_true(moved.has("rocket_pad"))
	var land := site.anchor_local("rocket_pad") * Vector3(4.5, 0.0, 3.0)
	assert_true(SiteReach.free_at(site, terrain, land, site.content))
	assert_signal_emit_count(site, "anchors_moved", 1)


func test_rebuild_during_far_yard_search_discards_the_layout() -> void:
	site.after_audit = _change_on_yield
	var layout := await FarYard.prefab_layout(site, terrain)
	assert_eq(site.stage, 2)
	assert_true(layout.is_empty())


func test_rotated_pier_corrects_the_real_climb_out() -> void:
	site.anchor("rocket_pad").rotation.y = 0.7
	await _block_landing()
	var moved := await SiteReach.fix_anchors(site, terrain)
	assert_true(moved.has("rocket_pad"))
	var land := site.anchor_local("rocket_pad") * Vector3(4.5, 0.0, 3.0)
	assert_true(SiteReach.free_at(site, terrain, land, site.content))


func test_prefab_yard_reuses_the_same_walk_once_at_landing(
		dest: Array = use_parameters([["rime", 11], ["ochre", 5], ["ochre", 2], ["tidewell", 2], ["anvil", 1]])) -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var up := Vector3(0.3, 0.8, 0.2).normalized()
	var xf := Transform3D(SphereGrid.frame(up), up * terrain.R)
	var p := PlanetEnvs.build_site(root, {"planet": dest[0], "hub_index": dest[1], "transform": xf}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	await get_tree().physics_frame
	var walk := SiteReach.LandingWalk.new()
	var old: Variant = SiteReach._dbg
	SiteReach._dbg = {}
	await SiteReach.fix_anchors(p, terrain, walk)
	var anchor_queries := int(SiteReach._dbg.get("cells", 0))
	var separate := is_instance_valid(p.body)
	assert_eq(walk.grid_for(p, terrain).is_empty(), separate)
	SiteReach._dbg = {}
	var fast := await FarYard.prefab_layout(p, terrain, walk)
	var cells := int(SiteReach._dbg.get("cells", 0))
	SiteReach._dbg = old
	if separate:
		assert_eq(anchor_queries, 0, "skip the empty content audit")
	else:
		assert_eq(cells, 0, "the second layout search uses the existing flood")
	assert_false(fast.is_empty())
	SiteReach._dbg = {}
	var direct := await FarYard.prefab_layout(p, terrain)
	var queried := int(SiteReach._dbg.get("cells", 0))
	SiteReach._dbg = old
	assert_gt(queried, 0)
	print("[yard audit] %s %d: %d anchor queries, %d layout queries, %d fresh" % [dest[0], dest[1], anchor_queries, cells, queried])
	assert_eq(fast, direct, "exact same scale, bin and all build spots as a separate audit")
	if separate:
		assert_eq(cells, queried, "the generated body still needs a complete layout audit")
		var baseline := await SiteReach.audit(p, terrain, p.content)
		assert_eq(baseline.state, SiteReach._empty_anchor_grid(p.anchor_local("rocket_pad") * Vector3(4.5, 0, 3)).state)
		return
	assert_true(walk.grid_for(p, SphereTerrain.new(terrain.grid)).is_empty())
	root.position += Vector3.RIGHT
	assert_true(walk.grid_for(p, terrain).is_empty())
	root.transform = xf
	var pad := p.anchor("rocket_pad")
	var initial := pad.transform
	pad.position += Vector3.FORWARD
	assert_true(walk.grid_for(p, terrain).is_empty())
	pad.transform = initial
	assert_false(walk.grid_for(p, terrain).is_empty())
	_box(p, Vector3.ZERO, Vector3.ONE)
	assert_true(walk.grid_for(p, terrain).is_empty(), "an additional body needs the whole-site audit")
	p.queue_free()
	assert_true(walk.grid_for(p, terrain).is_empty())


func test_machine_reach_handles_shared_edges_barriers_and_more_than_62_discs() -> void:
	var n := 33
	var state := PackedByteArray()
	state.resize(n * n)
	state.fill(3)
	# A solid wall separates two otherwise open courtyards.
	for z in n:
		state[z * n + 16] = 0
	var start := Vector3(-60, 0, -54)
	var near := Vector3(-57, 0, -54)
	var far := Vector3(-49, 0, -54)
	var discs := [[start, 1.0], [near, 0.6], [far, 0.6], [Vector3.ZERO, 1.0]]
	assert_eq(SiteReach._reached(state, n, discs, start), [true, true, false, false])
	while discs.size() < 62:
		discs.append([near, 0.6])
	discs.append([near, 0.6])
	discs.append([far, 0.6])
	var blocked := SiteReach._reached(state, n, discs, start)
	assert_eq(blocked.count(true), 61)
	assert_true(blocked[62])
	assert_false(blocked[63])
	state[16 * n + 16] = 3
	var connected := SiteReach._reached(state, n, discs, start)
	assert_true(connected[2])
	assert_true(connected[63])
	assert_false(connected[3])


func test_only_prefab_yards_listen_for_the_landing_walk() -> void:
	for planet: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var sites: OrbitSites = autofree(OrbitSites.new())
		sites.sm = autofree(SiteManager.new())
		sites.sm.planet_id = planet
		var yard := FarYard.attach(sites)
		assert_eq(sites.sm.landing_walk_ready.is_connected(yard._on_landing_walk_ready), planet != "verdance", planet)


func test_continue_consumes_the_walk_once_and_rejects_moved_or_reshaped_bodies() -> void:
	# The generic fixture has a separate collider. Model a prefab with all bodies under Content.
	if is_instance_valid(site.body):
		site.body.reparent(site.content)
	_box(site.content, Vector3.ZERO, Vector3.ONE)
	var body := site.content.get_child(-1) as StaticBody3D
	var box := (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
	var walk := SiteReach.LandingWalk.new()
	walk.content = site.content
	walk.terrain = terrain
	walk.pose = site.global_transform
	walk.pad = site.anchor_local("rocket_pad")
	walk.grid = {"n": 1, "state": PackedByteArray([3])}
	walk.capture_bodies(site)
	var manager: SiteManager = autofree(SiteManager.new())
	manager._startup_walks[1] = walk
	assert_same(manager.take_startup_walk(1), walk)
	assert_null(manager.take_startup_walk(1))
	assert_false(walk.grid_for(site, terrain).is_empty())
	body.position = Vector3.RIGHT
	assert_true(walk.grid_for(site, terrain).is_empty())
	body.position = Vector3.ZERO
	assert_false(walk.grid_for(site, terrain).is_empty())
	box.size = Vector3.ONE * 2.0
	assert_true(walk.grid_for(site, terrain).is_empty())


func test_machine_edge_search_reuses_a_complete_nearest_first_disc() -> void:
	var offsets := SiteReach._edge_offsets()
	assert_same(offsets, SiteReach._edge_offsets())
	assert_true(offsets.is_read_only())
	assert_eq(offsets.front(), Vector3.ZERO)
	var expected := {}
	var extent := ceili(SiteReach.MAX_EDGE_M / SiteReach.STEP)
	for x in range(-extent, extent + 1):
		for z in range(-extent, extent + 1):
			var at := Vector2(x, z) * SiteReach.STEP
			if at.length() <= SiteReach.MAX_EDGE_M:
				expected[at] = true
	var previous := 0.0
	for point in offsets:
		var at := Vector2(point.y, point.z)
		if not expected.erase(at) or point.x < previous or not is_equal_approx(at.length(), point.x):
			fail_test("Invalid edge search offset %s" % point)
			return
		previous = point.x
	assert_true(expected.is_empty())
