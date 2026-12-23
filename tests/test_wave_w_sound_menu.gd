extends GutTest
## Every press in a menu that pauses the game makes its sound, not only the first one. The gap gate
## (the same sound never sooner than its min_gap_s) runs on Audio.game_t, which stood still with the
## world, so each click after the first came "too soon".

var _tag: String = ""


func before_each() -> void:
	_tag = "wave%d" % Time.get_ticks_usec()  # no click of an earlier test counts


func after_each() -> void:
	get_tree().paused = false
	Audio.hold_world("test", false)
	await get_tree().process_frame


func _press() -> void:
	Audio.play("click", 1.0, 0.0, 0.0, _tag)


## Real seconds, also while the tree is paused.
func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _hush() -> void:
	for p: AudioStreamPlayer in Audio._players:
		p.stop()


func _heard() -> int:
	var n: int = 0
	for p: AudioStreamPlayer in Audio._players:
		if p.bus == "UI" and p.playing:
			n += 1
	return n


func test_every_press_in_a_paused_menu_is_heard() -> void:
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(Audio.is_world_paused())
	for k: int in 3:
		_hush()
		_press()
		assert_eq(_heard(), 1, "press %d is heard" % (k + 1))
		await _wait(0.3)


func test_two_presses_at_once_are_still_one_sound() -> void:
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	_hush()
	_press()
	_hush()
	_press()
	assert_eq(_heard(), 0, "the gap gate still drops the second one in the same instant")


func test_the_world_under_an_old_tvs_picture_gets_no_new_say() -> void:
	# The game runs on under a vision (Audio.hold_world alone): its clock for sounds stays put.
	Audio.hold_world("test", true)
	await get_tree().process_frame
	var at: float = Audio.game_t
	await _wait(0.2)
	assert_eq(Audio.game_t, at)
