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


class MousePilot extends Node:
	var checks := 0
	var input: PlayerInput:
		get:
			checks += 1
			return null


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


func test_closing_a_screen_cannot_recapture_for_the_next_pilot() -> void:
	var first := MousePilot.new()
	add_child(first)
	first.add_to_group("patch")
	MouseClose._give_back(get_tree())
	await get_tree().process_frame
	first.free()
	var next: MousePilot = add_child_autofree(MousePilot.new())
	next.add_to_group("patch")
	await get_tree().process_frame
	assert_eq(next.checks, 0)
	MouseClose._give_back(get_tree())
	await get_tree().process_frame
	assert_eq(next.checks, 0, "still settling")
	await get_tree().process_frame
	assert_eq(next.checks, 1, "the original pilot gets the usual input check")
