extends GutTest
## Light meshes (AssetLib.lite) keep their triangles and their box, and drop the points nothing uses.


func test_a_light_mesh_drops_only_what_no_triangle_uses() -> void:
	for id: String in ["trashbag", "boombox", "street_rat"]:
		var full: Mesh = AssetLib.model_mesh(id)
		var lite: Mesh = AssetLib.model_mesh_lite(id, 320)
		assert_ne(lite, full, id)
		assert_true(lite.get_aabb().is_equal_approx(full.get_aabb()), "%s: the same box" % id)
		for s: int in lite.get_surface_count():
			var a: Array = lite.surface_get_arrays(s)
			var points: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var used := {}
			for i: int in a[Mesh.ARRAY_INDEX] as PackedInt32Array:
				used[i] = true
			assert_lte(points, used.size() + 6, "%s surface %d: %d points, %d used" % [id, s, points, used.size()])


func test_used_points_moves_every_attribute_with_its_point() -> void:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	var n := 40
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var tg := PackedFloat32Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for i: int in n:
		v.append(Vector3(sin(i * 1.3), cos(i * 0.7), sin(i * 2.1)))
		nr.append(Vector3(i, 0, 0))
		tg.append_array([i, i + 0.25, i + 0.5, 1.0])
		uv.append(Vector2(i, -i))
		col.append(Color(i / 40.0, 0, 0))
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nr
	a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([5, 30, 12, 12, 30, 7])
	var b: Array = AssetLib.used_points(a)
	assert_lte((b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 10)
	assert_eq((b[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size(), (b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4)
	for i: int in 6:
		var old: int = a[Mesh.ARRAY_INDEX][i]
		var now: int = b[Mesh.ARRAY_INDEX][i]
		for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
			assert_eq(b[slot][now], a[slot][old])
		assert_eq(b[Mesh.ARRAY_TANGENT][now * 4 + 2], tg[old * 4 + 2])
