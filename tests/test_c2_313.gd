extends GutTest
## [C313] Retained audio players and audio holds after cancelling story playback (Claude 2,
## docs/claude2/C311.md section C313). Production classes only: Cine (the letterboxed memories,
## story/cine.gd), StoryPause (Space pauses a film: Engine.time_scale 0 and Audio.hold_world),
## EasterEggs' jukebox (the one story/egg playback with its own player and a music hush).
## Each case counts every AudioStreamPlayer in the tree and Audio's holds before and after.

const CEN := preload("res://systems/claude2/c311/census.gd")


class FilmRoom extends Node3D:
	var patch: Patch
	var hud: CanvasLayer
	var launching := false


var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	Engine.time_scale = 1.0


func after_each() -> void:
	GameState.flags = _flags
	Audio.unhush_music("jukebox")
	Audio.hold_world("story_pause", false)
	Audio.step_hush(10.0)
	Subtitles.film_hold(false)
	Engine.time_scale = 1.0


func _room() -> FilmRoom:
	var room := FilmRoom.new()
	add_child_autofree(room)
	room.patch = Patch.new()
	room.patch.world = room
	room.patch.input = PlayerInput.new()
	room.add_child(room.patch)
	room.patch.set_physics_process(false)
	room.hud = CanvasLayer.new()
	room.add_child(room.hud)
	return room


func _players() -> int:
	return int(CEN.audio(get_tree())["players"])


func _cancel() -> InputEventAction:
	var e := InputEventAction.new()
	e.action = "ui_cancel"
	e.pressed = true
	return e


func _space() -> InputEventKey:
	var k := InputEventKey.new()
	k.pressed = true
	k.keycode = KEY_SPACE
	return k


## The film's state that must be gone after it ends however it ended.
func _clean(where: String) -> void:
	var a: Dictionary = CEN.audio(get_tree())
	assert_eq(a["world_holds"], [], "%s: no world-sound hold left" % where)
	assert_false(bool(a["world_paused"]) and not get_tree().paused, "%s: world sound not held" % where)
	assert_eq(float(a["time_scale"]), 1.0, "%s: the clock runs" % where)
	assert_false(bool(a["film_holds_toasts"]), "%s: toasts are not held" % where)


func test_skip_while_paused_releases_every_hold() -> void:
	var room := _room()
	var p0 := _players()
	for i: int in 3:
		var film := Cine.new()
		film.world = room
		room.add_child(film)
		film.begin()
		film._unhandled_input(_space())  # Space: paused, clock 0, world sound held
		assert_true(film._pauser.paused)
		assert_eq(Engine.time_scale, 0.0)
		assert_true(Audio.is_world_paused())
		film._unhandled_input(_cancel())  # Esc while paused: skip
		assert_true(film.skipped)
		await film.end()
		await get_tree().process_frame
		_clean("skip while paused #%d" % i)
	assert_eq(_players(), p0, "no audio player left behind by three skipped films")


func test_film_freed_mid_pause_releases_every_hold() -> void:
	# A scene change (planet trip, quit to title) frees a film that is paused right now.
	var room := _room()
	var p0 := _players()
	var film := Cine.new()
	film.world = room
	room.add_child(film)
	film.begin()
	film._unhandled_input(_space())
	assert_eq(Engine.time_scale, 0.0)
	film.free()
	_clean("freed while paused")
	assert_eq(_players(), p0)


## Every Cine and every StoryPause binds a label to Settings (Settings.bind_text): two listeners
## each, dropped only at the next settings or device change (opus/O058 9cfdebd9, opus/O053
## 5fee6148 item 2). Measured here per skipped film; bounded by the next settings change.
func test_skipped_films_keep_settings_bindings_until_a_settings_change() -> void:
	var room := _room()
	var b0: int = Settings._text_binds.size()
	var c0: int = Settings.changed.get_connections().size()
	var k := 5
	for i: int in k:
		var film := Cine.new()
		film.world = room
		room.add_child(film)
		film.begin()
		film.skipped = true
		await film.end()
	await get_tree().process_frame
	await get_tree().process_frame
	var kept: int = Settings._text_binds.size() - b0
	var kept_c: int = Settings.changed.get_connections().size() - c0
	gut.p("C313: %d skipped films kept %d bindings, %d Settings.changed listeners" % [k, kept, kept_c])
	assert_true(kept == 0 or kept == 2 * k, "either pruned (fix) or two per film (Cine skip label + StoryPause hint)")
	Settings.changed.emit()  # the next settings change lets every freed label go
	assert_lte(Settings.changed.get_connections().size(), c0, "the next settings change drops them all (and older dead ones)")


## Jukebox (story/eggs.gd): Lumi walks out of range (fade-out tween, 1.2 s, to -40 dB), then
## starts the waltz again before the fade has run out. The old tween keeps running on the same
## player and fades the new waltz to -40 dB while the score stays hushed for "jukebox".
func test_jukebox_restarted_during_its_fade_is_audible() -> void:
	var eggs := EasterEggs.new()
	add_child_autofree(eggs)
	var box := Node3D.new()
	eggs.add_child(box)
	eggs._jukebox_node = box
	var p0 := _players()
	eggs._play_jukebox()
	assert_eq(_players(), p0 + 1, "one player for the jukebox")
	eggs.update_jukebox(Vector3(EasterEggs.JUKEBOX_LEAVE_M + 1.0, 0, 0))  # walked off: fade starts
	assert_false(Audio.is_music_hushed())
	await wait_seconds(0.3)
	eggs._play_jukebox()  # back at the box, E again
	assert_true(Audio.is_music_hushed(), "the score is hushed for the new waltz")
	await wait_seconds(1.3)
	var p: AudioStreamPlayer3D = eggs._jukebox_player
	gut.p("C313 jukebox: after restart in fade: playing=%s volume_db=%.1f hushed=%s" % [p.playing, p.volume_db, Audio.is_music_hushed()])
	assert_eq(_players(), p0 + 1, "still one player (reused)")
	assert_true(p.playing, "the new waltz plays")
	assert_almost_eq(p.volume_db, 2.0, 0.5, "the new waltz is audible (not faded by the old stop's tween)")


func test_jukebox_cancelled_by_scene_change_unhushes() -> void:
	var eggs := EasterEggs.new()
	add_child(eggs)
	var box := Node3D.new()
	eggs.add_child(box)
	eggs._jukebox_node = box
	var p0 := _players()
	eggs._play_jukebox()
	assert_true(Audio.is_music_hushed())
	eggs.free()  # the district / planet scene goes
	assert_false(Audio.is_music_hushed(), "never left hushed")
	assert_eq(_players(), p0, "its player went with it")
