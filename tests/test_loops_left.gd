extends GutTest
## A loop is kept up frame by frame by the thing that makes it: the sled's motor, the mail boat's engine, the boost, Rime's
## sliding ice (Audio.loop). When the world is left nobody sends the last 0, so Audio ends them.


func after_each() -> void:
	get_tree().paused = false
	Loader.active = false
	for sound: String in ["sled_loop", "tw_mail_engine"]:
		Audio.loop(sound, 0.0)
	await _frames(2)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func test_quit_from_the_pause_menu_ends_the_motors(sound: String = use_parameters(["sled_loop", "tw_mail_engine"])) -> void:
	Audio.loop(sound, 0.5)
	var p: AudioStreamPlayer = Audio._loop_players[sound]
	assert_true(p.playing, "it runs")
	get_tree().paused = true
	await _frames(2)
	assert_true(p.stream_paused, "the pause menu holds it")
	get_tree().paused = false  # Quit: the pause ends and the loader takes over in the same moment
	Loader.active = true
	await _frames(2)
	assert_false(p.playing, "it doesn't come back on the loading screen")
	assert_false(p.stream_paused, "and isn't just waiting")


func test_a_loop_that_is_still_asked_for_goes_on() -> void:
	Loader.active = true
	await _frames(2)
	Loader.active = false
	await _frames(2)
	Audio.loop("sled_loop", 0.5)
	await _frames(2)
	assert_true((Audio._loop_players["sled_loop"] as AudioStreamPlayer).playing)
