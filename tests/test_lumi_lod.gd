extends GutTest
## [perf] Lumi's far stand-in (planet/lumi_lod.gd): light, and merged again only when his look
## changes (it was re-merged every 4 s in Command view: a 30 ms frame each time).


func _far_lod() -> Array:
	var model := PatchModel.new()
	add_child_autofree(model)
	var lod := LumiLod.new()
	add_child_autofree(lod)
	lod.setup(model, func() -> Vector3: return Vector3(0, 100, 0))
	return [model, lod]


func test_the_stand_in_is_a_small_part_of_the_rig() -> void:
	var a: Array = _far_lod()
	var model: Node3D = a[0]
	var lod: LumiLod = a[1]
	var rig: int = 0
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi == lod.proxy or not (mi.mesh is ArrayMesh):
			continue
		for s: int in mi.mesh.get_surface_count():
			@warning_ignore("integer_division")
			rig += (mi.mesh as ArrayMesh).surface_get_array_index_len(s) / 3
	assert_gt(rig, 50000, "the rig is the heavy model (%d triangles)" % rig)
	assert_lt(int(lod.stats["tris"]), 15000, "the stand-in is a light one (%d triangles)" % int(lod.stats["tris"]))


func test_it_is_not_merged_again_while_nothing_changes() -> void:
	var a: Array = _far_lod()
	var lod: LumiLod = a[1]
	assert_eq(lod.builds, 1)
	for k: int in 5:
		lod._process(LumiLod.REFRESH_S + 0.1)  # five refresh ticks with the camera far
	assert_eq(lod.builds, 1, "same look: the stand-in is kept")


func test_a_changed_look_merges_it_again_once() -> void:
	var a: Array = _far_lod()
	var model: Node3D = a[0]
	var lod: LumiLod = a[1]
	var part: MeshInstance3D = null
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		if n != lod.proxy and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).is_visible_in_tree():
			part = n
			break
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.8, 0.1, 0.1)
	part.set_surface_override_material(0, paint)  # a Locker colour
	lod._process(LumiLod.REFRESH_S + 0.1)
	assert_eq(lod.builds, 2, "a new colour: merged again")
	lod._process(LumiLod.REFRESH_S + 0.1)
	assert_eq(lod.builds, 2, "and kept after that")
	part.visible = false  # a part put away
	lod._process(LumiLod.REFRESH_S + 0.1)
	assert_eq(lod.builds, 3, "a part hidden: merged again")
