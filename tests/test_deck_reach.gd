extends GutTest
## [tidewell-reach] Reach checks stand on walkable decks (TargetReach.DECK_GROUP) instead of
## reading them as walls: every E spot on Tidewell's North Quay raft used to read "solid".
## In game: `--planet-start=tidewell --orbit-hop=1 --hop-skip --faryard-reach` PASS (was FAIL 8).


func _body(y_top: float, deck: bool) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.WORLD
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(6.0, 1.2, 6.0)
	cs.shape = sh
	b.add_child(cs)
	b.position = Vector3(0, y_top - 0.6, 0)
	if deck:
		b.add_to_group(TargetReach.DECK_GROUP)
	add_child_autofree(b)
	return b


func _reach() -> TargetReach:
	var t := TargetReach.new()
	t.space = get_tree().root.get_world_3d().direct_space_state
	return t


func test_a_deck_lifts_the_probe_to_its_top() -> void:
	_body(0.75, true)
	await wait_physics_frames(2)
	var top: Variant = _reach()._deck_top(Vector3.UP, Vector3.ZERO)
	assert_true(top is Vector3, "the deck under the spot is found")
	if top is Vector3:
		assert_almost_eq((top as Vector3).y, 0.75, 0.01)


func test_a_plain_solid_is_no_deck() -> void:
	_body(0.75, false)
	await wait_physics_frames(2)
	assert_null(_reach()._deck_top(Vector3.UP, Vector3.ZERO), "a wall or crate stays solid")


func test_tidewell_floors_join_the_deck_group() -> void:
	var parent := Node3D.new()
	add_child_autofree(parent)
	var b := TideProps.solid_floor(parent, Vector3.ZERO, Basis(), Vector3.ZERO, Vector3(2, 1, 2))
	assert_true(b.is_in_group(TargetReach.DECK_GROUP))
	assert_eq(b.collision_layer, PhysLayers.WORLD)
