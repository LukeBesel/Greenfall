extends GutTest
## [v15qa] QA V15: the parked rocket is solid (Lumi walked into its engines and through its hull),
## not solid while hidden or in the air, and never reaches the spot Lumi steps out at after a
## flight (5.4 m from the pad's middle, whichever way the ship came down).


func _ship(tier: int) -> ShipModel:
	var s := ShipModel.new()
	add_child_autofree(s)
	s.build(tier)
	s.set_lift(0.0)
	return s


func test_the_parked_rocket_has_a_body_of_its_own_shape() -> void:
	for tier: int in range(1, 8):
		var s: ShipModel = _ship(tier)
		assert_null(s.get_node_or_null(HubHop.SOLID_NAME), "Mk %d: no body until it is parked" % tier)
		assert_true(HubHop.set_solid(s, true), "Mk %d: parking turns the body on" % tier)
		var body: StaticBody3D = s.get_node_or_null(HubHop.SOLID_NAME) as StaticBody3D
		assert_not_null(body)
		assert_eq(body.collision_layer, PhysLayers.PROP, "solid for Lumi, robots and bales")
		var cs: CollisionShape3D = body.get_child(0)
		assert_false(cs.disabled)
		var faces: PackedVector3Array = (cs.shape as ConcavePolygonShape3D).get_faces()
		assert_gt(faces.size(), 300, "Mk %d: the body is the ship's own triangles (%d)" % [tier, faces.size() / 3])
		var box := AABB(faces[0], Vector3.ZERO)
		var far: float = 0.0
		for v: Vector3 in faces:
			box = box.expand(v)
			far = maxf(far, Vector2(v.x, v.z).length())
		assert_gte(box.position.y, -ShipModel.SQUAT_MAX, "Mk %d: no exhaust hitbox below the feet" % tier)
		assert_gt(box.size.y, 1.2, "Mk %d: as tall as the hull (%.2f m)" % [tier, box.size.y])
		assert_gt(box.size.z, 5.0, "Mk %d: as long as the hull (%.2f m)" % [tier, box.size.z])
		assert_gt(box.size.x, 2.0, "Mk %d: hull and wings (%.2f m)" % [tier, box.size.x])
		assert_lte(far, HubHop.SOLID_REACH_M + 0.001, "Mk %d: nothing solid at the spot Lumi steps out at (5.4 m; body reaches %.2f m)" % [tier, far])
		assert_false(HubHop.set_solid(s, true), "asked again, nothing changes")
		HubHop.set_solid(s, false)
		assert_true(cs.disabled, "Mk %d: hidden or in the air it is no wall" % tier)
		assert_true(HubHop.set_solid(s, true), "and parked again it is solid again")


func test_lumi_cannot_walk_into_the_parked_rocket() -> void:
	var s: ShipModel = _ship(1)
	s.global_position = Vector3(40, 0, 40)
	HubHop.set_solid(s, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	# Rays at Lumi's body height from four sides toward the ship's middle, and at the engines.
	for from: Vector3 in [Vector3(6, 1.0, 0), Vector3(-6, 1.0, 0), Vector3(0, 1.0, 6), Vector3(0, 1.2, -6), Vector3(4, 1.0, -1.3)]:
		var a: Vector3 = s.global_position + from
		var b: Vector3 = s.global_position + Vector3(0, from.y, from.z if absf(from.x) > 3.0 and absf(from.z) < 2.0 else 0.0)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, PhysLayers.PROP))
		assert_false(hit.is_empty(), "walking in from %s something stops Lumi" % str(from))
		if not hit.is_empty():
			assert_eq(hit["collider"], s.get_node(HubHop.SOLID_NAME))
	HubHop.set_solid(s, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var open: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(s.global_position + Vector3(6, 1.0, 0), s.global_position + Vector3(0, 1.0, 0), PhysLayers.PROP))
	assert_true(open.is_empty(), "taken off, nothing stands there")
