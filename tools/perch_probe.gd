extends RefCounted
## [todo-qa] GF-002 check of Patch._perch_watch on a real site: stands Lumi up on a ledge the
## --target-reach audit lists as a hop trap, then holds a direction and keeps hopping with real
## input (four ways, twice, 32 s), and says whether the perch watch lifted him down to open ground.
## godot --headless --path . -- --fresh --orbit --no-intro --orbit-planet=ochre --orbit-hop=1 --hop-skip --perch-probe=-10.8,-0.2
## ([perch] lines, exit 1 when he neither got 15 m away nor was lifted.)

const TAG := "[perch]"


static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await WalkPlanets._ready(so)
	await WalkTravel._wait(tree, 3.0)
	var p: Patch = so.w.get("patch") as Patch
	var sm: SiteManager = so.sites.sm
	var pf: SitePrefab = sm.prefab(sm.nearest) if sm.nearest >= 0 else null
	if p == null or pf == null:
		print(TAG, " FAIL no site near Lumi")
		tree.quit(1)
		return
	var xz: PackedStringArray = str(DevHooks.args.get("perch-probe", "0,0")).split(",")
	var top: Vector3 = pf.global_transform * Vector3(float(xz[0]), 8.0, float(xz[1]))
	var u: Vector3 = top.normalized()
	var ray := PhysicsRayQueryParameters3D.create(top, top - u * 12.0)
	ray.exclude = [p.get_rid()]
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		print(TAG, " FAIL nothing to stand on at ", xz)
		tree.quit(1)
		return
	p.place_on_sphere(hit["position"] as Vector3 + u * 0.05, p.forward())
	await WalkTravel._wait(tree, 1.5)
	var h0: float = p.sphere.altitude(p.global_position) - p.sphere_motor.ride_height
	print("%s on %s, %.2f m up, perched %s" % [TAG, str((hit["collider"] as Node).name), h0, str(p._perched_up())])
	var start: Vector3 = p.global_position
	var r0: int = p.rescues
	var far: float = 0.0
	for dir: String in ["move_right", "move_forward", "move_left", "move_back", "move_right", "move_forward", "move_left", "move_back"]:
		WalkTravel._send(dir, true)
		for k: int in 4:
			WalkTravel._send("jump", true)
			await WalkTravel._wait(tree, 0.3)
			WalkTravel._send("jump", false)
			await WalkTravel._wait(tree, 0.7)
			far = maxf(far, OrbitUp.ground_dist(start, p.global_position))
			if DevHooks.has("perch-why"):
				print("%s   %s hop %d: %.2f m up, %.1f m away, perched %s, shut %s (try %.1f), perch t %.1f hops %d" % [TAG, dir, k,
					p.sphere.altitude(p.global_position) - p.sphere_motor.ride_height, OrbitUp.ground_dist(start, p.global_position),
					str(p._perched_up()), str(p._shut), p._shut_try, p._perch_t, p._perch_hops])
		WalkTravel._send(dir, false)
		if p.rescues > r0 or far > 15.0:
			break
	await WalkTravel._wait(tree, 1.0)
	var h1: float = p.sphere.altitude(p.global_position) - p.sphere_motor.ride_height
	var ok: bool = p.rescues > r0 or far > 15.0
	print("%s %s lifts %d, %.2f m up now (was %.2f), got %.1f m away at most" % [TAG, "PASS" if ok else "FAIL", p.rescues - r0, h1, h0, far])
	tree.quit(0 if ok else 1)
