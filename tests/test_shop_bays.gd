extends GutTest
## The Quay shop entrance and the apartment bay over it: ready to stand in a 3 m street bay.
## (Nothing places them yet.)


func test_the_bays_fit_their_opening_at_every_level() -> void:
	for want: Array in [["shop_entry", "Entry", [4700, 1200, 600]], ["shop_flat", "Flat", [4300, 1100, 600]]]:
		var bay: Node = (load("res://assets/buildings/%s.glb" % want[0]) as PackedScene).instantiate()
		add_child_autofree(bay)
		for state: String in ["Ruined", "Overgrown"]:
			for level: int in 3:
				var part: String = want[1] + state + ["", "Low", "Far"][level]
				var mi := bay.find_child(part, true, false) as MeshInstance3D
				assert_not_null(mi, part)
				if mi == null:
					continue
				var tris: int = mi.mesh.get_faces().size() / 3
				var box: AABB = mi.transform * mi.mesh.get_aabb()
				gut.p("[bay] %s %d triangles, %s" % [part, tris, box])
				assert_between(tris, 400, want[2][level], part)
				assert_eq(mi.mesh.get_surface_count(), 2, part)
				assert_gt(box.position.x, -3.05, part)
				assert_lt(box.end.x, 0.05, part)
				assert_gt(box.position.y, -0.05, part)
				assert_lt(box.end.y, 3.05, part)


func test_the_entrance_brings_its_four_solid_shapes() -> void:
	var bay: Node = (load("res://assets/buildings/shop_entry.glb") as PackedScene).instantiate()
	add_child_autofree(bay)
	for n: Node in bay.find_children("*", "", true, false):
		gut.p("[bay] %s %s" % [n.get_class(), n.name])
	assert_eq(bay.find_children("*", "CollisionShape3D", true, false).size(), 4)
