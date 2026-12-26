class_name CamWall
extends RefCounted
## [v15qa] Can the play camera end up inside a building where a player can stand? (Art direction's
## tour, 8 Dec: a stop 40 m east / 30 m north of the start pad showed "brick and black void".)
## --cam-wall[=x,z] (start-town metres as the light tour's --light-tour-at, default 40,30)
## [--cam-wall-r=12] [--cam-wall-step=2] [--cam-wall-yaws=8]: every point of a grid round the spot
## that Lumi can reach (TargetReach, real colliders) gets Lumi and the play camera (SphereCam,
## its own spring arm) at each yaw; once the camera rests, it fails if the camera's eye stands in
## a WORLD collider (buildings, ground) or one stands between Lumi's head and the eye.
## Three numbers (--cam-wall=x,y,z) name a spot anywhere on the globe, as a play report gives it.
## Prints [cam-wall] lines, exit 1 on a fault. Headless: `-- --fresh --orbit --no-intro --cam-wall`.


static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await tree.create_timer(6.0).timeout
	var w: Node = so.w
	for k: int in 240:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	var p: Patch = w.get("patch") as Patch
	var at: PackedStringArray = DevHooks.get_s("cam-wall", "40,30").split(",")
	var spot := Vector3(float(at[0]), float(at[1]), float(at[2])).normalized() if at.size() == 3 else Vector3.ZERO
	var cx: float = 0.0 if spot != Vector3.ZERO else (float(at[0]) if at.size() >= 2 else 40.0)
	var cz: float = 0.0 if spot != Vector3.ZERO else (float(at[1]) if at.size() >= 2 else 30.0)
	var r: float = DevHooks.get_f("cam-wall-r", 12.0)
	var step: float = DevHooks.get_f("cam-wall-step", 2.0)
	var yaws: int = int(DevHooks.get_f("cam-wall-yaws", 8.0))
	var globe: OrbitPlanet = so.globe
	# Lumi to the middle first: the ground and its colliders come in round him.
	var dir_of := func(lx: float, lz: float) -> Vector3:
		if spot == Vector3.ZERO:
			return globe.terrain.local_to_dir(globe.start_cell(), lx, lz)
		var f: Basis = SphereGrid.frame(spot)
		return (spot * globe.terrain.ground(spot).length() + f.x * lx + f.z * lz).normalized()
	var mid: Vector3 = globe.terrain.ground(dir_of.call(cx, cz))
	p.place_on_sphere(mid, -SphereGrid.frame(mid.normalized()).z)
	await tree.create_timer(3.0).timeout
	globe.refresh_junk_now()
	for k: int in 6:
		await tree.physics_frame
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = PhysLayers.WORLD
	var reach: TargetReach = TargetReach.for_world(w, true, p)
	var stood: int = 0
	var looks: int = 0
	var faults: Array[String] = []
	var n: int = int(ceil(r / step))
	for iz: int in range(-n, n + 1):
		for ix: int in range(-n, n + 1):
			var lx: float = cx + ix * step
			var lz: float = cz + iz * step
			if Vector2(ix, iz).length() * step > r:
				continue
			var gp: Vector3 = globe.terrain.ground(dir_of.call(lx, lz))
			if reach.reach(gp) != "":
				continue  # in a building, in water, shut in: no player stands here
			stood += 1
			var up: Vector3 = gp.normalized()
			var north: Vector3 = -SphereGrid.frame(up).z
			for yi: int in yaws:
				var fwd: Vector3 = north.rotated(up, TAU * yi / yaws)
				p.place_on_sphere(gp, fwd)
				so.cam.reset_frame(fwd)
				so.cam.snap()
				var last: Vector3 = Vector3.INF
				for k: int in 90:  # until the arm rests: its rays run on physics ticks, so some of those first
					await tree.physics_frame
					await tree.process_frame
					var e: Vector3 = so.cam.camera.global_position
					if k >= 8 and e.distance_to(last) < 0.002:
						break
					last = e
				if p.global_position.distance_to(gp) > 1.0:
					continue  # he was pushed off the spot: not a place to stand after all
				looks += 1
				var eye: Vector3 = so.cam.camera.global_position
				q.transform = Transform3D(Basis(), eye)
				var inside: Array[Dictionary] = space.intersect_shape(q, 2)
				var head: Vector3 = p.global_position + up * 1.2
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(head, eye, PhysLayers.WORLD))
				if not inside.is_empty() or not hit.is_empty():
					var c: Object = inside[0]["collider"] if not inside.is_empty() else hit["collider"]
					var nm: String = str((c as Node).get_path()).right(70) if c is Node else "?"
					var own: Vector3 = (c as Node3D).global_transform.affine_inverse() * gp if c is Node3D else Vector3.ZERO
					faults.append("town (%.0f, %.0f) yaw %d, in its own frame (%.1f, %.1f): the camera's eye %s %s (arm %.1f m)" % [lx, lz, int(360.0 * yi / yaws), own.x, own.z,
						"stands in" if not inside.is_empty() else "is behind", nm, eye.distance_to(head)])
	for f: String in faults.slice(0, 40):
		print("[cam-wall] FAULT %s" % f)
	print("[cam-wall] round town (%.0f, %.0f) r %.0f m: %d places to stand, %d views, %d with the camera in or behind a wall" % [cx, cz, r, stood, looks, faults.size()])
	print("[cam-wall] %s" % ("PASS" if faults.is_empty() and stood > 0 else "FAIL"))
	tree.quit(0 if faults.is_empty() and stood > 0 else 1)
