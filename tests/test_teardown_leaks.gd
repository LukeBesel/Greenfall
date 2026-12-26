extends GutTest
## Interrupt real builders at a frame boundary, just as when the world is freed.

const FERRY_PATH := "res://planet/planets/rime/jobs/channel_ferry.gd"
const Ferry := preload(FERRY_PATH)
const Beetles := preload("res://planet/sites/scrap_beetles.gd")
const Spray := preload("res://planet/sites/wake/act_spray.gd")
const ModelRead := preload("res://planet/sites/site_model_read.gd")


func _site(group: String) -> RimeHubSite:
	var site := RimeHubSite.new()
	add_child(site)
	var holder := Node3D.new()
	site.add_child(holder)
	site._groups[group] = holder
	return site


func _loose_pivots() -> int:
	var loose := 0
	for id: int in Node.get_orphan_node_ids():
		var node := instance_from_id(id) as Node
		if node != null and node.name == Ferry.NAME:
			loose += 1
	return loose


func _split(site: RimeHubSite, results: Array) -> void:
	results.append(await Ferry.loosen(site, get_tree()))


func test_leaving_ferry_cut_partway_through_a_mesh_releases_the_pivot() -> void:
	var before := _loose_pivots()
	var site := _site("green")
	# One repeated triangle outside the ship, enough indices to cross the slice.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	var indices := PackedInt32Array()
	indices.resize((Ferry.SLICE + 1) * 3)
	for i: int in indices.size():
		indices[i] = i % 3
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	(site._groups["green"] as Node3D).add_child(piece)
	var results := []
	_split(site, results)
	assert_true(results.is_empty(), "paused before publishing the group")
	site.free()
	await get_tree().process_frame
	assert_true(results.size() == 1 and (results[0] as Array).is_empty())
	assert_eq(_loose_pivots(), before)


func test_completed_pivot_is_reused_and_leaves_with_the_group() -> void:
	var before := get_tree().get_node_count()
	var site := _site("green")
	var pivots := await Ferry.loosen(site, null)
	var again := await Ferry.loosen(site, null)
	assert_eq(pivots.size(), 1)
	assert_eq(again, pivots)
	assert_true(pivots.size() == 1 and pivots[0].get_parent() == site._groups["green"])
	site.free()
	assert_eq(get_tree().get_node_count(), before)


func _ice() -> RimeHubSite:
	var site := _site("always")
	var ice := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	# One banked solid away from the lanes, then low pieces below the obstacle threshold.
	site.lay_ice(ice, Transform3D(Basis(), Vector3(11, 0.5, 0)), mat, true)
	for i: int in 11:
		site.lay_ice(ice, Transform3D(Basis(), Vector3(i, -0.2, 0)), mat)
	return site


func test_leaving_during_an_ice_slice_does_not_strand_a_body_and_shapes() -> void:
	var before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var site := _ice()
	var previous := BuildBudget.current
	var label := BuildBudget.last_at
	var report := BuildBudget.lap_on
	var budget := BuildBudget.new()
	budget.tree = get_tree()
	budget._slice_us = 0
	BuildBudget.current = budget
	BuildBudget.lap_on = false
	site._set_ice(true)
	BuildBudget.current = previous
	BuildBudget.last_at = label
	BuildBudget.lap_on = report
	assert_eq(site.ice_spots.size(), 11, "paused before the twelfth piece")
	site.free()
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), before)
	await get_tree().process_frame


func test_completed_ice_retains_its_solid_and_banked_marker() -> void:
	var before := get_tree().get_node_count()
	var site := _ice()
	await site._set_ice()
	var holder := site._groups["always"] as Node3D
	var body := holder.get_node_or_null("SolidIce") as StaticBody3D
	assert_true(body != null and body.collision_layer == PhysLayers.PROP and body.collision_mask == 0)
	assert_true(body != null and body.get_child_count() == 1)
	if body and body.get_child_count() == 1:
		var shape := body.get_child(0) as CollisionShape3D
		assert_true(shape != null and shape.shape is ConvexPolygonShape3D)
		assert_true(shape != null and shape.get_meta("banked", false) == true)
		assert_true(shape != null and shape.position == Vector3(11, 0, 0))
	site.free()
	assert_eq(get_tree().get_node_count(), before)


## A preloaded script exercises the loader's real per-path request count without
## importing a model on a headless worker. One other requester stays alive.
func _leave(owner: Node, read: ModelRead, consumed: bool) -> void:
	var before := get_tree().get_node_count()
	assert_eq(ResourceLoader.load_threaded_get_status(FERRY_PATH), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)
	assert_eq(ResourceLoader.load_threaded_request(FERRY_PATH), OK)
	read.start(FERRY_PATH)
	add_child(owner)
	if consumed:
		assert_same(read.take(), Ferry)
	owner.free()
	assert_eq(get_tree().get_node_count(), before)
	assert_same(ResourceLoader.load_threaded_get(FERRY_PATH), Ferry, "the other owner still has its turn")
	assert_eq(ResourceLoader.load_threaded_get_status(FERRY_PATH), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)


func test_leaving_before_and_after_the_first_beetle_balances_each_rig_request() -> void:
	var prior := GameState.flags
	GameState.flags = {}
	for consumed: bool in [false, true]:
		var beetles := Beetles.new()
		_leave(beetles, beetles._rig_read, consumed)
	GameState.flags = prior


func test_stopping_a_wake_before_and_after_the_spray_releases_only_its_request() -> void:
	for consumed: bool in [false, true]:
		var spray := Spray.new()
		spray.add_child(spray._f)  # as in _set_up, without a planet or its water
		_leave(spray, spray._prop_read, consumed)
