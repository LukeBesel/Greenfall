extends GutTest
## The small music player's line moves with the music and rests when there is none.
const Wave := preload("res://ui/song_wave.gd")
const MiniPlayer := preload("res://ui/now_playing.gd")
var _wave: Wave
var _reduced: bool


func before_each() -> void:
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false
	_wave = Wave.new()
	_wave.size = Vector2(130, 14)
	add_child_autofree(_wave)
	_wave.set_process(false)


func after_each() -> void:
	Settings.reduced_motion = _reduced


func _run(seconds: float, heard: PackedFloat32Array) -> void:
	for i in roundi(seconds / Wave.STEP):
		_wave.advance(Wave.STEP, heard)


func _tallest() -> float:
	var most := 0.0
	for i in 101:
		most = maxf(most, absf(_wave.height_at(i / 100.0)))
	return most


func test_louder_music_makes_a_taller_wave_that_stays_inside_the_player() -> void:
	_wave.playing = true
	_run(3.0, PackedFloat32Array([0.2, 0.2, 0.2]))
	var loud := _tallest()
	assert_lte(loud, 1.0)
	_run(2.0, PackedFloat32Array([0.01, 0.01, 0.01]))
	assert_lt(_tallest(), loud * 0.7)
	assert_gt(_tallest(), 0.0, "a quiet passage still moves")
	assert_eq(_wave.height_at(0.0), 0.0)
	assert_eq(_wave.height_at(1.0), 0.0)


func test_a_quiet_song_moves_as_much_as_a_loud_one() -> void:
	_wave.playing = true
	_run(3.0, PackedFloat32Array([0.2, 0.2, 0.2]))
	var loud := _wave.levels.duplicate()
	_run(80.0, PackedFloat32Array([0.01, 0.01, 0.01]))
	assert_almost_eq(_wave.levels[0], loud[0], 0.05)


func test_pausing_settles_to_a_straight_line_that_stops_drawing() -> void:
	_wave.playing = true
	_run(1.0, PackedFloat32Array([0.2, 0.2, 0.2]))
	assert_false(_wave.still())
	_wave.playing = false
	_run(4.0, PackedFloat32Array([0.0, 0.0, 0.0]))
	assert_true(_wave.still())
	assert_eq(_tallest(), 0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_wave.set_process(true)
	watch_signals(_wave)
	for i in 6:
		await get_tree().process_frame
	assert_signal_not_emitted(_wave, "draw")


func test_reduced_motion_keeps_the_line_straight() -> void:
	_wave.playing = true
	_run(1.0, PackedFloat32Array([0.2, 0.2, 0.2]))
	Settings.reduced_motion = true
	_wave._process(1.0)
	assert_true(_wave.still())


func test_the_line_never_touches_the_title_or_the_edge() -> void:
	var player := MiniPlayer.new()
	add_child_autofree(player)
	player._fit(Vector2(1280, 720))
	var line: Rect2 = player.wave.get_rect()
	assert_gt(line.size.y, 10.0)
	assert_false(line.intersects(player._name.get_rect()))
	assert_true(Rect2(Vector2.ZERO, player.size).encloses(line))
	assert_false(line.intersects(Rect2(player.remote.position, Vector2(MiniPlayer.Controls.WIDTH, MiniPlayer.Controls.HEIGHT) * player.remote.scale)))
