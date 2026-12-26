extends "res://tests/support/late_model.gd"
## The hoops round the Long Slide's glass (planet/late/ochre/long_slide.gd, _ribs): their outer and inner bands were laid
## the wrong way round, so the paint's shader left them out from the side they are seen from.


func test_the_long_slides_hoops_are_seen_from_outside() -> void:
	for stage: int in [1, 2]:
		var root: Node3D = _raise("ochre", "long_slide", stage, true)
		var ribs := root.find_child("Ribs", true, false) as MultiMeshInstance3D
		assert_not_null(ribs, "stage %d has its hoops" % stage)
		if ribs == null:
			return
		var a: Array = ribs.multimesh.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		assert_gt(idx.size(), 0)
		var wrong: int = 0
		for i: int in range(0, idx.size(), 3):
			var p: Vector3 = v[idx[i]]
			# The engine shows a face to whoever sees its corners go round clockwise: this points away from him.
			var away: Vector3 = (v[idx[i + 1]] - p).cross(v[idx[i + 2]] - p)
			if away.dot(n[idx[i]] + n[idx[i + 1]] + n[idx[i + 2]]) > 0.0:
				wrong += 1
		@warning_ignore("integer_division")
		assert_eq(wrong, 0, "stage %d: faces that show their back, of %d" % [stage, idx.size() / 3])
