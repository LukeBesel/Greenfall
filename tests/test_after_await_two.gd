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


class Paper extends DocumentView:
	var opened := 0

	func _ready() -> void:
		pass

	func show_doc(_doc: Dictionary) -> void:
		opened += 1


class WaitingSet extends Treasures:
	var checks := 0

	func _letter_turn() -> bool:
		checks += 1
		return checks > 1


class NearbyTalk extends Banter:
	var remarks := 0

	func _ready() -> void:
		pass

	func _exit_tree() -> void:
		pass

	func aside(_m: Dictionary) -> bool:
		remarks += 1
		return true


class Party extends TownEvenings:
	var seated := 0

	func _guests() -> Array:
		return [["scoopie", 0]]

	func _put_robot(_u: Array) -> void:
		seated += 1


class Greenhouse extends Node3D:
	var wren: Wren


class Listener extends Wren:
	var calls := 0

	func _ready() -> void:
		line_started.connect(func(_text: String, _stage: int) -> void: calls += 1)


class LastLook extends ParcelWork:
	var polls := 0
	var returned := false

	func is_free() -> bool:
		polls += 1
		return false

	func wait_for_view() -> void:
		await _finish_view(Vector3.ZERO, Vector3.RIGHT, Vector3.UP)
		returned = true


class Ice extends "res://story/parcels/anvil_ice.gd":
	var finishes := 0
	var bloomed: Node3D

	func finish(_a: Vector3, _z: Vector3, _look: Vector3) -> void:
		finishes += 1

	func _bloom(_k: float, pot: Node3D) -> void:
		bloomed = pot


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


## Only advance the wait made by the action. No time passes for other scenes in the suite.
func _advance(action: Callable, seconds: float) -> void:
	var before: Array[Tween] = get_tree().get_processed_tweens()
	action.call()
	var after: Array[Tween] = get_tree().get_processed_tweens()
	if after.is_empty() or before.has(after.back()):
		fail_test("the action did not start its wait")
		return
	var tw: Tween = after.back()
	tw.custom_step(seconds)


func test_a_waiting_treasure_letter_leaves_a_new_reader_alone() -> void:
	var previous: Dictionary = GameState.flags
	GameState.flags = {"treasures": Treasures.list("verdance").map(func(d: Dictionary) -> String: return str(d["id"]))}
	assert_false(Treasures.set_doc("verdance").is_empty())
	var stage: Stage = add_child_autofree(Stage.new())
	var set_: WaitingSet = add_child_autofree(WaitingSet.new())
	set_.world = stage
	var first := Paper.new()
	stage.add_child(first)
	stage.doc_view = first
	var second := Paper.new()
	stage.add_child(second)
	_advance(func() -> void: _advance(set_._open_set_letter, 2.6), 0.6)
	assert_eq(set_.checks, 2)
	assert_eq(first.opened, 1)
	GameState.flags.erase("treasures_set_verdance")
	set_.checks = 0
	_advance(func() -> void:
		_advance(set_._open_set_letter, 2.6)
		first.free()
		stage.doc_view = second, 0.6)
	assert_eq(set_.checks, 1, "no poll through a retired reader")
	assert_eq(second.opened, 0)
	assert_false(GameState.flags.has("treasures_set_verdance"))
	GameState.flags = previous


func test_a_pickup_cannot_send_its_aside_to_a_new_save() -> void:
	var previous: Dictionary = GameState.flags
	var stage: Stage = add_child_autofree(Stage.new())
	var finds: Treasures = add_child_autofree(Treasures.new())
	finds.world = stage
	var old := NearbyTalk.new()
	old.name = "Banter"
	stage.add_child(old)
	var chat := NearbyTalk.new()
	chat.name = "Banter"
	var find := {"id": "test", "lumi": "hello"}
	_advance(func() -> void:
		finds._remark(find)
		old.free()
		stage.add_child(chat)
		GameState.flags = {}, 0.6)
	assert_eq(chat.remarks, 0)
	_advance(finds._remark.bind(find), 0.6)
	assert_eq(chat.remarks, 1)
	GameState.flags = previous


func test_a_crew_letter_cannot_mark_a_different_save_as_read() -> void:
	var previous: Dictionary = GameState.flags
	GameState.flags = {"treasures": Treasures.crew("rime").map(func(d: Dictionary) -> String: return str(d["id"]))}
	assert_false(CrewFinds.letter("rime").is_empty())
	var stage: Stage = add_child_autofree(Stage.new())
	var page := Paper.new()
	stage.add_child(page)
	stage.doc_view = page
	var finds: CrewFinds = add_child_autofree(CrewFinds.new())
	finds.planet = "rime"
	finds.world = stage
	_advance(func() -> void:
		finds._open_letter()
		GameState.flags = GameState.flags.duplicate(true), 4.1)
	assert_false(GameState.flags.has("crew_finds_set_rime"))
	assert_eq(page.opened, 0)
	var next := Paper.new()
	stage.add_child(next)
	_advance(func() -> void:
		finds._open_letter()
		page.free()
		stage.doc_view = next, 4.1)
	assert_eq(next.opened, 0)
	assert_false(GameState.flags.has("crew_finds_set_rime"))
	_advance(finds._open_letter, 4.1)
	assert_eq(next.opened, 1, "the set is still owed")
	assert_true(GameState.flags.has("crew_finds_set_rime"))
	GameState.flags = previous


func test_the_old_guest_list_cannot_seat_robots_at_a_new_party() -> void:
	var stage: Stage = add_child_autofree(Stage.new())
	var evening := Party.new()
	evening.world = stage
	evening.set_process(false)
	stage.add_child(evening)
	evening.party = Node3D.new()
	evening.add_child(evening.party)
	evening._seat_guests(evening.party)
	evening.party.free()
	evening.party = Node3D.new()
	evening.add_child(evening.party)
	await get_tree().process_frame
	assert_eq(evening.seated, 0)
	evening._seat_guests(evening.party)
	await get_tree().process_frame
	assert_eq(evening.seated, 1)


func test_the_first_sprout_does_not_teach_a_replacement_world() -> void:
	var previous: Dictionary = GameState.flags
	GameState.flags = {}
	var stage: Greenhouse = add_child_autofree(Greenhouse.new())
	var sprout := FirstSeed.new()
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	sprout.world = stage
	stage.add_child(sprout)
	sprout._card = "plant"
	var first := Listener.new()
	var next := Listener.new()
	stage.add_child(first)
	stage.add_child(next)
	stage.wren = first
	_advance(func() -> void:
		sprout._sprout_lines()
		assert_eq(first.calls, 1)
		first.free()
		stage.wren = next, 4.6)
	assert_eq(next.calls, 0)
	assert_false(GameState.flags.has("first_sprout"))
	_advance(func() -> void:
		sprout._sprout_lines()
		GameState.flags = {}, 4.6)
	assert_eq(next.calls, 1, "only the new request's first line")
	assert_eq(sprout._card, "plant")
	assert_false(GameState.flags.has("first_sprout"))
	GameState.flags = previous


func test_a_parcel_stops_polling_when_the_world_is_freed() -> void:
	var work: LastLook = add_child_autofree(LastLook.new())
	var stage := Stage.new()
	add_child(stage)
	work.world = stage
	work.wait_for_view()
	assert_false(work.returned)
	stage.free()
	await get_tree().process_frame
	assert_true(work.returned)
	assert_eq(work.polls, 0)
	var piece := Node3D.new()
	work.add_child(piece)
	work.free_thing(piece)  # the caller still cleans up after finish returns
	assert_true(piece.is_queued_for_deletion())


func test_the_bloom_wait_cannot_finish_a_rebuilt_spring() -> void:
	var stage: Stage = add_child_autofree(Stage.new())
	var ice := Ice.new()
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	ice.world = stage
	stage.add_child(ice)
	var first := Node3D.new()
	ice.add_child(first)
	ice._spring = first
	var next := Node3D.new()
	ice.add_child(next)
	_advance(func() -> void:
		ice._close_up()
		ice.close()
		first.free()
		ice._spring = next, Ice.BLOOM_S + 0.1)
	assert_eq(ice.finishes, 0)
	assert_false(ice.busy)
	assert_false(ice._hide_new)
	_advance(ice._close_up, Ice.BLOOM_S + 0.1)
	assert_eq(ice.finishes, 1)


func test_a_delayed_bloom_does_not_use_the_new_pot_at_the_same_index() -> void:
	var ice: Ice = add_child_autofree(Ice.new())
	var first := Node3D.new()
	var next := Node3D.new()
	ice.add_child(first)
	ice.add_child(next)
	ice._pots.append(first)
	var stream := Ice.Props.thread(0)
	ice.add_child(stream)
	ice._threads.append(stream)
	_advance(func() -> void:
		ice._water_pot(0)
		ice._pots[0] = next, 1.0)
	assert_eq(ice.bloomed, first)
