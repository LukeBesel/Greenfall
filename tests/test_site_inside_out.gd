extends GutTest
## A trimesh only stops a body on the front of its faces. A big shape made with its faces the wrong
## way round looks right (the material draws both sides) but lets Lumi walk in and never out again,
## as the quarry wall at Ochre's Bench Cut did. Every big solid shape of every base on planets 2 to
## 5, ruined and rebuilt: seen from outside, the first face a ray meets must be a front.

const RAYS := 24


func test_no_big_shape_at_a_base_is_inside_out() -> void:
	for pid: String in ["ochre", "tidewell", "rime", "anvil"]:
		for hub: int in HubPlan.entries(pid).size():
			var yard := SitePrefab.new()
			yard.planet_id = pid
			yard.site_id = SiteBuilders.site_for_hub(pid, hub)
			yard.start_yard = hub == 0
			add_child(yard)
			assert_true(SiteBuilders.configure(yard, {"hub_index": hub, "seed": 4471}), "%s base %d" % [pid, hub])
			for level: int in [1, 5]:
				yard.stage = level
				yard.restoration = 0.0 if level == 1 else 1.0
				await yard.build()
				_check(yard, "%s base %d, level %d" % [pid, hub, level])
			yard.free()


func _check(yard: SitePrefab, where: String) -> void:
	var checked := 0
	for n: Node in yard.content.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.has_meta("no_collide") or not mi.is_visible_in_tree():
			continue
		var box := mi.mesh.get_aabb()
		if box.size.y < 2.0 or maxf(box.size.x, box.size.z) < 6.0:
			continue
		checked += 1
		var tris := mi.mesh.generate_triangle_mesh()
		var faces := tris.get_faces()
		var hits := 0
		var back := 0
		for k: int in RAYS:
			var out := Vector3(cos(TAU * k / RAYS), 0.0, sin(TAU * k / RAYS))
			for h: float in [0.2, 0.45]:
				var mid := box.get_center()
				mid.y = box.position.y + box.size.y * h
				var hit: Dictionary = tris.intersect_ray(mid + out * box.size.length(), -out)
				if hit.is_empty():
					continue
				hits += 1
				var f: int = 3 * int(hit["face_index"])  # its "normal" always faces the ray, so from the corners (clockwise)
				if (faces[f + 2] - faces[f]).cross(faces[f + 1] - faces[f]).dot(out) < 0.0:
					back += 1
		# An open frame shows few sides, a plate made for both sides shows either.
		if hits >= 12 and back >= hits * 0.6:
			fail_test("%s: %s is inside out on %d of %d sides (%s)" % [where, yard.content.get_path_to(mi), back, hits, box])
	assert_gt(checked, 0, where + " has big shapes")
