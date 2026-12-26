extends GutTest
## The camera never looks out from inside the thing Lumi carries over his head.


func test_the_load_leaves_the_picture_while_the_lens_is_in_it() -> void:
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	var load_node := Node3D.new()
	lumi.add_child(load_node)
	load_node.position = Vector3(0, 1.2, 0)
	LoadOffLens.watch(load_node)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	for step: Array in [[8.0, true], [1.5, true], [0.4, false], [1.5, false], [2.0, true]]:
		cam.global_position = Vector3(0, 1.55 + float(step[0]), 0)
		await wait_process_frames(2)
		assert_eq(load_node.visible, step[1], "%.1f m from it" % step[0])
	cam.global_position = Vector3(0, 1.9, 0)
	await wait_process_frames(2)
	assert_false(load_node.visible)
	load_node.reparent(self)
	await wait_process_frames(2)
	assert_true(load_node.visible, "put down, it is shown however near the lens is")
	assert_eq(load_node.get_child_count(), 0)
	load_node.free()
