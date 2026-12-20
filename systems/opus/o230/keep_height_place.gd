extends RefCounted
## [O230] Prototype of the proposed SphereMotor.place(keep_height) (docs/opus/O230.md, diff 1), for
## the fixture tests only: not loaded by the game. Places Lumi as Patch.place_on_sphere does, then,
## for a saved spot, stands him on a WORLD floor found between his saved height (+0.6 m) and the
## ground under it, as the saved height says he stood there. place_on_sphere alone only looks
## SiteReach.FLOOR_UP_M (1.6 m) up, so a deck higher than that over the ground is passed under.


static func place(lumi: Patch, pos: Vector3, fwd: Vector3) -> void:
	lumi.place_on_sphere(pos, fwd)
	var m: SphereMotor = lumi.sphere_motor
	var u: Vector3 = m.surface.up_at(pos)
	var foot: Vector3 = m.surface.ground(u)
	var top: float = (pos - foot).dot(u) - m.ride_height + 0.6
	if top <= SiteReach.FLOOR_UP_M:
		return  # the production look already covers it
	var space := lumi.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + u * top, foot, PhysLayers.WORLD, [lumi.get_rid()]))
	if hit.is_empty() or not hit["collider"] is StaticBody3D or (hit["normal"] as Vector3).dot(u) < cos(m.max_slope):
		return
	var lift: float = ((hit["position"] as Vector3) - foot).dot(u)
	if lift > 0.002:
		lumi.global_position = foot + u * (lift + m.ride_height)
		m.ground_normal = hit["normal"]
