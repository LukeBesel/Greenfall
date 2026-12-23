extends GutTest
## MeshData gives the same surfaces as the engine's own read-back.


func before_each() -> void:
	BuildBudget.begin(get_tree())


func after_each() -> void:
	BuildBudget.end()


func _same(mesh: Mesh, what: String) -> void:
	var want: Array = mesh.surface_get_arrays(0)
	for got: Array in [MeshData.arrays(mesh, 0), MeshData.source(mesh).surface_get_arrays(0)]:
		for k: int in Mesh.ARRAY_MAX:
			assert_eq(typeof(got[k]), typeof(want[k]), "%s: array %d" % [what, k])
			if want[k] == null:
				continue
			assert_eq(got[k].size(), want[k].size(), "%s: size of array %d" % [what, k])
			var off: float = 0.0
			for i: int in want[k].size():
				var d: Variant = got[k][i] - want[k][i]
				if d is Color:
					d = Vector4(d.r, d.g, d.b, d.a)
				off = maxf(off, absf(d) if d is float or d is int else d.length())
			assert_lt(off, 0.0002, "%s: array %d" % [what, k])


func test_boxes_and_cylinders() -> void:
	_same(ProcMesh.box(Vector3(2.6, 0.053, 0.22)), "box")
	_same(ProcMesh.cyl(0.006, 0.006, 1.7, 3), "wire")
	_same(ProcMesh.cyl(0.085, 0.11, 0.16, 12), "tapered")
	_same(ProcMesh.cyl(0.0, 0.4, 0.9, 7), "cone")
	var open := ProcMesh.cyl(0.3, 0.2, 1.0, 8)
	open.cap_top = false
	open.cap_bottom = false
	_same(open, "open")
	_same(ProcMesh.sphere(0.7, 9, 5), "ball")
	_same(ProcMesh.torus(0.2, 0.5), "ring")
	_same(ProcMesh.rounded_box(Vector3.ONE, 0.1, 2), "made mesh")


func test_the_copy_is_the_callers() -> void:
	var box := ProcMesh.box(Vector3.ONE)
	var a: Array = MeshData.arrays(box, 0)
	a[Mesh.ARRAY_VERTEX][0] = Vector3(9.0, 9.0, 9.0)
	assert_ne(MeshData.arrays(box, 0)[Mesh.ARRAY_VERTEX][0], Vector3(9.0, 9.0, 9.0))


func test_nothing_is_kept_after_the_build() -> void:
	MeshData.arrays(ProcMesh.rounded_box(Vector3.ONE, 0.1, 2), 0)
	assert_eq(MeshData._kept.size(), 1)
	BuildBudget.end()
	assert_eq(MeshData._kept.size() + MeshData._sources.size(), 0)
