class_name MeshAt
extends RefCounted
## [v15qa] What is drawn at a spot and what is solid there. --mesh-at="x,z;x,z;..." (start-site
## metres, as the art guard and --walk-opening-spot print them; headless,
## `-- --fresh --orbit --no-intro`): for each spot, every visible mesh whose box stands over it
## (path, how high its box starts and ends over the ground, see-through or not) and every
## collider a 0.3 m column there meets (path, layer, from-to height). For settling the art
## guard's "walk-through" and "invisible wall" lines. Prints [mesh-at] lines and quits.


static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await tree.create_timer(6.0).timeout
	var w: Node = so.w
	for k: int in 240:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	var site: Transform3D = so.globe.sites[0]["transform"]
	var p: Patch = w.get("patch") as Patch
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for sp: String in DevHooks.get_s("mesh-at", "0,0").split(";", false):
		var x: float = float(sp.get_slice(",", 0))
		var z: float = float(sp.get_slice(",", 1))
		var g: Vector3 = so.globe.terrain.ground((site * Vector3(x, 0, z)).normalized())
		var up: Vector3 = g.normalized()
		p.place_on_sphere(so.globe.terrain.ground((site * Vector3(x + 4.0, 0, z)).normalized()), -SphereGrid.frame(up).z)  # near, not on it: colliders load
		for k: int in 30:
			await tree.physics_frame
		print("[mesh-at] site (%.1f, %.1f):" % [x, z])
		var fr := Transform3D(SphereGrid.frame(up), g)
		var inv: Transform3D = fr.affine_inverse()
		for n: Node in w.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n
			if mi.mesh == null or not mi.is_visible_in_tree() or p.is_ancestor_of(mi):
				continue
			var ab: AABB = (inv * mi.global_transform) * mi.get_aabb()
			if ab.end.y < -1.0 or ab.position.y > 8.0 or not Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z).grow(0.15).has_point(Vector2.ZERO):
				continue
			# Its own triangles over the spot, not only its box: a ray down through it.
			var tm: TriangleMesh = mi.mesh.generate_triangle_mesh()
			var li: Transform3D = mi.global_transform.affine_inverse()
			var hit: Dictionary = tm.intersect_segment(li * (g + up * 6.0), li * (g - up * 0.5)) if tm else {}
			var top: String = "%.2f m" % ((mi.global_transform * (hit["position"] as Vector3)) - g).dot(up) if not hit.is_empty() else "none"
			var hit_up: Dictionary = tm.intersect_segment(li * (g + up * 0.02), li * (g + up * 6.0)) if tm else {}
			if not hit_up.is_empty():  # (from the ground up: where it begins; over about 1.7 m Lumi walks under it)
				top += ", its underside %.2f m" % ((mi.global_transform * (hit_up["position"] as Vector3)) - g).dot(up)
			if ab.size.length() > 40.0 and (hit.is_empty() or ((mi.global_transform * (hit["position"] as Vector3)) - g).dot(up) < 0.15):
				continue  # a merged mesh (a street's props, the ground): only when its own surface stands over the spot
			var mat: Material = mi.get_active_material(0)
			var see: bool = mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
			print("[mesh-at]   mesh  %s  box %.2f..%.2f m up, %.1f x %.1f m; its surface straight over the spot: %s%s" % [
				str(w.get_path_to(mi)).right(70), ab.position.y, ab.end.y, ab.size.x, ab.size.z, top, "  (see-through)" if see else ""])
		# Instanced props (street furniture, lamp posts): one line per instance over the spot.
		for n: Node in w.find_children("*", "MultiMeshInstance3D", true, false):
			var mm: MultiMeshInstance3D = n
			if mm.multimesh == null or mm.multimesh.mesh == null or not mm.is_visible_in_tree():
				continue
			var mab: AABB = mm.multimesh.mesh.get_aabb()
			for k: int in mm.multimesh.instance_count:
				var ab2: AABB = (inv * mm.global_transform * mm.multimesh.get_instance_transform(k)) * mab
				if ab2.end.y < -1.0 or ab2.position.y > 8.0 or ab2.size.length() > 40.0 or not Rect2(ab2.position.x, ab2.position.z, ab2.size.x, ab2.size.z).grow(0.15).has_point(Vector2.ZERO):
					continue
				print("[mesh-at]   inst  %s #%d  box %.2f..%.2f m up, %.1f x %.1f m" % [str(w.get_path_to(mm)).right(70), k, ab2.position.y, ab2.end.y, ab2.size.x, ab2.size.z])
		var q := PhysicsShapeQueryParameters3D.new()
		var col := CylinderShape3D.new()
		col.radius = 0.3
		col.height = 3.0
		q.shape = col
		q.transform = Transform3D(SphereGrid.frame(up), g + up * 1.6)
		q.collision_mask = 0xFFFFFFFF
		var solids: Array[Dictionary] = space.intersect_shape(q, 16)
		if solids.is_empty():
			print("[mesh-at]   solid nothing between 0.1 and 3.1 m up")
		for h: Dictionary in solids:
			var c: Object = h["collider"]
			print("[mesh-at]   solid %s  layer %d" % [str(w.get_path_to(c as Node)).right(70) if c is Node else "(no node)", (c as CollisionObject3D).collision_layer if c is CollisionObject3D else -1])
	tree.quit(0)
