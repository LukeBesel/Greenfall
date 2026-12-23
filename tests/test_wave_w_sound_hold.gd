extends GutTest
## The pause menu opened and closed over an old TV's vision: the world's sounds stay held until the
## picture ends. Closing the menu lets the tree go on, and with that the engine un-pauses every
## player that stopped with it, also the rain and the wind the vision holds (Audio.hold_world).

var _host: Node


func before_each() -> void:
	_host = Node.new()  # as the world and the vision: both stop with the tree
	_host.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child_autofree(_host)


func after_each() -> void:
	get_tree().paused = false
	Audio.hold_world("test", false)
	await _frames(2)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _loop_player(bus: String) -> AudioStreamPlayer:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(22050 * 2)
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = 22050
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.stream = w
	_host.add_child(p)
	return p


func test_the_pause_menu_over_a_vision_leaves_the_world_held() -> void:
	var rain: AudioStreamPlayer = _loop_player("Ambience")
	var picture: AudioStreamPlayer = _loop_player("SFX")
	rain.play()
	await _frames(2)
	assert_true(rain.playing, "the rain is heard before")
	Audio.hold_world("test", true)
	picture.play()  # the vision's own sound starts under its own hold
	await _frames(2)
	assert_true(rain.stream_paused, "the vision holds the rain")
	assert_true(picture.playing, "and is heard itself")
	get_tree().paused = true
	await _frames(2)
	assert_false(rain.playing, "nothing sounds under the menu")
	assert_false(picture.playing)
	get_tree().paused = false
	await _frames(2)
	assert_true(rain.stream_paused, "the menu is closed, the vision goes on: the rain stays held")
	assert_true(picture.playing, "the vision's own sound goes on")
	Audio.hold_world("test", false)
	await _frames(2)
	assert_true(rain.playing, "and the rain comes back after the vision")
