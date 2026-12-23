extends GutTest
## Low: far away a merged wreck is one draw in its mean colours.

var _was: int


func before_each() -> void:
	_was = Settings.quality


func after_each() -> void:
	Settings.quality = _was as Settings.Quality
	Settings.changed.emit()


func test_a_far_ruin_is_one_draw_on_low_and_itself_on_high() -> void:
	Settings.quality = Settings.Quality.LOW
	var root := Node3D.new()
	add_child_autofree(root)
	for i: int in 12:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.from_hsv(i / 12.0, 0.5, 0.5)
		var part := MeshInstance3D.new()
		part.mesh = BoxMesh.new()
		part.material_override = m
		part.position.x = i * 2.0
		root.add_child(part)
	PropBatch.merge(root)
	var near := root.get_node("PropMerged1") as MeshInstance3D
	var far := root.get_node("PropMergedFar") as MeshInstance3D
	assert_eq(near.mesh.get_surface_count(), 12)
	assert_eq(far.mesh.get_surface_count(), 1)
	assert_true(far.visible)
	assert_eq(near.visibility_range_end, far.visibility_range_begin, "one starts where the other stops")
	assert_true(far.mesh.get_aabb().is_equal_approx(near.mesh.get_aabb()))
	Settings.quality = Settings.Quality.HIGH
	Settings.changed.emit()
	await wait_process_frames(2)
	assert_false(far.visible)
	assert_eq(near.visibility_range_end, 0.0)
	PropBatch.unmerge(root)
	assert_null(root.get_node_or_null("PropMergedFar"))
