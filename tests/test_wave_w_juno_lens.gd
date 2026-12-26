extends GutTest
## The lens frame belongs to the view through Lumi's lens, not to the robots' map.


func test_the_lens_frame_leaves_the_robots_map_alone() -> void:
	var cam: SphereCam = autofree(SphereCam.new())
	var lens := LensOverlay.new()
	lens.cam = cam
	add_child_autofree(lens)
	lens.set_process(false)
	cam.lens_view = true
	lens._process(0.02)
	assert_true(lens._root.visible)
	cam.view = "command"
	lens._process(0.02)
	assert_false(lens._root.visible, "no frame over the map from above")
	cam.view = "follow"
	lens._process(0.02)
	assert_true(lens._root.visible, "the lens is back when the map closes")
