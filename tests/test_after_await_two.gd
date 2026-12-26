extends GutTest
## Change the scene or close a screen between a real request and its reply.


class Shutter extends PhotoMode:
	signal drawn
	var waits := 0

	func _base_size() -> Vector2i:
		return Vector2i(64, 64)

	func _frame() -> void:
		waits += 1
		await drawn


func test_a_reopened_camera_does_not_inherit_the_previous_shot() -> void:
	var mode: Shutter = add_child_autofree(Shutter.new())
	mode.set_process(false)
	mode.values = {"res": 1}
	mode.is_open = true
	mode._sv = SubViewport.new()
	mode.add_child(mode._sv)
	mode.capture()
	assert_eq(mode._sv.size, Vector2i(128, 128))
	mode._sv.free()
	mode._sv = SubViewport.new()
	mode.add_child(mode._sv)
	mode._sv.size = Vector2i(96, 96)
	mode._capturing = true  # already taking another shot
	mode.drawn.emit()
	assert_eq(mode.waits, 1, "the old shutter has stopped waiting for the next view")
	assert_true(mode._capturing)
	assert_eq(mode._sv.size, Vector2i(96, 96))


func test_an_interrupted_robot_picture_can_be_requested_again() -> void:
	var key := "gut/unfinished"
	for changed_look: bool in [false, true]:
		var picture := RobotPicture.new()
		add_child(picture)
		RobotPicture._worn[key] = "first"
		picture._finish_picture(key, "first")
		if changed_look:
			RobotPicture._worn[key] = "second"
		picture.free()
		assert_eq(RobotPicture._worn.get(key, ""), "second" if changed_look else "")
		RobotPicture._worn.erase(key)
