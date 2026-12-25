extends "res://tests/support/late_model.gd"
## What is drawn of a late work and what is solid of it are the same thing: nothing to bump into where nothing stands,
## no hole in a floor or a wall that is there to see. Places are in the work's own metres.

const Wheel := preload("res://planet/late/rime/winter_wheel_frame.gd")


## A work as it stands in the game, with its collider.
func _stand(planet: String, id: String, stage: int, low: bool) -> StaticBody3D:
	var root: Node3D = _raise(planet, id, stage, low)
	var body: StaticBody3D = SitePrefab.collision_for(root, root)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return body


## Where the straight way from a to b first meets the work (INF: nowhere).
func _meets(body: StaticBody3D, a: Vector3, b: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(body.to_global(a), body.to_global(b), body.collision_layer)
	var hit: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(q)
	return body.to_local(hit["position"]) if hit.get("collider") == body else Vector3.INF


## The first drill bit on its plinth is left out on Low; its block was solid all the same.
func test_the_winter_wheels_old_drill_bit_is_solid_only_where_it_is_drawn() -> void:
	var from := Vector3(8.7, Wheel.TOP + 1.2, 7.6)
	var to := Vector3(10.8, Wheel.TOP + 1.2, 7.6)
	for low: bool in [false, true]:
		var body: StaticBody3D = await _stand("rime", "winter_wheel", 1, low)
		assert_eq(_meets(body, from, to).is_finite(), not low, "on Low it is not there" if low else "there it stands")
		assert_almost_eq(_meets(body, Vector3(9.8, 4.0, 7.6), Vector3(9.8, 0.0, 7.6)).y, Wheel.TOP if low else Wheel.TOP + 2.5, 0.05, "what he can stand on there")
		body.get_parent().free()  # or the next one stands in the same place
