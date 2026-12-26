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


class Stage extends Node3D:
	var doc_view: DocumentView
	var input_reads := 0
	var patch: Patch:
		get:
			input_reads += 1
			return null


class FinishHub extends JunoHub:
	func _ready() -> void:
		pass

	func _exit_tree() -> void:
		pass


class Speech extends Subtitles:
	var calls := 0

	func queue_line(_text: String, _speaker: String = "", _guide_id: String = "") -> void:
		calls += 1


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


func test_a_puzzle_letter_cannot_reply_in_the_next_world() -> void:
	var was_flags: Dictionary = GameState.flags
	var was_bar: Subtitles = Subtitles.current
	GameState.flags = {}
	Glim.st()["found"] = true
	var bar: Speech = autofree(Speech.new())
	Subtitles.current = bar
	var hub: FinishHub = add_child_autofree(FinishHub.new())
	hub.process_mode = Node.PROCESS_MODE_DISABLED
	var page: DocumentView = autofree(DocumentView.new())
	page.is_open = true
	var first := Stage.new()
	add_child(first)
	first.doc_view = page
	hub.world = first
	var reply := hub._finish_chosen.bind(first.get_instance_id(), GameState.flags, PlanetCfg.current)
	hub._say_finished()
	first.free()
	page.closed.emit()
	assert_eq(bar.calls, 0)
	var next: Stage = add_child_autofree(Stage.new())
	next.doc_view = page
	hub.world = next
	reply.call(0)
	assert_eq(next.input_reads, 0, "the old choice cannot swallow the new pilot's input")
	hub._finish_chosen(0, next.get_instance_id(), GameState.flags, PlanetCfg.current)
	assert_eq(next.input_reads, 1)
	hub._say_finished()
	GameState.flags = GameState.flags.duplicate(true)
	page.closed.emit()
	assert_eq(bar.calls, 0, "Continue on the same planet")
	hub._say_finished()
	page.closed.emit()
	assert_eq(bar.calls, 1)
	Subtitles.current = was_bar
	GameState.flags = was_flags
